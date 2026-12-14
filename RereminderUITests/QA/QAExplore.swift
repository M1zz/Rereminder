//
//  QAExplore.swift — QA 세션의 화면 탐색 도구
//
//  앱 소스를 보지 않고 화면 구조를 배우려고, 환경 변수 `QA_SCRIPT` 의 명령을 차례로 실행한다.
//  평소(변수가 없을 때)에는 건너뛴다. 명령은 `;;` 로 나눈다.
//    launch:인자|인자…  tap:라벨  tapid:식별자  tapn:라벨#번호  dtap:라벨  txy:x,y(0~1)  dxy:x,y
//    type:글  dump  shot:이름  wait:초  up  down  term  sb:스프링보드 버튼  drag:x1,y1,x2,y2  home  act
//

import XCTest

final class QAExplore: XCTestCase {

    func testScript() throws {
        let script = ProcessInfo.processInfo.environment["QA_SCRIPT"] ?? ""
        try XCTSkipIf(script.isEmpty, "탐색할 때만")
        continueAfterFailure = true
        let app = XCUIApplication()
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func find(_ label: String) -> XCUIElement {
            var name = label; var idx = 0
            if let r = label.range(of: "#", options: .backwards), let n = Int(label[r.upperBound...]) {
                name = String(label[..<r.lowerBound]); idx = n
            }
            let q = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@ OR identifier == %@", name, name))
            return q.element(boundBy: idx)
        }
        for raw in script.components(separatedBy: ";;") {
            let cmd = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cmd.isEmpty else { continue }
            let parts = cmd.split(separator: ":", maxSplits: 1).map(String.init)
            let op = parts[0]; let arg = parts.count > 1 ? parts[1] : ""
            print("QA>> \(cmd)")
            switch op {
            case "launch":
                app.launchArguments = arg.isEmpty ? [] : arg.components(separatedBy: "|")
                app.launch()
            case "act": app.activate()
            case "term": app.terminate()
            case "home": XCUIDevice.shared.press(.home)
            case "tap", "dtap":
                let e = find(arg)
                if e.waitForExistence(timeout: 5) {
                    if op == "tap" { e.tap() } else { e.doubleTap() }
                } else { print("QA!! 없음: \(arg)") }
            case "ctap":
                let e = find(arg)
                if e.waitForExistence(timeout: 5) { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
                else { print("QA!! 없음: \(arg)") }
            case "press":
                let e = find(arg)
                if e.waitForExistence(timeout: 5) { e.press(forDuration: 1.2) } else { print("QA!! 없음: \(arg)") }
            case "sb":
                let b = sb.buttons[arg]
                if b.waitForExistence(timeout: 4) { b.tap() } else { print("QA!! 스프링보드에 없음: \(arg)") }
            case "txy", "dxy":
                let n = arg.split(separator: ",").compactMap { Double($0) }
                let c = app.coordinate(withNormalizedOffset: CGVector(dx: n[0], dy: n[1]))
                if op == "txy" { c.tap() } else { c.doubleTap() }
            case "drag":
                let n = arg.split(separator: ",").compactMap { Double($0) }
                let a = app.coordinate(withNormalizedOffset: CGVector(dx: n[0], dy: n[1]))
                let b = app.coordinate(withNormalizedOffset: CGVector(dx: n[2], dy: n[3]))
                a.press(forDuration: 0.3, thenDragTo: b)
            case "type": app.typeText(arg)
            case "tf":
                let f = app.textFields.element(boundBy: Int(arg) ?? 0)
                if f.waitForExistence(timeout: 5) { f.tap() } else { print("QA!! 글 칸 없음: \(arg)") }
            case "clear": app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: Int(arg) ?? 20))
            case "up": app.swipeUp()
            case "down": app.swipeDown()
            case "wait": Thread.sleep(forTimeInterval: Double(arg) ?? 1)
            case "shot":
                let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                a.name = arg; a.lifetime = .keepAlways; add(a)
            case "dump":
                print("QA-DUMP-BEGIN\n\(app.debugDescription)\nQA-DUMP-END")
            case "sbdump":
                print("QA-DUMP-BEGIN\n\(sb.debugDescription)\nQA-DUMP-END")
            default: print("QA!! 모르는 명령: \(cmd)")
            }
        }
    }
}
