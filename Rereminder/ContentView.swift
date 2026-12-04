//
//  ContentView.swift
//  toki
//
//  Created by POS on 7/7/25.
//

import OSLog
import SwiftData
import SwiftUI
import UserNotifications

struct ContentView: View {
    @Environment(\.modelContext) private var context

    var body: some View {
        TimerUnifiedView()
            .onAppear {
                configureMacWindowIfNeeded()
                #if DEBUG
                // `-screenshotLandscape YES`: 가로로 눕혀 연다 — 시뮬레이터를 명령줄로 돌릴 길이 없다.
                if UserDefaults.standard.bool(forKey: "screenshotLandscape"),
                   let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                    scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
                }
                // 스크린샷 장면에서는 권한 창이 화면을 가린다.
                if ScreenshotScene.isActive { return }
                #endif
                // 첫 실행의 그림 위에 시스템 창을 띄우지 않는다 — 그림이 끝난 뒤에 묻는다(`TimerUnifiedView`).
                if !UserDefaults.standard.bool(forKey: "hasSeenOnboarding") { return }
                // 맥에서 쓰는 법이 곧 뜨면 그 첫 장이 이유와 함께 묻는다(`MacWelcomeView`).
                if MacWelcome.isDue { return }
                Self.requestNotificationPermission()
            }
            #if targetEnvironment(macCatalyst)
            // macOS: 모니터는 한두 걸음 떨어져 있다 — 화면을 1.2배로 두고 보기 메뉴에서 고른다(`MacTextSize`).
            .macZoom()
            #elseif os(visionOS)
            // visionOS: 창이 한두 걸음 떨어져 떠 있어 아이폰 크기 글자는 읽기 어렵다(2.3.9 심사 거절, Guideline 4).
            // 하한만 올린다 — 더 큰 글자를 고른 사람의 설정은 그대로 따른다.
            .dynamicTypeSize(DynamicTypeSize.xxLarge...)
            #endif
    }

    /// Sound/Vibration 알림 Request Permission
    static func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]) { _, error in
                if let error = error {
                    RereminderApp.log.error("알림 권한 요청 오류: \(String(describing: error), privacy: .public)")
                }
            }
    }

    /// Mac(Catalyst)에서 타이머 앱에 어울리는 창 크기로 제약한다.
    private func configureMacWindowIfNeeded() {
        #if targetEnvironment(macCatalyst)
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            // 타이머만 남는 컴팩트 창
            windowScene.sizeRestrictions?.minimumSize = CGSize(width: 300, height: 380)
            windowScene.sizeRestrictions?.maximumSize = CGSize(width: 460, height: 620)
            // 타이틀바를 콘텐츠와 통합해 군더더기 줄이기
            windowScene.titlebar?.titleVisibility = .hidden
            windowScene.titlebar?.toolbar = nil
        }
        #endif
    }
}
