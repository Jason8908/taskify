import Foundation
import SwiftUI

struct ReminderRowView: View {
    let reminder: Reminder
    var linkedTaskTitle: String? = nil
    var isSelected: Bool = false
    var isCompact: Bool = false
    var calendar: Calendar = .current
    var locale: Locale = .autoupdatingCurrent
    let onDismiss: () -> Void

    @ViewState private var isDismissHovered = false

    var body: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs + 2) {
            Image(systemName: "bell")
                .font(.system(size: isCompact ? 13 : 13.5, weight: .medium))
                .foregroundStyle(TaskifyTheme.Colors.today.opacity(0.85))
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title)
                    .font(TaskifyTheme.Typography.body)
                    .foregroundStyle(TaskifyTheme.Colors.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if isCompact {
                    HStack(spacing: TaskifyTheme.Spacing.xxs) {
                        Text(formattedTime)
                            .font(TaskifyTheme.Typography.monoMeta)
                            .foregroundStyle(TaskifyTheme.Colors.textSecondary)

                        if let linkedTaskTitle, !linkedTaskTitle.isEmpty {
                            Text("·")
                                .font(TaskifyTheme.Typography.caption)
                                .foregroundStyle(TaskifyTheme.Colors.textTertiary)

                            Image(systemName: "link")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                                .accessibilityHidden(true)

                            Text(linkedTaskTitle)
                                .font(TaskifyTheme.Typography.caption)
                                .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                } else if let linkedTaskTitle, !linkedTaskTitle.isEmpty {
                    HStack(spacing: TaskifyTheme.Spacing.xxs) {
                        Image(systemName: "link")
                            .font(.system(size: 9.5, weight: .medium))
                            .accessibilityHidden(true)

                        Text(linkedTaskTitle)
                            .font(TaskifyTheme.Typography.caption)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if isCompact {
                compactDismissButton
            } else {
                HStack(spacing: TaskifyTheme.Spacing.xs + 2) {
                    Text(formattedTime)
                        .font(TaskifyTheme.Typography.numericCaption)
                        .foregroundStyle(TaskifyTheme.Colors.textSecondary)

                    dismissButton
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, TaskifyTheme.Spacing.sm)
        .padding(.vertical, 9)
        .taskifyInteractiveRow(isSelected: isSelected)
        .contextMenu {
            Button("Dismiss", action: onDismiss)
        }
        .accessibilityElement(children: .contain)
    }

    private var compactDismissButton: some View {
        Button(action: onDismiss) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(
                    isDismissHovered
                        ? TaskifyTheme.Colors.textPrimary
                        : TaskifyTheme.Colors.textTertiary
                )
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isDismissHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isDismissHovered = hovering
            }
        }
        .help("Dismiss reminder")
        .accessibilityLabel("Dismiss \(reminder.title)")
    }

    private var dismissButton: some View {
        Button(action: onDismiss) {
            Text("Dismiss")
                .font(TaskifyTheme.Typography.caption.weight(.medium))
                .foregroundStyle(
                    isDismissHovered
                        ? TaskifyTheme.Colors.textPrimary
                        : TaskifyTheme.Colors.textSecondary
                )
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isDismissHovered ? TaskifyTheme.Colors.hoverFill : TaskifyTheme.Colors.subtleFill)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isDismissHovered = hovering
            }
        }
        .help("Dismiss reminder")
        .accessibilityLabel("Dismiss \(reminder.title)")
    }

    private var formattedTime: String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: reminder.remindAt)
    }
}
