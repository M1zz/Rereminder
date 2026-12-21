//
//  DialLapTests.swift
//  RereminderTests
//
//  원의 한 바퀴 길이는 총 시간을 따라간다 — 10분 이하는 10분 원, 넘으면 60분 원.
//  5분·10분짜리 타이머가 60분 원의 12시 근처 좁은 호에 종까지 몰려 잡기 어렵다는 제보(2026-12-08).
//
//  끄는 동안에는 한 바퀴 길이가 바뀌면 안 된다(손가락 밑에서 좌표가 바뀌면 핸들이 튄다).
//

import XCTest
@testable import Rereminder

@MainActor
final class DialLapTests: XCTestCase {

    // MARK: - 한 바퀴 길이 고르기

    /// 아래 시험들은 10분 원을 기준으로 적혀 있다. 짧은 원의 길이는 설정이라 여기서 못박는다.
    override func setUp() {
        super.setUp()
        UserDefaults.standard.set(600, forKey: TimeMapper.shortLapKey)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: TimeMapper.shortLapKey)
        super.tearDown()
    }

    func test_lap_followsTotalTime() {
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 8 * 60), 600, "8분이면 10분 원")
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 10 * 60), 600, "10분도 10분 원(꽉 찬 한 바퀴)")
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 10 * 60 + 10), 3600, "10분을 넘으면 60분 원")
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 45 * 60), 3600, "45분이면 60분 원")
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 90 * 60), 3600, "60분을 넘어도 60분 원의 두 번째 바퀴다")
    }

    /// 고른 적 없으면 15분 아래에서 원이 넓어진다. 고른 값이 목록에 없으면 기본값이다.
    func test_shortLap_defaultsToFifteenMinutes_andFollowsTheSetting() {
        UserDefaults.standard.removeObject(forKey: TimeMapper.shortLapKey)
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 12 * 60), 900, "12분이면 15분 원")
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 15 * 60 + 10), 3600)
        UserDefaults.standard.set(1800, forKey: TimeMapper.shortLapKey)
        XCTAssertEqual(TimeMapper.lapSeconds(fitting: 25 * 60), 1800, "30분으로 고르면 25분도 넓은 원")
        UserDefaults.standard.set(777, forKey: TimeMapper.shortLapKey)
        XCTAssertEqual(TimeMapper.shortLapSeconds, TimeMapper.defaultShortLapSeconds)
    }

    // MARK: - 각도 ↔ 시간

    func test_shortLap_spreadsMinutesAroundTheRing() {
        XCTAssertEqual(TimeMapper.secondsToAngle(from: 8 * 60, lapSeconds: 600), 288, accuracy: 0.0001)
        XCTAssertEqual(TimeMapper.secondsToAngle(from: 60, lapSeconds: 600), 36, accuracy: 0.0001,
                       "1분 전 알림이 6° 가 아니라 36° 에 선다")
        XCTAssertEqual(TimeMapper.angleToSeconds(from: 288, lapSeconds: 600), 480)
    }

    func test_everyLap_snapsToTenSeconds() {
        // 10분 원에서 10초 = 6°. 그 사이 각도는 가까운 10초로 간다.
        XCTAssertEqual(TimeMapper.angleToSeconds(from: 7, lapSeconds: 600), 10)
        XCTAssertEqual(TimeMapper.angleToSeconds(from: 10, lapSeconds: 600), 20)
        XCTAssertEqual(TimeMapper.angleToSeconds(from: 287, lapSeconds: 600) % 10, 0)
    }

    func test_hourLap_matchesTheOldDial() {
        for angle in stride(from: 0.0, through: 720.0, by: 13.7) {
            XCTAssertEqual(TimeMapper.angleToSeconds(from: angle, lapSeconds: 3600),
                           TimeMapper.angleToSeconds(from: angle), "60분 원은 예전 다이얼 그대로다")
        }
        XCTAssertEqual(TimeMapper.secondsToAngle(from: 2700, lapSeconds: 3600),
                       TimeMapper.secondsToAngle(from: 2700), accuracy: 0.0001)
    }

    func test_shortLap_reachesTwoLapsSoYouCanGrowPastTenMinutes() {
        XCTAssertEqual(TimeMapper.angleToSeconds(from: 450, lapSeconds: 600), 750, "10분 원을 넘겨 끌면 12:30")
        XCTAssertEqual(TimeMapper.angleToSeconds(from: 9999, lapSeconds: 600), 1200, "한 번에 20분까지")
        XCTAssertEqual(TimeMapper.angleToSeconds(from: 9999, lapSeconds: 3600), TimeMapper.maxSeconds)
    }

    func test_bellLimit_followsTheLap() {
        // 알림은 총 시간보다 10초 앞까지. 8분 타이머의 10분 원에서는 282°.
        XCTAssertEqual(DialDragTracker.maxAlertAngle(totalSeconds: 480, lapSeconds: 600), 282, accuracy: 0.0001)
        XCTAssertEqual(DialDragTracker.maxAlertAngle(totalSeconds: 480), 47, accuracy: 0.0001, "기본은 60분 원")
    }

    // MARK: - 끄는 동안은 그대로, 놓으면 맞춘다

    func test_dragAcrossTenMinutes_keepsTheLapUntilRelease() {
        let vm = TimerScreenViewModel()
        vm.selectedOffsets = []
        vm.setMainSeconds(8 * 60, announceClamp: false)
        XCTAssertEqual(vm.dialLapSeconds, 600)
        XCTAssertEqual(vm.mainAngle, 288, accuracy: 0.0001)

        vm.beginDialDrag()
        vm.mainAngle = 450                      // 한 바퀴를 넘겨 12:30 까지
        XCTAssertEqual(vm.mainMinutes * 60 + vm.mainSeconds, 750)
        XCTAssertEqual(vm.dialLapSeconds, 600, "끄는 동안에는 원이 바뀌지 않는다")
        XCTAssertEqual(vm.mainAngle, 450, accuracy: 0.0001, "핸들은 손끝 그대로")

        vm.endDialDrag()
        XCTAssertEqual(vm.dialLapSeconds, 3600, "놓으면 60분 원")
        XCTAssertEqual(vm.mainAngle, 75, accuracy: 0.0001)
    }

    func test_dragBelowTenMinutes_shrinksTheLapOnRelease() {
        let vm = TimerScreenViewModel()
        vm.selectedOffsets = []
        vm.setMainSeconds(45 * 60, announceClamp: false)
        XCTAssertEqual(vm.dialLapSeconds, 3600)

        vm.beginDialDrag()
        vm.mainAngle = 48                       // 8분
        XCTAssertEqual(vm.dialLapSeconds, 3600)
        vm.endDialDrag()

        XCTAssertEqual(vm.mainMinutes, 8)
        XCTAssertEqual(vm.dialLapSeconds, 600, "8분이면 10분 원")
        XCTAssertEqual(vm.mainAngle, 288, accuracy: 0.0001)
    }

    func test_whileDragging_handleFollowsFingerBetweenSnaps() {
        let vm = TimerScreenViewModel()
        vm.selectedOffsets = []
        vm.setMainSeconds(5 * 60, announceClamp: false)
        vm.beginDialDrag()
        vm.mainAngle = 182                      // 5:00(180°) 과 5:10(186°) 사이
        XCTAssertEqual(vm.mainAngle, 182, accuracy: 0.0001, "끄는 동안 핸들은 6° 씩 끊기지 않는다")
        XCTAssertEqual(vm.mainMinutes * 60 + vm.mainSeconds, 300)
        vm.endDialDrag()
        XCTAssertEqual(vm.mainAngle, 180, accuracy: 0.0001, "놓으면 10초 자리로")
    }

    func test_whileDragging_handleStopsAtTheEarliestBell() {
        let vm = TimerScreenViewModel()
        vm.setMainSeconds(8 * 60, announceClamp: false)
        vm.selectedOffsets = [180]
        vm.beginDialDrag()
        vm.mainAngle = 30                       // 알림(3분 전)보다 짧게 끌어도
        XCTAssertEqual(vm.mainMinutes * 60 + vm.mainSeconds, 190, "알림보다 10초 길게 멈춘다")
        XCTAssertEqual(vm.mainAngle, 114, accuracy: 0.0001, "핸들도 그 자리에서 멈춘다")
        vm.endDialDrag()
    }
}
