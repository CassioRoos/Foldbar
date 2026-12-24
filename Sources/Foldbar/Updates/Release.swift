import Foundation

// Foldbar ships stable numeric versions. 2.9 and v2.9.0 are the same release.
struct ReleaseVersion: Comparable, Sendable {
    private let parts: [Int]

    init?(_ value: String) {
        let fields = value.dropFirst(value.hasPrefix("v") ? 1 : 0)
            .split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(fields.count) else { return nil }
        var numbers: [Int] = []
        for field in fields {
            guard (1...9).contains(field.count), field.utf8.allSatisfy({ (48...57).contains($0) }),
                  field == "0" || field.first != "0", let number = Int(field) else { return nil }
            numbers.append(number)
        }
        if numbers.count == 2 { numbers.append(0) }
        parts = numbers
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.parts.lexicographicallyPrecedes(rhs.parts)
    }
}

struct Release: Equatable, Sendable {
    let tag: String
    let version: ReleaseVersion
    var number: String { tag.hasPrefix("v") ? String(tag.dropFirst()) : tag }
    // Never use a destination URL from remote metadata.
    var page: URL { URL(string: "https://github.com/CassioRoos/Foldbar/releases/tag/" + tag)! }

    init?(tag: String) {
        guard let version = ReleaseVersion(tag) else { return nil }
        self.tag = tag
        self.version = version
    }

    enum Failure: Error, Equatable {
        case limited, unavailable, invalid
    }

    static func parse(_ data: Data, status: Int) throws -> Release {
        struct Metadata: Decodable {
            let tag_name: String
            let draft: Bool
            let prerelease: Bool
        }
        if status == 403 || status == 429 { throw Failure.limited }
        guard status == 200 else { throw Failure.unavailable }
        guard let info = try? JSONDecoder().decode(Metadata.self, from: data),
              !info.draft, !info.prerelease, let release = Release(tag: info.tag_name) else {
            throw Failure.invalid
        }
        return release
    }

    // The numeric address keeps working if the account or repository is renamed. The named one
    // starts redirecting, and a new owner of the old name could answer in its place.
    static let endpoint = URL(string: "https://api.github.com/repositories/1509336398/releases/latest")!

    static func latest() async throws -> Release { try await latest(using: .ephemeral) }

    static func latest(using config: URLSessionConfiguration) async throws -> Release {
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        let session = URLSession(configuration: config, delegate: StayPut(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: endpoint)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Foldbar-Update-Check", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.url == endpoint else { throw Failure.invalid }
        return try parse(data, status: http.statusCode)
    }

    // A redirect arrives as a plain 3xx answer, so no other address is ever contacted.
    private final class StayPut: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? { nil }
    }
}
