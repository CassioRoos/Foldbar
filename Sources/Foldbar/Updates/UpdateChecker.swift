import Foundation
import Combine

@MainActor
final class UpdateChecker: ObservableObject {
    static let interval: TimeInterval = 24 * 60 * 60
    let installed: String
    private let defaults: UserDefaults
    private let fetch: @Sendable () async throws -> Release
    private var timer: Timer?
    private var request: Task<Void, Never>?
    private var background = false
    @Published private(set) var checking = false
    @Published private(set) var lastSuccess: Date?
    @Published private(set) var latest: Release?
    @Published private(set) var problem: String?
    @Published private(set) var automatic: Bool

    init(installed: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
         defaults: UserDefaults = .standard,
         fetch: @escaping @Sendable () async throws -> Release = Release.latest) {
        self.installed = installed
        self.defaults = defaults
        self.fetch = fetch
        automatic = defaults.bool(forKey: "updates.daily")
        lastSuccess = defaults.object(forKey: "updates.success") as? Date
        latest = defaults.string(forKey: "updates.tag").flatMap(Release.init)
    }

    var available: Release? {
        guard let current = ReleaseVersion(installed), let latest, latest.version > current else { return nil }
        return latest
    }

    func setAutomatic(_ enabled: Bool) {
        defaults.set(enabled, forKey: "updates.daily")
        automatic = enabled
        if !enabled && background { cancel() }
        schedule()
    }

    // A failed check also counts as an attempt. Relaunching should not hammer GitHub.
    func schedule(now: Date = Date()) {
        timer?.invalidate()
        timer = nil
        guard automatic, !checking else { return }
        guard let attempted = defaults.object(forKey: "updates.attempt") as? Date,
              attempted <= now, attempted.addingTimeInterval(Self.interval) > now else {
            check(inBackground: true)
            return
        }
        let timer = Timer(fire: attempted.addingTimeInterval(Self.interval), interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.schedule() }
        }
        timer.tolerance = 300
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func check(inBackground: Bool = false) {
        guard !checking else {
            if !inBackground { background = false }
            return
        }
        guard !inBackground || automatic else { return }
        guard ReleaseVersion(installed) != nil else {
            problem = "Couldn’t read the installed version."
            return
        }
        timer?.invalidate()
        checking = true
        background = inBackground
        problem = nil
        defaults.set(Date(), forKey: "updates.attempt")
        request = Task { [weak self, fetch] in
            let result: Result<Release, Error>
            do { result = .success(try await fetch()) }
            catch { result = .failure(error) }
            guard !Task.isCancelled, let self else { return }
            switch result {
            case .success(let release):
                latest = release
                lastSuccess = Date()
                defaults.set(release.tag, forKey: "updates.tag")
                defaults.set(lastSuccess, forKey: "updates.success")
            case .failure(let error):
                switch error {
                case Release.Failure.limited: problem = "GitHub limited this request. Please try again later."
                case Release.Failure.invalid: problem = "Couldn’t verify the release information. Try again later."
                case Release.Failure.unavailable: problem = "GitHub answered, but the release information isn’t available right now. Try again later."
                case is URLError: problem = "Couldn’t reach GitHub. Check your connection and try again."
                default: problem = "Something went wrong while checking. Try again later."
                }
            }
            checking = false
            background = false
            request = nil
            schedule()
        }
    }

    func cancel() {
        request?.cancel()
        request = nil
        checking = false
        background = false
    }
}
