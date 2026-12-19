import Foundation
import Observation

struct SidebarCounts: Equatable, Sendable {
    var today: Int = 0
    var tasks: Int = 0
    var notes: Int = 0

    static let zero = SidebarCounts()

    func badgeCount(for section: AppSection) -> Int? {
        switch section {
        case .today: today > 0 ? today : nil
        case .calendar: nil
        case .tasks: tasks > 0 ? tasks : nil
        case .notes: notes > 0 ? notes : nil
        }
    }

    static func compute(
        activeTasks: [TaskItem],
        noteCount: Int,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> SidebarCounts {
        let unfinishedTasks = activeTasks.filter { $0.status != .done }
        let startOfTomorrow = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: referenceDate)) ?? .distantFuture
        let dueTodayOrEarlierCount = unfinishedTasks.filter { task in
            guard let dueAt = task.dueAt else { return false }
            return dueAt < startOfTomorrow
        }.count

        return SidebarCounts(
            today: dueTodayOrEarlierCount,
            tasks: unfinishedTasks.count,
            notes: max(0, noteCount))
    }
}

@Observable @MainActor
final class SidebarBadgeStore {
    private(set) var counts: SidebarCounts = .zero

    @ObservationIgnored private var taskObservation: Task<Void, Never>?
    @ObservationIgnored private var noteObservation: Task<Void, Never>?
    @ObservationIgnored private var activeTasks: [TaskItem] = []
    @ObservationIgnored private var noteCount = 0
    @ObservationIgnored private var nowProvider: @Sendable () -> Date = Date.init
    @ObservationIgnored private var calendar: Calendar = .current

    func badgeCount(for section: AppSection) -> Int? {
        counts.badgeCount(for: section)
    }

    func startObserving(
        database: AppDatabase,
        nowProvider: @escaping @Sendable () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        stopObserving()
        activeTasks = []
        noteCount = 0
        self.nowProvider = nowProvider
        self.calendar = calendar
        counts = .zero

        let taskStream = database.tasks.observeActive()
        taskObservation = Task { [weak self] in
            do {
                for try await tasks in taskStream {
                    guard !Task.isCancelled else { return }
                    guard let self else { return }
                    self.activeTasks = tasks
                    self.updateCounts()
                }
            } catch {
                // Observation ends when its underlying database stream fails.
            }
        }

        let noteStream = database.notes.observeAll()
        noteObservation = Task { [weak self] in
            do {
                for try await notes in noteStream {
                    guard !Task.isCancelled else { return }
                    guard let self else { return }
                    self.noteCount = notes.count
                    self.updateCounts()
                }
            } catch {
                // Observation ends when its underlying database stream fails.
            }
        }
    }

    func stopObserving() {
        taskObservation?.cancel()
        noteObservation?.cancel()
        taskObservation = nil
        noteObservation = nil
    }

    func refresh(
        database: AppDatabase,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) async throws {
        let tasks = try await database.tasks.fetchActive()
        let notes = try await database.notes.fetchAll()
        activeTasks = tasks
        noteCount = notes.count
        counts = SidebarCounts.compute(
            activeTasks: tasks,
            noteCount: notes.count,
            referenceDate: referenceDate,
            calendar: calendar)
    }

    private func updateCounts() {
        counts = SidebarCounts.compute(
            activeTasks: activeTasks,
            noteCount: noteCount,
            referenceDate: nowProvider(),
            calendar: calendar)
    }
}
