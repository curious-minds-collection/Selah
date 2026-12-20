import Foundation

public enum ThemeID: String, CaseIterable, Codable, Sendable {
    case lightPaper, warmSepia, charcoalDark

    public var title: String {
        switch self {
        case .lightPaper: "Light Paper"
        case .warmSepia: "Warm Sepia"
        case .charcoalDark: "Charcoal Dark"
        }
    }
}

public struct ThemeColors: Decodable, Equatable, Sendable {
    public let background: String
    public let text: String
    public let secondaryText: String
    public let accent: String
    /// false = Supporter-only theme.
    public let free: Bool
}

public struct TypeStyle: Decodable, Equatable, Sendable {
    public let size: Double
    public let lineHeight: Double
}

/// Mirrors packages/tokens/tokens.json (single source of truth for iOS and Android).
public struct DesignTokens: Decodable, Sendable {
    public struct Typography: Decodable, Sendable {
        public let scale: [String: TypeStyle]
    }
    public let themes: [String: ThemeColors]
    public let typography: Typography

    public init(data: Data) throws {
        self = try JSONDecoder().decode(DesignTokens.self, from: data)
    }

    public func colors(_ id: ThemeID) -> ThemeColors { themes[id.rawValue]! }
}
