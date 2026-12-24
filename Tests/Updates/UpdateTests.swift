import Foundation

private actor Results {
    private(set) var hits = 0
    func fetch() async throws -> Release {
        hits += 1
        if hits == 2 { throw Release.Failure.limited }
        return Release(tag: "v2.10.0")!
    }
}

// Answers from memory. Nothing in this program contacts GitHub.
private final class Canned: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var body = Data()
    nonisolated(unsafe) static var redirect: URL?
    nonisolated(unsafe) static var offline = false
    nonisolated(unsafe) static var asked: [URLRequest] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        Self.asked.append(request)
        guard !Self.offline else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let headers = Self.redirect.map { ["Location": $0.absoluteString] }
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: headers)!
        if let target = Self.redirect {
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: response)
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    static func latest() async throws -> Release {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Canned.self]
        return try await Release.latest(using: config)
    }
}

@main enum UpdateTests {
    // Remove only the suite named here, including the file cfprefsd keeps after its values are gone.
    static func discard(_ domain: String, _ prefs: UserDefaults) {
        prefs.removePersistentDomain(forName: domain)
        CFPreferencesAppSynchronize(domain as CFString)
        let file = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Preferences/\(domain).plist")
        try? FileManager.default.removeItem(at: file)
    }

    @MainActor static func problem(_ prefs: UserDefaults) async throws -> String? {
        let checker = UpdateChecker(installed: "2.9", defaults: prefs, fetch: Canned.latest)
        checker.check()
        try await waitForCheck(checker)
        return checker.problem
    }

    @MainActor static func waitForCheck(_ checker: UpdateChecker) async throws {
        for _ in 0..<200 where checker.checking { try await Task.sleep(for: .milliseconds(5)) }
        precondition(!checker.checking)
    }

    @MainActor static func main() async throws {
        precondition(ReleaseVersion("2.9")! == ReleaseVersion("v2.9.0")!)
        for (a,b) in [("2.9","2.9.1"),("2.9.1","v2.10.0"),("2.9.9","2.9.10"),("2.10","3.0")] {
            precondition(ReleaseVersion(a)! < ReleaseVersion(b)!)
        }
        for tag in ["", "v", "1", "v2..0", "v2.9.0.0", "v2.9.1-beta", "v01.2", "-1.2", "2.٣", "v2.9/../x", "v2.9?x", "v2.9#x", "2.9.99999999999999"] {
            precondition(Release(tag: tag) == nil)
        }
        let stable = Data(#"{"tag_name":"v2.10.0","draft":false,"prerelease":false,"html_url":"https://example.com"}"#.utf8)
        let release = try Release.parse(stable, status: 200)
        precondition(release.page.absoluteString == "https://github.com/CassioRoos/Foldbar/releases/tag/v2.10.0")
        for status in [403,404,429,500] {
            do { _ = try Release.parse(stable, status: status); preconditionFailure() }
            catch let error as Release.Failure { precondition(error == ([403,429].contains(status) ? .limited : .unavailable)) }
        }
        for invalid in ["{}","bad",#"{"tag_name":"v3.0","draft":true,"prerelease":false}"#,
                        #"{"tag_name":"v3.0","draft":false,"prerelease":true}"#] {
            precondition((try? Release.parse(Data(invalid.utf8), status: 200)) == nil)
        }

        let domain = "Foldbar.Updates." + UUID().uuidString
        let prefs = UserDefaults(suiteName: domain)!
        defer { discard(domain, prefs) }

        Canned.body = stable
        let fetched = try await Canned.latest()
        precondition(fetched == release && Canned.asked.map(\.url) == [Release.endpoint])
        precondition(Release.endpoint.absoluteString == "https://api.github.com/repositories/1509336398/releases/latest")
        for status in [404, 500, 503] {
            Canned.status = status
            let text = try await problem(prefs)
            precondition(text?.hasPrefix("GitHub answered") == true)
        }
        Canned.status = 429
        let limited = try await problem(prefs)
        precondition(limited?.hasPrefix("GitHub limited") == true)
        Canned.status = 301
        Canned.asked = []
        Canned.redirect = URL(string: "https://example.com/releases/latest")!
        let redirected = try await problem(prefs)
        precondition(redirected?.hasPrefix("GitHub answered") == true)
        precondition(Canned.asked.map(\.url) == [Release.endpoint])
        Canned.redirect = nil
        Canned.offline = true
        let offline = try await problem(prefs)
        precondition(offline?.hasPrefix("Couldn’t reach GitHub") == true)
        prefs.removePersistentDomain(forName: domain)

        let results = Results()
        let checker = UpdateChecker(installed: "2.9.1", defaults: prefs) { try await results.fetch() }
        checker.schedule()
        checker.check(inBackground: true)
        precondition(!checker.automatic && !checker.checking && checker.latest == nil)
        checker.check()
        checker.check()
        try await waitForCheck(checker)
        let count = await results.hits
        precondition(count == 1 && checker.available == release && checker.problem == nil)
        let success = checker.lastSuccess
        precondition(success != nil)
        checker.setAutomatic(true)
        precondition(!checker.checking)
        let restored = UpdateChecker(installed: "2.9.1", defaults: prefs) { try await results.fetch() }
        restored.schedule()
        precondition(restored.automatic && !restored.checking && restored.available == release)
        restored.schedule(now: Date().addingTimeInterval(UpdateChecker.interval + 1))
        try await waitForCheck(restored)
        precondition(restored.problem != nil && restored.lastSuccess == success && restored.available == release)
        restored.check()
        try await waitForCheck(restored)
        precondition(restored.problem == nil)
        for installed in ["2.10.0", "2.11"] {
            precondition(UpdateChecker(installed: installed, defaults: prefs).available == nil)
        }
        restored.setAutomatic(false)
        precondition(!UpdateChecker(installed: "2.9", defaults: prefs).automatic)
        prefs.removePersistentDomain(forName: domain)
        let slow = UpdateChecker(installed: "2.9", defaults: prefs) {
            try await Task.sleep(for: .seconds(1))
            return release
        }
        slow.setAutomatic(true)
        precondition(slow.checking)
        slow.setAutomatic(false)
        await Task.yield()
        precondition(!slow.checking && slow.latest == nil && slow.problem == nil)
        print("Passed update checks for stable versions, fixed URLs, redirects, failures, retry, opt-in, scheduling, cancellation and relaunch")
    }
}
