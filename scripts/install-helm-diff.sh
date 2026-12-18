#!/bin/bash
set -euo pipefail
if helm diff version >/dev/null 2>&1; then
  exit 0
fi
case "$(uname -m)" in
  arm64) arch=arm64 ;;
  x86_64) arch=amd64 ;;
  *) echo "Unsupported Mac architecture" >&2; exit 1 ;;
esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fingerprint=C5645EF47482257A1F806D2BEA17A2A206AFF8CD
curl --fail --silent --show-error --location https://github.com/databus23.gpg -o "$work/keys.asc"
gpg --batch --homedir "$work" --import "$work/keys.asc"
gpg --batch --homedir "$work" --export "$fingerprint" > "$work/trusted.gpg"
test -s "$work/trusted.gpg"
helm plugin install "https://github.com/databus23/helm-diff/releases/latest/download/helm-diff-macos-$arch.tgz" --keyring "$work/trusted.gpg"
helm diff version
