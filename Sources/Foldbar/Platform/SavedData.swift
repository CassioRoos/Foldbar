import Foundation

// Preferences written by another Foldbar version may lack a setting or hold one this
// version cannot read. Fill gaps from defaults and never overwrite what can't be read.
// Backup files keep their strict decoding and don't use this.
enum SavedData {
    static func decode<T: Codable>(_ data: Data, filling fallback: T) -> T? {
        let decoder = JSONDecoder()
        if let value = try? decoder.decode(T.self, from: data) { return value }
        guard let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let encoded = try? JSONEncoder().encode(fallback),
              let base = try? JSONSerialization.jsonObject(with: encoded) as? [String: Any],
              let merged = try? JSONSerialization.data(withJSONObject: fill(saved, from: base)) else { return nil }
        return try? decoder.decode(T.self, from: merged)
    }

    // One value this version can't use must not reset its neighbors. Start from the
    // defaults and keep each saved value that still decodes and passes the check.
    // `lost` means something was left out.
    static func recover<T: Codable>(_ data: Data, filling fallback: T, valid: (T) -> Bool) -> (value: T, lost: Bool)? {
        if let value = decode(data, filling: fallback), valid(value) { return (value, false) }
        guard let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let encoded = try? JSONEncoder().encode(fallback),
              let base = try? JSONSerialization.jsonObject(with: encoded) as? [String: Any] else { return nil }
        func read(_ object: [String: Any]) -> T? {
            guard let data = try? JSONSerialization.data(withJSONObject: object),
                  let value = try? JSONDecoder().decode(T.self, from: data), valid(value) else { return nil }
            return value
        }
        return read(keep(saved, over: base) { read($0) != nil }).map { ($0, true) }
    }

    private static func keep(_ saved: [String: Any], over base: [String: Any], accepts: ([String: Any]) -> Bool) -> [String: Any] {
        var result = base
        // Two passes, since a limit may only be valid once its partner is in place.
        for _ in 0..<2 {
            for key in saved.keys.sorted() {
                let current = result
                func with(_ value: Any) -> [String: Any] {
                    var copy = current
                    copy[key] = value
                    return copy
                }
                guard let value = saved[key] else { continue }
                if accepts(with(value)) {
                    result = with(value)
                } else if let inner = value as? [String: Any], let under = current[key] as? [String: Any] {
                    result = with(keep(inner, over: under) { accepts(with($0)) })
                } else if let list = value as? [Any] {
                    var kept = [Any]()
                    for item in list where accepts(with(kept + [item])) { kept.append(item) }
                    if !kept.isEmpty { result = with(kept) }
                }
            }
        }
        return result
    }

    private static func fill(_ saved: [String: Any], from base: [String: Any]) -> [String: Any] {
        saved.merging(base) { old, new in
            guard let old = old as? [String: Any], let new = new as? [String: Any] else { return old }
            return fill(old, from: new)
        }
    }

    // Keep one copy for recovery before a later edit saves over the original key.
    static func setAside(_ data: Data, key: String, in defaults: UserDefaults) {
        defaults.set(data, forKey: key + ".unreadable")
    }
}
