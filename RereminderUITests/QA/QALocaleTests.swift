//
//  QALocaleTests.swift — 언어마다 주요 화면을 돌며 번역 안 된 글 · 키 그대로 · 죽는 화면을 잡는다
//  문구가 아니라 식별자 · 자리로 찾는다.
//

import XCTest

final class QALocaleTests: QABase {

    func testKorean() { run(lang: "ko", locale: "ko_KR") }
    func testEnglishUS() { run(lang: "en-US", locale: "en_US") }

    private var lang = ""
    private let allow = ["Rereminder", "Pro", "Plus", "Siri", "Apple", "Watch", "Mac", "iPhone", "iPad", "iCloud",
                         "App", "Store", "HomeKit", "Live", "Activity", "AlarmKit", "QR", "OK", "Instagram", "DM", "Pomodoro"]

    private func labels() -> [String] {
        let text = app.debugDescription
        var out: [String] = []
        let re = try! NSRegularExpression(pattern: "(?:label|placeholderValue): '(.*?)'(?:,|$)", options: [.anchorsMatchLines])
        for line in text.components(separatedBy: "\n") {
            if line.contains(" Key,") || line.contains("Keyboard") { continue }
            let ns = line as NSString
            for m in re.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                out.append(ns.substring(with: m.range(at: 1)))
            }
            if let r = line.range(of: "value: ") { out.append(String(line[r.upperBound...])) }
        }
        return Array(Set(out))
    }

    private func check(_ screen: String) {
        sleep(0.8)
        XCTAssertEqual(app.state, .runningForeground, "[\(lang)] \(screen): 앱이 죽었다")
        shot("l10n-\(lang)-\(screen)")
        for l in labels() {
            let hasHangul = l.range(of: "[가-힣]", options: .regularExpression) != nil
            let keyLike = l.range(of: "^[a-z][a-zA-Z0-9]*([._][a-zA-Z0-9]+)+$", options: .regularExpression) != nil
            if keyLike && !l.hasSuffix(".fill") && !l.contains("chevron") {
                print("QA-L10N|KEY|\(lang)|\(screen)|\(l)")
            }
            if lang.hasPrefix("en") {
                if hasHangul { print("QA-L10N|HANGUL|\(lang)|\(screen)|\(l)") }
            } else if !hasHangul {
                var stripped = l
                for w in allow { stripped = stripped.replacingOccurrences(of: w, with: "") }
                if stripped.range(of: "[A-Za-z]{3,}", options: .regularExpression) != nil {
                    print("QA-L10N|LATIN|\(lang)|\(screen)|\(l)")
                }
            }
        }
    }

    private func run(lang: String, locale: String) {
        continueAfterFailure = true
        self.lang = lang
        launch(lang: lang, locale: locale)
        let stop = app.buttons["stop.fill"]
        if stop.exists { stop.tap(); sleep(1) }
        ensureSessionOff()   // 앞 시험이 세션 모드를 켜 둔 채로 끝났어도 같은 화면에서 시작한다
        XCTAssertTrue(startButton.waitForExistence(timeout: 10), "[\(lang)] 첫 화면에 시작 버튼이 없다")
        check("main")

        timeButtonAnyLang.tap(); sleep(1.5)
        check("time-sheet")
        // 시트 머리의 두 칸 고르기(총 시간 | 구간 목록)에서 둘째 칸
        let second = app.segmentedControls.firstMatch.buttons.element(boundBy: 1)
        if second.waitForExistence(timeout: 3) {
            second.tap(); sleep(1.2)
            if !second.isSelected { second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(1.2) }
            XCTAssertTrue(second.isSelected, "[\(lang)] 시간 시트의 둘째 칸(구간 목록)이 골라지지 않는다")
            check("intervals")
        } else {
            XCTFail("[\(lang)] 시간 시트가 열리지 않았다")
        }
        let navButtons = app.navigationBars.firstMatch.buttons
        if navButtons.count > 0 { navButtons.element(boundBy: navButtons.count - 1).tap() }   // 취소
        sleep(2)

        // 첫 화면에는 내비게이션 막대가 없고 저장한 설정 시트에는 있다(시트 손잡이 이름은 언어마다 달라 쓰지 않는다)
        let savedBar = app.navigationBars.firstMatch
        if !savedBar.exists { savedButton.tap() }
        XCTAssertTrue(savedBar.waitForExistence(timeout: 5), "[\(lang)] 저장한 설정 시트가 열리지 않는다")
        check("saved")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap(); sleep(1.5)
        if savedBar.exists { app.swipeDown(velocity: .fast); sleep(1) }

        sessionToggle.tap(); sleep(1.5)
        check("session")
        sessionToggle.tap(); sleep(1.5)

        startButton.tap(); sleep(2)
        check("running")
        answerDeviceQuestion()
        // 도는 동안 버튼은 4초 뒤 물러나고, 물러난 동안에는 정지 버튼의 식별자가 없다 — 화면을 눌러 꺼낸 뒤 누른다
        for _ in 0..<5 where !startButton.exists {
            let s = app.buttons["stop.fill"]
            if s.waitForExistence(timeout: 1.5), s.isHittable { s.tap() }
            else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap() }
            sleep(1.2)
        }
        XCTAssertTrue(startButton.waitForExistence(timeout: 5), "[\(lang)] 정지한 뒤 시작 버튼이 돌아오지 않는다")

        settingsButton.tap(); sleep(1.5)
        check("settings-1")
        // 설정 첫 화면의 표식(언어와 무관): 친구에게 소개하기 줄
        let marker = app.buttons["inviteFriend"]
        XCTAssertTrue(marker.waitForExistence(timeout: 5), "[\(lang)] 설정 화면이 열리지 않는다")
        func backToSettings() {
            for _ in 0..<3 where !(marker.exists && marker.isHittable) {
                let back = app.navigationBars.buttons["BackButton"]
                if back.exists && back.isHittable { back.tap() } else { app.swipeDown(velocity: .fast) }
                sleep(1)
            }
        }
        let list = app.collectionViews.firstMatch
        // 알림 설정 줄 = 첫 번째 두 칸 고르기(소리|진동) 바로 아래의 넓은 줄
        let seg = app.segmentedControls.firstMatch
        var target: XCUIElement?
        if seg.exists {
            let floor = seg.frame.maxY
            for b in list.buttons.allElementsBoundByIndex where b.frame.width > 300 && b.frame.minY >= floor - 1 {
                if target == nil || b.frame.minY < target!.frame.minY { target = b }
            }
        }
        if let t = target, t.isHittable {
            t.tap(); sleep(1.5)
            if marker.exists && marker.isHittable {
                shot("l10n-\(lang)-alerts-row-no-move")
                XCTFail("[\(lang)] 알림 설정 줄을 눌렀는데 화면이 넘어가지 않는다")
            } else {
                check("alerts-page-1")
                app.swipeUp(); check("alerts-page-2")
                app.swipeUp(); check("alerts-page-3")
                backToSettings()
            }
        } else {
            XCTFail("[\(lang)] 알림 설정 줄을 자리로 찾지 못했다(시험 쪽 한계)")
        }
        // 요금제 줄 = 목록의 첫 버튼
        let first = list.buttons.element(boundBy: 0)
        if first.exists && first.isHittable {
            first.tap(); sleep(2)
            check("plan-1")
            app.swipeUp(); check("plan-2")
            backToSettings()
        }
        if !(marker.exists && marker.isHittable) {
            shot("l10n-\(lang)-after-plan"); dump("after-plan-\(lang)")
            XCTFail("[\(lang)] 요금제 화면에서 설정으로 돌아오지 못했다"); return
        }
        list.swipeUp(); check("settings-2")
        list.swipeUp(); check("settings-3")
        // 맨 아래 쪽의 '더 보기'(마지막에서 가까운 넓은 줄)는 문구 없이 가릴 수 없어 여기서 멈춘다
    }
}
