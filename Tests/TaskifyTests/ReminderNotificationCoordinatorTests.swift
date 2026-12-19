import Foundation
import Testing
@testable import Taskify

actor RecordingNotificationClient: NotificationClient {
    private var authorization: NotificationAuthorizationState = .notDetermined
    private var authorizationRequestCount = 0
    private var notifications: [String: ScheduledNotification] = [:]
    private var pendingIDs = Set<String>()
    private var cancelledIDs: [String] = []
    private var scheduleHistory: [ScheduledNotification] = []
    private var actionHandler: (@Sendable (ReminderNotificationAction) async -> Void)?

    func authorizationState() async -> NotificationAuthorizationState { authorization }

    func requestAuthorization() async -> NotificationAuthorizationState {
        authorizationRequestCount += 1
        if authorization == .notDetermined { authorization = .authorized }
        return authorization
    }

    func schedule(_ notification: ScheduledNotification) async throws {
        notifications[notification.id] = notification
        pendingIDs.insert(notification.id)
        scheduleHistory.append(notification)
    }

    func cancel(ids: [String]) async {
        cancelledIDs.append(contentsOf: ids)
        ids.forEach {
            notifications.removeValue(forKey: $0)
            pendingIDs.remove($0)
        }
    }

    func pendingNotificationIds() async -> Set<String> { pendingIDs }

    func configureActionHandler(_ handler: (@Sendable (ReminderNotificationAction) async -> Void)?) async {
        actionHandler = handler
    }

    func setAuthorization(_ state: NotificationAuthorizationState) {
        authorization = state
    }

    func authorizationRequests() -> Int { authorizationRequestCount }
    func scheduled() -> [String: ScheduledNotification] { notifications }
    func scheduledHistory() -> [ScheduledNotification] { scheduleHistory }
    func canceled() -> [String] { cancelledIDs }
    func hasActionHandler() -> Bool { actionHandler != nil }

    func send(_ action: ReminderNotificationAction) async {
        guard let actionHandler else { return }
        await actionHandler(action)
    }
}

private func reminderCoordinatorCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func reminderCoordinatorDate(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    hour: Int = 0,
    minute: Int = 0,
    calendar: Calendar
) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

@Suite("ReminderNotificationCoordinator")
struct ReminderNotificationCoordinatorTests {
    @Test("schedules only future active reminders and includes a distinct linked task title")
    @MainActor
    func schedulesDesiredReminders() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = reminderCoordinatorCalendar()
        let now = reminderCoordinatorDate(2026, 4, 24, hour: 12, calendar: calendar)
        let linkedTask = TaskItem(title: "Write report", createdAt: now)
        let sameTitleTask = TaskItem(title: "Same", createdAt: now)
        try await database.tasks.create(linkedTask)
        try await database.tasks.create(sameTitleTask)
        let expected = Reminder(taskId: linkedTask.id, title: "Review", remindAt: now.addingTimeInterval(3600), createdAt: now)
        let noBody = Reminder(taskId: sameTitleTask.id, title: "Same", remindAt: now.addingTimeInterval(7200), createdAt: now)
        let past = Reminder(title: "Past", remindAt: now, createdAt: now)
        let dismissed = Reminder(title: "Dismissed", remindAt: now.addingTimeInterval(60), isDismissed: true, createdAt: now)
        let fired = Reminder(title: "Fired", remindAt: now.addingTimeInterval(60), firedAt: now, createdAt: now)
        for reminder in [expected, noBody, past, dismissed, fired] {
            try await database.reminders.create(reminder)
        }
        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client,
            nowProvider: { now },
            calendar: calendar)

        await coordinator.reconcileNow()

        let scheduled = await client.scheduled()
        #expect(Set(scheduled.values.map(\.reminderId)) == Set([expected.id, noBody.id]))
        #expect(scheduled[ReminderNotificationCoordinator.notificationIdentifier(for: expected.id)]?.body == "Task: Write report")
        #expect(scheduled[ReminderNotificationCoordinator.notificationIdentifier(for: noBody.id)]?.body == "")
        #expect(coordinator.scheduledNotifications.count == 2)
    }

    @Test("observes reminder and linked task changes without manual reconciliation")
    @MainActor
    func observesStoreChanges() async throws {
        let database = try AppDatabase.inMemory()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let task = TaskItem(title: "Original task", createdAt: now)
        try await database.tasks.create(task)
        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client,
            nowProvider: { now })
        coordinator.start()
        await waitForNotificationCoordinator { await client.hasActionHandler() }

        let reminder = Reminder(
            taskId: task.id,
            title: "Reminder",
            remindAt: now.addingTimeInterval(3600),
            createdAt: now)
        try await database.reminders.create(reminder)
        let identifier = ReminderNotificationCoordinator.notificationIdentifier(for: reminder.id)
        await waitForNotificationCoordinator { await client.scheduled()[identifier] != nil }

        var updatedTask = task
        updatedTask.title = "Updated task"
        _ = try await database.tasks.update(updatedTask, at: now.addingTimeInterval(1))
        await waitForNotificationCoordinator {
            let notification = await client.scheduled()[identifier]
            let history = await client.scheduledHistory()
            return notification?.body == "Task: Updated task" && history.count == 2
        }
        coordinator.stop()
    }

    @Test("cancels notifications after dismissal, firing, or deletion")
    @MainActor
    func cancelsInactiveReminders() async throws {
        let database = try AppDatabase.inMemory()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let reminders = (0..<3).map { index in
            Reminder(title: "Reminder \(index)", remindAt: now.addingTimeInterval(3600 + Double(index)), createdAt: now)
        }
        for reminder in reminders { try await database.reminders.create(reminder) }
        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client,
            nowProvider: { now })
        await coordinator.reconcileNow()

        try await database.reminders.dismiss(id: reminders[0].id)
        var fired = try #require(try await database.reminders.fetch(id: reminders[1].id))
        fired.firedAt = now
        try await database.reminders.update(fired)
        try await database.reminders.delete(id: reminders[2].id)
        await coordinator.reconcileNow()

        #expect((await client.pendingNotificationIds()).isEmpty)
        #expect(coordinator.scheduledNotifications.isEmpty)
        #expect(Set(await client.canceled()) == Set(reminders.map {
            ReminderNotificationCoordinator.notificationIdentifier(for: $0.id)
        }))
    }

    @Test("reschedules changed title or time and does not reschedule unchanged notifications")
    @MainActor
    func reschedulingChangesOnly() async throws {
        let database = try AppDatabase.inMemory()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let reminder = Reminder(title: "Original", remindAt: now.addingTimeInterval(3600), createdAt: now)
        try await database.reminders.create(reminder)
        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client,
            nowProvider: { now })

        await coordinator.reconcileNow()
        await coordinator.reconcileNow()
        #expect((await client.scheduledHistory()).count == 1)

        var changed = reminder
        changed.title = "Changed"
        try await database.reminders.update(changed)
        await coordinator.reconcileNow()
        changed.remindAt = now.addingTimeInterval(7200)
        try await database.reminders.update(changed)
        await coordinator.reconcileNow()

        let history = await client.scheduledHistory()
        #expect(history.count == 3)
        #expect(history[1].title == "Changed")
        #expect(history[2].fireDate == changed.remindAt)
    }

    @Test("start does not prompt and authorization requests happen only while undetermined")
    @MainActor
    func authorizationIsRequestedOnDemand() async throws {
        let database = try AppDatabase.inMemory()
        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client)
        coordinator.start()
        await waitForNotificationCoordinator { await client.hasActionHandler() }
        #expect(await client.authorizationRequests() == 0)

        #expect(await coordinator.requestAuthorizationIfNeeded() == .authorized)
        #expect(await client.authorizationRequests() == 1)
        #expect(await coordinator.requestAuthorizationIfNeeded() == .authorized)
        #expect(await client.authorizationRequests() == 1)

        await client.setAuthorization(.denied)
        #expect(await coordinator.requestAuthorizationIfNeeded() == .denied)
        #expect(await client.authorizationRequests() == 1)
        coordinator.stop()
    }

    @Test("snooze updates reminder state and reschedules for each preset")
    @MainActor
    func snoozesPresets() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = reminderCoordinatorCalendar()
        let now = reminderCoordinatorDate(2026, 4, 24, hour: 23, minute: 30, calendar: calendar)
        let reminders = ReminderSnoozePreset.allCases.map { preset in
            (preset, Reminder(title: preset.title, remindAt: now.addingTimeInterval(-60), firedAt: now, isDismissed: true, createdAt: now))
        }
        for (_, reminder) in reminders { try await database.reminders.create(reminder) }
        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client,
            nowProvider: { now },
            calendar: calendar)

        for (preset, reminder) in reminders {
            let updated = try await coordinator.snoozeReminder(id: reminder.id, preset: preset)
            #expect(updated.remindAt == preset.targetDate(from: now, calendar: calendar))
            #expect(updated.firedAt == nil)
            #expect(!updated.isDismissed)
            #expect(coordinator.scheduledNotifications[reminder.id]?.fireDate == updated.remindAt)
        }
        #expect((await client.scheduledHistory()).count == reminders.count)
    }

    @Test("notification action callbacks dismiss and snooze reminders")
    @MainActor
    func notificationActions() async throws {
        let database = try AppDatabase.inMemory()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let dismiss = Reminder(title: "Dismiss me", remindAt: now.addingTimeInterval(3600), createdAt: now)
        let snooze = Reminder(title: "Snooze me", remindAt: now.addingTimeInterval(3600), createdAt: now)
        try await database.reminders.create(dismiss)
        try await database.reminders.create(snooze)
        let client = RecordingNotificationClient()
        let coordinator = ReminderNotificationCoordinator(
            reminderStore: database.reminders,
            taskStore: database.tasks,
            notificationClient: client,
            nowProvider: { now })
        coordinator.start()
        await waitForNotificationCoordinator { await client.hasActionHandler() }
        await coordinator.reconcileNow()

        await client.send(.dismiss(reminderId: dismiss.id))
        #expect(try await database.reminders.fetch(id: dismiss.id)?.isDismissed == true)
        #expect(!(await client.pendingNotificationIds()).contains(ReminderNotificationCoordinator.notificationIdentifier(for: dismiss.id)))

        await client.send(.snooze15Minutes(reminderId: snooze.id))
        let snoozed = try #require(try await database.reminders.fetch(id: snooze.id))
        #expect(snoozed.remindAt == now.addingTimeInterval(15 * 60))
        #expect(await client.pendingNotificationIds().contains(ReminderNotificationCoordinator.notificationIdentifier(for: snooze.id)))
        coordinator.stop()
    }

    @Test("system client safely reports unavailable and no-ops outside an app bundle")
    func unbundledClientIsSafe() async throws {
        #expect(!SystemNotificationClient.detectBundledApp())
        let client = SystemNotificationClient()
        #expect(await client.authorizationState() == .unavailableUnbundled)
        #expect(await client.requestAuthorization() == .unavailableUnbundled)
        #expect(await client.pendingNotificationIds().isEmpty)
        try await client.schedule(ScheduledNotification(
            id: "unbundled",
            reminderId: UUID(),
            title: "No-op",
            body: "",
            fireDate: Date()))
        await client.cancel(ids: ["unbundled"])
        await client.configureActionHandler(nil)
        #expect(await client.pendingNotificationIds().isEmpty)
    }
}

@MainActor
private func waitForNotificationCoordinator(
    until condition: @escaping @MainActor () async -> Bool
) async {
    for _ in 0..<200 {
        if await condition() { return }
        try? await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("Timed out waiting for notification coordinator")
}
