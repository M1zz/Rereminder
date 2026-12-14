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
        XCTAssertTrue(startButton.waitForExistence(timeout: 10), "[\(lang)] 첫 화면에 시작 버튼이 없다")
        check("main")

        timeButtonAnyLang.tap(); sleep(1.5)
        check("time-sheet")
        let tabs = app.navigationBars.firstMatch.buttons
        if tabs.count >= 2 { tabs.element(boundBy: 1).tap(); sleep(1); check("intervals") }
        let navButtons = app.navigationBars.firstMatch.buttons
        navButtons.element(boundBy: navButtons.count - 1).tap(); sleep(1)   // 취소

        savedButton.tap(); sleep(1.5)
        check("saved")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap(); sleep(1)

        sessionToggle.tap(); sleep(1.5)
        check("session")
        sessionToggle.tap(); sleep(1.5)

        startButton.tap(); sleep(2)
        check("running")
        for _ in 0..<3 where !startButton.exists {
            let s = app.buttons["stop.fill"]
            if s.exists { s.tap() }
            sleep(1.5)
        }
        XCTAssertTrue(startButton.waitForExistence(timeout: 5), "[\(lang)] 정지한 뒤 시작 버튼이 돌아오지 않는다")

        settingsButton.tap(); sleep(1.5)
        check("settings-1")
        // 알림 설정 줄 = 소리|진동 두 칸(같은 높이의 버튼 한 쌍) 바로 다음 버튼
        let buttons = app.collectionViews.firstMatch.buttons.allElementsBoundByIndex
        var target: XCUIElement?
        if buttons.count > 2 {
            for i in 0..<(buttons.count - 2) where buttons[i].frame.height < 40
                && abs(buttons[i].frame.minY - buttons[i + 1].frame.minY) < 1 {
                target = buttons[i + 2]; break
            }
        }
        if let t = target, t.isHittable {
            t.tap(); sleep(1.5)
            check("alerts-page-1")
            app.swipeUp(); check("alerts-page-2")
            app.swipeUp(); check("alerts-page-3")
            app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        } else {
            XCTFail("[\(lang)] 알림 설정 줄을 자리로 찾지 못했다(시험 쪽 한계)")
        }
        // 요금제 줄 = 목록의 첫 버튼
        let first = app.collectionViews.firstMatch.buttons.element(boundBy: 0)
        if first.isHittable {
            first.tap(); sleep(2)
            check("plan-1")
            app.swipeUp(); check("plan-2")
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists && back.isHittable { back.tap() } else { app.swipeDown(velocity: .fast) }
            sleep(1)
        }
        let list = app.collectionViews.firstMatch
        guard list.waitForExistence(timeout: 3) else {
            shot("l10n-\(lang)-after-plan"); dump("after-plan-\(lang)")
            XCTFail("[\(lang)] 요금제 화면에서 설정으로 돌아오지 못했다"); return
        }
        list.swipeUp(); check("settings-2")
        list.swipeUp(); check("settings-3")
    }
}
