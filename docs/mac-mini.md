# Mac mini first setup

Use this optional example on Apple Silicon. Review the [desktop variables](../inventory/examples/desktop.yml)
before opting in to GUI apps, OrbStack, 1Password, Socket Firewall, Tailscale,
the macOS firewall and Finder preferences. Start OrbStack interactively if needed.

1. At the mini, complete Setup Assistant and sign in to the account that will own the workstation tools. In Terminal, run `uname -m` and confirm `arm64`.
2. If developer tools are missing, run `xcode-select --install` and finish the installer. If full Xcode is selected and reports a pending license, review it with `sudo xcodebuild -license` before continuing. Install native Homebrew using the official instructions and follow its shell setup steps. Confirm `xcode-select -p`, `/opt/homebrew/bin/brew --prefix` and `/usr/bin/python3 --version` work. [Homebrew installation](https://docs.brew.sh/Installation)

## Run directly on the mini

Use the [local quick start](../README.md#local-quick-start). Confirm
`git remote get-url origin` points at `ansible-macos-workstation` if using Git.
For optional tools, follow the [configuration walkthrough](workstation-tools.md#configure-a-workstation).
The [annotated template](../inventory/examples/all-options.yml) starts with
no extras or AI agents selected. The desktop example below enables apps and
firewall management. Choose one starting file and merge additional settings
into it. A second `cp -n` leaves the first file in place.

From that checkout, prepare the optional desktop profile. Skip the copy if
you already have your own settings.

```sh
mkdir -p inventory/host_vars
cp -n inventory/examples/desktop.yml inventory/host_vars/localhost.yml
chmod 600 inventory/host_vars/localhost.yml
make inventory
make doctor
make plan
make check
```

When migrating from SSH, copy the existing host variables to the local
file above instead of starting from the example. Keep package selections
and omit SSH connection details. Review `ai_tools_enabled` and
`gitops_tools_enabled` if you want those clients in a full deployment.
Run `git check-ignore inventory/host_vars/localhost.yml` to confirm the
file stays private. Never commit the profile.

## Run from another computer over SSH

On the mini, enable [Remote Login](https://support.apple.com/guide/mac-help/mchlp1066/mac)
for your workstation account. Follow [SSH setup](bootstrap.md#2-establish-ssh-access-from-the-controller).
Prepare the private inventory on the controller and match the variables
filename to the inventory alias. For the example alias use the following.

```sh
make setup
mkdir -p inventory/private/host_vars
cp -n inventory/examples/desktop.yml inventory/private/host_vars/dev-mac.yml
make inventory TARGET=inventory/private/remote.ini
make ping TARGET=inventory/private/remote.ini
make check TARGET=inventory/private/remote.ini
```

## Verify either setup

For local deployment, run `make apply ARGS=-K` and `make smoke`.
For SSH, append `TARGET=inventory/private/remote.ini` to every Make command below,
including apply, smoke and the optional examples.
Check the [installer prerequisites](reference.md#prerequisites) before installing casks.

The mini profile includes Terraform, Vault, Kubernetes tools, the 1Password CLI, FFmpeg and the standalone Tailscale app. Ripgrep is part of the shared baseline. On the Mac, open Zed and Brave once, and reopen Finder or log in again if its new preferences aren't visible. Follow the README's chezmoi preview and apply instructions to adopt the shell and editor configuration.

Tailscale and the 1Password CLI use macOS package installers. If no sudo credential is configured for Ansible casks, run `brew install --cask tailscale-app 1password-cli` in Terminal on the mini and enter the administrator password there. Open Tailscale to approve the VPN configuration and sign in.

The smoke report reads FileVault, firewall and Gatekeeper status plus two stored Software Update preferences. An unavailable or unset value leaves the effective policy unknown. Review **System Settings → General → Software Update** for the effective configuration.

## Application firewall

The mini opts in with `manage_macos_firewall: true`. The playbook checks the
existing block-all policy, enables the firewall using one sudo task, reads
the resulting state, and verifies a fresh SSH connection. Ansible keeps its
original SSH control connection available during that test. Changing the
variable to false leaves the current policy in place.

To preview and apply just this setting from the controller:

```sh
make check ARGS='--tags firewall'
make apply ARGS='--tags firewall -K'
```

Enter the mini account’s sudo password at the Ansible prompt. If the firewall
is already on, the privileged task is skipped and `-K` can be omitted.

## Optional persistence audit

KnockKnock helps answer “what will run again after login or restart?” This is useful after provisioning because apps such as sync clients and VPNs legitimately install background helpers. A saved inventory gives you something to compare with when an unfamiliar item appears later. [KnockKnock documentation](https://objective-see.org/products/knockknock.html)

To include the app on every rebuild of this mini, set `gui_install_knockknock: true` in the selected host variables file. The GUI role is already enabled on this host. Preview and apply the desktop selection from the controller:

```sh
make check ARGS='--tags gui'
make apply ARGS='--tags gui'
```

Open KnockKnock on the mini after setting up your usual apps, run a scan, and save the report locally. Review unfamiliar entries by path, publisher and associated app. Full Disk Access improves scan coverage and requires a decision on the Mac. VirusTotal lookups are optional. Turning off the Ansible flag stops managing the cask; an existing copy stays installed.

Two other Objective-See tools address different needs. BlockBlock monitors new persistence events continuously and can prompt while an installer is adding a helper. That works best when someone is at the desktop to review alerts during updates. RansomWhere? watches for rapid encryption-like writes and can suspend the responsible process. For the mini’s synced files, prioritize an offline backup and a tested restore. Both tools require privileged background monitoring and Full Disk Access, so the mini profile leaves them out. [BlockBlock](https://objective-see.org/products/blockblock.html) · [RansomWhere?](https://objective-see.org/products/ransomwhere.html) · [CISA ransomware guide](https://www.cisa.gov/stopransomware/ransomware-guide)

See [desktop troubleshooting](troubleshooting.md) for optional RustDesk, the Tailscale CLI and Ubuntu guests in OrbStack.
