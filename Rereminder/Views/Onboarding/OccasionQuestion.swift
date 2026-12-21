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
                Spacer(minLength: 0)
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

    /// 이 자리를 고르면 아래 막대 토글이 하는 일. 줄 아래와, 토글을 켰을 때의 토스트가 같은 말을 쓴다.
    var opens: String {
        switch barToggle {
        case .session: return String(localized: "Session Mode")
        case .agenda: return "\(String(localized: "Agenda")) × \(OccasionExtras.agendaParts)"
        case .bigClock: return String(localized: "Big Clock")
        case .rounds:
            guard let setup else { return "" }
            let shape = setup.lengths.map(TimeMapper.clockText).joined(separator: " + ")
            return "\(toggleLabel) · \(shape) × \(setup.rounds)"
        }
    }
}

// MARK: - 쓰임새 모드 (설정에서 바꾼다)

extension BlankStart.Occasion {
    /// 이 쓰임새의 키 컬러(`ThemeManager.Theme.presets` 의 id). 모드를 고르면 앱 전체의 강조색이 이것이 된다.
    /// 그 뒤에 설정 ▸ 테마에서 다른 색을 고르면 그 색이 이긴다(다음에 모드를 바꿀 때까지).
    var themeID: String {
        switch self {
        // ⚠️ 구간 팔레트(`SectionPalette`)에 있는 색만 쓴다 — 그래야 링의 첫 구간이 키 컬러가 된다.
        case .presentation: return "indigo"
        case .lesson: return "purple"
        case .meeting: return "teal"
        case .workout: return "pink"
        case .study: return "green"
        }
    }

    /// 쓰임새를 고르지 않은 앱(그냥 타이머)의 색.
    static let generalThemeID = "blue"

    /// 아래 막대의 토글이 하는 일 — **쓰임새마다 다르다.**
    /// 발표 = 대본(세션 모드) · 수업 = 큰 시계(+ 세션 모드) · 회의 = 안건 나누기 · 운동 = 인터벌 반복 · 공부 = 뽀모도로.
    enum BarToggle: Equatable { case session, bigClock, rounds, agenda }

    var barToggle: BarToggle {
        switch self {
        case .presentation: return .session
        case .lesson: return .bigClock
        case .meeting: return .agenda
        case .workout, .study: return .rounds
        }
    }

    /// 토글의 이름(읽어 주는 말)과 그림. 그림은 쓰임새마다 달라야 한다 — 같은 그림이면 같은 기능으로 읽힌다.
    var toggleLabel: String {
        switch self {
        case .presentation: return String(localized: "Session Mode")
        case .lesson: return String(localized: "Big Clock")
        case .meeting: return String(localized: "Agenda")
        case .workout: return String(localized: "Repeat")
        case .study: return String(localized: "Pomodoro")
        }
    }

    var toggleSymbol: String {
        switch self {
        case .presentation: return "scroll"
        case .lesson: return "tv"
        case .meeting: return "list.number"
        case .workout: return "repeat"
        case .study: return "brain.head.profile"
        }
    }

    /// 쓰임새를 고른다(nil = 그냥 타이머). 답을 적고 키 컬러를 바꾼다. 다이얼은 건드리지 않는다.
    @MainActor static func select(_ occasion: BlankStart.Occasion?) {
        UserDefaults.standard.set(occasion?.rawValue ?? "", forKey: BlankStart.occasionKey)
        let id = occasion?.themeID ?? generalThemeID
        if let theme = ThemeManager.Theme.presets.first(where: { $0.id == id }) {
            ThemeManager.shared.select(theme)
        }
        ActivityReporter.log("occasion_picked:\(occasion?.rawValue ?? "general")")
    }
}

/// 설정 ▸ 쓰임새. 고르면 키 컬러와 아래 막대 토글이 그 자리의 것으로 바뀐다.
struct OccasionModeSection: View {
    @AppStorage(BlankStart.occasionKey) private var occasionRaw = ""
    @Environment(\.dismiss) private var dismiss
    @AppStorage(OccasionExtras.agendaPartsKey) private var agendaParts = BlankStart.Occasion.agendaParts

    var body: some View {
        Section(header: Text("What do you need a timer for?")) {
            row(nil)
            ForEach(BlankStart.Occasion.allCases) { occasion in
                row(occasion)
                // 회의를 쓰는 동안에만: 안건 수. 아래 막대의 토글이 이 수로 나눈다.
                if occasion == .meeting, occasionRaw == occasion.rawValue {
                    Stepper(value: $agendaParts, in: OccasionExtras.agendaChoices) {
                        Text(verbatim: "\(String(localized: "Agenda")) × \(agendaParts)")
                    }
                    .accessibilityIdentifier("agendaParts")
                }
            }
        }
    }

    private func row(_ occasion: BlankStart.Occasion?) -> some View {
        let isOn = (occasion?.rawValue ?? "") == occasionRaw
        let themeID = occasion?.themeID ?? BlankStart.Occasion.generalThemeID
        let color = ThemeManager.Theme.presets.first { $0.id == themeID }?.color ?? .accentColor
        return Button {
            guard !isOn else { return }
            BlankStart.Occasion.select(occasion)
            // 바뀐 것은 다이얼에서 보인다(색 · 토글). 체크가 옮겨 간 것을 잠깐 보여 준 뒤 메인으로 돌아간다.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { dismiss() }
        } label: {
            HStack(spacing: DSSpacing.lg) {
                Image(systemName: occasion?.symbol ?? "timer")
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(color, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(occasion?.title ?? String(localized: "Timer"))
                        .foregroundStyle(.primary)
                    if let occasion {
                        Text(occasion.opens)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if isOn {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(color)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("occasion.\(occasion?.rawValue ?? "general")")
    }
}
