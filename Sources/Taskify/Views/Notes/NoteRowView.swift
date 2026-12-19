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

    @Environment(\.colorScheme) private var colorScheme
    @ViewState private var isHovered = false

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

    private var rowShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TaskifyTheme.Radius.medium, style: .continuous)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: TaskifyTheme.Spacing.xs) {
                Text(titleInfo.text)
                    .font(
                        titleInfo.isPlaceholder
                            ? TaskifyTheme.Typography.noteRowTitle.italic()
                            : TaskifyTheme.Typography.noteRowTitle
                    )
                    .tracking(-0.10)
                    .foregroundStyle(
                        titleInfo.isPlaceholder
                            ? TaskifyTheme.Colors.textTertiary
                            : TaskifyTheme.Colors.textPrimary
                    )
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(timestamp)
                    .font(TaskifyTheme.Typography.monoMeta)
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }

            if let excerpt {
                Text(excerpt)
                    .font(TaskifyTheme.Typography.caption)
                    .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                    .lineSpacing(2.5)
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let linkedTask {
                linkedTaskChip(for: linkedTask)
                    .padding(.top, 2)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(rowBackground)
        .contentShape(rowShape)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .onTapGesture(perform: onSelect)
        .contextMenu {
            Button("Delete", role: .destructive, action: onDelete)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var rowBackground: some View {
        if isSelected {
            rowShape
                .fill(TaskifyTheme.Colors.elevatedSurface)
                .overlay(
                    rowShape
                        .strokeBorder(
                            colorScheme == .dark
                                ? TaskifyTheme.Colors.subtleBorder
                                : TaskifyTheme.Colors.hairline,
                            lineWidth: 1
                        )
                )
                .taskifyTopRim(cornerRadius: TaskifyTheme.Radius.medium)
                .shadow(
                    color: TaskifyTheme.Elevation.subtle.color(for: colorScheme),
                    radius: TaskifyTheme.Elevation.subtle.radius,
                    y: TaskifyTheme.Elevation.subtle.y
                )
        } else if isHovered {
            rowShape
                .fill(TaskifyTheme.Colors.hoverFill)
        }
    }

    private func linkedTaskChip(for task: TaskItem) -> some View {
        let isCompleted = task.status == .done
        let chipShape = RoundedRectangle(cornerRadius: TaskifyTheme.Radius.xSmall, style: .continuous)

        return HStack(spacing: 4) {
            Image(systemName: isCompleted ? "checkmark.circle.fill" : "checklist")
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(
                    isCompleted
                        ? TaskifyTheme.Colors.textTertiary
                        : TaskifyTheme.Colors.notes
                )
                .accessibilityHidden(true)

            Text(task.title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(
                    isCompleted
                        ? TaskifyTheme.Colors.textTertiary
                        : TaskifyTheme.Colors.notes
                )
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 6.5)
        .padding(.vertical, 2.5)
        .background(
            chipShape
                .fill(isCompleted ? TaskifyTheme.Colors.subtleFill : TaskifyTheme.Colors.notesFill)
        )
        .overlay(
            chipShape
                .strokeBorder(
                    isCompleted
                        ? TaskifyTheme.Colors.hairline
                        : TaskifyTheme.Colors.notesBorder.opacity(0.65),
                    lineWidth: 0.75
                )
        )
    }
}
