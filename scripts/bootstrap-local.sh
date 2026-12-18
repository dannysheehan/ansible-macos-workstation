#!/bin/bash
set -eu
repo_dir=$(cd "$(dirname "$0")/.." && pwd)
socket=false
if [[ ${1:-} == --socket ]]; then
  socket=true
  shift
fi
ansible=false
devops=false
kubernetes=false
case "$#:${1:-}" in
  0:) ;;
  1:--ansible) ansible=true ;;
  1:--devops) devops=true; kubernetes=true ;;
  1:--kubernetes) kubernetes=true ;;
  *) echo "Usage: $0 [--socket] [--ansible | --devops | --kubernetes]" >&2; exit 2 ;;
esac
if [[ $(uname -s) != Darwin ]]; then
  echo 'Run this bootstrap on a Mac.' >&2
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo 'Complete the Command Line Tools installer, then rerun this script.' >&2
  xcode-select --install
  exit 1
fi
case "$(uname -m)" in
  arm64) brew=/opt/homebrew/bin/brew ;;
  x86_64) brew=/usr/local/bin/brew ;;
  *) echo 'Unsupported Mac architecture.' >&2; exit 1 ;;
esac
if [[ $(sysctl -in sysctl.proc_translated) == 1 ]]; then
  echo 'Open a native terminal and rerun this script.' >&2
  exit 1
fi
if [[ ! -x $brew ]]; then
  echo "Install native Homebrew at $brew, then rerun this script." >&2
  exit 1
fi
eval "$("$brew" shellenv)"
if [[ $socket == true ]]; then
  "$repo_dir/roles/base/files/install-socket-firewall.sh"
  mkdir -p "$HOME/.config/socket"
  install -m 0644 "$repo_dir/roles/base/files/socket-aliases.zsh" "$HOME/.config/socket/aliases.zsh"
  export SOCKET_FIREWALL=1
fi
if [[ $ansible == true ]]; then
  if ! command -v uv >/dev/null; then
    "$brew" install uv
  fi
  cd "$repo_dir"
  UV_PYTHON="${UV_PYTHON:-3.13}" make setup
  make bootstrap INVENTORY=inventory/local
  echo 'Ready. From the extracted repository, run:'
  echo '  make check INVENTORY=inventory/local'
  echo '  make apply INVENTORY=inventory/local'
  echo '  make smoke INVENTORY=inventory/local'
  exit 0
fi
"$brew" bundle install --no-upgrade --file="$repo_dir/Brewfile"
if [[ $devops == true ]]; then
  "$brew" bundle install --no-upgrade --file="$repo_dir/Brewfile.devops"
fi
if [[ $kubernetes == true ]]; then
  "$brew" bundle install --no-upgrade --file="$repo_dir/Brewfile.kubernetes"
  "$repo_dir/scripts/install-helm-diff.sh"
fi
chezmoi --source "$repo_dir" diff
printf 'After reviewing the diff, apply with: chezmoi --source %q apply\n' "$repo_dir"
