import Foundation

/// Optional online extras for one day. Everything is optional so offline simply means "nothing extra".
public struct DailyExtras: Codable, Equatable, Sendable {
    /// The verse this explainer was written for. Absent in older payloads, which are accepted for any verse.
    public var verseId: String?
    public var explainer: String?
    public var imageURL: URL?

    public init(verseId: String? = nil, explainer: String? = nil, imageURL: URL? = nil) {
        self.verseId = verseId
        self.explainer = explainer
        self.imageURL = imageURL
    }

    func matches(_ id: String?) -> Bool { verseId == nil || id == nil || verseId == id }
}

/// Fetches `<baseURL>/extras/<YYYY-MM-DD>.json` once per day and caches it on disk.
/// Failures are swallowed: callers get cached data or nil, never an error.
public struct ExtrasService: Sendable {
    public typealias Fetch = @Sendable (URL) async throws -> Data

    let baseURL: URL?
    let cacheDirectory: URL
    let fetch: Fetch

    public init(baseURL: URL?, cacheDirectory: URL,
                fetch: @escaping Fetch = ExtrasService.httpFetch) {
        self.baseURL = baseURL
        self.cacheDirectory = cacheDirectory
        self.fetch = fetch
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    /// Only a 200 counts as success; a 404 or error page must never be decoded or cached as content.
    public static let httpFetch: Fetch = { url in
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private func jsonURL(_ day: String) -> URL { cacheDirectory.appending(path: "\(day).json") }
    public func cachedImageURL(_ day: String) -> URL? {
        let u = cacheDirectory.appending(path: "\(day).img")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    /// `verseID` is the verse actually on screen; extras written for a different verse (e.g. sequential readers) are ignored.
    public func cached(_ day: String, verseID: String? = nil) -> DailyExtras? {
        guard let d = try? Data(contentsOf: jsonURL(day)),
              let extras = try? JSONDecoder().decode(DailyExtras.self, from: d),
              extras.matches(verseID) else { return nil }
        return extras
    }

    public func load(day: String, verseID: String? = nil) async -> DailyExtras? {
        if let hit = cached(day, verseID: verseID) { return hit }
        guard let baseURL else { return nil }
        do {
            let data = try await fetch(baseURL.appending(path: "extras/\(day).json"))
            let extras = try JSONDecoder().decode(DailyExtras.self, from: data)
            guard extras.matches(verseID) else { return nil }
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
