# Changelog

## Unreleased

- Install Ansible collections only from upstream Git repositories pinned to
  release-tag commit SHAs. Stop using Ansible Galaxy.
- Let Renovate manage dependency updates and add a CI guard for unpinned
  collections, Actions and container images.
- Add disposable integration and end-to-end runners with read-only test plans.

- Add the optional `go` group for Go, gopls and Delve.
- Add a controller and workstation bootstrap guide, example inventories and
  explicit inventory selection with `target-ping`, `target-check` and `target-apply`.
- Add local interactive GitHub key setup and an optional Ansible identity audit.
- Separate local inventory from distributed examples. Back up legacy machine
  files before updating an existing checkout.
- Move the optional desktop selections into inventory/examples. Preserve existing inventory/mac-mini and host_vars files locally before updating.
