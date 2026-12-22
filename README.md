# macOS DevOps Workstations

See [optional CLI, Git, security, IaC, networking and container tools](docs/workstation-tools.md) for per-host profiles, prerequisites and upgrades.

Provision a Mac locally or over SSH with Ansible and Homebrew. The baseline
installs Git tooling, Zsh plugins, Neovim, chezmoi and terminal utilities.
Desktop apps, cloud tools, Kubernetes, containers, macOS preferences and
dotfiles deployment are optional. No personal GitHub account is required.

## Start here

| Situation | Guide |
| --- | --- |
| New Mac, running locally | Quick start below |
| Work Mac without a Git checkout | [Transfer a tarball and run locally](docs/reference.md#bootstrap-a-work-macbook-from-a-tarball) |
| Remote Mac | [Controller access and private inventory](docs/bootstrap.md) |
| Apple Silicon desktop example | [Mac mini checklist](docs/mac-mini.md) |
| Remote desktop, Tailscale or OrbStack | [Troubleshooting](docs/troubleshooting.md) |
| Intel or older macOS | [Compatibility and limitations](docs/reference.md#intel-and-older-macos-compatibility) |

## Local quick start

Use a normal user on macOS 13 or newer with Command Line Tools and native
[Homebrew](https://brew.sh/). Run `xcode-select --install` if needed.
Read [prerequisites](docs/reference.md#prerequisites) for controller Python,
package installers and sudo. From the repository root run the following.

```sh
./scripts/bootstrap-local.sh --ansible
export TARGET=inventory/local
make target-ping
make target-check
```

Review the preview, including shell changes, before deploying.

```sh
make target-apply
make smoke INVENTORY="$TARGET"
make target-check
```

For an SSH controller with Python 3.12+ and uv, run `make setup` instead of
the local bootstrap. Copy [remote.ini](inventory/examples/remote.ini) to
`inventory/private/remote.ini` and edit the address and user. Set `TARGET`
to this file for the commands above. The original `make check` and `make apply`
use `INVENTORY` and default to the `macos` SSH alias. Never run Homebrew as root.

## Customize and maintain

- [Personal and work Git identities](docs/bootstrap.md#5-choose-a-git-author-and-optional-signing-key) covers email privacy, signing keys and a disposable verification test.
- [Bootstrap sequence](docs/bootstrap.md) covers separate keys for SSH access and GitHub, author identity, commit signing and your own chezmoi source.
- [Configuration reference](docs/reference.md) covers feature flags, updates, Socket Firewall and the optional bundled dotfiles example.
- [AI tools](roles/ai_tools/README.md) documents `make ai-check AI_INVENTORY="$TARGET"` and explicit upgrades.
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
