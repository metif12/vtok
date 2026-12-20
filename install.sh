#!/bin/sh
# Install the latest vtok release for Linux or macOS.
# Usage: curl -fsSL https://raw.githubusercontent.com/metif12/vtok/main/install.sh | sh
# VTOK_INSTALL_DIR overrides the install directory.
set -eu

os=$(uname -s)
case "$os" in
	Linux) asset=vtok-linux ;;
	Darwin) asset=vtok-macos ;;
	*)
		echo "install.sh: unsupported operating system: $os" >&2
		echo "On Windows use install.ps1." >&2
		exit 1
		;;
esac

dir=${VTOK_INSTALL_DIR:-$HOME/.local/bin}
mkdir -p "$dir"

url="https://github.com/metif12/vtok/releases/latest/download/$asset"
tmp="$dir/.vtok-download.$$"
trap 'rm -f "$tmp"' EXIT HUP INT TERM

echo "downloading $url"
if command -v curl >/dev/null 2>&1; then
	curl -fsSL "$url" -o "$tmp"
elif command -v wget >/dev/null 2>&1; then
	wget -q "$url" -O "$tmp"
else
	echo "install.sh: need curl or wget" >&2
	exit 1
fi

chmod +x "$tmp"
mv "$tmp" "$dir/vtok"
trap - EXIT HUP INT TERM

echo "installed $dir/vtok"
"$dir/vtok" version
case ":$PATH:" in
	*":$dir:"*) ;;
	*) echo "Add $dir to PATH to run vtok by name." ;;
esac
