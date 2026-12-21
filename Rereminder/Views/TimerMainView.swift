//
//  TimerMainView.swift
//  Rereminder
//
//  Created by Oh Seojin on 9/24/25.
//

import SwiftData
import SwiftUI
import LeeoKit

struct TimerMainView: View {
    /// 앱을 열 때 뜨는 안내가 떠 있다. 닫힌 뒤에 다이얼을 채운다. 가려진 채 재생하면 본 적 없이 지나간다.
    var holdsDialFill = false
    /// 아래 막대(🔖·⚙︎)가 덮는 높이 — 화면이 막대 밑까지 깔릴 때만 0 이 아니다(`TimerUnifiedView`):
    /// 눕힌 화면, 그리고 세로 세션 모드(구간 목록이 막대 뒤로 흐른다).
    var bottomBarInset: CGFloat = 0

    @EnvironmentObject var screenVM: TimerScreenViewModel
    /// 시작 버튼을 길게 눌렀을 때 고르는 저장한 설정(`startMenu`).
    @Query private var savedSetups: [Timer]
    private var remaining: TimeInterval { screenVM.remaining }

    @State private var showTimeInput = false
    /// 도는 동안 버튼은 잠깐 보이다 물러난다. 화면을 누르면 돌아오고, 다시 누르면 숨는다(`toggleControls`).
    @State private var controlsHidden = false
    @State private var controlsHideTask: Task<Void, Never>?
    /// 시작을 누른 자리에서 켠다. 알약이 원으로 줄어드는 동안은 아직 재생 버튼(파란 ▶)이고,
    /// 다 줄어든 뒤에 일시정지로 바뀐다. 한꺼번에 바꾸면 모양·색·심볼이 같이 움직여 어수선하다.
    @State private var launchArmed = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControlEnabled

    /// 원 아래 묶음의 최소 여백 — 글자 크기 설정을 키우면 함께 커진다.
    @ScaledMetric(relativeTo: .body) private var gapUnit: CGFloat = 14

    /// 글자 크기 설정. 접근성 크기에서는 원이 자리를 양보한다(`clockHeightRatio`).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// 동작 줄이기 — 켜 두었으면 가운데 숫자가 굴러가지 않고 그냥 바뀐다.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 가로로 눕힌 아이폰(높이가 좁다)에서는 원과 나머지를 좌우로 나눈다.
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// 구간 이름 입력 포커스 (키보드 내리기 제어용)
    @FocusState private var focusedSectionIndex: Int?

    /// 이름을 편집하는 중인가.
    ///
    /// 포커스가 막 풀린 뒤 잠깐(0.25초) 이름 고치기를 붙잡아 두는 중인가.
    ///
    /// ⚠️ 구간 1 → 구간 2 로 포커스를 옮길 때 그 사이에 잠깐 nil 이 되는데, 그 한 프레임 때문에
    ///    리스트 높이와 원 크기가 왕복하면서 화면이 흩어졌다 다시 조립되는 것처럼 보인다. 그 틈만 메운다.
    /// ⚠️ "편집 중" 을 따로 참으로 들고 있지 말 것. 예전에는 그 값을 포커스가 풀린 뒤 Task 가 포커스를 다시 읽어
    ///    거짓으로 돌렸는데, 그 읽기가 어긋나면 포커스는 없는데 편집 중으로 남아 원과 시작 버튼이 돌아오지 않았다
    ///    (QA-1, 2026-12-15: 세션 모드에서 이름을 적고 ✓). 붙잡기는 시간이 지나면 **무조건** 풀린다.
    @State private var isHoldingSectionNaming = false
    @State private var editingHoldTask: Task<Void, Never>?

    /// 원을 비키고 구간 목록이 화면을 다 쓰는 때 — 이름 칸에 포커스가 있거나 막 풀린 틈이고, 그 목록이 실제로 서 있을 때만.
    ///
    /// ⚠️ 설정에 다녀오거나 목록이 화면에서 빠지면(세션 모드 끄기·시작) 원이 — 그 안의 시작·정지 버튼까지 —
    ///    사라진 채 돌아오지 않은 적이 있다(제보 2026-11-26). 도는 동안 정지 버튼을 가리는 일은 어떤 경우에도 없어야 한다.
    private var isNamingSections: Bool {
        Self.isNamingSections(focusedIndex: focusedSectionIndex,
                              isHolding: isHoldingSectionNaming,
                              isPresentationMode: isPresentationMode,
                              isTimeEditable: isTimeEditable)
    }

    /// 원을 비킬지 정하는 규칙 (순수 함수 — 테스트가 지킨다). 포커스가 없고 붙잡는 틈도 아니면 언제나 원이 선다.
    static func isNamingSections(focusedIndex: Int?, isHolding: Bool,
                                 isPresentationMode: Bool, isTimeEditable: Bool) -> Bool {
        (focusedIndex != nil || isHolding) && isPresentationMode && isTimeEditable
    }

    /// 이름 고치기를 끝난 것으로 되돌린다(화면에 돌아올 때·시작할 때·세션 모드를 끌 때·빈 곳을 누를 때).
    private func endSectionNaming() {
        editingHoldTask?.cancel()
        focusedSectionIndex = nil
        isHoldingSectionNaming = false
    }

    /// 구간 번호를 지금 보여도 되는지 — 움직임이 멎고 나서 켠다.
    @State private var sectionNumbersVisible = false
    @State private var sectionNumbersTask: Task<Void, Never>?

    /// 안쪽 줄(60분 초과)이 나타나고 사라질 때 12시부터 빙 둘러 차오르는 정도 (0 → 1).
    /// 없다가 통째로 그려지면 "뿅" 하고 튀어나온 것처럼 보인다.
    @State private var innerRingReveal: CGFloat = 0
    @State private var dragTooltipAngle: Double = 0
    @State private var draggingMarkerOffset: Int?
    @State private var markerDragAngle: Double = 0

    /// 종 노브·흰 핸들의 각도 추적 — 잡은 어긋남 유지, 각도 이어 붙이기, 마지막에 한 번만 자르기.
    /// App Clip 의 `ClipClock` 도 **같은 `DialDragTracker`** 를 쓴다 (규칙이 갈라지지 않게).
    @State private var markerDrag = DialDragTracker()
    @State private var shrinkHintPulse = false
    /// 시작 후 방향 표시를 보여 줄 때가 지났는가.
    /// ⚠️ "보여 주는 중"으로 두고 시작한 뒤에 켜면 그 사이 표시가 지워졌다가 새 자리에 다시 생겨, 링을 따라가지 않고 튄다.
    @State private var runningHintExpired = false
    @State private var runningHintTask: Task<Void, Never>?
    /// 겹친 종을 잡았지만 핸들로 넘어간 드래그인가(`DialDragTracker.shouldHandOffToDial`)
    @State private var markerDragHandedToDial = false
    /// 원 가운데가 종의 값을 말하는 중인가. 끄는 상태와 따로 둔다 — 손을 떼는 순간은 애니메이션을 끄는 자리라,
    /// 그 상태에 화면을 묶으면 잡을 때도 놓을 때도 뚝 바뀐다.
    @State private var bellReadoutVisible = false
    /// 가운데에 적을 값. 놓은 뒤 녹는 동안에도 글자가 남아 있어야 해서 마지막 값을 들고 있는다.
    @State private var bellReadoutSeconds: Int?
    @State private var bellReadoutTask: Task<Void, Never>?
    @State private var mainDrag = DialDragTracker()

    /// 다이얼 중심을 알아야 각도를 계산할 수 있어, 회전에 휘둘리지 않는 고정 좌표계를 따로 둔다
    private static let dialSpace = "rereminder.dial"
    private static let alertSpace = "rereminder.alerts"

    // 드래그를 놓은 뒤에도 툴팁을 잠시 유지
    @State private var showDragTooltip = false
    @State private var dragTooltipLingerTask: Task<Void, Never>?
    @State private var lingeringMarkerOffset: Int?

    // 실행 중 원 아래에 서는 기기 연결 상태 — 워치는 실시간, 맥은 iCloud에 남긴 표시로 안다.
    @ObservedObject private var watchLink = WatchConnectivityManager.shared
    /// 결제하는 순간 "Pro 는 이걸 기억해 둡니다" 한 줄이 물러나게 관찰한다(`ProGate` 는 static).
    @ObservedObject var store = StoreManager.shared
    @ObservedObject private var tipAsk = TipAskCenter.shared
    /// 알림 권한 — 꺼져 있으면 원 아래에 "화면을 끄면 안 울린다" 한 줄이 선다(`NotificationOffNotice`).
    @EnvironmentObject var appStateManager: AppStateManager
    /// 관찰이 목적 — 키 컬러가 바뀌면 구간 색(`SectionPalette.start`)도 바뀐다. 안 보면 모드를 바꾼 직후 링이 이전 색으로 남는다.
    @ObservedObject private var paletteTheme = ThemeManager.shared
    /// 관찰이 목적 — 설정에서 원을 넓히는 기준을 바꾸면 다이얼을 다시 그린다(`TimeMapper.shortLapSeconds`).
    @AppStorage(TimeMapper.shortLapKey) private var shortLapSetting = TimeMapper.defaultShortLapSeconds
    @AppStorage(BlankStart.completionsKey) private var blankStartCompletions = 0
    @AppStorage(BlankStart.preferenceKey) private var blankStartPreference = BlankStart.Preference.automatic.rawValue
    private var stage: BlankStart.Stage {
        BlankStart.currentStage(completions: blankStartCompletions, preferenceRaw: blankStartPreference)
    }
    private var isSimpleStart: Bool { stage == .dial }

    /// 빈 원이 차오르는 중인 각도. 12시에서 핸들까지 간다. nil 이면 평소 화면이다.
    /// 줄어드는 길을 거꾸로 먼저 보여 12시가 끝이고 핸들이 시작이라는 것을 글 없이 전한다.
    /// 앱의 쓰기 방향. 다이얼은 늘 왼쪽→오른쪽으로 그리고, 그 안의 글만 이 방향으로 되돌린다.
    @Environment(\.layoutDirection) private var appLayoutDirection
    @State private var dialFillAngle: Double?
    /// 이 각도까지 온 종만 보인다.
    @State private var dialFillBellAngle: Double = 0
    @State private var dialFillIsPlaying = false
    @State private var dialFillArrived = false
    /// 정지한 뒤 링이 되감기는 중이면 그 상태. nil 이면 평소 화면이다.
    @State private var rewind: DialRewind?
    /// 마지막으로 링을 진행 중 좌표로 그렸나. 상태가 바뀐 그 화면에서는 아직 이전 좌표로 그린다 —
    /// 장면은 상태가 바뀐 **뒤**(`onChange`)에 걸리므로, 그 한 화면을 새 좌표로 그리면 시작·정지·끝마다 종이 탁 튀었다가 돌아왔다.
    @State private var drawnAsProgress = false
    /// 마지막으로 그린 원의 한 바퀴 길이. 바뀐 그 화면은 아직 이전 원으로 그린다(`activeMorph`).
    @State private var drawnLapSeconds: Int?
    @State private var rewindTask: Task<Void, Never>?
    /// 마지막으로 그린 진행 중 링 — 정지하는 순간에는 남은 시간이 이미 초기화돼 있어 따로 들고 있는다.
    /// 화면을 다시 그리지 않도록 상태가 아니라 상자에 둔다.
    @State private var lastProgressRing = LastProgressRing()
    @Environment(\.scenePhase) private var scenePhase
    @State var showNotificationOffBanner = false
    @State private var macLinkStatus: DevicePresence.Status = .away(lastSeen: nil)
    @State private var markerLingerTask: Task<Void, Never>?
    /// 펼친 듀오면 구간 칩·카운트다운은 옆 판(`FoldTimerCompanion`)이 크게 그린다 — 여기서는 뺀다.
    @Environment(\.foldLayout) private var fold

    /// 손을 놓고 이만큼 지나면 배지·링 강조·흐려진 종이 한꺼번에 원래대로 돌아온다
    private static let tooltipLingerSeconds: Double = 3
    /// 사라질 땐 뚝 끊지 않고 녹여서 — 들어올 땐 빠르게, 나갈 땐 천천히
    private static let dissolveDuration: Double = 0.35
    /// 종을 잡고 놓을 때 원 가운데가 바뀌는 속도
    private static let bellReadoutFade: Double = 0.4
    /// 놓은 뒤 정해진 값을 읽을 만큼 머무는 시간
    private static let bellReadoutHold: Double = 0.6
    /// 시작한 뒤 줄어드는 방향을 보여 주는 시간
    private static let runningHintSeconds: Double = 3

    /// 실행/일시정지/오버타임: 설정 시간을 100%로 보는 비율 모드
    private var isProgressMode: Bool {
        screenVM.state == .running || screenVM.state == .paused || screenVM.state == .overtime
    }

    /// 발표 모드: 섹션이 시간을 결정하므로 다이얼 직접 편집 대신 구간 편집 모달 사용
    private var isPresentationMode: Bool {
        screenVM.currentMode == .presentation
    }

    /// 링이 그리는 남은 시간. 가운데 숫자가 00:00 이 되는 순간(반올림해 0초) 링도 비운다.
    /// 숫자는 반올림하고 링은 실제 값을 그려서, 끝나기 직전 숫자는 00:00 인데 링에 마지막 1초 몫의 호가
    /// 남아 있다가 끝나는 순간 뚝 사라졌다.
    private var ringRemaining: TimeInterval { remaining < 0.5 ? 0 : remaining }

    private var ratio: CGFloat {
        if isProgressMode {
            // 설정 시간 = 100%에서 감소
            let total = TimeInterval(max(1, screenVM.configuredMainSeconds))
            return CGFloat(max(0, min(1, ringRemaining / total)))
        }
        return CGFloat(max(0, min(1, remaining / TimeInterval(TimeMapper.maxSeconds))))
    }
    /// 링을 **절대 각도**(1° = 10초)로 그리는가. 아니면 비율(설정 시간 = 한 바퀴)이다.
    ///
    /// 진행 중에는 보통 비율로 그린다(10분 타이머도 링이 가득 차서 줄어드는 게 읽기 쉽다).
    /// 다만 60분을 넘는 타이머까지 비율로 누르면 90분이 한 바퀴로 압축돼, 방금 대기 화면에서 보던
    /// **두 줄이 사라진다.** 그래서 긴 타이머는 진행 중에도 절대 각도를 유지한다.
    private var usesAbsoluteRing: Bool {
        DialRing.usesAbsoluteCoordinates(isRunning: isProgressMode,
                                                configuredSeconds: screenVM.configuredMainSeconds)
    }

    /// 지금 원의 한 바퀴 길이(초) — 10분 이하 타이머는 10분, 넘으면 60분. 끄는 동안에는 바뀌지 않는다.
    private var dialLap: Int { screenVM.dialLapSeconds }
    /// 걸기 전 링의 좌표 — 1초가 몇 바퀴인가.
    private var idleLapsPerSecond: Double { 1 / Double(max(1, dialLap)) }
    /// 걸기 전 링에서 그 시간이 놓이는 각도.
    private func idleAngle(ofSeconds seconds: Int) -> Double { Double(seconds) * idleLapsPerSecond * 360 }

    /// 손을 떼어 총 시간이 10분을 넘나들면(또는 시트·저장한 설정으로 바뀌면) 원이 새 한 바퀴 길이로 옮겨 간다.
    /// 핸들과 종이 링을 따라 새 자리로 간다. 바로 바꾸면 8분짜리 호가 48° 에서 288° 로 순간이동한다.
    private func refitDialLap(from old: Int?, to new: Int) {
        defer { drawnLapSeconds = new }
        guard let old, old != new, !reduceMotion, !isProgressMode, dialFillAngle == nil else { return }
        let seconds = Double(screenVM.mainMinutes * 60 + screenVM.mainSeconds)
        let from = 1 / Double(old), to = 1 / Double(new)
        play(DialRewind(fromSeconds: seconds, toSeconds: seconds,
                        fromLapsPerSecond: from, toLapsPerSecond: to, progress: 0),
             duration: 0.35 + 0.35 * min(1, abs(seconds * to - seconds * from)))
    }

    /// 남은 시간을 링 좌표로 (1.0 = 한 바퀴). 절대 각도로 그릴 때 쓴다.
    private var remainingLaps: CGFloat { DialRing.laps(ofSeconds: ringRemaining) }

    /// 지금 두 줄로 그려지는가 (60분을 넘겼는가)
    /// 링에 구간 번호를 붙일지.
    ///
    /// ⚠️ 움직이는 동안에는 붙이지 않는다. 호는 애니메이션으로 움직이는데 숫자는 계산이 끝난
    ///    자리에 곧바로 찍히기 때문에, 이동 중에 숫자만 먼저 가 있는 엉뚱한 그림이 된다.
    ///    드래그·줄 이동이 **다 멎은 뒤**(`sectionNumbersVisible`) 살짝 떠오른다.
    private var showsSectionNumbers: Bool {
        // 진행 중에는 숫자를 붙이지 않는다 — 구간이 하나씩 사라지면서 번호만 바뀌면 어지럽다.
        // 번호는 세션 모드의 구간 리스트와 잇는 이름표다. 리스트가 없는 화면에서는 뜻을 알 수 없다.
        isPresentationMode && showsAlertSectionColors && sectionNumbersVisible && isTimeEditable
    }

    /// 무언가 움직였다 — 숫자를 감추고, 조용해지면 다시 띄운다.
    /// 드래그처럼 값이 계속 바뀌는 동안에는 예약이 계속 밀려 숫자가 뜨지 않는다.
    private func deferSectionNumbers() {
        sectionNumbersTask?.cancel()
        if sectionNumbersVisible {
            withAnimation(.easeOut(duration: 0.12)) { sectionNumbersVisible = false }
        }
        sectionNumbersTask = Task {
            // 줄 이동(0.22초)·바탕 링 차오르기(0.45초)가 끝나고 나서
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) { sectionNumbersVisible = true }
        }
    }

    private var hasSecondRow: Bool {
        DialRing.rows(laps: usesAbsoluteRing
                      ? (isProgressMode ? remainingLaps : CGFloat(max(0, screenVM.mainAngle) / 360.0))
                      : ratio).inner > 0
    }

    /// 가운데(시간·버튼)가 쓸 수 있는 지름 — 링 두께와 여유를 뺀 값.
    /// 두 줄이면 안쪽 줄 안쪽이 한계다.
    private func centerContentDiameter(size: CGFloat, lineWidth: CGFloat) -> CGFloat {
        if hasSecondRow {
            // 두 줄이면 안쪽 줄 안쪽이 한계
            return max(0, innerRingSize(size, lineWidth: lineWidth) - lineWidth * 2 - 24)
        }
        // 링 두께(양쪽) + 링에 닿지 않을 여백
        return max(0, size - lineWidth * 2 - 24)
    }

    /// 지금 화면에 보이는 알림 지점들 — 종을 끌고 있으면 그 종만 손끝 위치로 바꿔서 본다.
    /// 저장은 손을 뗄 때 이뤄지므로, 이걸 쓰지 않으면 드래그 중에 구간 색 경계가 따라오지 않는다.
    private var liveOffsets: Set<Int> {
        guard let dragging = draggingMarkerOffset else { return screenVM.selectedOffsets }
        var offsets = screenVM.selectedOffsets
        offsets.remove(dragging)
        let dragged = TimeMapper.angleToSeconds(from: markerDragAngle, lapSeconds: dialLap)
        if dragged > 0 { offsets.insert(dragged) }
        return offsets
    }

    private var markers: [CGFloat] {
        let offsets = liveOffsets.sorted()
        guard usesAbsoluteRing else {
            // 비율 좌표: 10분 타이머의 1분 전 알림 = 링의 10% 지점
            let total = CGFloat(max(1, screenVM.configuredMainSeconds))
            return offsets.map { CGFloat($0) / total }
        }
        return offsets.map { CGFloat($0) / CGFloat(dialLap) }
    }

    var body: some View {
        GeometryReader { geometry in
            let availableHeight = geometry.size.height
            let availableWidth = geometry.size.width
            // **가로로 눕힌 화면**: 원은 왼쪽 절반, 나머지(알림 문장·구간 목록·카운트다운)는 오른쪽 절반.
            // 위아래로 쌓으면 높이 400pt 남짓을 원과 목록이 나눠 가져 둘 다 읽을 수 없게 작아진다.
            // 아이패드·맥 창은 가로로 넓어도 높이가 compact 가 아니다 — 넓은 쪽(regular)이면 같이 옆으로 놓는다.
            let isSideBySide = availableWidth > availableHeight
                && (verticalSizeClass == .compact || (horizontalSizeClass == .regular && !fold.isUnfolded))
            // 발표 모드: 하단 구간 리스트 공간 확보를 위해 원을 축소(세로일 때만. 가로에서는 목록이 옆에 선다)
            let fullClockSize = isSideBySide
                ? min(availableWidth * 0.5 * 0.86, availableHeight * 0.84)
                : min(availableWidth * clockWidthRatio, availableHeight * clockHeightRatio)
            // **대본을 읽는 동안**(세션이 돌고 대본이 있다)은 원이 작게 위로 비켜서고 글이 화면을 쓴다.
            // 시간은 한눈에 읽을 만큼이면 되고, 프롬프터는 글이 커야 읽힌다. 가로에서도 원을 키우지 않는다.
            let isPrompting = isPresentationMode && isProgressMode && currentScript != nil
            let clockSize = fullClockSize * (isPrompting
                ? (isSideBySide ? 0.62 : 0.5)
                // 세션 모드는 원 위 여백을 덜어 원을 올리고, 그만큼 덜 줄인다(목록 몫은 그대로 남는다).
                : (isPresentationMode && !isSideBySide ? 0.86 : 1.0))
            let lineWidth = clockSize * 0.083
            let spacing = availableHeight * 0.01
            // 링의 **보이는** 아래 끝은 레이아웃 프레임보다 아래에 있다 — 흰 핸들(지름 lineWidth)과
            // 종 노브(lineWidth × 1.6)는 원 위에 중심을 두고 그려져 절반이 프레임 밖으로 나간다.
            // 그 몫을 빼 두지 않으면 원 아래에 세우는 것(구간 길이 칩·카운트다운)이 6시 방향
            // 핸들·종에 달라붙는다. 30분(=180°)처럼 핸들이 정확히 아래로 오는 설정에서 특히 그렇다.
            let knobOverflow = lineWidth * 0.8
            // 원 아래 묶음의 **공통 간격**. 구간 길이·기기 연결·템플릿 바가 이 값 하나를
            // 나눠 쓰기 때문에 여백이 균등해진다. 간격을 바꾸려면 여기만 고친다.
            // 바닥값이 글자 크기를 따라간다(gapUnit) — 글자가 커지면 요소도 커지는데
            // 여백만 그대로면 화면이 빽빽해 보인다.
            let stackGap = max(gapUnit, spacing * 2)
            // 아래 묶음 **안쪽** 간격 — 구간 칩·기기 칩·버튼이 한 덩이로 보이도록 더 좁다.
            // 셋이 같은 값을 쓰는 것은 그대로다(균등).
            let clusterGap = max(DSSpacing.sm, gapUnit * 0.6)
            // 세로인데 화면이 막대 밑까지 깔려 있다(세션 모드). 구간 목록만 막대 뒤로 흐르고(유리 막대가 비쳐 보인다),
            // 대본·카운트다운처럼 다 보여야 하는 것은 막대 위에서 끝난다.
            let portraitUnderBar = !isSideBySide && bottomBarInset > 0
            let listUnderBar = portraitUnderBar && isPresentationMode && !isPrompting && !isNamingSections

            // 드래그 배지가 원 밖으로 나가므로 아래쪽 템플릿 바·구간 리스트보다 위에 그린다
            // ⚠️ 원은 언제나 온 크기로 그리고 **통째로** 줄인다. 크기를 값으로 넘기면 프레임은 보간되는데
            //    선 두께·종 자리는 뛰어서 크기가 바뀌는 동안 링이 깨져 보인다.
            let dial = clockView(size: fullClockSize,
                      lineWidth: fullClockSize * 0.083,
                      geometry: geometry,
                      buttonSize: fullClockSize * 0.18)
                // 첫 배치·아주 작은 창에서 크기가 0 으로 오면 0/0 = NaN 배율이 레이어에 들어간다 — 그때는 그대로 둔다.
                .scaleEffect(fullClockSize > 0 ? clockSize / fullClockSize : 1)
                .frame(width: clockSize, height: clockSize)
                .geometryGroup()
                // ⚠️ 노브가 프레임 밖으로 나가는 몫은 **위아래 대칭**으로 비운다.
                //    아래만 비우면 노브 기준으로 위가 그만큼 좁아진다 —
                //    실제로 위 3pt / 아래 79pt 까지 어긋났다.
                .padding(.vertical, knobOverflow)
                .zIndex(1)

            let cluster = VStack(spacing: clusterGap) {
                // 알림 권한이 꺼져 있으면 **어느 상태에서든** 맨 위에 선다 — 이 앱의 전부가
                // 알림인데, 꺼져 있으면 화면을 끄는 순간 아무것도 울리지 않는다.
                // 도는 중에도 빼지 않는다: 지금 화면을 끄려는 사람이 가장 알아야 한다.
                notificationOffLine

                // **걸기 전에도 구간이 몇 분짜리인지 보인다.** 종을 옮기는 조작은 각도라
                // "그래서 첫 구간이 몇 분이지?"를 머리로 계산하게 되는데, 그 답을 바로 아래 둔다.
                // 실행 중에는 세우지 않는다 — 그 자리는 줄어드는 숫자(SectionCountdownList) 몫이다.

                // "손목에서도 볼 수 있나?"는 **걸기 전에** 알아야 고칠 수 있다.
                // 그래서 대기 중에도 그대로 둔다(설정 화면에만 두면 아무도 안 본다).
                // 발표 모드에서만 뺀다 — 구간 리스트가 화면 절반을 쓰는 자리라 한 줄이 아쉽다.
                if !isPresentationMode && stage >= .everything {
                    DeviceLinkChips(watchStatus: watchLink.linkStatus, macStatus: macLinkStatus)
                        .transition(.opacity)
                }

                // 마지막 칸 — 상태에 따라 하나만 선다
                if isPresentationMode, isProgressMode, let panel = currentScript {
                    // 발표 중에는 **지금 구간의 대본**이 그 자리를 쓴다 — 목록은 고칠 때 필요한 것이고,
                    // 도는 동안에는 읽을 것만 남는다.
                    PresentationScriptPanel(sectionIndex: panel.index,
                                            sectionName: panel.name,
                                            script: panel.script,
                                            nextName: panel.nextName,
                                            progress: panel.progress,
                                            maxHeight: availableHeight * (isSideBySide ? 0.9 : 0.6),
                                            // 눕힌 화면은 글 상자가 넓다 — 세로 크기 그대로면 글이 작게 떠 보였다.
                                            textScale: isSideBySide ? 1.4 : 1)
                        .transition(.opacity)
                } else if isPresentationMode {
                    // 알림 지점 기준 파생 구간 리스트 (원 밖 아래쪽)
                    // 이름을 편집하는 동안에는 키보드가 화면을 절반 가까이 먹으므로 리스트 몫을 늘린다
                    // (원은 그만큼 작아지지만, 그때 중요한 건 지금 고치는 구간이 보이는 것이다)
                    PresentationSectionList(
                        screenVM: screenVM,
                        focusedSectionIndex: $focusedSectionIndex,
                        segments: derivedSegments,
                        maxHeight: isNamingSections || isSideBySide ? .infinity
                            : availableHeight * 0.4 + (listUnderBar ? bottomBarInset : 0),
                        isEditable: isTimeEditable,
                        bottomInset: listUnderBar ? bottomBarInset : 0
                    )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if isProgressMode && derivedSegments.count > 1 && !fold.isUnfolded {
                    // 구간별 카운트다운 (원 밖 아래쪽) — 링이 "전체가 얼마나 남았나"라면
                    // 이건 "지금 이 구간이 얼마 남았나"다. 다음 알림까지의 시간이 곧 지금 구간의
                    // 남은 시간이라 `nextAlertInfo` 자리를 대신한다(둘 다 두면 같은 말이 두 번).
                    SectionCountdownList(
                        segments: derivedSegments,
                        elapsedSec: elapsedSec,
                        maxHeight: availableHeight * (isSideBySide ? 0.9 : 0.22)
                    )
                        .transition(.opacity)
                } else if isProgressMode && !screenVM.nextAlertText.isEmpty
                            && !(fold.isUnfolded && derivedSegments.count > 1) {
                    // Next 알림 Info (원 밖 아래쪽) — 알림이 하나뿐이라 구간 리스트가 무의미할 때
                    nextAlertInfo
                } else if screenVM.state == .idle || screenVM.state == .finished {
                    // ⚠️ 시작하면 이 자리가 구간 카운트다운으로 바뀐다. 높이가 다르면 원이 남는 높이의 가운데에
                    //    서 있다가 시작·끝마다 한 프레임 만에 위아래로 뛰었다. 그래서 대기 중에도 카운트다운 몫의 높이를
                    //    보이지 않게 맡아 두고, 글은 그 자리의 아래에 붙인다 — 원은 걸 때도 끝날 때도 제자리다.
                    ZStack(alignment: .bottom) {
                        if reservesCountdownSpace {
                            SectionCountdownList(segments: derivedSegments, elapsedSec: 0,
                                                 maxHeight: availableHeight * 0.22)
                                .hidden()
                                .accessibilityHidden(true)
                        }
                        VStack(spacing: clusterGap) {
                            if let scheduled = screenVM.scheduledStart,
                               screenVM.state == .idle || screenVM.state == .finished {
                                scheduledStartLine(scheduled)
                            }
                            rememberLines
                            // 끝까지 마친 직후, 이미 Pro 를 가진 사람에게 드물게 — 팁 부탁(`TipAskLine`).
                            if screenVM.state == .finished, let moment = tipAsk.moment, let tipJar = store.tipJar {
                                TipAskLine(moment: moment, tipJar: tipJar)
                                    .padding(.horizontal)
                                    .transition(.opacity)
                            }
                            // 백지로 시작한 사람에게는 다음에 할 일 한 줄뿐이다(`BlankStart`).
                            // ⚠️ 종을 지웠거나 하나도 없으면 문장 줄을 세운다 — 한 줄뿐이면 되돌리기도 다시 더하기도 없어 갇힌다.
                            //    종을 끄는 동안은 지우는 법을 말한다(지우는 길이 화면에 보이지 않는다).
                            if isSimpleStart, screenVM.justRemovedAlert == nil, !screenVM.selectedOffsets.isEmpty {
                                coachLine(liveOffsets != screenVM.selectedOffsets
                                    ? String(localized: "Double-tap a bell to remove it.")
                                    : String(localized: "Drag the bell to choose when you hear it, then press start"))
                            } else {
                                DialAlertLine(screenVM: screenVM, liveOffsets: liveOffsets)
                            }
                        }
                    }
                }
            }

            // ⚠️ 가로·세로는 **하나의 배치**(AnyLayout)다. HStack/VStack 을 if/else 로 갈라 두면 화면을 돌리는 순간
            //    원과 묶음이 새로 만들어져 뚝 바뀐다. 같은 뷰로 남아 있어야 회전하는 동안 새 자리로 미끄러져 간다.
            //    그래서 원(`dial`)과 묶음(`cluster`)은 두 배치에서 같은 자리에 두고, 배치마다 다른 여백만 if 로 끼운다.
            let layout = isSideBySide
                ? AnyLayout(HStackLayout(spacing: stackGap))
                : AnyLayout(VStackLayout(spacing: 0))
            layout {
                // **구간 이름을 적는 동안에는 원을 치운다**(가로에서도). 그때 봐야 하는 것은 지금 고치는 카드뿐인데,
                // 키보드가 화면을 크게 먹어 원을 줄여 남겨 두면 카드가 두세 장밖에 안 보였다.
                if !isSideBySide && isPrompting {
                    // 대본을 읽는 동안: 원은 위에 바로 붙는다. 남는 높이는 전부 글 몫이다.
                    Color.clear.frame(height: stackGap)
                } else if !isSideBySide {
                    if !isNamingSections {
                        // 세로: 원 위는 비워 둔다. 주인공은 원과 시작 버튼이고, 알림 칩은 원 아래 묶음에 있다.
                        Color.clear
                            .frame(height: availableHeight * (isPresentationMode ? 0.015 : 0.08))
                        // 원 **위** 신축 공간. 아래 것과 짝을 이뤄 남는 세로를 반씩 나눠 갖는다
                        // → 원의 위아래 여백이 같아진다.
                        // ⚠️ `minLength` 가 최소 여백의 **보장**이다. 구간 칩·카운트다운이 각자
                        //    갖고 있던 여백은 이 대칭을 깨뜨려서(아래만 6pt 더) 걷어냈다 —
                        //    다시 넣지 말고 이 값을 조절할 것.
                        Spacer(minLength: stackGap)
                    }
                }

                if !isNamingSections {
                    // 가로: 왼쪽 절반의 가운데. 세로: 위아래 Spacer 사이.
                    // 대본을 읽는 가로 화면: 원은 제 몫만 차지하고 나머지 폭은 글이 쓴다.
                    dial.frame(maxWidth: isSideBySide && !isPrompting ? .infinity : nil,
                               maxHeight: isSideBySide ? .infinity : nil)
                        .padding(.leading, isSideBySide && isPrompting ? stackGap * 2 : 0)
                }

                if !isSideBySide && isPrompting {
                    Color.clear.frame(height: stackGap)
                } else if !isSideBySide {
                    // 세로: 원 **아래** 신축 공간(위 것과 같은 몫). 원이 빠졌으면 목록이 막대에 붙지 않게 한 칸만.
                    if !isNamingSections {
                        Spacer(minLength: stackGap)
                    } else {
                        Color.clear.frame(height: stackGap)
                    }
                }

                // ── 원 아래(가로면 오른쪽) 묶음: 구간 길이 → 기기 연결 → 템플릿·초기화 ─────────────────
                // 셋이 **같은 간격**(clusterGap)으로 한 덩이처럼 붙는다. 각자 padding 을
                // 갖지 않는 이유가 이것이다 — 여백을 한 곳에서만 정해야 균등이 유지된다.
                // ⚠️ 이 묶음 안에 Spacer 를 끼워 넣지 말 것. 예전에 구간 칩 바로 아래에
                //    Spacer() 가 있어서 칩이 원에 달라붙고 그 아래만 휑하게 벌어졌다.
                cluster
                    .frame(maxWidth: isSideBySide ? .infinity : nil,
                           maxHeight: isSideBySide || isPrompting ? .infinity : nil,
                           alignment: isNamingSections || isPrompting ? .top : .center)
                    // 가로: 화면은 아래 막대 밑까지 깔려 있다 — 목록이 막대에 덮이지 않게 비우되,
                    // 위에도 같은 만큼 비워 원과 같은 가운데에 선다. 세로: 묶음은 화면 아래에 붙는다.
                    // 대본을 읽는 가로 화면은 위를 비우지 않는다 — 막대는 아래에만 있고, 그 몫까지 글이 쓴다.
                    .padding(.top, isSideBySide ? (isPrompting ? stackGap : bottomBarInset) : 0)
                    .padding(.bottom, isSideBySide ? bottomBarInset
                             : listUnderBar ? 0
                             : stackGap + (portraitUnderBar && !isNamingSections ? bottomBarInset : 0))

                // 세로에서 원이 없을 때는 목록을 위에 붙인다(카드가 적으면 가운데에 떠 보인다)
                if !isSideBySide && isNamingSections { Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // 원이 빠지고 목록이 커진다 — 두 변화가 한 몸으로 움직여야 매끄럽다
            .animation(.easeInOut(duration: 0.28), value: isNamingSections)
            // 세션 모드를 켜고 끄거나 대본이 펼쳐질 때 원이 제 크기·자리로 미끄러져 간다(뚝 바뀌지 않게)
            .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.9), value: isPresentationMode)
            .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.9), value: isPrompting)
            // ⚠️ 이게 없으면 Spacer·여백처럼 아무것도 그리지 않은 자리는 탭이 잡히지 않아
            //    "화면 아무 데나 눌러 키보드 내리기"가 원·카드 위에서만 동작한다.
            .contentShape(Rectangle())
            // 화면 어디를 눌러도 물러난 버튼이 돌아오고, 나와 있을 때 누르면 바로 숨는다. 버튼·링의 제 손짓은 그대로 받는다.
            .simultaneousGesture(TapGesture().onEnded { toggleControls() })
            .onAppear { scheduleControlsHide() }
            .onChange(of: screenVM.state) { old, new in
                let started = (old == .idle || old == .finished) && new == .running
                if started && launchArmed {
                    // 동그래진 다음에 일시정지로 바뀐다.
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(0.4))
                        withAnimation(.easeInOut(duration: 0.25)) { launchArmed = false }
                    }
                } else {
                    launchArmed = false
                }
                withAnimation(.easeOut(duration: 0.2)) { controlsHidden = false }
                scheduleControlsHide()
            }
            .onAppear(perform: prepareDialFill)
            .onChange(of: isProgressMode) { wasRunning, isRunning in
                // 멈췄든 끝났든 남은 호가 설정 자리까지 되감긴다. 끝났으면 빈 원에서 차오르는 것과 같다.
                if wasRunning && !isRunning {
                    rewindDialOnStop()
                } else if !wasRunning && isRunning {
                    unfoldDialOnStart()
                }
                drawnAsProgress = isRunning
            }
            .onAppear {
                // 도는 타이머를 되살려 열었으면 펼치지 않는다
                drawnAsProgress = isProgressMode
                drawnLapSeconds = dialLap
            }
            .onChange(of: dialLap) { old, new in refitDialLap(from: drawnLapSeconds ?? old, to: new) }
            .onChange(of: ringRemaining) { _, value in
                if isProgressMode { lastProgressRing.update(seconds: value, lapsPerSecond: progressLapsPerSecond) }
            }
            .onChange(of: isProgressMode) { _, running in
                if running { lastProgressRing.update(seconds: ringRemaining, lapsPerSecond: progressLapsPerSecond) }
            }
            .onChange(of: mainDrag.isActive) { _, active in if active { stopRewind() } }
            // 걸리거나 끝나는 순간에는 붙잡아 둔 원을 놓는다(끄던 제스처가 끝을 알리지 않고 끊겼을 때를 위해).
            .onChange(of: screenVM.state) { _, _ in if !mainDrag.isActive { screenVM.endDialDrag() } }
            .onChange(of: screenVM.state) { _, newState in
                // 시작할 때 펼치는 장면은 도는 동안의 것이라 남긴다
                if newState != .idle, rewind?.followsLive != true { stopRewind() }
            }
            // 안내가 닫히고 앱이 앞에 있을 때 시작한다(알림 권한 창이 떠 있으면 기다린다).
            .task(id: !holdsDialFill && scenePhase == .active && dialFillAngle != nil) {
                guard !holdsDialFill, scenePhase == .active, dialFillAngle != nil else { return }
                await playDialFill()
            }
            .onChange(of: screenVM.sortedOffsetsDesc) { _, _ in if dialFillIsPlaying { finishDialFill() } }
            .onChange(of: screenVM.state) { _, newState in if newState != .idle { finishDialFill() } }
            .sensoryFeedback(trigger: dialFillArrived) { _, arrived in
                arrived && Haptics.isEnabled ? .impact(weight: .light) : nil
            }
            .onAppear(perform: refreshDeviceLinks)
            .onAppear(perform: refreshNotificationOffBanner)
            // 설정에서 켜고 돌아오면(전경 복귀마다 권한을 다시 읽는다) 그 자리에서 물러난다.
            .onChange(of: appStateManager.notificationAuthStatus) { _, _ in refreshNotificationOffBanner() }
            // 타이머를 거는 순간 다시 확인한다 — 그 사이 워치가 꺼졌을 수도 있다.
            .onChange(of: screenVM.state) { _, newState in
                if newState == .running { refreshDeviceLinks() }
                // 방금 끝까지 마쳤다 — 숫자가 막 하나 늘어난 순간이라 팁을 물을 거리가 있는지 본다.
                // 끝난 화면을 떠나면 카드도 물러난다(다음에 끝냈을 때 같은 규칙으로 다시 고른다).
                if newState == .finished { tipAsk.evaluate() } else { tipAsk.close() }
            }
            // 다른 기기가 iCloud에 표시를 남기면 그때 따라간다.
            .onReceive(NotificationCenter.default.publisher(
                for: NSUbiquitousKeyValueStore.didChangeExternallyNotification)) { _ in
                macLinkStatus = DevicePresence.status(of: .mac)
            }
            #if targetEnvironment(macCatalyst)
            // ⌃⌥⌘Space 를 쉬는 동안 누르면 — 시작 버튼을 누른 것과 같은 길(`MenuBarManager.toggle`).
            .onReceive(NotificationCenter.default.publisher(for: .startCurrentDialRequested)) { _ in
                if screenVM.state == .idle || screenVM.state == .finished { primaryTapped() }
            }
            #endif
        }
        // 빈 곳을 탭하면 키보드 내림.
        // ⚠️ 편집 중이 아닐 때는 아예 인식하지 않는다(mask: .none) — 다이얼을 만지는 평상시에
        //    화면 전체를 덮는 제스처를 하나 더 얹어 둘 이유가 없다.
        .simultaneousGesture(
            TapGesture().onEnded { focusedSectionIndex = nil },
            including: focusedSectionIndex == nil ? .none : .all
        )
        // ⚠️ 키보드 위 "Done" 막대는 지웠다 — 눌러도 닫히지 않았다. 구간 카드의 ✓ 가 마친다(`PresentationSectionList`).
        // 높이는 시트가 스스로 정한다(전체 시간 = 반, 구간 목록 = 전체). 예전 300pt 고정은 칸 고르기와
        // 구간 목록이 들어오며 내용이 잘려 빈 반쪽 모달로 보였다.
        .sheet(isPresented: $showTimeInput) {
            TimeInputSheet(screenVM: screenVM, isPresented: $showTimeInput)
        }
        #if DEBUG
        // `-screenshotTimeInput total|intervals` — 시간 입력 시트를 바로 연다(시트를 확인할 때)
        .task {
            if let raw = UserDefaults.standard.string(forKey: "screenshotTimeInput"), !raw.isEmpty {
                try? await Task.sleep(for: .seconds(1))
                showTimeInput = true
            }
        }
        #endif
        // 끝나면 화면을 덮지 않고 **아래에서 버튼 하나**가 올라온다(`TimerAlertView`).
        .overlay(alignment: .bottom) {
            if screenVM.showTimerAlert {
                TimerAlertView {
                    // 앱 안의 확인도 "확인했다"다 — 되풀이와 다른 기기의 알림을 함께 멈춘다(`EscalatingAlert`).
                    EscalatingAlert.acknowledgeEverywhere()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        screenVM.showTimerAlert = false
                    }
                }
                .padding(.bottom, DSSpacing.lg)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8), value: screenVM.showTimerAlert)
        .alert("Notification permission is required", isPresented: $screenVM.showPermissionWarning) {
            Button("Go to Settings", role: .none) {
                // 앱 설정 첫 화면이 아니라 **알림 설정**으로 바로 보낸다 — 한 단계라도 더 들어가야
                // 하면 거기서 그만둔다.
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Later", role: .cancel) {
                // 권한 없이 하던 시작을 마저 한다(일반·세션 모드 모두 같은 길로).
                screenVM.showToast?(String(localized: "⚠️ Started without notification permission"))
                withAnimation(.easeInOut(duration: 0.4)) {
                    screenVM.continueStartWithoutPermission()
                }
            }
        } message: {
            // 원 아래 안내 줄(`NotificationOffBanner`)과 같은 한 문장 — 왜 필요한지만 말한다.
            Text("Notifications are off, so nothing rings once the screen is off.")
        }
    }

    private func clockView(size: CGFloat,
                           lineWidth: CGFloat,
                           geometry: GeometryProxy,
                           buttonSize: CGFloat) -> some View {
        ZStack {
            TimerDialRings(plan: ringPlan(size: size, lineWidth: lineWidth))
                // 걸고 멈추는 순간은 바로 바꾼다 — 초 애니메이션을 태우면 대기 링 ↔ 실행 링이 보간돼 휘감아 돌았다.
                // 시작하면 펼쳐지고(`unfoldDialOnStart`), 멈추거나 끝나면 남은 호가 되감긴다(`rewindDialOnStop`).
                .transaction(value: isProgressMode) { $0.animation = nil }
                .animation(ringTickAnimation, value: remaining)
                // 화면을 돌리면 크기 변화가 애니메이션된다. 호마다 따로 보간되면 회전하는 동안 한 호만
                // 원 밖으로 부풀었다 — 링 전체를 한 덩이로 움직인다.
                .geometryGroup()

            firstShrinkHint(size: size, lineWidth: lineWidth)

            // 링의 빈 자리를 두 번 누르면 그 시각에 알림이 생긴다. 종·핸들은 이 위에 있어 제 손짓을 먼저 받는다.
            if isTimeEditable {
                ringAddTarget(size: size, lineWidth: lineWidth)
            }

            // 실행/일시정지 중: 줄어드는 호의 끝점을 동그라미로 표시
            if screenVM.state == .running || screenVM.state == .paused {
                progressEdgeDot(size: size, lineWidth: lineWidth)
            }

            // 시간 조절 드래그는 대기/Done 상태에서만 (실행·일시정지·오버타임 중에는 불가)
            if isTimeEditable {
                dragPointer(size: size, lineWidth: lineWidth)
            }

            // 알림 노브: 대기 중엔 드래그 핸들, 실행/일시정지 중엔 알림 시점 표시
            alertKnobs(size: size, lineWidth: lineWidth)

            // 끝에서도 울린다 — 사람이 정하는 종은 아니지만, 도는 동안 12시에 적어 둔다.
            if screenVM.state == .running || screenVM.state == .paused {
                FinishBell(color: SectionPalette.color(max(0, derivedSegments.count - 1)),
                           lineWidth: lineWidth,
                           onChange: { screenVM.timerVM.engine.refreshFinishDelivery() })
                    .position(x: size / 2, y: 0)
                    .frame(width: size, height: size)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.1, anchor: .top).combined(with: .opacity))
            }

            // 드래그 중 뜨는 배지는 언제나 최상단이다.
            // 3시·9시 방향 종은 배지가 가운데 시간 글자와 같은 높이에 오는데,
            // 시간+버튼 묶음이 이 ZStack 의 마지막 자식이라 zIndex 없이는 배지를 덮는다.
            if showDragTooltip && isTimeEditable {
                dragTooltip(size: size, availableWidth: geometry.size.width)
                    .zIndex(2)
            }


            // 가운데 시간·버튼이 들어갈 수 있는 실제 지름.
            // 두 줄일 때는 **안쪽 줄 안쪽**이 한계다 — 바깥 원 기준으로 잡으면 "110:00" 같은 긴 시간이
            // 안쪽 링을 덮어 버리고, 시간 묶음이 ZStack 의 마지막 자식이라 그 위에 그려지므로
            // 링 위의 종·핸들 터치까지 글자가 가로챈다(실제로 조작이 안 되던 원인).
            let centerDiameter = centerContentDiameter(size: size, lineWidth: lineWidth)

            // 원 크기를 따라가되, 안쪽에 실제로 들어갈 수 있는 크기를 넘지 않는다.
            // 0.22 는 "110:00"(6글자, 가장 긴 표기)이 그 지름 안에 **여유를 두고** 들어가는 비율이다
            // (글자폭 ≈ 0.6 × 크기 × 6글자 = 3.6배 → 0.22 면 폭이 지름의 80% 정도).
            let fontSize = min(size * 0.19, centerDiameter * 0.22)

            // 시간 + 버튼 묶음을 원의 세로 중앙에 배치 (모든 모드 공통)
            VStack(spacing: fontSize * 0.45) {
                if let segment = currentSegment {
                    // 발표 모드 실행 중: 현재 구간 이름 + 구간 색 점
                    HStack(spacing: DSSpacing.xs) {
                        Circle()
                            .fill(SectionPalette.color(segment.index))
                            .frame(width: fontSize * 0.22, height: fontSize * 0.22)
                        Text(segment.name)
                            .font(.system(size: fontSize * 0.45, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .animation(.easeInOut(duration: 0.3), value: segment.index)
                } else if let roundText {
                    // 반복: 도는 동안 "3 / 27", 걸기 전에는 "× 27". 가운데 숫자는 이 회의 남은 시간이다.
                    Label(roundText, systemImage: "repeat")
                        .font(.system(size: fontSize * 0.45, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: roundText)
                        .accessibilityLabel(String(localized: "Round \(screenVM.timerVM.currentRound + 1) of \(screenVM.timerVM.rounds)"))
                } else if isProgressMode && !screenVM.timerVM.currentLabel.isEmpty {
                    // 타이머 라벨(예: "Mentoring")만 표시 — 상태 텍스트는 표시하지 않음
                    Text(screenVM.timerVM.currentLabel)
                        .font(.system(size: fontSize * 0.45, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                // ⚠️ 종을 끄는 동안 가운데가 그 종의 값을 말한다. 링 옆 배지는 손가락에 가려 지웠다.
                //    자리는 그대로 쓴다. 시간과 버튼을 치우고 끼우면 원 안이 흔들린다.
                centerTimeDisplay(fontSize: fontSize)
                    // 버튼이 물러나면 시간이 원 한가운데로 내려와 커진다. 자리(레이아웃)는 그대로라 돌아올 때 흔들리지 않는다.
                    .scaleEffect(controlsHidden ? bigTimeScale(fontSize: fontSize, centerDiameter: centerDiameter) : 1)
                    .offset(y: controlsHidden ? bigTimeOffset(fontSize: fontSize, buttonSize: buttonSize) : 0)
                    .opacity(bellReadoutVisible ? 0 : 1)
                    .overlay {
                        if let seconds = bellReadoutSeconds {
                            Text(seconds == 0
                                 ? AttributedString(String(localized: "Release to remove"))
                                 : DialAlertLine.emphasized(AlertPresets.label(seconds), items: [
                                    DialAlertLine.Emphasis(label: AlertPresets.label(seconds),
                                                           time: AlertPresets.timePart(seconds),
                                                           color: SectionPalette.color(AlertPresets.bellSectionIndex(
                                                               of: seconds, among: liveOffsets)))
                                 ]))
                                .font(.system(size: fontSize * (seconds == 0 ? 0.5 : 0.8), weight: .bold, design: .rounded))
                                .foregroundStyle(seconds == 0 ? DSColor.marker : Color.primary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .opacity(bellReadoutVisible ? 1 : 0)
                        }
                    }
                buttonRow(buttonSize: buttonSize)
                    // 안 보이는 버튼은 눌리지 않는다 — 첫 탭은 꺼내기만 한다(발표 중 스친 손에 멈추지 않게).
                    .allowsHitTesting(!controlsHidden)
                    .opacity(bellReadoutVisible ? 0 : 1)
                    .overlay {
                        if let seconds = bellReadoutSeconds, seconds > 0 {
                            // 발표자는 "시작하고 얼마나 지났나"로도 읽는다
                            Text(String(localized: "\(TimeMapper.mmss(max(0, screenVM.configuredMainSeconds - seconds))) after start"))
                                .font(.body)
                                .foregroundStyle(.secondary)
                                // 대기 중 버튼은 하나라 자리가 좁다. 글자 폭대로 그린다.
                                .fixedSize()
                                .opacity(bellReadoutVisible ? 1 : 0)
                        }
                    }
            }
            // 링 안쪽으로 가둔다 — 넘치면 그 부분이 링 위 조작을 먹는다
            .frame(maxWidth: centerDiameter)
            // 가운데 글(구간 이름·대본)은 앱의 쓰기 방향을 따른다.
            .environment(\.layoutDirection, appLayoutDirection)
        }
        // 다이얼은 시계다 — 아랍어처럼 오른쪽에서 왼쪽으로 쓰는 화면에서도 시계 방향으로 돈다
        // (iOS 시계 앱과 같다). 안 막으면 링·종·끌기 좌표가 거울처럼 뒤집혀 반시계로 돌았다.
        .environment(\.layoutDirection, .leftToRight)
        // 안쪽 줄이 생기고 사라질 때 빙 둘러 차오르게 한다.
        // 처음 화면에 나올 때(이미 60분이 넘은 설정을 복원한 경우)는 애니메이션 없이 그려 둔다 —
        // 아무 조작도 하지 않았는데 링이 혼자 도는 건 이상하다.
        .onAppear {
            innerRingReveal = hasSecondRow ? 1 : 0
            deferSectionNumbers()
            // 되살린 타이머는 막 건 것이 아니다
            runningHintExpired = screenVM.state == .running
            endSectionNaming()
        }
        // 값이 바뀔 때마다 숫자를 감추고 다시 예약한다 (드래그 중엔 계속 밀린다)
        .onChange(of: screenVM.mainAngle) { _, _ in deferSectionNumbers() }
        .onChange(of: screenVM.sortedOffsetsDesc) { _, _ in deferSectionNumbers() }
        .onChange(of: markerDragAngle) { _, _ in deferSectionNumbers() }
        .onChange(of: draggingBellSeconds) { _, seconds in
            if let seconds { bellReadoutSeconds = seconds }
        }
        .onChange(of: draggingMarkerOffset != nil) { _, isDragging in
            updateBellReadout(isDragging: isDragging)
        }
        .onChange(of: screenVM.state) { _, state in
            updateRunningHint(to: state)
            if !isTimeEditable { endSectionNaming() }
        }
        .onChange(of: isPresentationMode) { _, on in
            if !on { endSectionNaming() }
        }
        .onChange(of: focusedSectionIndex) { old, index in
            editingHoldTask?.cancel()
            // 포커스가 풀린 순간에만 잠깐 붙잡는다 — 곧 다른 구간이 잡히면 그 포커스가 대신 원을 비킨다.
            // ⚠️ 이 Task 안에서 포커스를 다시 읽지 않는다(QA-1). 시간이 되면 무조건 풀린다.
            guard old != nil, index == nil else {
                isHoldingSectionNaming = false
                return
            }
            isHoldingSectionNaming = true
            editingHoldTask = Task {
                try? await Task.sleep(for: .seconds(0.25))
                guard !Task.isCancelled else { return }
                isHoldingSectionNaming = false
            }
        }
        .onChange(of: draggingMarkerOffset) { _, _ in deferSectionNumbers() }
        .onChange(of: hasSecondRow) { _, appeared in
            withAnimation(.easeInOut(duration: 0.45)) {
                innerRingReveal = appeared ? 1 : 0
            }
        }
        .onChange(of: screenVM.state) { _, newState in
            let announcement: String
            switch newState {
            case .running:
                announcement = String(localized: "Timer started")
            case .paused:
                announcement = String(localized: "Timer paused")
            case .overtime:
                announcement = String(localized: "Timer finished, overtime counting")
            case .finished:
                announcement = String(localized: "Timer stopped")
            case .idle:
                announcement = String(localized: "Timer ready")
            }
            AccessibilityNotification.Announcement(announcement).post()
        }
    }

    /// 원이 세로로 쓰는 몫. **글자가 커지면 원이 먼저 양보한다.**
    /// ⚠️ 고정 55% 로 두면 큰 글씨 설정에서 위쪽(안내 카드·알림 칩)이 부풀어
    ///    원 아래 기기 칩이 탭 바 뒤로 밀려 겹치고, 알림 칩이 링 위로 올라탔다.
    ///    다 보이지 않는 큰 원보다 조금 작아도 전부 보이는 화면이 낫다.
    private var clockHeightRatio: CGFloat {
        switch dynamicTypeSize {
        case .accessibility3, .accessibility4, .accessibility5: return 0.34
        case .accessibility1, .accessibility2:                  return 0.40
        case .xxxLarge:                                         return 0.50
        default:                                                return 0.55
        }
    }

    /// 가로 몫도 같이 줄인다 — 큰 글씨에서는 원 옆 여백이 숨 쉴 자리가 된다.
    private var clockWidthRatio: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 0.72 : 0.85
    }

    /// 지금 주목해야 할 알림 — 끌고 있는 종, 없으면 방금 놓은 종.
    /// 배지·링 강조·다른 종 흐리기가 모두 이 값 하나를 따라간다.
    // MARK: - 다이얼 차오르기

    /// 그릴 첫 프레임부터 비워 둔다. 찬 원을 보였다가 비우면 깜빡인다.
    private func prepareDialFill() {
        #if DEBUG
        if ScreenshotScene.isActive { return }
        #endif
        guard !reduceMotion, screenVM.state == .idle, BlankStart.shouldPlayDialFill else { return }
        dialFillBellAngle = 0
        dialFillAngle = 0
    }

    /// 진행 중 링의 좌표 — 1초가 몇 바퀴인가. 짧은 타이머는 설정 시간이 한 바퀴, 60분을 넘으면 절대 각도다.
    private var progressLapsPerSecond: Double {
        let total = Double(max(1, screenVM.configuredMainSeconds))
        return total > Double(TimeMapper.secondsPerLap) ? 1 / Double(TimeMapper.secondsPerLap) : 1 / total
    }

    /// 멈추거나 끝나면 남은 호가 링을 따라 설정한 자리까지 되감긴다. 핸들과 종도 함께 간다.
    /// 끝났으면 남은 호가 0 이라 12시에서 핸들까지 차오르는 모습이 된다.
    /// 진행 중 링(설정 시간 = 한 바퀴)과 걸기 전 링(1° = 10초)은 좌표가 달라서, 남은 시간과 좌표를
    /// 같이 옮겨 가며 그린다. 바로 바꾸면 호가 순간이동했고, 비웠다가 다시 채우면 처음부터 다시 시작하는 것처럼 보였다.
    private func rewindDialOnStop() {
        let total = Double(max(1, screenVM.configuredMainSeconds))
        // 펼치는 도중에 멈췄으면 그 순간 그려진 좌표에서 되감는다
        let unfolding = rewind.flatMap { $0.followsLive ? $0 : nil }
        let fromSeconds = min(total, max(0, lastProgressRing.seconds ?? total))
        let fromScale = unfolding?.lapsPerSecond ?? lastProgressRing.lapsPerSecond ?? progressLapsPerSecond
        let toScale = idleLapsPerSecond
        guard !reduceMotion, dialFillAngle == nil, !mainDrag.isActive else { return }
        lastProgressRing.clear()
        let distance = abs(total * toScale - fromSeconds * fromScale)
        // 많이 되감을수록 조금 더 길게, 그래도 한 호흡 안에.
        play(DialRewind(fromSeconds: fromSeconds, toSeconds: total,
                        fromLapsPerSecond: fromScale, toLapsPerSecond: toScale, progress: 0),
             duration: 0.35 + 0.35 * min(1, distance))
    }

    /// 시작하면 걸기 전 링(1° = 10초)이 진행 중 링(설정 시간 = 한 바퀴)으로 펼쳐진다. 정지의 되감기를 거꾸로 돈다.
    /// 바로 바꾸면 10분짜리 호가 한 프레임 만에 꽉 찬 원이 되어 턱 하고 시작했다.
    private func unfoldDialOnStart() {
        guard !reduceMotion, screenVM.state == .running else { return }
        let total = Double(max(1, screenVM.configuredMainSeconds))
        let fromScale = idleLapsPerSecond
        let toScale = progressLapsPerSecond
        guard abs(toScale - fromScale) > .ulpOfOne else { return }
        play(DialRewind(followsLive: true, fromSeconds: total, toSeconds: total,
                        fromLapsPerSecond: fromScale, toLapsPerSecond: toScale, progress: 0),
             duration: 0.35 + 0.35 * min(1, abs(total * toScale - total * fromScale)))
    }

    /// 좌표를 갈아타는 장면 하나를 끝까지 돌린다.
    private func play(_ scene: DialRewind, duration: Double) {
        stopRewind()
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { rewind = scene }
        rewindTask = Task { @MainActor in
            let began = Date()
            while !Task.isCancelled {
                let t = min(1, Date().timeIntervalSince(began) / duration)
                withTransaction(transaction) { rewind?.progress = t }
                if t >= 1 { break }
                try? await Task.sleep(for: .milliseconds(16))
            }
            guard !Task.isCancelled else { return }
            withTransaction(transaction) { rewind = nil }
        }
    }

    /// 지금 그리는 좌표 장면. 막 시작해 펼치기가 아직 걸리지 않은 순간도 출발점(걸기 전 좌표)으로 그린다.
    private var activeMorph: DialRewind? {
        if let rewind { return rewind }
        guard !reduceMotion else { return nil }
        // 원의 한 바퀴 길이가 막 바뀌었다(10분 ↔ 60분): 아직 바뀌기 전 원
        if !isProgressMode, !drawnAsProgress, dialFillAngle == nil,
           let drawn = drawnLapSeconds, drawn != dialLap {
            let seconds = Double(screenVM.mainMinutes * 60 + screenVM.mainSeconds)
            return DialRewind(fromSeconds: seconds, toSeconds: seconds,
                              fromLapsPerSecond: 1 / Double(drawn), toLapsPerSecond: idleLapsPerSecond, progress: 0)
        }
        guard isProgressMode != drawnAsProgress else { return nil }
        let total = Double(max(1, screenVM.configuredMainSeconds))
        let idleScale = idleLapsPerSecond
        if isProgressMode {
            // 막 시작했다: 아직 걸기 전 좌표
            return DialRewind(followsLive: true, fromSeconds: total, toSeconds: total,
                              fromLapsPerSecond: idleScale, toLapsPerSecond: progressLapsPerSecond, progress: 0)
        }
        // 막 멈췄거나 끝났다: 아직 마지막으로 그린 진행 중 링
        return DialRewind(fromSeconds: min(total, max(0, lastProgressRing.seconds ?? total)), toSeconds: total,
                          fromLapsPerSecond: lastProgressRing.lapsPerSecond ?? progressLapsPerSecond,
                          toLapsPerSecond: idleScale, progress: 0)
    }

    /// 장면이 그리는 남은 시간 — 시작할 때는 실제로 줄어드는 값을 그대로 쓴다.
    private func morphSeconds(_ scene: DialRewind) -> Double {
        scene.followsLive ? ringRemaining : scene.seconds
    }

    private func stopRewind() {
        rewindTask?.cancel()
        rewindTask = nil
        guard rewind != nil else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { rewind = nil }
    }

    /// 안쪽 줄까지 가면 두 번에 나눈다. 핸들이 줄을 옮기는 자리가 호가 도착하는 자리와 같아야 한다.
    /// ⚠️ 종은 호와 함께 와야 해서 곡선 없이 일정한 속도다. 곡선을 넣으면 종 시각도 다시 계산해야 한다.
    private func playDialFill() async {
        try? await Task.sleep(for: .seconds(0.45))
        guard !Task.isCancelled, dialFillAngle != nil else { return }
        let target = screenVM.mainAngle
        guard target > 0 else { return finishDialFill() }
        BlankStart.markDialFillPlayed()
        dialFillIsPlaying = true

        // 길어도 길게 끌지 않는다. 대기 시간이 되면 넛지가 아니다.
        let duration = 0.6 + 0.5 * min(1, target / TimeMapper.maxAngle)
        let bells = screenVM.selectedOffsets.map { idleAngle(ofSeconds: $0) }.filter { $0 < target }
        // 들르는 자리: 종들, 줄이 바뀌는 한 바퀴, 핸들
        let stops = Set(bells + (target > 360 ? [360] : []) + [target]).sorted()
        withAnimation(.linear(duration: duration * min(target, 360) / target)) { dialFillAngle = min(target, 360) }
        var previous = 0.0
        for stop in stops {
            try? await Task.sleep(for: .seconds(duration * (stop - previous) / target))
            guard !Task.isCancelled, dialFillIsPlaying else { return }
            previous = stop
            if stop == 360, target > 360 {
                withAnimation(.linear(duration: duration * (target - 360) / target)) { dialFillAngle = target }
            }
            if bells.contains(stop) {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { dialFillBellAngle = stop }
            }
        }
        dialFillArrived = true
        finishDialFill()
    }

    /// 손이 닿으면 바로 끝난 모습이 된다. 조작을 기다리게 하면 고장으로 읽힌다.
    private func finishDialFill() {
        guard dialFillAngle != nil else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            dialFillIsPlaying = false
            dialFillAngle = nil
        }
    }

    /// 진하게 그릴 구간 — 도는 중이면 지금 구간, 걸기 전이면 **제일 먼저 줄어들 구간**.
    /// 나머지가 물러나 있어 어디서부터 줄어드는지 시작하기 전에 읽힌다.
    /// 끄는 동안에는 경계를 봐야 하므로 전부 진하게 둔다.
    private var activeSectionIndex: Int? {
        guard dialFillAngle == nil, !bellReadoutVisible, !mainDrag.isActive,
              !screenVM.selectedOffsets.isEmpty else { return nil }
        guard isProgressMode else { return 0 }
        let total = screenVM.configuredMainSeconds
        return TimerSections.progress(mainSeconds: total, alertOffsets: screenVM.selectedOffsets,
                                      elapsedSec: max(0, total - Int(remaining.rounded())))?.index
    }

    /// 줄어드는 방향을 가리키는 표시. 걸기 전에는 흰 핸들 앞에 있고, 시작한 뒤에도 호 끝을 따라 잠깐 남는다.
    /// 시간은 12시 쪽(반시계)으로 줄어든다. 지금 구간이 너무 짧으면 자리가 없어 그리지 않는다.
    @ViewBuilder
    private func firstShrinkHint(size: CGFloat, lineWidth: CGFloat) -> some View {
        let isRunning = screenVM.state == .running
        // 알림 종과 같은 좌표계로 잰다. 도는 동안은 설정 시간이 한 바퀴일 수 있다.
        let total = Double(max(1, screenVM.configuredMainSeconds))
        let degreesPerSecond = isRunning && !usesAbsoluteRing ? 360 / total : idleLapsPerSecond * 360
        let headAngle = isRunning
            ? Double(usesAbsoluteRing ? remainingLaps : ratio) * 360
            : screenVM.mainAngle
        // 설정 시간이 한 바퀴인 동안은 막 시작해 360° 여도 바깥 줄이다. 안쪽으로 들어갔다 나오면 안 된다.
        let radius = (isRunning && !usesAbsoluteRing ? size : ringSize(forAngle: headAngle, size: size, lineWidth: lineWidth)) / 2
        let gap = Double(lineWidth * 1.2 / max(1, radius)) * 180 / .pi
        let sectionEnd = screenVM.selectedOffsets
            .map { Double($0) * degreesPerSecond }
            .filter { $0 < headAngle }
            .max() ?? 0
        if isTimeEditable || (isRunning && !runningHintExpired), dialFillAngle == nil, activeMorph == nil,
           !bellReadoutVisible, !mainDrag.isActive,
           headAngle - sectionEnd > gap * 2 {
            Image(systemName: "chevron.left.2")
                .font(.system(size: lineWidth * 0.55, weight: .heavy))
                .foregroundStyle(.white)
                .opacity(shrinkHintPulse ? 1 : 0.6)
                // 호 끝과 같이 돌아야 도는 동안 함께 움직인다
                .offset(y: -radius)
                .rotationEffect(.degrees(headAngle - gap))
                // 걸고 멈추는 순간은 바로 바꾼다 — 초 애니메이션을 태우면 대기 링 ↔ 실행 링이 보간돼 휘감아 돌았다.
                // 시작하면 펼쳐지고(`unfoldDialOnStart`), 멈추거나 끝나면 남은 호가 되감긴다(`rewindDialOnStop`).
                .transaction(value: isProgressMode) { $0.animation = nil }
                .animation(ringTickAnimation, value: remaining)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onAppear {
                    guard !reduceMotion else {
                        shrinkHintPulse = true
                        return
                    }
                    withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                        shrinkHintPulse = true
                    }
                }
                .onDisappear { shrinkHintPulse = false }
                .transition(.opacity)
        }
    }

    /// 처음 걸었을 때만 보여 준다. 일시정지했다 이어 갈 때는 이미 본 사람이다.
    private func updateRunningHint(to state: TimerState) {
        runningHintTask?.cancel()
        switch state {
        case .running where !runningHintExpired:
            runningHintTask = Task {
                try? await Task.sleep(for: .seconds(Self.runningHintSeconds))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: Self.bellReadoutFade)) { runningHintExpired = true }
            }
        case .idle, .finished:
            runningHintExpired = false
        default:
            runningHintExpired = true
        }
    }

    /// 종을 잡으면 천천히 바뀌고, 놓으면 정해진 값을 읽을 틈을 준 뒤 돌아온다.
    /// 지운 종과 핸들로 넘어간 경우는 머물지 않는다 — 없는 종의 값이나 다른 조작의 안내가 남는다.
    private func updateBellReadout(isDragging: Bool) {
        bellReadoutTask?.cancel()
        guard !isDragging else {
            withAnimation(.easeInOut(duration: Self.bellReadoutFade)) { bellReadoutVisible = true }
            return
        }
        let holds = !mainDrag.isActive && bellReadoutSeconds != 0
        bellReadoutTask = Task {
            if holds {
                try? await Task.sleep(for: .seconds(Self.bellReadoutHold))
                guard !Task.isCancelled else { return }
            }
            withAnimation(.easeInOut(duration: Self.bellReadoutFade)) { bellReadoutVisible = false }
        }
    }

    /// 지금 끌고 있는 종이 울릴 시점(종료 전 초). 끌고 있지 않으면 nil.
    private var draggingBellSeconds: Int? {
        draggingMarkerOffset == nil ? nil : TimeMapper.angleToSeconds(from: markerDragAngle, lapSeconds: dialLap)
    }

    private var highlightedMarker: (seconds: Int, angle: Double)? {
        if draggingMarkerOffset != nil {
            return (TimeMapper.angleToSeconds(from: markerDragAngle, lapSeconds: dialLap), markerDragAngle)
        }
        if let sec = lingeringMarkerOffset {
            return (sec, idleAngle(ofSeconds: sec))
        }
        return nil
    }

    /// 줄어드는 호의 움직이는 끝점 표시 — 대기 중 드래그 핸들과 같은 시각 언어(흰 원)
    private func progressEdgeDot(size: CGFloat, lineWidth: CGFloat) -> some View {
        let angle = activeMorph.map { morphSeconds($0) * $0.lapsPerSecond * 360 }
            ?? Double(usesAbsoluteRing ? remainingLaps : ratio) * 360.0
        return Circle()
            .fill(.white)
            .frame(width: lineWidth * 0.9, height: lineWidth * 0.9)
            .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 0)
            // 두 줄일 때는 끝점도 지금 줄어드는 줄 위에 있어야 한다
            .offset(x: ringSize(forAngle: angle, size: size, lineWidth: lineWidth) / 2)
            .animation(Self.lapChangeAnimation, value: isSecondLap(angle))
            .rotationEffect(.degrees(angle))
            .rotationEffect(.degrees(-90))
            // 걸고 멈추는 순간은 바로 바꾼다 — 초 애니메이션을 태우면 대기 링 ↔ 실행 링이 보간돼 휘감아 돌았다.
            // 시작하면 펼쳐지고(`unfoldDialOnStart`), 멈추거나 끝나면 남은 호가 되감긴다(`rewindDialOnStop`).
            .transaction(value: isProgressMode) { $0.animation = nil }
            .animation(ringTickAnimation, value: remaining)
            .accessibilityHidden(true)
    }

    /// 엔진은 0.5초마다 값을 준다(`TimerEngine`). 짧은 타이머는 그 한 칸이 커서(40초면 4.5°) 링이 뚝뚝 끊긴다.
    /// 다음 값까지 같은 길이로 이어 준다. 30분이 넘으면 한 칸이 눈에 보이지 않아 다시 그리지 않는다(배터리).
    /// 대기 화면에서 시작 뒤의 구간 카운트다운 몫 높이를 맡아 둘 때인가(세로·타이머 모드·구간이 둘 이상).
    private var reservesCountdownSpace: Bool {
        !isPresentationMode && derivedSegments.count > 1 && !fold.isUnfolded
            && verticalSizeClass != .compact
    }

    private var ringTickAnimation: Animation? {
        guard screenVM.state == .running, screenVM.configuredMainSeconds <= 1800, !reduceMotion else { return nil }
        return .linear(duration: 0.5)
    }

    /// 링을 알림 경계로 나눠 구간 색으로 칠할 때인가.
    ///
    /// 종을 잡고 있는 동안에는 **끄고** 단색 + `alertSplitArc`(시작 후/종료 전 2색)로 돌아간다.
    /// 그때 화면의 주인공은 드래그 배지 두 줄이고, 배지 줄 색과 링 구간 색이 어긋나면
    /// 어느 숫자가 어디인지 읽히지 않기 때문이다(CLAUDE.md의 배지·링 색 규칙).
    /// 종을 잡고 있는 동안에도 **그대로 둔다**. 예전에는 잡는 순간 주황/강조색 2색 분할로 갈아탔는데,
    /// 이미 구간마다 색이 있는 링에서 굳이 다른 색 체계로 바꾸면 "지금 만지는 구간이 어디였더라"를
    /// 다시 찾아야 한다. 대신 드래그 배지 두 줄이 **그 구간들의 색**을 따라간다.
    /// **진행 중에도 그대로 유지한다.** 알림으로 나뉜 링이 시작하자마자 단색으로 바뀌면
    /// "지금 몇 번째 구간을 지나고 있나"가 사라진다 — 발표 중에 가장 알고 싶은 게 그건데.
    /// 남은 호만 줄어들고 색 경계는 그 자리에 그대로 있어서, 경계를 지날 때마다 색이 하나씩 없어진다.
    /// 오버타임에서는 그릴 호 자체가 없어(0) 빨간 단색 경로로 넘긴다.
    private var showsAlertSectionColors: Bool {
        !liveOffsets.isEmpty && screenVM.state != .overtime
    }

    /// 이중 링의 **안쪽 링** — "이 구간이 얼마 남았나".
    ///
    /// 바깥(본 링)은 전체가 얼마 남았나를, 안쪽은 지금 구간이 얼마 남았나를 말한다.
    /// 원은 각도라 서로 다른 자리에 놓인 두 호를 비교하는 걸 잘 못 하는데, 층을 나누면
    /// 두 질문이 각자 자기 자리를 갖는다.
    ///
    /// 지금 지나는 중인 구간. 구간이 하나뿐이거나(안쪽이 바깥과 같은 말) 오버타임이면 없다.
    private var sectionProgress: TimerSections.Progress? {
        guard isProgressMode, screenVM.state != .overtime else { return nil }
        guard let progress = TimerSections.progress(mainSeconds: screenVM.configuredMainSeconds,
                                                    alertOffsets: screenVM.selectedOffsets,
                                                    elapsedSec: elapsedSec),
              progress.isDivided else { return nil }
        return progress
    }

    /// 한 바퀴(60분)를 넘어간 시간은 **안쪽 줄**에 그린다.
    /// 다이얼 최대가 2바퀴(120분, `TimeMapper.maxAngle`)라 줄은 둘이면 충분하다.
    private func innerRingSize(_ size: CGFloat, lineWidth: CGFloat) -> CGFloat {
        size - lineWidth * 2.6
    }

    /// 60분 경계에서 줄이 바뀌는 순간, 반지름이 뚝 끊기면 손에서 튕겨 나간 것처럼 보인다.
    /// **각도는 손끝을 그대로 따라가고(애니메이션 금지 — 미끄러지는 느낌이 난다),
    /// 줄 사이를 옮겨 가는 이동만** 짧게 미끄러뜨린다.
    private static let lapChangeAnimation: Animation = .easeInOut(duration: 0.22)

    /// 이 각도가 두 번째 바퀴(안쪽 줄)에 속하는가 — 애니메이션 트리거 값
    private func isSecondLap(_ angle: Double) -> Bool { angle > 360 }

    /// 이 각도가 놓일 줄의 지름 — 호·종 노브·드래그 핸들이 **모두 이 하나를 따라야**
    /// 60분을 넘겼을 때 종만 바깥에 남는 식으로 어긋나지 않는다.
    private func ringSize(forAngle angle: Double, size: CGFloat, lineWidth: CGFloat) -> CGFloat {
        // 딱 한 바퀴(10분 원의 10:00)는 아직 바깥 줄이다 — 호가 바깥 줄에서 끝난다.
        angle > 360 ? innerRingSize(size, lineWidth: lineWidth) : size
    }

    /// 전체 호를 알림 경계로 자른 지점들 (1.0 = 한 바퀴, 바퀴 구분 없는 절대 좌표)
    private func sectionBounds(arcEnd: CGFloat) -> [CGFloat] {
        [0] + markers.filter { $0 > 0 && $0 < arcEnd }.sorted() + [arcEnd]
    }

    /// 이번 프레임에 링을 **어떻게 그릴지** 정한다. 그리는 일은 `TimerDialRings` 가 한다 —
    /// 링이 이상해 보일 때 값이 틀렸는지(여기) 그림이 틀렸는지(저기)를 갈라 보기 위해서다.
    private func ringPlan(size: CGFloat, lineWidth: CGFloat) -> TimerDialRings.Plan {
        let outer: CGFloat
        let inner: CGFloat
        let color: Color

        if let rewind = activeMorph {
            // 정지 뒤 되감기: 남은 시간과 좌표 둘 다 설정 쪽으로 옮겨 가며 같은 링을 그린다.
            let rows = DialRing.rows(laps: CGFloat(morphSeconds(rewind) * rewind.lapsPerSecond))
            (outer, inner, color) = (rows.outer, rows.inner, Color.accentColor)
        } else if screenVM.state == .running || screenVM.state == .paused {
            // 실행/Pause 중: 남은 시간이 줄어드는 링.
            // 짧은 타이머는 비율(설정 시간 = 한 바퀴), 60분을 넘으면 절대 각도라 두 줄이 유지된다.
            let rows = DialRing.rows(laps: usesAbsoluteRing ? remainingLaps : ratio)
            (outer, inner, color) = (rows.outer, rows.inner, Color.accentColor)
        } else if screenVM.state == .overtime {
            // 오버타임: 빨간 원 (음수 시간은 각도로 바꾸지 않고 0으로 둔다)
            (outer, inner, color) = (0, 0, Color.red)
        } else {
            // 대기/Done: 설정한 시간을 절대 각도로(60분 원이면 1° = 10초, 10분 이하는 10분 원 — `dialLap`)
            let rows = DialRing.rows(laps: CGFloat(max(0, screenVM.mainAngle) / 360.0))
            (outer, inner, color) = (rows.outer, rows.inner, Color.accentColor)
        }

        return TimerDialRings.Plan(
            size: size,
            lineWidth: lineWidth,
            innerSize: innerRingSize(size, lineWidth: lineWidth),
            outerFraction: outer,
            innerFraction: inner,
            // 설정 시간 전체 길이(바퀴 수 포함) — 구간 색 분할이 바퀴를 걸쳐도 이어지도록
            totalFraction: isProgressMode || activeMorph != nil
                ? outer + inner
                : CGFloat(max(0, screenVM.mainAngle) / 360.0),
            innerRingReveal: innerRingReveal,
            markers: activeMorph.map { r in liveOffsets.sorted().map { CGFloat(Double($0) * r.lapsPerSecond) } } ?? markers,
            showsSectionColors: showsAlertSectionColors,
            plainColor: color,
            focusedSectionIndex: focusedSectionIndex,
            activeSectionIndex: activeSectionIndex,
            fillLaps: dialFillAngle.map { CGFloat($0 / 360) } ?? DialFillMask.noMask,
            showsSectionNumbers: showsSectionNumbers,
            isProgress: isProgressMode
        )
    }

    /// 다른 종이 물러나는 것도 원 가운데가 바뀌는 속도에 맞춘다
    private var highlightAnimation: Animation {
        highlightedMarker != nil
            ? .easeInOut(duration: Self.bellReadoutFade)
            : .easeOut(duration: Self.dissolveDuration)
    }

    /// 흰 핸들이 서는 각도 — 차오르는 중이면 차오른 자리, 되감는 중이면 되감긴 자리.
    private var handleAngle: Double {
        dialFillAngle ?? activeMorph.map { morphSeconds($0) * $0.lapsPerSecond * 360 } ?? screenVM.mainAngle
    }

    private func dragPointer(size: CGFloat, lineWidth: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(.white)
                .frame(width: lineWidth, height: lineWidth)
                .raisedKnob(isHeld: mainDrag.isActive)
                // 링을 따라 돌아도 빛은 늘 위에서 온다
                .rotationEffect(.degrees(90 - (handleAngle)))
                // 잡는 자리는 보이는 크기보다 넓게 — 선 두께(약 25pt)만으로는 손끝이 자꾸 빗나간다.
                // 종 노브(lineWidth * 2.8)와 같은 크기로 맞춘다.
                .frame(width: lineWidth * 2.8, height: lineWidth * 2.8)
                .contentShape(Circle())
                // 설정 시간이 60분을 넘으면 호가 안쪽 줄로 넘어가므로 핸들도 같이 간다.
                // 줄이 바뀌는 그 순간만 미끄러지듯 옮겨 간다(각도는 손끝 그대로).
                .offset(x: ringSize(forAngle: handleAngle, size: size, lineWidth: lineWidth) / 2)
                .animation(Self.lapChangeAnimation, value: isSecondLap(handleAngle))
                .rotationEffect(.degrees(handleAngle))
                .gesture(dragGesture(size: size))
                .rotationEffect(.init(degrees: -90))
        }
        .frame(width: size, height: size)
        .coordinateSpace(name: Self.dialSpace)
        // 손끝의 딸깍 — **스냅된 값**이 한 칸 바뀔 때만 온다(각도에 반응시키면 초당 수십 번 울린다)
        .dialTickFeedback(mainDrag.isActive ? TimeMapper.angleToSeconds(from: screenVM.mainAngle, lapSeconds: dialLap) : nil)
        .dialGrabFeedback(isDragging: mainDrag.isActive)
        .accessibilityHidden(true)
    }

    /// **링을 두 번 눌러 알림을 더한다**(예전의 `+ 알림 추가` 버튼 자리). 누른 각도가 곧 그 알림의 시각이다.
    /// ⚠️ 링 근처만 받는다. 원 가운데는 시간·버튼 자리라 거기서 두 번 누른 것은 알림을 만들 뜻이 아니다.
    /// ⚠️ **개수 한도는 없다** — 게이트를 다시 끼워 넣지 말 것(`ProGate` 머리말).
    private func ringAddTarget(size: CGFloat, lineWidth: CGFloat) -> some View {
        Circle()
            .fill(Color.clear)
            .frame(width: size + lineWidth * 2, height: size + lineWidth * 2)
            .contentShape(Circle())
            .gesture(
                SpatialTapGesture(count: 2)
                    .onEnded { value in
                        let side = size + lineWidth * 2
                        addAlert(at: value.location, center: CGPoint(x: side / 2, y: side / 2),
                                 size: size, lineWidth: lineWidth)
                    }
            )
            .accessibilityHidden(true)
    }

    private func addAlert(at point: CGPoint, center: CGPoint, size: CGFloat, lineWidth: CGFloat) {
        let distance = hypot(point.x - center.x, point.y - center.y)
        let outer = size / 2
        let inner = innerRingSize(size, lineWidth: lineWidth) / 2
        let total = screenVM.mainMinutes * 60 + screenVM.mainSeconds
        // 60분을 넘으면 두 번째 바퀴가 안쪽 줄이다. 어느 줄을 눌렀는지로 바퀴를 고른다.
        let hasSecondLap = usesAbsoluteRing && total > dialLap
        let onInnerLap = hasSecondLap && abs(distance - inner) < abs(distance - outer)
        let ringRadius = onInnerLap ? inner : outer
        guard abs(distance - ringRadius) <= lineWidth * 1.6 else { return }

        var angle = TimeMapper.ringAngle(at: point, center: center)
        if onInnerLap { angle += 360 }
        let seconds = usesAbsoluteRing
            ? TimeMapper.angleToSeconds(from: angle, lapSeconds: dialLap)
            // 비율 링(60분 초과가 아닌 실행 좌표)일 때는 10초 단위로만 맞춘다
            : Int((Double(total) * angle / 360 / 10).rounded()) * 10
        guard seconds > 0, seconds < total, !screenVM.selectedOffsets.contains(seconds) else { return }

        finishDialFill()
        // 작은 원이 살짝 넘치듯 커지며 자리 잡는다
        withAnimation(.spring(response: 0.35, dampingFraction: 0.62)) {
            _ = screenVM.selectedOffsets.insert(seconds)
            screenVM.justRemovedAlert = nil
            screenVM.lastAddedAlert = seconds
        }
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    private func dragGesture(size: CGFloat) -> some Gesture {
        let center = CGPoint(x: size / 2, y: size / 2)

        // 좌표계만 고정 좌표계로 바꾼다 — 인식 거리는 그대로 둬야 좌우 스와이프 페이지 넘김을 안 뺏는다
        return DragGesture(coordinateSpace: .named(Self.dialSpace))
            .onChanged { value in
                updateDialDrag(start: value.startLocation, location: value.location, center: center)
            }
            .onEnded { _ in endDialDrag() }
    }

    /// `start` 가 없으면 지금 손끝에서 잡는다(겹친 종에서 넘어온 드래그).
    private func updateDialDrag(start: CGPoint? = nil, location: CGPoint, center: CGPoint) {
        finishDialFill()
        showDragTooltip = true
        dragTooltipLingerTask?.cancel()

        if !mainDrag.isActive {
            // 놓을 때까지 원의 한 바퀴 길이를 붙잡는다 — 끄는 중에 바뀌면 핸들이 손끝에서 튄다.
            screenVM.beginDialDrag()
            mainDrag.begin(at: start ?? location,
                           center: center,
                           knobAngle: screenVM.mainAngle)
        }

        screenVM.mainAngle = mainDrag.update(to: location,
                                             center: center,
                                             maxAngle: TimeMapper.maxAngle)
        dragTooltipAngle = screenVM.mainAngle - 90
    }

    private func endDialDrag() {
        mainDrag.end()
        // 10초 단위 자리로 맞추고, 총 시간이 10분을 넘나들었으면 원이 그에 맞춰 바뀐다(`refitDialLap`).
        screenVM.endDialDrag()
        dragTooltipAngle = screenVM.mainAngle - 90
        // 손을 놓은 뒤에도 잠시 유지
        dragTooltipLingerTask = Task {
            try? await Task.sleep(for: .seconds(Self.tooltipLingerSeconds))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: Self.dissolveDuration)) {
                showDragTooltip = false
            }
        }
    }

    private func dragTooltip(size: CGFloat, availableWidth: CGFloat) -> some View {
        let timeText = mmss(sec: screenVM.mainSeconds, min: screenVM.mainMinutes)
        let distance = size / 2 + 32
        let rawX = cos(dragTooltipAngle * .pi / 180) * distance
        // ⚠️ 여기엔 자르는 코드가 아예 없어서 3시·9시 방향에서 화면 밖으로 나갔다.
        //    배지와 같은 규칙으로 화면 안에 가둔다(어림 반폭 44pt + 여백 8pt).
        let limit = max(0, availableWidth / 2 - 44 - 8)
        let xOffset = min(max(rawX, -limit), limit)
        let yOffset = sin(dragTooltipAngle * .pi / 180) * distance

        return Text(timeText)
            .font(.body.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)                       // 타이머 숫자는 접히지 않는다
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.accentColor)
            .foregroundStyle(.white)
            .cornerRadius(10)
            .offset(x: xOffset, y: yOffset)
            .accessibilityHidden(true)
    }

    /// 알림 노브 — 상태에 따라 역할이 달라진다:
    /// - 대기/Done: 크게 표시 + 드래그로 알림 시점 조절
    /// - 실행/일시정지/오버타임: 작게 표시만 (비율 위치), 이미 울린 알림은 흐리게
    private func alertKnobs(size: CGFloat, lineWidth: CGFloat) -> some View {
        let sortedOffsets = Array(screenVM.selectedOffsets.sorted())
        let total = CGFloat(max(1, screenVM.configuredMainSeconds))
        let isHighlighting = highlightedMarker != nil
        return ZStack {
            ForEach(sortedOffsets, id: \.self) { offsetSec in
                let baseAngle: Double = activeMorph.map { Double(offsetSec) * $0.lapsPerSecond * 360 }
                    ?? (usesAbsoluteRing
                        ? idleAngle(ofSeconds: offsetSec)
                        : Double(CGFloat(offsetSec) / total) * 360.0)
                let displayAngle = draggingMarkerOffset == offsetSec ? markerDragAngle : baseAngle
                let isDraggingThis = draggingMarkerOffset == offsetSec
                // 방금 놓은 종도 배지가 남아 있는 동안은 계속 주인공이다
                let isFocused = isDraggingThis
                    || (draggingMarkerOffset == nil && lingeringMarkerOffset == offsetSec)
                // 하나를 옮기는 동안 나머지는 물러나 있어야 어느 종을 만지는지 헷갈리지 않는다
                let dimmed = isHighlighting && !isFocused
                // 좌표계와 무관하게 "남은 시간이 이 알림 지점을 지났나"로 판단한다
                let fired = isProgressMode && remaining <= TimeInterval(offsetSec)
                // 손을 떼는 순간 크기가 2.0 → 1.6 으로 바뀌면 종이 한 번 튄다.
                // 배지가 남아 있는 동안(=주인공인 동안)은 크기도 그대로 두고,
                // 배지가 녹아 사라질 때 같이 작아진다.
                let knobScale: CGFloat = isTimeEditable ? (isFocused ? 2.0 : 1.6) : 1.15
                // 지금 놓으면 지워지는 자리다. 놓기 전에 미리 흐려서, 놓는 순간이 놀랍지 않게 한다.
                let willRemove = isDraggingThis && TimeMapper.angleToSeconds(from: markerDragAngle, lapSeconds: dialLap) == 0
                // 나타나고 사라지는 기준점 = 그 종이 놓인 자리. 바깥 틀은 원 한가운데라,
                // 기준점을 안 주면 종이 가운데에서 날아왔다(제보 2026-11-17).
                let knobFrame = lineWidth * 2.8
                let knobRadius = ringSize(forAngle: displayAngle, size: size, lineWidth: lineWidth) / 2
                let knobPhi = (displayAngle - 90) * .pi / 180
                let knobAnchor = knobFrame > 0
                    ? UnitPoint(x: 0.5 + knobRadius * cos(knobPhi) / knobFrame,
                                y: 0.5 + knobRadius * sin(knobPhi) / knobFrame)
                    : .center

                ZStack {
                    Circle()
                        // 그 종이 끝내는 구간의 색 — 링과 아래 문장의 시간이 같은 색이다
                        .fill(SectionPalette.color(AlertPresets.bellSectionIndex(
                            of: isDraggingThis ? TimeMapper.angleToSeconds(from: markerDragAngle, lapSeconds: dialLap) : offsetSec,
                            among: liveOffsets)))
                        .raisedKnob(isHeld: isFocused)
                    Image(systemName: fired ? "bell.slash.fill" : "bell.fill")
                        .font(.system(size: lineWidth * 0.7 * (isTimeEditable ? 1.0 : 0.8), weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: lineWidth * knobScale, height: lineWidth * knobScale)
                .opacity(fired || willRemove ? 0.35 : (dimmed ? 0.25 : 1.0))
                // 호가 지나간 자리에 종이 하나씩 나타난다
                .scaleEffect(dialFillAngle != nil && baseAngle > dialFillBellAngle ? 0.3 : 1)
                .opacity(dialFillAngle != nil && baseAngle > dialFillBellAngle ? 0 : 1)
                // 링을 따라 돌아도 종 아이콘은 똑바로 서 있도록 역회전
                .rotationEffect(.degrees(90 - displayAngle))
                .frame(width: lineWidth * 2.8, height: lineWidth * 2.8)
                .contentShape(Circle())
                // 60분을 넘어간 종은 그 시간이 그려진 안쪽 줄에 붙는다(줄 이동만 부드럽게)
                .offset(x: ringSize(forAngle: displayAngle, size: size, lineWidth: lineWidth) / 2)
                .animation(Self.lapChangeAnimation, value: isSecondLap(displayAngle))
                .rotationEffect(.degrees(displayAngle))
                    // **두 번** 눌러야 지운다. 한 번 탭으로 지우면 종을 잡으려다 스친 손가락에 알림이 사라진다.
                    // 되돌리기는 `DialAlertLine` 이 잠깐 띄운다.
                    .onTapGesture(count: 2) {
                        guard isTimeEditable else { return }
                        finishDialFill()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            _ = screenVM.selectedOffsets.remove(offsetSec)
                            screenVM.justRemovedAlert = offsetSec
                        }
                    }
                    .gesture(
                        DragGesture(coordinateSpace: .named(Self.alertSpace))
                            .onChanged { value in
                                finishDialFill()
                                let center = CGPoint(x: size / 2, y: size / 2)
                                if markerDragHandedToDial {
                                    updateDialDrag(location: value.location, center: center)
                                    return
                                }

                                if draggingMarkerOffset != offsetSec {
                                    draggingMarkerOffset = offsetSec
                                    markerDrag.begin(
                                        at: value.startLocation,
                                        center: center,
                                        knobAngle: idleAngle(ofSeconds: offsetSec)
                                    )
                                }
                                markerLingerTask?.cancel()
                                lingeringMarkerOffset = nil

                                let mainSec = screenVM.mainMinutes * 60 + screenVM.mainSeconds
                                markerDragAngle = markerDrag.update(
                                    to: value.location,
                                    center: center,
                                    // 알림은 총 시간보다 10초 앞이어야 의미가 있다
                                    maxAngle: DialDragTracker.maxAlertAngle(totalSeconds: mainSec, lapSeconds: dialLap)
                                )
                                // 짧은 타이머는 종과 핸들이 겹친다. 시계 방향으로 더 끌면 핸들을 잡으려던 것이다.
                                let grabSpan = lineWidth * 2.8 / (size / 2) * 180 / .pi
                                if DialDragTracker.shouldHandOffToDial(
                                    rawAngle: markerDrag.rawAngle,
                                    maxAlertAngle: DialDragTracker.maxAlertAngle(totalSeconds: mainSec, lapSeconds: dialLap),
                                    bellAngle: baseAngle,
                                    dialAngle: screenVM.mainAngle,
                                    grabSpanDegrees: grabSpan
                                ) {
                                    markerDrag.end()
                                    draggingMarkerOffset = nil
                                    markerDragHandedToDial = true
                                    updateDialDrag(location: value.location, center: center)
                                }
                            }
                            .onEnded { _ in
                                if markerDragHandedToDial {
                                    markerDragHandedToDial = false
                                    endDialDrag()
                                    return
                                }
                                markerDrag.end()
                                guard let dragOffset = draggingMarkerOffset else { return }
                                let newSec = TimeMapper.angleToSeconds(from: markerDragAngle, lapSeconds: dialLap)
                                let mainSec = screenVM.mainMinutes * 60 + screenVM.mainSeconds
                                let keeps = newSec > 0 && newSec < mainSec

                                // ⚠️ 손을 뗄 때 **애니메이션을 걸지 않는다.**
                                //    ForEach 의 id 가 알림 초라서, 지웠다가 다시 넣는 순간
                                //    SwiftUI 는 "다른 종이 사라지고 새 종이 나타났다"고 보고
                                //    `.transition(.scale + .opacity)` 를 재생한다 — 종이 펑 튀어
                                //    보이던 정체가 이거다. 각도도 10초 스냅 때문에 조금 움직이는데,
                                //    그것까지 0.2초 동안 미끄러지면 손을 뗀 자리에서 벗어나 보인다.
                                //    **지우는** 경우도 페이드 없이 바로 없앤다. 천천히 녹으면 링은 이미 합쳐졌는데
                                //    종만 남아 "지워졌나?"를 되묻게 된다. 지워진다는 신호는 놓기 전의 `willRemove` 가 준다.
                                var transaction = Transaction()
                                transaction.disablesAnimations = true
                                withTransaction(transaction) {
                                    screenVM.selectedOffsets.remove(dragOffset)
                                    if keeps {
                                        screenVM.selectedOffsets.insert(newSec)
                                        // 놓은 자리의 배지를 잠시 유지 — 그동안 종도 큰 채로 남는다
                                        lingeringMarkerOffset = newSec
                                    }
                                    draggingMarkerOffset = nil
                                }

                                guard keeps else { return }
                                markerLingerTask = Task {
                                    try? await Task.sleep(for: .seconds(Self.tooltipLingerSeconds))
                                    guard !Task.isCancelled else { return }
                                    withAnimation(.easeOut(duration: Self.dissolveDuration)) {
                                        lingeringMarkerOffset = nil
                                    }
                                }
                            },
                        including: isTimeEditable ? .all : .none
                    )
                    .rotationEffect(.init(degrees: -90))
                    // 알림을 더하면 그 자리에서 작은 원이 커지며 생기고, 지우면 그 자리로 줄어든다
                    .transition(reduceMotion
                                ? .opacity
                                : .scale(scale: 0.1, anchor: knobAnchor).combined(with: .opacity))
            }
        }
        .frame(width: size, height: size)
        .coordinateSpace(name: Self.alertSpace)
        .dialTickFeedback(draggingMarkerOffset != nil
                          ? TimeMapper.angleToSeconds(from: markerDragAngle, lapSeconds: dialLap)
                          : nil)
        .dialGrabFeedback(isDragging: draggingMarkerOffset != nil)
        .animation(.easeInOut(duration: 0.25), value: screenVM.sortedOffsetsDesc)
        // 흐려지고 돌아오는 것만 부드럽게 — 각도는 손가락을 그대로 따라가야 한다
        .animation(highlightAnimation, value: draggingMarkerOffset)
        .animation(highlightAnimation, value: lingeringMarkerOffset)
        .allowsHitTesting(isTimeEditable)
        .accessibilityHidden(true)
    }

    /// 가운데 시간 — **전체가 크게, 그 아래 지금 구간이 따로 돈다.**
    ///
    /// 두 숫자를 원 안에 같이 두는 이유: 실행 중에 알고 싶은 건 "언제 끝나나"와 "이 구간이 얼마
    /// 남았나" 둘 다이고, 둘을 다른 자리(원 밖 안내 박스 같은 데)에 두면 시선이 두 번 움직인다.
    /// 아래 줄 앞의 점은 링의 그 구간 색이라 "저 링 = 이 숫자"가 이어진다.
    ///
    /// ⚠️ 버튼은 원 밖에 있다(`body`). 안에 두면 이 두 줄이 들어갈 자리가 없다.
    /// 반복 표시. 세션 모드에는 없다.
    private var roundText: String? {
        guard !isPresentationMode else { return nil }
        if isProgressMode {
            let rounds = screenVM.timerVM.rounds
            return rounds > 1 ? "\(screenVM.timerVM.currentRound + 1) / \(rounds)" : nil
        }
        return screenVM.rounds > 1 ? "× \(screenVM.rounds)" : nil
    }

    private func centerTimeDisplay(fontSize: CGFloat) -> some View {
        let isTicking = screenVM.state == .running || screenVM.state == .overtime
        // 멈춰 있는 동안에도 남은 시간이다. 설정 시간으로 돌아가면 처음부터 다시 도는 줄 안다.
        let shown = isProgressMode
            ? screenVM.timeString(from: screenVM.timerVM.remaining)
            : mmss(sec: screenVM.mainSeconds, min: screenVM.mainMinutes)
        return Text(shown)
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .monospacedDigit()
            // 바뀐 자리의 숫자만 굴러간다 — 1초마다 통째로 깜빡이면 눈이 숫자 전체를 다시 읽는다.
            // 돌아가는 동안은 줄어드는 방향으로, 다이얼을 돌릴 때는 바뀐 방향 그대로.
            .contentTransition(reduceMotion ? .identity : .numericText(countsDown: isTicking))
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: shown)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .onTapGesture {
                if isTimeEditable {
                    showTimeInput = true
                }
            }
            // VoiceOver: 다이얼 전체를 "상태 + 시간" 한 덩어리로 안내하고,
            // 드래그 대신 위/아래 스와이프로 시간을 조정할 수 있게 한다.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(stateLabel)
            .accessibilityValue(accessibilityTimeValue)
            .accessibilityHint(isTimeEditable
                ? String(localized: "Swipe up or down to adjust the time. Double tap to enter an exact time.")
                : "")
            .accessibilityAddTraits(isTimeEditable ? [.isButton, .updatesFrequently] : .updatesFrequently)
            // 음성 제어: 화면에는 숫자뿐이라 "Timer, Ready" 를 말하기 어렵다 — 짧은 이름으로도 부른다.
            .accessibilityInputLabels([Text("Timer"), Text("Time")])
            // 탭 제스처만으로는 VoiceOver·음성 제어의 "누르기"가 닿지 않을 수 있어 기본 동작을 따로 건다.
            .accessibilityAction {
                if isTimeEditable { showTimeInput = true }
            }
            .accessibilityAdjustableAction { direction in
                guard isTimeEditable else { return }
                switch direction {
                case .increment:
                    adjustTime(by: 60)
                case .decrement:
                    adjustTime(by: -60)
                @unknown default:
                    break
                }
            }
    }

}

// MARK: - 동작 버튼 · 접근성 값 · 구간 목록 (본문 길이를 나눠 둔다)

extension TimerMainView {
    // MARK: - 동작 버튼 (원 안)
    //
    // ⚠️ 2.2.0 에서 원 밖 캡슐 한 줄로 뺐다가 되돌렸다.
    //    가운데 시간 바로 아래에 있어야 "이 타이머를 멈춘다"가 한 덩어리로 읽힌다.
    //    대신 원 안을 먹으므로 가운데는 **한 줄(전체 남은 시간)만** 둔다 — 두 줄을 넣으려다
    //    버튼을 밖으로 뺐던 것이고, 그 두 줄이 없어졌으니 버튼이 다시 안으로 들어온다.

    /// 왼쪽 버튼 (정지) — 대기 중에는 없다.
    @ViewBuilder
    private func leftButton(buttonSize: CGFloat) -> some View {
        if screenVM.state != .idle {
            Button(action: {
                // 비율 링 → 절대 각도 다이얼로 역모핑
                withAnimation(.easeInOut(duration: 0.4)) {
                    screenVM.cancel()
                }
            }) {
                Image(systemName: "stop.fill")
                    .font(.title2)
                    .imageScale(.medium)
            }
            // 정지는 언제나 빨강이다(워치·잠금화면도 같다). 꺼내야 보이는 버튼이라 늘 떠 있을 때처럼 눈을 끌 걱정이 없다.
            .buttonStyle(TimerButtonStyle(tint: DSColor.negative, size: buttonSize))
            .opacity(controlsHidden ? 0 : 1)
            .scaleEffect(controlsHidden && !reduceMotion ? 0.8 : 1)
            .accessibilityLabel(String(localized: "Cancel Timer"))
            // 음성 제어로 "정지 누르기"처럼 짧게 부를 수 있게 — 화면에는 아이콘뿐이라 부를 이름이 없다.
            .accessibilityInputLabels([Text("Cancel Timer"), Text("Stop"), Text("Cancel")])
        }
    }

    /// 오른쪽 버튼 (시작 / 일시정지 / 재개)
    ///
    /// ⚠️ 상태마다 다른 버튼을 갈아 끼우지 않고 **버튼 하나**가 모양을 바꾼다. 갈아 끼우면
    ///    알약이 원으로 줄어드는 것도, ▶ 가 ⏸ 로 바뀌는 것도 이어지지 않고 뚝 바뀐다.
    private func rightButton(buttonSize: CGFloat) -> some View {
        let state = screenVM.state
        // 알약이 원으로 줄어드는 동안은 아직 재생 버튼이다(`launchArmed`).
        let isRunning = (state == .running || state == .overtime) && !launchArmed
        return Button(action: primaryTapped) {
            Image(systemName: isRunning ? "pause.fill" : "play.fill")
                .font(.title2)
                .imageScale(.medium)
                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
        }
        .buttonStyle(TimerButtonStyle(tint: isRunning ? DSColor.negativeSoft : Color.accentColor,
                                      size: buttonSize,
                                      // 대기 중에는 버튼 줄 폭을 혼자 다 쓴다. 정지가 서는 순간 원이 된다.
                                      width: state == .idle ? buttonRowWidth(buttonSize) : nil))
        // 아이패드 키보드·맥: 스페이스 = 시작·일시정지·재개(재생 조작의 관례).
        // 글자를 적는 동안에는 입력 칸이 스페이스를 먼저 받는다.
        .keyboardShortcut(.space, modifiers: [])
        .accessibilityLabel(primaryLabel)
        .accessibilityInputLabels(primaryInputLabels)
        .timerActionFeedback(state)
        .scaleEffect(controlsHidden && !reduceMotion ? 0.8 : 1)
        .opacity(controlsHidden ? 0 : 1)
        // 조건으로 붙였다 떼면 버튼이 새로 만들어져 알약 → 원 전환이 끊긴다. 늘 붙이고 내용만 비운다.
        .contextMenu { startMenu }
    }

    /// 걸어 둔 예약(`ScheduledStart`) — 언제 시작하는지와 취소. 누르면 시간 시트가 열려 시각을 고친다.
    private func scheduledStartLine(_ scheduled: ScheduledStart) -> some View {
        HStack(spacing: DSSpacing.sm) {
            Image(systemName: "calendar.badge.clock")
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text("Starts \(scheduled.startAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Button {
                withAnimation { screenVM.cancelScheduledStart() }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Cancel schedule"))
        }
        .padding(.horizontal, DSSpacing.lg)
        .padding(.vertical, DSSpacing.sm)
        .background(Capsule().fill(Color.dsCard))
        .padding(.horizontal)
        .transition(.opacity)
    }

    /// 시작 버튼을 길게 누르면: 저장한 설정을 골라 **바로 건다**(메일의 보내기 버튼을 길게 누르는 것과 같은 문법).
    /// 🔖 시트를 열고 → 고르는 두 걸음이 한 걸음이 된다. 대기 중에만, 저장한 것이 있을 때만 나온다.
    ///
    /// ⚠️ 🔖 시트에서 누른 것과 **똑같은 길**(`apply(template:)`)이다. 판정을 여기 따로 두지 말 것.
    ///    순서도 위젯·제어센터와 같다(`QuickStartPublisher.ordered`). 숨은 손짓이라 여기에만 있는 기능은 두지 않는다.
    @ViewBuilder
    private var startMenu: some View {
        if screenVM.state == .idle {
            let setups = QuickStartPublisher.ordered(savedSetups.filter { $0.mainSeconds > 0 })
                .prefix(QuickStartShelf.maxItems)
            if !setups.isEmpty {
                Section(String(localized: "Saved setups")) {
                    ForEach(Array(setups), id: \.id) { setup in
                        Button {
                            ActivityReporter.log("start_menu_used")
                            launchArmed = !reduceMotion
                            withAnimation(.easeInOut(duration: 0.4)) {
                                screenVM.apply(template: setup)
                            }
                            OpenSavedSetupIntent.donate(setup)
                        } label: {
                            // 앱이 지은 이름이면 시간이 제목, 알림 시각이 둘째 줄. 사람이 지은 이름이면 이름 + 시간.
                            if Timer.isGeneratedName(setup.name) {
                                Text(verbatim: TimeMapper.durationText(setup.mainSeconds))
                                Text(verbatim: QuickStartPublisher.tileName(setup))
                            } else {
                                Text(verbatim: setup.displayName)
                                Text(verbatim: TimeMapper.durationText(setup.mainSeconds))
                            }
                        }
                    }
                }
            }
            // 포모도로는 시간 시트의 구간 칸에도 있다 — 여기에만 있는 기능이 아니다.
            if !isPresentationMode {
                Button {
                    launchArmed = !reduceMotion
                    withAnimation(.easeInOut(duration: 0.4)) { screenVM.startPomodoro() }
                } label: {
                    Text("Pomodoro")
                    Text(verbatim: Pomodoro.shapeText)
                }
            }
        }
    }

    private var primaryLabel: String {
        switch screenVM.state {
        case .idle, .finished:
            return isPresentationMode ? String(localized: "Start Session") : String(localized: "Start Timer")
        case .running, .overtime:
            return String(localized: "Pause Timer")
        case .paused:
            return String(localized: "Resume Timer")
        }
    }

    /// 음성 제어로 짧게 부를 이름들 — 화면에는 아이콘뿐이라 부를 이름이 없다.
    private var primaryInputLabels: [Text] {
        switch screenVM.state {
        case .idle, .finished:
            return [isPresentationMode ? Text("Start Session") : Text("Start Timer"), Text("Start"), Text("Play")]
        case .running, .overtime:
            return [Text("Pause Timer"), Text("Pause")]
        case .paused:
            return [Text("Resume Timer"), Text("Resume"), Text("Start")]
        }
    }

    private func primaryTapped() {
        switch screenVM.state {
        case .idle, .finished:
            startTapped()
        case .running, .overtime:
            withAnimation(.easeInOut(duration: 0.25)) { screenVM.pause() }
        case .paused:
            withAnimation(.easeInOut(duration: 0.25)) { screenVM.resume() }
        }
    }

    // MARK: 도는 동안 버튼 물러나기
    //
    // 걸면: 재생 알약이 그 자리에서 원으로 줄어든 뒤 일시정지로 바뀌고, 왼쪽에 정지(빨강)가 생긴다.
    // 4초 뒤 버튼이 물러나며 시간이 원 한가운데에서 커진다. 화면을 누르면 시간이 작아지며 버튼이 돌아온다.
    // 영상 재생 화면과 같은 문법이다. 도는 동안 볼 것은 남은 시간이고, 버튼이 늘 떠 있으면 발표 중 스친 손에 멈춘다.
    // ⚠️ 물러나는 것은 `running` 뿐이다. 일시정지·오버타임·끝남은 버튼을 눌러야 풀리는 상태라 늘 보인다.
    // ⚠️ VoiceOver·스위치 제어에서는 물러나지 않는다(안 보이는 것을 누를 길이 없다). 스페이스 키는 물러나 있어도 먹는다.

    /// 버튼이 보이는 시간. 걸고 나서, 그리고 다시 꺼낸 뒤.
    private static let controlsLingerSeconds: Double = 4

    /// 버튼이 물러난 동안 시간이 커지는 배율. 가장 긴 표기도 링 안쪽 지름의 86% 를 넘지 않는다.
    private func bigTimeScale(fontSize: CGFloat, centerDiameter: CGFloat) -> CGFloat {
        let characters = CGFloat(screenVM.timeString(from: screenVM.timerVM.remaining).count)
        let widthShare = 0.6 * characters * fontSize / max(centerDiameter, 1)
        return max(1, min(hasCenterCaption ? 1.25 : 1.45, 0.86 / max(widthShare, 0.01)))
    }

    /// 시간을 원 한가운데로 내리는 거리(버튼 줄이 차지하던 몫의 절반, 위에 이름 줄이 있으면 그만큼 덜).
    private func bigTimeOffset(fontSize: CGFloat, buttonSize: CGFloat) -> CGFloat {
        let spacing = fontSize * 0.45
        let caption = hasCenterCaption ? fontSize * 0.55 + spacing : 0
        return (spacing + buttonSize - caption) / 2
    }

    /// 가운데 시간 위에 구간 이름·타이머 라벨이 서 있는가.
    private var hasCenterCaption: Bool {
        currentSegment != nil || (isProgressMode && !screenVM.timerVM.currentLabel.isEmpty)
    }

    private var canHideControls: Bool {
        !voiceOverEnabled && !switchControlEnabled && !Self.keepsControlsForScreenshot
    }

    private func scheduleControlsHide() {
        controlsHideTask?.cancel()
        guard screenVM.state == .running, canHideControls else { return }
        controlsHideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.controlsLingerSeconds))
            guard !Task.isCancelled, screenVM.state == .running else { return }
            withAnimation(.easeInOut(duration: 0.45)) { controlsHidden = true }
        }
    }

    /// 탭할 때마다 버튼이 나왔다 숨었다 한다. 나와 있을 때 다시 누르면 기다리지 않고 바로 물러난다.
    private func toggleControls() {
        guard screenVM.state == .running else { return }
        if controlsHidden {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.3, dampingFraction: 0.8)) {
                controlsHidden = false
            }
            scheduleControlsHide()
        } else if canHideControls {
            controlsHideTask?.cancel()
            withAnimation(.easeInOut(duration: 0.3)) { controlsHidden = true }
        }
    }

    /// 스토어 스크린샷은 버튼이 있는 화면을 찍는다.
    private static var keepsControlsForScreenshot: Bool {
        #if DEBUG
        // 물러나는 모습을 확인할 때는 `-screenshotHidesControls YES` 를 함께 준다.
        return ScreenshotScene.current != nil && !UserDefaults.standard.bool(forKey: "screenshotHidesControls")
        #else
        return false
        #endif
    }

    /// 버튼 둘 + 사이 간격. 대기 중 알약도 이 폭이라 걸고 끝낼 때 버튼 줄이 차지하는 자리가 같다.
    private func buttonRowWidth(_ buttonSize: CGFloat) -> CGFloat { buttonSize * 2.5 }

    private func buttonRow(buttonSize: CGFloat) -> some View {
        HStack(spacing: buttonSize * 0.5) {
            // 알약이 오른쪽 원으로 줄어들며 비는 왼쪽 자리에 정지가 자라난다.
            leftButton(buttonSize: buttonSize)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
            rightButton(buttonSize: buttonSize)
        }
        .frame(width: buttonRowWidth(buttonSize), alignment: .trailing)
    }

    /// 다음 알림 안내 — **알림이 하나뿐이라 구간 리스트가 무의미할 때만** 선다
    /// (둘 다 두면 같은 말을 두 번 한다).
    private func coachLine(_ text: String) -> some View {
        Text(text)
            .font(.body)
            // `.secondary` 는 흰 바탕에서 대비가 기준(4.5:1)에 살짝 못 미쳤다(접근성 점검). 조금 진하게.
            .foregroundStyle(Color(.label).opacity(0.72))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal)
            .transition(.opacity)
    }

    private var nextAlertInfo: some View {
        HStack(spacing: 6) {
            Image(systemName: "bell.badge")
                .dsScaledFont(16, weight: .semibold, relativeTo: .body, maxSize: 22)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            // 글자는 기본 글자색 — 옅은 주황 바탕 위의 주황 글자는 밝은 화면에서 대비가 모자랐다(약 2:1).
            Text(screenVM.nextAlertText)
                .dsScaledFont(17, weight: .semibold, design: .rounded, relativeTo: .body, maxSize: 24)
                .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.orange.opacity(0.1))
        )
        .padding(.horizontal, 16)
    }

    /// 실행/일시정지/오버타임이 아닐 때만 시간 편집 가능
    /// (발표 모드에서도 다이얼·알림 편집 가능 — 알림이 구간 경계를 정의한다)
    private var isTimeEditable: Bool {
        screenVM.state != .running && screenVM.state != .overtime && screenVM.state != .paused
    }

    /// VoiceOver가 읽어줄 시간 값 (편집 중이면 설정값, 진행 중이면 남은 시간)
    private var accessibilityTimeValue: String {
        if screenVM.state == .running || screenVM.state == .overtime {
            return spokenTime(totalSeconds: max(0, Int(screenVM.timerVM.remaining)))
        }
        return spokenTime(totalSeconds: screenVM.mainMinutes * 60 + screenVM.mainSeconds)
    }

    /// 초를 "N분 M초" 형태의 음성 친화 문자열로 변환
    private func spokenTime(totalSeconds: Int) -> String {
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if minutes > 0 && seconds > 0 {
            return String(localized: "\(minutes) min \(seconds) sec")
        } else if minutes > 0 {
            return String(localized: "\(minutes) min")
        } else {
            return String(localized: "\(seconds) sec")
        }
    }

    /// VoiceOver 위/아래 스와이프 시 시간을 1분 단위로 증감 (0 ~ 최대 120분)
    private func adjustTime(by deltaSeconds: Int) {
        let total = screenVM.mainMinutes * 60 + screenVM.mainSeconds
        let newTotal = max(0, min(TimeMapper.maxSeconds, total + deltaSeconds))
        screenVM.mainMinutes = newTotal / 60
        screenVM.mainSeconds = newTotal % 60
    }

    // MARK: - Derived Section List (발표 모드)

    /// 알림 지점을 경계로 타이머를 구간으로 나눈 리스트
    /// 예: 15분 타이머 + 5분 전 알림 → Section 1 (0:00–10:00), Section 2 (10:00–15:00)
    /// 워치·맥이 지금 닿는지 다시 읽는다.
    private func refreshDeviceLinks() {
        watchLink.refreshLinkStatus()
        macLinkStatus = DevicePresence.status(of: .mac)
    }

    /// 시작 후 경과 시간(초) — 구간 리스트가 "지금 어느 구간인지"를 이걸로 정한다.
    /// 오버타임이면 설정 시간을 넘긴 값이 되고, 그러면 모든 구간이 끝난 것으로 보인다.
    private var elapsedSec: Int {
        max(0, screenVM.configuredMainSeconds - Int(remaining.rounded()))
    }

    private var derivedSegments: [TimerSections.Segment] {
        let mainSec = isProgressMode
            ? screenVM.configuredMainSeconds
            : screenVM.mainMinutes * 60 + screenVM.mainSeconds
        return TimerSections.derive(mainSeconds: mainSec, alertOffsets: screenVM.selectedOffsets)
    }

    /// 초 → "10:00" 형태 (M:SS 표기 통일)
    private func durationText(_ sec: Int) -> String { TimeMapper.mmss(sec) }

    /// 실행 중 현재 진행 중인 구간 (경과 시간 기준)
    /// 발표 모드: 항상 표시 (placeholder 포함)
    /// 타이머 모드: 사용자가 직접 이름을 지은 구간만 표시
    private var currentSegment: (index: Int, name: String)? {
        guard isProgressMode else { return nil }
        let segments = derivedSegments
        guard !segments.isEmpty else { return nil }

        let total = Double(screenVM.configuredMainSeconds)
        let elapsed = total - max(0, screenVM.remaining)
        let seg = segments.first(where: { Double($0.endSec) > elapsed }) ?? segments[segments.count - 1]

        let custom = (screenVM.sectionNames[seg.index] ?? "").trimmingCharacters(in: .whitespaces)
        if !isPresentationMode && custom.isEmpty { return nil }
        return (seg.index, custom.isEmpty ? sectionDisplayName(seg.index) : custom)
    }

    /// 발표 중 화면에 펴 놓을 **지금 구간의 대본**. 적어 둔 글이 없으면 nil(그러면 구간 목록이 선다).
    private var currentScript: (index: Int, name: String, script: String, nextName: String?, progress: Double)? {
        guard let progress = sectionProgress ?? TimerSections.progress(
                mainSeconds: screenVM.configuredMainSeconds,
                alertOffsets: screenVM.selectedOffsets,
                elapsedSec: elapsedSec) else { return nil }

        let script = (screenVM.sectionScripts[progress.index] ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !script.isEmpty else { return nil }

        let next = progress.index + 1 < progress.totalCount
            ? sectionDisplayName(progress.index + 1)
            : nil
        // 이 구간을 얼마나 썼나(0 → 1). 초 단위로 반올림하지 않은 남은 시간으로 재서 글이 매끄럽게 흐른다.
        let seg = progress.segment
        let elapsedNow = Double(screenVM.configuredMainSeconds) - max(0, screenVM.remaining)
        let used = (elapsedNow - Double(seg.startSec)) / Double(max(1, seg.durationSec))
        return (progress.index, sectionDisplayName(progress.index), script, next, min(1, max(0, used)))
    }

    /// 구간 표시 이름 — 사용자 지정 이름이 있으면 그것, 없으면 placeholder
    private func sectionDisplayName(_ index: Int) -> String {
        let custom = (screenVM.sectionNames[index] ?? "").trimmingCharacters(in: .whitespaces)
        return custom.isEmpty ? String(localized: "Section \(index + 1)") : custom
    }

    private func mmss(from sec: Int) -> String {
        let t = max(0, sec)
        return TimeMapper.formatTime(minutes: t / 60, seconds: t % 60)
    }

    private func mmss(sec: Int, min: Int) -> String {
        TimeMapper.formatTime(minutes: min, seconds: sec)
    }

    func snappedAngle(from rawAngle: Double) -> Double {
        TimeMapper.snappedAngle(from: rawAngle)
    }

    /// VoiceOver 라벨용 상태 문자열 ("Timer, 준비됨" 형태로 시간 값과 결합)
    private var stateLabel: String {
        let state: String
        switch screenVM.state {
        case .idle:
            state = String(localized: "Ready")
        case .running:
            state = String(localized: "In Progress")
        case .paused:
            state = String(localized: "Paused")
        case .finished:
            state = String(localized: "Done")
        case .overtime:
            state = String(localized: "Overtime")
        }
        return String(localized: "Timer, \(state)")
    }

    /// 시작 버튼이 하는 일 — 발표 모드는 구간을 먼저 만들고 시작한다.
    private func startTapped() {
        launchArmed = !reduceMotion
        if isPresentationMode {
            // 알림 경계로부터 구간을 생성한 뒤 발표 시작
            screenVM.syncSectionsFromAlerts()
            withAnimation(.easeInOut(duration: 0.4)) {
                screenVM.startPresentation()
            }
            return
        }
        screenVM.applyCurrentSettings()
        // 설정 호(절대 각도)가 100% 링으로 차오르는 모핑
        withAnimation(.easeInOut(duration: 0.4)) {
            screenVM.start()
        }
    }
}

#Preview {
    TimerMainView()
        .environmentObject(TimerScreenViewModel())
        .environmentObject(AppStateManager())
}


/// 링이 좌표를 갈아타는 한 장면. 정지하면 남은 시간과 좌표(1초 = 몇 바퀴)를 함께 되감고,
/// 시작하면 남은 시간은 그대로 두고 좌표만 걸기 전(1° = 10초)에서 진행 중(설정 시간 = 한 바퀴)으로 펼친다.
private struct DialRewind {
    /// 시작할 때처럼 남은 시간은 실제 값을 따르고 좌표만 옮겨 가는가
    var followsLive = false
    let fromSeconds: Double
    let toSeconds: Double
    let fromLapsPerSecond: Double
    let toLapsPerSecond: Double
    var progress: Double

    /// 천천히 떠나 천천히 닿는다
    private var eased: Double { progress * progress * (3 - 2 * progress) }
    var seconds: Double { fromSeconds + (toSeconds - fromSeconds) * eased }
    var lapsPerSecond: Double { fromLapsPerSecond + (toLapsPerSecond - fromLapsPerSecond) * eased }
}

/// 진행 중 마지막으로 그린 링. 바뀔 때마다 화면을 다시 그릴 필요가 없어 클래스 상자다.
private final class LastProgressRing {
    private(set) var seconds: Double?
    private(set) var lapsPerSecond: Double?
    func update(seconds: Double, lapsPerSecond: Double) {
        self.seconds = seconds
        self.lapsPerSecond = lapsPerSecond
    }
    func clear() { seconds = nil; lapsPerSecond = nil }
}
