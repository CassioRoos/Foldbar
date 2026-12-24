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
