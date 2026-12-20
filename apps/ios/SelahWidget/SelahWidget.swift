import WidgetKit
import SwiftUI
import SelahCore

enum Shared {
    static let group = "group.app.selah.shared"
    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }
}

struct VerseEntry: TimelineEntry {
    let date: Date
    let reference: String
    let text: String
}

struct Provider: TimelineProvider {
    private let library: VerseLibrary? = Bundle.main.url(forResource: "verses", withExtension: nil)
        .flatMap { try? VerseLibrary(directory: $0) }

    private func entry(for date: Date) -> VerseEntry {
        guard let library else { return VerseEntry(date: date, reference: "Psalm 46:10", text: "Be still, and know that I am God.") }
        let mode = Shared.defaults.data(forKey: "mode").flatMap { try? JSONDecoder().decode(ReadingMode.self, from: $0) } ?? .curated
        let translation = Shared.defaults.string(forKey: "translation") ?? "web"
        let verse = mode.verse(on: VersePicker.localDate(date, in: .current), library: library)
        return VerseEntry(date: date, reference: verse.reference, text: verse.text(for: translation))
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
                Text("SELAH").font(.system(size: 11, design: .serif)).tracking(3).foregroundStyle(Color(red: 0.54, green: 0.51, blue: 0.47))
                Text(entry.text)
                    .font(.system(size: family == .systemSmall ? 14 : 18, design: .serif))
                    .multilineTextAlignment(.center).minimumScaleFactor(0.6)
                    .foregroundStyle(Color(red: 0.18, green: 0.18, blue: 0.17))
                Text(entry.reference.uppercased()).font(.system(size: 10)).tracking(1.5)
                    .foregroundStyle(Color(red: 0.75, green: 0.54, blue: 0.33))
            }
            .padding(4)
        }
    }
}

struct SelahVerseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SelahVerseWidget", provider: Provider()) { entry in
            VerseWidgetView(entry: entry)
                .containerBackground(Color(red: 0.97, green: 0.96, blue: 0.94), for: .widget)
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
