import Foundation
import SwiftUI

struct CalendarSectionView: View {
    var onRequestNewReminder: ((Date?) -> Void)? = nil

    @Environment(\.appDatabase) private var database
    @ViewState private var viewModel: CalendarViewModel?

    var body: some View {
        Group {
            if let viewModel {
                CalendarView(
                    viewModel: viewModel,
                    onRequestNewReminder: onRequestNewReminder
                )
            } else if database == nil {
                EmptyStateView(
                    systemImage: AppSection.calendar.systemImage,
                    title: "Calendar unavailable",
                    message: "The local database could not be opened."
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(TaskifyTheme.Colors.canvas)
            } else {
                TaskifyTheme.Colors.canvas
            }
        }
        .onAppear {
            guard let database else { return }
            if viewModel == nil {
                let model = CalendarViewModel(
                    taskStore: database.tasks,
                    reminderStore: database.reminders
                )
                model.startObserving()
                viewModel = model
            } else {
                viewModel?.startObserving()
            }
        }
        .onDisappear {
            viewModel?.stopObserving()
        }
    }
}

struct CalendarView: View {
    @Bindable var viewModel: CalendarViewModel
    var referenceDate: Date
    var calendar: Calendar
    var locale: Locale
    var onRequestNewReminder: ((Date?) -> Void)?

    @FocusState private var isQuickAddFocused: Bool

    init(
        viewModel: CalendarViewModel,
        referenceDate: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .autoupdatingCurrent,
        onRequestNewReminder: ((Date?) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.referenceDate = referenceDate
        self.calendar = calendar
        self.locale = locale
        self.onRequestNewReminder = onRequestNewReminder
    }

    var body: some View {
        GeometryReader { proxy in
            let trailingWidth = resolvedTrailingWidth(for: proxy.size.width)

            HStack(spacing: 0) {
                CalendarMonthGridView(
                    viewModel: viewModel,
                    referenceDate: referenceDate,
                    calendar: calendar,
                    locale: locale
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                TaskifyHairline(.vertical)

                trailingPane
                    .frame(width: trailingWidth)
                    .frame(maxHeight: .infinity)
                    .background(TaskifyTheme.Colors.inspector)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TaskifyTheme.Colors.canvas)
        .animation(TaskifyTheme.Animation.smooth, value: viewModel.selectedTask != nil)
        .onKeyPress(.escape) {
            if isQuickAddFocused {
                isQuickAddFocused = false
                return .handled
            }
            if viewModel.selectedTask != nil {
                withAnimation(TaskifyTheme.Animation.smooth) {
                    viewModel.clearSelection()
                }
                return .handled
            }
            return .ignored
        }
    }

    @ViewBuilder
    private var trailingPane: some View {
        if let selectedTask = viewModel.selectedTask {
            TaskDetailInspectorView(
                task: selectedTask,
                backTitle: viewModel.formattedSelectedDayShort(locale: locale),
                referenceDate: referenceDate,
                calendar: calendar,
                locale: locale,
                reminders: viewModel.activeReminders(for: selectedTask.id),
                onUpdateTitle: { title, id in
                    Task { await viewModel.updateTitle(title, for: id) }
                },
                onUpdateDetails: { details, id in
                    Task { await viewModel.updateDetails(details, for: id) }
                },
                onSetStatus: { status, id in
                    Task { await viewModel.setStatus(status, for: id) }
                },
                onSetPriority: { priority, id in
                    Task { await viewModel.updatePriority(priority, for: id) }
                },
                onUpdateDueDate: { date, id in
                    Task { await viewModel.updateDueDate(date, for: id) }
                },
                onApplyDuePreset: { preset, id in
                    Task { await viewModel.applyDuePreset(preset, for: id) }
                },
                onAddReminder: { taskId, remindAt in
                    Task { await viewModel.addReminder(for: taskId, remindAt: remindAt) }
                },
                onSnoozeReminder: { reminderId, preset in
                    Task { await viewModel.snoozeReminder(id: reminderId, preset: preset) }
                },
                onDismissReminder: { reminderId in
                    Task { await viewModel.dismissReminder(id: reminderId) }
                },
                onDeleteReminder: { reminderId in
                    Task { await viewModel.deleteReminder(id: reminderId) }
                },
                onDelete: { id in
                    Task { await viewModel.deleteTask(id: id) }
                },
                onClose: {
                    withAnimation(TaskifyTheme.Animation.smooth) {
                        viewModel.clearSelection()
                    }
                }
            )
            .transition(.opacity.combined(with: .move(edge: .trailing)))
        } else {
            CalendarDayAgendaView(
                viewModel: viewModel,
                referenceDate: referenceDate,
                calendar: calendar,
                locale: locale,
                isQuickAddFocused: $isQuickAddFocused,
                onRequestNewReminder: onRequestNewReminder
            )
            .transition(.opacity)
        }
    }

    private func resolvedTrailingWidth(for totalWidth: CGFloat) -> CGFloat {
        let preferred = TaskifyTheme.Layout.calendarAgendaWidth
        guard totalWidth > 0 else { return preferred }
        return min(preferred, max(280, totalWidth * 0.39))
    }
}
