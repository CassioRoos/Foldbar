#!/bin/zsh
# Package an existing app so the DMG and ZIP can ship the exact same build.
set -euo pipefail
cd "${0:A:h}/.."
app="${1:-$PWD/build/Foldbar.app}"
out="${2:-$PWD/build}"
if [[ ! -d "$app" || "${app:t}" != Foldbar.app ]]; then
    echo "Run ./build.sh first or supply an absolute path to Foldbar.app." >&2
    exit 1
fi
if ! command -v dmgbuild >/dev/null; then
    echo "Install dmgbuild in a virtual environment. See CONTRIBUTING.md." >&2
    exit 1
fi
app="${app:A}"
codesign --verify --deep --strict "$app"
mkdir -p "$out"
out="${out:A}"
if [[ -e "$out/Foldbar.dmg" || -e "$out/Foldbar.dmg.sha256" ]]; then
    echo "Choose an empty output directory to avoid replacing an existing release." >&2
    exit 1
fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
swift packaging/Background.swift "$tmp"
dmgbuild -s packaging/settings.py -D app="${app:A}" -D background="$tmp/background.png" \
    "Foldbar" "$tmp/Foldbar.dmg"
cd "$tmp"
hdiutil verify Foldbar.dmg
# Verify the copy a friend would get after dragging from the disk image.
mkdir mounted staged
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$tmp/mounted" Foldbar.dmg
trap 'hdiutil detach "$tmp/mounted" && rm -rf "$tmp"' EXIT
[[ "$(readlink mounted/Applications)" == /Applications ]]
ditto mounted/Foldbar.app staged/Foldbar.app
codesign --verify --deep --strict staged/Foldbar.app
diff -rq "$app" staged/Foldbar.app
hdiutil detach "$tmp/mounted"
trap 'rm -rf "$tmp"' EXIT
shasum -a 256 Foldbar.dmg > Foldbar.dmg.sha256
mv Foldbar.dmg Foldbar.dmg.sha256 "$out/"
