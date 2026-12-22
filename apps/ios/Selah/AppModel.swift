import SwiftUI
import UIKit
import WidgetKit
import SelahCore

struct Palette {
    let background: Color
    let text: Color
    let secondary: Color
    let accent: Color
    let card: Color
}

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(s, radix: 16) ?? 0
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

enum ExtrasConfig {
    /// CDN root from the SelahExtrasBaseURL Info.plist key (Debug = staging, Release = production, see project.yml).
    /// Blank or invalid keeps the app fully offline.
    static let baseURL: URL? = {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "SelahExtrasBaseURL") as? String,
              let url = URL(string: raw.trimmingCharacters(in: .whitespaces)), url.scheme == "https" else { return nil }
        return url
    }()
}

@Observable @MainActor
final class AppModel {
    let library: VerseLibrary
    let tokens: DesignTokens
    let backgrounds: BackgroundManifest
    let favorites: FavoritesStore
    let history: HistoryStore
    let extrasService: ExtrasService
    private let defaults = UserDefaults(suiteName: "group.com.sankar.selah.shared") ?? .standard

    var theme: ThemeID { didSet { defaults.set(theme.rawValue, forKey: "theme") } }
    var translation: String { didSet { defaults.set(translation, forKey: "translation"); syncNotifications() } }
    var mode: ReadingMode { didSet { defaults.set(try? JSONEncoder().encode(mode), forKey: "mode"); syncNotifications() } }
    var notificationsEnabled: Bool { didSet { defaults.set(notificationsEnabled, forKey: "notifOn"); syncNotifications() } }
    var notifyMinutes: Int { didSet { defaults.set(notifyMinutes, forKey: "notifMinutes"); syncNotifications() } }
    var today: DateComponents
    /// Days the reader has swiped away from today. The header date never changes; only the verse and progress move.
    var viewOffset = 0
    var extras: DailyExtras?
    var favoriteIDs: [String]
    let entitlements = EntitlementStore()
    let account = AccountStore()
    var showAccount = false
    var showPaywall = false
    /// With payments off, everything is unlocked.
    var isSupporter: Bool { !Monetization.paymentsEnabled || entitlements.isSupporter }

    init() {
        guard let verses = Bundle.main.url(forResource: "verses", withExtension: nil),
              let library = try? VerseLibrary(directory: verses),
              let bgRoot = Bundle.main.url(forResource: "backgrounds", withExtension: nil),
              let manifest = try? BackgroundManifest(data: Data(contentsOf: bgRoot.appending(path: "manifest.json"))),
              let tokenURL = Bundle.main.url(forResource: "tokens", withExtension: nil),
              let tokens = try? DesignTokens(data: Data(contentsOf: tokenURL.appending(path: "tokens.json")))
        else { fatalError("Bundled verse data is missing or invalid; this is a build-time bug.") }
        self.library = library
        self.backgrounds = manifest
        self.tokens = tokens

        let fm = FileManager.default
        let support = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? fm.temporaryDirectory
        let dir = support.appending(path: "Selah")
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        favorites = FavoritesStore(fileURL: dir.appending(path: "favorites.json"))
        history = HistoryStore(fileURL: dir.appending(path: "history.json"))
        let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        extrasService = ExtrasService(baseURL: ExtrasConfig.baseURL, cacheDirectory: caches.appending(path: "extras"))

        theme = ThemeID(rawValue: defaults.string(forKey: "theme") ?? "") ?? .lightPaper
        translation = defaults.string(forKey: "translation") ?? "web"
        mode = (defaults.data(forKey: "mode").flatMap { try? JSONDecoder().decode(ReadingMode.self, from: $0) }) ?? .curated
        notificationsEnabled = defaults.bool(forKey: "notifOn")
        notifyMinutes = defaults.object(forKey: "notifMinutes") as? Int ?? 8 * 60
        today = VersePicker.localDate(Date(), in: .current)
        favoriteIDs = favorites.all
        history.record(day: dayKey, verseID: verse.id)
    }

    var dayKey: String { HistoryStore.key(today) }
    static let freeMonthlyVerses = 30
    var todayVerse: Verse { mode.verse(on: today, library: library) }
    var verse: Verse { viewOffset == 0 ? todayVerse : (verse(onDayOffset: viewOffset)?.verse ?? todayVerse) }

    /// 1-based position in this month's free allowance; today sits at its day of the month (31st counts as 30).
    var basePosition: Int { min(max(today.day ?? 1, 1), Self.freeMonthlyVerses) }
    var position: Int { basePosition + viewOffset }
    var canGoBack: Bool { position > 1 }
    var canGoForward: Bool { position < Self.freeMonthlyVerses }

    func step(_ delta: Int) {
        let next = viewOffset + delta
        guard (1...Self.freeMonthlyVerses).contains(basePosition + next) else { return }
        viewOffset = next
    }
    var verseText: String { verse.text(for: translation) }
    var translationName: String { translation == "kjv" ? "King James Version" : "World English Bible" }

    var palette: Palette {
        let c = tokens.colors(theme)
        let bg = Color(hex: c.background)
        return Palette(background: bg, text: Color(hex: c.text), secondary: Color(hex: c.secondaryText),
                       accent: Color(hex: c.accent), card: theme == .charcoalDark ? Color(hex: "#2A2A2D") : Color.white.opacity(0.55))
    }

    var artwork: UIImage? {
        if viewOffset == 0, extras != nil, let url = extrasService.cachedImageURL(dayKey), let img = UIImage(contentsOfFile: url.path) { return img }
        guard let bg = backgrounds.pick(for: verse, ordinal: VersePicker.ordinal(today) + viewOffset),
              let root = Bundle.main.url(forResource: "backgrounds", withExtension: nil) else { return nil }
        return UIImage(contentsOfFile: root.appending(path: bg.file).path)
    }

    var isFavorite: Bool { favoriteIDs.contains(verse.id) }

    func toggleFavorite(_ id: String? = nil) {
        favorites.toggle(id ?? verse.id)
        favoriteIDs = favorites.all
    }

    @discardableResult
    func select(_ id: ThemeID) -> Bool {
        guard tokens.colors(id).free || isSupporter else { showPaywall = true; return false }
        theme = id
        return true
    }

    func refreshDay() {
        let now = VersePicker.localDate(Date(), in: .current)
        guard now != today else { return }
        today = now
        viewOffset = 0
        extras = nil
        syncNotifications()
        history.record(day: dayKey, verseID: verse.id)
    }

    func loadExtras() async {
        guard viewOffset == 0 else { return }
        extras = await extrasService.load(day: dayKey, verseID: todayVerse.id)
    }

    func verse(onDaysAgo n: Int) -> (key: String, verse: Verse)? { verse(onDayOffset: -n) }

    func verse(onDayOffset n: Int) -> (key: String, verse: Verse)? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        guard let base = cal.date(from: today), let d = cal.date(byAdding: .day, value: n, to: base) else { return nil }
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return (HistoryStore.key(c), mode.verse(on: c, library: library))
    }

    func syncNotifications() {
        WidgetCenter.shared.reloadAllTimelines()
        guard notificationsEnabled else { NotificationScheduler.cancelAll(); return }
        NotificationScheduler.reschedule(hour: notifyMinutes / 60, minute: notifyMinutes % 60,
                                         verseFor: { self.verse(onDayOffset: $0) }, translation: translation)
    }

    /// Asks for permission when the user turns reminders on; reverts quietly if denied.
    func setNotifications(_ on: Bool) async {
        if on, !(await NotificationScheduler.requestAccess()) { notificationsEnabled = false; return }
        notificationsEnabled = on
    }
}
