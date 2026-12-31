# macOS configuration and operations

## Bootstrap a work MacBook from a tarball

The MacBook runs Ansible against itself as your signed-in user. This path works without a Git checkout, GitHub key, Remote Login or Linux controller. It needs network access for Homebrew, Python dependencies and the Ansible collection.

**On the source machine**, export the commit you want to deploy. `HEAD` includes committed files only, so commit any workstation changes you want in the archive first. Transfer the resulting file to the MacBook’s Downloads folder.

```sh
git archive --format=tar.gz --prefix=ansible-macos-workstation/ \
  -o ../ansible-macos-workstation.tar.gz HEAD
```

**On the MacBook**, use a fresh extraction directory for each release. In Terminal:

```sh
workdir=$(mktemp -d "$HOME/workstation-setup.XXXXXX")
tar -xzf "$HOME/Downloads/ansible-macos-workstation.tar.gz" -C "$workdir"
cd "$workdir/ansible-macos-workstation"
./scripts/bootstrap-local.sh --ansible
```

The bootstrap checks for Command Line Tools and native Homebrew. If it asks you to finish either prerequisite, rerun the same command afterward. It then installs `uv` if needed, prepares the repository’s Ansible environment and tests the local connection. You decide when to apply.

**Choose the work profile and deploy.** The local inventory uses the shared CLI baseline. To enable optional tools on this MacBook, create `inventory/host_vars/localhost.yml` in the extracted directory before previewing. For example, `kubernetes_tools_enabled: true` adds the Kubernetes tools. Keep that file when moving to a fresh archive if you want the same selections.

```sh
make check TARGET=inventory/local
make apply TARGET=inventory/local
make smoke TARGET=inventory/local
```

Local execution is the default. For a local chezmoi preview using the dotfiles included in this archive, run `chezmoi --source "$PWD" diff`. GitHub authentication is only needed if you choose a separate private GitHub source.

## Socket Firewall for package downloads

The example desktop opts in through `socket_firewall_enabled: true`. The base role verifies a pinned Socket Firewall Free release against its architecture-specific SHA-256 before installing it in `~/.local/bin/sfw`. It loads six interactive zsh aliases for `cargo`, `pip`, `pip3`, `uv`, `npm` and `npx`. Start a new zsh session and use `alias uv` to inspect the selection. Review the version and both digests together when updating the [installer](../roles/base/files/install-socket-firewall.sh).

On a work MacBook using public registries, choose Socket for both stages:

1. Run `./scripts/bootstrap-local.sh --socket --ansible` in the extracted archive. This installs Socket before Make downloads the Python dependencies. Use `make setup SOCKET_FIREWALL=1` for subsequent controller setup runs.
2. Set `socket_firewall_enabled: true` in `inventory/host_vars/localhost.yml` for the local playbook. Ansible then uses Socket for configured `uv tool install` tasks and enables the interactive aliases. Chezmoi loads the same alias file when managing zsh.

A separate Linux controller needs its own verified Linux binary at `~/.local/bin/sfw` to use `make setup SOCKET_FIREWALL=1`. The inventory flag applies to the target. Scripts and CI should invoke `sfw` explicitly because interactive aliases apply only to zsh sessions. Homebrew, Ansible Galaxy and builds inside containers have separate download paths.

Free checks public-registry network fetches for confirmed malware. Cached artifacts can avoid a fetch, unknown versions are allowed, and AI-only detections generate warnings. Telemetry is enabled and private registries are unsupported. Consider the work MacBook’s package mirrors and telemetry policy before enabling it. [Socket Firewall Free documentation](https://docs.socket.dev/docs/socket-firewall-free)

To stop using Socket, disable the host flag, remove `~/.config/socket/aliases.zsh` and start a fresh shell.

## Layout

- `playbook.yaml`: workstation deployment and optional chezmoi application
- `verify.yaml`: checks installed core executables without provisioning
- `inventory/hosts`: an example `ssh macos` alias
- `inventory/local`: an alternative for running directly on a Mac
- `group_vars/all.yml`: package lists and feature flags
- `roles/homebrew`: repository state, compatible packages and scoped tap trust
- `roles/base`: core CLI tools, shell PATH and optional uv applications
- `roles/cli-tools`: optional DevOps tools
- `roles/gui-applications`: optional desktop applications
- `roles/containers`: optional Colima and Docker tooling
- `roles/macos-defaults`: explicitly configured macOS user preferences
- `roles/homebrew/files/compat-tap`: pinned upstream binary formulae and GPG cask
- `tests`: offline tests using the actual Ansible package-selection tasks

## Prerequisites

The controller can be Linux or macOS. It needs Python 3.12 or newer and `uv`.
Python 3.12 uses ansible-core 2.21.7 or newer in the 2.21 series. Python 3.13 and newer use ansible-core 2.22, which requires at least Python 3.13 on the controller.
Ruby checks compatibility definitions in `make lint` and validates the generated Brewfile in `make test`.

The target needs macOS 13 or newer, Apple's Command Line Tools, native Homebrew,
a Python interpreter supported by Ansible, and a normal user account. Run
`xcode-select --install` and install Homebrew from its
[official installation instructions](https://docs.brew.sh/Installation) when
preparing a new Mac. These interactive prerequisites are not installed by the
playbook.

Ansible runs Homebrew as the workstation user. Vendor `.pkg` installers can
require sudo. Use `make apply ARGS="-K"` to enter the target user's sudo
password once at startup. The local `workstation_cask` action passes the
Ansible become password to `community.general.homebrew_cask` for package
installs and upgrades. The firewall task uses normal Ansible privilege
escalation. Keep global `become` disabled so Homebrew runs as your user.

For unattended runs, supply `ansible_become_password` through Ansible Vault
with an appropriate vault identity and omit `-K`. Never put passwords in
Make arguments or plaintext inventory. App permissions and interactive sign-in
remain separate from sudo authentication.

## Controller setup

From this repository on the Linux workstation:

```sh
make setup
make inventory TARGET=inventory/private/remote.ini
make bootstrap TARGET=inventory/private/remote.ini
```

`make setup` creates `.venv`, installs the controller dependencies and installs
`community.general` from the upstream Git repository at the commit for tag
12.6.0 into `.ansible/collections`. Collection installs need Git and never use
Ansible Galaxy. It does not provision the Mac. `make bootstrap` checks Ansible
connectivity to the selected target.

`inventory/hosts` uses the `macos` SSH alias. Your SSH configuration supplies its
user, port and identity. Host-key checking remains enabled. If Python discovery
chooses the wrong interpreter, set `ansible_python_interpreter` for that host.

## Deployment workflow

These Make commands use the saved inventory or localhost. For SSH append
`TARGET=inventory/private/remote.ini` to each command. Raw Ansible commands
ignore Make settings, so specify the inventory explicitly.

```sh
make syntax
make lint
make test
make check       # Ansible check mode with diffs
make apply       # Deploy through Ansible
make apply       # Check convergence: should report changed=0
make smoke       # Verify installed commands, Neovim runtime and fzf behavior
```

`make apply-smoke` runs deployment and verification together. The equivalent
Ansible commands are:

```sh
.venv/bin/ansible-playbook -i inventory/local --check --diff playbook.yaml
.venv/bin/ansible-playbook -i inventory/local playbook.yaml
.venv/bin/ansible-playbook -i inventory/local verify.yaml
```

For manual Ansible deployment on the Mac itself, follow [Bootstrap a work MacBook from a tarball](#bootstrap-a-work-macbook-from-a-tarball).

No copy of the repository or Ansible installation is required on an SSH target;
Ansible transfers the files it manages.

## Configuration and selective installation

Edit `group_vars/all.yml` or override variables in host/group inventory files.
The shared baseline deploys the previously tested core setup:

- Git, GitHub CLI, GnuPG and tree
- chezmoi, Starship, fzf, ripgrep, uv, Neovim and zoxide
- zsh autosuggestions and syntax highlighting
- Homebrew initialization in `~/.zprofile`

Desktop applications are opt-in. Review the [desktop example](../inventory/examples/desktop.yml) before enabling them.
For example:

```sh
make check ARGS='-e cli_tools_enabled=true --tags cli-tools'
make apply ARGS='-e cli_tools_enabled=true --tags cli-tools'
make apply ARGS='-e workstation_install_gui_apps=true --tags gui'
make apply ARGS='-e containers_enabled=true --tags containers'
```

As in the Ubuntu playbook, prerequisite/repository and base roles have the
`always` tag. Selecting an optional role therefore still ensures its core
prerequisites. Tags do not enable a feature whose flag is false.

| Flag/list | Purpose |
| --- | --- |
| `base_cli_packages` | Core command-line application list |
| `base_configure_shell` | Allow fallback initialization for unmanaged shell files |
| `base_uv_tools_to_install` | Python CLI apps installed with `uv tool install` |
| `cli_tools_enabled` | Terraform, Vault, jq, yq and Trivy |
| `kubernetes_tools_enabled` | kubectl, Helm, Helm Diff, k9s, kubectx/kubens, Kustomize, Stern and kubeconform. Opt in separately from `cli_tools_enabled`. Use the `kubernetes` tag to narrow a run. |
| `onepassword_cli_enabled` | Install the CLI independently. Defaults to enabled when both DevOps tools and `onepassword_enabled` are selected. |
| `gui_install_onepassword` | Install the desktop app with the GUI role. Defaults to `onepassword_enabled`. |
| `gui_install_knockknock` | Opt in to the on-demand persistence scanner on a GUI host. Defaults to false. See the [mini audit workflow](mac-mini.md#optional-persistence-audit). |
| `media_packages` | Optional Homebrew media formulae. The example desktop selects FFmpeg. |
| `workstation_install_gui_apps` | Brave, Warp, Insync, Zed, PowerShell, Raspberry Pi Imager, Obsidian, Telegram, Postman and Slack |
| `containers_enabled` | Install Colima, Docker CLI, Compose and Buildx |
| `vagrant_workstation_enabled` | Install the [Vagrant CLI](#vagrant) and optional plugins |
| `macos_defaults` | List of requested user preferences; empty by default |
| `chezmoi_apply_enabled` / `chezmoi_source_repo` | Opt-in dotfile application after installation |

Normal runs use `state: present`. They install missing packages without
explicitly upgrading installed ones. Homebrew can still update dependencies
needed by new packages. No package cleanup or removal is performed. Request
updates explicitly:

```sh
make check ARGS='-e homebrew_update_enabled=true -e homebrew_package_state=latest'
make apply ARGS='-e homebrew_update_enabled=true -e homebrew_package_state=latest'
```

## Vagrant

Set `vagrant_workstation_enabled: true` in private inventory to install the
[Homebrew Vagrant cask](https://formulae.brew.sh/cask/vagrant) on Apple Silicon
or Intel. Confirm the inventory first. To limit changes to Vagrant, skip the
always-tagged base and repository roles. The read-only preflight still runs.

```zsh
make inventory TARGET=inventory/local
make plan TARGET=inventory/local ARGS='-e vagrant_workstation_enabled=true'
make check TARGET=inventory/local ARGS='--tags vagrant --skip-tags base,repositories -e vagrant_workstation_enabled=true'
make apply TARGET=inventory/local ARGS='-K --tags vagrant --skip-tags base,repositories -e vagrant_workstation_enabled=true'
make smoke TARGET=inventory/local ARGS='--tags vagrant -e vagrant_workstation_enabled=true'
```

The Vagrant installer reuses the initial `-K` prompt. If Vagrant is already
installed and only plugins need to change, omit `-K`.

### Published plugins and local gems

Set both lists in private host variables. Published plugins are installed
by name. For local plugins, use absolute paths on the target to trusted
RubyGems builds with their original `name-version.gem` filenames.

```yaml
vagrant_workstation_enabled: true
vagrant_workstation_plugins: [vagrant-hostmanager]
vagrant_workstation_gems:
  - "/opt/packages/vagrant-talos-0.1.0.pre.1.gem"
```

The published list defaults to `[vagrant-libvirt]` on Ubuntu and `[]` on macOS.
The local list defaults to `[]` on both. Empty lists leave existing plugins
installed. Use only one source per plugin. A matching local version is skipped,
so bump the version for changed builds. Move any previous `vagrant_talos_gem`
path into `vagrant_workstation_gems` as a list entry.

For the experimental [Talos provider](https://github.com/dannysheehan/vagrant-talos),
build a reviewed checkout with Ruby 3.1+ using `gem build vagrant-talos.gemspec`
from its root. Copy the resulting gem to the selected target path.
The provider documents a Linux controller with Vagrant 2.4 and talosctl 1.15.
Validate macOS separately before using it with a disposable Talos host.
Supply talosctl, credentials and the node at runtime as described upstream.
This role leaves the default provider unchanged and creates no VMs.

## Intel and older macOS compatibility

**Intel Macs as targets:** The locked cryptography package has no Intel
macOS wheel. Run setup on an Apple Silicon or Linux controller and manage
the Intel Mac over SSH. See [remote setup](bootstrap.md).

Ansible detects Intel Macs and macOS 13/14 and selects the tested compatibility
path. `workstation_compatibility_override: true/false` can override detection.
Native Homebrew uses `/usr/local` on Intel and `/opt/homebrew` on Apple Silicon.
The playbook rejects root execution and Rosetta-translated interpreters.

On compatibility hosts, the base role:

- Uses Apple's developer-tools Git rather than replacing it.
- Preserves existing standard Homebrew packages, including GitHub CLI.
  Otherwise, it selects the corresponding compatible package definition.
- Installs upstream binaries for chezmoi, Starship, fzf, ripgrep, uv, Neovim, zoxide and,
  when needed, GitHub CLI. Each local formula pins a version, architecture-specific
  URL and SHA-256 obtained from official GitHub release metadata. Homebrew verifies
  the archive and manages the installed files and package receipts.
- Uses standard Homebrew packages for the zsh plugins and a small native build
  of `tree`, avoiding large Rust/LLVM/Go source builds for the core tools.
- Uses GPG Suite 2023.3 without Mail when Homebrew GnuPG is absent. This provides
  MacGPG 2.2.41 plus GPG Keychain and integrations. The local cask retains
  Homebrew's published checksum and installer choices but uses the working
  `releases.gpgtools.com` vendor host. Other GPG Suite installations conflict
  rather than being force-overwritten.

The `homebrew` role copies definitions into the existing `workstation/compat`
tap and refuses to overwrite an unrelated or symlinked tap. On Homebrew versions
with tap-trust support, it reads trust state and grants only missing permissions
for the specific definitions shipped here. It does not trust the whole tap.

In check mode, file and trust changes are predicted without being applied. If
new compatibility definitions are not yet available, the base role reports the
pending package selection instead of asking Homebrew to load nonexistent or
untrusted definitions. An apply followed by another check provides full package
inspection once those prerequisites exist.

To update compatible binaries, review upstream releases and change the version,
URLs and hashes in the role's formula files; deploy with
`homebrew_package_state=latest` and run smoke checks on the older Mac. Existing
standard formulae may require source builds when explicitly upgraded.

Only the core role has an Intel/older-macOS compatibility implementation. Optional
DevOps, GUI and container packages still follow their vendors' macOS requirements
and may attempt source builds.
Apple Silicon compatibility-tap definitions still need hardware validation. The
standard upstream package path was verified on the Apple Silicon Mac mini.

## Shell, dotfiles and macOS preferences

Follow the [identity and dotfiles steps](bootstrap.md) with your own repository or
review the optional example under `home/`. Check whether its Git settings,
SSH agent include and editor configuration suit your machine before applying.

When you run chezmoi yourself, the base role checks `chezmoi managed` before
editing shell files. It skips each managed file independently. On a fresh
Mac it adds Homebrew initialization to `~/.zprofile` and, if Socket is enabled,
loads the aliases from `~/.zshrc`. Ansible still installs the Socket alias file.
Set `base_configure_shell: false` to disable both fallback edits.

With `chezmoi_apply_enabled: true`, your selected source owns shell startup.
If it omits `~/.zprofile`, set `base_configure_shell: true` to allow the
Homebrew fallback. Include the Socket loader in your managed `~/.zshrc`.

Select an existing checkout **on the Mac** or supply `chezmoi_source_repo`
to initialize the user's default chezmoi source. For example, with this repo
checked out on the Mac and the desired revision present:

```sh
args='-e chezmoi_apply_enabled=true -e chezmoi_source_dir=/absolute/path/to/ansible-macos-workstation --tags dotfiles'
make check ARGS="$args"
make apply ARGS="$args"
```

Check mode reports pending actions and paths. For a new repository or a
missing chezmoi binary it reports the prerequisite first. To review file
contents before the first deployment, initialize the source locally on the
Mac and run `chezmoi diff` with the same source. Apply runs only when chezmoi
reports pending actions. Conflicts stop the apply for local resolution.
An existing checkout stays at its selected revision.

Example macOS preferences:

```yaml
macos_defaults:
  - domain: NSGlobalDomain
    key: AppleShowAllExtensions
    type: bool
    value: true
```

Preferences run as the workstation user; some applications require a restart to
observe them. The example desktop opts into the built-in application firewall via
`manage_macos_firewall`. Other hosts default to unmanaged.
Vendor installers may register their own background agents. The optional container
role installs tools only; start a VM explicitly with `colima start`. The role links Compose and Buildx into
the user’s Docker CLI plugin directory. Ubuntu's Vagrant/libvirt test harness and
`gocryptfs` are not automatically replaced.

## Standalone dotfiles and Brewfiles

The standalone starter for tarball installs lives in `home/`, selected by `.chezmoiroot`.
It configures Neovim as the terminal and Git editor and uses Zed for visual
editing when its CLI is available. On the Mac, preview the checkout before
taking ownership of existing shell, Git or Zed files:

```sh
chezmoi --source "$PWD" diff
chezmoi --source "$PWD" apply
```

Merge any existing preferences during that handoff. Enabling Ansible's
chezmoi integration automatically hands the login profile to chezmoi. For
manual-only chezmoi use, set `base_configure_shell: false` in inventory.
Git identity and signing choices remain in the user's Git configuration. To
use the 1Password SSH agent, enable it in the app and add
`Include ~/.ssh/config.d/1password.conf` after any host-specific entries
in a final `Host *` block in the existing SSH configuration. Check the result with `ssh -G macos`.
For AI tools, use browser sign-in or run an individual command with its own
provider reference, for example
`ANTHROPIC_API_KEY='op://Private/Anthropic/api_key' op run -- claude`.
Adjust the vault and item to match your account.

For the **Brewfile-only alternative** on a Mac using upstream Homebrew, run
`./scripts/bootstrap-local.sh` from this checkout. It checks prerequisites,
installs the compatible entries in the standalone Brewfile and displays the dotfile
diff. Rerun the script to restore a missing package. Use the Ansible workflow
on compatibility Macs.

For the optional local DevOps tools, run `./scripts/bootstrap-local.sh --devops`.
This installs both `Brewfile.devops` and `Brewfile.kubernetes`. Use
`./scripts/bootstrap-local.sh --kubernetes` for just the Kubernetes group alongside the baseline.
The desktop example enables the Kubernetes group in inventory. Edit `kubernetes_tools_packages`
in `group_vars/all.yml` and run `ruby scripts/generate-brewfile.rb` to regenerate the manifest.
The shared `onepassword_enabled` default controls the DevOps manifest's 1Password CLI entry.

Edit `base_cli_packages` and `workstation_desktop_casks` in
`group_vars/all.yml` to change the shared workstation baseline. Run
`ruby scripts/generate-brewfile.rb` after an edit. The checked-in Brewfile
works directly with Homebrew Bundle, and `make test` checks that it matches
the shared lists. Inventory-specific extras and Intel compatibility substitutions
apply only to Ansible deployments.

## Practices to adopt

| Reference | Application here |
| --- | --- |
| [Geerling's Mac playbook](https://github.com/geerlingguy/mac-dev-playbook) | Keep tagged runs and use inventory overrides for host-specific choices. The shared playbook can then serve both local and SSH targets. |
| [Chad Mayfield's Brewfile](https://gist.github.com/chadmayfield/ada07e4e506d7acd577a665541a70c9b) | Record why an unusual package or tap is needed beside its declaration. In this repo the GPG cask and pinned compatibility formulae benefit most from that context. |
| [Henry Catalinismith's Brewfile](https://gist.github.com/henrycatalinismith/ea754f2f6cf5bf49e90f5b0eac7e021c) | For a local-only profile, keep formulae and casks in a readable, standalone manifest that can be inspected and reapplied independently of a shell hook. Select entries from our workstation requirements. |
| [Axel Quack's dotfiles](https://github.com/axelquack/dotfiles-macos) | Preview home-directory changes with `chezmoi diff`. Apply macOS preferences separately so changing Git or shell settings does not trigger system setup. |
| [J. Soyer's dotfiles](https://github.com/jsoyer/dotfiles) | Choose a base package set first. Make desktop, AI and container tools explicit choices independent of CPU or macOS version. |
| [itxDeeni's Mac setup](https://github.com/itxDeeni/mac-dev-setup) | Detect existing prerequisites and make first-run steps resumable. After requesting Command Line Tools, give the operator a rerun instruction so cancelling the installer cannot leave bootstrap waiting indefinitely. |
