//
//  TimerScreenViewModel.swift
//  Rereminder
//
//  Created by xa on 8/27/25.
//
//  리팩토링: AngleCalculator, TimerConfigService 분리
//  Watch 콜백은 여기서만 관리 (TimerViewModel 중복 제거)
//

import Combine
import Foundation
import SwiftData
import SwiftUI
import UserNotifications

enum AppMode: String, CaseIterable {
    case timer, presentation
}

@MainActor
final class TimerScreenViewModel: ObservableObject {
    /// 앱을 갓 설치했을 때의 타이머 설정.
    /// 초기화 버튼이 되돌리는 기준점이자 "사용자가 아직 아무것도 안 바꿨다"의 판정 기준이라,
    /// 아래 `@Published` 초기값들도 전부 여기서 가져온다. **정의는 이 한 곳뿐이어야 한다.**
    enum DefaultSetup {
        /// 10분
        static let mainSeconds = 600
        /// 종료 3분 전·1분 전 두 개. 하나뿐이면 "끝나기 전에 **여러 번**"이 처음 화면에서 안 보인다.
        static let offsets: Set<Int> = [180, 60]
    }

    /// 흰 핸들을 끄는 동안 붙잡아 둔 한 바퀴 길이. 끄는 중에 원이 바뀌면 손가락 밑에서 핸들이 튄다.
    @Published private(set) var heldDialLapSeconds: Int?
    /// 끄는 동안 손끝을 그대로 따라가는 각도. 10분 원은 10초가 6°라, 스냅된 값만 그리면 핸들이 뚝뚝 끊긴다.
    @Published private(set) var liveDialAngle: Double?

    @Published var mainMinutes: Int = DefaultSetup.mainSeconds / 60
    @Published var mainSeconds: Int = DefaultSetup.mainSeconds % 60
    @Published var selectedOffsets: Set<Int> = DefaultSetup.offsets {
        didSet { sortedOffsetsDesc = selectedOffsets.sorted(by: >) }
    }
    private(set) var sortedOffsetsDesc: [Int] = DefaultSetup.offsets.sorted(by: >)
    @Published private(set) var configuredMainSeconds: Int = DefaultSetup.mainSeconds
    /// 링을 몇 번 돌리나(`RoundSchedule`). 1 이면 반복 없음. 시간 입력 시트에서 고른다.
    @Published var rounds: Int = 1
    @Published var showTimerAlert: Bool = false
    @Published var prealertMessages: [Int: String] = [:]
    @Published var finishMessage: String = ""
    @Published var showPermissionWarning: Bool = false

    // MARK: - Presentation Mode
    @Published var currentMode: AppMode = .timer
    @Published var presentationSections: [PresentationSection] = []
    /// 파생 구간의 사용자 지정 이름 (구간 인덱스 → 이름, 비어있으면 placeholder 사용)
    @Published var sectionNames: [Int: String] = [:] { didSet { persistSectionText() } }
    /// 구간별 대본·메모 (구간 인덱스 → 글). 발표 중 화면에 그 구간의 글이 뜬다.
    /// 이름과 같은 방식으로 **구간 번호에 매단다** — 알림을 옮기면 구간이 다시 나뉘므로,
    /// 글도 그 번호를 따라간다(구간을 지우면 그 번호의 글은 화면에서 사라진다).
    @Published var sectionScripts: [Int: String] = [:] { didSet { persistSectionText() } }

    let timerVM: TimerViewModel
    let configService = TimerConfigService()
    var showToast: ((String) -> Void)?

    private var bag = Set<AnyCancellable>()
    /// 알림 권한 경고를 이번 실행에 이미 띄웠나 (`holdForPermissionWarning`).
    private var didWarnAboutPermission = false
    private var startAfterPermissionWarning: (() -> Void)?

    // MARK: - Init

    init(timerVM: TimerViewModel? = nil) {
        let vm = timerVM ?? TimerViewModel()
        self.timerVM = vm

        vm.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &bag)

        restoreSectionText()
        // 구간 이름·대본은 내 다른 기기와 맞춘다(`SectionTextSync`) — 받은 글은 여기서 적용한다.
        let sync = SectionTextSync.shared
        sync.currentText = { [weak self] in
            SectionTextSync.Text(names: self?.sectionNames ?? [:], scripts: self?.sectionScripts ?? [:])
        }
        sync.onRemoteText = { [weak self] text in self?.applyRemoteSectionText(text) }
        sync.reconcile()

        vm.onTimerFinish = { [weak self] in
            self?.showTimerAlert = true
        }

        // Watch 콜백은 여기서만 등록 (TimerViewModel에서는 제거됨)
        setupWatchConnectivity()

        // iCloud KVS 기반 기기 간(iPhone ↔ Mac) 동기화 콜백
        setupCloudSync()

        observeCurrentSetup()
    }

    // MARK: - Watch Connectivity (단일 진입점)

    /// 워치에서 받아 온 타이머가 워치에서 시작된 시각(워치가 보낸 값). 늦게 온 정지가 같은 타이머인지 가른다.
    private var watchTimerStartedAt: TimeInterval?

    private func setupWatchConnectivity() {
        let connectivity = WatchConnectivityManager.shared

        connectivity.onTimerStart = { [weak self] syncData in
            guard let self = self else { return }
            let mainSeconds = Int(syncData.duration)
            // ⚠️ `timerVM.start()` 로 걸지 말 것 — 아이폰이 이 타이머의 주인(`.primary`)이 되어
            //    "손목 먼저, 30초 뒤 폰 합류" 순서가 깨지고 AlarmKit 알람까지 곧바로 울린다.
            self.applyCloudUIFields(mainSeconds: mainSeconds, offsets: syncData.prealertOffsets)
            self.watchTimerStartedAt = syncData.timestamp
            self.timerVM.applyWatchRunning(
                mainSeconds: mainSeconds,
                prealertOffsets: syncData.prealertOffsets,
                endDate: syncData.endDate()
            )
            self.showToast?(String(localized: "⌚️ Timer started from Watch"))
        }

        connectivity.onTimerPause = { [weak self] in
            self?.timerVM.pause()
            self?.showToast?(String(localized: "⌚️ Paused from Watch"))
        }

        connectivity.onTimerResume = { [weak self] in
            self?.timerVM.resume()
            self?.showToast?(String(localized: "⌚️ Resumed from Watch"))
        }

        connectivity.onTimerStop = { [weak self] in
            self?.timerVM.stop(fromWatch: true)
            self?.showToast?(String(localized: "⌚️ Stopped from Watch"))
        }

        // 연결이 끊긴 채 워치에서 정지하면 즉시 메시지는 버려지고 대기열로 늦게 온다.
        // ⚠️ **그 워치 타이머를 지금도 따라 돌리고 있을 때만** 멈춘다 — 이 기기에서 건 타이머나
        //    그 뒤에 받은 다른 타이머를 늦게 온 정지가 멈추면 안 된다. 확실하지 않으면 아무것도 하지 않는다.
        connectivity.onQueuedTimerStop = { [weak self] timerStart in
            guard let self, self.timerVM.followsWatchTimer,
                  let started = self.watchTimerStartedAt, abs(started - timerStart) < 5 else { return }
            self.timerVM.stop(fromWatch: true)
            self.showToast?(String(localized: "⌚️ Stopped from Watch"))
        }
    }

    // MARK: - Cloud Sync (iPhone ↔ Mac, 단일 진입점)

    private func setupCloudSync() {
        // 화면 없이 알림만 깔아 둔 엔진이 있으면 물러난다 — 이제 이 화면의 엔진이 같은 타이머를 이어 돈다.
        CloudTimerRelay.shared.screenDidAppear()
        CloudTimerSyncManager.shared.onRemoteSnapshot = { [weak self] snapshot in
            guard let self = self else { return }
            let device = snapshot.sourceDeviceName

            switch snapshot.state {
            case .running:
                guard let endDate = snapshot.endDate else { return }
                // 이미 같은 타이머를 실행 중이면 무시 (중복 적용 방지)
                if self.timerVM.state == .running,
                   let localEnd = self.timerVM.engine.endDate,
                   abs(localEnd.timeIntervalSince(endDate)) < 1.0 { return }

                self.applyCloudUIFields(mainSeconds: snapshot.mainSeconds, offsets: snapshot.prealertOffsets)
                self.timerVM.applyCloudRunning(
                    mainSeconds: snapshot.mainSeconds,
                    prealertOffsets: snapshot.prealertOffsets,
                    name: snapshot.name,
                    endDate: endDate
                )
                self.showToast?(String(localized: "☁️ Timer synced from \(device)"))

            case .paused:
                guard snapshot.mainSeconds > 0 else { return }
                self.applyCloudUIFields(mainSeconds: snapshot.mainSeconds, offsets: snapshot.prealertOffsets)
                self.timerVM.applyCloudPause(
                    mainSeconds: snapshot.mainSeconds,
                    prealertOffsets: snapshot.prealertOffsets,
                    name: snapshot.name,
                    remaining: snapshot.remaining
                )
                self.showToast?(String(localized: "☁️ Paused from \(device)"))

            case .idle:
                guard self.timerVM.state != .idle else { return }
                self.timerVM.applyCloudStop()
                self.showToast?(String(localized: "☁️ Stopped from \(device)"))
            }
        }
    }

    private func applyCloudUIFields(mainSeconds sec: Int, offsets: [Int]) {
        mainMinutes = sec / 60
        mainSeconds = sec % 60
        configuredMainSeconds = sec
        selectedOffsets = Set(offsets)
    }

    // MARK: - 예약 시작 (ScheduledStart)

    /// 걸어 둔 예약 — 원 아래 한 줄이 이것을 그린다. 저장된 값을 그대로 읽는다:
    /// 손으로 다른 타이머를 걸면 `TimerViewModel.start` 가 예약을 치우는데, 사본을 들고 있으면 줄이 남았다.
    var scheduledStart: ScheduledStart? {
        _ = scheduleRevision
        return ScheduledStart.current
    }
    /// 예약을 바꾸면 올려 화면을 다시 그리게 한다.
    @Published private var scheduleRevision = 0
    /// 앱이 앞에 있는 채로 그 시각이 되면 이어받는다.
    private var scheduledStartWork: DispatchWorkItem?

    /// 지금 다이얼의 설정을 `date` 에 시작하도록 예약한다. 알림은 지금 미리 깐다.
    func scheduleStart(at date: Date) {
        guard state == .idle || state == .finished, date > Date() else { return }
        if state == .finished { timerVM.stop() }
        justConfigure(save: false, toast: false)
        let mainSec = configuredMainSeconds
        let value = ScheduledStart(startAt: date,
                                   mainSeconds: mainSec,
                                   offsets: selectedOffsets.filter { $0 > 0 && $0 < mainSec }.sorted(),
                                   rounds: max(1, rounds))
        ScheduledStart.save(value)
        scheduleRevision += 1
        timerVM.engine.scheduleAhead(startAt: date)
        armScheduledStart(value)
        showToast?(String(localized: "Scheduled for \(date.formatted(date: .abbreviated, time: .shortened))"))
        ActivityReporter.log("scheduled_start_set")
    }

    func cancelScheduledStart() {
        guard scheduledStart != nil else { return }
        ScheduledStart.clear()
        scheduleRevision += 1
        scheduledStartWork?.cancel()
        // 대기 중일 때만 걷는다 — 돌고 있는 타이머의 알림은 이것과 상관없다.
        if state == .idle || state == .finished { timerVM.engine.cancelPendingNotifications() }
        showToast?(String(localized: "Schedule cancelled"))
    }

    /// 예약한 시각이 지났으면 그 시각부터 돈 타이머로 이어받는다. 앱을 열 때·앞으로 올 때·그 시각이 될 때 부른다.
    func adoptScheduledStartIfDue() {
        guard let value = ScheduledStart.current else { return }
        switch value.phase() {
        case .upcoming:
            armScheduledStart(value)
        case .over:
            ScheduledStart.clear()
            scheduleRevision += 1
        case .running:
            ScheduledStart.clear()
            scheduleRevision += 1
            // 다른 타이머가 이미 돌고 있으면 덮지 않는다(그 타이머가 걸리며 예약은 이미 물러났어야 한다).
            guard state == .idle || state == .finished else { return }
            if state == .finished { timerVM.stop() }
            mainMinutes = value.mainSeconds / 60
            mainSeconds = value.mainSeconds % 60
            selectedOffsets = Set(value.offsets)
            rounds = value.rounds
            justConfigure(save: false, toast: false)
            timerVM.start(startedAt: value.startAt)
            showToast?(String(localized: "Your scheduled timer has started"))
        }
    }

    private func armScheduledStart(_ value: ScheduledStart) {
        scheduledStartWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.adoptScheduledStartIfDue() }
        scheduledStartWork = work
        let delay = max(0, value.startAt.timeIntervalSinceNow)
        // 몇 주 뒤의 예약에 타이머를 거는 것은 의미가 없다 — 앱이 앞에 있는 하루 안쪽만 건다(나머지는 열 때 이어받는다).
        guard delay < 86_400 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: - Cold Launch Restore

    /// 앱 시작 시 타이머 상태 복원 시도
    func restoreTimerIfNeeded() {
        guard timerVM.state == .idle else { return }

        if timerVM.restoreIfNeeded() {
            // 복원 성공 — UI 상태 동기화
            if let cfg = timerVM.engine.config {
                let mainSec = Int(cfg.mainDuration)
                mainMinutes = mainSec / 60
                mainSeconds = mainSec % 60
                configuredMainSeconds = mainSec
                selectedOffsets = Set(cfg.prealertOffsetsSec.map { Int($0) })
            }
        }

        // KVS는 앱을 깨우지 못하므로, 다른 기기의 마지막 상태를 여기서 반영
        // (다른 기기에서 시작/정지된 타이머가 로컬 복원 결과를 덮어쓴다)
        CloudTimerSyncManager.shared.applyStoredSnapshotIfNeeded()
        // 예약한 시각이 지나 있으면 그 시각부터 돈 타이머로 이어받는다(다른 기기 상태보다 뒤 — 그쪽이 돌고 있으면 덮지 않는다).
        adoptScheduledStartIfDue()
        // CloudKit 쪽이 KVS 보다 먼저 닿아 있을 수 있다(푸시를 놓쳤거나 KVS 가 늦을 때). 같은 판정을 거치므로 겹치지 않는다.
        Task { await CloudTimerRelay.shared.fetchAndApply() }
    }

    // MARK: - Context

    func attachContext(_ ctx: ModelContext) {
        configService.attachContext(ctx)
    }

    func seedTemplatesIfNeeded() {
        // 백지로 시작하는 사람에게는 칩을 심지 않는다 — 자기가 저장한 것만 보인다.
        guard !BlankStart.isNewInstall else { return }
        configService.seedIfNeeded()
    }

    // MARK: - Computed State

    var state: TimerState { timerVM.state }
    var remaining: TimeInterval { timerVM.remaining }

    /// 다음 알림까지 남은 시간 텍스트
    var nextAlertText: String {
        guard state == .running || state == .overtime else { return "" }
        let remaining = timerVM.remaining
        if remaining < 0 { return "" }

        let upcomingAlerts = sortedOffsetsDesc
            .filter { Double($0) < remaining }

        if let nextAlert = upcomingAlerts.first {
            let timeUntilNext = remaining - Double(nextAlert)
            let minutes = Int(timeUntilNext) / 60
            let seconds = Int(timeUntilNext) % 60
            let alertLabel = nextAlert < 60
                ? String(localized: "\(nextAlert) sec")
                : String(localized: "\(nextAlert / 60) min")

            if minutes > 0 {
                return String(localized: "Next: \(alertLabel) alert (\(minutes) min \(seconds) sec left)")
            } else {
                return String(localized: "Next: \(alertLabel) alert (\(seconds) sec left)")
            }
        } else {
            let minutes = Int(remaining) / 60
            let seconds = Int(remaining) % 60
            if minutes > 0 {
                return String(localized: "Next: End alert (\(minutes) min \(seconds) sec left)")
            } else if seconds > 0 {
                return String(localized: "Next: End alert (\(seconds) sec left)")
            }
            return ""
        }
    }

    // MARK: - Timer Actions

    func initialConfiguration() {
        justConfigure(save: false, toast: false)
    }

    func applyCurrentSettings() {
        justConfigure(save: true, toast: true)
    }

    func cancel() {
        showToast?(String(localized: "Cancel"))
        timerVM.stop()
        justConfigure(save: false, toast: false)
    }

    func apply(template t: Timer) {
        timerVM.configure(from: t)
        configuredMainSeconds = t.mainSeconds
        mainMinutes = max(0, t.mainSeconds) / 60
        mainSeconds = max(0, t.mainSeconds) % 60
        selectedOffsets = Set(t.prealertOffsetsSec)
        prealertMessages = t.prealertMessages
        finishMessage = t.finishMessage ?? ""
        rounds = t.rounds
        applySectionText(from: t)
        persistLastUsedConfig(mainSec: t.mainSeconds, offsets: t.prealertOffsetsSec)
        showTemplateApplyToast(for: t)
        if holdForPermissionWarning(then: { [weak self] in self?.timerVM.start() }) { return }
        timerVM.start()
    }

    func start() {
        if holdForPermissionWarning(then: { [weak self] in self?.start() }) { return }
        showToast?(String(localized: "Start"))
        timerVM.start()
        ActivityReporter.log("timer_start")
        // "이 설정 자주 쓰시네요, 저장해 둘까요?" 팁의 노출 조건
        FeatureTips.donateTimerStarted()
    }

    func pause() {
        showToast?(String(localized: "Pause"))
        timerVM.pause()
    }

    func resume() {
        showToast?(String(localized: "Resume"))
        timerVM.resume()
    }

    // MARK: - Formatting (delegates to TimeMapper)

    func timeString(from interval: TimeInterval) -> String {
        TimeMapper.formatRemaining(interval)
    }

    func showTemplateApplyToast(for template: Timer) {
        showToast?(appliedMessage(mainSec: template.mainSeconds, offsets: template.prealertOffsetsSec))
    }

    // MARK: - Internal Configure

    // MARK: - Template Quick Bar (다이얼 아래 저장·템플릿 칩)

    /// 현재 다이얼 설정을 저장 규칙과 동일하게 정규화한 값
    var normalizedCurrentConfig: (mainSec: Int, offsets: [Int]) {
        let secPart = max(0, min(59, mainSeconds))
        let mainSec = max(0, mainMinutes) * 60 + secPart
        let offsets = Array(selectedOffsets.filter { $0 > 0 && $0 < mainSec }).sorted()
        return (mainSec, offsets)
    }

    /// 사용자가 아직 아무것도 손대지 않은 상태 — 갓 설치했을 때 그대로다.
    /// 이때는 저장할 것도 되돌릴 것도 없으므로 저장·초기화 버튼을 둘 다 숨긴다.
    var isAtDefaultSetup: Bool {
        let cfg = normalizedCurrentConfig
        return cfg.mainSec == DefaultSetup.mainSeconds
            && Set(cfg.offsets) == DefaultSetup.offsets
            && prealertMessages.isEmpty
            && finishMessage.isEmpty
            && rounds == 1
    }

    /// 다이얼을 갓 설치했을 때의 설정으로 되돌린다.
    /// 저장해 둔 템플릿·기록은 건드리지 않는다 — 되돌리는 건 지금 화면의 설정뿐이다.
    func resetToDefaultSetup() {
        mainMinutes = DefaultSetup.mainSeconds / 60
        mainSeconds = DefaultSetup.mainSeconds % 60
        selectedOffsets = DefaultSetup.offsets
        prealertMessages = [:]
        finishMessage = ""
        rounds = 1
        sectionNames = [:]
        sectionScripts = [:]
        initialConfiguration()
        // 다시 켰을 때 되살아나지 않도록 "마지막 사용 설정"도 기본값으로 덮는다
        persistLastUsedConfig(
            mainSec: DefaultSetup.mainSeconds,
            offsets: DefaultSetup.offsets.sorted()
        )
        showToast?(String(localized: "Reset to the default timer"))
    }

    /// 현재 설정을 템플릿으로 저장한다 (타이머 시작 없음)
    ///
    /// ⚠️ 저장이 실제로 됐을 때만 "저장됨"이라고 말한다. 결과와 상관없이 토스트를 띄우면
    ///    저장이 안 된 순간에도 됐다고 말하게 되고, 그건 "템플릿이 저장되지 않는다"는 제보가
    ///    원인을 찾기 어려워지는 이유가 된다.
    var onTemplateSaved: (() -> Void)?
    /// 방금 탭해서 지운 알림. 잠깐 되돌리기를 보여 준다(`DialAlertLine`).
    @Published var justRemovedAlert: Int?
    /// 방금 링을 두 번 눌러 더한 알림. 더하는 법을 알았으니 그 안내를 거둔다(`DialAlertLine`).
    @Published var lastAddedAlert: Int?

    func saveCurrentAsTemplate() {
        let cfg = normalizedCurrentConfig
        guard cfg.mainSec > 0 else { return }
        let saved = configService.saveIfNeeded(
            mainSec: cfg.mainSec,
            offsets: cfg.offsets,
            prealertMessages: prealertMessages,
            finishMessage: finishMessage.isEmpty ? nil : finishMessage,
            sectionsData: currentSectionsData,
            rounds: rounds
        )
        guard saved else { return }
        showToast?(String(localized: "Template saved"))
        onTemplateSaved?()
    }

    /// 템플릿 설정만 다이얼에 반영한다 (apply(template:)와 달리 시작하지 않음)
    func load(template t: Timer) {
        mainMinutes = max(0, t.mainSeconds) / 60
        mainSeconds = max(0, t.mainSeconds) % 60
        selectedOffsets = Set(t.prealertOffsetsSec)
        prealertMessages = t.prealertMessages
        finishMessage = t.finishMessage ?? ""
        rounds = t.rounds
        applySectionText(from: t)
        initialConfiguration()
    }

    /// 반복 감지가 권한 설정을 다이얼에 올린다(시작하지는 않는다).
    ///
    /// `load(template:)` 과 달리 문구는 건드리지 않는다 — `RepeatDetector` 의 지문은 시간과 알림
    /// 지점만 담으므로, 문구까지 덮으면 사용자가 써 둔 말을 근거 없이 지우게 된다.
    func applyRepeatConfig(mainSec: Int, offsets: [Int], toast: Bool = true) {
        guard mainSec > 0 else { return }
        mainMinutes = mainSec / 60
        mainSeconds = mainSec % 60
        selectedOffsets = Set(offsets.filter { $0 > 0 && $0 < mainSec })
        initialConfiguration()
        if toast { showToast?(String(localized: "Set up your usual timer")) }
    }

    // MARK: - 대본에 시간 맞추기 (ScriptTiming)

    /// 지금 구간 길이들(먼저 지나가는 것부터)
    var sectionLengths: [Int] {
        IntervalList.lengths(total: mainMinutes * 60 + mainSeconds, offsets: selectedOffsets)
    }

    /// 구간 하나의 길이를 바꾼다 — 나머지 구간은 그대로, 총 시간이 그만큼 늘거나 준다.
    /// - Returns: 상한(`TimeMapper.maxSeconds`)을 넘어 못 바꿨으면 false
    @discardableResult
    func setSectionLength(index: Int, seconds: Int) -> Bool {
        var lengths = sectionLengths
        guard lengths.indices.contains(index), seconds > 0 else { return false }
        lengths[index] = seconds
        return applySectionLengths(lengths)
    }

    /// 대본이 있는 구간을 전부 대본 읽는 시간에 맞춘다. 대본이 없는 구간은 그대로.
    /// - Returns: 바꾼 구간 수. 상한을 넘으면 0(아무것도 바꾸지 않는다).
    @discardableResult
    func fitSectionsToScripts() -> Int {
        var lengths = sectionLengths
        var changed = 0
        for index in lengths.indices {
            guard let fitted = ScriptTiming.fittedLength(for: sectionScripts[index] ?? ""),
                  fitted != lengths[index] else { continue }
            lengths[index] = fitted
            changed += 1
        }
        guard changed > 0, applySectionLengths(lengths) else { return 0 }
        ActivityReporter.log("script_fit_all")
        return changed
    }

    private func applySectionLengths(_ lengths: [Int]) -> Bool {
        guard let setup = IntervalList.setup(from: lengths) else {
            showToast?(String(localized: "Up to \(TimeMapper.maxMinutes) min in total"))
            return false
        }
        applyRepeatConfig(mainSec: setup.total, offsets: Array(setup.offsets), toast: false)
        return true
    }

    /// 구간 길이 한 회와 반복 횟수를 다이얼에 올린다. 걸지는 않는다.
    @discardableResult
    func loadRounds(lengths: [Int], rounds count: Int) -> Bool {
        guard let setup = IntervalList.setup(from: lengths) else { return false }
        rounds = count
        // 앞서 쓰던 구간 이름·대본은 이 설정의 것이 아니다 — 템플릿을 불러올 때처럼 갈아 끼운다.
        sectionNames = [:]
        sectionScripts = [:]
        applyRepeatConfig(mainSec: setup.total, offsets: Array(setup.offsets), toast: false)
        return true
    }

    /// 포모도로(`Pomodoro`)를 다이얼에 올리고 바로 건다 — 메뉴 막대·시작 버튼 메뉴에서 고를 때.
    func startPomodoro() {
        guard loadRounds(lengths: Pomodoro.lengths, rounds: Pomodoro.rounds) else { return }
        ActivityReporter.log("pomodoro_started")
        start()
    }

    // MARK: - 구간 이름·대본 (사용자가 쓴 글)

    /// ⚠️ 구간 이름·대본은 사용자가 쓴 글이다. 예전에는 메모리에만 있어 앱을 다시 열면 사라졌고,
    ///    🔖 로 저장해도 템플릿에 실리지 않아 불러와도 비어 있었다 — "대본이 저장 안 된다".
    ///    고치는 즉시 남기고, 실행할 때 되살리고, 템플릿에도 싣는다.
    private static let sectionTextKey = "rereminder.sectionText.v1"

    private struct SectionText: Codable {
        let names: [Int: String]
        let scripts: [Int: String]
    }

    private func persistSectionText() {
        guard !isRestoringSectionText else { return }
        let text = SectionText(names: sectionNames, scripts: sectionScripts)
        if let data = try? JSONEncoder().encode(text) {
            Self.lastUsedDefaults.set(data, forKey: Self.sectionTextKey)
        }
        SectionTextSync.shared.localDidChange()
    }

    /// 다른 기기에서 고친 구간 이름·대본을 받는다. 기기에 남기되 다시 올리지는 않는다(되돌아 올라가면 핑퐁이 된다).
    private func applyRemoteSectionText(_ text: SectionTextSync.Text) {
        isRestoringSectionText = true
        sectionNames = text.names
        sectionScripts = text.scripts
        isRestoringSectionText = false
        if let data = try? JSONEncoder().encode(SectionText(names: text.names, scripts: text.scripts)) {
            Self.lastUsedDefaults.set(data, forKey: Self.sectionTextKey)
        }
    }

    private var isRestoringSectionText = false

    private func restoreSectionText() {
        guard let data = Self.lastUsedDefaults.data(forKey: Self.sectionTextKey),
              let text = try? JSONDecoder().decode(SectionText.self, from: data) else { return }
        isRestoringSectionText = true
        sectionNames = text.names
        sectionScripts = text.scripts
        isRestoringSectionText = false
    }

    /// 지금 구간 이름·대본을 템플릿에 실을 모양. 아무것도 안 썼으면 nil.
    private var currentSectionsData: Data? {
        let hasText = (Array(sectionNames.values) + Array(sectionScripts.values))
            .contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard hasText else { return nil }
        syncSectionsFromAlerts()
        return try? JSONEncoder().encode(presentationSections)
    }

    /// 템플릿에 실린 구간 이름·대본을 되살린다. 실린 게 없으면 지금 글을 그대로 둔다.
    private func applySectionText(from t: Timer) {
        let sections = t.sections
        guard !sections.isEmpty else { return }
        var names: [Int: String] = [:]
        var scripts: [Int: String] = [:]
        for (i, section) in sections.enumerated() {
            if section.name != String(localized: "Section \(i + 1)") { names[i] = section.name }
            if !section.script.isEmpty { scripts[i] = section.script }
        }
        sectionNames = names
        sectionScripts = scripts
    }

    // MARK: - Last Used Config (재실행 시 다이얼 복원)

    private static let lastUsedConfigKey = "rereminder.lastUsedConfig.v1"
    private var didRestoreLastUsedConfig = false

    /// 마지막 사용 설정을 담는 저장소.
    /// ⚠️ 테스트가 기기에 남아 있는 실제 설정에 휘둘리지 않도록 갈아끼울 수 있게 둔다
    ///    (TrialCounter.defaults 와 같은 방식). 앱에서는 항상 standard 다.
    static var lastUsedDefaults: UserDefaults = .standard

    private struct LastUsedConfig: Codable {
        let mainSeconds: Int
        let offsets: [Int]
        let prealertMessages: [Int: String]
        let finishMessage: String
        /// 옛 기록에는 없다(nil = 반복 없음)
        var rounds: Int?
    }

    /// 마지막으로 쓴 설정(시간 + 알림 지점). **무료에서도 읽을 수 있다** — 복원은 하지 않지만
    /// "지난번엔 이랬어요"라고 말해 주고(`RememberPitch`), 반복 감지도 이 값으로 판단한다.
    /// (무료는 콜드 런치에 다이얼이 기본값이라, 다이얼로 판단하면 반복이 영영 잡히지 않는다.)
    var lastUsedSetup: RepeatDetector.Config? {
        guard let data = Self.lastUsedDefaults.data(forKey: Self.lastUsedConfigKey),
              let cfg = try? JSONDecoder().decode(LastUsedConfig.self, from: data),
              cfg.mainSeconds > 0 else { return nil }
        return RepeatDetector.Config(mainSec: cfg.mainSeconds, offsets: cfg.offsets)
    }

    /// 무료 사용자에게 다이얼 아래에 띄우는 "지난번엔 이랬어요" 한 줄. nil 이면 서지 않는다.
    /// 띄울지는 `TimerUnifiedView` 가 다른 안내와 견줘 정한다(`RememberPitch.recallLine`).
    @Published var rememberRecall: RepeatDetector.Config?

    /// 기본값으로 돌아간 다이얼을 **손으로 지난번 설정에 다시 맞춘** 무료 사용자에게 띄우는 한 줄.
    /// 다이얼이 그 설정에서 벗어나면 화면에서 물러난다(`TimerMainView`).
    @Published var rememberReentry: RepeatDetector.Config?

    private func persistLastUsedConfig(mainSec: Int, offsets: [Int]) {
        let cfg = LastUsedConfig(
            mainSeconds: mainSec,
            offsets: offsets,
            prealertMessages: prealertMessages,
            finishMessage: finishMessage,
            rounds: rounds
        )
        if let data = try? JSONEncoder().encode(cfg) {
            Self.lastUsedDefaults.set(data, forKey: Self.lastUsedConfigKey)
        }
        // 시작한 설정이 곧 지금 화면의 설정이다 — 아래 "맞춰 둔 설정"도 같이 맞춘다(옛 값이 시작한 것을 덮지 않게).
        persistCurrentSetup()
        // 손목 목록 맨 위의 "아이폰 다이얼"(`PhoneSetups`)
        QuickStartPublisher.updateCurrentDial(mainSeconds: mainSec, offsets: offsets, rounds: rounds)
    }

    // MARK: - 맞춰 둔 설정 (시작하지 않아도 다시 켜면 돌아온다)

    /// 화면에 맞춰 둔 설정(시간 · 알림 · 문구 · 반복 · 모드). 시작하지 않고 껐어도 다음에 그대로 연다(QA-S1).
    /// ⚠️ "마지막으로 **시작한** 설정"(`lastUsedConfigKey`)과 따로 둔다 — 반복 감지 · "지난번엔 이랬어요"는
    ///    실제로 쓴 설정만 봐야 한다. 맞추다 만 값까지 "썼다"고 세면 안 된다.
    private static let currentSetupKey = "rereminder.currentSetup.v1"

    private struct CurrentSetup: Codable {
        let config: LastUsedConfig
        let mode: String
    }

    /// 화면 값이 바뀌면 잠깐 멈춘 뒤 한 번만 적는다 — 다이얼을 끄는 동안 매 프레임 쓰지 않는다.
    private func observeCurrentSetup() {
        let changes: [AnyPublisher<Void, Never>] = [
            $mainMinutes.map { _ in }.eraseToAnyPublisher(),
            $mainSeconds.map { _ in }.eraseToAnyPublisher(),
            $selectedOffsets.map { _ in }.eraseToAnyPublisher(),
            $prealertMessages.map { _ in }.eraseToAnyPublisher(),
            $finishMessage.map { _ in }.eraseToAnyPublisher(),
            $rounds.map { _ in }.eraseToAnyPublisher(),
            $currentMode.map { _ in }.eraseToAnyPublisher(),
        ]
        Publishers.MergeMany(changes)
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] in
                // 복원 전에는 적지 않는다 — 갓 만든 기본값이 저장해 둔 설정을 덮는다.
                guard let self, self.didRestoreLastUsedConfig else { return }
                self.persistCurrentSetup()
            }
            .store(in: &bag)
    }

    private func persistCurrentSetup() {
        let cfg = normalizedCurrentConfig
        let setup = CurrentSetup(
            config: LastUsedConfig(mainSeconds: cfg.mainSec, offsets: cfg.offsets,
                                   prealertMessages: prealertMessages, finishMessage: finishMessage,
                                   rounds: rounds),
            mode: currentMode.rawValue
        )
        if let data = try? JSONEncoder().encode(setup) {
            Self.lastUsedDefaults.set(data, forKey: Self.currentSetupKey)
        }
    }

    /// 앱 시작 시 맞춰 둔 설정을 다이얼에 복원한다 (타이머 시작은 하지 않음).
    /// 맞춰 둔 것이 없으면(옛 버전에서 올라왔을 때) 마지막으로 시작한 설정을 쓴다.
    /// 실행 중 타이머 복원(restoreTimerIfNeeded)이 성공했으면 건드리지 않는다.
    ///
    /// ⚠️ **누구에게나 복원한다.** 어제 쓰던 설정이 사라지면 제한이 아니라 고장으로 읽힌다.
    ///    이 함수는 `onAppear` 에서 **콜드 런치에 한 번만** 돈다(`didRestoreLastUsedConfig`).
    func restoreLastUsedConfigIfNeeded() {
        guard !didRestoreLastUsedConfig else { return }
        didRestoreLastUsedConfig = true
        guard timerVM.state == .idle else { return }

        let defaults = Self.lastUsedDefaults
        let current = defaults.data(forKey: Self.currentSetupKey)
            .flatMap { try? JSONDecoder().decode(CurrentSetup.self, from: $0) }
            .flatMap { $0.config.mainSeconds > 0 ? $0 : nil }
        let lastUsed = defaults.data(forKey: Self.lastUsedConfigKey)
            .flatMap { try? JSONDecoder().decode(LastUsedConfig.self, from: $0) }
        guard let cfg = current?.config ?? lastUsed, cfg.mainSeconds > 0 else { return }

        mainMinutes = cfg.mainSeconds / 60
        mainSeconds = cfg.mainSeconds % 60
        selectedOffsets = Set(cfg.offsets)
        prealertMessages = cfg.prealertMessages
        finishMessage = cfg.finishMessage
        rounds = max(1, cfg.rounds ?? 1)
        // 세션 모드는 막힘 없이 열리는 사람에게만 되살린다 — 체험 횟수를 세지 않고 들어가면 안 된다.
        if current?.mode == AppMode.presentation.rawValue,
           case .allowed = ProGate.evaluate(.presentationMode) {
            currentMode = .presentation
        }
        initialConfiguration()
    }

    private func justConfigure(save: Bool, toast: Bool) {
        let secPart = max(0, min(59, mainSeconds))
        let mainSec = max(0, mainMinutes) * 60 + secPart

        let normalizedOffsets: [Int] = Array(
            selectedOffsets.filter { $0 > 0 && $0 < mainSec }
        ).sorted()

        let timerName = configService.makeAutoName(mainSec: mainSec)

        let temp = Timer(
            name: timerName,
            mainSeconds: mainSec,
            prealertOffsetsSec: normalizedOffsets,
            prealertMessages: prealertMessages,
            finishMessage: finishMessage.isEmpty ? nil : finishMessage,
            rounds: rounds
        )
        timerVM.configure(from: temp)
        configuredMainSeconds = mainSec

        if save {
            // 새로 설치한 사람의 칩은 자기가 저장한 것만이다. 저절로 쌓이면 저장을 배우기 전에 화면이 찬다.
            if !BlankStart.isNewInstall {
                configService.saveIfNeeded(
                    mainSec: mainSec,
                    offsets: normalizedOffsets,
                    prealertMessages: prealertMessages,
                    finishMessage: finishMessage.isEmpty ? nil : finishMessage,
                    rounds: rounds,
                    automatic: true
                )
            }
            persistLastUsedConfig(mainSec: mainSec, offsets: normalizedOffsets)
        }

        if toast {
            timerVM.showToast?(appliedMessage(mainSec: mainSec, offsets: normalizedOffsets))
        }
    }

    /// "타이머 적용" 한 줄. ⚠️ 시간은 `TimeMapper.durationText` 로만 쓴다 — 단위를 직접 붙이면 말이 섞인다.
    private func appliedMessage(mainSec: Int, offsets: [Int]) -> String {
        let mainLabel = TimeMapper.durationText(mainSec)
        let preText = offsets.sorted()
            .map { TimeMapper.durationText($0) }
            .joined(separator: ", ")
        return preText.isEmpty
            ? String(localized: "Timer applied: \(mainLabel)")
            : String(localized: "Timer applied: \(mainLabel) / Pre-alert \(preText)")
    }
}

// MARK: - Presentation Mode

extension TimerScreenViewModel {
    /// 섹션 배열을 다이얼 상태(총 시간·알림 오프셋·메시지)에 반영 (시작하지 않음)
    /// 발표 모드 진입/구간 편집 후 다이얼과 구간 링이 섹션을 미리 보여주도록 한다
    func applyPresentationSections() {
        guard !presentationSections.isEmpty else { return }

        let totalSeconds = presentationSections.reduce(0) { $0 + $1.durationSeconds }
        guard totalSeconds > 0 else { return }

        // 섹션 경계를 remaining time 기준 pre-alert 오프셋으로 변환
        // 예: Intro(5분) + Main(20분) + Q&A(5분) = 총 30분 (1800초)
        // → Intro 끝: remaining = 1500초, Main 끝: remaining = 300초
        var offsets: [Int] = []
        var messages: [Int: String] = [:]
        var accumulated = 0

        for section in presentationSections {
            accumulated += section.durationSeconds
            let remainingAtEnd = totalSeconds - accumulated

            // 마지막 섹션은 타이머 종료와 동일하므로 pre-alert 불필요
            if remainingAtEnd > 0 && section.alertAtEnd {
                offsets.append(remainingAtEnd)
                // ⚠️ 번역해서 만든다 — 예전에는 "도입 complete" 처럼 영어가 그대로 알림에 나갔다.
                messages[remainingAtEnd] = String(localized: "\(section.name) complete")
            }
        }

        mainMinutes = totalSeconds / 60
        mainSeconds = totalSeconds % 60
        selectedOffsets = Set(offsets)
        prealertMessages = messages
        finishMessage = String(localized: "Session complete")
        configuredMainSeconds = totalSeconds
    }

    /// 다이얼의 알림 지점을 경계로 placeholder 섹션 생성 (발표 탭 파생 모델)
    /// 예: 15분 타이머 + 5분 전 알림 → Section 1(0~10분), Section 2(10~15분)
    func syncSectionsFromAlerts() {
        let mainSec = mainMinutes * 60 + mainSeconds
        presentationSections = TimerSections
            .derive(mainSeconds: mainSec, alertOffsets: selectedOffsets)
            .map { segment in
                let custom = (sectionNames[segment.index] ?? "").trimmingCharacters(in: .whitespaces)
                return PresentationSection(
                    name: custom.isEmpty ? String(localized: "Section \(segment.index + 1)") : custom,
                    durationSeconds: segment.durationSec,
                    script: sectionScripts[segment.index] ?? ""
                )
            }
    }

    /// 섹션 배열을 기존 pre-alert 시스템으로 변환하여 타이머 시작
    func startPresentation() {
        guard !presentationSections.isEmpty else { return }

        let totalSeconds = presentationSections.reduce(0) { $0 + $1.durationSeconds }
        guard totalSeconds > 0 else { return }

        applyPresentationSections()
        let offsets = Array(selectedOffsets)
        let messages = prealertMessages

        let template = Timer(
            name: makePresentationName(),
            mainSeconds: totalSeconds,
            prealertOffsetsSec: offsets.sorted(),
            prealertMessages: messages,
            finishMessage: finishMessage,
            label: "Presentation",
            colorHex: Timer.presetColors["Presentation"] ?? "#FF3B30",
            isPresentation: true,
            sectionsData: try? JSONEncoder().encode(presentationSections)
        )

        timerVM.configure(from: template)
        configuredMainSeconds = totalSeconds

        if holdForPermissionWarning(then: { [weak self] in self?.startPresentation() }) { return }

        timerVM.start()
        ActivityReporter.log("presentation_start")
    }

    // MARK: - 알림 권한 경고

    /// 알림 권한 없이 걸면 **화면을 끄는 순간부터 아무것도 울리지 않는다** — 앱이 앞에 있는
    /// 동안은 토스트·소리가 나서 사용자는 잘 되는 줄 안다. 그래서 시작하기 전에 한 번 막아 세운다.
    ///
    /// ⚠️ 예전에는 이 경고가 `useAlarmKit` 이 켜져 있을 때만 떴다. 그 토글의 기본값이 꺼짐이라
    ///    (2.2.4) 사실상 **아무에게도 뜨지 않았고**, "화면을 끄면 잠금 화면이 안 울린다"는 제보의
    ///    정체가 이것이었다. 오히려 AlarmKit 이 꺼져 있을 때가 더 위험하다(종료 알람마저 없다).
    /// ⚠️ 한 번 실행에 한 번만 — 일부러 알림을 끈 사람에게 시작할 때마다 묻는 건 잔소리다.
    static func shouldWarnBeforeStart(authStatus: UNAuthorizationStatus?, alreadyWarned: Bool) -> Bool {
        authStatus == .denied && !alreadyWarned
    }

    /// 경고를 띄워야 하면 띄우고 `true` — 부르는 쪽은 그대로 돌아간다.
    /// "나중에"를 누르면 `then` 이 다시 불려 하던 시작을 마저 한다(이번엔 경고 없이).
    private func holdForPermissionWarning(then resume: @escaping () -> Void) -> Bool {
        guard Self.shouldWarnBeforeStart(authStatus: timerVM.appStateManager?.notificationAuthStatus,
                                         alreadyWarned: didWarnAboutPermission) else { return false }
        didWarnAboutPermission = true
        startAfterPermissionWarning = resume
        showPermissionWarning = true
        return true
    }

    /// 경고에서 "나중에"를 고른 경우 — 권한 없이 하던 시작을 마저 한다.
    func continueStartWithoutPermission() {
        let resume = startAfterPermissionWarning
        startAfterPermissionWarning = nil
        resume?()
    }

    /// 발표 이름 자동 생성
    private func makePresentationName() -> String {
        let totalSeconds = presentationSections.reduce(0) { $0 + $1.durationSeconds }
        let minutes = totalSeconds / 60
        if minutes >= 60 {
            let hours = minutes / 60
            let remainingMinutes = minutes % 60
            if remainingMinutes > 0 {
                return "\(hours)h \(remainingMinutes)m Presentation"
            }
            return "\(hours)h Presentation"
        }
        return "\(minutes)m Presentation"
    }
}

extension TimerScreenViewModel {
    /// 지금 켜 둔 알림 때문에 더 줄일 수 없는 하한(초).
    ///
    /// ⚠️ **현재 시간 안에 있는 알림만** 센다. 템플릿에서 넘어온, 지금 시간보다 긴 알림까지 세면
    ///    시간을 줄이려는 순간 오히려 늘어나 버린다(그 알림은 어차피 울리지도 않는다).
    var alertFloorSeconds: Int {
        let current = max(0, mainMinutes) * 60 + max(0, min(59, mainSeconds))
        let valid = selectedOffsets.filter { $0 < current }
        return TimeMapper.minimumSeconds(forAlertOffsets: Set(valid))
    }
}

extension TimerScreenViewModel {
    /// 다이나믹 아일랜드 버튼이 앱이 꺼져 있는 동안 남겨 둔 명령을 적용한다.
    ///
    /// 버튼 인텐트는 앱 프로세스에서 돌지만, 백그라운드로 막 깨어난 참이라 화면이 아직 없으면
    /// 그 자리에서는 아무것도 적용할 수 없다. 앱이 앞으로 나오는 이 순간이 그 명령을 처리할 자리다.
    /// (그 자리에서 처리된 명령은 이미 지워져 있으므로 여기서 두 번 적용되지 않는다.)
    /// 맥에서는 창을 닫은 채 메뉴 막대에서 누른 일시정지·정지가 이 길로 온다(`MenuBarManager`).
    func applyPendingLiveActivityCommand() {
        #if os(iOS)
        guard let command = LiveActivityCommandStore.take() else { return }
        switch command {
        case .pause:  if timerVM.state == .running { pause() }
        case .resume: if timerVM.state == .paused { resume() }
        case .stop:   cancel()
        }
        #endif
    }

    /// 타이머는 이미 끝났는데 다이나믹 아일랜드만 남아 있는 경우를 치운다.
    /// (앱을 강제 종료하면 활동은 시스템에 남아 몇 시간을 버틴다 — 사용자는 없앨 방법이 없다)
    func cleanUpOrphanLiveActivities() {
        #if os(iOS) && !targetEnvironment(macCatalyst)
        let isActive = timerVM.state == .running || timerVM.state == .paused || timerVM.state == .overtime
        LiveActivityController.endOrphans(isTimerActive: isActive)
        #endif
    }
}

extension TimerScreenViewModel {
    /// 전체 시간을 정한다 — 켜 둔 알림보다 짧아지면 그 자리에서 멈추고 이유를 알려준다.
    /// (다이얼은 손끝이 걸리는 느낌으로 충분해서 토스트 없이 조용히 멈춘다 — `mainAngle` 세터)
    func setMainSeconds(_ requested: Int, announceClamp: Bool = true) {
        let applied = max(alertFloorSeconds, max(0, min(TimeMapper.maxSeconds, requested)))
        mainMinutes = applied / 60
        mainSeconds = applied % 60

        if announceClamp && applied > requested {
            showToast?(String(localized: "Can't go shorter than your alerts"))
        }
    }
}

// MARK: - Angle Binding (delegates to TimeMapper)

extension TimerScreenViewModel {
    /// 지금 원의 한 바퀴 길이(초) — 총 시간이 10분 이하면 10분, 넘으면 60분(`TimeMapper.lapSeconds`).
    /// 끄는 동안에는 잡은 순간의 값에 머물고, 손을 떼면 새 총 시간에 맞춘다.
    var dialLapSeconds: Int {
        heldDialLapSeconds ?? TimeMapper.lapSeconds(fitting: dialTotalSeconds)
    }

    private var dialTotalSeconds: Int {
        max(0, mainMinutes) * 60 + max(0, min(59, mainSeconds))
    }

    var mainAngle: Double {
        get {
            let lap = dialLapSeconds
            // 손끝 각도는 그것이 지금 총 시간을 가리킬 때만 그린다. 끄는 도중에 다른 길(시트 · 저장한 설정)로
            // 시간이 바뀌었으면 — 제스처가 끝을 알리지 않고 끊긴 경우 — 옛 자리에 남지 않는다.
            if let live = liveDialAngle,
               max(alertFloorSeconds, TimeMapper.angleToSeconds(from: live, lapSeconds: lap)) == dialTotalSeconds {
                return live
            }
            return TimeMapper.secondsToAngle(from: dialTotalSeconds, lapSeconds: lap)
        }
        set {
            // 켜 둔 알림보다 짧게는 줄일 수 없다 — 줄이는 순간 그 알림이 조용히 사라지기 때문.
            let lap = dialLapSeconds
            let requested = TimeMapper.angleToSeconds(from: newValue, lapSeconds: lap)
            let totalSeconds = max(alertFloorSeconds, requested)
            mainMinutes = totalSeconds / 60
            mainSeconds = totalSeconds % 60
            if heldDialLapSeconds != nil {
                liveDialAngle = max(newValue, TimeMapper.secondsToAngle(from: alertFloorSeconds, lapSeconds: lap))
            }
        }
    }

    /// 흰 핸들을 잡았다 — 놓을 때까지 원의 한 바퀴 길이를 붙잡는다.
    func beginDialDrag() {
        if heldDialLapSeconds == nil { heldDialLapSeconds = dialLapSeconds }
    }

    /// 놓았다 — 10초 단위 자리로 맞추고, 원을 새 총 시간에 맞춘다.
    func endDialDrag() {
        liveDialAngle = nil
        heldDialLapSeconds = nil
    }
}
