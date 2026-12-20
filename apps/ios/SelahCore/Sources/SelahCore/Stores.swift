import Foundation

/// Small JSON file on disk. Reads and writes never surface errors to the user:
/// a missing or corrupt file simply yields the empty state.
struct JSONFile<Value: Codable & Sendable>: Sendable {
    let url: URL
    let empty: Value

    func load() -> Value {
        guard let data = try? Data(contentsOf: url),
              let value = try? JSONDecoder().decode(Value.self, from: data) else { return empty }
        return value
    }

    func save(_ value: Value) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// Saved verse ids, most recently saved first.
public final class FavoritesStore: @unchecked Sendable {
    private let file: JSONFile<[String]>
    private let lock = NSLock()
    private var ids: [String]

    public init(fileURL: URL) {
        file = JSONFile(url: fileURL, empty: [])
        ids = file.load()
    }

    public var all: [String] { lock.withLock { ids } }
    public func contains(_ id: String) -> Bool { lock.withLock { ids.contains(id) } }

    @discardableResult
    public func toggle(_ id: String) -> Bool {
        lock.withLock {
            let nowSaved: Bool
            if let i = ids.firstIndex(of: id) { ids.remove(at: i); nowSaved = false }
            else { ids.insert(id, at: 0); nowSaved = true }
            file.save(ids)
            return nowSaved
        }
    }
}

/// Which verse was shown on which local day ("YYYY-MM-DD" -> verse id).
public final class HistoryStore: @unchecked Sendable {
    private let file: JSONFile<[String: String]>
    private let lock = NSLock()
    private var entries: [String: String]

    public init(fileURL: URL) {
        file = JSONFile(url: fileURL, empty: [:])
        entries = file.load()
    }

    public static func key(_ c: DateComponents) -> String {
        String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// Keeps the first verse recorded for a day, so a later seed change never rewrites the past.
    public func record(day: String, verseID: String) {
        lock.withLock {
            guard entries[day] == nil else { return }
            entries[day] = verseID
            file.save(entries)
        }
    }

    public func verseID(on day: String) -> String? { lock.withLock { entries[day] } }
    public var days: [String] { lock.withLock { entries.keys.sorted(by: >) } }
}
