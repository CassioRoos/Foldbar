# Release checklist

[Home](../README.md) · [Packaging](../CONTRIBUTING.md#package-the-drag-to-applications-download) · [Changelog](../CHANGELOG.md)

## 1. Prepare

- [ ] Set the version and raise the build number in [Info.plist](../Resources/Info.plist).
- [ ] Date the entry in the [changelog](../CHANGELOG.md).
- [ ] Run `./test.sh`, `./build.sh`, `python3 scripts/check-docs.py` and `git diff --check`. Wait for GitHub Actions to pass.
- [ ] Update screenshots that no longer match. Use sample data.

## 2. Check by hand

Tests can’t see these. Use the built app and a trackpad.

- [ ] Fold and unfold beside a full-screen app, with an auto-hidden menu bar and on a second display.
- [ ] Put the Mac to sleep and wake it. Check folding, stats, Keep Awake and gestures.
- [ ] Try a button, a symbol and both edges on the built-in trackpad, in Practice and in Live.
- [ ] Use Settings and the arrow with VoiceOver.
- [ ] Look at every page in light mode and dark mode.
- [ ] Update over the previous release. Settings, assignments and the gesture mode should stay.

## 3. Sign and package

**Without a Developer ID**, follow the [packaging steps](../CONTRIBUTING.md#package-the-drag-to-applications-download). Keep the Open Anyway steps in the README.

**With a Developer ID**, save your notarization credentials in the keychain once. The command asks for them, so nothing ends up in a file or your shell history.

```sh
xcrun notarytool store-credentials foldbar
```

Then build, notarize and package. Use a Terminal window where `dmgbuild` is installed.

```sh
export FOLDBAR_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
export FOLDBAR_NOTARY_PROFILE=foldbar
./build.sh
./packaging/notarize.sh
```

[notarize.sh](../packaging/notarize.sh) sends the app and the disk image to Apple, waits, staples both and writes the checksum. It refuses an ad hoc build. It hasn’t been run with a real certificate yet, so check its first result carefully.

- [ ] Make the ZIP from the same app, after stapling. `ditto -c -k --keepParent build/Foldbar.app build/Foldbar-X.Y.Z-macOS-arm64.zip`

## 4. Publish

- [ ] Tag the release `vX.Y.Z` and nothing else, for example `v2.9.1`. The update check rejects a tag with a suffix, such as `v2.9.1-beta`. Don’t mark it as a draft or prerelease.
- [ ] Attach the DMG, the ZIP and their checksums.
- [ ] Download the DMG in a browser on another Mac and follow the README from the first step.
- [ ] Update the download links and the pinned SHA-256 in the [README](../README.md), and the links in the [tour](TOUR.md). Remove the notes there and in the [guide](GUIDE.md) that say the version isn’t released yet.
- [ ] Choose **Check for Updates…** in the previous version, from 2.9.1 on, and open the link it shows.
