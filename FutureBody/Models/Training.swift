import Foundation

struct WorkoutSession: Identifiable, Equatable {
    let id: UUID
    let plan: WorkoutPlan
    private(set) var position: Int
    private(set) var timerProgress: IntervalTimer.Progress?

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

    var timer: IntervalTimer? {
        guard let seconds = exercise?.secondsPerSide else { return nil }
        return IntervalTimer(seconds: seconds, progress: timerProgress)
    }

    mutating func rememberTimer(_ timer: IntervalTimer) {
        guard timer.seconds == exercise?.secondsPerSide else { return }
        timerProgress = timer.progress
    }

    private func exercise(at index: Int) -> Exercise? {
        guard index >= 0, index < total else { return nil }
        return plan.exercises[index % plan.exercises.count]
    }

    mutating func advance() -> Bool {
        guard !finished else { return false }
        timerProgress = nil
        position += 1
        return finished
    }

    @discardableResult
    mutating func goBack() -> Bool {
        guard position > 0, !finished else { return false }
        timerProgress = nil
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
        let timerProgress: IntervalTimer.Progress?

        init(_ session: WorkoutSession) {
            id = session.id
            planID = session.plan.id
            exerciseIDs = session.plan.exercises.map(\.id)
            position = session.position
            timerProgress = session.timerProgress
        }

        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(UUID.self, forKey: .id)
            planID = try fields.decode(String.self, forKey: .planID)
            exerciseIDs = try fields.decode([String].self, forKey: .exerciseIDs)
            position = try fields.decode(Int.self, forKey: .position)
            timerProgress = try? fields.decode(IntervalTimer.Progress.self, forKey: .timerProgress)
        }
    }

    var checkpoint: Data? {
        guard !finished else { return nil }
        return try? JSONEncoder().encode(Checkpoint(self))
    }

    static func restore(_ data: Data) -> WorkoutSession? {
        guard let point = try? JSONDecoder().decode(Checkpoint.self, from: data),
              let plan = WorkoutCatalog.all.first(where: { $0.id == point.planID }),
              point.exerciseIDs == plan.exercises.map(\.id),
              (0..<(plan.rounds * plan.exercises.count)).contains(point.position)
        else { return nil }
        var session = WorkoutSession(plan: plan, id: point.id)
        session.position = point.position
        if let seconds = session.exercise?.secondsPerSide {
            session.rememberTimer(IntervalTimer(seconds: seconds, progress: point.timerProgress))
        }
        return session
    }
}

struct IntervalTimer: Equatable {
    struct Progress: Codable, Equatable {
        let remaining: TimeInterval
        let secondSide: Bool
    }

    let seconds: Int
    private(set) var secondSide = false
    private var held: TimeInterval
    private var startedAt: TimeInterval?

    init(seconds: Int, progress: Progress? = nil) {
        self.seconds = max(0, seconds)
        held = TimeInterval(self.seconds)
        if let progress, (0...held).contains(progress.remaining) {
            held = progress.remaining
            secondSide = progress.secondSide
        }
    }

    var progress: Progress? {
        guard secondSide || held < TimeInterval(seconds) else { return nil }
        return Progress(remaining: held, secondSide: secondSide)
    }

    func hasUnfinishedTime(at now: TimeInterval) -> Bool {
        if secondSide { return remaining(at: now) > 0 }
        return startedAt != nil || progress != nil
    }

    mutating func startOtherSide(at now: TimeInterval) {
        guard !secondSide, remaining(at: now) == 0 else { return }
        reset()
        secondSide = true
        start(at: now)
    }

    static func displaySeconds(_ duration: TimeInterval) -> Int {
        Int(duration.rounded(.up))
    }

    func remaining(at now: TimeInterval) -> Int {
        Self.displaySeconds(remainingTime(at: now))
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
        secondSide = false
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
