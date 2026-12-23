#!/bin/zsh
set -eu
cd "${0:A:h}/.."
out="${1:-$PWD/build}"
mkdir -p "$out"
out="${out:A}"
bundle="$out/Foldbar.app"
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT
mkdir -p "$tmp/Foldbar.iconset" "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
swift scripts/Icon.swift "$tmp/Foldbar.iconset"
iconutil -c icns "$tmp/Foldbar.iconset" -o "$bundle/Contents/Resources/Foldbar.icns"
cp Resources/Info.plist "$bundle/Contents/Info.plist"
cp LICENSE "$bundle/Contents/Resources/LICENSE"
cp Resources/after-job "$bundle/Contents/Resources/after-job"
source scripts/sources.sh
swiftc -swift-version 6 -O -whole-module-optimization "$appSources[@]" -o "$bundle/Contents/MacOS/Foldbar"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
