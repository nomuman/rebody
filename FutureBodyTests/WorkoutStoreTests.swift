import XCTest
import UserNotifications
@testable import FutureBody

@MainActor
final class WorkoutStoreTests: XCTestCase {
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

    func testHiddenFriendCanBeRemovedWithoutDisplayingPrivateActivity() {
        let profile = FriendProfile.hidden(id: "linked")
        XCTAssertEqual(profile.id, "linked")
        XCTAssertFalse(profile.activityVisible)
        XCTAssertEqual(profile.lastWorkoutLabel, "活動は非公開です")
    }

    func testCoachFallsBackForFragmentsOrMultipleSuggestions() {
        XCTAssertNil(LocalCoachService.safeMessage("10分のいつでも始められるお腹まわりを今すぐ。"))
        XCTAssertNil(LocalCoachService.safeMessage("今日は身体を更新しましょう。"))
        XCTAssertNil(LocalCoachService.safeMessage("少し休みましょう。次は走りましょう。"))
        XCTAssertNil(LocalCoachService.safeMessage(String(repeating: "あ", count: 70) + "です。"))
        let valid = "最初の種目は、動き方を確認してから始めましょう。"
        XCTAssertEqual(LocalCoachService.safeMessage("  \(valid)\n"), valid)
    }

    private func testDefaults() -> UserDefaults {
        let suiteName = "FutureBodyTests.\(UUID().uuidString)"
        return UserDefaults(suiteName: suiteName)!
    }
}
