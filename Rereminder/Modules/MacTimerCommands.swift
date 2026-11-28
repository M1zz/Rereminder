//
//  MacTimerCommands.swift
//  Rereminder
//
//  맥 메뉴 막대의 **타이머** 메뉴 — 키보드로 거는 길을 한 곳에 모은다.
//  제보(2026-11-28, 맥): "비주얼 타이머로 쓰기 좋은데, 작동시키는 단축키가 조금만 더 편했으면."
//
//  ⌃⌥⌘Space  시작 · 일시정지 · 재개 — 다른 앱을 쓰는 중에도 된다(전역, `RRMenuBarController`)
//            ⚠️ ⌃⌥Space 로 되돌리지 말 것 — macOS 의 '다음 입력 소스 선택'이라 한영 전환과 겹친다.
//  ⌘.        정지
//  ⌘↑ / ⌘↓   쉬는 중 다이얼 1분 늘리기 · 줄이기
//  ⌘1…⌘6    저장한 설정 바로 걸기(메뉴 막대와 같은 순서) · ⌥⌘P 포모도로
//  ⌥⌘T       항상 위에(창을 다른 앱 위에 띄워 두기)
//
//  ⚠️ 거는 길은 전부 메뉴 막대 버튼과 같다(`MenuBarManager`). 판정을 여기 따로 두지 말 것.
//  창 안의 스페이스(시작 버튼의 `keyboardShortcut`)는 그대로 있다.
//

#if targetEnvironment(macCatalyst)
import SwiftUI

struct MacTimerCommands: Commands {
    @ObservedObject private var bar = MenuBarManager.shared

    private var isIdle: Bool { bar.lastState == .idle || bar.lastState == .finished }

    var body: some Commands {
        CommandMenu(String(localized: "Timer")) {
            Button(String(localized: "Start or Pause")) { bar.toggle() }
                .keyboardShortcut(.space, modifiers: [.control, .option, .command])

            Button(String(localized: "Stop")) { bar.stop() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(isIdle)

            Divider()

            Button(String(localized: "Add 1 Minute")) { nudge(+1) }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(!isIdle)
            Button(String(localized: "Remove 1 Minute")) { nudge(-1) }
                .keyboardShortcut(.downArrow, modifiers: .command)
                .disabled(!isIdle)

            Divider()

            // 도는 타이머는 덮지 않는다(메뉴 막대·위젯과 같은 규칙).
            ForEach(Array(bar.quickItems.prefix(6).enumerated()), id: \.element.id) { index, item in
                Button(item.name) { bar.start(item.id) }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                    .disabled(!isIdle)
            }
            Button(String(localized: "Pomodoro")) { bar.start(Pomodoro.menuID) }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(!isIdle)

            Divider()

            Toggle(String(localized: "Keep on Top"), isOn: $bar.keepsOnTop)
                .keyboardShortcut("t", modifiers: [.command, .option])
        }
    }

    private func nudge(_ minutes: Int) {
        NotificationCenter.default.post(name: .nudgeDialRequested, object: nil, userInfo: ["minutes": minutes])
    }
}
#endif
