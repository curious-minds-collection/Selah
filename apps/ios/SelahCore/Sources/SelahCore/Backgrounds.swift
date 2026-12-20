import Foundation

public struct Background: Codable, Equatable, Sendable {
    public let id: String
    public let file: String
    public let tags: [String]
}

/// Bundled calm artwork (packages/backgrounds). Works offline; online art is an optional extra.
public struct BackgroundManifest: Decodable, Sendable {
    public let backgrounds: [Background]

    public init(data: Data) throws {
        self = try JSONDecoder().decode(BackgroundManifest.self, from: data)
    }

    /// Prefers images sharing a tag with the verse, then rotates by day so it stays stable all day.
    public func pick(for verse: Verse, ordinal: Int) -> Background? {
        guard !backgrounds.isEmpty else { return nil }
        let tagged = backgrounds.filter { !Set($0.tags).isDisjoint(with: verse.tags) }
        let pool = tagged.isEmpty ? backgrounds : tagged
        let r = ordinal % pool.count
        return pool[r < 0 ? r + pool.count : r]
    }
}
