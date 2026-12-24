#!/bin/zsh
# Notarize a Developer ID build, then package the approved app in a notarized disk image.
# Credentials stay in the keychain. See docs/RELEASING.md for the one-time setup.
set -euo pipefail
cd "${0:A:h}/.."
app="${1:-$PWD/build/Foldbar.app}"
out="${2:-$PWD/build}"
function stop() { echo "$1" >&2; exit 1; }

[[ -d "$app" && "${app:t}" == Foldbar.app ]] || stop "Run ./build.sh first or supply an absolute path to Foldbar.app."
app="${app:A}"
codesign --verify --deep --strict "$app" || stop "The app’s signature is damaged. Build it again."
details="$(codesign -dvv "$app" 2>&1)"
identity="$(sed -n 's/^Authority=\(Developer ID Application: .*\)$/\1/p' <<< "$details")"
[[ -n "$identity" ]] || stop "This app has no Developer ID signature. Set FOLDBAR_SIGN_IDENTITY, then run ./build.sh."
grep -q '^CodeDirectory .*flags=[^ ]*runtime' <<< "$details" || stop "This app was signed without the hardened runtime. Build it again."
grep -q '^Timestamp=' <<< "$details" || stop "This signature has no trusted timestamp. Build it again while online."
[[ -n "${FOLDBAR_NOTARY_PROFILE:-}" ]] || stop "Set FOLDBAR_NOTARY_PROFILE to the name of your notarytool keychain profile."
command -v dmgbuild >/dev/null || stop "Install dmgbuild in a virtual environment. See CONTRIBUTING.md."
mkdir -p "$out"
out="${out:A}"
[[ ! -e "$out/Foldbar.dmg" && ! -e "$out/Foldbar.dmg.sha256" ]] || stop "Choose an output directory without a Foldbar.dmg in it."
tmp="$(mktemp -d)"
trap 'rm -r "$tmp"' EXIT

# notarytool can exit normally after a rejection, so read the verdict itself.
function notarize() {
    local answer="$tmp/answer.plist" verdict id
    echo "Waiting for Apple to check ${1:t}…"
    xcrun notarytool submit "$1" --keychain-profile "$FOLDBAR_NOTARY_PROFILE" --wait --output-format plist > "$answer" ||
        stop "The submission didn’t finish. Check the profile and your connection, then try again."
    verdict="$(plutil -extract status raw "$answer")" || stop "Couldn’t read Apple’s answer."
    id="$(plutil -extract id raw "$answer")" || id=unknown
    [[ "$verdict" == Accepted ]] ||
        stop "Apple answered “$verdict”. Read why with: xcrun notarytool log $id --keychain-profile <your profile>"
}
function staple() {
    xcrun stapler staple "$1"
    xcrun stapler validate "$1"
}

ditto -c -k --keepParent "$app" "$tmp/Foldbar.zip"
notarize "$tmp/Foldbar.zip"
staple "$app"
spctl --assess --type execute "$app" || stop "Gatekeeper still rejects the app."

# Package the stapled app, so a copy dragged out of the image opens offline too.
./packaging/dmg.sh "$app" "$tmp/image"
dmg="$tmp/image/Foldbar.dmg"
codesign --sign "$identity" --timestamp "$dmg"
notarize "$dmg"
staple "$dmg"
spctl --assess --type open --context context:primary-signature "$dmg" || stop "Gatekeeper still rejects the disk image."

# Signing and stapling changed the image, so the earlier checksum no longer applies.
cd "$tmp/image"
shasum -a 256 Foldbar.dmg > Foldbar.dmg.sha256
mv Foldbar.dmg Foldbar.dmg.sha256 "$out/"
echo "Notarized the app and $out/Foldbar.dmg"
