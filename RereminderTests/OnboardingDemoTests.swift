//
//  OnboardingDemoTests.swift
//  RereminderTests
//
//  첫 실행 그림의 장난감 타이머와 백지 시작 판정.
//

import XCTest
@testable import Rereminder

@MainActor
final class OnboardingDemoTests: XCTestCase {

    func test_speed_followsDemoLength() {
        for total in [600, 1800, 3600] {
            let demo = OnboardingDemoTimer(totalSeconds: total, alerts: [60])
            XCTAssertEqual(Double(total) / demo.speed, OnboardingDemoTimer.demoSeconds, accuracy: 0.01)
        }
    }

    func test_alertsOutsideTheTimer_areDropped() {
        let demo = OnboardingDemoTimer(totalSeconds: 600, alerts: [900, 300, 0, -1])
        XCTAssertEqual(demo.alerts, [300])
    }

    // MARK: - 알림 앞뒤는 실제 속도

    private func warp(_ remaining: Double) -> Double {
        OnboardingDemoTimer.warpSpeed(remaining: remaining, total: 900, alerts: [300, 60])
    }

    /// 종이 울리기 직전부터 울린 직후까지는 1배속이다. 빨리 감긴 채 울리면 무슨 일이 났는지 안 보인다.
    func test_알림과_종료_앞뒤는_실제_속도로_흐른다() {
        for remaining in [302.0, 300, 299, 61, 60, 59, 2, 0] {
            XCTAssertEqual(warp(remaining), 1, "남은 \(remaining)초")
        }
    }

    /// 아무 일도 없는 구간은 빨리 감고, 알림에 다가갈수록 느려진다.
    func test_빈_구간은_빠르고_알림에_다가가며_느려진다() {
        XCTAssertGreaterThan(warp(600), 100)
        XCTAssertGreaterThan(warp(180), 100)
        XCTAssertGreaterThan(warp(320), warp(305))
        XCTAssertGreaterThan(warp(305), 1)
    }

    /// 시작하자마자 최고 속도로 튀지 않는다.
    func test_시작은_천천히_떠난다() {
        XCTAssertEqual(warp(900), 1)
        XCTAssertLessThan(warp(899), warp(880))
    }

    /// 체험이 너무 길어지면 아무도 끝까지 보지 않는다. 15분에 종 둘이 20초 안쪽이어야 한다.
    func test_체험은_이십초_안에_끝난다() {
        var remaining = 900.0
        var seconds = 0.0
        let step = 1.0 / 30.0
        while remaining > 0, seconds < 60 {
            remaining -= step * warp(remaining)
            seconds += step
        }
        XCTAssertLessThan(seconds, 20)
        XCTAssertGreaterThan(seconds, 10)
    }

    /// 기존 사용자는 백지 시작이 아니다 — 온보딩을 봤거나 타이머를 건 적이 있으면 화면이 그대로다.
    func test_blankStart_onlyForNewInstalls() {
        XCTAssertTrue(BlankStart.isNewInstall(hasSeenOnboarding: false, timerStarts: 0))
        XCTAssertFalse(BlankStart.isNewInstall(hasSeenOnboarding: true, timerStarts: 0))
        XCTAssertFalse(BlankStart.isNewInstall(hasSeenOnboarding: false, timerStarts: 3))
    }

    private func stage(new: Bool, runs: Int = 0, pref: BlankStart.Preference = .automatic, session: Bool = false) -> BlankStart.Stage {
        BlankStart.stage(isNewInstall: new, completions: runs, preference: pref, hasUsedSession: session)
    }

    func test_기존_사용자는_고르지_않으면_전부_보인다() {
        XCTAssertEqual(stage(new: false), .everything)
    }

    func test_새_사용자는_완주할수록_하나씩_드러난다() {
        let stages = (0...5).map { stage(new: true, runs: $0) }
        XCTAssertEqual(stages, [.dial, .alerts, .saving, .session, .session, .everything])
    }

    func test_단순하게_골라도_써_본_세션_모드는_남는다() {
        XCTAssertEqual(stage(new: false, pref: .simple), .saving)
        XCTAssertEqual(stage(new: false, pref: .simple, session: true), .session)
    }

    func test_단순하게_고른_사람은_완주해도_저절로_돌아오지_않는다() {
        XCTAssertEqual(stage(new: false, runs: 50, pref: .simple), .saving)
    }

    func test_모든_기능_보기는_언제나_전부다() {
        XCTAssertEqual(stage(new: true, pref: .all), .everything)
        XCTAssertEqual(stage(new: false, pref: .all), .everything)
    }

    /// 어디에 쓰는지 답하면 그 자리에 맞는 기능이 **하나** 열린다: 세션 모드이거나, 다이얼에 올라가는 반복이거나.
    func test_답한_자리마다_기능이_하나씩_열린다() {
        // 쓰임새마다 토글이 하는 일은 하나다: 대본(발표) · 반복(수업 · 운동 · 공부) · 안건 나누기(회의)
        for occasion in BlankStart.Occasion.allCases {
            if occasion.barToggle == .session { XCTAssertTrue(occasion.opensSession, "\(occasion)") }
            XCTAssertEqual(occasion.barToggle == .rounds, occasion.setup != nil, "\(occasion)")
            XCTAssertFalse(occasion.opens.isEmpty, "\(occasion)")
        }
        // 토글의 그림은 쓰임새마다 다르다
        XCTAssertEqual(Set(BlankStart.Occasion.allCases.map(\.toggleSymbol)).count, BlankStart.Occasion.allCases.count)
        // 안건 나누기: 30분을 셋으로
        XCTAssertEqual(BlankStart.Occasion.agendaOffsets(totalSeconds: 1800), [1200, 600])
        XCTAssertTrue(BlankStart.Occasion.agendaOffsets(totalSeconds: 20).isEmpty)
        XCTAssertTrue(BlankStart.opensSessionEarly(occasionRaw: BlankStart.Occasion.presentation.rawValue))
        XCTAssertFalse(BlankStart.opensSessionEarly(occasionRaw: BlankStart.Occasion.workout.rawValue))
        // 답하지 않은 사람(건너뜀 · 기존 사용자)은 완주 횟수를 따른다
        XCTAssertFalse(BlankStart.opensSessionEarly(occasionRaw: ""))
    }

    /// 공부: 오늘 마친 수는 그날에만 쌓이고 날이 바뀌면 0 이다.
    func test_오늘_마친_수는_날이_바뀌면_다시_센다() {
        let defaults = UserDefaults(suiteName: "StudyTallyTests")!
        defaults.removePersistentDomain(forName: "StudyTallyTests")
        let today = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(StudyTally.today(now: today, defaults: defaults), 0)
        StudyTally.add(4, now: today, defaults: defaults)
        StudyTally.add(4, now: today.addingTimeInterval(3600), defaults: defaults)
        XCTAssertEqual(StudyTally.today(now: today.addingTimeInterval(3600), defaults: defaults), 8)
        XCTAssertEqual(StudyTally.today(now: today.addingTimeInterval(2 * 86_400), defaults: defaults), 0)
    }

    /// 회의: 안건마다 잡은 시간과 실제로 쓴 시간이 남는다.
    func test_안건마다_쓴_시간이_남는다() {
        var log = MeetingLog.start(mainSeconds: 1800, offsets: [1200, 600])
        XCTAssertEqual(log.planned, [600, 600, 600])
        XCTAssertEqual(log.currentIndex, 0)
        log.advance(atElapsed: 750)            // 첫 안건이 2분 30초 넘겼다
        XCTAssertEqual(log.actual(0), 750)
        XCTAssertEqual(log.over(0), 150)
        log.advance(atElapsed: 1200)           // 둘째는 2분 30초 덜 썼다
        XCTAssertEqual(log.over(1), -150)
        XCTAssertNil(log.actual(2))
        log.close(atElapsed: 2000)             // 회의가 넘겨서 끝났다
        XCTAssertEqual(log.over(2), 200)
        XCTAssertNil(log.currentIndex)
        log.advance(atElapsed: 2100)           // 다 넘긴 뒤에는 더 적지 않는다
        XCTAssertEqual(log.finishedAt.count, 3)
    }

    /// 회의: 안건 수를 바꾸면 그 수로 나뉜다.
    func test_안건_수만큼_나눈다() {
        XCTAssertEqual(BlankStart.Occasion.agendaOffsets(totalSeconds: 2400, parts: 4), [1800, 1200, 600])
        XCTAssertEqual(BlankStart.Occasion.agendaOffsets(totalSeconds: 600, parts: 2), [300])
    }

    /// 올려 주는 설정은 다이얼이 받을 수 있는 모양이어야 한다(구간 둘, 종 하나, 여러 회).
    func test_올려_주는_반복은_다이얼에_올라간다() {
        for occasion in BlankStart.Occasion.allCases {
            guard let setup = occasion.setup else { continue }
            let dial = IntervalList.setup(from: setup.lengths)
            XCTAssertNotNil(dial, "\(occasion)")
            XCTAssertEqual(dial?.offsets.count, 1, "\(occasion)")
            XCTAssertGreaterThan(setup.rounds, 1, "\(occasion)")
        }
        XCTAssertEqual(BlankStart.Occasion.study.setup?.rounds, Pomodoro.rounds)
    }

    func test_복잡한지는_기존_사용자에게_한_번만_묻는다() {
        XCTAssertTrue(BlankStart.shouldAskComplexity(isNewInstall: false, preference: .automatic, alreadyAsked: false))
        XCTAssertFalse(BlankStart.shouldAskComplexity(isNewInstall: false, preference: .automatic, alreadyAsked: true))
        XCTAssertFalse(BlankStart.shouldAskComplexity(isNewInstall: true, preference: .automatic, alreadyAsked: false))
        XCTAssertFalse(BlankStart.shouldAskComplexity(isNewInstall: false, preference: .all, alreadyAsked: false))
    }

    func test_수업은_한_번에_하나씩_놓친_것부터() {
        XCTAssertNil(BlankStart.dueLesson(completions: 0, learned: []))
        XCTAssertEqual(BlankStart.dueLesson(completions: 1, learned: []), .moreAlerts)
        XCTAssertEqual(BlankStart.dueLesson(completions: 3, learned: []), .moreAlerts)
        XCTAssertEqual(BlankStart.dueLesson(completions: 3, learned: [.moreAlerts]), .templates)
        XCTAssertNil(BlankStart.dueLesson(completions: 3, learned: [.moreAlerts, .templates]))
        XCTAssertEqual(BlankStart.dueLesson(completions: 4, learned: [.moreAlerts, .templates]), .overtime)
    }

    func test_차오르기는_첫_시작_전에는_열_때마다_쓰던_사람에게는_한_번() {
        XCTAssertTrue(BlankStart.shouldPlayDialFill(timerStarts: 0, alreadyPlayed: true))
        XCTAssertTrue(BlankStart.shouldPlayDialFill(timerStarts: 20, alreadyPlayed: false))
        XCTAssertFalse(BlankStart.shouldPlayDialFill(timerStarts: 20, alreadyPlayed: true))
    }
}
