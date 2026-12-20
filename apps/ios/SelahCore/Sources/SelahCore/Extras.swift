import Foundation

/// Optional online extras for one day. Everything is optional so offline simply means "nothing extra".
public struct DailyExtras: Codable, Equatable, Sendable {
    public var explainer: String?
    public var imageURL: URL?

    public init(explainer: String? = nil, imageURL: URL? = nil) {
        self.explainer = explainer
        self.imageURL = imageURL
    }
}

/// Fetches `<baseURL>/extras/<YYYY-MM-DD>.json` once per day and caches it on disk.
/// Failures are swallowed: callers get cached data or nil, never an error.
public struct ExtrasService: Sendable {
    public typealias Fetch = @Sendable (URL) async throws -> Data

    let baseURL: URL?
    let cacheDirectory: URL
    let fetch: Fetch

    public init(baseURL: URL?, cacheDirectory: URL,
                fetch: @escaping Fetch = { try await URLSession.shared.data(from: $0).0 }) {
        self.baseURL = baseURL
        self.cacheDirectory = cacheDirectory
        self.fetch = fetch
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    private func jsonURL(_ day: String) -> URL { cacheDirectory.appending(path: "\(day).json") }
    public func cachedImageURL(_ day: String) -> URL? {
        let u = cacheDirectory.appending(path: "\(day).img")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    public func cached(_ day: String) -> DailyExtras? {
        guard let d = try? Data(contentsOf: jsonURL(day)) else { return nil }
        return try? JSONDecoder().decode(DailyExtras.self, from: d)
    }

    public func load(day: String) async -> DailyExtras? {
        if let hit = cached(day) { return hit }
        guard let baseURL else { return nil }
        do {
            let data = try await fetch(baseURL.appending(path: "extras/\(day).json"))
            let extras = try JSONDecoder().decode(DailyExtras.self, from: data)
            if let img = extras.imageURL, let bytes = try? await fetch(img) {
                try? bytes.write(to: cacheDirectory.appending(path: "\(day).img"), options: .atomic)
            }
            try? data.write(to: jsonURL(day), options: .atomic)
            return extras
        } catch {
            return nil
        }
    }
}
