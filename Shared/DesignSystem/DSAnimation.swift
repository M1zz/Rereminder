//
//  DSAnimation.swift
//  Rereminder
//
//  디자인 시스템 - 모션 축소(Reduce Motion) 대응 애니메이션 헬퍼
//  접근성 "동작 줄이기"가 켜져 있으면 애니메이션을 끄고 즉시 전환한다.
//

import SwiftUI

private struct DSReduceMotionAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let value: V

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

extension View {
    /// `.animation(_:value:)` 의 접근성 대응 버전.
    /// "동작 줄이기"가 켜져 있으면 애니메이션 없이 값만 즉시 반영한다.
    func dsAnimation<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        modifier(DSReduceMotionAnimation(animation: animation, value: value))
    }
}
