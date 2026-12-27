# macOS troubleshooting

## SSH works but Ansible cannot find Homebrew

Run `uname -m`, `brew --prefix` and `xcode-select -p` on the Mac as the
target user. Compare the prefix with the inventory. Apple Silicon normally
uses `/opt/homebrew` and Intel uses `/usr/local`. Check the selected host
with `make ping` using the same `TARGET` as the deployment. See the
[Mac mini setup](mac-mini.md) for first login and installer prompts.

## Optional RustDesk remote desktop

Add these settings to the target's private host variables if you want
[the RustDesk cask](https://formulae.brew.sh/cask/rustdesk).

```yaml
workstation_install_gui_apps: true
gui_install_rustdesk: true
```

Review the entire desktop selection with `make check ARGS='--tags gui'`
before `make apply ARGS='--tags gui'`. Enabling the GUI role also installs
the rest of that profile. Turn the switch off to stop managing the cask.
Existing applications stay installed.

Open RustDesk from the signed-in Mac desktop. Follow the
[macOS setup guide](https://rustdesk.com/docs/en/client/mac/) to allow
screen recording for viewing and Accessibility for remote control if
needed. Review any input monitoring requests separately. Ansible leaves
permissions, unattended access and passwords to the operator.

## Tailscale is open but the terminal cannot find it

Open the standalone app, approve the VPN configuration and sign in.
Check `command -v tailscale`. If missing, try the bundled client.

```sh
/Applications/Tailscale.app/Contents/MacOS/Tailscale status
```

Use the app's CLI integration where available. Avoid installing a second
daemon. See the [Tailscale CLI guide](https://tailscale.com/kb/1080/cli).
Keep device names and network addresses out of issue reports.

## OrbStack and Ubuntu guests

Launch OrbStack once and finish the macOS prompts. Check `docker context ls`
and `docker version`. Check for an old `DOCKER_HOST` override before switching
contexts. Keep Colima disabled when using the OrbStack profile.

A Linux VM is optional. Check `orb list` for an existing guest first.
To create and enter a separate [Ubuntu machine](https://docs.orbstack.dev/machines/),
run the following on the Mac.

```sh
orb create ubuntu dev-ubuntu
orb -m dev-ubuntu
```

## A second run still changes files

Repeat the preview with the same inventory and tags. Check `chezmoi status`
on the target before editing shell files. Keep machine-specific overrides
in local files. Avoid posting diffs that contain credentials or hostnames.

## Ansible Galaxy is unavailable

Run `make install-requirements` after preparing the controller. If Galaxy
fails, the installer checks that the entire collection list still matches
the reviewed pin. It downloads the corresponding community.general release
commit from GitHub, verifies SHA-256 and installs the local source offline.
A checksum mismatch stops installation. When changing the collection pin,
review the release commit and archive checksum in
[`scripts/install-collections.py`](../scripts/install-collections.py) together.
