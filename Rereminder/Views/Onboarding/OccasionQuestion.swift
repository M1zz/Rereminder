//
//  OccasionQuestion.swift
//  Rereminder
//
//  **어디에 쓰나요.** 첫 실행의 그림과 해 보기를 마친 사람에게 한 번 묻는다.
//  답한 자리에 맞는 기능 하나를 먼저 열어 준다(`BlankStart.Occasion`).
//
//  ⚠️ 그림보다 앞에 세우지 말 것(제보 2026-12-21). 무슨 앱인지 보기도 전에는 답할 근거가 없다.
//  ⚠️ 목록에 없으면 건너뛴다. 건너뛰면 해 보기에서 고른 다이얼 그대로 시작한다.
//

import SwiftUI

struct OccasionQuestion: View {
    /// 고른 자리. 건너뛰면 nil.
    let onPick: (BlankStart.Occasion?) -> Void

    @State private var selected: BlankStart.Occasion?

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: DSSpacing.lg) {
                // 가로로 눕히면 목록이 화면보다 길다. 그때는 민다.
                ScrollView {
                    VStack(spacing: isCompactHeight ? DSSpacing.lg : DSSpacing.xxl) {
                        Text("What do you need a timer for?")
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                            .frame(minHeight: isCompactHeight ? 0 : 96)

                        // 가로에서는 두 줄로 나눠 한 화면에 다 보이게 한다
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DSSpacing.md),
                                                 count: isCompactHeight ? 2 : 1),
                                  spacing: DSSpacing.md) {
                            ForEach(BlankStart.Occasion.allCases) { occasion in
                                row(occasion)
                            }
                        }
                    }
                    .padding(.top, isCompactHeight ? DSSpacing.xxxl : 72)
                }
                .scrollBounceBehavior(.basedOnSize)

                Button {
                    if let selected { onPick(selected) }
                } label: {
                    Text("Next")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, isCompactHeight ? DSSpacing.md : DSSpacing.lg)
                        .background(Capsule().fill(Color.accentColor))
                }
                .opacity(selected == nil ? 0.35 : 1)
                .disabled(selected == nil)
            }
            .padding(.horizontal, DSSpacing.xl)
            .padding(.bottom, isCompactHeight ? DSSpacing.lg : DSSpacing.xxl)

            Button { onPick(nil) } label: {
                Text("Skip")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .padding(DSSpacing.xl)
        }
    }

    private func row(_ occasion: BlankStart.Occasion) -> some View {
        let isOn = selected == occasion
        return Button {
            selected = occasion
        } label: {
            HStack(spacing: DSSpacing.md) {
                Image(systemName: occasion.symbol)
                    .font(.body)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(occasion.title)
                        .font(.body.weight(.semibold))
                    // 고르면 무엇이 열리는지. 기능 이름과 숫자뿐이라 어느 언어에서도 같은 모양이다.
                    Text(occasion.opens)
                        .font(.footnote)
                        .opacity(0.75)
                }
                Spacer()
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.bold))
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(isOn ? Color.white : Color.primary)
            .padding(.horizontal, DSSpacing.lg)
            .padding(.vertical, DSSpacing.md)
            .background(RoundedRectangle(cornerRadius: 16)
                .fill(isOn ? Color.accentColor : Color.dsCardSecondary))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension BlankStart.Occasion {
    /// 돈을 낼 사람(발표자·강사·진행자)이 앞에 온다 — `allCases` 순서가 곧 목록 순서다.
    var title: String {
        switch self {
        case .presentation: return String(localized: "Presentation")
        case .lesson: return String(localized: "Class")
        case .meeting: return String(localized: "Meeting")
        case .workout: return String(localized: "Workout")
        case .study: return String(localized: "Study")
        }
    }

    var symbol: String {
        switch self {
        case .presentation: return "person.wave.2.fill"
        case .lesson: return "graduationcap.fill"
        case .meeting: return "person.3.fill"
        case .workout: return "figure.run"
        case .study: return "book.fill"
        }
    }

    /// 이 자리를 고르면 열리는 것. 줄 아래와, 닫힌 뒤의 토스트가 같은 말을 쓴다.
    var opens: String {
        guard let setup else { return String(localized: "Session Mode") }
        let name = self == .study ? String(localized: "Pomodoro") : String(localized: "Repeat")
        let shape = setup.lengths.map(TimeMapper.clockText).joined(separator: " + ")
        return "\(name) · \(shape) × \(setup.rounds)"
    }
}
