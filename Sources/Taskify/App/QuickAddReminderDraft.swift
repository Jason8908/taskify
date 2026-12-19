import Foundation

enum QuickAddReminderPreset: String, CaseIterable, Identifiable, Hashable, Sendable {
    case in1Hour
    case laterToday
    case tomorrowMorning
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .in1Hour: "In 1h"
        case .laterToday: "Later Today"
        case .tomorrowMorning: "Tomorrow 9 AM"
        case .custom: "Custom"
        }
    }
}

struct QuickAddReminderDraft: Equatable, Sendable {
    var title: String = ""
    var preset: QuickAddReminderPreset = .in1Hour
    var customDate: Date = Date()
    var taskId: UUID? = nil

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSubmit: Bool { !trimmedTitle.isEmpty }

    static func forDate(
        _ date: Date,
        taskId: UUID? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> QuickAddReminderDraft {
        let nineAM = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
        let customDate: Date
        if calendar.isDate(date, inSameDayAs: now), nineAM <= now {
            let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
                ?? now.addingTimeInterval(24 * 60 * 60)
            let finalSecond = nextDay.addingTimeInterval(-1)
            customDate = min(now.addingTimeInterval(60 * 60), finalSecond)
        } else {
            customDate = nineAM
        }
        return QuickAddReminderDraft(preset: .custom, customDate: customDate, taskId: taskId)
    }

    func resolvedRemindAt(relativeTo now: Date = Date(), calendar: Calendar = .current) -> Date {
        switch preset {
        case .in1Hour:
            calendar.date(byAdding: .hour, value: 1, to: now) ?? now.addingTimeInterval(3600)
        case .laterToday:
            if let today17 = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: now), today17 > now {
                today17
            } else if let today20 = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now), today20 > now {
                today20
            } else {
                tomorrowMorning(from: now, calendar: calendar)
            }
        case .tomorrowMorning:
            tomorrowMorning(from: now, calendar: calendar)
        case .custom:
            customDate
        }
    }

    func makeReminder(now: Date = Date(), calendar: Calendar = .current) throws(QuickAddError) -> Reminder {
        guard canSubmit else { throw .emptyTitle }
        return Reminder(
            taskId: taskId,
            title: trimmedTitle,
            remindAt: resolvedRemindAt(relativeTo: now, calendar: calendar),
            createdAt: now)
    }

    @discardableResult
    func submit(
        to store: any ReminderStoreProtocol,
        coordinator: ReminderNotificationCoordinator? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) async throws -> Reminder {
        let created = try await store.create(makeReminder(now: now, calendar: calendar))
        if let coordinator {
            await coordinator.requestAuthorizationIfNeeded()
        }
        return created
    }

    private func tomorrowMorning(from date: Date, calendar: Calendar) -> Date {
        let startOfToday = calendar.startOfDay(for: date)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? date
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }
}
