# Native oMLX

Use the [upstream macOS app](https://github.com/jundot/omlx/releases/tag/v0.8.7)
on an Apple Silicon Mac with a logged-in desktop. Keep a single server. Stop
any separate Homebrew or Python service first. The role checks the release
digest and developer signature on a fresh install and verifies existing bundles
without upgrading them. It requires write access to /Applications for installation.

1. In a private inventory for one Mac set `omlx_enabled: true`. Run
   `make omlx-check TARGET=inventory/private/local.ini` and then `make omlx-apply`
   with the same TARGET. An existing app stays in place.
2. Open the app manually, set the host to `127.0.0.1` on port 8000, set a unique
   admin key, require authentication, and start the server. Keep that key on
   the server. This policy expects plain HTTP behind SSH and the native CLI
   under `~/.omlx/bin`. Leave TLS-enabled installations unmanaged.
3. Unload any models, set `omlx_configure: true` and repeat check and apply.
   Run `make omlx-verify` with the same TARGET. Without configuration enabled
   verification checks the app alone. Configuration also checks authenticated
   model discovery, anonymous rejection and the listener address.
4. Download a trusted MLX model from the UI. Create one sub-key per client
   and keep each in a password manager. Sub-keys can load and unload models.
   Revoke a lost device's key individually. Use SSH local forwarding from
   127.0.0.1:18000 to 127.0.0.1:8000. Never forward the SSH agent.

Settings apply only on drift. The helper backs up settings under
`~/.omlx/backups/workstation-*`, stops the server, merges reviewed fields and
starts it again. File access stays on the Mac because the files contain keys.
For recovery stop the server, restore the matching settings files with mode
0600 and start it. Check that newly issued or revoked keys still match.

Single-model mode and one concurrent request limit competition for unified
memory. The context cap is 32768 tokens, generation cap 8192, SSD cache 32GB
and idle unload 30 minutes. Keep prefill protection enabled. The default
`omlx_memory_guard_tier: balanced` can reject a large model with HTTP 507.
Try smaller quantizations or free memory first. The optional `aggressive`
tier allows greater memory pressure and swap. Monitor Activity Monitor during
real workloads. This role does not change GPU wiring, system limits or login
items. Avoid sharing the cache or logs as they may contain private data.
