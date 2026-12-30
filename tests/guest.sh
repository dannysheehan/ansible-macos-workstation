#!/usr/bin/env bash
# Called through Tart Guest Agent in a disposable clone only.
set -euo pipefail
[[ $0 == /Users/Shared/workstation-*/tests/guest.sh && $EUID != 0 ]] || exit 2
[[ $(uname -m) == arm64 && $(/usr/sbin/sysctl -n hw.model) == VirtualMac* ]] || exit 2
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
export UV_PYTHON=3.13
export ANSIBLE_PYTHON_INTERPRETER="$PWD/.venv/bin/python"
unset MAKEFLAGS MFLAGS MAKEOVERRIDES
export TARGET=inventory/local ARGS="-e @tests/profile.json"
test -s tests/profile.json
case $1 in
  integration|e2e)
    xcode-select -p
    brew --version
    sudo -n true
    command -v uv || brew install uv
    if [[ -x $HOME/.local/bin/sfw ]]; then export SOCKET_FIREWALL=1; fi
    make setup
    make doctor plan check
    make apply
    make apply | tee repeat.log
    grep -Eq '^localhost +: .*changed=0 +unreachable=0 +failed=0' repeat.log
    make smoke ;;
  smoke) make smoke ;;
  *) exit 2 ;;
esac
