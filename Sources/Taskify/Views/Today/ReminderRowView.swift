import Foundation
import SwiftUI

struct ReminderRowView: View {
    let reminder: Reminder
    var linkedTaskTitle: String? = nil
    var isSelected: Bool = false
    var isCompact: Bool = false
    var calendar: Calendar = .current
    var locale: Locale = .autoupdatingCurrent
    var onSnooze: ((ReminderSnoozePreset) -> Void)? = nil
    let onDismiss: () -> Void

    @ViewState private var isSnoozeHovered = false
    @ViewState private var isDismissHovered = false

    private var distinctLinkedTaskTitle: String? {
        guard let linkedTaskTitle else { return nil }
        let trimmedLinked = linkedTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedLinked.isEmpty else { return nil }
        let trimmedReminder = reminder.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedLinked.caseInsensitiveCompare(trimmedReminder) == .orderedSame
            ? nil
            : trimmedLinked
    }

    var body: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs + 2) {
            Image(systemName: "bell")
                .font(.system(size: isCompact ? 12.5 : 13.5, weight: .medium))
                .foregroundStyle(TaskifyTheme.Colors.today)
                .frame(width: isCompact ? 20 : 22, height: 22)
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

                        if let linkedTitle = distinctLinkedTaskTitle {
                            Text("·")
                                .font(TaskifyTheme.Typography.caption)
                                .foregroundStyle(TaskifyTheme.Colors.textTertiary)

                            Image(systemName: "link")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                                .accessibilityHidden(true)

                            Text(linkedTitle)
                                .font(TaskifyTheme.Typography.caption)
                                .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                } else if let linkedTitle = distinctLinkedTaskTitle {
                    HStack(spacing: TaskifyTheme.Spacing.xxs) {
                        Image(systemName: "link")
                            .font(.system(size: 9.5, weight: .medium))
                            .accessibilityHidden(true)

                        Text(linkedTitle)
                            .font(TaskifyTheme.Typography.caption)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if isCompact {
                HStack(spacing: 2) {
                    if let onSnooze {
                        compactSnoozeMenu(onSnooze: onSnooze)
                    }

                    compactDismissButton
                }
                .fixedSize(horizontal: true, vertical: false)
            } else {
                HStack(spacing: 6) {
                    Text(formattedTime)
                        .font(TaskifyTheme.Typography.monoMeta)
                        .foregroundStyle(TaskifyTheme.Colors.textSecondary)
                        .padding(.trailing, 4)

                    if let onSnooze {
                        standardSnoozeMenu(onSnooze: onSnooze)
                    }

                    dismissButton
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, TaskifyTheme.Spacing.sm)
        .padding(.vertical, 9)
        .taskifyInteractiveRow(isSelected: isSelected)
        .contextMenu {
            if let onSnooze {
                Menu("Snooze") {
                    ForEach(ReminderSnoozePreset.allCases) { preset in
                        Button(preset.title) {
                            onSnooze(preset)
                        }
                    }
                }
            }

            Button("Dismiss", action: onDismiss)
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Standard Controls (Today)

    private func standardSnoozeMenu(onSnooze: @escaping (ReminderSnoozePreset) -> Void) -> some View {
        Menu {
            ForEach(ReminderSnoozePreset.allCases) { preset in
                Button(preset.title) {
                    onSnooze(preset)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "zzz")
                    .font(.system(size: 9.5, weight: .medium))
                    .accessibilityHidden(true)

                Text("Snooze")
                    .font(TaskifyTheme.Typography.caption.weight(.medium))

                Image(systemName: "chevron.down")
                    .font(.system(size: 7.5, weight: .semibold))
                    .foregroundStyle(TaskifyTheme.Colors.textTertiary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(
                isSnoozeHovered
                    ? TaskifyTheme.Colors.textPrimary
                    : TaskifyTheme.Colors.textSecondary
            )
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(
                RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                    .fill(isSnoozeHovered ? TaskifyTheme.Colors.hoverFill : TaskifyTheme.Colors.subtleFill)
            )
            .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isSnoozeHovered = hovering
            }
        }
        .help("Snooze reminder")
        .accessibilityLabel("Snooze \(reminder.title)")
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
                .padding(.vertical, 3.5)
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

    // MARK: - Compact Controls (Calendar Day Agenda)

    private func compactSnoozeMenu(onSnooze: @escaping (ReminderSnoozePreset) -> Void) -> some View {
        Menu {
            ForEach(ReminderSnoozePreset.allCases) { preset in
                Button(preset.title) {
                    onSnooze(preset)
                }
            }
        } label: {
            Image(systemName: "zzz")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(
                    isSnoozeHovered
                        ? TaskifyTheme.Colors.textPrimary
                        : TaskifyTheme.Colors.textTertiary
                )
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous)
                        .fill(isSnoozeHovered ? TaskifyTheme.Colors.hoverFill : .clear)
                )
                .contentShape(RoundedRectangle(cornerRadius: TaskifyTheme.Radius.small, style: .continuous))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isSnoozeHovered = hovering
            }
        }
        .help("Snooze reminder")
        .accessibilityLabel("Snooze \(reminder.title)")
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
