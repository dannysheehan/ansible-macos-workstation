# Disposable workstation tests

Use a trusted checkout. Run `make setup` once for the controller suite.
The plan commands need only Python 3.9+ and Make. They print the platform,
provider, target and profile without contacting a runtime or creating anything.

```zsh
make test-runner
make test
make integration-plan
make e2e-plan PROFILE=developer
```

`make test-runner` checks selection, failure handling and cleanup with simulated
providers. `make test` also runs the controller suite. The provisioning commands
below download packages and run privileged tasks **inside disposable guests**.
They copy tracked deployment files including working tree edits, plus the test
fixtures. Stage new role files to include them. Each guest gets a fresh local
inventory. Do not use private data in tracked files. The runner leaves out
`.git`, private inventories, `Makefile.local`, controller environments and SSH
agent sockets. Use a trusted local configuration because Make reads overrides
before invoking any target.

The guest runs doctor, plan, check, apply and a second apply. The second recap
must show zero changes and failures. Integration verifies the result immediately.
E2E verifies it before shutdown and again after boot. A failing guest or failed cleanup fails the
command. Check the printed temporary target name if an external interruption
prevents cleanup. Never remove a template or an unrelated machine.

## Prepare a local macOS template

Both local provisioning commands use [Tart](https://tart.run/quick-start/)
on Apple Silicon. The existing GitHub macOS workflow provisions its own
disposable hosted runner independently.

1. Install Tart using the upstream instructions. Prepare a trusted, clean
   Apple Silicon macOS 15+ image with the Tart Guest Agent running at boot,
   Apple Command Line Tools and native Homebrew. Use a dedicated test user
   with noninteractive sudo **only inside the disposable VM**. Leave personal
   accounts, credentials and shared folders out of the image.
2. Name the local template `workstation-base` or set `BOX` to its local name.
   While it is running, check the agent and prerequisites from the host.
   The model should start with `VirtualMac` and the user must be non-root.

   ```zsh
   tart exec workstation-base /usr/bin/id -u
   tart exec workstation-base /usr/sbin/sysctl -n hw.model
   tart exec workstation-base /usr/bin/xcode-select -p
   tart exec workstation-base /opt/homebrew/bin/brew --version
   tart exec workstation-base /usr/bin/sudo -n true
   tart stop workstation-base
   ```

3. Keep enough free space for the clone, packages and updates. Run the plan
   and then the corresponding test.

```zsh
make integration-plan BOX=workstation-base
make integration BOX=workstation-base
make e2e-plan PROFILE=developer
make e2e PROFILE=developer
```

The runner verifies a local image exists, clones it, starts the clone without
graphics or clipboard sharing, and sends the test files through the agent.
It never mounts the checkout. It installs uv in the clone if needed and uses
the repository setup with Python 3.13. E2E stops and boots the same clone
before verification. The runner deletes the clone after each test.

## Profiles

The default `minimal` provisions the base CLI. `developer` adds Git, Go and
development checks. `devops` selects IaC tools, `security` selects security
utilities and `kubernetes` enables kubectl, Helm and Helm Diff. `desktop`
exercises GUI packages and a Finder preference. `vagrant` exercises the
native cask installation. `full` combines these selections. Profiles leave
firewall management and personal dotfile reconciliation disabled. Check
GUI permissions and interactive sign-in separately.
