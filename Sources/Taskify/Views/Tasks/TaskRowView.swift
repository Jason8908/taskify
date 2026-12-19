import SwiftUI

struct TaskRowView: View {
    let task: TaskItem
    let isSelected: Bool
    var showsDueDate: Bool = true
    var referenceDate: Date = Date()
    var calendar: Calendar = .current
    var locale: Locale = .autoupdatingCurrent
    let onSelect: () -> Void
    let onToggleCompletion: () -> Void
    let onSetStatus: (TaskStatus) -> Void
    let onDelete: () -> Void

    @ViewState private var isStatusHovered = false

    private var isDone: Bool {
        task.status == .done
    }

    var body: some View {
        HStack(spacing: TaskifyTheme.Spacing.xs + 2) {
            statusButton

            Text(task.title)
                .font(TaskifyTheme.Typography.body)
                .foregroundStyle(isDone ? TaskifyTheme.Colors.textSecondary : TaskifyTheme.Colors.textPrimary)
                .strikethrough(isDone, color: TaskifyTheme.Colors.textTertiary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)

            if task.priority != .none || (showsDueDate && task.dueAt != nil) {
                HStack(spacing: TaskifyTheme.Spacing.xs) {
                    TaskPriorityIndicator(priority: task.priority)
                        .opacity(isDone ? 0.45 : 1.0)

                    if showsDueDate, let dueAt = task.dueAt {
                        DueDatePill(
                            date: dueAt,
                            isCompleted: isDone,
                            relativeTo: referenceDate,
                            calendar: calendar,
                            locale: locale
                        )
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, TaskifyTheme.Spacing.sm)
        .padding(.vertical, 9)
        .taskifyInteractiveRow(isSelected: isSelected)
        .onTapGesture(perform: onSelect)
        .contextMenu {
            ForEach(TaskStatus.allCases, id: \.self) { status in
                Button {
                    onSetStatus(status)
                } label: {
                    if task.status == status {
                        Label(status.displayTitle, systemImage: "checkmark")
                    } else {
                        Text(status.displayTitle)
                    }
                }
            }

            Divider()

            Button("Delete", role: .destructive, action: onDelete)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var statusButton: some View {
        Button(action: onToggleCompletion) {
            TaskStatusIcon(status: task.status, size: 16, isHovered: isStatusHovered)
                .scaleEffect(isStatusHovered ? 1.06 : 1.0)
                .frame(width: 22, height: 22)
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(TaskifyTheme.Animation.quick) {
                isStatusHovered = hovering
            }
        }
        .help(isDone ? "Mark as To Do" : "Mark as Done")
        .accessibilityLabel(isDone ? "Mark \(task.title) as incomplete" : "Mark \(task.title) as complete")
    }
}
