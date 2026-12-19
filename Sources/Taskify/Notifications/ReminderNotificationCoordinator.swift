import Foundation
import Observation

@Observable @MainActor
final class ReminderNotificationCoordinator {
    private(set) var authorizationState: NotificationAuthorizationState = .notDetermined
    private(set) var scheduledNotifications: [UUID: ScheduledNotification] = [:]

    @ObservationIgnored private let reminderStore: any ReminderStoreProtocol
    @ObservationIgnored private let taskStore: any TaskStoreProtocol
    @ObservationIgnored private let notificationClient: any NotificationClient
    @ObservationIgnored private let nowProvider: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var startTask: Task<Void, Never>?
    @ObservationIgnored private var reminderObservation: Task<Void, Never>?
    @ObservationIgnored private var taskObservation: Task<Void, Never>?
    @ObservationIgnored private var reconciliationTask: Task<Void, Never>?
    @ObservationIgnored private var actionHandlerTask: Task<Void, Never>?

    init(
        reminderStore: any ReminderStoreProtocol,
        taskStore: any TaskStoreProtocol,
        notificationClient: any NotificationClient = SystemNotificationClient(),
        nowProvider: @escaping @Sendable () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.reminderStore = reminderStore
        self.taskStore = taskStore
        self.notificationClient = notificationClient
        self.nowProvider = nowProvider
        self.calendar = calendar
    }

    static func notificationIdentifier(for reminderId: UUID) -> String {
        "taskify.reminder.\(reminderId.uuidString)"
    }

    func start() {
        startTask?.cancel()
        reminderObservation?.cancel()
        taskObservation?.cancel()
        startTask = nil
        reminderObservation = nil
        taskObservation = nil
        queueActionHandler { [weak self] action in
            await self?.handle(action)
        }
        startTask = Task { [weak self] in
            guard let self else { return }
            await actionHandlerTask?.value
            guard !Task.isCancelled else { return }
            authorizationState = await notificationClient.authorizationState()
            guard !Task.isCancelled else { return }
            observeReminders()
            observeTasks()
            await reconcileNow()
        }
    }

    func stop() {
        startTask?.cancel()
        reminderObservation?.cancel()
        taskObservation?.cancel()
        startTask = nil
        reminderObservation = nil
        taskObservation = nil
        queueActionHandler(nil)
    }

    func reconcileNow() async {
        let previous = reconciliationTask
        let current = Task { [weak self] in
            await previous?.value
            await self?.performReconciliation()
        }
        reconciliationTask = current
        await current.value
    }

    @discardableResult
    func requestAuthorizationIfNeeded() async -> NotificationAuthorizationState {
        authorizationState = await notificationClient.authorizationState()
        guard authorizationState == .notDetermined else { return authorizationState }
        authorizationState = await notificationClient.requestAuthorization()
        return authorizationState
    }

    @discardableResult
    func snoozeReminder(id: UUID, preset: ReminderSnoozePreset) async throws -> Reminder {
        guard var reminder = try await reminderStore.fetch(id: id) else {
            throw StoreError.notFound(id)
        }
        reminder.remindAt = preset.targetDate(from: nowProvider(), calendar: calendar)
        reminder.firedAt = nil
        reminder.isDismissed = false
        let updated = try await reminderStore.update(reminder)
        await reconcileNow()
        return updated
    }

    @discardableResult
    func dismissReminder(id: UUID) async throws -> Reminder {
        let dismissed = try await reminderStore.dismiss(id: id)
        await reconcileNow()
        return dismissed
    }

    private func queueActionHandler(
        _ handler: (@Sendable (ReminderNotificationAction) async -> Void)?
    ) {
        let previous = actionHandlerTask
        let notificationClient = notificationClient
        actionHandlerTask = Task {
            await previous?.value
            await notificationClient.configureActionHandler(handler)
        }
    }

    private func observeReminders() {
        let stream = reminderStore.observeAll()
        reminderObservation = Task { [weak self] in
            do {
                for try await _ in stream {
                    guard !Task.isCancelled, let self else { return }
                    await self.reconcileNow()
                }
            } catch {
                // The database observation ends when its stream fails.
            }
        }
    }

    private func observeTasks() {
        let stream = taskStore.observeAll()
        taskObservation = Task { [weak self] in
            do {
                for try await _ in stream {
                    guard !Task.isCancelled, let self else { return }
                    await self.reconcileNow()
                }
            } catch {
                // The database observation ends when its stream fails.
            }
        }
    }

    private func handle(_ action: ReminderNotificationAction) async {
        do {
            switch action {
            case let .dismiss(reminderId):
                _ = try await dismissReminder(id: reminderId)
            case let .snooze15Minutes(reminderId):
                _ = try await snoozeReminder(id: reminderId, preset: .in15Minutes)
            }
        } catch {
            // The reminder may have been removed while its notification was visible.
        }
    }

    private func performReconciliation() async {
        do {
            async let remindersRequest = reminderStore.fetchAll()
            async let tasksRequest = taskStore.fetchAll()
            let (reminders, tasks) = try await (remindersRequest, tasksRequest)
            let now = nowProvider()
            let tasksById = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
            let desired = Dictionary(uniqueKeysWithValues: reminders.compactMap { reminder -> (UUID, ScheduledNotification)? in
                guard !reminder.isDismissed, reminder.firedAt == nil, reminder.remindAt > now else { return nil }
                let taskTitle = reminder.taskId.flatMap { tasksById[$0]?.title }
                let body: String
                if let taskTitle,
                   !taskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   taskTitle != reminder.title {
                    body = "Task: \(taskTitle)"
                } else {
                    body = ""
                }
                let notification = ScheduledNotification(
                    id: Self.notificationIdentifier(for: reminder.id),
                    reminderId: reminder.id,
                    title: reminder.title,
                    body: body,
                    fireDate: reminder.remindAt)
                return (reminder.id, notification)
            })

            let pendingIds = await notificationClient.pendingNotificationIds()
            let desiredIds = Set(desired.values.map(\.id))
            let cachedIds = Set(scheduledNotifications.values.map(\.id))
            let obsoleteIds = (cachedIds.union(pendingIds.filter { $0.hasPrefix("taskify.reminder.") }))
                .subtracting(desiredIds)
            if !obsoleteIds.isEmpty {
                await notificationClient.cancel(ids: obsoleteIds.sorted())
                scheduledNotifications = scheduledNotifications.filter { !obsoleteIds.contains($0.value.id) }
            }

            for (reminderId, notification) in desired.sorted(by: { $0.value.id < $1.value.id }) {
                guard scheduledNotifications[reminderId] != notification else { continue }
                do {
                    try await notificationClient.schedule(notification)
                    scheduledNotifications[reminderId] = notification
                } catch {
                    scheduledNotifications.removeValue(forKey: reminderId)
                }
            }
        } catch {
            // A failed read leaves the last successfully reconciled notification set intact.
        }
    }
}
