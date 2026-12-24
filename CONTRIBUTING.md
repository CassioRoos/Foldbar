# Your first Foldbar change

Foldbar is a native Mac app. **SwiftUI** describes the screens. **AppKit** connects those screens to the Mac’s menu bar, windows and menus. Start in [Sources/Foldbar](Sources/Foldbar) and pick a feature. The [architecture guide](docs/ARCHITECTURE.md) pairs each feature with its tests. You can use any text editor.

## 1. Get a working copy

Use an Apple silicon Mac running macOS 26. Install Apple’s command line tools if needed with `xcode-select --install`. Check the tools in Terminal.

```sh
swift --version
xcrun --sdk macosx --show-sdk-version
```

The development setup uses Swift 6.2 and a macOS 26 SDK. If you plan to send a pull request, fork the repo on GitHub, then use your fork’s URL in the clone command.

```sh
git clone https://github.com/CassioRoos/Foldbar.git
cd Foldbar
git switch -c clarify-map-hint
./build.sh
```

The build script draws the icon, copies bundle resources, compiles the app files found by [sources.sh](scripts/sources.sh) and signs the result locally. It replaces an earlier Foldbar build and stops if that copy has been changed by hand. Your app is now in **build/Foldbar.app**. Quit another running copy before opening it. Local builds share preferences with other copies of the public app. Export a backup if you want to preserve your setup.

## 2. Change one sentence

Open [Settings.swift](Sources/Foldbar/App/Settings.swift) and find `Touch to preview. Click to edit.` in the array named `notes`. Try replacing it with `Touch the trackpad to preview a zone. Click a tile to edit it.`

The title and helper text both use the selected page number. Search for `notes[model.page]` to see how SwiftUI picks that sentence. Keep the array in its existing order. The sidebar draws the same pages in a different order.

```sh
./build.sh
open build/Foldbar.app
```

Open **Trackpad Map**. Choose **Live** and leave right Command alone so you can read your sentence under the heading. Practice shows its own note there. Switch to **Menu Bar** and back to confirm only the intended page changed. Choose **Practice** again before testing physical gestures. Quit the app before rebuilding it.

## 3. Check your work

```sh
./test.sh
python3 scripts/check-docs.py
git diff --check
git diff -- Sources/Foldbar/App/Settings.swift
```

The root commands are links to [scripts/build.sh](scripts/build.sh) and [scripts/test.sh](scripts/test.sh). Run those scripts directly if your checkout does not preserve symbolic links.

The tests run in parallel. They compile small Swift programs into a temporary directory, sample your Mac’s live readings and briefly create sleep-prevention sessions. They also run the app with a separate preferences domain and event channel. A successful run finishes with exit code 0. A test failure can print a Swift precondition and a source line. Check the first failure in the affected group.

Tests don’t verify every visual detail. For UI changes, check the result on your Mac and attach a screenshot with example data. Avoid sharing full test logs, personal paths, backups or notifications.

## 4. Share a change

```sh
git add Sources/Foldbar/App/Settings.swift
git commit -m "Clarify how to preview and edit a trackpad zone"
```

If you cloned your fork, run `git push -u origin clarify-map-hint` and open a pull request from that branch. Describe what changed, how someone can reproduce it and which checks you ran. Mention anything you could not test.

## Where to go next

- Follow one click from `Foldbar.clicked` in [main.swift](Sources/Foldbar/App/main.swift) to `openDashboard` and then `Dashboard` in [MonitorUI.swift](Sources/Foldbar/SystemStats/MonitorUI.swift).
- Follow a trackpad button from `Layout.region` in [Layout.swift](Sources/Foldbar/Gestures/Layout.swift) to `Tracker.end` in [GesturePad.swift](Sources/Foldbar/Gestures/GesturePad.swift) and `Engine.launch` in [Controls.swift](Sources/Foldbar/App/Controls.swift).
- Use the [code map](docs/ARCHITECTURE.md) to locate tests. If a feature behaves unexpectedly, include your macOS version, gesture mode and steps to reproduce it in an [issue](https://github.com/CassioRoos/Foldbar/issues). Report security problems [privately](SECURITY.md) instead.

## Package the drag-to-Applications download

This optional step is for maintainers. The app itself builds without Python. On macOS 26 with Python 3.11 or newer, run these commands from the repository root.

```sh
./build.sh
python3 -m venv build/dmg-tools
build/dmg-tools/bin/python -m pip install dmgbuild==2.0.0
PATH="$PWD/build/dmg-tools/bin:$PATH" ./packaging/dmg.sh
```

The [packaging script](packaging/dmg.sh) creates `build/Foldbar.dmg` and `build/Foldbar.dmg.sha256`. To package an existing build, pass the absolute app path and a fresh output directory as the two arguments. It checks the original signature, verifies the disk image, mounts it read-only and checks a temporary copy of the app against the input. It leaves Applications untouched.

Before publishing, open the image in Finder and check the labels, arrow and Applications shortcut. Use the same app bundle for the ZIP. Packaging alone does not provide Developer ID signing or notarization. The [release checklist](docs/RELEASING.md) covers both, along with the download links and checksum.

[Home](README.md) · [Tour](docs/TOUR.md) · [User guide](docs/GUIDE.md)
