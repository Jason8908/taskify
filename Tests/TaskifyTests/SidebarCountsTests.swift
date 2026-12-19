import Foundation
import Testing
@testable import Taskify

private func sidebarTestCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
}

private func sidebarTestDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

@Suite("SidebarCounts")
struct SidebarCountsTests {
    @Test("computes unfinished task and today counts without double-counting")
    func pureComputation() {
        let calendar = sidebarTestCalendar()
        let referenceDate = sidebarTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let yesterday = sidebarTestDate(2026, 4, 23, hour: 23, calendar: calendar)
        let today = sidebarTestDate(2026, 4, 24, hour: 23, calendar: calendar)
        let tomorrowStart = sidebarTestDate(2026, 4, 25, calendar: calendar)
        let tasks = [
            TaskItem(title: "Overdue", dueAt: yesterday),
            TaskItem(title: "Due today", dueAt: today),
            TaskItem(title: "Due tomorrow", dueAt: tomorrowStart),
            TaskItem(title: "Undated"),
            TaskItem(title: "Completed overdue", status: .done, dueAt: yesterday),
        ]

        let counts = SidebarCounts.compute(
            activeTasks: tasks,
            noteCount: -3,
            referenceDate: referenceDate,
            calendar: calendar)
        #expect(counts == SidebarCounts(today: 2, tasks: 4, notes: 0))
    }

    @Test("badge counts hide zero values and never badge the calendar section")
    func badges() {
        let zero = SidebarCounts.zero
        #expect(zero.badgeCount(for: .today) == nil)
        #expect(zero.badgeCount(for: .calendar) == nil)
        #expect(zero.badgeCount(for: .tasks) == nil)
        #expect(zero.badgeCount(for: .notes) == nil)

        let counts = SidebarCounts(today: 2, tasks: 4, notes: 1)
        #expect(counts.badgeCount(for: .today) == 2)
        #expect(counts.badgeCount(for: .calendar) == nil)
        #expect(counts.badgeCount(for: .tasks) == 4)
        #expect(counts.badgeCount(for: .notes) == 1)
    }

    @Test("live observations update counts when tasks and notes change")
    @MainActor
    func liveObservations() async throws {
        let database = try AppDatabase.inMemory()
        let calendar = sidebarTestCalendar()
        let now = sidebarTestDate(2026, 4, 24, hour: 12, calendar: calendar)
        let badgeStore = SidebarBadgeStore()
        badgeStore.startObserving(database: database, nowProvider: { now }, calendar: calendar)
        defer { badgeStore.stopObserving() }

        let dueToday = TaskItem(title: "Today", dueAt: now.addingTimeInterval(60 * 60), createdAt: now)
        try await database.tasks.create(dueToday)
        let note = Note(title: "Note", createdAt: now)
        try await database.notes.create(note)
        await waitForCounts(badgeStore, SidebarCounts(today: 1, tasks: 1, notes: 1))

        let dueTomorrow = TaskItem(
            title: "Tomorrow",
            dueAt: calendar.date(byAdding: .day, value: 1, to: now)!,
            createdAt: now)
        try await database.tasks.create(dueTomorrow)
        await waitForCounts(badgeStore, SidebarCounts(today: 1, tasks: 2, notes: 1))

        _ = try await database.tasks.setStatus(.done, for: dueToday.id, at: now)
        await waitForCounts(badgeStore, SidebarCounts(today: 0, tasks: 1, notes: 1))

        try await database.tasks.delete(id: dueTomorrow.id)
        await waitForCounts(badgeStore, SidebarCounts(today: 0, tasks: 0, notes: 1))

        try await database.notes.delete(id: note.id)
        await waitForCounts(badgeStore, SidebarCounts.zero)
    }
}

@MainActor
private func waitForCounts(_ store: SidebarBadgeStore, _ expected: SidebarCounts) async {
    for _ in 0..<200 {
        if store.counts == expected {
            return
        }
        try? await Task.sleep(for: .milliseconds(10))
    }
    Issue.record("Timed out waiting for sidebar counts \(expected); got \(store.counts)")
}
