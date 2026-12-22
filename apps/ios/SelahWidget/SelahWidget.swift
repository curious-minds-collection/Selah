import WidgetKit
import SwiftUI
import SelahCore

enum Shared {
    static let group = "group.com.sankar.selah.shared"
    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }
}

struct VerseEntry: TimelineEntry {
    let date: Date
    let reference: String
    let text: String
    var colors = WidgetColors.lightPaper
}

struct WidgetColors {
    let background: Color, text: Color, secondary: Color, accent: Color

    static let lightPaper = WidgetColors(background: Color(hex: "#F7F5EF"), text: Color(hex: "#2F2F2B"),
                                         secondary: Color(hex: "#8A8379"), accent: Color(hex: "#C08A55"))

    init(background: Color, text: Color, secondary: Color, accent: Color) {
        self.background = background; self.text = text; self.secondary = secondary; self.accent = accent
    }

    init(_ c: ThemeColors) {
        self.init(background: Color(hex: c.background), text: Color(hex: c.text),
                  secondary: Color(hex: c.secondaryText), accent: Color(hex: c.accent))
    }
}

extension Color {
    init(hex: String) {
        let v = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

struct Provider: TimelineProvider {
    private let library: VerseLibrary? = Bundle.main.url(forResource: "verses", withExtension: nil)
        .flatMap { try? VerseLibrary(directory: $0) }
    private let tokens: DesignTokens? = Bundle.main.url(forResource: "tokens", withExtension: nil)
        .flatMap { try? Data(contentsOf: $0.appending(path: "tokens.json")) }
        .flatMap { try? DesignTokens(data: $0) }

    private func entry(for date: Date) -> VerseEntry {
        guard let library else { return VerseEntry(date: date, reference: "Psalm 46:10", text: "Be still, and know that I am God.") }
        let mode = Shared.defaults.data(forKey: "mode").flatMap { try? JSONDecoder().decode(ReadingMode.self, from: $0) } ?? .curated
        let translation = Shared.defaults.string(forKey: "translation") ?? "web"
        let verse = mode.verse(on: VersePicker.localDate(date, in: .current), library: library)
        let theme = ThemeID(rawValue: Shared.defaults.string(forKey: "theme") ?? "") ?? .lightPaper
        let colors = tokens.map { WidgetColors($0.colors(theme)) } ?? .lightPaper
        return VerseEntry(date: date, reference: verse.reference, text: verse.text(for: translation), colors: colors)
    }

    func placeholder(in context: Context) -> VerseEntry { entry(for: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) { completion(entry(for: Date())) }

    /// One entry per local midnight for the next week, so the verse rolls over with no refresh budget needed.
    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let start = cal.startOfDay(for: Date())
        var entries = [entry(for: Date())]
        for day in 1...7 {
            if let d = cal.date(byAdding: .day, value: day, to: start) { entries.append(entry(for: d)) }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct VerseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VerseEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(entry.reference) · Selah")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.reference).font(.caption.weight(.semibold))
                Text(entry.text).font(.system(size: 12, design: .serif)).lineLimit(3)
            }
        default:
            VStack(spacing: 8) {
                Text("SELAH").font(.system(size: 11, design: .serif)).tracking(3).foregroundStyle(entry.colors.secondary)
                Text(entry.text)
                    .font(.system(size: family == .systemSmall ? 14 : 18, design: .serif))
                    .multilineTextAlignment(.center).minimumScaleFactor(0.6)
                    .foregroundStyle(entry.colors.text)
                Text(entry.reference.uppercased()).font(.system(size: 10)).tracking(1.5)
                    .foregroundStyle(entry.colors.accent)
            }
            .padding(4)
        }
    }
}

struct SelahVerseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SelahVerseWidget", provider: Provider()) { entry in
            VerseWidgetView(entry: entry)
                .containerBackground(entry.colors.background, for: .widget)
        }
        .configurationDisplayName("Verse of the Day")
        .description("Today's verse, offline and ad-free.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct SelahWidgetBundle: WidgetBundle {
    var body: some Widget { SelahVerseWidget() }
}
