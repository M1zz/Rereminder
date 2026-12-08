import XCTest
@testable import Rereminder

/// Siri 가 앱을 열지 않고 읽는 타이머 상태 — 홈 화면 위젯과 같은 앱 그룹 값을 읽는다.
final class SiriTimerStatusTests: XCTestCase {
    private let suite = "SiriTimerStatusTests"
    private var defaults: UserDefaults!
    private let now = Date(timeIntervalSince1970: 1_000_000)

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    func test_idleWhenNothingStored() {
        XCTAssertEqual(SiriTimerStatus.read(from: defaults, now: now).phase, .idle)
        XCTAssertEqual(SiriTimerStatus.read(from: defaults, now: now).remainingMinutes(now: now), 0)
    }

    func test_runningGivesEndAndNextAlert() {
        defaults.set(true, forKey: "timerIsRunning")
        defaults.set(now.addingTimeInterval(600).timeIntervalSince1970, forKey: "timerEndDate")
        defaults.set([900, 300, 60], forKey: "timerPrealertOffsets")   // 900 은 이미 지났다

        let status = SiriTimerStatus.read(from: defaults, now: now)
        XCTAssertEqual(status.phase, .running(end: now.addingTimeInterval(600), nextAlert: now.addingTimeInterval(300)))
        XCTAssertEqual(status.remainingMinutes(now: now), 10)
    }

    func test_remainingMinutesRoundUp() {
        defaults.set(true, forKey: "timerIsRunning")
        defaults.set(now.addingTimeInterval(30).timeIntervalSince1970, forKey: "timerEndDate")
        XCTAssertEqual(SiriTimerStatus.read(from: defaults, now: now).remainingMinutes(now: now), 1)
    }

    func test_pausedUsesStoredRemaining() {
        defaults.set(true, forKey: "timerIsPaused")
        defaults.set(now.addingTimeInterval(-100).timeIntervalSince1970, forKey: "timerEndDate")   // 멈추기 전 값
        defaults.set(125.0, forKey: TimerEngine.pausedRemainingKey)
        XCTAssertEqual(SiriTimerStatus.read(from: defaults, now: now).phase, .paused(remaining: 125))
    }

    func test_pastEndIsFinished() {
        defaults.set(true, forKey: "timerIsRunning")
        defaults.set(now.addingTimeInterval(-5).timeIntervalSince1970, forKey: "timerEndDate")
        XCTAssertEqual(SiriTimerStatus.read(from: defaults, now: now).phase, .finished)
    }
}
