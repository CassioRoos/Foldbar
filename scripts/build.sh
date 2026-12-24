#!/bin/zsh
# FOLDBAR_SIGN_IDENTITY picks a Developer ID certificate. Without it the app is signed ad hoc.
set -eu
cd "${0:A:h}/.."
out="${1:-$PWD/build}"
mkdir -p "$out"
out="${out:A}"
bundle="$out/Foldbar.app"

# Replace only an intact Foldbar build. Its signature shows that nothing was added since.
if [[ -e "$bundle" || -L "$bundle" ]]; then
    if [[ -L "$bundle" ]] || ! codesign --verify --strict \
        -R='identifier "io.github.CassioRoos.Foldbar"' "$bundle" 2>/dev/null; then
        echo "$bundle isn’t an intact Foldbar build. Move it away, then build again." >&2
        exit 1
    fi
fi

tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT
fresh="$tmp/Foldbar.app"
mkdir -p "$tmp/Foldbar.iconset" "$fresh/Contents/MacOS" "$fresh/Contents/Resources"
swift scripts/Icon.swift "$tmp/Foldbar.iconset"
iconutil -c icns "$tmp/Foldbar.iconset" -o "$fresh/Contents/Resources/Foldbar.icns"
cp Resources/Info.plist "$fresh/Contents/Info.plist"
cp LICENSE "$fresh/Contents/Resources/LICENSE"
cp Resources/after-job "$fresh/Contents/Resources/after-job"
source scripts/sources.sh
swiftc -swift-version 6 -O -whole-module-optimization "$appSources[@]" -o "$fresh/Contents/MacOS/Foldbar"

# A trusted timestamp needs a real identity. Ad hoc builds stay identical from one run to the next.
identity="${FOLDBAR_SIGN_IDENTITY:--}"
signing=(--force --options runtime --sign "$identity")
if [[ "$identity" != - ]]; then signing+=(--timestamp); fi
codesign "$signing[@]" "$fresh"
codesign --verify --strict "$fresh"

if [[ -e "$bundle" ]]; then mv "$bundle" "$tmp/previous.app"; fi
if ! mv "$fresh" "$bundle"; then
    if [[ -e "$tmp/previous.app" && ! -e "$bundle" ]]; then mv "$tmp/previous.app" "$bundle"; fi
    exit 1
fi
