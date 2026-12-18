#!/bin/bash
# Shared by the pre-Ansible bootstrap and the base role. Update both digests with the release.
set -euo pipefail
version=v1.16.1
[[ $(uname -s) == Darwin ]] || { echo "This installer requires macOS." >&2; exit 1; }
arch=$(uname -m)
case "$arch" in
  arm64) digest=13df606a3eb5ca277f4bd7edd59f68f030c401d305c35e7ebf4a49df9c46bd57 ;;
  x86_64) digest=e3de70acf897947c34003b6bad2cb99096251a6d2b2be3c5b705d542f73e8c21 ;;
  *) echo "Unsupported architecture: $arch" >&2; exit 1 ;;
esac

dir="$HOME/.local/bin"
dest="$dir/sfw"
matches_pin() {
  [[ -f "$1" ]] && [[ $(/usr/bin/shasum -a 256 < "$1") == "$digest  -" ]]
}
if [[ -x "$dest" ]] && matches_pin "$dest"; then
  exit 0
fi
echo "Install Socket Firewall Free $version ($arch)"
if [[ ${1:-} == --check ]]; then
  exit 0
fi
mkdir -p "$dir"
tmp=$(mktemp "$dir/.sfw.XXXXXX")
trap 'rm -f "$tmp"' EXIT
url="https://github.com/SocketDev/sfw-free/releases/download/$version/sfw-free-macos-$arch"
/usr/bin/curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' "$url" -o "$tmp"
matches_pin "$tmp" || { echo "Socket release checksum mismatch." >&2; exit 1; }
chmod 0755 "$tmp"
"$tmp" --help >/dev/null
mv -f "$tmp" "$dest"
