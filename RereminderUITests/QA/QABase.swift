//
//  QABase.swift — QA 시험의 공통 도구 (앱 소스를 보지 않고 화면만으로 쓴 것)
//
//  평소 실행으로 연다(스크린샷 장면은 저장소를 메모리로만 열어 저장 시험이 되지 않는다).
//  첫 실행 그림은 건너뛰고, 모든 기능이 보이는 단계로 연다.
//

import XCTest

class QABase: XCTestCase {

    var app: XCUIApplication!
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func launch(lang: String = "en", locale: String = "en_US") {
        app.launchArguments = ["-hasSeenOnboarding", "YES",
                               "-blankStart.completions", "9",
                               "-blankStart.complexityAsked", "YES",
                               "-AppleLanguages", "(\(lang))",
                               "-AppleLocale", locale]
        app.launch()
        settle()
    }

    /// 앱을 열 때 끼어드는 것(알림 권한 · 새로운 기능 · Siri 팁 · 제안 알림창)을 치운다. 언어와 무관하게 자리로 찾는다.
    func settle() {
        let allow = springboard.alerts.buttons.element(boundBy: 1)
        if allow.waitForExistence(timeout: 1.5) { allow.tap() }
        for _ in 0..<4 {
            Thread.sleep(forTimeInterval: 0.6)
            if app.alerts.firstMatch.exists {
                let buttons = app.alerts.firstMatch.buttons
                buttons.element(boundBy: buttons.count - 1).tap()   // 마지막 버튼 = 나중에 · 아니요
                continue
            }
            let tipClose = app.buttons["xmark"]
            if tipClose.exists && tipClose.isHittable { tipClose.tap(); continue }
            // 새로운 기능 시트: 시트 손잡이가 있고 아래 막대가 가려져 있으면 쓸어내려 닫는다
            if !startButton.isHittable, app.buttons["Sheet Grabber"].exists || app.sheets.firstMatch.exists {
                app.swipeDown(velocity: .fast); continue
            }
            if startButton.exists { break }
        }
        closeTip()
    }

    /// 안내 말풍선(팁)은 화면이 뜨고 조금 뒤에 나온다. 떠 있으면 다음 탭 하나가 말풍선을 닫는 데 쓰이므로 먼저 닫는다.
    func closeTip() {
        let tip = app.buttons["xmark.circle.fill"]
        guard tip.waitForExistence(timeout: 3) else { return }
        tip.tap(); sleep(0.8)
        // 말풍선이 화면 아래로 밀려 ✕ 가 눌리지 않을 때가 있다 — 그러면 빈 곳을 눌러 닫는다
        for _ in 0..<2 where tip.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap(); sleep(0.8)
        }
    }

    /// 타이머가 돌기 시작할 때 뜨는 기기 질문(워치 · 맥 있으세요?)에 첫 버튼(없어요)으로 답한다. 언어와 무관.
    func answerDeviceQuestion() {
        let alert = app.alerts.firstMatch
        if alert.waitForExistence(timeout: 1.5) { alert.buttons.element(boundBy: 0).tap(); sleep(0.8) }
    }

    // MARK: 화면 요소 (언어와 무관한 것은 식별자로)

    var startButton: XCUIElement { app.buttons["play.fill"] }
    var sessionToggle: XCUIElement { app.buttons["scroll"] }
    var savedButton: XCUIElement { app.buttons["bookmark"] }
    var settingsButton: XCUIElement { app.buttons.containing(.image, identifier: "gearshape").firstMatch }
    /// 원 가운데 시간(누르면 시간 시트). 영어에서는 "Timer, Ready".
    var timeButton: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Timer,")).firstMatch
    }
    /// 원 가운데의 큰 숫자 "09:58" → 초
    func mainSeconds() -> Int? {
        let t = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{2,3}:[0-9]{2}$")).firstMatch
        guard t.exists else { return nil }
        let p = t.label.split(separator: ":").compactMap { Int($0) }
        return p.count == 2 ? p[0] * 60 + p[1] : nil
    }
    var alertLine: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Alerts you")).firstMatch
    }
    func alertCount() -> Int {
        guard alertLine.exists else { return 0 }
        return alertLine.label.components(separatedBy: ",").count
    }
    /// 시스템이 쓰는 시간 표기에는 줄바꿈 없는 공백이 섞인다 — 보통 공백으로 바꿔 견준다.
    func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{00a0}", with: " ").replacingOccurrences(of: "\u{202f}", with: " ")
    }
    /// 언어와 무관하게: 큰 숫자(mm:ss)를 품은 버튼 = 원 가운데 시간
    var timeButtonAnyLang: XCUIElement {
        app.buttons.containing(NSPredicate(format: "label MATCHES %@", "^[0-9]{2,3}:[0-9]{2}$")).firstMatch
    }
    /// 구간 이름을 고치는 동안 카드에 서는 ✓ 를 눌러 마친다.
    func endNameEditing() {
        let check = app.buttons["checkmark.circle.fill"]
        if check.exists && check.isHittable { check.tap(); sleep(1) }
    }
    /// 도는 타이머를 멈춘다/일시정지한다: 물러난 버튼은 첫 탭이 꺼내기만 하므로 될 때까지 누른다.
    func tapRunningButton(_ label: String, until done: () -> Bool) {
        for _ in 0..<4 {
            let b = app.buttons[label]
            if b.exists { b.tap() }
            let end = Date().addingTimeInterval(2)
            while Date() < end { if done() { return }; Thread.sleep(forTimeInterval: 0.2) }
        }
    }

    /// 시간 시트로 총 시간을 정한다(영어).
    func setTotal(minutes: Int, seconds: Int = 0) {
        timeButton.tap()
        let wheels = app.pickerWheels
        XCTAssertTrue(wheels.element(boundBy: 0).waitForExistence(timeout: 5), "시간 시트가 열리지 않는다")
        wheels.element(boundBy: 0).adjust(toPickerWheelValue: "\(minutes)")
        wheels.element(boundBy: 1).adjust(toPickerWheelValue: "\(seconds)")
        app.buttons["Apply"].firstMatch.tap()
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1.5)
    }

    /// 도는 동안 4초 뒤 물러난 버튼을 다시 꺼낸다(물러나면 버튼이 작아진다).
    func revealControls() {
        let stop = app.buttons["Cancel Timer"]
        if stop.exists && stop.frame.width < 55 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
            Thread.sleep(forTimeInterval: 1.0)
        }
    }

    func stopIfRunning() {
        let done = app.buttons["Dismiss timer alert"]
        if done.exists { done.tap(); Thread.sleep(forTimeInterval: 1) }
        revealControls()
        let stop = app.buttons["Cancel Timer"]
        if stop.exists { stop.tap() }
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func dump(_ tag: String) {
        print("QA-DUMP-BEGIN \(tag)\n\(app.debugDescription)\nQA-DUMP-END")
    }

    func sleep(_ s: TimeInterval) { Thread.sleep(forTimeInterval: s) }

    // MARK: 격리 — 앞 시험(또는 지난 실행)이 남긴 상태에 기대지 않는다

    /// 세션 모드가 켜진 채로 남아 있으면 끈다(언어와 무관).
    func ensureSessionOff() {
        guard sessionToggle.waitForExistence(timeout: 5) else { return }
        if sessionToggle.isSelected { sessionToggle.tap(); sleep(1.5) }
    }

    private var savedBar: XCUIElement { app.navigationBars["Saved setups"] }

    /// 저장한 설정 시트를 열고 끝까지 편다(영어).
    func openSaved() {
        if !savedBar.exists { savedButton.tap() }
        XCTAssertTrue(savedBar.waitForExistence(timeout: 5), "저장한 설정 시트가 열리지 않는다")
        let grabber = app.buttons["Sheet Grabber"]
        if grabber.exists, (grabber.value as? String) != "Expanded" {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.3, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)))
            sleep(1)
        }
    }

    func scrollSaved() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.40)))
        sleep(0.8)
    }

    func closeSaved() {
        for _ in 0..<3 where savedBar.exists {
            savedBar.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.99)))
            sleep(1.2)
        }
    }

    /// 목록은 화면에 보이는 줄만 만든다 — 아래로 넘기며 찾는다. 찾으면 눌릴 수 있는 자리에 있다.
    func findInSaved(_ element: XCUIElement, swipes: Int = 8) -> Bool {
        openSaved()
        for _ in 0..<swipes {
            if element.exists && element.isHittable { return true }
            scrollSaved()
        }
        return element.exists && element.isHittable
    }

    /// 다이얼을 처음 설정(10분, 3분 · 1분 전)으로 돌린다(영어). 저장한 설정 시트 맨 아래의 초기화 줄을 쓴다.
    func resetToDefault() {
        ensureSessionOff()
        if mainSeconds() == 600, alertLine.exists, plain(alertLine.label) == "Alerts you 3 min, 1 min before the end" { return }
        let reset = app.buttons["Reset the timer to the default setup"]
        if findInSaved(reset) { reset.tap(); sleep(1) }
        closeSaved()
    }

    /// 세션 모드에서 시험이 적은 1구간 이름 · 대본을 비운다(영어, 세션 모드가 켜진 채로 부른다).
    func clearSessionTexts() {
        let name = app.textFields.firstMatch
        guard name.waitForExistence(timeout: 3) else { return }
        name.tap(); sleep(0.5)
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 24))
        endNameEditing()
        let script = app.buttons["Script"].firstMatch
        if script.exists {
            script.tap()
            let editor = app.textViews.firstMatch
            if editor.waitForExistence(timeout: 3) {
                editor.tap()
                app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40))
                app.buttons["Done"].firstMatch.tap(); sleep(1)
            }
        }
        endNameEditing()
    }

    /// 구간 칸의 N번째 구간 − / + (같은 식별자의 버튼이 반복 횟수 줄에도 있어 구간 안에서 찾고, 자리로 누른다).
    func intervalButton(_ n: Int, _ id: String) -> XCUIElement {
        app.otherElements["Interval \(n)"].buttons[id]
    }
    func tapCenter(_ e: XCUIElement) {
        e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        sleep(0.4)
    }
}
