# Optional workstation tools

## Configure a workstation

After setup, open [all-options.yml](../inventory/examples/all-options.yml)
to see the package groups, AI agents, cluster clients and platform settings.
The template starts with empty extras and AI lists. A full play still
installs the base workstation. Use the same inventory for every command.

| Where you run Ansible | TARGET | File to edit |
| --- | --- | --- |
| On the Mac | `inventory/local` | `inventory/host_vars/localhost.yml` |
| On an SSH controller | Your private inventory file | `inventory/private/host_vars/HOST.yml` |

For SSH, replace `HOST` with the inventory alias. Keep the file on the
controller. A local Mac setup needs no private SSH inventory.

### Start a local profile

Run these commands from the repo root for the default local inventory.
If you already have a profile, skip the copy and
edit the file from the table. Keep existing settings when merging changes.

```sh
mkdir -p inventory/host_vars
cp -n inventory/examples/all-options.yml inventory/host_vars/localhost.yml
chmod 600 inventory/host_vars/localhost.yml
git check-ignore inventory/host_vars/localhost.yml
nano inventory/host_vars/localhost.yml
```

### Select tools and verify the plan

For example, to install delta, lazygit, tea and development checks,
uncomment the `git`, `gitea` and `dev_checks` lines inside
`workstation_tools_groups`. Keep the commas. The short form is equivalent.

```yaml
workstation_tools_groups: [git, gitea, dev_checks]
```

Keep one copy of the key. Add to existing lists because a host list replaces
inherited choices. Save your changes. Set `target` once in the same shell,
using the inventory from the table.

```sh
# Local Mac
target=inventory/local
```

Check which host and packages Ansible selected.

```sh
make inventory TARGET="$target"
make plan TARGET="$target"
make extras-check TARGET="$target"
```

Expect only the intended host. Look for all three groups under `extras` in
the plan. If the list is empty, check the inventory directory and host alias
before proceeding. After reviewing the preview, install and check again.

```sh
make extras-install TARGET="$target"
make extras-check TARGET="$target"
```

On the workstation run `tea --version` and `actionlint -version`.
For other sections use `make cluster-check` or `make ai-check` with the
same target. Standalone AI commands use `ai_tools_selected` even when
`ai_tools_enabled` is false in the full play. Review the list first.

## Go development

Add `go` to your existing `workstation_tools_groups` list. For Go alone use
`workstation_tools_groups: [go]`. This selects the Homebrew formulae `go`, `gopls` and `delve`.

```zsh
make extras-check
make extras-install
go version
gopls version
dlv version
```

Preview updates with `make extras-upgrade ARGS=--check` and apply them with
`make extras-upgrade`. These commands cover all selected groups.

Each project tracks its dependencies in `go.mod` and checksums in `go.sum`.
Run `go test ./...` from the module root without activating a virtual environment.
With [automatic toolchain selection](https://go.dev/doc/toolchain), Go 1.21+
can download a newer compiler when a project requires one. Check
`go env GOTOOLCHAIN` and compare `go version` inside the project with
`GOTOOLCHAIN=local go version` to see which compiler is active. The first
download needs network access. Editor and debugger versions still follow
the package manager and may lag behind the project's compiler.

## Group reference

Choose groups in `inventory/host_vars/localhost.yml` for the default inventory
or `inventory/private/host_vars/HOST.yml` for a private inventory.
For a minimal development check setup select `workstation_tools_groups: [dev_checks]`.
Add `dev_checks` to any existing selection to preserve other groups.
Homebrew supplies Python through the python formula. Use the Homebrew python3 when another interpreter comes first on PATH.
Preview with `make extras-check` and install with `make extras-install`.
On the target check `python3 --version`, `shellcheck --version` and `gitleaks version`.

All groups default to off. Select just `[git]` for example, or combine groups as shown below.

```yaml
workstation_tools_groups: [cli, git, security, iac, network, containers, dev_checks]
socket_firewall_enabled: true
ai_tools_enabled: true
ai_tools_selected: [opencode, codex, claude, agy, copilot, grok, hermes]
```

| Group | What it adds |
| --- | --- |
| `media` | Convert and inspect audio and video with FFmpeg and download media with yt-dlp. |
| `go` | Install the [Go development tools](#go-development) including gofmt, gopls and Delve. |
| `dev_checks` | Install Python 3.12+, ShellCheck, Gitleaks, pre-commit, Bats and actionlint. [Enable hooks](../CONTRIBUTING.md#local-hooks) per trusted checkout. |
| `cli` | Query JSON and YAML with jq and Mike Farah yq. Search with ripgrep and fd, preview with bat, read Markdown with Glow, inspect resources with btop and dust. Use tmux for persistent sessions, direnv for project environments, just for tasks, xh for HTTP, tealdeer for `tldr`, ShellCheck and shfmt for scripts. Benchmark commands with hyperfine and rerun them with watchexec. |
| `github` | Run selected GitHub Actions locally with act using an existing Docker-compatible engine. |
| `atlassian` | Install the Teamwork Graph CLI (`twg`). Sign in separately on the workstation when needed. |
| `ai_security` | Install NVIDIA SkillSpector with uv to review skill directories. |
| `embedded_desktop` | Install Arduino IDE and Etcher on a graphical workstation. |
| `embedded` | Install esptool and mpremote with uv for ESP and MicroPython boards. |
| `cryptomator` | Install the pinned CLI for this user. With `workstation_install_gui_apps: true`, also install Cryptomator.app via Homebrew. |
| `gitea` | Install `tea` for existing Gitea workflows using [Homebrew](https://formulae.brew.sh/formula/tea). [Gitea retired tea](https://blog.gitea.com/release-of-gitea-cli-1.0.0/) in favour of `gt`. |
| `git` | Inspect changes with delta and stage hunks in lazygit. Git settings stay in your dotfiles. |
| `security` | Scan for secrets with Gitleaks, assess images with Trivy, generate SBOMs with Syft and verify signatures with Cosign. Check project dependencies with OSV-Scanner. Install pre-commit hooks separately in trusted repositories. |
| `iac` | Plan with Terraform or OpenTofu, orchestrate with Terragrunt, check modules with TFLint, generate documentation with terraform-docs, build images with Packer and use Vault. Check playbooks with ansible-lint and yamllint. |
| `network` | Diagnose DNS with dig and doggo, paths with mtr and gping, throughput with iperf3 and traffic with tcpdump. Includes socat, netcat, whois, OpenSSL and grpcurl. Manage ACME certificates with lego. |
| `containers` | Inspect running workloads with lazydocker, layers with Dive and registry images with Skopeo and Crane. Check Dockerfiles with Hadolint. No runtime is installed by this group. |

For example, to test vaults and develop shell scripts, merge the following
groups into the workstation's existing selection.

```yaml
workstation_tools_groups: [dev_checks, cryptomator]
```

Check `cryptomator-cli --version` and `cryptomator-cli list-mounters` after
installation. Intel and Apple Silicon Macs can use the loopback WebDAV
provider and macOS's built-in WebDAV client. The personal dotfiles switch
`manageVault` installs the separate `vault.sh` helper. Vault creation and
mounting are explicit user actions. On a desktop, open Cryptomator from
Applications and add an existing vault if needed. Lock the vault before
switching between the GUI and CLI. Disabling desktop installation leaves
an existing app in place.

Run the base workstation setup before selecting the uv groups. The extras
installer preserves existing Python commands. Use `uv tool upgrade` with
the package name to update a uv-managed command. Keep logins, vault paths
and credentials on the target.

For a self-hosted Gitea instance, add `gitea` to your existing
`workstation_tools_groups`, for example `[git, gitea]`. After installation,
check `tea --version` and use `tea login add` interactively on the target.
Keep the server address and credentials in the local client configuration.

```sh
make extras-check
make extras-install
make extras-check
```

The full play also honors the groups. To update the selected tools explicitly,
preview with `make extras-upgrade ARGS=--check` and run `make extras-upgrade`.
Removing a group stops managing it and leaves installed programs in place.
Review project files before enabling direnv or hooks.

Socket is a separate opt-in. Source `~/.config/socket/aliases.zsh` from interactive
zsh if your dotfiles do not already do so. Check `alias npm uv` in a new terminal.
The aliases cover cargo, pip, pip3, uv, npm and npx. They do not intercept direct
binary calls, scripts or other shells. Remove the source hook to stop using them.

AI tools have their own lifecycle. Use `make ai-check`, `make ai-install`
and `make ai-verify`. Sign in interactively. The installer leaves the Hermes
gateway service disabled on fresh installs. Use `make ai-outdated` for update review.

## macOS

Install Homebrew and Command Line Tools first. The IaC group uses the HashiCorp
tap for Terraform, Vault and Packer and the upstream terraform-linters tap for
the TFLint cask. Review vendor trust prompts. Other tools use Homebrew formulae.
Check `brew info` for keg-only tools such as OpenSSL if the system version
wins on PATH. Extras are independent of the local Brewfile bootstrap and leave
your OrbStack or Colima selection intact. Availability depends on macOS version.

## Optional AI utilities

For [Pi, ccusage and ah](../roles/ai_tools/README.md#pi-local-usage-reports-and-session-search),
use the separate AI commands above. Keep session search opt-in on personal
hosts and check workplace policy before installing log readers.

For the [CodexBar](https://github.com/steipete/CodexBar) menu bar application,
enable both `workstation_install_gui_apps: true` and `gui_install_codexbar: true`
on a supported Mac. The desktop role installs the cask. Launch it manually,
select only the providers you use and review any credential or browser access
requests. Installation grants no provider access through Ansible.

## Reading Markdown

Select the `cli` group to include [Glow](https://github.com/charmbracelet/glow).
Run `glow README.md` to render a local file or `glow -p README.md` to page through it.

The playbook uses the [Homebrew core formula](https://formulae.brew.sh/formula/glow/).
No additional tap is needed.
