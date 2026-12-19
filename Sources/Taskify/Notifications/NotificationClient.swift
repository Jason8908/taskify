import Foundation
@preconcurrency import UserNotifications

// MARK: - Notification values

enum NotificationAuthorizationState: Equatable, Hashable, Sendable {
    case notDetermined
    case authorized
    case denied
    case unavailableUnbundled
}

struct ScheduledNotification: Equatable, Hashable, Sendable, Identifiable {
    var id: String
    var reminderId: UUID
    var title: String
    var body: String
    var fireDate: Date
}

enum ReminderNotificationAction: Equatable, Hashable, Sendable {
    case dismiss(reminderId: UUID)
    case snooze15Minutes(reminderId: UUID)
}

protocol NotificationClient: Sendable {
    func authorizationState() async -> NotificationAuthorizationState
    func requestAuthorization() async -> NotificationAuthorizationState
    func schedule(_ notification: ScheduledNotification) async throws
    func cancel(ids: [String]) async
    func pendingNotificationIds() async -> Set<String>
    func configureActionHandler(_ handler: (@Sendable (ReminderNotificationAction) async -> Void)?) async
}

// MARK: - System client

final class SystemNotificationClient: NotificationClient, @unchecked Sendable {
    static let categoryIdentifier = "TASKIFY_REMINDER"
    static let dismissActionIdentifier = "TASKIFY_REMINDER_DISMISS"
    static let snooze15MinActionIdentifier = "TASKIFY_REMINDER_SNOOZE_15M"
    static let reminderIdUserInfoKey = "reminderId"

    private let isBundledApp: Bool
    private let actionDelegate = ReminderNotificationActionDelegate()

    init(isBundledApp: Bool = SystemNotificationClient.detectBundledApp()) {
        self.isBundledApp = isBundledApp
    }

    static func detectBundledApp() -> Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    func authorizationState() async -> NotificationAuthorizationState {
        guard isBundledApp else { return .unavailableUnbundled }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return Self.authorizationState(for: settings.authorizationStatus)
    }

    func requestAuthorization() async -> NotificationAuthorizationState {
        guard isBundledApp else { return .unavailableUnbundled }
        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            // Return the actual authorization status below, including a system denial.
        }
        return await authorizationState()
    }

    func schedule(_ notification: ScheduledNotification) async throws {
        guard isBundledApp else { return }
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.body = notification.body
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = [Self.reminderIdUserInfoKey: notification.reminderId.uuidString]
        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: notification.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger)
        try await UNUserNotificationCenter.current().add(request)
    }

    func cancel(ids: [String]) async {
        guard isBundledApp else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    func pendingNotificationIds() async -> Set<String> {
        guard isBundledApp else { return [] }
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return Set(requests.map(\.identifier))
    }

    func configureActionHandler(_ handler: (@Sendable (ReminderNotificationAction) async -> Void)?) async {
        guard isBundledApp else { return }
        let dismissAction = UNNotificationAction(
            identifier: Self.dismissActionIdentifier,
            title: "Dismiss",
            options: [])
        let snoozeAction = UNNotificationAction(
            identifier: Self.snooze15MinActionIdentifier,
            title: "Snooze 15 min",
            options: [])
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [dismissAction, snoozeAction],
            intentIdentifiers: [],
            options: [])
        let center = UNUserNotificationCenter.current()
        actionDelegate.setHandler(handler)
        center.delegate = actionDelegate
        center.setNotificationCategories([category])
    }

    private static func authorizationState(
        for status: UNAuthorizationStatus
    ) -> NotificationAuthorizationState {
        switch status {
        case .authorized, .provisional, .ephemeral:
            .authorized
        case .denied:
            .denied
        case .notDetermined:
            .notDetermined
        @unknown default:
            .denied
        }
    }
}

private final class ReminderNotificationActionDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var handler: (@Sendable (ReminderNotificationAction) async -> Void)?

    func setHandler(_ handler: (@Sendable (ReminderNotificationAction) async -> Void)?) {
        lock.lock()
        self.handler = handler
        lock.unlock()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        guard
            let rawReminderId = response.notification.request.content.userInfo[SystemNotificationClient.reminderIdUserInfoKey] as? String,
            let reminderId = UUID(uuidString: rawReminderId)
        else {
            completionHandler()
            return
        }

        let action: ReminderNotificationAction
        switch response.actionIdentifier {
        case SystemNotificationClient.dismissActionIdentifier:
            action = .dismiss(reminderId: reminderId)
        case SystemNotificationClient.snooze15MinActionIdentifier:
            action = .snooze15Minutes(reminderId: reminderId)
        default:
            completionHandler()
            return
        }

        lock.lock()
        let handler = self.handler
        lock.unlock()
        guard let handler else {
            completionHandler()
            return
        }
        nonisolated(unsafe) let finish = completionHandler
        Task {
            await handler(action)
            finish()
        }
    }
}
