import XCTest
import UserNotifications
@testable import FutureBody

@MainActor
final class WorkoutStoreTests: XCTestCase {
    func testChoosingAMenuPersistsOnlyTheFocusAndStartsThePreviewedExercises() throws {
        let defaults = testDefaults()
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        XCTAssertFalse(store.hasCloudConfiguration)
        var state = DailyState(availableMinutes: 15, energy: .high, interruptionRisk: false)
        store.updateDailyState(state)
        let options = store.menuOptions
        XCTAssertEqual(options.map(\.focus), FocusArea.allCases)
        XCTAssertTrue(options.allSatisfy { $0.type == .extended })
        XCTAssertEqual(store.dailyState, state)
        let preview = try XCTUnwrap(options.first { $0.focus == .upperBody })
        store.selectMenu(preview)
        state.focus = .upperBody
        let reopened = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        XCTAssertEqual(reopened.dailyState, state)
        XCTAssertEqual(reopened.startWorkout()?.plan, preview)
        XCTAssertTrue(reopened.menuOptions.isEmpty)
        reopened.selectMenu(options[0])
        XCTAssertEqual(reopened.inProgress?.plan, preview)
        XCTAssertEqual(reopened.dailyState, state)
    }

    func testAStaleMenuCannotOverrideRestOrLowEnergy() throws {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        let longPlan = try XCTUnwrap(store.menuOptions.first { $0.focus == .balanced })
        store.updateDailyState(DailyState(availableMinutes: 15, energy: .low))
        store.selectMenu(longPlan)
        XCTAssertEqual(store.dailyState.focus, .appearance)
        XCTAssertEqual(store.menuOptions.count, FocusArea.allCases.count)
        XCTAssertTrue(store.menuOptions.allSatisfy { $0.type == .rescue })
        store.updateDailyState(DailyState(bodyStatus: .pain))
        XCTAssertTrue(store.menuOptions.isEmpty)
        store.selectMenu(longPlan)
        XCTAssertNil(store.startWorkout())
    }

    func testLocalHintRefersToTheFirstMovementOrHowToPause() throws {
        let plan = WorkoutCatalog.standard
        let exercise = try XCTUnwrap(plan.exercises.first)
        let uninterrupted = DailyState(interruptionRisk: false)
        XCTAssertTrue(LocalCoachMessage.make(state: uninterrupted, plan: plan).contains(exercise.keyPoint))
        XCTAssertTrue(LocalCoachMessage.make(state: DailyState(), plan: plan).contains("後で続ける"))
    }

    func testSecondSideResumesPausedWithoutRunningDuringRelaunch() throws {
        let defaults = testDefaults()
        let plan = WorkoutCatalog.plan(for: .appearance, type: .standard, variation: 1)
        var session = WorkoutSession(plan: plan)
        while !session.finished && session.exercise?.secondsPerSide == nil { _ = session.advance() }
        defaults.set(try XCTUnwrap(session.checkpoint), forKey: "futurebody.session-position")
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        let first = try XCTUnwrap(store.startWorkout())
        var timer = try XCTUnwrap(first.timer)
        let duration = TimeInterval(timer.seconds)
        timer.start(at: 0)
        timer.startOtherSide(at: duration / 2)
        XCTAssertFalse(timer.secondSide)
        timer.startOtherSide(at: duration)
        XCTAssertTrue(timer.secondSide)
        timer.pause(at: duration + 5.75)
        store.rememberTimer(timer, from: first)

        let reopened = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        let saved = try XCTUnwrap(reopened.startWorkout())
        XCTAssertEqual(saved.position, first.position)
        var resumed = try XCTUnwrap(saved.timer)
        XCTAssertTrue(resumed.secondSide)
        XCTAssertFalse(resumed.running(at: 900))
        XCTAssertEqual(resumed.remaining(at: 900), resumed.seconds - 5)
        resumed.start(at: 900)
        XCTAssertEqual(resumed.remaining(at: 900.5), resumed.seconds - 6)
        resumed.reset()
        reopened.rememberTimer(resumed, from: saved)
        let reset = try XCTUnwrap(reopened.inProgress)
        XCTAssertEqual(reset, first)
        XCTAssertFalse(reopened.advance(from: reset))
        reopened.rememberTimer(timer, from: saved)
        reopened.previous(from: try XCTUnwrap(reopened.inProgress))
        XCTAssertEqual(reopened.inProgress, first)
        reopened.discardWorkout()
        reopened.rememberTimer(timer, from: first)
        XCTAssertNil(WorkoutStore(syncEnabled: false, userDefaults: defaults).inProgress)
    }

    func testLowEnergyRecommendsRescuePlan() {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        store.dailyState = DailyState(availableMinutes: 10, energy: .low, bodyStatus: .good, interruptionRisk: true)

        XCTAssertEqual(store.recommendedPlan.type, .rescue)
    }

    func testPainRecommendsRescuePlan() {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        store.dailyState = DailyState(availableMinutes: 15, energy: .high, bodyStatus: .pain, interruptionRisk: false)

        XCTAssertEqual(store.recommendedPlan.type, .rescue)
        XCTAssertTrue(store.shouldRestToday)
    }

    func testInterruptionRiskDoesNotReplaceFifteenMinuteChoice() {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        store.dailyState = DailyState(availableMinutes: 15, energy: .high, bodyStatus: .good, interruptionRisk: true)

        XCTAssertEqual(store.recommendedPlan.type, .extended)
    }

    func testHighEnergyAndTimeRecommendsExtendedPlan() {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        store.dailyState = DailyState(availableMinutes: 15, energy: .high, bodyStatus: .good, interruptionRisk: false)

        XCTAssertEqual(store.recommendedPlan.type, .extended)
        XCTAssertEqual(store.recommendedPlan.type.durationLabel, "15分以上")
        XCTAssertEqual(store.recommendedPlan.rounds, 3)
    }

    func testTenMinutePlanUsesTwoRounds() {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        store.dailyState = DailyState(availableMinutes: 10, energy: .normal, bodyStatus: .good, interruptionRisk: true)

        XCTAssertEqual(store.recommendedPlan.type, .standard)
        XCTAssertEqual(store.recommendedPlan.type.durationLabel, "10分")
        XCTAssertEqual(store.recommendedPlan.rounds, 2)
        XCTAssertTrue(store.recommendedPlan.format.contains("2周"))
    }

    func testWorkoutVariationsUseDifferentExerciseRoutes() {
        let first = WorkoutCatalog.plan(for: .appearance, type: .standard, variation: 0)
        let second = WorkoutCatalog.plan(for: .appearance, type: .standard, variation: 1)

        XCTAssertNotEqual(first.id, second.id)
        XCTAssertNotEqual(first.exercises.map(\.name), second.exercises.map(\.name))
    }

    func testAppearanceFocusRecommendsAppearancePlan() {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        store.dailyState = DailyState(availableMinutes: 10, energy: .normal, bodyStatus: .good, interruptionRisk: false, focus: .appearance)

        XCTAssertEqual(store.recommendedPlan.focus, .appearance)
        XCTAssertTrue(store.recommendedPlan.title.contains("お腹"))
        XCTAssertTrue(store.recommendedPlan.exercises.contains { $0.purpose.contains("お腹") })
    }

    func testUpperBodyFocusRecommendsChestAndArmPlan() {
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults())
        store.dailyState = DailyState(availableMinutes: 10, energy: .normal, bodyStatus: .good, interruptionRisk: false, focus: .upperBody)

        XCTAssertEqual(store.recommendedPlan.focus, .upperBody)
        XCTAssertTrue(store.recommendedPlan.title.contains("胸と腕"))
        XCTAssertTrue(store.recommendedPlan.exercises.contains { $0.purpose.contains("腕") })
    }

    func testOldDailyStateWithoutFocusDefaultsToAppearance() throws {
        let data = #"{"availableMinutes":10,"energy":"normal","bodyStatus":"good","interruptionRisk":true}"#.data(using: .utf8)!

        let state = try JSONDecoder().decode(DailyState.self, from: data)

        XCTAssertEqual(state.focus, .appearance)
    }

    func testCompletionIsPersisted() {
        let defaults = testDefaults()
        let firstStore = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        firstStore.complete(plan: WorkoutCatalog.rescue)

        let secondStore = WorkoutStore(syncEnabled: false, userDefaults: defaults)

        XCTAssertEqual(secondStore.totalCompleted, 1)
        XCTAssertEqual(secondStore.records.first?.sessionType, .rescue)
    }

    func testLocalCoachPrioritizesRestWhenPainIsSelected() {
        let state = DailyState(availableMinutes: 15, energy: .high, bodyStatus: .pain, interruptionRisk: false)
        let message = LocalCoachMessage.make(state: state, plan: WorkoutCatalog.standard)

        XCTAssertTrue(message.contains("休む"))
    }

    func testLocalCoachKeepsTheSmallestStepOnBusyLowEnergyDays() {
        let state = DailyState(availableMinutes: 10, energy: .low, bodyStatus: .good, interruptionRisk: true)
        let message = LocalCoachMessage.make(state: state, plan: WorkoutCatalog.rescue)

        XCTAssertTrue(message.contains("2分"))
    }

    func testMergingRemoteAndLocalDuplicateRecordsKeepsOneRecord() {
        let id = UUID()
        let remoteRecord = WorkoutRecord(
            id: id,
            planID: "remote-plan",
            sessionType: .standard,
            completedAt: Date(timeIntervalSince1970: 100),
            durationMinutes: 10
        )
        let localRecord = WorkoutRecord(
            id: id,
            planID: "local-plan",
            sessionType: .rescue,
            completedAt: Date(timeIntervalSince1970: 200),
            durationMinutes: 2
        )

        let merged = mergeWorkoutRecords(remoteRecords: [remoteRecord], localRecords: [localRecord])

        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged.first?.planID, "local-plan")
    }

    func testFailedScheduleDoesNotPersistAnEnabledReminder() async {
        let defaults = testDefaults()
        let reminders = ReminderClient(
            authorize: { true },
            add: { _ in throw CocoaError(.fileWriteUnknown) },
            remove: { _ in }
        )
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders)

        let scheduled = await store.requestReminderPermission()

        XCTAssertFalse(scheduled)
        XCTAssertEqual(store.reminderIssue, .failed)
        XCTAssertFalse(store.reminderEnabled)
        XCTAssertFalse(WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders).reminderEnabled)
    }

    func testReminderCanBeRetriedAndCancelledAfterReload() async throws {
        let defaults = testDefaults()
        var permitted = false
        var pending: UNNotificationRequest?
        let reminders = ReminderClient(
            authorize: { permitted },
            add: { pending = $0 },
            remove: { if pending?.identifier == $0 { pending = nil } }
        )
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders)
        let denied = await store.requestReminderPermission()
        XCTAssertFalse(denied)
        XCTAssertNil(pending)

        permitted = true
        let scheduled = await store.requestReminderPermission()
        XCTAssertTrue(scheduled)
        let trigger = try XCTUnwrap(pending?.trigger as? UNCalendarNotificationTrigger)
        XCTAssertTrue(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents.hour, 20)
        XCTAssertEqual(trigger.dateComponents.minute, 50)

        let reopened = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders)
        XCTAssertTrue(reopened.reminderEnabled)
        reopened.disableReminder()
        XCTAssertNil(pending)
        XCTAssertFalse(WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders).reminderEnabled)
    }

    func testDeletingDataWhileSchedulingDoesNotRestoreReminderOrRecord() async throws {
        let defaults = testDefaults()
        var pending: UNNotificationRequest?
        weak var target: WorkoutStore?
        let reminders = ReminderClient(
            authorize: { true },
            add: { request in
                try await target?.deleteAllData()
                pending = request
            },
            remove: { if pending?.identifier == $0 { pending = nil } }
        )
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders)
        target = store
        store.complete(plan: WorkoutCatalog.rescue)

        let scheduled = await store.requestReminderPermission()

        XCTAssertFalse(scheduled)
        XCTAssertNil(pending)
        XCTAssertFalse(store.reminderEnabled)
        let reopened = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders)
        XCTAssertFalse(reopened.reminderEnabled)
        XCTAssertTrue(reopened.records.isEmpty)
    }

    func testDailyChoicesSurviveRelaunchAndReset() async throws {
        let defaults = testDefaults()
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        store.updateDailyState(DailyState(availableMinutes: 15, energy: .high, bodyStatus: .good,
                                          interruptionRisk: false, focus: .upperBody))
        store.complete(plan: store.recommendedPlan)
        let restored = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: ReminderClient(
            authorize: { false }, add: { _ in }, remove: { _ in }
        ))
        XCTAssertEqual(restored.dailyState, store.dailyState)
        XCTAssertEqual(restored.records.map(\.id), store.records.map(\.id))

        try await restored.deleteAllData()

        let reset = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        XCTAssertEqual(reset.dailyState, DailyState())
        XCTAssertTrue(reset.records.isEmpty)
    }

    func testInviteTrimsInputAndRejectsInvalidCodesBeforeSending() async {
        XCTAssertEqual(FriendsStore.invite("  abcd2345\n"), "ABCD2345")
        for input in ["", "ABCDE23", "A2BC D347", "ABCDEFGHI", "ABCD0123", "一BCD2345"] {
            XCTAssertNil(FriendsStore.invite(input))
        }
        let friends = FriendsStore()
        let accepted = await friends.acceptInviteCode("invalid")
        XCTAssertFalse(accepted)
        XCTAssertNotNil(friends.errorMessage)
    }

    func testHiddenFriendCanBeRemovedWithoutDisplayingPrivateActivity() {
        let profile = FriendProfile.hidden(id: "linked")
        XCTAssertEqual(profile.id, "linked")
        XCTAssertFalse(profile.activityVisible)
        XCTAssertEqual(profile.lastWorkoutLabel, "活動は非公開です")
    }

    func testOnlyKnownHintsCanAppearEvenWhenTheModelReturnsText() {
        let options = ["最初の種目", "中断の手順", "記録の残し方"]
        for output in ["", "0", "-1", "4", "2.0", "2番", "2\n3", "マットの場所を確認してください。"] {
            XCTAssertNil(LocalCoachService.pick(output, from: options))
        }
        XCTAssertEqual(LocalCoachService.pick(" 2\n", from: options), options[1])
        XCTAssertNil(LocalCoachService.pick("1", from: []))
    }

    func testAllMenuHintsReferToTheCurrentMenu() throws {
        for plan in WorkoutCatalog.all {
            let state = DailyState(availableMinutes: plan.type.minutes, focus: plan.focus)
            let hints = LocalCoachMessage.options(state: state, plan: plan)
            let exercise = try XCTUnwrap(plan.exercises.first)
            XCTAssertTrue(hints.contains { $0.contains(exercise.keyPoint) })
            let setup = try XCTUnwrap(exercise.steps.first)
            XCTAssertTrue(hints.contains(setup))
            XCTAssertFalse(hints.contains { $0.contains(exercise.target) })
            XCTAssertEqual(Set(hints).count, hints.count)
            var resting = state
            resting.bodyStatus = .pain
            let rest = LocalCoachMessage.options(state: resting, plan: plan)
            XCTAssertEqual(rest.count, 1)
            XCTAssertTrue(rest[0].contains("休む"))
        }
    }

    func testIncompleteWorkoutRestoresItsNextStepAndFinishesOnce() throws {
        let defaults = testDefaults()
        let first = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        first.updateDailyState(DailyState(availableMinutes: 2))
        let original = try XCTUnwrap(first.startWorkout())
        XCTAssertFalse(first.advance(from: original))
        XCTAssertTrue(first.records.isEmpty)
        let restored = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        let next = try XCTUnwrap(restored.inProgress)
        XCTAssertEqual(next.id, original.id)
        XCTAssertEqual(next.plan, original.plan)
        XCTAssertEqual(next.position, 1)
        XCTAssertFalse(restored.advance(from: original))
        XCTAssertEqual(restored.inProgress, next)
        XCTAssertTrue(restored.advance(from: next))
        XCTAssertFalse(restored.advance(from: next))
        XCTAssertNil(restored.inProgress)
        let finished = WorkoutStore(syncEnabled: false, userDefaults: defaults)
        XCTAssertNil(finished.inProgress)
        XCTAssertEqual(finished.records.map(\.id), [original.id])
        XCTAssertEqual(finished.records.first?.planID, original.plan.id)
    }

    func testRestAndResetPreventStaleProgressFromBecomingARecord() async throws {
        let defaults = testDefaults()
        var cancelled: String?
        let reminders = ReminderClient(authorize: { false }, add: { _ in }, remove: { cancelled = $0 })
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: reminders)
        store.updateDailyState(DailyState(availableMinutes: 2))
        let original = try XCTUnwrap(store.startWorkout())
        XCTAssertFalse(store.advance(from: original))
        let pending = try XCTUnwrap(store.inProgress)
        store.updateDailyState(DailyState(bodyStatus: .pain))
        XCTAssertFalse(store.advance(from: pending))
        XCTAssertNil(store.startWorkout())
        store.updateDailyState(DailyState())
        store.discardWorkout()
        XCTAssertFalse(store.advance(from: pending))
        XCTAssertTrue(store.records.isEmpty)
        XCTAssertNil(WorkoutStore(syncEnabled: false, userDefaults: defaults).inProgress)
        let fresh = try XCTUnwrap(store.startWorkout())
        XCTAssertNotEqual(fresh.id, pending.id)
        try await store.deleteAllData()
        XCTAssertEqual(cancelled, "futurebody-evening-reminder")
        XCTAssertNil(store.inProgress)
        XCTAssertNil(WorkoutStore(syncEnabled: false, userDefaults: defaults).inProgress)
    }

    func testRevokedPermissionOrLostRequestClearsOnlyTheLocalReminder() async {
        let defaults = testDefaults()
        var scheduled: String?
        var blocked = false
        let client = ReminderClient(
            authorize: { !blocked },
            add: { scheduled = $0.identifier },
            remove: { if $0 == scheduled { scheduled = nil } },
            inspect: { identifier in
                if blocked { return .denied }
                return scheduled == identifier ? nil : .missing
            }
        )
        let store = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: client)
        store.complete(plan: WorkoutCatalog.rescue)
        _ = await store.requestReminderPermission()
        let reopened = WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: client)
        await reopened.refreshReminderStatus()
        XCTAssertTrue(reopened.reminderEnabled)
        XCTAssertNil(reopened.reminderIssue)
        blocked = true
        await reopened.refreshReminderStatus()
        XCTAssertFalse(reopened.reminderEnabled)
        XCTAssertEqual(reopened.reminderIssue, .denied)
        XCTAssertNil(scheduled)
        XCTAssertFalse(WorkoutStore(syncEnabled: false, userDefaults: defaults, reminders: client).reminderEnabled)
        blocked = false
        await reopened.refreshReminderStatus()
        XCTAssertNil(reopened.reminderIssue)
        XCTAssertFalse(reopened.reminderEnabled)
        _ = await reopened.requestReminderPermission()
        scheduled = nil
        await reopened.refreshReminderStatus()
        XCTAssertEqual(reopened.reminderIssue, .missing)
        XCTAssertFalse(reopened.reminderEnabled)
        XCTAssertEqual(reopened.records.count, 1)
    }

    func testOldPermissionCheckCannotRemoveANewerRequest() async {
        weak var target: WorkoutStore?
        var scheduled: String?
        let client = ReminderClient(
            authorize: { true },
            add: { scheduled = $0.identifier },
            remove: { _ in scheduled = nil },
            inspect: { _ in
                target?.disableReminder()
                _ = await target?.requestReminderPermission()
                return .denied
            }
        )
        let store = WorkoutStore(syncEnabled: false, userDefaults: testDefaults(), reminders: client)
        target = store
        _ = await store.requestReminderPermission()
        await store.refreshReminderStatus()
        XCTAssertTrue(store.reminderEnabled)
        XCTAssertNotNil(scheduled)
        XCTAssertNil(store.reminderIssue)
    }

    private func testDefaults() -> UserDefaults {
        let suiteName = "FutureBodyTests.\(UUID().uuidString)"
        return UserDefaults(suiteName: suiteName)!
    }
}
