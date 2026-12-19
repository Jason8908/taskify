import SwiftUI

struct TaskifyChipTone {
    let foreground: Color
    let background: Color

    static let neutral = TaskifyChipTone(
        foreground: TaskifyTheme.Colors.textPrimary,
        background: TaskifyTheme.Colors.neutralFill
    )

    static let accent = TaskifyChipTone(
        foreground: TaskifyTheme.Colors.accent,
        background: TaskifyTheme.Colors.accentFill
    )

    static func forSection(_ section: AppSection) -> TaskifyChipTone {
        TaskifyChipTone(
            foreground: section == .today ? TaskifyTheme.Colors.todayText : section.accentColor,
            background: section.accentFill
        )
    }

    static func forStatus(_ status: TaskStatus) -> TaskifyChipTone {
        switch status {
        case .todo:
            .neutral
        case .inProgress:
            TaskifyChipTone(
                foreground: TaskifyTheme.Colors.inProgress,
                background: TaskifyTheme.Colors.inProgressFill
            )
        case .done:
            TaskifyChipTone(
                foreground: TaskifyTheme.Colors.done,
                background: TaskifyTheme.Colors.doneFill
            )
        }
    }

    static func forPriority(_ priority: TaskPriority) -> TaskifyChipTone {
        switch priority {
        case .none:
            .neutral
        case .low:
            TaskifyChipTone(
                foreground: TaskifyTheme.Colors.priorityLow,
                background: TaskifyTheme.Colors.priorityLowFill
            )
        case .medium:
            TaskifyChipTone(
                foreground: TaskifyTheme.Colors.priorityMedium,
                background: TaskifyTheme.Colors.priorityMediumFill
            )
        case .high:
            TaskifyChipTone(
                foreground: TaskifyTheme.Colors.priorityHigh,
                background: TaskifyTheme.Colors.priorityHighFill
            )
        }
    }
}

struct TaskifyChip<Leading: View>: View {
    let title: String
    let isSelected: Bool
    let activeForeground: Color
    let activeBackground: Color
    let isCompact: Bool
    private let leading: Leading
    let action: () -> Void

    @ViewState private var isHovered = false

    init(
        title: String,
        isSelected: Bool,
        activeForeground: Color = TaskifyTheme.Colors.textPrimary,
        activeBackground: Color = TaskifyTheme.Colors.neutralFill,
        isCompact: Bool = false,
        @ViewBuilder leading: () -> Leading,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.activeForeground = activeForeground
        self.activeBackground = activeBackground
        self.isCompact = isCompact
        self.leading = leading()
        self.action = action
    }

    init(
        title: String,
        isSelected: Bool,
        tone: TaskifyChipTone,
        isCompact: Bool = false,
        @ViewBuilder leading: () -> Leading,
        action: @escaping () -> Void
    ) {
        self.init(
            title: title,
            isSelected: isSelected,
            activeForeground: tone.foreground,
            activeBackground: tone.background,
            isCompact: isCompact,
            leading: leading,
            action: action
        )
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: isCompact ? 3.5 : 5) {
                leading
                Text(title)
                    .font(TaskifyTheme.Typography.caption.weight(isSelected ? .medium : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? activeForeground : TaskifyTheme.Colors.textSecondary)
            .padding(.horizontal, isCompact ? 6.5 : 9)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isHovered = hovering
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var backgroundColor: Color {
        if isSelected {
            activeBackground
        } else if isHovered {
            TaskifyTheme.Colors.hoverFill
        } else {
            TaskifyTheme.Colors.subtleFill
        }
    }

    private var borderColor: Color {
        isSelected ? activeForeground.opacity(0.24) : .clear
    }
}

extension TaskifyChip where Leading == EmptyView {
    init(
        title: String,
        isSelected: Bool,
        activeForeground: Color = TaskifyTheme.Colors.textPrimary,
        activeBackground: Color = TaskifyTheme.Colors.neutralFill,
        isCompact: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            title: title,
            isSelected: isSelected,
            activeForeground: activeForeground,
            activeBackground: activeBackground,
            isCompact: isCompact,
            leading: { EmptyView() },
            action: action
        )
    }

    init(
        title: String,
        isSelected: Bool,
        tone: TaskifyChipTone,
        isCompact: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            title: title,
            isSelected: isSelected,
            tone: tone,
            isCompact: isCompact,
            leading: { EmptyView() },
            action: action
        )
    }
}
