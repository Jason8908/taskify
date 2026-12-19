import Foundation
import SwiftUI

enum NoteTextFormatting {
    static let untitledPlaceholder = "Untitled Note"

    static func displayTitle(for title: String) -> (text: String, isPlaceholder: Bool) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return (untitledPlaceholder, true)
        }
        return (trimmed, false)
    }

    static func excerpt(for body: String) -> String? {
        let trimmedPrefix = body.prefix(280)
        let collapsed = trimmedPrefix
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        return collapsed.isEmpty ? nil : collapsed
    }

    static func wordCount(for body: String) -> Int {
        body.split(whereSeparator: \.isWhitespace).count
    }

    static func wordCountLabel(for body: String) -> String? {
        let count = wordCount(for: body)
        guard count > 0 else { return nil }
        return count == 1 ? "1 word" : "\(count) words"
    }

    static func relativeTimestamp(
        for date: Date,
        relativeTo referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) -> String {
        let elapsed = referenceDate.timeIntervalSince(date)

        if elapsed >= -60, elapsed < 60 {
            return "Just now"
        }

        if elapsed >= 60, elapsed < 3600 {
            let minutes = max(1, Int(elapsed / 60))
            return "\(minutes)m ago"
        }

        if elapsed >= 3600, elapsed < 86400, calendar.isDate(date, inSameDayAs: referenceDate) {
            let hours = max(1, Int(elapsed / 3600))
            return "\(hours)h ago"
        }

        if let yesterday = calendar.date(byAdding: .day, value: -1, to: referenceDate),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        let nowYear = calendar.component(.year, from: referenceDate)
        let dateYear = calendar.component(.year, from: date)
        formatter.setLocalizedDateFormatFromTemplate(nowYear == dateYear ? "MMMd" : "yMMMd")
        return formatter.string(from: date)
    }

    static func updatedLabel(
        for date: Date,
        relativeTo referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent
    ) -> String {
        let formatted = relativeTimestamp(
            for: date,
            relativeTo: referenceDate,
            calendar: calendar,
            locale: locale
        )
        switch formatted {
        case "Just now":
            return "Updated just now"
        case "Yesterday":
            return "Updated yesterday"
        default:
            return "Updated \(formatted)"
        }
    }
}

struct NoteRowView: View {
    let note: Note
    let linkedTask: TaskItem?
    let isSelected: Bool
    var referenceDate: Date = Date()
    var calendar: Calendar = .current
    var locale: Locale = .autoupdatingCurrent
    let onSelect: () -> Void
    let onDelete: () -> Void

    private var titleInfo: (text: String, isPlaceholder: Bool) {
        NoteTextFormatting.displayTitle(for: note.title)
    }

    private var excerpt: String? {
        NoteTextFormatting.excerpt(for: note.body)
    }

    private var timestamp: String {
        NoteTextFormatting.relativeTimestamp(
            for: note.updatedAt,
            relativeTo: referenceDate,
            calendar: calendar,
            locale: locale
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: TaskifyTheme.Spacing.xs) {
                Text(titleInfo.text)
                    .font(TaskifyTheme.Typography.body.weight(titleInfo.isPlaceholder ? .regular : .medium))
                    .foregroundStyle(
                        titleInfo.isPlaceholder
                            ? TaskifyTheme.Colors.textSecondary
                            : TaskifyTheme.Colors.textPrimary
                    )
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(timestamp)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }

            if let excerpt {
                Text(excerpt)
                    .font(TaskifyTheme.Typography.caption)
                    .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            if let linkedTask {
                HStack(spacing: 4) {
                    Image(systemName: "checklist")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(
                            linkedTask.status == .done
                                ? TaskifyTheme.Colors.textTertiary
                                : TaskifyTheme.Colors.accent.opacity(0.85)
                        )
                        .accessibilityHidden(true)

                    Text(linkedTask.title)
                        .font(.caption)
                        .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .padding(.top, 1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .taskifyInteractiveRow(isSelected: isSelected)
        .onTapGesture(perform: onSelect)
        .contextMenu {
            Button("Delete", role: .destructive, action: onDelete)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
