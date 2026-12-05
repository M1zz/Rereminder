//
//  MacTextSize.swift
//  Rereminder
//
//  맥에서 쓰는 글자 크기 — 기본을 크게 두고, 보기 ▸ 글자 크게 · 작게 · 기본 크기(⌘+ · ⌘− · ⌘0)로 고른다.
//
//  왜: 맥 창은 한두 걸음 떨어진 모니터에 뜨는데 "Mac에 최적화"(기기 종류 6)의 본문은 13pt 남짓이라
//  읽기 어려웠다(제보 2026-12-04, "맥앱일 때 글자가 너무 작다"). 아이폰은 시스템 글자 크기를 따르지만
//  맥에는 그 설정이 앱에 닿지 않아, 앱이 직접 고르게 둔다.
//
//  ⚠️ 고른 값은 이 맥에만 남는다(`mac.textSize`). 아이폰·아이패드는 시스템 설정을 그대로 따른다.
//

import SwiftUI

enum MacTextSize {
    static let key = "mac.textSize"

    /// 고를 수 있는 배율 — 작은 것부터. 화면 전체(글자·원·버튼)를 함께 키운다.
    /// ⚠️ 글자 크기(Dynamic Type)로 키우지 말 것 — "Mac에 최적화"에서는 `dynamicTypeSize` 를 무시해
    ///    본문이 13pt 에 묶인다(2026-12-04 에 확인, 예전의 `.xLarge` 도 아무 일도 하지 않았다).
    static let steps: [CGFloat] = [1.0, 1.1, 1.2, 1.3, 1.45, 1.6, 1.8]

    /// 처음 쓰는 맥의 단계(`steps` 의 자리).
    static let defaultStep = 2 // 1.2배

    static func scale(forStep step: Int) -> CGFloat {
        steps[clamped(step)]
    }

    static func clamped(_ step: Int) -> Int {
        min(max(step, 0), steps.count - 1)
    }
}

/// 창 안의 화면을 배율만큼 키운다 — 좁게 배치한 뒤 키워서 창을 꼭 채운다.
struct MacZoom: ViewModifier {
    let scale: CGFloat

    func body(content: Content) -> some View {
        if scale == 1 {
            content
        } else {
            GeometryReader { proxy in
                content
                    .frame(width: proxy.size.width / scale, height: proxy.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            }
        }
    }
}

extension View {
    /// 맥에서 보기 ▸ 글자 크게 · 작게로 고른 배율을 입힌다. 다른 기기에서는 아무것도 하지 않는다.
    @ViewBuilder
    func macZoom() -> some View {
        #if targetEnvironment(macCatalyst)
        modifier(MacZoomReader())
        #else
        self
        #endif
    }
}

private struct MacZoomReader: ViewModifier {
    @AppStorage(MacTextSize.key) private var step = MacTextSize.defaultStep
    func body(content: Content) -> some View {
        content.modifier(MacZoom(scale: MacTextSize.scale(forStep: step)))
    }
}

#if targetEnvironment(macCatalyst)
/// 보기 메뉴의 글자 크기 세 줄.
struct MacTextSizeCommands: Commands {
    @AppStorage(MacTextSize.key) private var step = MacTextSize.defaultStep

    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Button(String(localized: "Bigger Text")) { step = MacTextSize.clamped(step + 1) }
                .keyboardShortcut("+", modifiers: .command)
                .disabled(step >= MacTextSize.steps.count - 1)
            Button(String(localized: "Smaller Text")) { step = MacTextSize.clamped(step - 1) }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(step <= 0)
            Button(String(localized: "Default Text Size")) { step = MacTextSize.defaultStep }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(step == MacTextSize.defaultStep)
            Divider()
        }
    }
}
#endif
