//
//  TimeInputSheet.swift
//  Rereminder
//
//  Created for usability improvements
//
//  가운데 시간을 누르면 열린다. 두 갈래:
//   • 전체 시간 — 휠로 총 시간만.
//   • 구간 목록 — 구간 길이를 위에서부터 적으면 총 시간과 알림이 저절로 선다(`IntervalList`).
//     원에서 종을 각도로 맞추는 대신, 길이를 이미 아는 사람이 숫자로 빠르게 만든다(2026-11-16 제보).
//     길이는 − 5:00 + (1분, 1분 아래는 10초) 와 숫자를 눌러 고르는 자주 쓰는 길이. 세션 모드면 줄마다 구간 이름을 적고,
//     이름·대본은 줄을 따라 다닌다(지우면 뒤 구간의 글이 앞으로 당겨진다).
//

import SwiftUI
import LeeoKit

struct TimeInputSheet: View {
    @ObservedObject var screenVM: TimerScreenViewModel
    @Binding var isPresented: Bool

    @State private var inputMinutes: Int
    @State private var inputSeconds: Int
    @State private var mode: Mode = .total
    /// 구간 길이(초), 위에서부터 먼저 지나가는 순서
    @State private var intervals: [Interval]
    /// 위 구간들을 몇 번 돌리나 — 운동 1:00 + 휴식 0:30 을 27번(`RoundSchedule`). 세션 모드에는 없다.
    @State private var rounds: Int

    private enum Mode: Hashable { case total, intervals }
    @State private var detent: PresentationDetent = .medium

    /// 초 단위까지 직접 고르는 구간(휠 시트)
    @State private var exactTarget: ExactTarget?
    private struct ExactTarget: Identifiable { let id: UUID; let index: Int }

    /// 정한 시각에 시작(`ScheduledStart`). 켜면 "적용" 이 "예약" 이 된다.
    @State private var schedulesStart: Bool
    @State private var startAt: Date

    /// 구간 하나. 세션 모드의 이름·대본도 함께 들고 다닌다 — 줄을 지우거나 더해도 글이 제 구간을 따라간다.
    private struct Interval: Identifiable, Equatable {
        let id = UUID()
        var seconds: Int
        var name: String = ""
        var script: String = ""
        /// 이 구간이 끝날 때 울리는 알림의 문구. 비우면 기본 문구("5분 남음")가 나간다.
        var message: String = ""
    }

    private var isSession: Bool { screenVM.currentMode == .presentation }

    /// 숫자를 누르면 고르는 자주 쓰는 길이
    private static let presetSeconds = [60, 120, 180, 300, 600, 900, 1200, 1800]

    init(screenVM: TimerScreenViewModel, isPresented: Binding<Bool>, startsScheduling: Bool = false) {
        self.screenVM = screenVM
        self._isPresented = isPresented
        let existing = screenVM.scheduledStart
        self._schedulesStart = State(initialValue: startsScheduling || existing != nil)
        self._startAt = State(initialValue: existing?.startAt ?? ScheduledStart.suggested())
        // ⚠️ 목록에 없는 값으로 시작하면 휠이 아무 반응도 하지 않는다 — 범위 안으로 맞춰서 연다
        let current = TimeMapper.clampedInput(minutes: screenVM.mainMinutes, seconds: screenVM.mainSeconds)
        self._inputMinutes = State(initialValue: current.minutes)
        self._inputSeconds = State(initialValue: current.seconds)
        self._rounds = State(initialValue: screenVM.rounds)
        let lengths = IntervalList.lengths(total: screenVM.mainMinutes * 60 + screenVM.mainSeconds,
                                           offsets: screenVM.selectedOffsets)
        let total = lengths.reduce(0, +)
        self._intervals = State(initialValue: lengths.enumerated().map { index, length in
            let boundary = total - lengths.prefix(index + 1).reduce(0, +)
            return Interval(seconds: length,
                            name: screenVM.sectionNames[index] ?? "",
                            script: screenVM.sectionScripts[index] ?? "",
                            message: screenVM.prealertMessages[boundary] ?? "")
        })
        #if DEBUG
        if UserDefaults.standard.string(forKey: "screenshotTimeInput") == "intervals" {
            self._mode = State(initialValue: .intervals)
            self._detent = State(initialValue: .large)
        }
        #endif
    }

    var body: some View {
        NavigationView {
            VStack(spacing: DSSpacing.xl) {
                switch mode {
                case .total: totalPage
                case .intervals: intervalPage
                }
            }
            // 옆으로 돌리기: 총 시간 ↔ 구간 목록은 같은 설정의 옆자리다.
            .leeoPan(mode == .total ? 0 : 1)
            // 목록 칸은 위를 비우지 않는다 — 막대와 목록 사이가 흰 띠로 남았다
            .padding(.vertical, mode == .total ? DSSpacing.lg : 0)
            .padding(.bottom, mode == .intervals ? DSSpacing.lg : 0)
            // 제목이 없어도 큰 제목 자리가 남아 막대 아래가 비었다
            .navigationBarTitleDisplayMode(.inline)
            // ⚠️ 두 칸은 **같은 설정**이다. 각자 열 때의 값을 들고 있으면, 구간을 고쳐도 총 시간 휠이 그대로였다.
            //    구간을 바꾸면 총 시간이 그 합으로, 총 시간을 바꾸면 **첫 구간**이 늘거나 준다 —
            //    다이얼에서 총 시간을 바꿀 때와 같다(알림은 끝에서 잰 자리라 그대로고, 앞 구간이 달라진다).
            .onChange(of: intervals.map(\.seconds)) { _, lengths in
                let total = min(TimeMapper.maxSeconds, lengths.reduce(0, +))
                let clamped = TimeMapper.clampedInput(minutes: total / 60, seconds: total % 60)
                if clamped.minutes != inputMinutes { inputMinutes = clamped.minutes }
                if clamped.seconds != inputSeconds { inputSeconds = clamped.seconds }
            }
            .onChange(of: inputMinutes * 60 + inputSeconds) { _, total in
                guard !intervals.isEmpty, total != intervalTotal else { return }
                let rest = intervals.dropFirst().map(\.seconds).reduce(0, +)
                // 첫 구간은 0 이 될 수 없다 — 그보다 줄이면 첫 알림이 사라진다(다이얼도 그렇게 막는다)
                intervals[0].seconds = max(5, total - rest)
            }
            .onChange(of: mode) { _, newMode in
                withAnimation { detent = newMode == .intervals ? .large : .medium }
            }
            .toolbar {
                // ⚠️ 칸 고르기는 막대 가운데(취소와 같은 줄)에 둔다. 막대 아래 줄에 두면 바로 위의 취소 유리 버튼이
                //    번지며 "구간 목록" 칸을 덮었다(2026-12-03).
                ToolbarItem(placement: .principal) {
                    Picker(selection: $mode) {
                        Text("Total Time").tag(Mode.total)
                        Text("Intervals").tag(Mode.intervals)
                    } label: {
                        EmptyView()
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") {
                        isPresented = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .sheet(item: $exactTarget) { target in
            ExactLengthSheet(
                title: Text("Interval \(target.index + 1)"),
                seconds: intervals.first { $0.id == target.id }?.seconds ?? 60,
                maxSeconds: TimeMapper.maxSeconds - (intervalTotal - (intervals.first { $0.id == target.id }?.seconds ?? 0))
            ) { newValue in
                if let i = intervals.firstIndex(where: { $0.id == target.id }) { intervals[i].seconds = newValue }
            }
        }
    }

    // MARK: - 전체 시간

    private var totalPage: some View {
        VStack(spacing: DSSpacing.xxl) {
                HStack(spacing: DSSpacing.lg) {
                    // min 입력
                    VStack {
                        Text("min")
                            .font(DSFont.callout)
                            .foregroundStyle(.secondary)
                        Picker("min", selection: $inputMinutes) {
                            // 다이얼과 같은 상한을 본다 (60분으로 굳혀 두면 110분 설정을 못 줄인다)
                            ForEach(0...TimeMapper.maxMinutes, id: \.self) { minute in
                                Text("\(minute)").tag(minute)
                            }
                        }
                        .numberWheelStyle(height: 140)
                        .accessibilityLabel(String(localized: "Minutes"))
                        .accessibilityValue(String(localized: "\(inputMinutes) minutes"))
                    }

                    Text(":")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)

                    // sec 입력
                    VStack {
                        Text("sec")
                            .font(DSFont.callout)
                            .foregroundStyle(.secondary)
                        Picker("sec", selection: $inputSeconds) {
                            ForEach(0..<60) { second in
                                Text("\(second)").tag(second)
                            }
                        }
                        .numberWheelStyle(height: 140)
                        .accessibilityLabel(String(localized: "Seconds"))
                        .accessibilityValue(String(localized: "\(inputSeconds) seconds"))
                    }
                }

                if canSchedule { startAtRow }

                Button(action: {
                    // 상한(120:00)을 넘는 조합은 다이얼이 조용히 잘라 버리므로 여기서 맞춰 준다.
                    // 아래쪽(켜 둔 알림보다 짧게)은 setMainSeconds 가 막고 이유를 알려준다.
                    // 두 칸은 같은 설정이다 — 구간 칸에서 고친 것이 있으면 그것까지 함께 올린다
                    screenVM.rounds = isSession ? 1 : rounds
                    if let setup = intervalSetup, intervals.count > 1 {
                        applyIntervalMessages()
                        screenVM.applyRepeatConfig(mainSec: setup.total, offsets: Array(setup.offsets), toast: false)
                        if isSession { applySectionText() }
                    } else {
                        let applied = TimeMapper.clampedInput(minutes: inputMinutes, seconds: inputSeconds)
                        screenVM.setMainSeconds(applied.minutes * 60 + applied.seconds)
                    }
                    finishApplying()
                }) {
                    Text(applyTitle)
                        .font(DSFont.sectionHeader)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background(Color.accentColor)
                        .foregroundStyle(.white)
                        .cornerRadius(DSRadius.md)
                }
                .padding(.horizontal)
            if rounds > 1, !isSession {
                // 이 칸에는 반복 칸이 없다 — 걸려 있다는 것만 말한다(구간 칸에서 바꾼다)
                Text("Repeats \(rounds) times")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal)
    }

    // MARK: - 구간 목록

    private var intervalSetup: (total: Int, offsets: Set<Int>)? {
        IntervalList.setup(from: intervals.map(\.seconds))
    }

    private var intervalTotal: Int { intervals.map(\.seconds).reduce(0, +) }

    private var intervalPage: some View {
        VStack(spacing: DSSpacing.lg) {
            // 합계·안내는 목록 꼬리말이다. 목록 밖에 두면 가로 화면에서 목록이 한 줄로 눌렸다.
            List {
                if !isSession {
                    Section { pomodoroRow }
                }
                if isSession, hasScripts {
                    Section { fitToScriptsRow } footer: {
                        Text("Sets each interval to how long its script takes to read aloud.")
                            .font(.body)
                    }
                }
                Section {
                    ForEach(Array(intervals.enumerated()), id: \.element.id) { index, interval in
                        intervalRow(index: index, interval: interval)
                    }
                    .onDelete { intervals.remove(atOffsets: $0) }

                    Button {
                        // 같은 길이를 되풀이하는 경우가 많다(5분씩 네 번). 마지막 길이를 그대로 하나 더.
                        withAnimation { intervals.append(Interval(seconds: intervals.last?.seconds ?? 300)) }
                    } label: {
                        Label("Add interval", systemImage: "plus.circle.fill")
                            .font(.body.weight(.semibold))
                    }
                    .disabled(intervalTotal >= TimeMapper.maxSeconds)
                } footer: {
                    VStack(spacing: DSSpacing.xs) {
                        Text("Total: \(TimeMapper.clockText(intervalTotal))")
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .leeoRolling(intervalTotal)
                            // 한도를 넘는 순간 살짝 흔들어 알린다.
                            .leeoShake(trigger: intervalTotal > TimeMapper.maxSeconds, when: intervalTotal > TimeMapper.maxSeconds)
                        if intervalTotal > TimeMapper.maxSeconds {
                            Text("Up to \(TimeMapper.maxMinutes) min in total")
                                .font(.body)
                                .foregroundStyle(DSColor.negativeSoft)
                        } else {
                            Text("An alert rings where each interval ends.")
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, DSSpacing.sm)
                }

                if !isSession {
                    Section {
                        repeatRow
                    } footer: {
                        repeatFooter
                    }
                }
            }
            .listStyle(.insetGrouped)

            if canSchedule { startAtRow.padding(.horizontal) }

            Button {
                guard let setup = intervalSetup else { return }
                screenVM.rounds = isSession ? 1 : rounds
                applyIntervalMessages()
                screenVM.applyRepeatConfig(mainSec: setup.total, offsets: Array(setup.offsets), toast: false)
                if isSession { applySectionText() }
                finishApplying()
            } label: {
                Text(applyTitle)
                    .font(DSFont.sectionHeader)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .background(intervalSetup == nil ? Color.secondary.opacity(0.4) : Color.accentColor)
                    .foregroundStyle(.white)
                    .cornerRadius(DSRadius.md)
            }
            .disabled(intervalSetup == nil)
            .padding(.horizontal)
        }
    }

    // MARK: - 대본에 맞추기 (ScriptTiming)

    private var hasScripts: Bool {
        intervals.contains { !$0.script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// 대본이 있는 구간을 읽는 시간으로 바꾼다. 대본이 없는 구간은 그대로. 적용은 늘 그렇듯 "적용" 이 한다.
    private var fitToScriptsRow: some View {
        Button {
            withAnimation {
                for i in intervals.indices {
                    if let fitted = ScriptTiming.fittedLength(for: intervals[i].script) {
                        intervals[i].seconds = fitted
                    }
                }
            }
            ActivityReporter.log("script_fit_all")
        } label: {
            Label("Fit lengths to scripts", systemImage: "text.badge.checkmark")
                .font(.body.weight(.semibold))
        }
    }

    // MARK: - 정한 시각에 시작

    /// 돌고 있는 동안에는 예약하지 않는다 — 걸려 있는 타이머를 덮게 된다.
    private var canSchedule: Bool { screenVM.state == .idle || screenVM.state == .finished }

    private var applyTitle: LocalizedStringKey {
        canSchedule && schedulesStart ? "Schedule" : "Apply"
    }

    /// 켜면 날짜·시각을 고른다. 고른 시각에 이 설정이 저절로 시작하고, 알림은 지금 미리 깔린다.
    private var startAtRow: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            Toggle(isOn: $schedulesStart.animation()) {
                Label("Start at a set time", systemImage: "calendar.badge.clock")
                    .font(.body)
            }
            if schedulesStart {
                DatePicker("Starts", selection: $startAt,
                           in: ScheduledStart.earliest()...,
                           displayedComponents: [.date, .hourAndMinute])
                    .font(.body)
            }
        }
        .padding(DSSpacing.md)
        .background(RoundedRectangle(cornerRadius: DSRadius.md).fill(Color.dsCard))
    }

    /// 적용한 뒤: 예약을 켰으면 그 시각에 시작하도록 걸고, 껐으면 걸려 있던 예약을 치운다.
    private func finishApplying() {
        if canSchedule {
            if schedulesStart {
                screenVM.scheduleStart(at: max(startAt, ScheduledStart.earliest()))
            } else if screenVM.scheduledStart != nil {
                screenVM.cancelScheduledStart()
            }
        }
        isPresented = false
    }

    // MARK: - 포모도로

    /// 누르면 아래 목록과 반복이 포모도로로 채워진다. 거는 것은 늘 그렇듯 "적용" — 채운 뒤 고칠 수 있게.
    private var pomodoroRow: some View {
        Button {
            withAnimation {
                intervals = Pomodoro.lengths.map { Interval(seconds: $0) }
                rounds = Pomodoro.rounds
            }
        } label: {
            HStack {
                Label("Pomodoro", systemImage: "timer")
                    .font(.body.weight(.semibold))
                Spacer(minLength: DSSpacing.sm)
                Text(verbatim: Pomodoro.shapeText)
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .sensoryFeedback(.selection, trigger: intervals.map(\.seconds) == Pomodoro.lengths)
    }

    // MARK: - 반복

    /// 반복 − 27 + . 1 이면 한 번만 돈다.
    private var repeatRow: some View {
        HStack(spacing: DSSpacing.md) {
            Image(systemName: "repeat")
                .foregroundStyle(.secondary)
            Text("Repeat")
                .font(.body)
            Spacer(minLength: DSSpacing.sm)
            HStack(spacing: 2) {
                stepButton("minus", enabled: rounds > 1) { rounds -= 1 }
                Text(rounds > 1 ? "× \(rounds)" : String(localized: "Once"))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 56)
                    .padding(.vertical, 6)
                    .background(Color.secondary.opacity(0.12), in: Capsule())
                stepButton("plus", enabled: rounds < Self.maxRounds) { rounds += 1 }
            }
            .sensoryFeedback(.selection, trigger: rounds)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Repeat"))
        .accessibilityValue(Text(rounds > 1 ? String(localized: "\(rounds) times") : String(localized: "Once")))
        .accessibilityAdjustableAction { direction in
            rounds = min(Self.maxRounds, max(1, rounds + (direction == .increment ? 1 : -1)))
        }
    }

    private static let maxRounds = 99

    /// 다 합친 시간과, 앱을 열지 않으면 몇 회째까지 울리는지.
    @ViewBuilder private var repeatFooter: some View {
        if rounds > 1 {
            VStack(spacing: DSSpacing.xs) {
                Text("All rounds: \(TimeMapper.clockText(intervalTotal * rounds))")
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .leeoRolling(intervalTotal * rounds)
                if let covered = coveredRound {
                    Text("With the app closed, alerts ring through round \(covered). Open the app to keep them going.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, DSSpacing.sm)
        } else {
            Text("Run the whole ring again, e.g. 1:00 work and 0:30 rest, 27 times.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, DSSpacing.sm)
        }
    }

    /// 예약 몫(64개)에 다 들어가지 않으면 앱을 열지 않고 울리는 마지막 회
    private var coveredRound: Int? {
        guard let setup = intervalSetup else { return nil }
        return RoundSchedule.lastCoveredRound(
            roundSeconds: TimeInterval(setup.total), rounds: rounds,
            offsets: setup.offsets.map(TimeInterval.init),
            budget: RoundSchedule.budget(escalationCount:
                EscalationSchedule.offsets(policy: EscalationPolicy.current(), role: .primary).count))
    }

    /// 구간 끝의 문구를 그 자리의 알림(끝나기 몇 초 전)에 적는다 — 구간 길이를 고쳐도 문구는 제 구간을 따라간다.
    /// 세션 모드는 구간 이름으로 문구를 만들어 덮으므로(`applyPresentationSections`) 여기서 손대지 않는다.
    private func applyIntervalMessages() {
        guard !isSession else { return }
        var messages: [Int: String] = [:]
        for index in intervals.indices {
            guard let offset = boundaryOffset(index) else { continue }
            let text = intervals[index].message.trimmingCharacters(in: .whitespaces)
            if !text.isEmpty { messages[offset] = text }
        }
        screenVM.prealertMessages = messages
    }

    /// 이 구간이 끝나는 자리 = 끝나기 몇 초 전. 마지막 구간은 종료라 알림이 아니다(nil).
    private func boundaryOffset(_ index: Int) -> Int? {
        guard index < intervals.count - 1 else { return nil }
        let offset = intervalTotal - intervals.prefix(index + 1).map(\.seconds).reduce(0, +)
        return offset > 0 ? offset : nil
    }

    /// 줄을 옮기거나 지운 뒤에도 이름·대본이 제 구간에 남게 번호를 다시 매겨 적는다.
    private func applySectionText() {
        var names: [Int: String] = [:]
        var scripts: [Int: String] = [:]
        for (index, interval) in intervals.enumerated() {
            let name = interval.name.trimmingCharacters(in: .whitespaces)
            if !name.isEmpty { names[index] = name }
            if !interval.script.isEmpty { scripts[index] = interval.script }
        }
        screenVM.sectionNames = names
        screenVM.sectionScripts = scripts
    }

    /// 1분 아래는 10초씩, 그 위는 1분씩 — 짧은 구간도 맞출 수 있고 긴 구간은 몇 번이면 닿는다.
    private static func step(from seconds: Int, up: Bool) -> Int {
        if up { return seconds < 60 ? seconds + 10 : (seconds / 60 + 1) * 60 }
        if seconds <= 60 { return max(10, seconds - 10) }
        return seconds % 60 == 0 ? seconds - 60 : seconds / 60 * 60
    }

    private func intervalRow(index: Int, interval: Interval) -> some View {
        let binding = Binding<Int>(
            get: { intervals.first { $0.id == interval.id }?.seconds ?? interval.seconds },
            set: { newValue in
                if let i = intervals.firstIndex(where: { $0.id == interval.id }) { intervals[i].seconds = newValue }
            }
        )
        let name = Binding<String>(
            get: { intervals.first { $0.id == interval.id }?.name ?? "" },
            set: { newValue in
                if let i = intervals.firstIndex(where: { $0.id == interval.id }) { intervals[i].name = newValue }
            }
        )
        let message = Binding<String>(
            get: { intervals.first { $0.id == interval.id }?.message ?? "" },
            set: { newValue in
                if let i = intervals.firstIndex(where: { $0.id == interval.id }) { intervals[i].message = newValue }
            }
        )
        return VStack(alignment: .leading, spacing: DSSpacing.sm) {
            intervalHeader(index: index, name: name, length: binding)
            // 구간이 끝나며 울리는 말 — 기본 문구가 자리표시로 보이고, 적으면 그 말이 나간다.
            if !isSession, let offset = boundaryOffset(index) {
                HStack(spacing: DSSpacing.md) {
                    Image(systemName: "bell.fill")
                        .font(.caption)
                        .foregroundStyle(SectionPalette.color(index).onGlass)
                        .frame(width: 12)
                        .accessibilityHidden(true)
                    TextField(Timer.prealertMessage(for: offset, custom: [:]), text: message)
                        .font(.body)
                        .submitLabel(.done)
                        .accessibilityLabel(Text("Pre-alert Message"))
                }
            }
        }
    }

    private func intervalHeader(index: Int, name: Binding<String>, length binding: Binding<Int>) -> some View {
        HStack(spacing: DSSpacing.md) {
            Circle()
                .fill(SectionPalette.color(index))
                .frame(width: 12, height: 12)
            // 세션 모드는 그 자리에서 구간 이름을 적는다. 비워 두면 번호로 남는다.
            if isSession {
                TextField(String(localized: "Interval \(index + 1)"), text: name)
                    .font(.body)
                    .submitLabel(.next)
            } else {
                Text("Interval \(index + 1)")
                    .font(.body)
            }
            Spacer(minLength: DSSpacing.sm)
            lengthStepper(binding, index: index)
        }
        .accessibilityElement(children: .contain)
    }

    /// − 5:00 + . 숫자를 누르면 자주 쓰는 길이를 바로 고른다.
    private func lengthStepper(_ seconds: Binding<Int>, index: Int) -> some View {
        HStack(spacing: 2) {
            stepButton("minus", enabled: seconds.wrappedValue > 10) {
                seconds.wrappedValue = Self.step(from: seconds.wrappedValue, up: false)
            }
            Menu {
                ForEach(Self.presetSeconds, id: \.self) { preset in
                    Button(TimeMapper.durationText(preset)) { seconds.wrappedValue = preset }
                }
                Divider()
                // 1:45 처럼 초까지 — 위 길이와 − + 는 1분(1분 아래는 10초) 단위라 닿지 않는다.
                Button {
                    if let id = intervals.indices.contains(index) ? intervals[index].id : nil {
                        exactTarget = ExactTarget(id: id, index: index)
                    }
                } label: {
                    Label("Set exact length", systemImage: "clock")
                }
            } label: {
                Text(TimeMapper.clockText(seconds.wrappedValue))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 56)
                    .padding(.vertical, 6)
                    .background(Color.secondary.opacity(0.12), in: Capsule())
            }
            stepButton("plus", enabled: intervalTotal < TimeMapper.maxSeconds) {
                seconds.wrappedValue = Self.step(from: seconds.wrappedValue, up: true)
            }
        }
        .sensoryFeedback(.selection, trigger: seconds.wrappedValue)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Interval \(index + 1)"))
        .accessibilityValue(Text(TimeMapper.durationText(seconds.wrappedValue)))
        .accessibilityAdjustableAction { direction in
            seconds.wrappedValue = Self.step(from: seconds.wrappedValue, up: direction == .increment)
        }
    }

    private func stepButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .buttonRepeatBehavior(.enabled)
        .disabled(!enabled)
    }
}

/// 구간 하나의 길이를 분·초 휠로 고른다 — 1:45 처럼 초 단위까지.
private struct ExactLengthSheet: View {
    let title: Text
    let maxSeconds: Int
    let onDone: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int
    @State private var seconds: Int

    init(title: Text, seconds total: Int, maxSeconds: Int, onDone: @escaping (Int) -> Void) {
        self.title = title
        self.maxSeconds = max(1, maxSeconds)
        self.onDone = onDone
        self._minutes = State(initialValue: total / 60)
        self._seconds = State(initialValue: total % 60)
    }

    private var value: Int { minutes * 60 + seconds }
    private var isValid: Bool { value > 0 && value <= maxSeconds }

    var body: some View {
        NavigationStack {
            VStack(spacing: DSSpacing.md) {
                HStack(spacing: DSSpacing.lg) {
                    VStack {
                        Text("min").font(DSFont.callout).foregroundStyle(.secondary)
                        Picker("min", selection: $minutes) {
                            ForEach(0...TimeMapper.maxMinutes, id: \.self) { Text("\($0)").tag($0) }
                        }
                        .numberWheelStyle(height: 140)
                        .accessibilityLabel(String(localized: "Minutes"))
                    }
                    Text(":").font(.largeTitle).foregroundStyle(.secondary).accessibilityHidden(true)
                    VStack {
                        Text("sec").font(DSFont.callout).foregroundStyle(.secondary)
                        Picker("sec", selection: $seconds) {
                            ForEach(0..<60, id: \.self) { Text("\($0)").tag($0) }
                        }
                        .numberWheelStyle(height: 140)
                        .accessibilityLabel(String(localized: "Seconds"))
                    }
                }
                // 고를 수 있는 길이를 넘는 순간 살짝 흔들어 알린다.
                .leeoShake(trigger: value > maxSeconds, when: value > maxSeconds)
                if value > maxSeconds {
                    Text("Up to \(TimeMapper.maxMinutes) min in total")
                        .font(.body)
                        .foregroundStyle(DSColor.negativeSoft)
                }
            }
            .padding()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { onDone(value); dismiss() } label: { Image(systemName: "checkmark") }
                        .accessibilityLabel(Text("Done"))
                        .disabled(!isValid)
                }
            }
        }
        .presentationDetents([.height(320)])
    }
}
