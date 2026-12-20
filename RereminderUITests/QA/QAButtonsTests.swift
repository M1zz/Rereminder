//
//  QAButtonsTests.swift — 설정의 줄을 하나씩 눌러, 반응 없는 것 · 죽는 것 · 막다른 화면을 잡는다 (영어 고정)
//  결제 확정 · 구매 복원 · 바깥으로 나가는 링크는 누르지 않는다.
//

import XCTest

final class QAButtonsTests: QABase {

    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
        stopIfRunning()
        ensureSessionOff()
    }

    private var atSettings: Bool { app.navigationBars["Settings"].exists && app.buttons["Notification Settings"].exists || app.navigationBars["Settings"].exists && app.buttons["More"].exists || app.navigationBars["Settings"].exists }

    private func row(_ key: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR identifier == %@", key, key)).firstMatch
    }

    /// 들어간 화면에서 설정으로 돌아온다. 돌아온 길을 돌려준다(없으면 nil = 막다른 화면).
    private func comeBack(from key: String) -> String? {
        let settingsRow = row(key)
        // 시트는 설정 위에 떠서 뒤의 줄이 계층에는 남는다 — 눌릴 수 있어야 돌아온 것이다
        func back() -> Bool { app.navigationBars["Settings"].exists && settingsRow.exists && settingsRow.isHittable }
        if back() { return "제자리" }
        for label in ["Close", "Done", "Cancel", "xmark", "Not now", "Later", "Skip"] {
            // 첫 안내 다시 보기는 그림 → 해 보기 두 장이라 건너뛰기를 두 번 눌러야 닫힌다
            for _ in 0..<3 {
                let b = app.buttons[label].firstMatch
                guard b.exists && b.isHittable else { break }
                b.tap(); sleep(1.2)
                if back() { return label }
            }
        }
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable { navBack.tap(); sleep(1); if back() { return "뒤로" } }
        app.swipeDown(velocity: .fast); sleep(1)
        if back() { return "쓸어내리기" }
        return nil
    }

    func testSettingsRowsOpenAndComeBack() {
        continueAfterFailure = true
        settingsButton.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let rows = ["Rereminder Pro", "Support the Developer", "Send a Gift", "inviteFriend",
                    "Notification Settings", "Theme", "Timer History", "My Devices",
                    "How to Use This App", "Having a problem?", "Send Feedback", "Siri & Shortcuts",
                    "Backup & Restore", "Where My Data Lives", "More", "Watch the intro again"]
        let list = app.collectionViews.firstMatch
        for key in rows {
            let r = row(key)
            for _ in 0..<6 where !(r.exists && r.isHittable) { list.swipeUp(velocity: .slow); sleep(0.5) }
            if !(r.exists && r.isHittable) {
                for _ in 0..<4 { list.swipeDown() }
                for _ in 0..<6 where !(r.exists && r.isHittable) { list.swipeUp(velocity: .slow); sleep(0.5) }
            }
            guard r.exists && r.isHittable else { XCTFail("설정에 '\(key)' 줄이 없다"); continue }
            r.tap(); sleep(1.5)
            XCTAssertEqual(app.state, .runningForeground, "'\(key)' 를 눌렀더니 앱이 죽었다")
            if app.state != .runningForeground { app.launch(); settle(); settingsButton.tap(); continue }
            let moved = !(app.navigationBars["Settings"].exists && r.isHittable)
            shot("btn-\(key)")
            print("QA-BTN|\(key)|열림=\(moved)|제목=\(app.navigationBars.firstMatch.exists ? app.navigationBars.firstMatch.identifier : "-")|버튼수=\(app.buttons.count)")
            XCTAssertTrue(moved, "'\(key)' 를 눌렀는데 아무 일도 일어나지 않는다")
            let way = comeBack(from: key)
            print("QA-BTN|\(key)|돌아옴=\(way ?? "못 돌아옴")")
            if way == nil {
                shot("btn-stuck-\(key)")
                dump("stuck-\(key)")
                XCTFail("'\(key)' 화면에서 설정으로 돌아갈 길을 찾지 못했다")
                app.terminate(); launch(); settingsButton.tap(); sleep(1)
            }
        }
    }

    /// 알림 설정 · 더 보기 안쪽의 줄도 열리고 돌아온다(스위치는 권한 창을 띄울 수 있어 건드리지 않는다).
    func testSecondLevelRowsOpen() {
        continueAfterFailure = true
        settingsButton.tap()
        for page in ["Notification Settings", "More"] {
            let list = app.collectionViews.firstMatch
            let r = row(page)
            for _ in 0..<6 where !(r.exists && r.isHittable) { list.swipeUp(velocity: .slow); sleep(0.5) }
            guard r.exists else { XCTFail("'\(page)' 줄이 없다"); continue }
            r.tap(); sleep(1.5)
            shot("btn2-\(page)")
            dump("page-\(page)")
            app.swipeUp(); sleep(0.8)
            shot("btn2-\(page)-2")
            dump("page-\(page)-2")
            XCTAssertEqual(app.state, .runningForeground)
            let navBack = app.navigationBars.buttons.element(boundBy: 0)
            navBack.tap(); sleep(1)
            XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 3), "'\(page)' 에서 돌아오지 못한다")
        }
    }
}
