import Foundation

public struct Verse: Equatable, Sendable, Identifiable {
    public let id: String
    public let reference: String
    public let book: String
    public let bookNumber: Int
    public let chapter: Int
    public let verse: Int
    public let text: [String: String]
    public let tags: [String]

    public init(id: String, reference: String, book: String = "", bookNumber: Int = 0,
                chapter: Int = 0, verse: Int = 0, text: [String: String], tags: [String] = []) {
        self.id = id
        self.reference = reference
        self.book = book
        self.bookNumber = bookNumber
        self.chapter = chapter
        self.verse = verse
        self.text = text
        self.tags = tags
    }

    /// Falls back to WEB (always present) when the requested translation is missing.
    public func text(for translation: String) -> String {
        text[translation] ?? text["web"] ?? ""
    }
}

public enum LibraryError: Error, Equatable {
    case missingWEB(String)
    case unknownPlanVerse(String)
    case emptyLibrary
}

struct BookFile: Decodable {
    struct Entry: Decodable { let chapter: Int; let verse: Int; let text: String }
    let translation: String
    let code: String
    let book: String
    let bookNumber: Int
    let verses: [Entry]
}

struct PlanFile: Decodable {
    struct Entry: Decodable { let id: String; let tags: [String]? }
    let verses: [Entry]
}

/// Bible text lives in packages/verses/text/<translation>/<NN>-<book>.json and the curated
/// daily order in plans/daily-curated.json, so adding verses never touches code.
public struct VerseLibrary: Sendable {
    /// Every verse in canonical order (book, chapter, verse): used by in-order readers.
    public let canonical: [Verse]
    /// Verses in the curated plan's order: used by the default daily pick.
    public let curated: [Verse]

    public init(bookFiles: [Data], planFile: Data) throws {
        let decoder = JSONDecoder()
        let books = try bookFiles.map { try decoder.decode(BookFile.self, from: $0) }
        let plan = try decoder.decode(PlanFile.self, from: planFile)

        var byID: [String: Verse] = [:]
        for b in books where b.translation == "web" {
            for e in b.verses {
                let id = "\(b.code)-\(e.chapter)-\(e.verse)"
                byID[id] = Verse(id: id, reference: "\(b.book) \(e.chapter):\(e.verse)", book: b.book,
                                 bookNumber: b.bookNumber, chapter: e.chapter, verse: e.verse, text: ["web": e.text])
            }
        }
        for b in books where b.translation != "web" {
            for e in b.verses {
                let id = "\(b.code)-\(e.chapter)-\(e.verse)"
                guard var v = byID[id] else { throw LibraryError.missingWEB(id) }
                var text = v.text
                text[b.translation] = e.text
                v = Verse(id: v.id, reference: v.reference, book: v.book, bookNumber: v.bookNumber,
                          chapter: v.chapter, verse: v.verse, text: text)
                byID[id] = v
            }
        }

        canonical = byID.values.sorted {
            ($0.bookNumber, $0.chapter, $0.verse) < ($1.bookNumber, $1.chapter, $1.verse)
        }
        guard !canonical.isEmpty else { throw LibraryError.emptyLibrary }

        var ordered: [Verse] = []
        for entry in plan.verses {
            guard let v = byID[entry.id] else { throw LibraryError.unknownPlanVerse(entry.id) }
            ordered.append(Verse(id: v.id, reference: v.reference, book: v.book, bookNumber: v.bookNumber,
                                 chapter: v.chapter, verse: v.verse, text: v.text, tags: entry.tags ?? []))
        }
        curated = ordered.isEmpty ? canonical : ordered
    }

    /// Reads `text/*/*.json` and `plans/daily-curated.json` under `directory` (the verses package folder).
    public init(directory: URL) throws {
        let fm = FileManager.default
        var files: [Data] = []
        let textRoot = directory.appending(path: "text")
        for translation in try fm.contentsOfDirectory(atPath: textRoot.path).sorted() {
            let dir = textRoot.appending(path: translation)
            for name in try fm.contentsOfDirectory(atPath: dir.path).sorted() where name.hasSuffix(".json") {
                files.append(try Data(contentsOf: dir.appending(path: name)))
            }
        }
        try self.init(bookFiles: files, planFile: Data(contentsOf: directory.appending(path: "plans/daily-curated.json")))
    }

    public func verse(id: String) -> Verse? {
        curated.first { $0.id == id } ?? canonical.first { $0.id == id }
    }
}
