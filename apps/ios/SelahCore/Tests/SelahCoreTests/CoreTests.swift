import Foundation
import Testing
@testable import SelahCore

let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

func loadLibrary() throws -> VerseLibrary {
    try VerseLibrary(directory: repoRoot.appending(path: "packages/verses"))
}

func instant(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

@Suite struct LibraryTests {
    @Test func loadsAllTranslationsAndPlan() throws {
        let lib = try loadLibrary()
        #expect(lib.curated.count >= 30)
        #expect(lib.canonical.count >= lib.curated.count)
        let ps = try #require(lib.verse(id: "psa-23-1"))
        #expect(ps.reference == "Psalm 23:1")
        #expect(ps.text(for: "kjv") == "The LORD is my shepherd; I shall not want.")
        #expect(ps.text(for: "web").hasPrefix("Yahweh"))
    }

    @Test func everyBookFileIsOrderedAndHasBothTranslations() throws {
        let fm = FileManager.default
        let root = repoRoot.appending(path: "packages/verses/text")
        var seen: [String: Set<String>] = [:]
        for t in try fm.contentsOfDirectory(atPath: root.path) {
            for f in try fm.contentsOfDirectory(atPath: root.appending(path: t).path) where f.hasSuffix(".json") {
                seen[f, default: []].insert(t)
                let book = try JSONDecoder().decode(BookFile.self, from: Data(contentsOf: root.appending(path: "\(t)/\(f)")))
                #expect(f.hasPrefix(String(format: "%02d-", book.bookNumber)), "\(f) number matches bookNumber")
                let keys = book.verses.map { $0.chapter * 1000 + $0.verse }
                #expect(keys == keys.sorted() && Set(keys).count == keys.count, "\(f) strictly ordered")
                #expect(book.verses.allSatisfy { !$0.text.isEmpty })
            }
        }
        for (f, ts) in seen { #expect(ts == ["web", "kjv"], "\(f) exists in web and kjv") }
    }

    @Test func canonicalOrderMatchesFixture() throws {
        let lib = try loadLibrary()
        let data = try Data(contentsOf: repoRoot.appending(path: "packages/verses/tests/fixtures/picker_cases.json"))
        let golden = try JSONDecoder().decode(VersePickerTests.Golden.self, from: data)
        #expect(lib.canonical.map(\.id) == golden.canonicalOrder)
    }

    @Test func kjvWithoutWEBIsRejected() {
        let kjv = #"{"translation":"kjv","code":"gen","book":"Genesis","bookNumber":1,"verses":[{"chapter":1,"verse":1,"text":"x"}]}"#
        #expect(throws: LibraryError.missingWEB("gen-1-1")) {
            try VerseLibrary(bookFiles: [Data(kjv.utf8)], planFile: Data(#"{"verses":[]}"#.utf8))
        }
    }

    @Test func unknownPlanVerseIsRejected() {
        let web = #"{"translation":"web","code":"gen","book":"Genesis","bookNumber":1,"verses":[{"chapter":1,"verse":1,"text":"x"}]}"#
        #expect(throws: LibraryError.unknownPlanVerse("nope-1-1")) {
            try VerseLibrary(bookFiles: [Data(web.utf8)], planFile: Data(#"{"verses":[{"id":"nope-1-1"}]}"#.utf8))
        }
    }
}

@Suite struct VersePickerTests {
    struct Golden: Decodable {
        struct Case: Decodable { let date: String; let index: Int; let id: String }
        let verseCount: Int
        let cases: [Case]
        let canonicalOrder: [String]
    }

    @Test func matchesGoldenFixture() throws {
        let library = try loadLibrary()
        let data = try Data(contentsOf: repoRoot.appending(path: "packages/verses/tests/fixtures/picker_cases.json"))
        let golden = try JSONDecoder().decode(Golden.self, from: data)
        #expect(library.curated.count == golden.verseCount)
        for c in golden.cases {
            let p = c.date.split(separator: "-").map { Int($0)! }
            let i = VersePicker.index(year: p[0], month: p[1], day: p[2], count: library.curated.count)
            #expect(i == c.index, "\(c.date)")
            #expect(library.curated[i].id == c.id, "\(c.date)")
        }
    }

    @Test func ordinalAnchors() {
        #expect(VersePicker.ordinal(year: 1, month: 1, day: 1) == 1)
        #expect(VersePicker.ordinal(year: 1970, month: 1, day: 1) == 719_163)
        #expect(VersePicker.ordinal(year: 2028, month: 3, day: 1) - VersePicker.ordinal(year: 2028, month: 2, day: 28) == 2)
    }

    @Test func dstSpringForwardSameVerseAllDay() throws {
        let library = try loadLibrary()
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        let times = ["2026-03-08T08:30:00Z", "2026-03-08T10:30:00Z", "2026-03-08T19:00:00Z", "2026-03-09T06:30:00Z"]
        let ids = Set(times.map { VersePicker.verse(for: instant($0), in: tz, library: library).id })
        #expect(ids.count == 1)
    }

    @Test func dstFallBackRepeatedHourSameDay() {
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        let a = VersePicker.localDate(instant("2026-11-01T08:30:00Z"), in: tz)
        let b = VersePicker.localDate(instant("2026-11-01T09:30:00Z"), in: tz)
        #expect(a.day == 1 && a.month == 11 && b.day == 1 && b.month == 11)
    }

    @Test func timezonesDecideLocalDay() {
        let i = instant("2026-11-01T06:30:00Z")
        #expect(VersePicker.localDate(i, in: TimeZone(identifier: "America/Los_Angeles")!).day == 31)
        #expect(VersePicker.localDate(i, in: TimeZone(identifier: "Pacific/Auckland")!).day == 1)
        let j = instant("2026-04-04T14:00:00Z")
        #expect(VersePicker.localDate(j, in: TimeZone(identifier: "Australia/Sydney")!).day == 5)
        #expect(VersePicker.localDate(j, in: TimeZone(identifier: "Asia/Kolkata")!).day == 4)
    }

    @Test func consecutiveDaysAdvanceByOne() {
        let n = 7
        var prev = VersePicker.index(year: 2026, month: 1, day: 1, count: n)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        var d = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        for _ in 0..<800 {
            d = cal.date(byAdding: .day, value: 1, to: d)!
            let c = cal.dateComponents([.year, .month, .day], from: d)
            let cur = VersePicker.index(year: c.year!, month: c.month!, day: c.day!, count: n)
            #expect(cur == (prev + 1) % n)
            prev = cur
        }
    }

    @Test func inOrderModeWalksCanonicalFromStartDay() throws {
        let lib = try loadLibrary()
        let n = lib.canonical.count
        let mode = ReadingMode.inOrder(startDay: "2026-01-01")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        func day(_ offset: Int) -> DateComponents {
            cal.dateComponents([.year, .month, .day], from: cal.date(byAdding: .day, value: offset, to: start)!)
        }
        #expect(mode.verse(on: day(0), library: lib).id == lib.canonical[0].id)
        #expect(mode.verse(on: day(1), library: lib).id == lib.canonical[1].id)
        #expect(mode.verse(on: day(n), library: lib).id == lib.canonical[0].id)  // wraps after n days
        #expect(mode.verse(on: day(-1), library: lib).id == lib.canonical[n - 1].id)  // before start wraps back
    }

    @Test func curatedModeEqualsPicker() throws {
        let lib = try loadLibrary()
        let d = DateComponents(year: 2026, month: 3, day: 8)
        #expect(ReadingMode.curated.verse(on: d, library: lib) == VersePicker.verse(on: d, library: lib))
    }
}

@Suite struct StoreTests {
    private func tmp() -> URL { FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".json") }

    @Test func favoritesPersistAndToggle() {
        let url = tmp(); defer { try? FileManager.default.removeItem(at: url) }
        let s = FavoritesStore(fileURL: url)
        #expect(s.toggle("psa-23-1") == true)
        #expect(s.toggle("php-4-6") == true)
        #expect(FavoritesStore(fileURL: url).all == ["php-4-6", "psa-23-1"])
        #expect(s.toggle("psa-23-1") == false)
        #expect(FavoritesStore(fileURL: url).all == ["php-4-6"])
    }

    @Test func historyKeepsFirstEntryPerDay() {
        let url = tmp(); defer { try? FileManager.default.removeItem(at: url) }
        let h = HistoryStore(fileURL: url)
        h.record(day: "2026-03-08", verseID: "psa-23-1")
        h.record(day: "2026-03-08", verseID: "php-4-6")
        #expect(HistoryStore(fileURL: url).verseID(on: "2026-03-08") == "psa-23-1")
    }

    @Test func corruptOrMissingFilesFallBackToEmpty() throws {
        let url = tmp(); defer { try? FileManager.default.removeItem(at: url) }
        try Data("not json".utf8).write(to: url)
        #expect(FavoritesStore(fileURL: url).all.isEmpty)
        #expect(HistoryStore(fileURL: tmp()).days.isEmpty)
    }

    @Test func missingTranslationFallsBackToWEB() {
        let v = Verse(id: "x", reference: "X", text: ["web": "w"])
        #expect(v.text(for: "kjv") == "w")
    }
}

@Suite struct BackgroundAndTokenTests {
    @Test func manifestFilesExistAndPickIsStablePerDay() throws {
        let root = repoRoot.appending(path: "packages/backgrounds")
        let m = try BackgroundManifest(data: Data(contentsOf: root.appending(path: "manifest.json")))
        for b in m.backgrounds {
            #expect(FileManager.default.fileExists(atPath: root.appending(path: b.file).path), "\(b.file)")
        }
        let lib = try loadLibrary()
        let v = try #require(lib.verse(id: "psa-46-10"))
        let o = VersePicker.ordinal(year: 2026, month: 12, day: 20)
        #expect(m.pick(for: v, ordinal: o) == m.pick(for: v, ordinal: o))
        let picked = try #require(m.pick(for: v, ordinal: o))
        #expect(!Set(picked.tags).isDisjoint(with: v.tags), "picked background should match a verse tag")
    }

    @Test func tokensCoverEveryTheme() throws {
        let t = try DesignTokens(data: Data(contentsOf: repoRoot.appending(path: "packages/tokens/tokens.json")))
        for id in ThemeID.allCases { _ = t.colors(id) }
        #expect(t.colors(.lightPaper).free)
        #expect(!t.colors(.charcoalDark).free)
        #expect(t.typography.scale["verse"] != nil)
    }
}

@Suite struct ExtrasTests {
    private func tmpDir() -> URL { FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) }
    private let json = #"{"explainer":"A gentle reminder.","imageURL":"https://cdn.example/a.jpg"}"#

    @Test func offlineWithNoCacheIsNilNotAnError() async {
        let s = ExtrasService(baseURL: URL(string: "https://cdn.example")!, cacheDirectory: tmpDir()) { _ in throw URLError(.notConnectedToInternet) }
        #expect(await s.load(day: "2026-12-20") == nil)
    }

    @Test func fetchesOnceThenServesCacheOffline() async {
        let dir = tmpDir(); defer { try? FileManager.default.removeItem(at: dir) }
        let payload = json
        let online = ExtrasService(baseURL: URL(string: "https://cdn.example")!, cacheDirectory: dir) { _ in Data(payload.utf8) }
        let first = await online.load(day: "2026-12-20")
        #expect(first?.explainer == "A gentle reminder.")
        #expect(online.cachedImageURL("2026-12-20") != nil)
        let offline = ExtrasService(baseURL: URL(string: "https://cdn.example")!, cacheDirectory: dir) { _ in throw URLError(.notConnectedToInternet) }
        #expect(await offline.load(day: "2026-12-20") == first)
    }

    @Test func extrasForAnotherVerseAreIgnoredAndNotCached() async {
        let dir = tmpDir(); defer { try? FileManager.default.removeItem(at: dir) }
        let payload = #"{"verseId":"psa-23-1","explainer":"Shepherd.","imageURL":"https://cdn.example/a.jpg"}"#
        let s = ExtrasService(baseURL: URL(string: "https://cdn.example")!, cacheDirectory: dir) { _ in Data(payload.utf8) }
        #expect(await s.load(day: "2026-12-20", verseID: "jhn-3-16") == nil)
        #expect(s.cached("2026-12-20") == nil)
        #expect(s.cachedImageURL("2026-12-20") == nil)
        #expect(await s.load(day: "2026-12-20", verseID: "psa-23-1")?.explainer == "Shepherd.")
        #expect(s.cached("2026-12-20", verseID: "jhn-3-16") == nil)
    }

    @Test func serverErrorsAndGarbageAreSilent() async {
        let dir = tmpDir(); defer { try? FileManager.default.removeItem(at: dir) }
        let notFound = ExtrasService(baseURL: URL(string: "https://cdn.example")!, cacheDirectory: dir) { _ in throw URLError(.badServerResponse) }
        #expect(await notFound.load(day: "2026-12-20") == nil)
        let html = ExtrasService(baseURL: URL(string: "https://cdn.example")!, cacheDirectory: dir) { _ in Data("<html>404</html>".utf8) }
        #expect(await html.load(day: "2026-12-20") == nil)
        #expect(html.cached("2026-12-20") == nil)
    }

    @Test func noBaseURLMeansNoExtras() async {
        let s = ExtrasService(baseURL: nil, cacheDirectory: tmpDir())
        #expect(await s.load(day: "2026-12-20") == nil)
    }
}
