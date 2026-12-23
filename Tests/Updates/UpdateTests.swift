import Foundation

private actor Results {
    private(set) var hits = 0
    func fetch() async throws -> Release {
        hits += 1
        if hits == 2 { throw Release.Failure.limited }
        return Release(tag: "v2.10.0")!
    }
}

@main enum UpdateTests {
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
        defer { prefs.removePersistentDomain(forName: domain) }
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
        print("Passed update checks for stable versions, fixed URLs, failures, retry, opt-in, scheduling, cancellation and relaunch")
    }
}
