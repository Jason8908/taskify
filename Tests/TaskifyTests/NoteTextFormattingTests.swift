import Foundation
import Testing
@testable import Taskify

private func noteFormattingCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func noteFormattingDate(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    hour: Int = 0,
    minute: Int = 0,
    calendar: Calendar
) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

@Suite("NoteTextFormatting")
struct NoteTextFormattingTests {
    @Test("display titles use a placeholder for blank text and trim non-empty text")
    func displayTitle() {
        let empty = NoteTextFormatting.displayTitle(for: "")
        #expect(empty.text == "Untitled Note")
        #expect(empty.isPlaceholder)

        let whitespace = NoteTextFormatting.displayTitle(for: " \n\t ")
        #expect(whitespace.text == "Untitled Note")
        #expect(whitespace.isPlaceholder)

        let titled = NoteTextFormatting.displayTitle(for: " \n  Project Notes \t")
        #expect(titled.text == "Project Notes")
        #expect(!titled.isPlaceholder)
    }

    @Test("excerpts omit blank bodies and collapse whitespace")
    func excerptWhitespace() {
        #expect(NoteTextFormatting.excerpt(for: "") == nil)
        #expect(NoteTextFormatting.excerpt(for: " \n\t  ") == nil)
        #expect(NoteTextFormatting.excerpt(for: "  first \t second\nthird  ") == "first second third")
    }

    @Test("excerpts stop at the 280-character body prefix")
    func excerptLengthLimit() {
        let body = String(repeating: "a", count: 279) + "tail beyond the limit"
        let excerpt = NoteTextFormatting.excerpt(for: body)

        #expect(excerpt?.count == 280)
        #expect(excerpt == String(repeating: "a", count: 279) + "t")
    }

    @Test("word counts ignore whitespace and retain punctuation with words")
    func wordCount() {
        #expect(NoteTextFormatting.wordCount(for: "") == 0)
        #expect(NoteTextFormatting.wordCount(for: " \n\t  ") == 0)
        #expect(NoteTextFormatting.wordCount(for: "hello, world!") == 2)
        #expect(NoteTextFormatting.wordCount(for: "one   two\nthree\tfour\n\nfive, six!") == 6)
    }

    @Test("word-count labels are absent for blank bodies and pluralize deterministically")
    func wordCountLabel() {
        #expect(NoteTextFormatting.wordCountLabel(for: "") == nil)
        #expect(NoteTextFormatting.wordCountLabel(for: " \n\t ") == nil)
        #expect(NoteTextFormatting.wordCountLabel(for: "hello") == "1 word")
        #expect(NoteTextFormatting.wordCountLabel(for: "one  two\nthree") == "3 words")
    }

    @Test("relative timestamps cover immediate, recent, and calendar dates")
    func relativeTimestamp() {
        let calendar = noteFormattingCalendar()
        let locale = Locale(identifier: "en_US_POSIX")
        let now = noteFormattingDate(2026, 4, 24, hour: 12, calendar: calendar)
        let cases: [(Date, String)] = [
            (now.addingTimeInterval(-30), "Just now"),
            (now.addingTimeInterval(-5 * 60), "5m ago"),
            (now.addingTimeInterval(-3 * 60 * 60), "3h ago"),
            (noteFormattingDate(2026, 4, 23, hour: 12, calendar: calendar), "Yesterday"),
            (noteFormattingDate(2026, 5, 3, calendar: calendar), "May 3"),
            (noteFormattingDate(2025, 1, 5, calendar: calendar), "Jan 5, 2025"),
        ]

        for (date, expected) in cases {
            #expect(
                NoteTextFormatting.relativeTimestamp(
                    for: date,
                    relativeTo: now,
                    calendar: calendar,
                    locale: locale
                ) == expected
            )
        }
    }

    @Test("updated labels prefix relative timestamps and preserve special labels")
    func updatedLabel() {
        let calendar = noteFormattingCalendar()
        let locale = Locale(identifier: "en_US_POSIX")
        let now = noteFormattingDate(2026, 4, 24, hour: 12, calendar: calendar)
        let cases: [(Date, String)] = [
            (now.addingTimeInterval(-30), "Updated just now"),
            (now.addingTimeInterval(-5 * 60), "Updated 5m ago"),
            (now.addingTimeInterval(-3 * 60 * 60), "Updated 3h ago"),
            (noteFormattingDate(2026, 4, 23, hour: 12, calendar: calendar), "Updated yesterday"),
            (noteFormattingDate(2026, 5, 3, calendar: calendar), "Updated May 3"),
            (noteFormattingDate(2025, 1, 5, calendar: calendar), "Updated Jan 5, 2025"),
        ]

        for (date, expected) in cases {
            #expect(
                NoteTextFormatting.updatedLabel(
                    for: date,
                    relativeTo: now,
                    calendar: calendar,
                    locale: locale
                ) == expected
            )
        }
    }
}
