//
//  MenuBarController.swift
//  RereminderMenuBar
//
//  Mac Catalyst 앱이 런타임에 로드하는 AppKit 번들 — 메뉴바 타이머 표시
//
//  통신 규약 (같은 프로세스):
//  - 앱 → 번들: perform(Selector) 호출 ("show", "hide", "update:", "setSetups:")
//  - 앱 → 번들: "setFloating:" (NSNumber) — 앱 창을 다른 앱 위에
//  - 번들 → 앱: NotificationCenter post ("RRMenuBarPauseTapped", "RRMenuBarStopTapped",
//              "RRMenuBarStartTapped" userInfo ["id"], "RRMenuBarOpenTapped", "RRMenuBarHotKey")
//  - 문구는 앱 메인 번들의 String Catalog를 그대로 사용 (Bundle.main)
//

import AppKit
import Carbon.HIToolbox

@objc(RRMenuBarController)
public final class RRMenuBarController: NSObject {

    private var statusItem: NSStatusItem?
    private let menu = NSMenu()

    /// 현재 상태 ("running" | "paused" | "idle") — 메뉴를 열 때 무엇을 낼지
    private var currentState = "idle"

    // MARK: - App → Bundle API

    @objc public func show() {
        DispatchQueue.main.async {
            self.makeStatusItemIfNeeded()
            self.registerHotKeyIfNeeded()
        }
    }

    /// 앱 창을 다른 앱 위에 띄운다(true) / 되돌린다(false).
    /// 창이 막 열리는 참이면 아직 `NSApp.windows` 에 없어서, 조금 뒤에 한 번 더 건다.
    @objc public func setFloating(_ value: NSNumber) {
        let level: NSWindow.Level = value.boolValue ? .floating : .normal
        let apply = {
            for window in NSApp.windows where window.canBecomeMain {
                window.level = level
                // 다른 스페이스·전체 화면 앱 위에서도 따라온다.
                if value.boolValue {
                    window.collectionBehavior.insert([.canJoinAllSpaces, .fullScreenAuxiliary])
                } else {
                    window.collectionBehavior.remove([.canJoinAllSpaces, .fullScreenAuxiliary])
                }
            }
        }
        DispatchQueue.main.async(execute: apply)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: apply)
    }

    // MARK: - 전역 단축키 ⌃⌥⌘Space (⌃⌥Space 는 macOS 입력 소스 전환이라 쓰지 않는다)

    /// 다른 앱을 쓰는 중에도 시작·일시정지를 누를 수 있게. Carbon 단축키는 손쉬운 사용 권한이 필요 없다.
    /// 다른 앱이 이미 같은 조합을 쓰면 등록이 실패할 뿐이고, 앱이 앞에 있을 때는 앱 메뉴의 같은 단축키가 받는다.
    private var hotKeyRef: EventHotKeyRef?

    private func registerHotKeyIfNeeded() {
        guard hotKeyRef == nil else { return }
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            NotificationCenter.default.post(name: Notification.Name("RRMenuBarHotKey"), object: nil)
            return noErr
        }, 1, &pressed, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x5252_484B), id: 1) // "RRHK"
        RegisterEventHotKey(UInt32(kVK_Space), UInt32(controlKey | optionKey | cmdKey), id,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    @objc public func hide() {
        DispatchQueue.main.async {
            if let item = self.statusItem {
                NSStatusBar.system.removeStatusItem(item)
                self.statusItem = nil
            }
        }
    }

    /// info: ["text": "12:34", "state": "running"|"paused"|"idle", "endDate": 끝나는 시각(1970 기준 초)]
    ///
    /// 도는 동안은 끝나는 시각으로 **스스로 센다** — 창을 닫으면 앱의 화면이 사라져 초마다 알려 줄 쪽이 없다.
    /// 끝난 뒤에는 앱의 오버타임처럼 "+00:12" 로 넘어간다.
    @objc public func update(_ info: [String: Any]) {
        DispatchQueue.main.async {
            let state = info["state"] as? String ?? "idle"
            self.currentState = state
            self.ticker?.invalidate()
            self.ticker = nil

            switch state {
            case "running":
                // 끝나는 시각이 무한대·NaN 이면 `renderRunning` 의 `Int(...)` 가 초마다 앱을 죽인다 — 받지 않는다.
                guard let end = info["endDate"] as? TimeInterval, end.isFinite else { return }
                self.endDate = Date(timeIntervalSince1970: end)
                self.renderRunning()
                let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.renderRunning() }
                RunLoop.main.add(ticker, forMode: .common)
                self.ticker = ticker
            case "paused":
                self.statusItem?.button?.title = " ⏸ \(info["text"] as? String ?? "")"
            default:
                self.statusItem?.button?.title = ""
            }
        }
    }

    private var endDate = Date()
    private var ticker: Timer?

    private func renderRunning() {
        let total = Int(endDate.timeIntervalSinceNow.rounded())
        let sign = total < 0 ? "+" : ""
        let value = abs(total)
        statusItem?.button?.title = " " + sign + String(format: "%02d:%02d", value / 60, value % 60)
    }

    /// 메뉴에서 바로 거는 설정. info: ["id", "title", "subtitle"] — 앱이 순서·문구까지 정해 넘긴다.
    private var setups: [[String: String]] = []

    @objc public func setSetups(_ list: NSArray) {
        let parsed = list.compactMap { $0 as? [String: String] }
        DispatchQueue.main.async { self.setups = parsed }
    }

    // MARK: - Status Item

    private func makeStatusItemIfNeeded() {
        guard statusItem == nil else { return }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "timer",
            accessibilityDescription: "Rereminder"
        )
        item.button?.imagePosition = .imageLeading
        item.button?.font = NSFont.monospacedDigitSystemFont(
            ofSize: NSFont.systemFontSize, weight: .medium
        )

        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    /// 메뉴는 열 때마다 지금 상태로 다시 짠다.
    /// 쉬는 동안: 저장한 설정 → 포모도로 → 열기 → 종료. 도는 동안: 일시정지·정지 → 열기 → 종료.
    /// ⚠️ 도는 중에는 거는 항목을 내지 않는다 — 앱도 도는 타이머를 덮지 않는다(위젯·제어센터와 같은 규칙).
    private func rebuildMenu() {
        menu.removeAllItems()

        if currentState == "idle" {
            for setup in setups {
                let start = NSMenuItem(
                    title: setup["title"] ?? "",
                    action: #selector(startTapped(_:)), keyEquivalent: ""
                )
                start.target = self
                start.representedObject = setup["id"]
                if let subtitle = setup["subtitle"], !subtitle.isEmpty { start.subtitle = subtitle }
                start.image = NSImage(systemSymbolName: setup["symbol"] ?? "play.fill",
                                      accessibilityDescription: nil)
                menu.addItem(start)
            }
            if !setups.isEmpty { menu.addItem(.separator()) }
        } else {
            let pause = NSMenuItem(
                title: localized(currentState == "paused" ? "Resume" : "Pause"),
                action: #selector(pauseTapped), keyEquivalent: ""
            )
            pause.target = self
            menu.addItem(pause)

            let stop = NSMenuItem(
                title: localized("Stop"),
                action: #selector(stopTapped), keyEquivalent: ""
            )
            stop.target = self
            menu.addItem(stop)

            menu.addItem(.separator())
        }

        let open = NSMenuItem(
            title: localized("Open Rereminder"),
            action: #selector(openTapped), keyEquivalent: ""
        )
        open.target = self
        menu.addItem(open)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: localized("Quit Rereminder"),
            action: #selector(quitTapped), keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)
    }

    // MARK: - Bundle → App (NotificationCenter)

    @objc private func pauseTapped() {
        NotificationCenter.default.post(name: Notification.Name("RRMenuBarPauseTapped"), object: nil)
    }

    @objc private func stopTapped() {
        NotificationCenter.default.post(name: Notification.Name("RRMenuBarStopTapped"), object: nil)
    }

    @objc private func startTapped(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        NotificationCenter.default.post(
            name: Notification.Name("RRMenuBarStartTapped"), object: nil, userInfo: ["id": id]
        )
    }

    /// 창이 닫혀 있으면 다시 여는 것은 앱(UIKit 장면)만 할 수 있다 — 앱에 맡긴다.
    @objc private func openTapped() {
        NotificationCenter.default.post(name: Notification.Name("RRMenuBarOpenTapped"), object: nil)
    }

    /// 앱 창을 앞으로 — 메뉴에서 건 타이머를 경고가 붙잡았을 때 앱이 부른다.
    @objc public func activateApp() {
        DispatchQueue.main.async {
            NSApp.activate()
            // ⚠️ `windows.first` 는 메뉴 막대 자체의 창일 수 있다 — 앱의 주 창을 고른다.
            NSApp.windows.first { $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func quitTapped() {
        NSApp.terminate(nil)
    }

    // MARK: - Localization (앱 메인 번들의 String Catalog 사용)

    private func localized(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: key, table: nil)
    }
}

extension RRMenuBarController: NSMenuDelegate {
    public func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu()
    }
}
