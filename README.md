# macOS DevOps Workstations

See [optional CLI, Git, security, IaC, networking and container tools](docs/workstation-tools.md) for per-host profiles, prerequisites and upgrades.

Provision a Mac locally or over SSH with Ansible and Homebrew. The baseline
installs Git tooling, Zsh plugins, Neovim, chezmoi and terminal utilities.
Desktop apps, cloud tools, Kubernetes, containers, macOS preferences and
dotfiles deployment are optional. No personal GitHub account is required.

Contributors can [enable local Git checks](CONTRIBUTING.md#local-hooks) in a trusted checkout.

## Start here

| Situation | Guide |
| --- | --- |
| Test in disposable guests | [Integration and end-to-end testing](docs/testing.md) |
| Choose software and feature switches | [Annotated host configuration](inventory/examples/all-options.yml) |
| New Mac, running locally | Quick start below |
| Work Mac without a Git checkout | [Transfer a tarball and run locally](docs/reference.md#bootstrap-a-work-macbook-from-a-tarball) |
| Remote Mac | [Controller access and private inventory](docs/bootstrap.md) |
| Apple Silicon desktop example | [Mac mini checklist](docs/mac-mini.md) |
| Remote desktop, Tailscale or OrbStack | [Troubleshooting](docs/troubleshooting.md) |
| Intel or older macOS | [Compatibility and limitations](docs/reference.md#intel-and-older-macos-compatibility) |

## Existing deployments

Kubernetes clients now require `kubernetes_tools_enabled: true` even if
`cli_tools_enabled` is set. Existing installations are left in place.
For new profiles use the shared `iac`, `security` and `media` groups for
Terraform and Vault, Trivy and FFmpeg respectively. The original CLI
and media settings still work. Avoid selecting the same tool twice.

## Local quick start

**Intel Macs as targets:** The locked cryptography package has no Intel
macOS wheel. Run setup on an Apple Silicon or Linux controller and manage
the Intel Mac over SSH. See [remote setup](docs/bootstrap.md).

**Upgrading an existing checkout?** Make defaults to the computer running
the command. Previously `make apply` targeted the `macos` SSH alias. Check
`make inventory` before applying. Use `TARGET=inventory/hosts` for the old SSH alias.

On the Mac, sign in as the workstation user. Install Command Line Tools
with `xcode-select --install` if needed and finish the
[Homebrew setup](https://brew.sh/), including shell setup. Confirm
`xcode-select -p` and `brew --prefix` work. Remote Login is optional.

```sh
mkdir -p ~/PROJECTS
git clone https://github.com/dannysheehan/ansible-macos-workstation.git ~/PROJECTS/ansible-macos-workstation
cd ~/PROJECTS/ansible-macos-workstation
./scripts/bootstrap-local.sh --ansible
```

The script prepares uv, the Ansible environment and a local connection.
For a Mac mini, review [the desktop profile](docs/mac-mini.md) before
previewing. If migrating, copy your existing Mac settings into
`inventory/host_vars/localhost.yml` in this checkout. Keep SSH addresses
and controller-specific options out of this file.

If you already cloned the project, skip the clone and run setup from
the existing directory. Make uses the project virtual environment directly.
No global Ansible installation or GitHub login is needed.

### Choose optional tools

Follow the [worked example](docs/workstation-tools.md#configure-a-workstation)
to select tools from [all-options.yml](inventory/examples/all-options.yml).
Ansible reads the host file beside your selected inventory. Editing the
example alone leaves your workstation unchanged.

### Preview and apply

```sh
make inventory
make doctor
make plan
make check
```

Expect only `localhost` for a local install. Review the package list and
shell changes. Use `make apply ARGS="-K"` to enter the target user's sudo password
once for privileged cask installers and the optional firewall task. Homebrew
runs as your regular user.

```sh
make apply
make smoke
make check
```

### Choose a persistent target

The default inventory is `inventory/local`. Store local feature flags in
`inventory/host_vars/localhost.yml`. For a different inventory, create a
trusted, Git-ignored `Makefile.local` beside the Makefile with one line
pointing at an existing inventory.

```makefile
TARGET := inventory/private/remote.ini
```

Ansible loads host variables beside the inventory, so a private inventory
uses `inventory/private/host_vars/HOST.yml`. Use the inventory alias for HOST.
Keep passwords out of both files. `Makefile.local` runs as Make code. A saved `TARGET :=` takes
precedence over an exported TARGET. AI commands follow a saved or explicit
TARGET even if AI_INVENTORY was exported earlier. To override just the AI
target, pass `AI_INVENTORY=path` on the Make command line. Use the command
line for a one-off run.

A command-line target overrides the saved selection. For a
[remote workstation](docs/bootstrap.md#2-establish-ssh-access-from-the-controller),
check the host before deploying.

```sh
make inventory TARGET=inventory/private/remote.ini
make check TARGET=inventory/private/remote.ini
```

Use `make doctor` to confirm the selected inventory after reopening a terminal.
AI, cluster and extras commands follow the same target. Remove old
`TARGET`, `INVENTORY` and `AI_INVENTORY` exports when switching to this
workflow. The older `make target-*` aliases and explicit inventory overrides
still work. `make identity-key` always runs on the current computer.

### After the first install

Use a new terminal for Zsh. Keep your original session open until the new
one works. If using your own dotfiles, set up GitHub SSH access, select
the correct chezmoi profile, and review `chezmoi diff` before applying.
Check `chezmoi verify` and your Git author in a real checkout.

For optional assistants and Socket Firewall, set `ai_tools_enabled: true`
and `socket_firewall_enabled: true` in the selected host file. Review
the tool list first. A full apply installs the enabled tools. Use
`make ai-verify` and check `alias uv npm` in a fresh Zsh terminal.
If chezmoi owns your shell, include the Socket loader in its Zsh template.
Upgrades are explicit. Preview them with `make ai-upgrade ARGS=--check`.

## Check the two playbooks for drift

After `make setup`, run `make parity` if the other workstation repository is
checked out alongside this one. Use `make parity PEER=/path/to/other/checkout`
for a different location. This optional offline check compares shared commands,
role files, Socket aliases, client selections, package groups, controller
requirements and CI test coverage. It reports differences without reading
private inventories or executing code from the other checkout. Native package
managers, WSL and Mac-only integrations are outside this comparison.
The Ubuntu repository also runs this check weekly against both main branches.

## Customize and maintain

- [Personal and work Git identities](docs/bootstrap.md#5-choose-a-git-author-and-optional-signing-key) covers email privacy, signing keys and a disposable verification test.
- [Bootstrap sequence](docs/bootstrap.md) covers separate keys for SSH access and GitHub, author identity, commit signing and your own chezmoi source.
- [Configuration reference](docs/reference.md) covers feature flags, updates, Socket Firewall and the optional bundled dotfiles example.
- [AI tools](roles/ai_tools/README.md) documents `make ai-check` and explicit upgrades.
- [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)

Upgrading an older checkout? Back up `inventory/mac-mini` and custom
`host_vars` before pulling. Use [desktop](inventory/examples/desktop.yml)
or [compatibility desktop](inventory/examples/compat-desktop.yml) as a starting
point for `inventory/private/host_vars/HOST.yml`. Run `make syntax`, `make lint`
and `make test` for offline development checks after setup.

## Optional Kubernetes and GitOps clients

Follow the [client guide](docs/cluster-tools.md) to choose Kubernetes tools,
Argo CD, Flux, SOPS, age, Cilium, Hubble, Rollouts and Workflows.
Use `make cluster-check` before `make cluster-install` with your chosen TARGET.

### Local inference on Apple Silicon

The optional [oMLX role](roles/omlx/README.md) installs the native app and can
manage a loopback-only server. It leaves model downloads and client credentials
to the owner. Existing AI clients keep their normal providers.

## AI-assisted maintenance

The maintainer uses AI tools to help maintain this project, including its
documentation. The maintainer decides which changes to merge and remains
responsible for the project.
