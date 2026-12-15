//
//  CurrentSetupRestoreTests.swift
//  RereminderTests
//
//  맞추기만 하고 시작하지 않은 설정도 다시 켜면 돌아온다 (QA-S1)
//

import XCTest
@testable import Rereminder

@MainActor
final class CurrentSetupRestoreTests: XCTestCase {

    private static let suiteName = "CurrentSetupRestoreTests.suite"
    private var suite: UserDefaults!

    override func setUp() {
        super.setUp()
        suite = UserDefaults(suiteName: Self.suiteName)
        suite.removePersistentDomain(forName: Self.suiteName)
        TimerScreenViewModel.lastUsedDefaults = suite
        clearSharedTimerState()
    }

    override func tearDown() {
        suite.removePersistentDomain(forName: Self.suiteName)
        TimerScreenViewModel.lastUsedDefaults = .standard
        clearSharedTimerState()
        super.tearDown()
    }

    private func clearSharedTimerState() {
        let shared = UserDefaults(suiteName: "group.leeo.toki")
        for key in ["timerIsRunning", "timerIsPaused", "timerMainDuration",
                    "timerEndDate", "timerStartDate", "timerPrealertOffsets", "timerName"] {
            shared?.removeObject(forKey: key)
        }
    }

    /// 저장은 잠깐 멈춘 뒤 한 번에 한다 — 그 시간을 기다린다.
    private func waitForSave() {
        let done = expectation(description: "debounced save")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { done.fulfill() }
        wait(for: [done], timeout: 2)
    }

    func test_adjustedWithoutStarting_survivesRelaunch() {
        let vm = TimerScreenViewModel()
        vm.restoreLastUsedConfigIfNeeded()
        vm.mainMinutes = 17
        vm.selectedOffsets = [300, 60]
        vm.finishMessage = "끝"
        vm.rounds = 2
        waitForSave()

        let relaunched = TimerScreenViewModel()
        XCTAssertEqual(relaunched.mainMinutes, 10, "새 인스턴스는 기본값에서 시작한다")
        relaunched.restoreLastUsedConfigIfNeeded()

        XCTAssertEqual(relaunched.mainMinutes, 17, "맞추기만 한 시간이 다시 켠 다이얼에 있어야 한다")
        XCTAssertEqual(relaunched.selectedOffsets, [300, 60])
        XCTAssertEqual(relaunched.finishMessage, "끝")
        XCTAssertEqual(relaunched.rounds, 2)
        XCTAssertEqual(relaunched.configuredMainSeconds, 17 * 60)
    }

    func test_adjustedAfterStart_winsOverLastStarted() {
        let vm = TimerScreenViewModel()
        vm.restoreLastUsedConfigIfNeeded()
        vm.mainMinutes = 25
        vm.applyCurrentSettings()   // 시작한 설정 — 25분
        vm.mainMinutes = 12         // 그 뒤에 맞추기만 함
        waitForSave()

        let relaunched = TimerScreenViewModel()
        relaunched.restoreLastUsedConfigIfNeeded()
        XCTAssertEqual(relaunched.mainMinutes, 12)
        // "마지막으로 쓴 설정"은 실제로 시작한 것만 남는다(반복 감지 · 지난번 한 줄)
        XCTAssertEqual(relaunched.lastUsedSetup?.mainSec, 25 * 60)
    }

    func test_beforeRestore_defaultsDoNotOverwriteSavedSetup() {
        let vm = TimerScreenViewModel()
        vm.restoreLastUsedConfigIfNeeded()
        vm.mainMinutes = 33
        waitForSave()

        // 복원을 아직 하지 않은 새 인스턴스의 기본값이 저장된 것을 덮으면 안 된다
        let fresh = TimerScreenViewModel()
        waitForSave()
        XCTAssertEqual(fresh.mainMinutes, 10)

        let relaunched = TimerScreenViewModel()
        relaunched.restoreLastUsedConfigIfNeeded()
        XCTAssertEqual(relaunched.mainMinutes, 33)
    }

    func test_startWithoutSavedDraft_restoresLastStarted() {
        let vm = TimerScreenViewModel()
        vm.mainMinutes = 40
        vm.applyCurrentSettings()

        let relaunched = TimerScreenViewModel()
        relaunched.restoreLastUsedConfigIfNeeded()
        XCTAssertEqual(relaunched.mainMinutes, 40)
    }
}
