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
    var size: CGFloat = 16
    var isHovered: Bool = false

    private var cornerRadius: CGFloat {
        size * (5.0 / 16.0)
    }

    private var strokeWidth: CGFloat {
        max(1.25, size * 0.092)
    }

    private var outerShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    var body: some View {
        ZStack {
            switch status {
            case .todo:
                outerShape
                    .fill(isHovered ? TaskifyTheme.Colors.accentFill.opacity(0.65) : .clear)
                outerShape
                    .strokeBorder(
                        isHovered
                            ? TaskifyTheme.Colors.accent
                            : TaskifyTheme.Colors.textTertiary.opacity(0.78),
                        lineWidth: strokeWidth
                    )

            case .inProgress:
                outerShape
                    .fill(TaskifyTheme.Colors.inProgressFill.opacity(isHovered ? 0.90 : 0.55))
                outerShape
                    .strokeBorder(TaskifyTheme.Colors.inProgress, lineWidth: strokeWidth)
                inProgressFill

            case .done:
                outerShape
                    .fill(TaskifyTheme.Colors.done.opacity(isHovered ? 0.88 : 1.0))
                    .transition(.scale(scale: 0.78).combined(with: .opacity))
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.54, weight: .bold))
                    .foregroundStyle(TaskifyTheme.Colors.doneCheckmark)
                    .transition(.scale(scale: 0.45).combined(with: .opacity))
            }
        }
        .frame(width: size, height: size)
        .animation(TaskifyTheme.Animation.checkbox, value: status)
        .animation(TaskifyTheme.Animation.quick, value: isHovered)
        .keyframeAnimator(initialValue: 1.0, trigger: status == .done) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(
                    status == .done ? 1.13 : 0.94,
                    duration: 0.11,
                    spring: .snappy(duration: 0.16, extraBounce: 0.22)
                )
                SpringKeyframe(
                    1.0,
                    duration: 0.24,
                    spring: .bouncy(duration: 0.24, extraBounce: 0.16)
                )
            }
        }
        .accessibilityLabel(status.displayTitle)
    }

    private var inProgressFill: some View {
        let inset = max(2.2, size * 0.205)
        let innerSize = max(0, size - inset * 2)
        let innerRadius = max(1.4, cornerRadius - inset * 0.65)

        return RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
            .fill(TaskifyTheme.Colors.inProgress)
            .frame(width: innerSize, height: innerSize)
            .mask(
                HStack(spacing: 0) {
                    Rectangle()
                        .frame(width: innerSize * 0.52)
                    Spacer(minLength: 0)
                }
            )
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

    @ViewBuilder
    var body: some View {
        switch formatted.displayStyle {
        case .overduePill, .todayPill:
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

        case .inlinePlain:
            Text(formatted.text)
                .font(TaskifyTheme.Typography.monoMeta)
                .foregroundStyle(foregroundColor)
                .accessibilityLabel(accessibilityText)
        }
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
        case .upcoming, .neutral: .clear
        }
    }

    private var accessibilityText: String {
        switch formatted.urgency {
        case .overdue: "Overdue, \(formatted.text)"
        case .today, .upcoming, .neutral: "Due \(formatted.text)"
        }
    }
}
