import SwiftUI

extension TaskStatus {
    var displayTitle: String {
        switch self {
        case .todo: "To Do"
        case .inProgress: "In Progress"
        case .done: "Done"
        }
    }
}

extension TaskPriority {
    var displayTitle: String {
        switch self {
        case .none: "None"
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        }
    }
}

struct TaskStatusIcon: View {
    let status: TaskStatus
    var size: CGFloat = 15

    var body: some View {
        ZStack {
            switch status {
            case .todo:
                Circle()
                    .strokeBorder(TaskifyTheme.Colors.textTertiary, lineWidth: strokeWidth)

            case .inProgress:
                Circle()
                    .strokeBorder(TaskifyTheme.Colors.inProgress, lineWidth: strokeWidth)
                Circle()
                    .trim(from: 0, to: 0.5)
                    .fill(TaskifyTheme.Colors.inProgress)
                    .rotationEffect(.degrees(-90))
                    .padding(size * 0.19)

            case .done:
                Circle()
                    .fill(TaskifyTheme.Colors.done)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.52, weight: .bold))
                    .foregroundStyle(TaskifyTheme.Colors.doneCheckmark)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(status.displayTitle)
    }

    private var strokeWidth: CGFloat {
        max(1.25, size * 0.1)
    }
}

struct TaskStatusBadge: View {
    let status: TaskStatus

    var body: some View {
        HStack(spacing: TaskifyTheme.Spacing.xxs + 1) {
            TaskStatusIcon(status: status, size: 11)
            Text(status.displayTitle)
                .font(TaskifyTheme.Typography.caption.weight(.medium))
                .foregroundStyle(foregroundColor)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .fill(backgroundColor)
        )
        .accessibilityElement(children: .combine)
    }

    private var foregroundColor: Color {
        switch status {
        case .todo: TaskifyTheme.Colors.textSecondary
        case .inProgress: TaskifyTheme.Colors.inProgress
        case .done: TaskifyTheme.Colors.done
        }
    }

    private var backgroundColor: Color {
        switch status {
        case .todo: TaskifyTheme.Colors.subtleFill
        case .inProgress: TaskifyTheme.Colors.inProgressFill
        case .done: TaskifyTheme.Colors.doneFill
        }
    }
}

struct TaskPriorityIndicator: View {
    let priority: TaskPriority
    var showsLabel: Bool = false

    var body: some View {
        if priority != .none {
            HStack(spacing: TaskifyTheme.Spacing.xxs) {
                priorityBars
                if showsLabel {
                    Text(priority.displayTitle)
                        .font(TaskifyTheme.Typography.caption.weight(.medium))
                        .foregroundStyle(activeColor)
                }
            }
            .help("\(priority.displayTitle) priority")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(priority.displayTitle) priority")
        }
    }

    private var priorityBars: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(1...3, id: \.self) { level in
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(level <= priority.rawValue ? activeColor : TaskifyTheme.Colors.subtleBorder)
                    .frame(width: 2, height: CGFloat(level * 3 + 1))
            }
        }
        .frame(height: 10, alignment: .bottom)
    }

    private var activeColor: Color {
        switch priority {
        case .none: TaskifyTheme.Colors.textTertiary
        case .low: TaskifyTheme.Colors.priorityLow
        case .medium: TaskifyTheme.Colors.priorityMedium
        case .high: TaskifyTheme.Colors.priorityHigh
        }
    }
}

struct DueDatePill: View {
    let formatted: FormattedDueDate
    var showsIcon: Bool = true

    init(
        date: Date,
        isCompleted: Bool = false,
        relativeTo now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        showsIcon: Bool = true
    ) {
        self.formatted = DueDateFormatter.format(
            date,
            isCompleted: isCompleted,
            relativeTo: now,
            calendar: calendar,
            locale: locale)
        self.showsIcon = showsIcon
    }

    init(formatted: FormattedDueDate, showsIcon: Bool = true) {
        self.formatted = formatted
        self.showsIcon = showsIcon
    }

    var body: some View {
        HStack(spacing: TaskifyTheme.Spacing.xxs) {
            if showsIcon {
                Image(systemName: "calendar")
                    .font(.system(size: 10, weight: .medium))
            }

            Text(formatted.text)
                .font(TaskifyTheme.Typography.numericCaption)
        }
        .foregroundStyle(foregroundColor)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                .fill(backgroundColor)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var foregroundColor: Color {
        switch formatted.urgency {
        case .overdue: TaskifyTheme.Colors.overdue
        case .today: TaskifyTheme.Colors.todayText
        case .upcoming: TaskifyTheme.Colors.textSecondary
        case .neutral: TaskifyTheme.Colors.textTertiary
        }
    }

    private var backgroundColor: Color {
        switch formatted.urgency {
        case .overdue: TaskifyTheme.Colors.overdueFill
        case .today: TaskifyTheme.Colors.todayFill
        case .upcoming: TaskifyTheme.Colors.subtleFill
        case .neutral: TaskifyTheme.Colors.subtleFill.opacity(0.7)
        }
    }

    private var accessibilityText: String {
        switch formatted.urgency {
        case .overdue: "Overdue, \(formatted.text)"
        case .today, .upcoming, .neutral: "Due \(formatted.text)"
        }
    }
}
