import Foundation

struct WorkoutSession: Identifiable, Equatable {
    let id: UUID
    let plan: WorkoutPlan
    private(set) var position: Int

    init(plan: WorkoutPlan, id: UUID = UUID()) {
        self.id = id
        self.plan = plan
        position = 0
    }

    var total: Int { plan.exercises.count * plan.rounds }
    var finished: Bool { position >= total }
    var round: Int { finished ? plan.rounds : position / plan.exercises.count + 1 }
    var exercise: Exercise? { exercise(at: position) }
    var nextExercise: Exercise? { exercise(at: position + 1) }

    private func exercise(at index: Int) -> Exercise? {
        guard index >= 0, index < total else { return nil }
        return plan.exercises[index % plan.exercises.count]
    }

    mutating func advance() -> Bool {
        guard !finished else { return false }
        position += 1
        return finished
    }

    @discardableResult
    mutating func goBack() -> Bool {
        guard position > 0, !finished else { return false }
        position -= 1
        return true
    }
}

extension WorkoutSession {
    private struct Checkpoint: Codable {
        let id: UUID
        let planID: String
        let exerciseIDs: [String]
        let position: Int
    }

    var checkpoint: Data? {
        guard !finished else { return nil }
        let point = Checkpoint(id: id, planID: plan.id, exerciseIDs: plan.exercises.map(\.id), position: position)
        return try? JSONEncoder().encode(point)
    }

    static func restore(_ data: Data) -> WorkoutSession? {
        guard let point = try? JSONDecoder().decode(Checkpoint.self, from: data),
              let plan = WorkoutCatalog.all.first(where: { $0.id == point.planID }),
              point.exerciseIDs == plan.exercises.map(\.id),
              (0..<(plan.rounds * plan.exercises.count)).contains(point.position)
        else { return nil }
        var session = WorkoutSession(plan: plan, id: point.id)
        session.position = point.position
        return session
    }
}

struct IntervalTimer: Equatable {
    let seconds: Int
    private var held: TimeInterval
    private var startedAt: TimeInterval?

    init(seconds: Int) {
        self.seconds = max(0, seconds)
        held = TimeInterval(self.seconds)
    }

    func remaining(at now: TimeInterval) -> Int {
        Int(remainingTime(at: now).rounded(.up))
    }

    func running(at now: TimeInterval) -> Bool {
        startedAt != nil && remainingTime(at: now) > 0
    }

    mutating func start(at now: TimeInterval) {
        guard startedAt == nil, held > 0 else { return }
        startedAt = now
    }

    mutating func pause(at now: TimeInterval) {
        held = remainingTime(at: now)
        startedAt = nil
    }

    mutating func reset() {
        held = TimeInterval(seconds)
        startedAt = nil
    }

    private func remainingTime(at now: TimeInterval) -> TimeInterval {
        guard let startedAt else { return held }
        return max(0, held - max(0, now - startedAt))
    }
}

struct WorkoutWeek {
    struct Day: Identifiable {
        let date: Date
        let count: Int
        var id: Date { date }
    }

    let start: Date
    let next: Date
    let previous: Date
    let records: [WorkoutRecord]
    let days: [Day]
    var activeDays: Int { days.filter { $0.count > 0 }.count }

    init(containing date: Date, records: [WorkoutRecord], calendar: Calendar = .current) {
        let interval = calendar.dateInterval(of: .weekOfYear, for: date)
        let first = interval?.start ?? calendar.startOfDay(for: date)
        let end = interval?.end ?? calendar.date(byAdding: .day, value: 7, to: first) ?? date
        start = first
        next = end
        previous = calendar.date(byAdding: .day, value: -7, to: first) ?? first
        let entries = records
            .filter { $0.completedAt >= first && $0.completedAt < end }
            .sorted { $0.completedAt > $1.completedAt }
        self.records = entries
        let byDay = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.completedAt) }
        days = (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: first) else { return nil }
            return Day(date: day, count: byDay[calendar.startOfDay(for: day)]?.count ?? 0)
        }
    }
}
