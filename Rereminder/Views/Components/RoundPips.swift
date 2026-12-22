//
//  RoundPips.swift
//  Rereminder
//
//  반복 타이머의 회 표시 — 회마다 점 하나.
//
//  "3 / 4" 글자만으로는 걸어 놓고도 반복될 것 같지 않았다(제보 2026-12-23, 뽀모도로).
//  끝난 회는 채운 점, 지금 회는 긴 알약, 남은 회는 빈 점이라 "이게 끝나도 뒤에 더 있다"가 숫자를 읽기 전에 보인다.
//  걸기 전에는 전부 빈 점이다 — 걸면 첫 점이 켜진다.
//  ⚠️ 점은 `maxPips` 회까지만 그린다. 27회를 점으로 늘어놓으면 원 안을 넘는다 — 그때는 글자만 남는다.
//

import SwiftUI

struct RoundPips: View {
    /// 지금 회(0부터). 걸기 전이면 nil.
    let current: Int?
    let rounds: Int
    /// 글자 높이의 기준. 원 크기를 따라온다.
    let unit: CGFloat

    static let maxPips = 8

    private var text: String {
        current.map { "\($0 + 1) / \(rounds)" } ?? "× \(rounds)"
    }

    var body: some View {
        HStack(spacing: unit * 0.5) {
            Image(systemName: "repeat")
                .font(.system(size: unit * 0.8, weight: .semibold))
                .foregroundStyle(.tint)
            if rounds <= Self.maxPips {
                HStack(spacing: unit * 0.28) {
                    ForEach(0..<rounds, id: \.self) { index in
                        pip(index)
                    }
                }
            }
            Text(verbatim: text)
                .font(.system(size: unit, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .animation(.snappy, value: current)
    }

    @ViewBuilder
    private func pip(_ index: Int) -> some View {
        let size = unit * 0.5
        if let current, index == current {
            Capsule().fill(.tint).frame(width: size * 2.4, height: size)
        } else if let current, index < current {
            Circle().fill(.tint).frame(width: size, height: size)
        } else {
            Circle().strokeBorder(Color.secondary.opacity(0.6), lineWidth: max(1.5, size * 0.18))
                .frame(width: size, height: size)
        }
    }
}
