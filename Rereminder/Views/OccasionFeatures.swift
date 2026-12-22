//
//  OccasionFeatures.swift
//  Rereminder
//
//  쓰임새(`BlankStart.Occasion`)마다 하나씩 있는 **그 자리만의 것**.
//
//  - 수업: 큰 시계(`BigClockView`) — 교실·스튜디오 뒤에서도 보이게 시간만 화면 가득.
//  - 회의: 안건 수 고르기(`OccasionExtras.agendaParts`) + 안건 기록(`MeetingLog` · `MeetingAgendaSheet`) — 이름, "다음"으로 넘기기, 잡은 시간 → 쓴 시간.
//  - 운동: 도는 동안 화면이 지금 구간의 색으로 물들고, 구간이 바뀔 때 진동과 구간마다 다른 소리(`WorkoutPulse` · `WorkoutSound`).
//  - 공부: 오늘 마친 뽀모도로 수(`StudyTally`)가 원 위에 쌓인다.
//
//  발표의 것은 세션 모드(대본)다 — 여기 없다.
//

import SwiftUI
import AudioToolbox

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
            // 소리도 구간마다 다르다(운동 시작음 / 휴식 마침음).
            .onChange(of: sectionIndex) { old, new in
                guard isOn, old != nil, let new else { return }
                WorkoutSound.play(enteringSection: new)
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

// MARK: - 운동: 구간마다 다른 소리

enum WorkoutSound {
    /// 운동 구간으로 들어갈 때와 휴식으로 들어갈 때 다른 소리를 낸다(앱이 앞에 있을 때).
    /// 진동 모드면 소리를 내지 않는다 — 진동은 `WorkoutPulse` 가 맡는다.
    static func play(enteringSection index: Int) {
        let mode = UserDefaults.standard.string(forKey: "ringMode") ?? RingMode.sound.rawValue
        guard mode != RingMode.vibration.rawValue else { return }
        AudioServicesPlaySystemSound(index == 0 ? 1113 : 1114)   // 시작음 / 마침음
    }
}

// MARK: - 회의: 안건 기록

/// 안건마다 잡은 시간과 실제로 쓴 시간. 회의는 계획대로 가지 않는다 — 어느 안건이 시간을 먹었는지가 남아야 다음 회의를 고친다.
/// 타이머는 계획대로 흐르고(종도 계획 자리에서 울린다), 사람이 "다음"을 눌러 안건을 넘긴 순간만 적는다.
struct MeetingLog: Equatable {
    /// 안건마다 잡은 길이(초).
    var planned: [Int] = []
    /// 안건을 넘긴 순간들(회의 시작부터 흐른 초). 마친 안건 수만큼 있다.
    var finishedAt: [Int] = []

    var isEmpty: Bool { planned.isEmpty }
    /// 지금 안건(0부터). 다 넘겼으면 nil.
    var currentIndex: Int? { finishedAt.count < planned.count ? finishedAt.count : nil }

    static func start(mainSeconds: Int, offsets: Set<Int>) -> MeetingLog {
        MeetingLog(planned: TimerSections.derive(mainSeconds: mainSeconds, alertOffsets: offsets).map(\.durationSec))
    }

    /// 지금 안건을 마친다.
    mutating func advance(atElapsed elapsed: Int) {
        guard currentIndex != nil else { return }
        finishedAt.append(max(elapsed, finishedAt.last ?? 0))
    }

    /// 회의가 끝났다 — 남은 안건은 마지막 하나만 그 순간까지 쓴 것으로 닫는다(시작도 못 한 안건은 비워 둔다).
    mutating func close(atElapsed elapsed: Int) { advance(atElapsed: elapsed) }

    /// 그 안건에 실제로 쓴 시간. 아직 안 끝났으면 nil.
    func actual(_ index: Int) -> Int? {
        guard finishedAt.indices.contains(index) else { return nil }
        return finishedAt[index] - (index > 0 ? finishedAt[index - 1] : 0)
    }

    /// 잡은 시간보다 더 쓴 초(덜 썼으면 음수). 아직 안 끝났으면 nil.
    func over(_ index: Int) -> Int? {
        guard let actual = actual(index), planned.indices.contains(index) else { return nil }
        return actual - planned[index]
    }
}

/// 안건 시트: 이름을 적고, 도는 동안 "다음"으로 넘기고, 안건마다 잡은 시간 → 쓴 시간을 본다.
struct MeetingAgendaSheet: View {
    @EnvironmentObject private var screenVM: TimerScreenViewModel
    @Environment(\.dismiss) private var dismiss
    @Binding var log: MeetingLog
    /// 회의 시작부터 흐른 초(넘긴 시간 포함).
    let elapsed: () -> Int

    private var planned: [Int] {
        log.isEmpty
            ? TimerSections.derive(mainSeconds: screenVM.configuredMainSeconds,
                                   alertOffsets: screenVM.selectedOffsets).map(\.durationSec)
            : log.planned
    }

    private var isLive: Bool {
        screenVM.state == .running || screenVM.state == .paused || screenVM.state == .overtime
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(planned.enumerated()), id: \.offset) { index, length in
                    row(index, planned: length)
                }
                if isLive, log.currentIndex != nil {
                    Button {
                        log.advance(atElapsed: elapsed())
                    } label: {
                        Label("Next", systemImage: "forward.end.fill")
                            .frame(maxWidth: .infinity)
                            .font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("agendaNext")
                }
            }
            .navigationTitle("Agenda")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ index: Int, planned length: Int) -> some View {
        let color = SectionPalette.color(index)
        let isCurrent = isLive && log.currentIndex == index
        return HStack(spacing: DSSpacing.lg) {
            Circle()
                .fill(color)
                .frame(width: 12, height: 12)
                .opacity(isCurrent || !isLive ? 1 : 0.4)
            TextField("\(String(localized: "Agenda")) \(index + 1)",
                      text: Binding(get: { screenVM.sectionNames[index] ?? "" },
                                    set: { screenVM.sectionNames[index] = $0.isEmpty ? nil : $0 }))
                .fontWeight(isCurrent ? .semibold : .regular)
            Spacer(minLength: DSSpacing.md)
            VStack(alignment: .trailing, spacing: 2) {
                if let actual = log.actual(index), let over = log.over(index) {
                    Text(verbatim: "\(TimeMapper.clockText(length)) → \(TimeMapper.clockText(actual))")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Text(verbatim: (over > 0 ? "+" : over < 0 ? "−" : "±") + TimeMapper.clockText(abs(over)))
                        .monospacedDigit()
                        .fontWeight(.semibold)
                        .foregroundStyle(over > 0 ? Color.red : Color.green)
                } else {
                    Text(verbatim: TimeMapper.clockText(length))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
        }
        .accessibilityIdentifier("agendaRow.\(index)")
    }
}
