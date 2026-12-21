import XCTest
@testable import FutureBody

final class TrainingTests: XCTestCase {
    func testProtectsTimerOnlyBetweenStartingAndFinishingBothSides() {
        var timer = IntervalTimer(seconds: 20)
        XCTAssertFalse(timer.hasUnfinishedTime(at: 0))
        timer.start(at: 0)
        XCTAssertTrue(timer.hasUnfinishedTime(at: 3))
        timer.pause(at: 7)
        XCTAssertTrue(timer.hasUnfinishedTime(at: 23))
        timer.start(at: 25)
        XCTAssertTrue(timer.hasUnfinishedTime(at: 38))
        timer.startOtherSide(at: 39)
        XCTAssertTrue(timer.hasUnfinishedTime(at: 58.99))
        XCTAssertFalse(timer.hasUnfinishedTime(at: 59))
        timer.pause(at: 59)
        XCTAssertFalse(timer.hasUnfinishedTime(at: 60))
        timer.reset()
        XCTAssertFalse(timer.hasUnfinishedTime(at: 61))
    }

    func testEveryWorkoutVisitsEachStepInOrderAndFinishesOnlyOnce() throws {
        for plan in WorkoutCatalog.all {
            var session = WorkoutSession(plan: plan)
            let format = (0..<plan.rounds).flatMap { _ in plan.exercises }
            XCTAssertEqual(session.total, format.count)
            XCTAssertFalse(session.goBack())
            for (offset, exercise) in format.enumerated() {
                XCTAssertEqual(session.position, offset)
                XCTAssertEqual(session.exercise, exercise)
                XCTAssertEqual(session.round, offset / plan.exercises.count + 1)
                XCTAssertEqual(session.nextExercise, format.dropFirst(offset + 1).first)
                XCTAssertEqual(session.advance(), offset == format.count - 1)
            }
            XCTAssertNil(session.exercise)
            XCTAssertTrue(session.finished)
            XCTAssertFalse(session.advance())
            XCTAssertFalse(session.goBack())
        }
    }

    func testSavedPositionKeepsTheExactPlanAndRejectsStaleOrCorruptData() throws {
        var session = WorkoutSession(plan: WorkoutCatalog.plan(for: .balanced, type: .standard, variation: 2))
        for _ in session.plan.exercises { XCTAssertFalse(session.advance()) }
        XCTAssertEqual(session.round, 2)
        let data = try XCTUnwrap(session.checkpoint)
        var restored = try XCTUnwrap(WorkoutSession.restore(data))
        XCTAssertEqual(session, restored)
        XCTAssertTrue(restored.goBack())
        XCTAssertEqual(restored.round, 1)
        XCTAssertEqual(restored.exercise, session.plan.exercises.last)

        let changes: [[String: Any]] = [
            ["position": -1], ["position": session.total], ["planID": "retired"],
            ["exerciseIDs": ["different"]], ["id": "broken"]
        ]
        for change in changes {
            var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            object.merge(change) { _, current in current }
            XCTAssertNil(WorkoutSession.restore(try JSONSerialization.data(withJSONObject: object)))
        }
        XCTAssertNil(WorkoutSession.restore(Data()))
        while !session.finished { _ = session.advance() }
        XCTAssertNil(session.checkpoint)
    }

    func testIntervalStartsOnRequestAndPausesWithoutLosingFractions() {
        var timer = IntervalTimer(seconds: 20)
        XCTAssertEqual(timer.remaining(at: 110), 20)
        timer.start(at: 120)
        XCTAssertTrue(timer.running(at: 120.1))
        timer.start(at: 121)
        XCTAssertEqual(timer.remaining(at: 125.6), 15)
        timer.pause(at: 125.6)
        XCTAssertFalse(timer.running(at: 126))
        XCTAssertEqual(timer.remaining(at: 600), 15)
        timer.start(at: 601)
        XCTAssertEqual(timer.remaining(at: 601.5), 14)
        XCTAssertEqual(timer.remaining(at: 616), 0)
        XCTAssertFalse(timer.running(at: 616))
        timer.pause(at: 640)
        XCTAssertEqual(timer.remaining(at: 641), 0)
        timer.reset()
        XCTAssertEqual(timer.remaining(at: 1000), 20)
        XCTAssertFalse(timer.running(at: 1000))
    }

    func testInvalidTimerProgressDoesNotLoseTheExerciseOrRunTheTimer() throws {
        var session = WorkoutSession(plan: WorkoutCatalog.plan(for: .appearance, type: .standard, variation: 1))
        while !session.finished && session.exercise?.secondsPerSide == nil { _ = session.advance() }
        let data = try XCTUnwrap(session.checkpoint)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "timerProgress")
        XCTAssertEqual(WorkoutSession.restore(try JSONSerialization.data(withJSONObject: object)), session)
        let invalid: [Any] = [
            ["remaining": -1, "secondSide": true],
            ["remaining": 99, "secondSide": true],
            ["remaining": 7.5],
            ["secondSide": true],
            ["remaining": "7", "secondSide": false],
            ["remaining": 6, "secondSide": "false"],
            "incomplete"
        ]
        for progress in invalid {
            object["timerProgress"] = progress
            let restored = try XCTUnwrap(WorkoutSession.restore(try JSONSerialization.data(withJSONObject: object)))
            XCTAssertEqual(restored, session)
            let timer = try XCTUnwrap(restored.timer)
            XCTAssertEqual(timer.remaining(at: 900), timer.seconds)
            XCTAssertFalse(timer.secondSide)
        }
    }

    func testOnlyTimedExercisesHaveACountdownForEachSide() {
        let exercises = WorkoutCatalog.all.flatMap(\.exercises)
        let timed = exercises.filter { $0.target.hasSuffix("秒") }
        XCTAssertFalse(timed.isEmpty)
        for exercise in exercises {
            if let seconds = exercise.secondsPerSide {
                XCTAssertEqual(exercise.target, "左右\(seconds)秒")
                XCTAssertTrue([15, 20, 25].contains(seconds))
            } else {
                XCTAssertFalse(exercise.target.hasSuffix("秒"))
            }
        }
    }

    func testWeeksStartOnTheConfiguredDayAndKeepEverySessionAcrossMidnightAndDST() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        calendar.firstWeekday = 2
        let iso = ISO8601DateFormatter()
        let dates = try [
            "2026-03-02T07:59:59Z", "2026-03-02T08:00:00Z",
            "2026-03-08T09:50:00Z", "2026-03-08T10:05:00Z", "2026-03-09T07:00:00Z"
        ].map { try XCTUnwrap(iso.date(from: $0)) }
        let records = dates.map { WorkoutRecord(id: UUID(), planID: "retired", sessionType: .rescue,
                                                 completedAt: $0, durationMinutes: 2) }
        let week = WorkoutWeek(containing: dates[2], records: Array(records.reversed()), calendar: calendar)
        XCTAssertEqual(week.days.count, 7)
        XCTAssertEqual(week.days.map(\.count), [1, 0, 0, 0, 0, 0, 2])
        XCTAssertEqual(week.records.map(\.id), [records[3].id, records[2].id, records[1].id])
        XCTAssertEqual(week.activeDays, 2)
        XCTAssertEqual(week.start, dates[1])
        XCTAssertEqual(week.next, dates[4])
        XCTAssertEqual(WorkoutWeek(containing: week.next, records: records, calendar: calendar).records, [records[4]])
        calendar.firstWeekday = 1
        let sunday = WorkoutWeek(containing: dates[3], records: records, calendar: calendar)
        XCTAssertEqual(sunday.days.map(\.count), [2, 1, 0, 0, 0, 0, 0])
    }
}
