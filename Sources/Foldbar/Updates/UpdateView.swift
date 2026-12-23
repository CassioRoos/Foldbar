import AppKit
import SwiftUI

struct UpdateButton: View {
    @ObservedObject var checker: UpdateChecker
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Label(checker.available == nil ? "Updates…" : "Update available…",
                  systemImage: checker.available == nil ? "arrow.triangle.2.circlepath" : "arrow.down.circle.fill")
        }.buttonStyle(.plain).padding(.horizontal, 8).padding(.vertical, 4)
    }
}

struct UpdateView: View {
    @ObservedObject var checker: UpdateChecker
    let close: () -> Void

    private var title: String {
        if checker.checking { return "Checking for updates…" }
        if checker.problem != nil { return "Couldn’t check for updates" }
        if let update = checker.available { return "Foldbar \(update.number) is available" }
        if let latest = checker.latest {
            return ReleaseVersion(checker.installed) == latest.version ? "You’re up to date" : "You’re ahead of the public release"
        }
        return "Foldbar updates"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                    Text("Installed version · " + checker.installed).foregroundStyle(.secondary)
                }
                Spacer()
                if checker.checking { ProgressView().controlSize(.small) }
            }
            if let problem = checker.problem {
                Text(problem).foregroundStyle(.orange)
            }
            if let release = checker.available, !checker.checking {
                Text("Read the release notes on GitHub. To update, download the disk image, quit Foldbar and replace it in Applications.")
                Link("View Foldbar \(release.number) on GitHub ↗", destination: release.page)
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Toggle("Check automatically every day", isOn: Binding(
                    get: { checker.automatic }, set: { checker.setAutomatic($0) }))
                Text("Checks contact GitHub for the latest stable version. Updates appear in the arrow menu. You choose when to download and install.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                if let date = checker.lastSuccess {
                    Text("Last checked " + date.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done", action: close).keyboardShortcut(.cancelAction)
                Button(checker.problem == nil ? "Check Now" : "Try Again") { checker.check() }
                    .keyboardShortcut(.defaultAction).disabled(checker.checking)
            }
        }.padding(22).frame(width: 490).fixedSize(horizontal: false, vertical: true)
    }
}

@MainActor
final class UpdateWindow: NSObject {
    let checker = UpdateChecker()
    private var window: NSWindow?

    @objc func checkNow() {
        checker.check()
        show()
    }

    @objc func show() {
        if window == nil {
            let content = UpdateView(checker: checker) { [weak self] in self?.window?.close() }
            let controller = NSHostingController(rootView: content)
            controller.sizingOptions = [.preferredContentSize, .intrinsicContentSize]
            let panel = NSWindow(contentViewController: controller)
            panel.styleMask = [.titled, .closable]
            panel.title = "Software Update"
            panel.isReleasedWhenClosed = false
            panel.center()
            window = panel
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
