//
//  QAPersistenceTests.swift — 만든 것 · 고친 것 · 지운 것이 앱을 강제로 끄고 다시 켠 뒤에도 그대로인가 (영어 고정)
//

import XCTest

final class QAPersistenceTests: QABase {

    override func setUpWithError() throws {
        try super.setUpWithError()
        launch()
        stopIfRunning()
    }

    private func relaunch() {
        app.terminate()
        launch()
    }

    /// 마지막에 쓰던 설정이 다시 켠 다이얼에 그대로 있다("Dein letztes Setup ist beim nächsten Öffnen wieder da").
    func testLastSetupSurvivesRelaunch() {
        setTotal(minutes: 17)
        sleep(1)
        relaunch()
        XCTAssertEqual(mainSeconds(), 17 * 60, "17분으로 맞추고 껐다 켰는데 다이얼이 그 설정이 아니다")
        setTotal(minutes: 10)
    }

    /// 타이머를 한 번 건 설정은 다시 켠 다이얼에 그대로 있다.
    func testLastUsedSetupSurvivesRelaunch() {
        setTotal(minutes: 16)
        startButton.tap()
        XCTAssertTrue(app.buttons["Pause Timer"].waitForExistence(timeout: 5))
        sleep(2)
        tapRunningButton("Cancel Timer") { self.startButton.exists }
        sleep(1)
        relaunch()
        stopIfRunning()
        XCTAssertEqual(mainSeconds(), 16 * 60, "16분으로 한 번 걸고 껐다 켰는데 다이얼이 그 설정이 아니다")
        setTotal(minutes: 10)
        startButton.tap(); sleep(2)
        tapRunningButton("Cancel Timer") { self.startButton.exists }
    }

    private func templateRow(_ minutes: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".*\(minutes).min.*")).firstMatch
    }

    /// 지금 설정을 저장하면 목록에 생기고, 껐다 켜도 남고, 누르면 다이얼에 올라오고, 지우면 다시 켜도 없다.
    func testTemplateSaveLoadDeleteSurvivesRelaunch() {
        setTotal(minutes: 13)
        savedButton.tap()
        let save = app.buttons["Save the current settings as a template"]
        if save.waitForExistence(timeout: 3) {
            save.tap(); sleep(2)
            if !app.navigationBars["Saved setups"].exists { savedButton.tap() }
        }
        if !templateRow(13).waitForExistence(timeout: 5) { shot("persist-template-missing"); dump("template-list") }
        XCTAssertTrue(templateRow(13).exists, "13분 설정을 저장했는데 목록에 없다")
        shot("persist-template-saved")
        relaunch()
        setTotal(minutes: 10)
        savedButton.tap()
        XCTAssertTrue(templateRow(13).waitForExistence(timeout: 5), "저장한 설정이 껐다 켠 목록에 없다")
        templateRow(13).tap()
        sleep(2)
        if app.navigationBars["Saved setups"].exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap(); sleep(1) }
        stopIfRunning()
        XCTAssertEqual(mainSeconds(), 13 * 60, "저장한 설정을 눌렀는데 다이얼에 올라오지 않는다")

        // 지우기 — 길을 모른다: 왼쪽으로 밀기, 안 되면 길게 누르기
        savedButton.tap()
        XCTAssertTrue(templateRow(13).waitForExistence(timeout: 5))
        templateRow(13).swipeLeft(); sleep(1)
        var delete = app.buttons["Delete"]
        if !delete.exists {
            templateRow(13).press(forDuration: 1.2); sleep(1)
            delete = app.buttons["Delete"]
        }
        shot("persist-template-delete-way")
        if !delete.exists { dump("template-delete-way") }
        XCTAssertTrue(delete.exists, "저장한 설정을 지우는 길을 찾지 못했다(밀기 · 길게 누르기)")
        delete.tap(); sleep(1)
        let confirm = app.buttons["Delete"]
        if confirm.exists && confirm.isHittable { confirm.tap(); sleep(1) }
        XCTAssertFalse(templateRow(13).exists, "지웠는데 목록에 남아 있다")
        relaunch()
        savedButton.tap(); sleep(1.5)
        XCTAssertFalse(templateRow(13).exists, "지운 설정이 껐다 켜니 되살아났다")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        setTotal(minutes: 10)
    }

    /// 구간 이름이 껐다 켠 뒤에도 남는다. 끝나면 지워 원래대로 둔다.
    func testSectionNameSurvivesRelaunch() {
        setTotal(minutes: 10)
        if !sessionToggle.isSelected { sessionToggle.tap(); sleep(1.5) }
        let name = app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); sleep(0.5)
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 24) + "QAKeep")
        endNameEditing()
        sleep(1)
        relaunch()
        if !sessionToggle.isSelected { sessionToggle.tap(); sleep(1.5) }
        let again = app.textFields.firstMatch
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        let kept = again.value as? String
        // 뒷정리: 이름과 대본을 비운다
        again.tap(); sleep(0.5)
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 24))
        endNameEditing()
        let script = app.buttons["Edit script"].exists ? app.buttons["Edit script"] : app.buttons["Script"]
        if script.exists {
            script.firstMatch.tap()
            let editor = app.textViews.firstMatch
            if editor.waitForExistence(timeout: 3) {
                editor.tap()
                app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40))
                app.buttons["Done"].firstMatch.tap(); sleep(1)
            }
        }
        endNameEditing()
        if sessionToggle.isSelected { sessionToggle.tap() }
        XCTAssertEqual(kept, "QAKeep", "구간 이름을 적고 껐다 켰는데 남지 않았다")
    }

    /// 설정에서 고른 알림 방식 · 화면 모드가 껐다 켠 뒤에도 남는다.
    func testSettingsSurviveRelaunch() {
        settingsButton.tap()
        XCTAssertTrue(app.buttons["Vibration"].waitForExistence(timeout: 5))
        app.buttons["Vibration"].tap()
        app.buttons["Dark"].tap()
        sleep(1)
        relaunch()
        settingsButton.tap()
        XCTAssertTrue(app.buttons["Vibration"].waitForExistence(timeout: 5))
        let vib = app.buttons["Vibration"].isSelected
        let dark = app.buttons["Dark"].isSelected
        app.buttons["Sound"].tap()
        app.buttons["System"].tap()
        XCTAssertTrue(vib, "알림 방식을 진동으로 바꾸고 껐다 켰는데 소리로 돌아와 있다")
        XCTAssertTrue(dark, "화면 모드를 다크로 바꾸고 껐다 켰는데 남지 않았다")
    }
}
