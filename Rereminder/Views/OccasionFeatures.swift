//
//  OccasionFeatures.swift
//  Rereminder
//
//  쓰임새(`BlankStart.Occasion`)마다 하나씩 있는 **그 자리만의 것**.
//
//  - 수업: 큰 시계(`BigClockView`) — 교실·스튜디오 뒤에서도 보이게 시간만 화면 가득.
//  - 회의: 안건 수 고르기(`OccasionExtras.agendaParts`) — 설정의 회의 줄 아래에서 2~6.
//  - 운동: 도는 동안 화면이 지금 구간의 색으로 물들고, 구간이 바뀔 때 손에 진동이 온다(`WorkoutPulse`).
//  - 공부: 오늘 마친 뽀모도로 수(`StudyTally`)가 원 위에 쌓인다.
//
//  발표의 것은 세션 모드(대본)다 — 여기 없다.
//

import SwiftUI

enum OccasionExtras {
    static let agendaPartsKey = "occasion.agendaParts"
    static let agendaChoices = 2...6

    static var agendaParts: Int {
        let stored = UserDefaults.standard.integer(forKey: agendaPartsKey)
        return agendaChoices.contains(stored) ? stored : BlankStart.Occasion.agendaParts
    }
}

// MARK: - 지금 구간

extension TimerScreenViewModel {
    /// 도는 동안의 지금 구간 번호(이 회 안에서, 0부터). 돌지 않으면 nil.
    var runningSectionIndex: Int? {
        guard state == .running || state == .paused else { return nil }
        let elapsed = configuredMainSeconds - Int(remaining.rounded(.up))
        return TimerSections.progress(mainSeconds: configuredMainSeconds,
                                      alertOffsets: selectedOffsets,
                                      elapsedSec: elapsed)?.index
    }
}

// MARK: - 수업: 큰 시계

/// 시간만 화면 가득. 멀리서 읽는 화면이라 숫자 말고는 닫기 하나뿐이다.
/// 도는 동안 바탕은 지금 구간의 색이다 — 숫자를 못 읽는 거리에서도 구간이 바뀐 것은 보인다.
struct BigClockView: View {
    @EnvironmentObject private var screenVM: TimerScreenViewModel
    @ObservedObject private var theme = ThemeManager.shared
    @Environment(\.dismiss) private var dismiss

    private var seconds: Int {
        screenVM.state == .idle ? screenVM.configuredMainSeconds : Int(screenVM.remaining.rounded(.up))
    }

    private var backdrop: Color {
        screenVM.runningSectionIndex.map(SectionPalette.color) ?? theme.accentColor
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            backdrop.ignoresSafeArea()
                .animation(.easeInOut(duration: 0.6), value: screenVM.runningSectionIndex)

            Text(verbatim: TimeMapper.clockText(max(0, seconds)))
                .font(.system(size: 400, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.05)
                .lineLimit(1)
                .foregroundStyle(.white)
                .contentTransition(.numericText(countsDown: true))
                .padding(.horizontal, DSSpacing.xl)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("bigClockTime")

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.2), in: Circle())
            }
            .accessibilityLabel(Text("Close"))
            .accessibilityIdentifier("bigClockClose")
            .padding(DSSpacing.xl)
        }
        .statusBarHidden()
    }
}

// MARK: - 운동: 구간 색 화면 · 진동

/// 운동하는 사람은 화면을 읽지 않는다. 곁눈으로 색을 보고 손으로 진동을 받는다.
struct WorkoutPulse: ViewModifier {
    let isOn: Bool
    let sectionIndex: Int?

    func body(content: Content) -> some View {
        content
            .background {
                if isOn, let sectionIndex {
                    SectionPalette.color(sectionIndex).opacity(0.22).ignoresSafeArea()
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: sectionIndex)
            // 첫 구간(운동)으로 들어갈 때는 세게, 다음 구간(휴식)은 가볍게.
            .sensoryFeedback(trigger: sectionIndex) { _, new in
                guard isOn, Haptics.isEnabled, let new else { return nil }
                return .impact(weight: new == 0 ? .heavy : .light)
            }
    }
}

// MARK: - 공부: 오늘 마친 수

enum StudyTally {
    static let dayKey = "occasion.study.day"
    static let countKey = "occasion.study.count"

    /// 오늘 마친 뽀모도로 수. 날이 바뀌면 0 이다(날짜는 `LocalDay` — UTC 로 세면 오전 9시에 바뀐다).
    static func today(now: Date = Date(), defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: dayKey) == LocalDay.stamp(now) ? defaults.integer(forKey: countKey) : 0
    }

    static func add(_ count: Int, now: Date = Date(), defaults: UserDefaults = .standard) {
        guard count > 0 else { return }
        let total = today(now: now, defaults: defaults) + count
        defaults.set(LocalDay.stamp(now), forKey: dayKey)
        defaults.set(total, forKey: countKey)
    }
}

/// 원 위의 작은 줄: 🧠 ●●●● 4. 마친 게 없으면 서지 않는다.
struct StudyTallyBadge: View {
    let count: Int
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<min(count, 8), id: \.self) { _ in
                Circle().fill(color).frame(width: 9, height: 9)
            }
            Text(verbatim: "\(count)")
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.dsCard, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Finished today: \(count)"))
        .accessibilityIdentifier("studyTally")
    }
}
