//
//  RereminderUITests.swift
//  RereminderUITests
//
//  실제 앱을 띄워 핵심 흐름 한 바퀴(시작 → 일시정지 → 재개 → 정지 → 설정)를 돌고,
//  주 화면의 접근성 감사를 한다.
//
//  화면 상태는 DEBUG 빌드의 `ScreenshotScene` 이 세운다(`-screenshotScene dial`) — 장면이 걸리면
//  온보딩·안내·알림 권한 창이 끼지 않는다. 언어는 영어로 고정해 버튼 이름으로 찾는다.
//

import XCTest

final class RereminderUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-screenshotScene", "dial",
                               "-hasSeenOnboarding", "YES",
                               "-AppleLanguages", "(en)",
                               "-AppleLocale", "en_US"]
        app.launch()
    }

    /// 시작 전 "알림 권한이 꺼져 있어요" 안내가 뜨면 "나중에"로 넘긴다(시뮬레이터는 권한이 없다).
    private func dismissPermissionWarningIfShown() {
        let later = app.alerts.buttons["Later"]
        if later.waitForExistence(timeout: 2) { later.tap() }
    }

    func testCoreTimerFlow() throws {
        let start = app.buttons["Start Timer"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        dismissPermissionWarningIfShown()

        let pause = app.buttons["Pause Timer"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        pause.tap()

        let resume = app.buttons["Resume Timer"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        resume.tap()

        let cancel = app.buttons["Cancel Timer"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 5))

        // 설정 ▸ 더 보기 — 개발자 메일 행이 있다.
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let more = app.buttons["More"].firstMatch
        for _ in 0..<8 where !more.isHittable { app.collectionViews.firstMatch.swipeUp() }
        more.tap()
        XCTAssertTrue(app.navigationBars["More"].waitForExistence(timeout: 5))
        // SwiftUI `Link` 는 버튼이 아니라 링크로 잡힌다 — 종류를 가리지 않고 이름으로 찾는다.
        let list = app.collectionViews.firstMatch
        let mail = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Email the Developer")).firstMatch
        for _ in 0..<8 where !mail.exists { list.swipeUp() }
        XCTAssertTrue(mail.exists)
    }

    /// 평소 실행(스크린샷 장면이 아닌)에서 아래 막대가 눌린다 — 아이패드에서 ⚙︎ · 🔖 이 안 눌린다는 제보(2026-12-08).
    /// LeeoKit 축하 카드를 빈 덮개에 붙여 화면 위에 얹었더니 아이패드에서 아래 막대의 터치를 가져갔다.
    /// ⚠️ 다른 시험은 `-screenshotScene` 으로 열어 그 카드가 아예 붙지 않는다. 이 시험만 평소처럼 연다.
    func testSettingsOpensOnBlankStart() throws {
        app.terminate()
        app.launchArguments = ["-hasSeenOnboarding", "YES",
                               "-blankStart.isNewInstall", "<true/>",
                               "-blankStart.completions", "0",
                               "-AppleLanguages", "(en)",
                               "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 10))
        // 시뮬레이터에 쌓인 실행 횟수에 따라 의견 요청이 뜰 수 있다.
        let later = app.alerts.buttons["Later"]
        if later.waitForExistence(timeout: 3) { later.tap() }
        let settings = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    }

    /// 설정 ▸ 친구에게 소개하기를 누르면 QR 초대 카드가 뜨고, 보낼 그림이 구워져 보내기 버튼이 선다.
    func testInviteCardShowsQR() throws {
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 10))
        app.buttons["Settings"].firstMatch.tap()
        let row = app.buttons["inviteFriend"]
        let list = app.collectionViews.firstMatch
        for _ in 0..<8 where !row.isHittable { list.swipeUp() }
        row.tap()
        XCTAssertTrue(app.images["inviteQR"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Close"].exists)
        // 보내기 버튼은 그림이 구워진 뒤에야 선다(설정 줄과 같은 이름이라 둘 이상이 된다).
        let share = app.buttons.matching(NSPredicate(format: "label == %@", row.label))
        XCTAssertTrue(share.count >= 1)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "invite-card"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testMainScreenAccessibilityAudit() throws {
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 10))
        try app.performAccessibilityAudit { issue in
            // 글자 크기만 거른다: 다이얼 위 글자(가운데 시간·링의 구간 번호)는 원 크기에 맞춰 그려야 링 밖으로
            // 넘치지 않고, 원 아래 구간 길이 칩은 큰 글씨에서 링을 덮지 않게 일부러 상한을 두었다
            // (TimerMainView.centerTimeDisplay · SectionLengthBar). 대비·라벨·터치 영역 등 나머지는 그대로 실패시킨다.
            if issue.auditType == .dynamicType { return true }
            return false
        }
    }

    /// 첫 실행을 마친 뒤의 "어디에 쓰나요": 그림보다 먼저 묻지 않고, 답하면 그 자리의 기능이 열린다.
    func testOccasionQuestionComesAfterIntro() throws {
        app.terminate()
        app.launchArguments = ["-hasSeenOnboarding", "NO",
                               "-blankStart.isNewInstall", "<true/>",
                               "-blankStart.completions", "0",
                               "-AppleLanguages", "(en)",
                               "-AppleLocale", "en_US"]
        app.launch()
        // 처음 뜨는 것은 그림이다. 질문이 아니다.
        XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["What do you need a timer for?"].exists)
        snap("intro-first")

        // 질문부터 열어(확인용 인자) 발표를 고르면 세션 모드가 아래 막대에 바로 선다.
        app.terminate()
        app.launchArguments += ["-introQuestion", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["What do you need a timer for?"].waitForExistence(timeout: 10))
        snap("occasion-question")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Presentation")).firstMatch.tap()
        app.buttons["Next"].tap()
        // 첫 실행을 마치면 알림 권한을 묻는다(시스템 창이라 앱이 아니라 홈 화면 쪽에 뜬다).
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons.element(boundBy: 1)
        if system.waitForExistence(timeout: 4) { system.tap() }
        sleep(2); snap("after-question")
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Session Mode"))
            .firstMatch.waitForExistence(timeout: 5))
        snap("after-presentation")
    }

    /// 설정에서 쓰임새를 운동으로 바꾸면 아래 막대의 토글이 반복이 되고, 켜면 반복이 다이얼에 올라간다.
    func testOccasionModeChangesTheBarToggle() throws {
        // 앞선 실행이 도는 타이머를 남겼으면 멈추고 시작한다.
        let leftover = app.buttons["Cancel Timer"].firstMatch
        if leftover.waitForExistence(timeout: 3) { leftover.tap() }
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 10))
        pickOccasion("general")   // 앞선 실행이 남긴 쓰임새를 지우고 시작한다
        pickOccasion("workout")
        // 고르면 스스로 메인으로 돌아간다 — 뒤로 가기를 누르지 않는다.
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 5))
        let toggle = app.descendants(matching: .any)["roundsToggle"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.tap()
        sleep(1); snap("mode-workout-on")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "8")).firstMatch.exists)
        // 운동은 도는 동안 화면이 지금 구간의 색으로 물든다(눈으로 볼 그림).
        app.buttons["Start Timer"].tap()
        dismissPermissionWarningIfShown()
        sleep(2); snap("mode-workout-running")
        let stop = app.buttons["Cancel Timer"].firstMatch
        if stop.waitForExistence(timeout: 3) { stop.tap() }
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 5))

        toggle.tap()

        // 회의로 바꾸면 같은 자리의 토글이 안건 나누기가 된다(종이 둘 선다).
        pickOccasion("meeting")
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.tap()
        sleep(1); snap("mode-meeting-on")
        // 안건 시트: 걸고, 다음으로 넘기면 그 안건에 쓴 시간이 남는다.
        app.buttons["Start Timer"].tap()
        dismissPermissionWarningIfShown()
        sleep(3)
        app.buttons["agendaButton"].firstMatch.tap()
        let next = app.buttons["agendaNext"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        sleep(1); snap("mode-meeting-agenda")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "→")).firstMatch.exists)
        app.buttons["Done"].firstMatch.tap()
        let stopMeeting = app.buttons["Cancel Timer"].firstMatch
        if stopMeeting.waitForExistence(timeout: 3) { stopMeeting.tap() }
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 5))
        toggle.tap()

        // 수업으로 바꾸면 토글이 큰 시계를 연다.
        pickOccasion("lesson")
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        snap("mode-lesson")
        toggle.tap()
        XCTAssertTrue(app.descendants(matching: .any)["bigClockTime"].waitForExistence(timeout: 5))
        snap("mode-lesson-bigclock")
        app.buttons["bigClockClose"].tap()

        // 되돌려 둔다(다른 시험이 그냥 타이머를 전제한다)
        pickOccasion("general")
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 5))
    }

    /// 눈으로 볼 화면들을 찍는다(도는 다이얼의 종료 종 · 저장한 설정 · 설정 · 기기 안내). `SHOTS_DIR` 을 줄 때만.
    func testScreensForEyes() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["SHOTS_DIR"] != nil, "눈 확인 때만")
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 10))
        app.buttons["Saved timers"].firstMatch.tap()
        let save = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Save")).firstMatch
        if save.waitForExistence(timeout: 2) { save.tap() }
        sleep(1)
        if !app.navigationBars["Saved setups"].exists { app.buttons["Saved timers"].firstMatch.tap() }
        sleep(1); snap("saved-setups")
        app.swipeDown(velocity: .fast)
        app.buttons["Settings"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        snap("settings-1")
        app.collectionViews.firstMatch.swipeUp(); snap("settings-2")
        app.collectionViews.firstMatch.swipeUp(); snap("settings-3")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Start Timer"].tap()
        dismissPermissionWarningIfShown()
        sleep(2); snap("running-finish-bell")
        let bell = app.buttons["End with a full alarm"]
        if bell.waitForExistence(timeout: 3) { bell.tap(); sleep(1); snap("finish-bell-option") }
    }

    /// 설정에서 쓰임새를 고르고 메인으로 돌아온다. 이미 그 쓰임새면 설정에 머무는 게 맞으므로 뒤로 간다.
    private func pickOccasion(_ id: String) {
        let row = app.buttons["occasion.\(id)"]
        app.buttons["Settings"].firstMatch.tap()
        // 누른 것이 안 먹었으면(막 닫히는 시트 등) 한 번 더 연다.
        if !app.collectionViews.firstMatch.waitForExistence(timeout: 3) { app.buttons["Settings"].firstMatch.tap() }
        XCTAssertTrue(app.collectionViews.firstMatch.waitForExistence(timeout: 5))
        for _ in 0..<4 where !row.isHittable { app.collectionViews.firstMatch.swipeUp(velocity: .slow) }
        row.tap()
        if !app.buttons["Start Timer"].waitForExistence(timeout: 3) {
            app.navigationBars.buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["Start Timer"].waitForExistence(timeout: 5))
    }

    /// 화면을 찍어 붙이고, `SHOTS_DIR` 이 있으면 그 폴더에도 남긴다.
    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            try? shot.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
        }
    }

    // MARK: - 심사용 녹화

    /// App Review 가 요구한 "앱을 켜는 순간부터 흐름 전체" 녹화를 시뮬레이터에서 찍을 때 쓴다.
    /// 평소 테스트(배포 전 검사)에서는 건너뛴다 — 1분 타이머를 끝까지 기다려 느리다.
    /// 찍는 법: `docs/app-review/review-information.md` ▸ 녹화.
    func testReviewDemo() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["REVIEW_DEMO"] == "1", "심사 녹화 때만")
        app.terminate()
        app.launchArguments = ["-screenshotScene", "reviewDemo",
                               "-hasSeenOnboarding", "YES",
                               "-blankStart.completions", "9",
                               "-blankStart.complexityAsked", "YES",
                               "-dev.testPaywall", "YES",
                               "-AppleLanguages", "(en)",
                               "-AppleLocale", "en_US"]
        app.launch()
        pause(3)

        // 1) 1분 타이머 — 시작, 일시정지, 재개, 30초 전 예비 알림, 끝
        let start = app.buttons["Start Timer"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        dismissPermissionWarningIfShown()
        pause(2)
        app.buttons["Pause Timer"].tap()
        pause(2)
        app.buttons["Resume Timer"].tap()
        let done = app.buttons["Dismiss timer alert"]
        XCTAssertTrue(done.waitForExistence(timeout: 90))
        pause(3)
        done.tap()
        pause(2)
        // 끝난 뒤에는 넘긴 시간(+00:05)을 센다 — 정지로 처음으로 돌아간다
        let stop = app.buttons["Cancel Timer"]
        if stop.waitForExistence(timeout: 3) { stop.tap() }
        pause(2)

        // 2) 반복 — 구간 목록에서 0:30 + 0:30 을 세 번
        let time = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Timer, Ready")).firstMatch
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        time.tap()
        let intervals = app.buttons["Intervals"]
        XCTAssertTrue(intervals.waitForExistence(timeout: 5))
        pause(1)
        intervals.tap()
        pause(2)
        let repeatRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Repeat")).firstMatch
        XCTAssertTrue(repeatRow.waitForExistence(timeout: 5))
        repeatRow.swipeUp(); pause(1)
        let plus = repeatRow.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -58, dy: 0))
        plus.tap(); pause(1)
        plus.tap(); pause(2)
        app.buttons["Apply"].firstMatch.tap()
        pause(3)
        start.tap()
        dismissPermissionWarningIfShown()
        pause(3)
        app.buttons["Cancel Timer"].tap()
        pause(2)

        // 3) 세션 모드 — 구간 이름과 대본이 도는 동안 보인다
        let session = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Session Mode")).firstMatch
        if session.waitForExistence(timeout: 5) {
            session.tap()
            pause(3)
            let startSession = app.buttons["Start Session"]
            if startSession.waitForExistence(timeout: 5) {
                startSession.tap()
                dismissPermissionWarningIfShown()
                pause(5)
                app.buttons["Cancel Timer"].tap()
                pause(2)
            }
            session.tap()
            pause(2)
        }

        // 4) 설정 ▸ 요금제 ▸ 페이월(구매 복원)
        app.buttons["Settings"].firstMatch.tap()
        pause(2)
        // 무료면 "Upgrade to …" 줄이, 이미 Pro 면(개발 빌드) "내 혜택 ▸ 기능 전체 보기" 가 같은 페이월을 연다
        let upgrade = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Upgrade to")).firstMatch
        let proRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Rereminder Pro")).firstMatch
        if upgrade.waitForExistence(timeout: 3) {
            upgrade.tap()
        } else if proRow.exists {
            proRow.tap()
            pause(3)
            let all = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@", "See all features")).firstMatch
            for _ in 0..<5 where !all.isHittable { app.swipeUp(); pause(1) }
            if all.exists { all.tap() }
        }
        pause(3)
        for _ in 0..<3 { app.swipeUp(); pause(1.5) }
        pause(2)
    }

    /// 가로로 눕힌 화면을 눈으로 확인할 때 쓴다(시뮬레이터를 명령줄로 돌릴 길이 없다).
    /// `LANDSCAPE_SCENE=<dial|running|session|sessionRunning>` 일 때만 돌고, 눕힌 채 40초 머문다 —
    /// 그동안 `xcrun simctl io <기기> screenshot` 으로 찍는다.
    func testLandscapeHold() throws {
        let scene = ProcessInfo.processInfo.environment["LANDSCAPE_SCENE"] ?? ""
        try XCTSkipIf(scene.isEmpty, "가로 확인 때만")
        app.terminate()
        app.launchArguments = ["-screenshotScene", scene,
                               "-hasSeenOnboarding", "YES",
                               "-blankStart.completions", "9",
                               "-blankStart.complexityAsked", "YES",
                               "-AppleLanguages", "(ko)",
                               "-AppleLocale", "ko_KR"]
        app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(40)
    }

    /// 링을 두 번 눌러 종이 그 자리에서 생기는지 녹화로 본다. `BELL_APPEAR=1` 일 때만.
    func testBellAppearInPlace() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["BELL_APPEAR"] == "1", "눈 확인 때만")
        let time = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Timer,")).firstMatch
        XCTAssertTrue(time.waitForExistence(timeout: 10))
        pause(3)
        // 아이패드 13 가로(1376×1032pt)에서 3시 방향 링 위 = 15분
        let ring = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 636, dy: 497))
        ring.doubleTap()
        pause(3)
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// 설정 버튼의 안내 말풍선은 **위로** 떠야 한다. 아래로 띄우면 화면 밖에 걸려 읽을 수 없고 첫 탭만 삼킨다.
    func testSettingsTipStaysOnScreen() throws {
        app.terminate()
        app.launchArguments = ["-dev.showTip", "multiDevice",
                               "-hasSeenOnboarding", "YES",
                               "-blankStart.completions", "99",
                               "-blankStart.complexityAsked", "YES",
                               "-AppleLanguages", "(en)",
                               "-AppleLocale", "en_US"]
        app.launch()
        let title = app.staticTexts["Use it everywhere"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 15), "말풍선이 뜨지 않는다")
        Thread.sleep(forTimeInterval: 1)   // 올라오는 움직임이 끝난 자리를 본다
        // 말풍선이 떠 있는 동안 뒤의 버튼은 계층에서 빠질 수 있어, 아래 막대 높이를 화면 끝에서 잰다.
        XCTAssertLessThanOrEqual(title.frame.maxY, app.frame.maxY - 76, "말풍선이 아래 막대 밑으로 내려갔다")
    }

    /// 타이머를 돌리는 동안에는 안내 말풍선이 뜨지 않는다.
    /// 세 번째로 시작하는 순간 "이 설정을 저장하세요"가 떠서, 끝났을 때의 확인 버튼을 덮고 첫 탭을 삼켰다.
    func testNoTipWhileTimerRuns() throws {
        app.terminate()
        app.launchArguments = ["-dev.showTip", "none",   // 말풍선 기록만 비운다
                               "-hasSeenOnboarding", "YES",
                               "-blankStart.isNewInstall", "<false/>",
                               "-blankStart.completions", "99",
                               "-blankStart.complexityAsked", "YES",
                               "-AppleLanguages", "(en)",
                               "-AppleLocale", "en_US"]
        app.launch()
        let start = app.buttons["Start Timer"], stop = app.buttons["Cancel Timer"]
        let tip = app.staticTexts["Save this setup"]
        // 새로 깐 기기에서는 '새로 생긴 것' 시트가 시작 버튼을 덮는다. 먼저 닫는다.
        let news = app.buttons["Got it"]
        if news.waitForExistence(timeout: 5) {
            news.tap()
            XCTAssertTrue(news.waitForNonExistence(timeout: 5), "'새로 생긴 것' 이 닫히지 않는다")
        }
        for round in 1...3 {
            XCTAssertTrue(start.waitForExistence(timeout: 10), "\(round)번째 시작 버튼이 없다")
            start.tap()
            XCTAssertTrue(app.buttons["Pause Timer"].waitForExistence(timeout: 5), "\(round)번째 타이머가 돌지 않는다")
            let question = app.alerts.firstMatch
            if question.waitForExistence(timeout: 1.5) { question.buttons.element(boundBy: 0).tap() }
            if round == 3 { XCTAssertFalse(tip.waitForExistence(timeout: 6), "도는 중에 말풍선이 화면을 덮는다") }
            // 버튼은 4초 뒤 물러난다 — 화면을 눌러 꺼낸 뒤 멈춘다.
            for _ in 0..<4 where !start.exists {
                if stop.exists && stop.isHittable { stop.tap() }
                else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap() }
                _ = start.waitForExistence(timeout: 2)
            }
        }
        XCTAssertFalse(tip.waitForExistence(timeout: 3), "멈추자마자 말풍선이 첫 탭을 가로막는다")
    }
}
