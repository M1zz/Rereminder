//
//  TimerStatusIntents.swift
//  Rereminder
//
//  Siri · 단축어가 **앱을 열지 않고** 답하는 것들 — 남은 시간, 끝나는 시각, 대본 읽는 시간.
//  시작·정지처럼 화면이 필요한 일은 `TimerIntents.swift` · `OpenSavedSetupIntent` 가 맡는다.
//
//  남은 시간은 엔진이 앱 그룹에 적어 둔 상태(`TimerEngine.state` didSet)를 읽는다 — 홈 화면 위젯과 같은 값.
//  앱 전용 파일이다(위젯·워치에는 넣지 않는다).
//

import AppIntents
import CoreTransferable
import Foundation

// MARK: - 지금 타이머 상태 (순수 계산)

/// 엔진이 앱 그룹에 적어 둔 값으로 읽은 지금 상태.
struct SiriTimerStatus: Equatable {
    enum Phase: Equatable {
        case idle
        case running(end: Date, nextAlert: Date?)
        case paused(remaining: Int)
        case finished
    }

    let phase: Phase

    /// 남은 초(없거나 끝났으면 0)
    func remainingSeconds(now: Date = Date()) -> Int {
        switch phase {
        case .running(let end, _): return max(0, Int(end.timeIntervalSince(now).rounded(.up)))
        case .paused(let remaining): return max(0, remaining)
        case .idle, .finished: return 0
        }
    }

    /// 남은 분, 올림 — 단축어에 넘기는 값("30초 남음"을 0분이라 하지 않는다).
    func remainingMinutes(now: Date = Date()) -> Int {
        let seconds = remainingSeconds(now: now)
        return seconds / 60 + (seconds % 60 > 0 ? 1 : 0)
    }

    static let suiteName = "group.leeo.toki"

    static func read(from defaults: UserDefaults? = UserDefaults(suiteName: suiteName),
                     now: Date = Date()) -> SiriTimerStatus {
        guard let defaults else { return SiriTimerStatus(phase: .idle) }
        let isRunning = defaults.bool(forKey: "timerIsRunning")
        let isPaused = defaults.bool(forKey: "timerIsPaused")
        let endEpoch = defaults.double(forKey: "timerEndDate")

        if isPaused {
            // 멈춘 동안의 끝 시각은 멈추기 전 값이다 — 적어 둔 남은 시간을 믿는다(`TimerEngine.pausedRemainingKey`).
            let remaining = (defaults.object(forKey: TimerEngine.pausedRemainingKey) as? Double)
                ?? (endEpoch > 0 ? Date(timeIntervalSince1970: endEpoch).timeIntervalSince(now) : 0)
            guard remaining.isFinite, remaining > 0 else { return SiriTimerStatus(phase: .idle) }
            return SiriTimerStatus(phase: .paused(remaining: Int(min(remaining, 7 * 86_400).rounded())))
        }
        guard isRunning, endEpoch > 0 else { return SiriTimerStatus(phase: .idle) }
        let end = Date(timeIntervalSince1970: endEpoch)
        guard end > now else { return SiriTimerStatus(phase: .finished) }

        // 알림은 "끝나기 O초 전"이다. 반복 타이머는 엔진이 오프셋을 싣지 않으므로 비어 있다.
        let remaining = end.timeIntervalSince(now)
        let offsets = (defaults.array(forKey: "timerPrealertOffsets") as? [Int]) ?? []
        let next = offsets.filter { $0 > 0 && Double($0) < remaining }.max()
        return SiriTimerStatus(phase: .running(end: end, nextAlert: next.map { end.addingTimeInterval(-Double($0)) }))
    }
}

// MARK: - 남은 시간

/// "두번알림 얼마나 남았어?" — 남은 분을 돌려준다(다른 앱·단축어로 이어진다).
struct TimeLeftIntent: AppIntent {
    static let title: LocalizedStringResource = "Time left"
    static let description = IntentDescription("Tells how much time is left on the timer.")
    static var supportedModes: IntentModes { .background }

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let status = SiriTimerStatus.read()
        let left = TimeMapper.durationText(status.remainingSeconds())
        let message: String
        switch status.phase {
        case .idle:
            message = String(localized: "No timer is running.")
        case .finished:
            message = String(localized: "Time is up")
        case .paused:
            message = String(localized: "Paused with \(left) left.")
        case .running(_, let nextAlert?):
            let at = nextAlert.formatted(date: .omitted, time: .shortened)
            message = String(localized: "\(left) left. Next alert at \(at).")
        case .running(_, nil):
            message = String(localized: "\(left) left.")
        }
        return .result(value: status.remainingMinutes(), dialog: IntentDialog(stringLiteral: message))
    }
}

// MARK: - 끝나는 시각

/// "두번알림 언제 끝나?" — 끝나는 시각을 돌려준다(캘린더·메시지로 넘길 수 있다).
struct TimerEndTimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Timer end time"
    static let description = IntentDescription("Tells when the running timer ends.")
    static var supportedModes: IntentModes { .background }

    func perform() async throws -> some IntentResult & ReturnsValue<Date?> & ProvidesDialog {
        let status = SiriTimerStatus.read()
        switch status.phase {
        case .running(let end, _):
            let at = end.formatted(date: .omitted, time: .shortened)
            return .result(value: end, dialog: IntentDialog(stringLiteral: String(localized: "It ends at \(at).")))
        case .paused:
            let left = TimeMapper.durationText(status.remainingSeconds())
            return .result(value: nil, dialog: IntentDialog(stringLiteral: String(localized: "Paused with \(left) left.")))
        case .finished:
            return .result(value: nil, dialog: IntentDialog(stringLiteral: String(localized: "Time is up")))
        case .idle:
            return .result(value: nil, dialog: IntentDialog(stringLiteral: String(localized: "No timer is running.")))
        }
    }
}

// MARK: - 대본 읽는 시간

/// 다른 앱의 글(메모·문서)을 받아 소리 내어 읽는 데 걸리는 시간을 어림한다 — 대본 시트의 그 계산(`ScriptTiming`).
/// 대본은 세션 모드(Pro) 기능이라 Pro 에서만 답한다.
struct ScriptReadingTimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Reading time"
    static let description = IntentDescription("Estimates how long a script takes to read aloud.")
    static var supportedModes: IntentModes { .background }

    @Parameter(title: "Script", inputOptions: String.IntentInputOptions(multiline: true),
               requestValueDialog: IntentDialog("What should I time?"))
    var script: String

    static var parameterSummary: some ParameterSummary {
        Summary("Reading time of \(\.$script)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        guard StoreManager.isProUser || FreeUse.isActive else {
            return .result(value: 0, dialog: IntentDialog(stringLiteral: String(localized: "Reading time is part of Pro.")))
        }
        let seconds = ScriptTiming.seconds(for: script)
        let text = TimeMapper.durationText(seconds)
        return .result(value: seconds, dialog: IntentDialog(stringLiteral: String(localized: "About \(text) to read aloud.")))
    }
}

// MARK: - 저장한 설정을 글로 넘기기

extension SavedSetupEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { "\($0.name) · \($0.durationText)" }
    }
}
