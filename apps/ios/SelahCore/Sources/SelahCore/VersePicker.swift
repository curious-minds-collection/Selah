import Foundation

/// Deterministic daily verse: the user's local calendar date alone decides the index,
/// so DST and timezone offsets can never change the result. Must match picker_cases.json.
public enum VersePicker {
    /// Proleptic Gregorian ordinal where 0001-01-01 is 1.
    public static func ordinal(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        let daysSince1970 = era * 146_097 + doe - 719_468
        return daysSince1970 + 719_163
    }

    public static func ordinal(_ c: DateComponents) -> Int {
        ordinal(year: c.year!, month: c.month!, day: c.day!)
    }

    public static func index(year: Int, month: Int, day: Int, count: Int) -> Int {
        precondition(count > 0, "verse library is empty")
        let r = ordinal(year: year, month: month, day: day) % count
        return r < 0 ? r + count : r
    }

    public static func localDate(_ instant: Date, in timeZone: TimeZone) -> DateComponents {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal.dateComponents([.year, .month, .day], from: instant)
    }

    public static func verse(for instant: Date, in timeZone: TimeZone, library: VerseLibrary) -> Verse {
        verse(on: localDate(instant, in: timeZone), library: library)
    }

    public static func verse(on day: DateComponents, library: VerseLibrary) -> Verse {
        library.curated[index(year: day.year!, month: day.month!, day: day.day!, count: library.curated.count)]
    }
}

/// How the user wants to meet Scripture: the curated daily verse everyone sees,
/// or walking the text in canonical order from a chosen start day.
public enum ReadingMode: Codable, Equatable, Sendable {
    case curated
    case inOrder(startDay: String)

    public func verse(on day: DateComponents, library: VerseLibrary) -> Verse {
        switch self {
        case .curated:
            return VersePicker.verse(on: day, library: library)
        case .inOrder(let start):
            let parts = start.split(separator: "-").compactMap { Int($0) }
            let startOrdinal = parts.count == 3
                ? VersePicker.ordinal(year: parts[0], month: parts[1], day: parts[2])
                : VersePicker.ordinal(day)
            let n = library.canonical.count
            let r = (VersePicker.ordinal(day) - startOrdinal) % n
            return library.canonical[r < 0 ? r + n : r]
        }
    }
}
