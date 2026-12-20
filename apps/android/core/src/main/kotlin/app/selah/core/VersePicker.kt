package app.selah.core

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/**
 * Deterministic daily verse: the user's local calendar date alone decides the index,
 * so DST and timezone offsets can never change the result. Must match picker_cases.json.
 */
object VersePicker {
    private const val ORDINAL_OFFSET = 719_163L

    /** Proleptic Gregorian ordinal where 0001-01-01 is 1. */
    fun ordinal(date: LocalDate): Long = date.toEpochDay() + ORDINAL_OFFSET

    fun index(date: LocalDate, count: Int): Int {
        require(count > 0) { "verse library is empty" }
        return Math.floorMod(ordinal(date), count.toLong()).toInt()
    }

    fun localDate(instant: Instant, zone: ZoneId): LocalDate = instant.atZone(zone).toLocalDate()

    fun verse(date: LocalDate, library: VerseLibrary): Verse =
        library.curated[index(date, library.curated.size)]

    fun verse(instant: Instant, zone: ZoneId, library: VerseLibrary): Verse =
        verse(localDate(instant, zone), library)
}

/**
 * How the user wants to meet Scripture: the curated daily verse everyone sees,
 * or walking the text in canonical order from a chosen start day.
 */
sealed interface ReadingMode {
    fun verse(date: LocalDate, library: VerseLibrary): Verse

    data object Curated : ReadingMode {
        override fun verse(date: LocalDate, library: VerseLibrary) = VersePicker.verse(date, library)
    }

    data class InOrder(val startDay: LocalDate) : ReadingMode {
        override fun verse(date: LocalDate, library: VerseLibrary): Verse {
            val n = library.canonical.size.toLong()
            val r = Math.floorMod(VersePicker.ordinal(date) - VersePicker.ordinal(startDay), n)
            return library.canonical[r.toInt()]
        }
    }
}
