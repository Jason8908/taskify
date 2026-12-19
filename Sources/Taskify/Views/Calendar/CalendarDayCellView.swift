import Foundation
import SwiftUI

struct CalendarDayCellView: View {
    let cell: CalendarDayCell
    let summary: CalendarDaySummary
    let isSelected: Bool
    let isPastDay: Bool
    let cellSize: CGSize
    let showsTrailingHairline: Bool
    let showsBottomHairline: Bool
    let calendar: Calendar
    let locale: Locale
    let onSelect: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @ViewState private var isHovered = false

    private enum CellEntry: Identifiable {
        case task(TaskItem, isOverdue: Bool)
        case reminder(Reminder)

        var id: String {
            switch self {
            case .task(let task, _): "task-\(task.id.uuidString)"
            case .reminder(let reminder): "reminder-\(reminder.id.uuidString)"
            }
        }
    }

    private struct CellEntryLayout {
        let visibleChips: [CellEntry]
        let footerOverflowCount: Int
        let inlineOverflowCount: Int
        let usesInlineDots: Bool
        let usesFooterDots: Bool
    }

    private var orderedEntries: [CellEntry] {
        let unfinished = summary.tasks
            .filter { $0.status != .done }
            .map { CellEntry.task($0, isOverdue: isPastDay) }
        let reminders = summary.reminders.map { CellEntry.reminder($0) }
        let completed = summary.tasks
            .filter { $0.status == .done }
            .map { CellEntry.task($0, isOverdue: false) }
        return unfinished + reminders + completed
    }

    private var isCompactWidth: Bool {
        cellSize.width < 60
    }

    private var isCompactHeight: Bool {
        cellSize.height < 76
    }

    private var verticalPadding: CGFloat {
        isCompactHeight ? 3.5 : 6
    }

    private var headerSpacing: CGFloat {
        isCompactHeight ? 2.5 : 5
    }

    private var horizontalPadding: CGFloat {
        5.5
    }

    /// Computes how many chips fit cleanly without vertical clipping or bottom crowding at any cell size.
    private var entryLayout: CellEntryLayout {
        let entries = orderedEntries
        guard !entries.isEmpty else {
            return CellEntryLayout(
                visibleChips: [],
                footerOverflowCount: 0,
                inlineOverflowCount: 0,
                usesInlineDots: false,
                usesFooterDots: false
            )
        }

        let headerRowHeight: CGFloat = 20
        let bottomBreath: CGFloat = isCompactHeight ? 2 : 6
        let overhead = verticalPadding + headerRowHeight + headerSpacing + verticalPadding + bottomBreath
        let available = max(0, cellSize.height - overhead)

        // When cells are too narrow for text chips, show compact semantic dots.
        if isCompactWidth {
            if available >= 14 {
                return CellEntryLayout(
                    visibleChips: [],
                    footerOverflowCount: 0,
                    inlineOverflowCount: 0,
                    usesInlineDots: false,
                    usesFooterDots: true
                )
            }
            return CellEntryLayout(
                visibleChips: [],
                footerOverflowCount: 0,
                inlineOverflowCount: 0,
                usesInlineDots: true,
                usesFooterDots: false
            )
        }

        let chipHeight: CGFloat = 18
        let chipGap: CGFloat = 2.5
        let chipStep = chipHeight + chipGap
        let overflowRowHeight: CGFloat = 15
        let maxChipCap = cellSize.height >= 136 ? 4 : 3

        // Not enough vertical space for even a single chip below the numeral -> inline dots in header row.
        if available < chipHeight {
            return CellEntryLayout(
                visibleChips: [],
                footerOverflowCount: 0,
                inlineOverflowCount: 0,
                usesInlineDots: true,
                usesFooterDots: false
            )
        }

        let maxWithoutOverflow = min(maxChipCap, max(0, Int(floor((available + chipGap) / chipStep))))
        if entries.count <= maxWithoutOverflow {
            return CellEntryLayout(
                visibleChips: entries,
                footerOverflowCount: 0,
                inlineOverflowCount: 0,
                usesInlineDots: false,
                usesFooterDots: false
            )
        }

        let maxWithOverflow = min(maxChipCap, max(0, Int(floor((available - overflowRowHeight) / chipStep))))
        if maxWithOverflow >= 1 {
            let shown = Array(entries.prefix(maxWithOverflow))
            return CellEntryLayout(
                visibleChips: shown,
                footerOverflowCount: entries.count - shown.count,
                inlineOverflowCount: 0,
                usesInlineDots: false,
                usesFooterDots: false
            )
        }

        // Room for 1 chip cleanly, but not a separate "+N more" row below -> show 1 chip + inline "+N" in header.
        let shown = Array(entries.prefix(1))
        return CellEntryLayout(
            visibleChips: shown,
            footerOverflowCount: 0,
            inlineOverflowCount: max(0, entries.count - shown.count),
            usesInlineDots: false,
            usesFooterDots: false
        )
    }

    var body: some View {
        let layout = entryLayout

        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: headerSpacing) {
                dayHeaderRow(layout: layout)

                if layout.usesFooterDots {
                    compactEntryDots
                } else if !layout.visibleChips.isEmpty || layout.footerOverflowCount > 0 {
                    VStack(alignment: .leading, spacing: 2.5) {
                        ForEach(layout.visibleChips) { entry in
                            chipView(for: entry)
                        }

                        if layout.footerOverflowCount > 0 {
                            Text(overflowLabel(count: layout.footerOverflowCount))
                                .font(TaskifyTheme.Typography.monoMeta)
                                .foregroundStyle(
                                    cell.isInDisplayedMonth
                                        ? TaskifyTheme.Colors.textTertiary
                                        : TaskifyTheme.Colors.textTertiary.opacity(0.65)
                                )
                                .lineLimit(1)
                                .padding(.leading, 3)
                                .padding(.top, 0.5)
                        }
                    }
                    .opacity(cell.isInDisplayedMonth ? 1.0 : 0.60)
                }

                Spacer(minLength: 0)
            }
            .padding(.top, verticalPadding)
            .padding(.bottom, verticalPadding)
            .padding(.horizontal, horizontalPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(cellBackground)
            .overlay(selectionFrame)
            .overlay(alignment: .trailing) {
                if showsTrailingHairline {
                    TaskifyHairline(.vertical)
                }
            }
            .overlay(alignment: .bottom) {
                if showsBottomHairline {
                    TaskifyHairline(.horizontal)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Day Numeral Header

    private func dayHeaderRow(layout: CellEntryLayout) -> some View {
        HStack(alignment: .center, spacing: 4) {
            if cell.isToday {
                Text("\(cell.dayNumber)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced).monospacedDigit())
                    .foregroundStyle(TaskifyTheme.Colors.accentButtonText)
                    .frame(minWidth: 20, minHeight: 20)
                    .padding(.horizontal, cell.dayNumber >= 10 ? 2.5 : 0)
                    .background(
                        Capsule(style: .continuous)
                            .fill(TaskifyTheme.Colors.accent)
                    )
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    if cell.dayNumber == 1, cellSize.width >= 60 {
                        Text(monthAbbreviation)
                            .font(.system(size: 10.5, weight: .medium, design: .default))
                            .foregroundStyle(
                                isSelected
                                    ? TaskifyTheme.Colors.calendar.opacity(0.85)
                                    : (cell.isInDisplayedMonth
                                        ? TaskifyTheme.Colors.textSecondary
                                        : TaskifyTheme.Colors.textTertiary.opacity(0.70))
                            )
                    }

                    Text("\(cell.dayNumber)")
                        .font(
                            .system(
                                size: 11.5,
                                weight: isSelected ? .semibold : .medium,
                                design: .monospaced
                            )
                            .monospacedDigit()
                        )
                        .foregroundStyle(dayNumeralColor)
                }
                .lineLimit(1)
                .padding(.leading, 3)
                .frame(height: 20, alignment: .center)
            }

            Spacer(minLength: 2)

            if layout.usesInlineDots {
                inlineEntryDots
            } else if layout.inlineOverflowCount > 0 {
                Text("+\(layout.inlineOverflowCount)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced).monospacedDigit())
                    .foregroundStyle(
                        cell.isInDisplayedMonth
                            ? TaskifyTheme.Colors.textTertiary
                            : TaskifyTheme.Colors.textTertiary.opacity(0.65)
                    )
                    .lineLimit(1)
                    .padding(.trailing, 2)
            }
        }
        .frame(height: 20)
    }

    private var monthAbbreviation: String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMM")
        return formatter.string(from: cell.date)
    }

    private func overflowLabel(count: Int) -> String {
        cellSize.width >= 68 ? "+\(count) more" : "+\(count)"
    }

    @ViewBuilder
    private var inlineEntryDots: some View {
        let entries = orderedEntries
        if !entries.isEmpty {
            let maxDots = cellSize.width >= 76 ? 3 : 2
            let shown = Array(entries.prefix(maxDots))
            let remaining = entries.count - shown.count

            HStack(spacing: 2.5) {
                ForEach(shown) { entry in
                    Circle()
                        .fill(dotColor(for: entry))
                        .frame(width: 4.5, height: 4.5)
                }

                if remaining > 0 {
                    Text("+\(remaining)")
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced).monospacedDigit())
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                        .lineLimit(1)
                        .padding(.leading, 1.5)
                }
            }
            .padding(.trailing, 2)
            .opacity(cell.isInDisplayedMonth ? 1.0 : 0.60)
        }
    }

    @ViewBuilder
    private var compactEntryDots: some View {
        let entries = orderedEntries
        if !entries.isEmpty {
            let maxDots = 4
            let shown = Array(entries.prefix(maxDots))
            let remaining = entries.count - shown.count

            HStack(spacing: 3) {
                ForEach(shown) { entry in
                    Circle()
                        .fill(dotColor(for: entry))
                        .frame(width: 5, height: 5)
                }

                if remaining > 0 {
                    Text("+\(remaining)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced).monospacedDigit())
                        .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                        .lineLimit(1)
                }
            }
            .padding(.leading, 3)
            .opacity(cell.isInDisplayedMonth ? 1.0 : 0.60)
        }
    }

    private func dotColor(for entry: CellEntry) -> Color {
        switch entry {
        case .task(let task, let isOverdue):
            if task.status == .done {
                return TaskifyTheme.Colors.done
            }
            return isOverdue ? TaskifyTheme.Colors.overdue : TaskifyTheme.Colors.calendar
        case .reminder:
            return TaskifyTheme.Colors.today
        }
    }

    private var dayNumeralColor: Color {
        if isSelected {
            return TaskifyTheme.Colors.calendar
        }
        if cell.isInDisplayedMonth {
            return TaskifyTheme.Colors.textPrimary
        }
        return TaskifyTheme.Colors.textTertiary.opacity(0.75)
    }

    // MARK: - Cell Surface & Selection Frame

    private var cellBackground: Color {
        if isSelected {
            return TaskifyTheme.Colors.calendarFill.opacity(0.68)
        }
        if isHovered {
            return TaskifyTheme.Colors.hoverFill.opacity(cell.isInDisplayedMonth ? 0.58 : 0.72)
        }
        if !cell.isInDisplayedMonth {
            return colorScheme == .dark
                ? TaskifyTheme.Colors.inspector.opacity(0.72)
                : TaskifyTheme.Colors.subtleFill.opacity(0.55)
        }
        return TaskifyTheme.Colors.canvas
    }

    @ViewBuilder
    private var selectionFrame: some View {
        if isSelected {
            Rectangle()
                .strokeBorder(TaskifyTheme.Colors.calendar.opacity(0.58), lineWidth: 1.5)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Micro-Chips

    @ViewBuilder
    private func chipView(for entry: CellEntry) -> some View {
        switch entry {
        case .task(let task, let isOverdue):
            taskChip(task, isOverdue: isOverdue)
        case .reminder(let reminder):
            reminderChip(reminder)
        }
    }

    private func taskChip(_ task: TaskItem, isOverdue: Bool) -> some View {
        let isDone = task.status == .done
        let barColor: Color = if isDone {
            TaskifyTheme.Colors.done
        } else if isOverdue {
            TaskifyTheme.Colors.overdue
        } else {
            TaskifyTheme.Colors.calendar
        }

        let fillColor: Color = if isDone {
            TaskifyTheme.Colors.doneFill.opacity(0.72)
        } else if isOverdue {
            TaskifyTheme.Colors.overdueFill
        } else {
            TaskifyTheme.Colors.calendarFill
        }

        let textColor: Color = if isDone {
            TaskifyTheme.Colors.textSecondary
        } else if isOverdue {
            TaskifyTheme.Colors.overdue
        } else {
            TaskifyTheme.Colors.textPrimary
        }

        return HStack(spacing: 3.5) {
            if isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(barColor)
            } else {
                Capsule(style: .continuous)
                    .fill(barColor)
                    .frame(width: 2, height: 10)
            }

            Text(task.title)
                .font(.system(size: 10.5, weight: isOverdue ? .medium : .regular))
                .foregroundStyle(textColor)
                .strikethrough(isDone, color: TaskifyTheme.Colors.textTertiary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4.5)
        .frame(maxWidth: .infinity)
        .frame(height: 18)
        .background(
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(fillColor)
        )
        .help(task.title)
    }

    private func reminderChip(_ reminder: Reminder) -> some View {
        let formattedTime = compactReminderTime(reminder.remindAt)
        let displayText = cellSize.width >= 118
            ? "\(formattedTime) \(reminder.title)"
            : reminder.title

        return HStack(spacing: 3.5) {
            Image(systemName: "bell.fill")
                .font(.system(size: 7.5, weight: .semibold))
                .foregroundStyle(TaskifyTheme.Colors.todayText)

            Text(displayText)
                .font(.system(size: 10.5, weight: .regular))
                .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4.5)
        .frame(maxWidth: .infinity)
        .frame(height: 18)
        .background(
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(TaskifyTheme.Colors.todayFill.opacity(0.85))
        )
        .help("\(formattedTime) · \(reminder.title)")
    }

    private func compactReminderTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    // MARK: - Accessibility

    private var accessibilityLabel: String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = .full
        formatter.timeStyle = .none

        var parts = [formatter.string(from: cell.date)]
        if cell.isToday {
            parts.append("today")
        }
        if summary.totalItemCount == 1 {
            parts.append("1 item")
        } else if summary.totalItemCount > 1 {
            parts.append("\(summary.totalItemCount) items")
        }
        if summary.hasOverdueTasks {
            parts.append("has overdue tasks")
        }
        return parts.joined(separator: ", ")
    }
}
