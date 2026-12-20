//
//  QACoreTests.swift — 스토어가 약속한 핵심 기능을 첫 화면부터 결과까지 따라간다 (영어 고정)
//

import XCTest

final class QACoreTests: QABase {

    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
        stopIfRunning()
        resetToDefault()
    }

    /// 시간 시트에서 정한 총 시간이 다이얼에 선다.
    func testTotalTimeFromSheetShowsOnDial() {
        setTotal(minutes: 12)
        XCTAssertEqual(mainSeconds(), 12 * 60, "12분으로 정했는데 다이얼의 시간이 다르다")
        setTotal(minutes: 10)
        XCTAssertEqual(mainSeconds(), 10 * 60)
    }

    /// 구간 목록에서 구간을 늘리면 총 시간이 그만큼 늘어 다이얼에 선다.
    func testIntervalsChangeTotal() {
        setTotal(minutes: 10)
        timeButton.tap()
        app.buttons["Intervals"].tap()
        let total = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Total:")).firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 5), "구간 칸에 총 시간이 없다")
        XCTAssertEqual(total.label, "Total: 10:00")
        tapCenter(intervalButton(1, "plus"))   // 1구간 +1분
        XCTAssertEqual(total.label, "Total: 11:00", "구간을 1분 늘렸는데 총 시간이 따라오지 않는다")
        app.buttons["Apply"].firstMatch.tap()
        sleep(1.5)
        XCTAssertEqual(mainSeconds(), 11 * 60, "구간 목록을 적용했는데 다이얼의 시간이 다르다")
        setTotal(minutes: 10)
    }

    /// 링의 빈 자리를 두 번 누르면 알림이 생기고, 그 종을 두 번 누르면 지워진다.
    func testDoubleTapRingAddsAndRemovesAlert() {
        setTotal(minutes: 10)
        let before = alertCount()
        let spot = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))   // 6시 방향 링 위
        spot.doubleTap(); sleep(5.5)   // 지웠을 때 서는 되돌리기 줄(4초)이 지나가길 기다린다
        let mid = alertCount()
        XCTAssertEqual(abs(mid - before), 1, "링을 두 번 눌렀는데 알림 수가 하나 바뀌지 않았다 (\(before) → \(mid))")
        shot("core-alert-toggled")
        spot.doubleTap(); sleep(5.5)
        XCTAssertEqual(alertCount(), before, "같은 자리를 다시 두 번 눌렀는데 알림 수가 돌아오지 않았다")
    }

    /// 시작하면 줄어들고, 일시정지하면 멈추고, 재개하면 다시 줄고, 정지하면 처음으로 돌아온다.
    func testStartPauseResumeStop() {
        setTotal(minutes: 10)
        startButton.tap()
        let pause = app.buttons["Pause Timer"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5), "시작을 눌렀는데 일시정지 버튼이 없다")
        sleep(1)
        let a = mainSeconds() ?? -1
        sleep(3)
        let b = mainSeconds() ?? -1
        XCTAssertTrue(b < a && a <= 600, "시작했는데 시간이 줄지 않는다 (\(a) → \(b))")
        tapRunningButton("Pause Timer") { self.app.buttons["Resume Timer"].exists }
        XCTAssertTrue(app.buttons["Resume Timer"].waitForExistence(timeout: 5), "일시정지를 눌렀는데 재개 버튼으로 바뀌지 않는다")
        sleep(1)
        let c = mainSeconds() ?? -1
        sleep(3)
        XCTAssertEqual(mainSeconds(), c, "일시정지했는데 시간이 계속 준다")
        app.buttons["Resume Timer"].tap()
        sleep(3.5)
        let d = mainSeconds() ?? -1
        XCTAssertTrue(d < c, "재개했는데 시간이 줄지 않는다 (\(c) → \(d))")
        tapRunningButton("Cancel Timer") { self.startButton.exists }
        XCTAssertTrue(startButton.waitForExistence(timeout: 5), "정지했는데 시작 버튼이 돌아오지 않는다")
        sleep(1.5)
        XCTAssertEqual(mainSeconds(), 600, "정지한 뒤 다이얼이 정한 시간으로 돌아오지 않는다")
    }

    /// 30초 타이머(구간 10초 × 3)를 끝까지: 예비 알림 두 번이 지나고, 끝나면 확인 버튼이 뜬다.
    func testShortTimerPreAlertAndFinish() {
        setTotal(minutes: 10)
        timeButton.tap()
        app.buttons["Intervals"].tap()
        let total = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Total:")).firstMatch
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        // − 는 1분씩, 1분 아래로는 10초씩 준다 → 눌리지 않을 때까지 눌러 모든 구간을 0:10 으로
        let n = app.otherElements.matching(NSPredicate(format: "label MATCHES %@", "^Interval [0-9]+$")).count
        XCTAssertTrue(n >= 2, "기본 설정(알림 둘)인데 구간이 \(n)개다")
        for i in 1...max(n, 1) {
            let minus = intervalButton(i, "minus")
            for _ in 0..<70 where minus.isEnabled { tapCenter(minus) }
        }
        let expected = n * 10
        if total.label != "Total: 0:\(expected)" { shot("core-intervals-unexpected"); dump("intervals") }
        XCTAssertEqual(total.label, "Total: 0:\(expected)", "구간 \(n)개를 − 로 끝까지 줄였는데 총 시간이 10초 × \(n) 이 아니다")
        app.buttons["Apply"].firstMatch.tap()
        sleep(1.5)
        XCTAssertEqual(mainSeconds(), expected, "구간 10초 × \(n) 을 적용했는데 다이얼이 그 시간이 아니다")
        shot("core-30s-ready")
        startButton.tap()
        XCTAssertTrue(app.buttons["Pause Timer"].waitForExistence(timeout: 5))
        answerDeviceQuestion()
        sleep(7.0)
        shot("core-prealert-moment")
        dump("prealert")
        let done = app.buttons["Dismiss timer alert"]
        XCTAssertTrue(done.waitForExistence(timeout: 40), "타이머가 끝났는데 확인 버튼이 뜨지 않는다")
        shot("core-finished")
        done.tap()
        sleep(1.5)
        dump("after-dismiss")
        stopIfRunning()
        XCTAssertTrue(startButton.waitForExistence(timeout: 5), "끝난 뒤 처음 화면으로 돌아오지 못한다")
        setTotal(minutes: 10)
    }

    /// 세션 모드: 구간 이름과 대본을 적으면, 도는 동안 그 구간 차례에 대본이 화면에 보인다.
    func testSessionModeShowsScriptWhileRunning() {
        setTotal(minutes: 10)
        if !sessionToggle.isSelected { sessionToggle.tap(); sleep(1.5) }
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5), "세션 모드를 켰는데 구간 이름 칸이 없다")
        name.tap(); sleep(0.5)
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 24) + "QAIntro")
        sleep(0.5)
        endNameEditing()
        if !app.buttons["Start Session"].waitForExistence(timeout: 3) { shot("core-session-no-dial-after-name"); dump("no-dial") }
        XCTAssertTrue(app.buttons["Start Session"].exists, "구간 이름을 마쳤는데 원(시작 버튼)이 돌아오지 않는다")
        let scriptButton = app.buttons.matching(NSPredicate(format: "label IN %@", ["Add script", "Script"])).firstMatch
        XCTAssertTrue(scriptButton.waitForExistence(timeout: 5), "대본 적는 버튼이 없다")
        scriptButton.tap()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "대본 시트가 열리지 않는다")
        editor.tap()
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40) + "QA says hello")
        shot("core-script-sheet")
        app.buttons["Done"].firstMatch.tap()
        sleep(1)
        endNameEditing()
        if !app.buttons["Start Session"].waitForExistence(timeout: 3) { shot("core-session-no-start"); dump("no-start") }
        app.buttons["Start Session"].tap()
        XCTAssertTrue(app.buttons["Pause Timer"].waitForExistence(timeout: 5), "세션을 시작했는데 돌지 않는다")
        sleep(1.5)
        shot("core-session-running")
        // 대본은 읽는 글 칸이라 화면 계층에서 이름이 아니라 값으로 나온다 — 둘 다 본다
        let script = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "QA says hello", "QA says hello")).firstMatch
        let shown = script.exists && script.frame.height > 0 && script.frame.minY < app.frame.height
        if !shown { dump("session-running") }
        tapRunningButton("Cancel Timer") { self.app.buttons["Start Session"].exists }
        sleep(1)
        clearSessionTexts()   // 뒷정리: 다음 시험에 이름 · 대본을 남기지 않는다
        if sessionToggle.isSelected { sessionToggle.tap() }
        XCTAssertTrue(shown, "세션이 도는 동안 1구간 대본이 화면에 보이지 않는다")
    }
}
