//
//  TimerUnifiedView.swift
//  Rereminder
//
//  Created by xa on 8/28/25.
//

import Foundation
import SwiftUI
import SwiftData
import TipKit
import LeeoKit

/// 여러 기기(워치·위젯·Siri·Mac)에서도 쓸 수 있다는 걸 설정 버튼 위에 살짝 알려주는 팁.
/// 타이머를 두 번 이상 완료한 뒤(=앱을 실제로 써 본 사용자)에만 노출한다.
@available(iOS 17.0, *)
struct MultiDeviceTip: Tip {
    /// 타이머 완료 이벤트 — 도너를 여러 번 쌓아 노출 조건을 만든다
    static let timerCompleted = Event(id: "multiDeviceTip.timerCompleted")

    var title: Text {
        Text("tip_multidevice_title")
    }
    var message: Text? {
        Text("tip_multidevice_message")
    }
    var image: Image? {
        Image(systemName: "square.stack.3d.up.fill")
    }
    var rules: [Rule] {
        #Rule(Self.timerCompleted) { $0.donations.count >= 2 }
    }
}

/// popoverTip은 iOS 17+ 전용이라 가용성 가드를 한 곳에 모은 모디파이어.
/// 하위 버전에서는 아무 것도 붙이지 않는다.
/// ⚠️ 셋 다 화면 맨 아래 막대에 붙는다 — `arrowEdge: .bottom`(위로 뜸)이어야 한다. `.top` 이면 화면 밖에 걸려 첫 탭만 삼킨다.
private struct SaveTemplateTipAnchor: ViewModifier {
    var isAllowed = true

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            // 새로 설치한 사람은 저장하는 순간 수업이 있다(`FeatureLesson.templates`).
            content.popoverTip(isAllowed && !BlankStart.isNewInstall ? SaveTemplateTip() : nil, arrowEdge: .bottom)
        } else {
            content
        }
    }
}

private struct PresentationModeTipAnchor: ViewModifier {
    /// ⚠️ 수업 화면이 떠 있을 때 말풍선을 띄우면 그 위에 겹쳐 **터치를 막는다**(실제로 그랬다).
    var isAllowed = true

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.popoverTip(isAllowed ? PresentationModeTip() : nil, arrowEdge: .bottom)
        } else {
            content
        }
    }
}

private struct MultiDeviceTipAnchor: ViewModifier {
    var isAllowed = true

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.popoverTip(isAllowed ? MultiDeviceTip() : nil, arrowEdge: .bottom)
        } else {
            content
        }
    }
}

/// LeeoKit 축하 · 감사 · 아래쪽 카드. `isOn` 은 실행 내내 바뀌지 않는 값만 넘길 것(바뀌면 화면을 다시 만든다).
private struct CelebrationsHost: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content.leeoCelebrations(appName: RereminderSpec.displayName)
                // 오래 쓴 사람에게 한 번, 눌러서 답하는 설문. 끝난 타이머를 닫은 순간에 묻는다.
                .leeoInterviewSurvey(RereminderSpec.self)
        } else {
            content
        }
    }
}

struct TimerUnifiedView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// 아래 막대(와 홈 인디케이터)가 덮는 높이. 눕힌 화면에서 위에도 같은 만큼 비운다.
    @State private var bottomBarInset: CGFloat = 0

    @StateObject private var screenVM = TimerScreenViewModel()
    @State private var showOnboarding = !UserDefaults.standard.bool(forKey: "hasSeenOnboarding")
    @StateObject private var toast = ToastManager()
    @StateObject private var appStateManager = AppStateManager()

    @State private var showHistory = false
    @State private var templatesLessonPending = false
    /// 해 보기에서 고른 종들. 값이 있는 동안 "어디에 쓰나요"를 묻는다.
    #if DEBUG
    /// 화면 확인용: `-introQuestion YES` 로 그림과 해 보기를 건너뛰고 질문부터 연다.
    @State private var practicedAlerts: [Int]? = UserDefaults.standard.bool(forKey: "introQuestion") ? [180, 60] : nil
    #else
    @State private var practicedAlerts: [Int]?
    #endif
    @AppStorage(BlankStart.occasionKey) private var occasionRaw = ""
    /// 회의의 안건 수(설정 ▸ 쓰임새의 회의 줄 아래에서 고른다).
    @AppStorage(OccasionExtras.agendaPartsKey) private var agendaParts = BlankStart.Occasion.agendaParts
    /// 회의: 안건 기록과 그 시트.
    @State private var meetingLog = MeetingLog()
    @State private var showAgenda = false
    /// 회의가 계획 시간을 넘긴 순간(넘긴 시간을 재는 기준).
    @State private var meetingOverSince: Date?
    /// 수업의 큰 시계.
    @State private var showBigClock = false
    /// 공부: 오늘 마친 뽀모도로 수(완주할 때 다시 읽는다).
    @State private var studyCount = StudyTally.today()
    /// 안건 나누기를 켜기 전의 종. 끄면 여기로 돌아간다.
    @State private var offsetsBeforeAgenda: Set<Int>?
    #if DEBUG
    /// 화면 확인용: `-introPractice YES` 로 그림을 건너뛰고 해 보기부터 연다.
    @State private var showIntroPractice = UserDefaults.standard.bool(forKey: "introPractice")
    #else
    @State private var showIntroPractice = false
    #endif
    @State private var activeLesson: FeatureLesson?
    /// 다 드러나기 전이나 수업 중에는 말풍선을 띄우지 않는다.
    /// ⚠️ 타이머를 한 번이라도 돌린 뒤에도 띄우지 않는다(다음에 앱을 열 때 뜬다). 도는 중에 뜨면
    ///    끝났을 때의 확인 버튼을 덮고 첫 탭을 삼킨다(실제로 그랬다).
    private var tipsAllowed: Bool {
        hasSettledLaunch && screenVM.state == .idle && !hasRunTimer && activeLesson == nil && stage >= .everything
    }
    @State private var hasRunTimer = false
    /// 첫 화면이 그려졌는가. 팁은 그 뒤에 붙인다 — 붙이는 순간 TipKit 이 규칙을 평가하는데(24ms),
    /// 그게 첫 프레임 앞에 있으면 앱이 그만큼 늦게 뜬다. 켜자마자 말풍선이 화면을 덮지도 않는다.
    @State private var hasSettledLaunch = false
    @AppStorage(BlankStart.completionsKey) private var blankStartCompletions = 0
    @AppStorage(BlankStart.preferenceKey) private var blankStartPreference = BlankStart.Preference.automatic.rawValue
    private var stage: BlankStart.Stage {
        BlankStart.currentStage(completions: blankStartCompletions, preferenceRaw: blankStartPreference)
    }
    /// 기존 사용자에게 한 번 묻는 "너무 복잡하지 않나요?"
    @State private var showComplexityQuestion = false
    @State private var showProPaywall = false
    @State private var paywallStage: ProGate.PaywallStage = .second

    // 기존 사용자 무료 Pro(그랜드파더링) 안내 — 최초 1회만 표시
    private static let grandfatherThankedKey = "rereminder.grandfather.thanked"
    @State private var showGrandfatherThanks = false

    // 창단 후원자에게 혜택 변경을 알리는 화면 — 최초 1회.
    // ⚠️ 그랜드파더링 안내보다 **우선한다** — 같은 말을 더 자세히 하므로, 둘 다 띄우면 겹친다.
    @State private var showFounderWelcome = false
    /// 뒤에서 깨어나 화면만 만들어졌다 — 사람을 맞는 일(`greetPerson`)이 아직 남았다.
    @State private var isGreetingPending = false
    /// 무료 기간의 문턱에 닿았다는 안내 (`FreeUse`). 한 번만 뜬다.
    @State private var showFreeUseReached = false
    /// 무료 기간에 저절로 저장된 설정을 지운다는 안내 (`AutoSavedSetups`). 문턱 뒤 한 번.
    @State private var showAutoSavedCleanup = false
    @State private var autoSavedCandidates: [Timer] = []
    #if DEBUG
    /// `-screenshotAutoSavedCleanup YES` — 정리 안내 화면만 예시 목록으로 띄운다(버튼은 닫기만 한다, 아무것도 지우지 않는다).
    @State private var previewAutoSavedCleanup = false
    #endif
    /// 혜택 변경 안내가 떠 있는가 — 떠 있으면 다른 안내는 전부 양보한다.
    private var isShowingPlanChangeNotice: Bool { showFounderWelcome || showFreeUseReached || showAutoSavedCleanup }

    // 가끔 먼저 물어보는 의견 요청 — 조건 판정은 FeedbackNudge가 한다
    @State private var showFeedbackNudge = false
    @State private var showFeedbackSheet = false

    /// 업데이트 뒤 처음 열 때 한 번 뜨는 "새로 생긴 것" (`WhatsNewView`).
    @State private var showWhatsNew = false
    /// 맥에서 쓰는 법 세 장(`MacWelcomeView`) — 맥에서만, 한 번.
    @State private var showMacWelcome = false
    private static let macWelcomeDueAtLaunch = MacWelcome.isDue

    // 타이머를 실제로 걸었을 때 한 번 물어보는 기기 보유 질문(워치 → 맥).
    // 물어볼지 말지는 DeviceOwnership이 정한다 — "없다"고 한 기기는 다시 꺼내지 않는다.
    @State private var deviceQuestion: DeviceOwnership.Device?

    // 여러 날 반복해서 건 설정을 앱이 먼저 알아채고 "저장해 둘까요?"라고 묻는다.
    // 판정은 RepeatDetector 가 한다 — 한 설정에 한 번, 전체 상한까지만.
    @State private var repeatProposal: RepeatDetector.Config?

    // "지금이 그 시간"일 때 그 설정을 올려 드릴지 묻는다(같은 요일·비슷한 시각의 반복).
    @State private var timeSuggestion: RepeatDetector.Config?

    // 세션을 끝낸 직후 "다음 자리 언제세요?"를 묻는다 — 주기가 긴 사람(학회 발표자·분기
    // 워크숍 진행자)은 석 달 뒤에 앱을 기억하지 못한다. 판정은 NextOccasionReminder 가 한다.
    @State private var showNextOccasion = false

    // 무료 사용자가 "기억하려면 Pro" 를 누른 자리 — 템플릿 페이월로 연다.
    @State private var showRememberPaywall = false
    /// 기억 페이월에서 앞에 세울 트림. 전날 안내만 `.session` 이다 — 그 사람은 세션을 운영하러 온다.
    @State private var rememberPaywallFocus: ProTier?
    /// 안내 시트에서 "Pro 알아보기"를 눌렀다 — 시트가 다 닫힌 뒤에 페이월을 연다(겹치면 안 뜬다).
    @State private var showRememberPaywallAfterNotice = false
    // 다음 자리 전날, 무료 사용자에게 "이게 Pro 가 매번 하는 일"이라고 알려 준다(`RememberPitch` ③).
    /// 이번 실행에서 다이얼이 기본값으로 돌아간 무료 사용자의 **지난번 설정**.
    /// 사용자가 손으로 그 설정에 다시 맞추면 한 번 말을 건다(`checkReentry`). 앱이 대신 올려 준 경우는 아니다.
    @State private var reentryTarget: RepeatDetector.Config?

    /// Pro 상태를 관찰한다 — `ProGate` 는 static 이라 구매 직후 알림 문구가 갈라지지 않게 함께 본다.
    @ObservedObject private var store = StoreManager.shared

    private var canRememberSetup: Bool { store.canRemember || ProGate.canRememberSetup }

    /// 지금 다이얼에 올라온 설정과 같은 템플릿을 이미 갖고 있는가.
    /// (저장돼 있으면 제안할 이유가 없다 — 이미 앱이 기억하고 있다.)
    @Query private var savedTemplates: [Timer]

    /// 타이머가 실행 중이 아닐 때만 모드 전환 허용
    private var isIdle: Bool {
        screenVM.state == .idle || screenVM.state == .finished
    }

    /// 반복 토글(수업·운동·공부). 켜면 그 쓰임새의 반복을 다이얼에 올리고, 끄면 기본 설정으로 돌아간다. 도는 중에는 바꾸지 않는다.
    private func roundsBinding(for occasion: BlankStart.Occasion) -> Binding<Bool> {
        Binding(
            get: { screenVM.rounds > 1 },
            set: { isOn in
                guard isIdle else {
                    toast.show(Toast(String(localized: "Stop the timer to switch modes")))
                    return
                }
                if isOn, let setup = occasion.setup {
                    screenVM.loadRounds(lengths: setup.lengths, rounds: setup.rounds)
                    toast.show(Toast(occasion.opens))
                } else {
                    // 한 회짜리 조각(1:00 + 0:30)을 남기지 않는다 — 기본 설정으로 돌아간다.
                    screenVM.resetToDefaultSetup()
                }
            }
        )
    }

    /// 회의 시작부터 흐른 초. 계획 시간을 넘긴 뒤에는 넘긴 만큼을 더한다.
    private var meetingElapsed: Int {
        if let meetingOverSince {
            return screenVM.configuredMainSeconds + Int(Date().timeIntervalSince(meetingOverSince))
        }
        return screenVM.configuredMainSeconds - Int(screenVM.remaining.rounded(.up))
    }

    /// 회의 기록을 타이머 상태에 맞춘다: 걸면 새로 시작하고, 넘기면 그 순간을 적고, 멈추면 지금 안건을 닫는다.
    private func trackMeeting(_ oldState: TimerState, _ newState: TimerState) {
        guard occasionRaw == BlankStart.Occasion.meeting.rawValue else { return }
        if newState == .running, oldState == .idle || oldState == .finished {
            meetingLog = .start(mainSeconds: screenVM.configuredMainSeconds, offsets: screenVM.selectedOffsets)
            meetingOverSince = nil
        } else if newState == .overtime, oldState == .running {
            meetingOverSince = Date()
        } else if newState == .finished || newState == .idle, !meetingLog.isEmpty, oldState != .idle {
            // 멈춘 순간의 남은 시간은 이미 지워졌을 수 있다 — 넘긴 중이 아니면 계획 시간까지 쓴 것으로 닫는다.
            let end = meetingOverSince != nil || newState == .finished ? max(meetingElapsed, screenVM.configuredMainSeconds)
                                                                        : meetingElapsed
            meetingLog.close(atElapsed: end)
            meetingOverSince = nil
        }
    }

    /// 안건 나누기 토글(회의). 켜면 지금 시간을 안건 수로 똑같이 나눠 경계마다 종을 세우고, 끄면 그 전의 종으로 돌아간다.
    private var agendaBinding: Binding<Bool> {
        Binding(
            get: {
                let even = BlankStart.Occasion.agendaOffsets(totalSeconds: screenVM.configuredMainSeconds, parts: agendaParts)
                return !even.isEmpty && screenVM.rounds == 1 && screenVM.selectedOffsets == even
            },
            set: { isOn in
                guard isIdle else {
                    toast.show(Toast(String(localized: "Stop the timer to switch modes")))
                    return
                }
                let even = BlankStart.Occasion.agendaOffsets(totalSeconds: screenVM.configuredMainSeconds, parts: agendaParts)
                if isOn, !even.isEmpty {
                    offsetsBeforeAgenda = screenVM.selectedOffsets
                    screenVM.rounds = 1
                    screenVM.selectedOffsets = even
                    toast.show(Toast(BlankStart.Occasion.meeting.opens))
                } else {
                    let total = screenVM.configuredMainSeconds
                    screenVM.selectedOffsets = (offsetsBeforeAgenda ?? TimerScreenViewModel.DefaultSetup.offsets)
                        .filter { $0 > 0 && $0 < total }
                }
                screenVM.initialConfiguration()
            }
        )
    }

    /// 모드 세그먼트 바인딩 — 발표는 5+5 trial 평가, 실행 중에는 전환 차단
    private var modeBinding: Binding<AppMode> {
        Binding(
            get: { screenVM.currentMode },
            set: { newMode in
                guard newMode != screenVM.currentMode else { return }

                // 실행 중 전환 차단은 의도된 동작 — 이유를 토스트로 안내
                guard isIdle else {
                    toast.show(Toast(String(localized: "Stop the timer to switch modes")))
                    return
                }

                guard newMode == .presentation else {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        screenVM.currentMode = .timer
                    }
                    return
                }

                switch ProGate.evaluate(.presentationMode) {
                case .allowed, .allowedWithTrial:
                    // 쓰기 **전에** 센다 — 이번 한 번을 쓰고 나면 몇 번 남는지가 답이다.
                    let left = ProGate.nearLimitRemaining(.presentationMode)
                    withAnimation(.easeInOut(duration: 0.3)) {
                        screenVM.currentMode = .presentation
                    }
                    ProGate.recordUsage(.presentationMode)
                    if let left { warnFreeSessionsLeft(left) }
                    AnalyticsManager.log(.presentationModeStarted)
                    FeatureTips.markPresentationModeUsed()
                    presentLessonIfDue(.session)
                case .blocked(let stage):
                    paywallStage = stage
                    showProPaywall = true
                    AnalyticsManager.log(.premiumTrialExhausted(
                        feature: .presentationMode,
                        stage: stage
                    ))
                }
            }
        )
    }

    /// 무료 세션 모드가 얼마 안 남았다는 한 줄(`ProGate.gatePolicy.warnWhenRemaining`).
    /// 벽(페이월)에서 처음 듣지 않게, 닿기 전에 토스트로만 알린다 — 막지도, 결제를 권하지도 않는다.
    /// ⚠️ "마지막"은 둘째 바퀴에서만 말한다 — 첫 바퀴 끝의 페이월은 "5번 더"를 내밀므로 그때는 마지막이 아니다.
    private func warnFreeSessionsLeft(_ left: Int) {
        if left == 0, !TrialCounter.extensionAccepted(for: .presentationMode) { return }
        let message = left == 0
            ? String(localized: "That was your last free Session Mode run")
            : String(localized: "Free Session Mode runs left: \(left)")
        toast.show(Toast(message, duration: 3.0))
    }

    private func enterPresentationAfterExtension() {
        screenVM.currentMode = .presentation
        ProGate.recordUsage(.presentationMode)
        AnalyticsManager.log(.presentationModeStarted)
        FeatureTips.markPresentationModeUsed()
    }

    /// 스크린샷 장면(UI 시험도 이것으로 연다)에서는 축하 · 감사 · 아래쪽 카드를 붙이지 않는다.
    /// 실행 내내 같은 값이라 화면이 다시 만들어지지 않는다.
    private var showsCelebrations: Bool {
        #if DEBUG
        if ScreenshotScene.isActive { return false }
        #endif
        return true
    }

    var body: some View {
        mainContent
            // 유료가 되면 축하, 모든 사용자에게 한 번은 감사 인사, 아래쪽 카드(LeeoKit).
            // ⚠️ **화면에 직접 붙인다.** 빈 덮개(`Color.clear`)에 붙여 화면 위에 얹었더니 아이패드에서
            //    아래 막대(🔖 · ⚙︎)가 눌리지 않았다(제보 2026-12-08) — LeeoKit 이 바탕에 까는 빈 컨트롤러가
            //    화면 전체를 덮어 터치를 가져갔다. 직접 붙이면 그 바탕은 화면 뒤에 깔린다.
            // 첫 실행 그림보다 먼저 붙어 있어, 그림이 떠 있는 동안에는 그 밑에 있다.
            .modifier(CelebrationsHost(isOn: showsCelebrations))
            // 첫 실행의 그림은 **덮는다** — 시트로 띄우면 뒤의 화면이 먼저 비쳤다가 올라온다.
            .overlay {
                if showOnboarding {
                    Group {
                        if let practiced = practicedAlerts {
                            // 그림도 해 보기도 마쳤다. 이제 어디에 쓸지 묻고, 그 자리에 맞는 기능을 연다.
                            OccasionQuestion { finishIntro(alerts: practiced, occasion: $0) }
                                .transition(.opacity)
                        } else if showIntroPractice {
                            BlankStartPractice(onFinish: { alerts in
                                // 건너뛴 사람에게는 묻지 않는다. 나가려는 사람을 한 번 더 붙잡는 일이다.
                                guard let alerts else { return finishIntro(alerts: nil, occasion: nil) }
                                withAnimation(.easeInOut(duration: 0.35)) { practicedAlerts = alerts }
                            })
                                .transition(.opacity)
                        } else {
                            BlankStartIntro(onFinish: {
                                withAnimation(.easeInOut(duration: 0.35)) { showIntroPractice = true }
                            })
                            .transition(.opacity)
                        }
                    }
                        .accessibilityAddTraits(.isModal)
                        .foldConfined()
                        .transition(.opacity)
                }
            }
            .fullScreenCover(item: $activeLesson) { lesson in
                FeatureLessonView(lesson: lesson, onClose: { activeLesson = nil })
            }
            #if DEBUG
            // `-screenshotLesson session` 처럼 주면 그 기능 수업을 바로 연다(수업 화면을 확인할 때).
            .task {
                if let raw = UserDefaults.standard.string(forKey: "screenshotLesson"),
                   let lesson = FeatureLesson(rawValue: raw) {
                    activeLesson = lesson
                }
                if UserDefaults.standard.bool(forKey: "screenshotAutoSavedCleanup") {
                    previewAutoSavedCleanup = true
                }
            }
            .sheet(isPresented: $previewAutoSavedCleanup) {
                AutoSavedCleanupView(
                    templates: [
                        Timer(name: "Main 25 min / Pre-alert 5 min", mainSeconds: 1500, prealertOffsetsSec: [300]),
                        Timer(name: "Main 10 min / Pre-alert 3 min, 1 min", mainSeconds: 600, prealertOffsetsSec: [180, 60]),
                        Timer(name: "Main 45 min / Pre-alert 10 min", mainSeconds: 2700, prealertOffsetsSec: [600])
                    ],
                    onRemove: {}, onKeep: {})
            }
            #endif
            .paywallGate(
                isPresented: $showProPaywall,
                feature: .presentationMode,
                stage: paywallStage,
                onAcceptExtension: enterPresentationAfterExtension
            )
            // "기억하려면 Pro" — 반복 감지·다시 연 순간의 한 줄·전날 안내가 모두 여기로 온다.
            .paywallGate(isPresented: $showRememberPaywall, feature: .unlimitedTemplates,
                         focus: rememberPaywallFocus)
            .toast(toast)
            .alert(String(localized: "Thank you for being an early user 💙"), isPresented: $showGrandfatherThanks) {
                Button(String(localized: "OK"), role: .cancel) {}
            } message: {
                Text(String(localized: "All Pro features — Session Mode, section scripts, unlimited templates, overtime tracking and history — are yours free forever. Nothing you had has been taken away."))
            }
            // 값을 먼저 치른 사람에게 "무엇이 바뀌고, 무엇은 그대로인지"를 보여 준다.
            // 알림 한 줄로는 "내가 산 게 값이 떨어졌나"라는 불안이 풀리지 않는다.
            .sheet(isPresented: $showFounderWelcome) {
                FounderWelcomeView()
            }
            // 문턱에 닿은 사람 — 그대로인 것을 먼저 말한다. 닫아도 잃는 것이 없다.
            .sheet(isPresented: $showFreeUseReached, onDismiss: {
                guard showRememberPaywallAfterNotice else {
                    // 문턱을 막 알린 참이다 — 저절로 저장된 설정을 지운다는 말을 이어서 한다.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { offerAutoSavedCleanupIfDue() }
                    return
                }
                showRememberPaywallAfterNotice = false
                rememberPaywallFocus = nil
                showRememberPaywall = true
            }) {
                FreeUseReachedView(onSeePlans: { showRememberPaywallAfterNotice = true })
            }
            // 무료 기간에 앱이 저절로 저장한 설정 — 지운다고 알리고, 남겨 달라면 남긴다.
            // 고르지 않고 쓸어내려 닫으면 아무것도 하지 않고 다음 실행에 다시 묻는다.
            .sheet(isPresented: $showAutoSavedCleanup) {
                AutoSavedCleanupView(
                    templates: autoSavedCandidates,
                    onRemove: {
                        if screenVM.configService.deleteKeepingHistory(autoSavedCandidates) {
                            AutoSavedSetups.markCleaned()
                            ActivityReporter.log("auto_saved_cleanup:removed")
                        }
                        autoSavedCandidates = []
                    },
                    onKeep: {
                        AutoSavedSetups.markKept(autoSavedCandidates.map(\.id))
                        ActivityReporter.log("auto_saved_cleanup:kept")
                        autoSavedCandidates = []
                    })
            }
            // 석 달 뒤에 돌아와 주길 기대하지 않는다 — 전날 저녁에 앱이 먼저 찾아간다.
            .sheet(isPresented: $showNextOccasion) {
                NextOccasionSheet(mainSec: screenVM.normalizedCurrentConfig.mainSec,
                                  offsets: screenVM.normalizedCurrentConfig.offsets,
                                  completions: Int(UsageMetrics.value(.timerCompletions)))
            }
            .onAppear(perform: setupOnAppear)
            // 사용 중 적절한 시점에 "즐겁게 쓰고 계신가요?" → 👍 앱스토어 리뷰 / 👎 피드백.
            // 실행 3회·설치 2일·타이머 완료 3회 이상, 버전당 1회, 120일 쿨다운(정책 내장).
            // ⚠️ 맥에서 쓰는 법이 뜨는 실행에서는 쉰다 — LeeoKit 이 1.2초 뒤 스스로 한 문장 의견 시트를 띄워
            //    그 안내를 밀어냈다(실제로 그랬다). 판정은 실행당 한 번(`static let`) — 도중에 바뀌면 화면이 통째로 다시 생긴다.
            .satisfactionCheck(enabled: !Self.macWelcomeDueAtLaunch, policy: Self.satisfactionPolicy)
            // 만족도 게이트가 뜰 차례가 아닐 때만, 가끔 먼저 "불편한 점 없으세요?"를 묻는다.
            // 통계는 어디서 떨어지는지까지만 말해 준다 — 왜 그런지는 여기로만 들어온다.
            .alert(String(localized: "Anything bothering you?"), isPresented: $showFeedbackNudge) {
                Button(String(localized: "Leave Feedback")) {
                    AnalyticsManager.log(.feedbackNudgeAccepted)
                    showFeedbackSheet = true
                }
                Button(String(localized: "Later"), role: .cancel) {}
                Button(String(localized: "Don't Show Again")) { FeedbackNudge.snooze() }
            } message: {
                Text(String(localized: "Tell us what you need or what felt off — the developer reads every message."))
            }
            .alert(String(localized: "Does this feel too complicated?"), isPresented: $showComplexityQuestion) {
                Button(String(localized: "Make it simpler")) { answerComplexityQuestion(simpler: true) }
                Button(String(localized: "It's fine as it is"), role: .cancel) { answerComplexityQuestion(simpler: false) }
            } message: {
                Text(String(localized: "Nothing has been removed. You can keep only the essentials on the main screen and bring the rest back anytime in Settings."))
            }
            .sheet(isPresented: $showFeedbackSheet) {
                FeedbackView()
            }
            .sheet(isPresented: $showMacWelcome) {
                MacWelcomeView(onClose: { showMacWelcome = false })
            }
            .sheet(isPresented: $showWhatsNew) {
                WhatsNewView(onClose: { showWhatsNew = false })
            }
            // 타이머가 돌기 시작한 순간에 묻는다 — "지금 손목에서도 볼 수 있어요"가 바로 확인되는 때다.
            // 답은 설정(내 기기)에 저장되고, 없다고 하면 그 기기 이야기는 두 번 다시 꺼내지 않는다.
            .alert(deviceQuestionTitle, isPresented: deviceQuestionBinding, presenting: deviceQuestion) { device in
                Button(String(localized: "Yes, I have one")) { answerDeviceQuestion(device, owns: true) }
                Button(String(localized: "No, I don't"), role: .cancel) { answerDeviceQuestion(device, owns: false) }
            } message: { device in
                Text(deviceQuestionMessage(device))
            }
            // 반복을 앱이 먼저 알아챈다 — 저장은 사용자가 결심해야 하는 일이었고, 결심은 잘 안 난다.
            // 무료 사용자에게는 같은 순간이 "기억하려면 Pro" 가 된다(한 번뿐 — `maxFreeProposals`).
            .alert(String(localized: "You use this setup a lot"),
                   isPresented: repeatProposalBinding,
                   presenting: repeatProposal) { config in
                if canRememberSetup {
                    Button(String(localized: "Save as template")) {
                        RepeatDetector.markProposed(config)
                        screenVM.saveCurrentAsTemplate()
                    }
                    // 거절해도 markProposed 한다 — 다시 묻지 않기 위해서다.
                    Button(String(localized: "Not now"), role: .cancel) {
                        RepeatDetector.markProposed(config)
                    }
                } else {
                    Button(String(localized: "Remember it with Pro")) {
                        RepeatDetector.markProposed(config, asFree: true)
                        AnalyticsManager.log(.rememberPitchTapped(kind: "repeat"))
                        ProMention.markTapped()
                        // 다이얼에 먼저 올려 둔다 — 결제하면 바로 저장할 수 있고, 안 해도 오늘은 쓴다.
                        reentryTarget = nil
                        screenVM.applyRepeatConfig(mainSec: config.mainSec, offsets: config.offsets, toast: false)
                        screenVM.rememberRecall = nil
                        rememberPaywallFocus = nil
                        showRememberPaywall = true
                    }
                    Button(String(localized: "Not now"), role: .cancel) {
                        RepeatDetector.markProposed(config, asFree: true)
                    }
                }
            } message: { config in
                if canRememberSetup {
                    Text(String(localized: "Saving it means one tap to start next time."))
                } else if ProMention.usesSessionCopy {
                    Text(String(localized: "You've run \(TimeMapper.clockText(config.mainSec)) with \(config.offsets.count) alerts on different days. Pro saves it with your section names and scripts, ready for the next session."))
                } else {
                    Text(String(localized: "You've run \(TimeMapper.clockText(config.mainSec)) with \(config.offsets.count) alerts on different days. Pro remembers it, so next time it's already on the dial."))
                }
            }
            // 예약해 둔 자리의 전날 — 설정은 이미 다이얼에 올렸고, 무료 사용자에게만 그 뜻을 말해 준다.
            // 저장 제안이 "이 설정을 기억해 둘까"라면, 이건 "지금 이걸 하려던 참 아닌가"다.
            .alert(String(localized: "Same time as usual"),
                   isPresented: timeSuggestionBinding,
                   presenting: timeSuggestion) { config in
                Button(String(localized: "Set it up")) {
                    RepeatDetector.markTimeSuggested(config)
                    reentryTarget = nil
                    screenVM.applyRepeatConfig(mainSec: config.mainSec, offsets: config.offsets)
                }
                Button(String(localized: "Not now"), role: .cancel) {
                    RepeatDetector.markTimeSuggested(config)
                }
            } message: { config in
                Text(String(localized: "You usually run \(TimeMapper.clockText(config.mainSec)) with \(config.offsets.count) alerts around now."))
            }
            .onChange(of: scenePhase) { oldPhase, newPhase in
                handleScenePhase(oldPhase, newPhase)
            }
            // 앱이 이미 떠 있을 때 위젯·제어센터에서 누른 것(콜드 런치는 `finishSetupOnAppear` 가 받는다)
            .onReceive(NotificationCenter.default.publisher(for: .quickStartRequested)) { _ in
                startRequestedSetupIfAny()
            }
            #if targetEnvironment(macCatalyst)
            // 맥 타이머 메뉴의 ⌘↑ / ⌘↓ — 쉬는 동안 다이얼을 1분씩(`MacTimerCommands`).
            .onReceive(NotificationCenter.default.publisher(for: .nudgeDialRequested)) { note in
                nudgeDial(minutes: note.userInfo?["minutes"] as? Int ?? 0)
            }
            #endif
            .onChange(of: screenVM.state) { oldState, newState in
                if newState != .idle { hasRunTimer = true }
                handleStateChange(oldState, newState)
            }
            .onChange(of: dialFingerprint) { _, _ in
                checkReentry()
            }
            .onChange(of: screenVM.remaining) { _, newValue in
                #if targetEnvironment(macCatalyst)
                MenuBarManager.shared.update(remaining: newValue, state: screenVM.state)
                #endif
            }
    }

    // MARK: - Sub Views

    /// 아이폰 듀오를 폈는가 — 펴면 다이얼 화면이 고르는 쪽 판에, 계획·남은 시간이 결과 쪽 판에 선다.
    @Environment(\.foldLayout) private var fold

    /// 펼친 듀오면 **다이얼 | 계획**, 아니면 지금 화면 그대로.
    ///
    /// 하단 막대(모드·템플릿·설정)는 다이얼 화면의 `NavigationStack` 안에 있으므로 함께 고르는 쪽 판에
    /// 갇힌다 — 창 전체 폭으로 깔리면 가로로 편 화면에서 막대가 접힌 선을 가로지른다.
    /// ⚠️ 펴고 접는 순간 다이얼 화면을 다시 만든다(들어가 있던 설정 화면은 처음으로). 타이머 상태는
    ///    `screenVM` 에 있어 그대로 이어진다.
    @ViewBuilder
    private var mainContent: some View {
        if fold.isUnfolded {
            FoldSplitView {
                dialScreen
            } result: {
                FoldTimerCompanion()
                    .environmentObject(screenVM)
            }
            .background(Color(.systemBackground).ignoresSafeArea())
        } else {
            dialScreen
        }
    }

    /// 다이얼 화면을 아래 막대 밑까지 까는가 — 눕힌 화면, 그리고 세로 세션 모드(구간 목록이 막대 뒤로 흐른다).
    private var runsUnderBottomBar: Bool {
        verticalSizeClass == .compact || screenVM.currentMode == .presentation
    }

    /// 하단 바: 왼쪽 = 모드 세그먼트(타이머·발표), 오른쪽 = 도구(템플릿·설정)
    private var dialScreen: some View {
        NavigationStack {
            // 두 모드 모두 다이얼 화면 사용 — 발표 모드는 구간 링·구간 편집 모달이 추가됨
            TimerMainView(holdsDialFill: isShowingLaunchNotice,
                          bottomBarInset: runsUnderBottomBar ? bottomBarInset : 0)
                // 세로 세션 모드는 구간 목록이 화면 아래 끝까지 흐른다 — 아래 여백을 두면 막대 뒤에 흰 띠가 남는다.
                .padding(runsUnderBottomBar && verticalSizeClass != .compact ? [.horizontal, .top] : .all)
                // **눕힌 화면은 아래 막대(🔖·⚙︎) 밑까지 깐다.** 막대 위 영역의 가운데에 두면 막대가 아래만
                // 차지해 원과 글이 막대 절반만큼 위로 쏠렸다(원 중심이 화면 높이 41% 자리).
                // 원은 막대가 없는 왼쪽에 있어 화면 가운데에 크게 서고, 막대를 피해야 하는 오른쪽 묶음은
                // 다이얼 화면이 위아래로 막대만큼 똑같이 비운다(`bottomBarInset`). 세로는 예전 그대로.
                // ⚠️ 키보드는 계속 피한다(.container 만 무시).
                // **세로 세션 모드도** 막대 밑까지 깐다 — 구간 목록이 유리 막대 뒤로 흘러야 막대가 투명하게 보인다.
                //    막대 위에서 목록을 자르면 막대 뒤가 흰 띠로 남아 불투명한 탭 막대처럼 보였다.
                .ignoresSafeArea(.container, edges: runsUnderBottomBar ? .bottom : [])
                // 막대 몫 재기 — 안전 영역을 무시한 칸이라야 막대가 얼마나 덮는지 읽힌다.
                .background {
                    Color.clear
                        .ignoresSafeArea()
                        .onGeometryChange(for: CGFloat.self, of: { $0.safeAreaInsets.bottom }) { bottomBarInset = $0 }
                }
                .toolbar { bottomToolbar }
                // 공부: 오늘 마친 뽀모도로 수가 원 위에 쌓인다.
                .overlay(alignment: .top) {
                    if occasionRaw == BlankStart.Occasion.study.rawValue, studyCount > 0,
                       screenVM.currentMode != .presentation {
                        StudyTallyBadge(count: studyCount, color: ThemeManager.shared.accentColor)
                            .padding(.top, DSSpacing.lg)
                    }
                }
                // 운동: 도는 동안 화면이 지금 구간의 색이고, 구간이 바뀌면 진동이 온다.
                .modifier(WorkoutPulse(isOn: occasionRaw == BlankStart.Occasion.workout.rawValue,
                                       sectionIndex: screenVM.runningSectionIndex))
                // 회의: 안건 시트
                .sheet(isPresented: $showAgenda) {
                    MeetingAgendaSheet(log: $meetingLog, elapsed: { meetingElapsed })
                        .environmentObject(screenVM)
                }
                // 수업: 큰 시계
                .fullScreenCover(isPresented: $showBigClock) {
                    BigClockView().environmentObject(screenVM)
                }
                // 타이머 화면 어디를 탭해도 키보드 내림 (버튼·드래그 등 기존 조작은 그대로)
                // NavigationStack 전체에 붙이면 push된 설정 Form의 행 탭과 경합해 터치가 씹힘
                .simultaneousGesture(TapGesture().onEnded {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil
                    )
                })
        }
        .environmentObject(screenVM)
        .environmentObject(appStateManager)
        .sheet(isPresented: $showHistory, onDismiss: {
            // 시트가 떠 있는 동안에는 수업을 띄울 수 없다. 닫힌 뒤에 띄운다.
            if templatesLessonPending {
                templatesLessonPending = false
                presentLessonIfDue(.templates)
            }
        }) {
            TimerTemplateView(screenVM: screenVM) { selected in
                screenVM.apply(template: selected)
                OpenSavedSetupIntent.donate(selected)
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    @ToolbarContentBuilder
    private var bottomToolbar: some ToolbarContent {
        // 세션 모드는 **켜고 끄는 토글 하나**다. 예전의 두 칸 세그먼트(타이머 | 세션)는 탭 막대처럼 보여
        // 화면이 둘인 앱으로 읽혔다. 실제로는 같은 다이얼에 구간 이름과 대본이 얹히는 것이라 켜고 끄는 쪽이 맞다.
        // 회의: 안건 시트(이름 · 다음으로 넘기기 · 잡은 시간 → 쓴 시간). 안건 나누기 토글 옆 칸에 선다.
        if BlankStart.Occasion(rawValue: occasionRaw)?.barToggle == .agenda, screenVM.currentMode != .presentation {
            ToolbarItem(placement: .bottomBar) {
                Button {
                    showAgenda = true
                } label: {
                    Label(String(localized: "Agenda"), systemImage: "checklist")
                        .labelStyle(.iconOnly)
                }
                .accessibilityIdentifier("agendaButton")
            }
        }

        // 수업: 큰 시계. 켜면 시간만 화면 가득 뜬다. 세션 모드 토글은 그 옆 칸에 그대로 선다 — 강사는 구간 이름을 쓴다.
        if BlankStart.Occasion(rawValue: occasionRaw)?.barToggle == .bigClock {
            ToolbarItem(placement: .bottomBar) {
                Toggle(isOn: $showBigClock) {
                    Label(BlankStart.Occasion.lesson.toggleLabel, systemImage: BlankStart.Occasion.lesson.toggleSymbol)
                        .labelStyle(.iconOnly)
                }
                .toggleStyle(.button)
                .accessibilityIdentifier("roundsToggle")
            }
        }

        ToolbarItem(placement: .bottomBar) {
            // 백지로 시작한 사람에게는 단계마다 하나씩 열린다(`BlankStart`).
            // ⚠️ 세션 모드에 들어가 있으면 단계와 상관없이 둔다. 없으면 나올 길이 없다.
            // 말하는 자리(발표·수업·회의)에 쓴다고 답한 사람에게는 처음부터 있다.
            // 쓰임새가 토글의 일을 정한다: 수업 = 교시 반복, 회의 = 안건 나누기, 운동 = 인터벌, 공부 = 뽀모도로. 발표와 그냥 타이머는 세션 모드.
            let occasion = BlankStart.Occasion(rawValue: occasionRaw)
            if let occasion, occasion.barToggle != .session, occasion.barToggle != .bigClock,
               screenVM.currentMode != .presentation {
                Toggle(isOn: occasion.barToggle == .agenda ? agendaBinding : roundsBinding(for: occasion)) {
                    Label(occasion.toggleLabel, systemImage: occasion.toggleSymbol)
                        .labelStyle(.iconOnly)
                }
                .toggleStyle(.button)
                .accessibilityIdentifier("roundsToggle")
            } else if stage >= .session || BlankStart.opensSessionEarly(occasionRaw: occasionRaw)
                || screenVM.currentMode == .presentation {
                // 판정(실행 중 차단·무료 횟수·페이월)은 예전 그대로 `modeBinding` 한 곳이 한다.
                Toggle(isOn: Binding(
                    get: { modeBinding.wrappedValue == .presentation },
                    set: { modeBinding.wrappedValue = $0 ? .presentation : .timer }
                )) {
                    Label(String(localized: "Session Mode"), systemImage: FeatureLesson.session.symbol)
                        .labelStyle(.iconOnly)
                }
                .toggleStyle(.button)
                // 타이머를 두 번 이상 완주한 뒤, 발표 모드를 아직 안 써 봤을 때만 알려준다
                .modifier(PresentationModeTipAnchor(isAllowed: tipsAllowed))
            }
        }

        #if !os(visionOS)  // visionOS 의 아래 막대는 장식 띠(ornament)라 간격을 스스로 잡는다
        ToolbarSpacer(.flexible, placement: .bottomBar)
        #endif

        ToolbarItemGroup(placement: .bottomBar) {
            // 🔖 는 단계와 상관없이 처음부터 있다. 맞춘 설정을 저장하고 싶은 순간은 첫날에도 온다 —
            // 숨겨 두면 "저장해서 시작하고 싶은데 길이 없다"가 되고, 위젯도 "앱에서 저장하라"고 말하는데 버튼이 없었다.
            Button {
                showHistory = true
            } label: {
                Image(systemName: "bookmark")
            }
            .accessibilityLabel(String(localized: "Saved timers"))
            .accessibilityInputLabels([Text("Saved timers"), Text("Templates")])
            // 같은 설정을 여러 번 맞춰 본 뒤에야 뜬다 (타이머 3회 시작 + 저장 이력 없음)
            .modifier(SaveTemplateTipAnchor(isAllowed: tipsAllowed))

            NavigationLink {
                NoticeSettingView()
                    .environmentObject(appStateManager)
                    .environmentObject(screenVM)
            } label: {
                Image(systemName: "gearshape")
                    .modifier(MultiDeviceTipAnchor(isAllowed: tipsAllowed))
            }
            .accessibilityLabel(String(localized: "Settings"))
            .accessibilityInputLabels([Text("Settings")])
        }
    }

    // MARK: - Actions

    /// 만족도 게이트 조건 — 의견 요청(FeedbackNudge)이 "게이트가 뜰 차례인지"를 볼 때도 같은 값을 봐야
    /// 한 실행에서 두 번 묻는 일이 없다. 그래서 한 곳에 둔다.
    static let satisfactionPolicy = LeeoReviewPolicy(
        minLaunches: 3,
        minDaysSinceInstall: 2,
        minSignificantEvents: 3
    )

    /// 문턱을 넘은 무료 사용자에게 저절로 저장된 설정이 있으면 지운다고 알린다(`AutoSavedSetups`).
    private func offerAutoSavedCleanupIfDue() {
        guard !showAutoSavedCleanup, !showFounderWelcome, !showFreeUseReached else { return }
        let candidates = screenVM.configService.autoSavedCleanupCandidates(isNewInstall: BlankStart.isNewInstall)
        guard AutoSavedSetups.shouldOffer(isPaid: StoreManager.canRememberSetup,
                                          hasCandidates: !candidates.isEmpty) else { return }
        autoSavedCandidates = candidates
        showAutoSavedCleanup = true
    }

    private func setupOnAppear() {
        #if DEBUG
        // 앱스토어 스크린샷 장면 — 안내는 하나도 띄우지 않는다(`ScreenshotScene`).
        // 안내 판정보다 **앞에** 있어야 한다. 뒤에 두면 혜택 변경 안내 시트가 화면을 덮는다.
        if let scene = ScreenshotScene.current {
            screenVM.attachContext(context)
            screenVM.seedTemplatesIfNeeded()
            screenVM.timerVM.modelContext = context
            screenVM.timerVM.appStateManager = appStateManager
            scene.apply(to: screenVM)
            return finishSetupOnAppear()
        }
        #endif
        // 지난 예약은 치운다 — 남겨 두면 "예약이 있다"고 판단해 영영 다시 묻지 않는다.
        NextOccasionReminder.clearIfPassed()

        // 창단 후원자 자격을 먼저 확정한다 — 안내를 띄울지 판단하기 전에.
        // 결제 시각을 아는 StoreKit 조회는 느리므로, 지금 상태만으로 되는 판정을 먼저 한다.
        let windowWasOpen = FoundingSupporter.windowClosedAt == nil
        FoundingSupporter.refreshFromCurrentState(isFreshInstall: BlankStart.isNewInstall)
        Task { await FoundingSupporter.refreshFromStoreKit() }

        // 개편 전부터 무료로 쓰던 사람 — 흔적은 창이 닫히기 **전** 상태까지 봐야 한다.
        // ⚠️ 이 판정과 창 닫기는 `seedTemplatesIfNeeded` 보다 **앞에** 있어야 한다. 시드가 먼저 심기면
        //    새로 설치한 사람의 시드가 "창보다 먼저 만든 템플릿"이 되어 신규 사용자 전원이 이 안내를 본다.
        LegacyFreeNotice.refresh(context: context, windowJustClosed: windowWasOpen)

        screenVM.attachContext(context)
        screenVM.seedTemplatesIfNeeded()
        screenVM.timerVM.showToast = { toast.show(Toast($0)) }
        screenVM.showToast = { toast.show(Toast($0)) }
        screenVM.onTemplateSaved = { templatesLessonPending = true }
        screenVM.timerVM.appStateManager = appStateManager
        // ⚠️ 콜드 런치에서는 scenePhase onChange 가 오지 않아 권한 상태가 `.notDetermined` 로
        //    남는다 — 그러면 시작 전 알림 권한 경고가 영영 뜨지 않는다. 여기서도 읽어 둔다.
        appStateManager.checkNotificationPermission()
        screenVM.timerVM.modelContext = context
        screenVM.initialConfiguration()
        // 세이프 모드(직전 실행이 연달아 죽었다): 저장된 상태를 되살리지 않고 빈 다이얼로 연다.
        // 원인이 그 상태일 수 있다 — 또 읽으면 영영 못 연다. 무슨 일인지는 한 줄로 알린다.
        if RereminderApp.isSafeLaunch {
            toast.show(Toast(String(localized: "The app closed unexpectedly last time, so it opened with a fresh dial.")))
        } else {
            screenVM.restoreTimerIfNeeded()
            // 다이나믹 아일랜드에서 눌러 둔 명령을 먼저 적용하고, 남은 활동이 있으면 치운다
            screenVM.applyPendingLiveActivityCommand()
            // 실행 중 타이머가 없으면 마지막 사용 설정을 다이얼에 복원
            screenVM.restoreLastUsedConfigIfNeeded()
        }

        // 여기까지는 기기가 하는 일이라 화면이 없어도 한다(알림 예약 · 잠금화면 정지가 이 상태를 쓴다).
        // 여기부터는 **사람이 보는 일**이다. 맥에서 건 타이머 · iCloud 변경 · 업데이트가 앱을 뒤에서 깨워도 SwiftUI 는
        // 화면을 만들고 이 함수를 부른다. 2026.50.1 에서 그 실행까지 세어, 하루 10곳이던 "연 설치"가 229곳이 됐다.
        if UIApplication.shared.applicationState == .background {
            isGreetingPending = true
        } else {
            greetPerson()
        }
        finishSetupOnAppear()
    }

    /// 사람이 화면을 보는 순간에만 하는 일 — 연 것으로 세고, 안내를 고른다. 실행당 한 번.
    /// 뒤에서 깨어난 실행이면 앞으로 나올 때 부른다(`handleScenePhase`).
    private func greetPerson() {
        isGreetingPending = false
        // 콜드 런치에서는 scenePhase onChange 가 오지 않는다 — 여기서도 표시를 남긴다.
        DevicePresence.beginHeartbeat()

        // 사람이 실제로 화면을 본 순간 = 실행 1회 + 오늘의 활동(app_open).
        // 콜드 런치는 scenePhase onChange가 안 오므로 여기서 남긴다(내부 쓰로틀로 중복 없음).
        ActivityReporter.reportForegroundOpen()

        // 혜택 변경 안내 (최초 1회). 그랜드파더링 안내와 **같은 말을 더 자세히** 하므로,
        // 이게 뜨는 차례면 그쪽은 본 것으로 처리해 두 번 뜨지 않게 한다.
        if FoundingSupporter.shouldAnnounce {
            UserDefaults.standard.set(true, forKey: Self.grandfatherThankedKey)
            showFounderWelcome = true
            AnalyticsManager.log(.founderWelcomeShown)
        }

        if !showFounderWelcome, FreeUse.shouldAnnounce(isPaid: StoreManager.canRememberSetup) {
            FreeUse.markAnnounced()
            showFreeUseReached = true
            AnalyticsManager.log(.rememberPitchShown(kind: "freeUse"))
        }

        // 새로 생긴 것 — 혜택 변경 안내가 뜨는 차례면 양보하고 다음 실행에 온다(그건 그날이 아니면 뜻이 준다).
        // 처음 온 사람은 온보딩이 맞이하므로 본 것으로 표시만 한다. 띄우는 실행에서는 아래 의견 요청·
        // 평생 무료 안내도 쉰다 — 앱을 열자마자 두 개가 겹쳐 뜨면 둘 다 안 읽힌다.
        if !isShowingPlanChangeNotice {
            presentWhatsNewIfNeeded()
        }

        // 맥에서 쓰는 법 — 쓰던 사람에게 한 번. 새로 설치한 사람은 첫 그림이 끝난 순간 뜬다(`finishIntro`).
        // 다른 안내가 뜨는 차례면 다음 실행에 온다.
        if MacWelcome.isDue, !showOnboarding, !isShowingPlanChangeNotice, !showWhatsNew {
            // ⚠️ 바로 띄우면 맥에서는 창이 자리 잡는 동안 시스템이 시트를 닫는다(뜨자마자 닫혔다 — 실제로 그랬다).
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { showMacWelcome = true }
        }

        // 실행 횟수를 올린 뒤에 판정한다 — 순서가 뒤바뀌면 10회째가 아니라 11회째에 뜬다.
        // ⚠️ 혜택 변경 안내보다 **뒤에서** 판정하고 양보한다. 알림창이 먼저 뜨면 그 시트가 가려져
        //    뜨지 못한다(시뮬레이터에서 실제로 그랬다). 의견 요청은 다음 차례에 와도 되지만
        //    혜택 변경 안내는 그날이 아니면 의미가 줄어든다.
        // 첫 실행의 그림·해 보기를 아직 못 끝낸 사람에게는 묻지 않는다 — 써 본 적이 없고, 알림창이 해 보기를 덮는다.
        if !showOnboarding, !isShowingPlanChangeNotice, !showWhatsNew, !showMacWelcome, FeedbackNudge.isDue(policy: Self.satisfactionPolicy) {
            FeedbackNudge.markShown()
            showFeedbackNudge = true
        }

        // 그랜드파더링된 기존 사용자에게 무료 Pro 안내 (최초 1회)
        if !isShowingPlanChangeNotice, !showWhatsNew, !showMacWelcome,
           StoreManager.isGrandfathered,
           !UserDefaults.standard.bool(forKey: Self.grandfatherThankedKey) {
            UserDefaults.standard.set(true, forKey: Self.grandfatherThankedKey)
            showGrandfatherThanks = true
        }

        // 템플릿을 읽어야 하므로 저장소를 붙인 뒤에 판정한다. 다른 안내가 뜨는 차례면 다음 실행에 온다.
        if !isShowingPlanChangeNotice, !showWhatsNew, !showMacWelcome, !showFeedbackNudge, !showGrandfatherThanks {
            offerAutoSavedCleanupIfDue()
        }
        ContentView.requestNotificationPermissionIfReady()
        // 세이프 모드에서는 저장된 상태를 되살리지 않았으니 그 상태로 하는 제안도 없다.
        guard !RereminderApp.isSafeLaunch else { return }
        // 예약해 둔 자리의 전날이면 그 설정이 오늘의 주인공이다 — 다른 제안은 모두 건너뛴다.
        guard !prepareOccasionEveIfDue() else { return }
        // 복원된 그 설정이 여러 날 반복된 것이면 저장을 먼저 제안한다(복원 **뒤에** 판단해야 한다).
        // ⚠️ 셋 중 **하나만** 띄운다 — 앱을 열자마자 두 번 물으면 둘 다 안 읽힌다.
        //    (시간대 제안 → 저장 제안 → 무료 사용자의 "지난번엔 이랬어요" 한 줄)
        if !offerTimeOfDaySetupIfDue(), !offerToSaveRecurringSetupIfDue() {
            showRememberRecallIfDue()
        }
        armReentryWatch()
    }

    /// 첫 실행을 끝냈다. 해 보기에서 고른 자리를 진짜 다이얼에 올리고, 알림 권한은 여기서 묻는다.
    /// - Parameter occasion: 마친 뒤 답한 "어디에 쓰나요". 그 자리에 맞는 기능 하나를 연다(`BlankStart.Occasion`).
    private func finishIntro(alerts: [Int]?, occasion: BlankStart.Occasion?) {
        if let alerts {
            // 해 보기에서 전부 지웠으면 빈 다이얼이다 — 그것도 그 사람이 고른 것이다
            screenVM.selectedOffsets = Set(alerts)
            screenVM.initialConfiguration()
            AnalyticsManager.log(.onboardingCompleted)
        } else {
            AnalyticsManager.log(.onboardingSkipped(page: 0))
        }
        if let occasion {
            // 세션 모드는 아래 막대에 바로 서고(`occasionRaw`), 반복·뽀모도로는 다이얼에 올라간다.
            BlankStart.Occasion.select(occasion)   // 답을 적고 키 컬러를 그 자리의 색으로
            if let setup = occasion.setup {
                screenVM.loadRounds(lengths: setup.lengths, rounds: setup.rounds)
            }
            // 덮개가 걷힌 뒤에 말한다. 무엇이 열렸는지는 질문의 그 줄과 같은 말이다.
            let message = occasion.opensSession
                ? String(localized: "Session Mode is now in the bottom bar")
                : occasion.opens
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                toast.show(Toast(message, duration: 4.0))
            }
        }
        practicedAlerts = nil
        UserDefaults.standard.set(true, forKey: "hasSeenOnboarding")
        withAnimation(.easeOut(duration: 0.35)) { showOnboarding = false }
        // 맥은 알림 권한을 안내의 첫 장에서 이유와 함께 묻는다 — 시스템 창만 덩그러니 띄우면 거절하기 쉽다.
        if MacWelcome.isDue {
            showMacWelcome = true
        } else {
            ContentView.requestNotificationPermission()
        }
    }

    /// 그 기능을 처음 쓰는 순간의 그림 수업. **새로 설치한 사람에게만** 한 번 뜬다.
    /// ⚠️ 다른 안내가 뜨는 차례면 양보한다. 겹치면 둘 다 안 읽힌다.
    private func presentLessonIfDue(_ lesson: FeatureLesson) {
        guard BlankStart.isNewInstall, !lesson.isLearned, activeLesson == nil,
              !isShowingLaunchNotice else { return }
        lesson.markLearned()
        activeLesson = lesson
    }

    /// 앱을 열 때 뜨는 안내가 떠 있는가. 다이얼의 그림과 다음 안내는 이것이 닫히길 기다린다.
    private var isShowingLaunchNotice: Bool {
        showOnboarding || showWhatsNew || showMacWelcome || showFeedbackNudge || showGrandfatherThanks || isShowingPlanChangeNotice
            || repeatProposal != nil || timeSuggestion != nil
    }

    /// 끝난 타이머를 닫고 돌아온 순간 하나만 건넨다. 도는 중에는 끼어들지 않는다.
    private func offerNextStepAfterRun() {
        let completions = BlankStart.completions
        if BlankStart.isNewInstall {
            let learned = Set(FeatureLesson.allCases.filter(\.isLearned))
            if let lesson = BlankStart.dueLesson(completions: completions, learned: learned) {
                presentLessonIfDue(lesson)
            } else if completions == 3, stage == .session, !BlankStart.opensSessionEarly(occasionRaw: occasionRaw) {
                // 세션 모드는 필요한 사람만 쓴다. 온 화면 수업 대신 생긴 자리만 알린다.
                toast.show(Toast(String(localized: "Session Mode is now in the bottom bar"), duration: 3.0))
            }
            return
        }
        guard BlankStart.shouldAskComplexity, activeLesson == nil, !isShowingLaunchNotice, !showNextOccasion,
              !screenVM.showTimerAlert, deviceQuestion == nil else { return }
        BlankStart.markComplexityAsked()
        showComplexityQuestion = true
    }

    private func answerComplexityQuestion(simpler: Bool) {
        AnalyticsManager.log(.complexityAnswered(simpler: simpler))
        guard simpler else { return }
        withAnimation(.easeInOut(duration: 0.3)) {
            blankStartPreference = BlankStart.Preference.simple.rawValue
        }
    }

    /// 업데이트한 사람에게 "새로 생긴 것"을 한 번 보여 준다. 판정은 `WhatsNewAudience` 한 곳.
    private func presentWhatsNewIfNeeded() {
        let defaults = UserDefaults.standard
        let audience = WhatsNewAudience.resolve(
            hasSeenOnboarding: defaults.bool(forKey: "hasSeenOnboarding"),
            lastSeenVersion: defaults.string(forKey: WhatsNewContent.lastSeenKey))
        switch audience {
        case .newcomer:
            defaults.set(WhatsNewContent.version, forKey: WhatsNewContent.lastSeenKey)
        case .returningNeedsWhatsNew:
            defaults.set(WhatsNewContent.version, forKey: WhatsNewContent.lastSeenKey)
            showWhatsNew = true
        case .returning:
            break
        }
    }

    /// 화면이 뜰 때 마지막에 하는 플랫폼 설정 — 안내 판정이 어디서 끝나든 반드시 돈다.
    private func finishSetupOnAppear() {
        // 첫 화면이 떴다 — 3초 더 살아 있으면 이번 실행은 무사히 연 것으로 친다(크래시 루프 판정).
        RereminderApp.launchGuard.markLaunchSucceededAfterSurvivalDelay()

        // 위젯·제어센터에서 눌러 앱을 연 것이면 시작한다.
        // ⚠️ 복원(`restoreTimerIfNeeded`)이 끝난 **뒤**여야 한다 — 도는 타이머를 모른 채 덮어쓰지 않게.
        startRequestedSetupIfAny()
        // Siri 로 앱을 연 콜드 런치 — scenePhase 변화가 오지 않아 명령이 다음 복귀까지 남아 있었다.
        handleControlWidgetAction()

        // 화면에 보이지 않는 뒷정리는 첫 프레임 뒤로 미룬다 — 그만큼 앱이 먼저 뜬다.
        DispatchQueue.main.async {
            // 남은 Live Activity 정리. 타이머가 돌고 있으면 아무것도 하지 않으므로, 그 사이 위젯에서
            // 시작한 타이머의 것을 지우지 않는다.
            screenVM.cleanUpOrphanLiveActivities()
            QuickStartPublisher.publish(context: context)
            hasSettledLaunch = true
        }

        #if targetEnvironment(macCatalyst)
        // 지금 맥에서 돌고 있으니 "맥 있으세요?"를 물어볼 이유가 없다 — 아는 건 묻지 않는다.
        DeviceOwnership.markUsed(.mac)

        // 메뉴바 타이머 (RereminderMenuBar 번들이 임베드된 빌드에서만 동작)
        MenuBarManager.shared.setUpIfAvailable()
        // 메뉴의 시작·일시정지·정지는 위젯·잠금화면 버튼과 같은 길(요청 기록 + 알림)로 온다 — `MenuBarManager`.
        MenuBarManager.shared.update(remaining: screenVM.remaining, state: screenVM.state)
        // 창을 닫았다 다시 열어도 "항상 위에" 가 이어지게.
        MenuBarManager.shared.applyKeepOnTop()
        #endif
    }

    #if targetEnvironment(macCatalyst)
    /// 1분 단위로 맞춘다(12:30 → ⌘↑ 13:30). 1분 아래로는 줄이지 않는다 — 0 이 되면 걸 것이 없다.
    private func nudgeDial(minutes: Int) {
        guard screenVM.state == .idle || screenVM.state == .finished, minutes != 0 else { return }
        let current = screenVM.mainMinutes * 60 + screenVM.mainSeconds
        let target = max(60, current + minutes * 60)
        guard target != current else { return }
        withAnimation(.easeInOut(duration: 0.2)) { screenVM.setMainSeconds(target) }
    }
    #endif

    private func handleScenePhase(_: ScenePhase, _ newPhase: ScenePhase) {
        appStateManager.updateState(newPhase)
        if newPhase == .active, isGreetingPending { greetPerson() }
        // 다른 기기(맥)에서 "이 기기 켜져 있어요"를 볼 수 있게 표시를 남긴다.
        // 앞에 있는 동안만 — 뒤로 가면 멈춰야 "연결됨"이 거짓말이 되지 않는다.
        if newPhase == .active {
            DevicePresence.beginHeartbeat()
        } else {
            DevicePresence.endHeartbeat()
        }
        // 저장·이름 바꾸기·지우기·사용 기록은 전부 앱이 앞에 있는 동안 일어난다 — 뒤로 갈 때 한 번 옮겨 적는다.
        // 맥은 창이 뒤로만 가도(다른 앱으로 옮겨도) 적는다 — 그 순간 메뉴 막대 목록을 열 수 있다.
        if newPhase == .background || (ProcessInfo.processInfo.isMacCatalystApp && newPhase == .inactive) {
            QuickStartPublisher.publish(context: context)
        }
        if newPhase == .active {
            screenVM.timerVM.engine.recalculateOnForeground()
            screenVM.adoptScheduledStartIfDue()
            handleControlWidgetAction()
            startRequestedSetupIfAny()
            screenVM.applyPendingLiveActivityCommand()
            // 전날 알림을 탭해 돌아온 경우 — 콜드 런치가 아니어도 설정을 올려 준다.
            prepareOccasionEveIfDue()
            // 며칠씩 살아 있는 프로세스에서도 "오늘 열었다"를 놓치지 않게 복귀마다 확인한다.
            ActivityReporter.reportForegroundOpen()
            // ⚠️ **구매 권한을 복귀마다 다시 확인한다.** 프로모션 코드 교환·가족 공유·다른 기기
            //    구매는 전부 앱 밖(App Store)에서 일어나고 흐름은 언제나 "앱 → App Store → 복귀"다.
            //    예전에는 이 시점에 아무것도 하지 않아, 코드를 교환하고 돌아와도 잠긴 그대로였다
            //    (`verifyCurrentEntitlements` 는 정의만 있고 호출부가 한 곳도 없었다).
            Task { await StoreManager.shared.verifyCurrentEntitlements() }
        }
    }

    private func handleStateChange(_ oldState: TimerState, _ newState: TimerState) {
        UIApplication.shared.isIdleTimerDisabled =
            (newState == .running || newState == .paused || newState == .overtime)

        trackMeeting(oldState, newState)

        // 걸기 시작하면 "다시 맞추셨네요" 한 줄은 할 일을 다했다 — 끝난 화면에 다시 서지 않게 치운다.
        if newState == .running { screenVM.rememberReentry = nil }

        // 막 시작한 순간에만 — 일시정지에서 돌아올 때마다 물으면 잔소리가 된다.
        if newState == .running, oldState != .paused { askOrRemindAboutDevices() }

        // 무료 기간은 끝까지 마친 날로 센다(`FreeUse`). 끝난 뒤 시간을 넘기는 중이면 상태는 overtime 이다.
        if newState == .finished || newState == .overtime, oldState != .finished, oldState != .overtime {
            FreeUse.recordCompletion(isSession: screenVM.currentMode == .presentation)
            // 공부: 끝까지 마친 뽀모도로를 오늘 몫에 더한다(회 수만큼).
            if occasionRaw == BlankStart.Occasion.study.rawValue, screenVM.rounds > 1 {
                StudyTally.add(screenVM.rounds)
                studyCount = StudyTally.today()
            }
            BlankStart.recordCompletion()
        }

        // 끝난 타이머를 닫고 돌아온 순간이 다음 것을 배울 때다.
        if newState == .idle, oldState == .overtime || oldState == .finished {
            offerNextStepAfterRun()
            // 핵심 행동 — 설문이 이 순간을 기다린다. 끝난 순간에 보내면 발표 화면을 보는 청중 앞에 창이 뜬다.
            // 도중에 멈춘 것과 다른 것을 묻는 차례는 뺀다.
            if activeLesson == nil, !showComplexityQuestion, !showNextOccasion, deviceQuestion == nil {
                LeeoAnalyticsCenter.track(.coreAction("timer"))
            }
        }

        // 끝까지 마친 순간에만 — 도중에 멈춘 사람에게 "다음 자리"를 묻는 건 눈치가 없다.
        if newState == .finished, oldState != .finished { offerNextOccasionIfDue() }

        #if targetEnvironment(macCatalyst)
        MenuBarManager.shared.update(remaining: screenVM.remaining, state: newState)
        #endif
    }

    // MARK: - 다음 자리 예약

    /// 세션을 끝낸 직후 "다음 자리가 언제인가요?"를 한 번 묻는다.
    ///
    /// ⚠️ `RepeatDetector` 로는 이 사람을 못 잡는다 — 그쪽은 **주 단위 반복**을 보는 장치라
    ///    분기 주기(학회 발표·분기 워크숍)에는 영영 걸리지 않는다. 그래서 별도 경로다.
    /// ⚠️ 다른 안내가 뜨는 차례면 양보한다 — 완주 직후는 만족도 게이트도 노리는 자리다.
    private func offerNextOccasionIfDue() {
        guard !showOnboarding else { return }
        guard !showFeedbackNudge, !showGrandfatherThanks, !isShowingPlanChangeNotice,
              deviceQuestion == nil, repeatProposal == nil, timeSuggestion == nil else { return }

        let config = screenVM.normalizedCurrentConfig
        let repeatsWeekly = RepeatDetector.distinctDays(
            of: .init(mainSec: config.mainSec, offsets: config.offsets)
        ) >= 2

        guard NextOccasionReminder.shouldAsk(
            didUseSessionMode: screenVM.currentMode == .presentation,
            completions: Int(UsageMetrics.value(.timerCompletions)),
            repeatsWeekly: repeatsWeekly
        ) else { return }

        NextOccasionReminder.markAsked()
        showNextOccasion = true
    }

    // MARK: - 반복 설정 저장 제안

    private var repeatProposalBinding: Binding<Bool> {
        Binding(get: { repeatProposal != nil },
                set: { if !$0 { repeatProposal = nil } })
    }

    private var timeSuggestionBinding: Binding<Bool> {
        Binding(get: { timeSuggestion != nil },
                set: { if !$0 { timeSuggestion = nil } })
    }

    /// 같은 요일·비슷한 시각에 되풀이하던 설정이 있으면 그걸로 올려 드릴지 묻는다.
    /// - Returns: 물었으면 `true` — 그러면 저장 제안은 이번에 건너뛴다.
    @discardableResult
    private func offerTimeOfDaySetupIfDue() -> Bool {
        guard isIdle, !showOnboarding else { return false }
        guard !showFeedbackNudge, !showGrandfatherThanks, !isShowingPlanChangeNotice, deviceQuestion == nil else { return false }
        guard let config = RepeatDetector.timeOfDaySuggestion() else { return false }

        // 이미 그 설정이 다이얼에 올라와 있으면 권할 것이 없다(마지막 사용 설정이 그것이었던 경우).
        let current = screenVM.normalizedCurrentConfig
        guard RepeatDetector.Config(mainSec: current.mainSec, offsets: current.offsets) != config else {
            return false
        }

        timeSuggestion = config
        return true
    }

    /// 지금 다이얼에 올라온 설정이 **여러 날 반복된 것인데 아직 저장돼 있지 않으면** 한 번 묻는다.
    ///
    /// 무료 사용자에게는 같은 순간이 "기억하려면 Pro" 가 된다 — **한 번뿐**이고
    /// (`RepeatDetector.maxFreeProposals`), 누르면 저장 대신 페이월을 연다. 문구가 처음부터
    /// Pro 라고 말하므로 "권해 놓고 누르는 순간 막는" 일은 없다.
    /// ⚠️ 무료는 콜드 런치에 다이얼이 기본값이라 **마지막으로 쓴 설정**으로 판단한다 —
    ///    다이얼로 보면 무료에서는 반복이 영영 잡히지 않는다.
    /// ⚠️ 다른 안내가 뜨는 차례면 양보한다 — 한 화면에 두 개가 겹치면 둘 다 읽히지 않는다.
    /// ⚠️ 대기 중일 때만. 타이머가 도는 중에 저장 이야기를 꺼내면 화면의 주인공을 가린다.
    /// - Returns: 띄웠으면 `true`.
    @discardableResult
    private func offerToSaveRecurringSetupIfDue() -> Bool {
        guard isIdle, !showOnboarding else { return false }
        guard !showFeedbackNudge, !showGrandfatherThanks, !isShowingPlanChangeNotice, deviceQuestion == nil else { return false }

        let canSave = canRememberSetup || ProGate.canSaveTemplate(
            currentCount: savedTemplates.filter { !Timer.seedTemplateNames.contains($0.name) }.count)
        if !canSave, !LeeoRemoteFlags.isEnabled(RereminderFlag.rememberPitchEnabled) { return false }
        // 무료에게 이 제안은 Pro 권유다 — 설치당 예산 안에서만(`ProMention`).
        if !canSave, !ProMention.canMention(.repeatSetup, isPro: false) { return false }

        let config: RepeatDetector.Config
        if canSave {
            let cfg = screenVM.normalizedCurrentConfig
            config = RepeatDetector.Config(mainSec: cfg.mainSec, offsets: cfg.offsets)
        } else {
            guard let lastUsed = screenVM.lastUsedSetup else { return false }
            config = lastUsed
        }
        guard RepeatDetector.shouldPropose(config,
                                           isAlreadySaved: hasTemplate(matching: config),
                                           canSave: canSave) else { return false }

        repeatProposal = config
        if !canSave {
            AnalyticsManager.log(.rememberPitchShown(kind: "repeat"))
            ProMention.markMentioned(.repeatSetup)
        }
        return true
    }

    // MARK: - "앱이 기억한다" 를 보여 주는 자리 (RememberPitch)

    /// 무료 사용자가 앱을 다시 열어 다이얼이 기본값으로 돌아갔을 때, 다이얼 아래에
    /// "지난번엔 25:00, 알림 3개였어요" 한 줄을 세운다. 모달이 아니다 — 하루 한 번, 일주일까지.
    private func showRememberRecallIfDue() {
        guard isIdle, !showOnboarding, screenVM.currentMode == .timer else { return }
        guard !showFeedbackNudge, !showGrandfatherThanks, !isShowingPlanChangeNotice, deviceQuestion == nil else { return }
        guard LeeoRemoteFlags.isEnabled(RereminderFlag.rememberPitchEnabled) else { return }
        guard ProMention.canMention(.recall, isPro: canRememberSetup) else { return }

        let defaultConfig = RepeatDetector.Config(
            mainSec: TimerScreenViewModel.DefaultSetup.mainSeconds,
            offsets: Array(TimerScreenViewModel.DefaultSetup.offsets)
        )
        guard let config = RememberPitch.recallLine(lastUsed: screenVM.lastUsedSetup,
                                                    canRemember: canRememberSetup,
                                                    isAtDefaultSetup: screenVM.isAtDefaultSetup,
                                                    defaultConfig: defaultConfig) else { return }
        RememberPitch.markRecallShown()
        screenVM.rememberRecall = config
        AnalyticsManager.log(.rememberPitchShown(kind: "recall"))
        ProMention.markMentioned(.recall)
    }

    // MARK: - 손으로 다시 맞춘 순간

    private var dialFingerprint: String {
        let config = screenVM.normalizedCurrentConfig
        return "\(config.mainSec)|\(config.offsets)"
    }

    /// 콜드 런치에 다이얼이 기본값으로 돌아간 무료 사용자라면 지난번 설정을 기억해 둔다.
    private func armReentryWatch() {
        guard !canRememberSetup, isIdle, screenVM.isAtDefaultSetup,
              let lastUsed = screenVM.lastUsedSetup else { return }
        let defaultConfig = RepeatDetector.Config(
            mainSec: TimerScreenViewModel.DefaultSetup.mainSeconds,
            offsets: Array(TimerScreenViewModel.DefaultSetup.offsets).sorted()
        )
        guard lastUsed != defaultConfig else { return }
        reentryTarget = lastUsed
    }

    /// 사용자가 다이얼을 **손으로** 지난번 설정에 다시 맞췄으면 한 줄로 말을 건다.
    ///
    /// "지난번엔 이랬어요"(열 때)보다 이 순간이 낫다 — 불편을 방금 몸으로 겪었다.
    /// ⚠️ 드래그 도중 그 값을 스쳐 지나갈 수 있으므로 1초 머문 뒤에 판단한다.
    /// ⚠️ 한 실행에 한 번, 설치당으로는 `ProMention` 예산 안에서 한 번이다.
    private func checkReentry() {
        guard let target = reentryTarget else { return }
        let current = screenVM.normalizedCurrentConfig
        guard RepeatDetector.Config(mainSec: current.mainSec, offsets: current.offsets) == target else { return }

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            let settled = screenVM.normalizedCurrentConfig
            guard reentryTarget == target,
                  RepeatDetector.Config(mainSec: settled.mainSec, offsets: settled.offsets) == target else { return }
            reentryTarget = nil

            guard isIdle, !canRememberSetup, !isShowingPlanChangeNotice,
                  repeatProposal == nil, timeSuggestion == nil,
                  LeeoRemoteFlags.isEnabled(RereminderFlag.rememberPitchEnabled),
                  ProMention.canMention(.reentry, isPro: false) else { return }

            withAnimation(.easeInOut(duration: 0.25)) {
                screenVM.rememberRecall = nil
                screenVM.rememberReentry = target
            }
            AnalyticsManager.log(.rememberPitchShown(kind: "reentry"))
            ProMention.markMentioned(.reentry)
        }
    }

    /// 예약해 둔 자리의 **전날 저녁부터 그날까지** 앱을 열면, 그때 쓰던 설정을 다이얼에 올린다.
    ///
    /// 예약 시트가 "이 설정 그대로 준비해 둘게요"라고 약속했으므로 **Pro·무료 모두** 올린다.
    /// 무료 사용자에게는 여기에 "이게 Pro 가 매번 하는 일" 이라는 말을 얹는다 — 체험은 이날 한 번이다.
    /// ⚠️ 한 예약에 한 번만 — 그 뒤에 사용자가 바꾼 설정을 다시 덮으면 안 된다.
    /// - Returns: 올렸으면 `true`.
    @discardableResult
    private func prepareOccasionEveIfDue() -> Bool {
        guard isIdle, !showOnboarding else { return false }
        guard let booking = RememberPitch.eveBookingToPrepare(NextOccasionReminder.booking) else { return false }

        RememberPitch.markEvePrepared(booking)
        screenVM.rememberRecall = nil
        withAnimation(.easeInOut(duration: 0.25)) {
            reentryTarget = nil
            screenVM.applyRepeatConfig(mainSec: booking.mainSec, offsets: booking.offsets, toast: false)
        }

        // 설정을 올려 주는 건 약속이다. 마지막 설정 복원이 무료가 됐으니 "이게 Pro 가 하는 일"이라고 말하지 않는다.
        toast.show(Toast(String(localized: "Tomorrow's setup is back on the dial"), duration: 3.0))
        return true
    }

    /// 같은 시간·같은 알림 지점의 템플릿이 이미 있는가.
    /// (문구까지 같아야 하는 `TemplateQuickBar` 의 판정보다 느슨하다 — 여기서 묻는 것은
    ///  "이 상황을 앱이 기억하고 있나"이고, 문구가 달라도 기억은 하고 있는 것이다.)
    private func hasTemplate(matching config: RepeatDetector.Config) -> Bool {
        savedTemplates.contains {
            $0.mainSeconds == config.mainSec && $0.prealertOffsetsSec.sorted() == config.offsets
        }
    }

    // MARK: - 기기 보유 질문 / 안내

    /// 타이머를 걸 때마다 한 번씩 확인한다 — 물어볼 게 있으면 묻고, 없으면 가끔 권한다.
    /// 둘 중 하나만 한다(같은 실행에서 질문과 안내가 겹치면 시끄럽다).
    private func askOrRemindAboutDevices() {
        // 혜택 변경 안내가 떠 있으면 양보한다 — 그 화면 뒤에서 질문이 쌓이면 둘 다 안 읽힌다.
        // 처음 한 번을 끝까지 마치기 전에는 묻지 않는다 — 지금은 타이머 하나만 볼 때다.
        guard !isShowingPlanChangeNotice, stage >= .everything else { return }
        // 세션을 시작한 사람은 지금 대본을 읽고 있다 — 질문 창이 대본을 덮으면 안 된다. 다음 보통 타이머 때 묻는다.
        guard screenVM.currentMode != .presentation else { return }
        #if DEBUG
        if ScreenshotScene.isActive { return }
        #endif
        let starts = Int(UsageMetrics.value(.timerStarts))

        if let device = DeviceOwnership.pendingQuestion(timerStarts: starts) {
            deviceQuestion = device
            return
        }
        // 가지고 있다고 했는데 아직 그 기기에서 안 써 본 사람에게만, 다섯 번 걸 때마다 한 번.
        if let device = DeviceOwnership.pendingReminder(timerStarts: starts) {
            DeviceOwnership.markReminderShown(device, atStart: starts)
            toast.show(Toast(deviceReminderText(device), duration: 3.0))
        }
    }

    private var deviceQuestionBinding: Binding<Bool> {
        Binding(get: { deviceQuestion != nil },
                set: { if !$0 { deviceQuestion = nil } })
    }

    private var deviceQuestionTitle: String {
        switch deviceQuestion {
        case .mac:            return String(localized: "Do you have a Mac?")
        case .watch, .none:   return String(localized: "Do you have an Apple Watch?")
        }
    }

    private func deviceQuestionMessage(_ device: DeviceOwnership.Device) -> String {
        switch device {
        case .watch: return String(localized: "If you do, you can check the remaining time right on your wrist while the timer runs.")
        case .mac:   return String(localized: "If you do, Rereminder can show the remaining time in your Mac menu bar.")
        }
    }

    /// 답을 저장하고, 있다고 했으면 그 자리에서 어디를 보면 되는지 알려준다.
    private func answerDeviceQuestion(_ device: DeviceOwnership.Device, owns: Bool) {
        DeviceOwnership.record(owns ? .yes : .no, for: device)
        deviceQuestion = nil
        guard owns else { return }   // 없다고 한 기기는 안내도 하지 않는다
        toast.show(Toast(deviceGuidanceText(device), duration: 3.0))
    }

    private func deviceGuidanceText(_ device: DeviceOwnership.Device) -> String {
        switch device {
        case .watch: return String(localized: "For alerts on your wrist, start the timer on your Apple Watch")
        case .mac:   return String(localized: "Now check the remaining time in your Mac menu bar too")
        }
    }

    private func deviceReminderText(_ device: DeviceOwnership.Device) -> String {
        switch device {
        case .watch: return String(localized: "For alerts on your wrist, start the timer on your Apple Watch")
        case .mac:   return String(localized: "Open Rereminder on your Mac to follow along")
        }
    }

    /// 위젯·제어센터에서 누른 저장한 설정을 시작한다.
    ///
    /// ⚠️ **🔖 시트에서 템플릿을 누른 것과 똑같은 길이다**(`apply(template:)`). 결제·권한 판정을 여기서
    ///    따로 하지 않는다 — 따로 하면 같은 템플릿이 앱과 위젯에서 다르게 동작한다.
    private func startRequestedSetupIfAny() {
        // 화면 준비 전(콜드 런치에서 활성화가 먼저 온 경우)이면 기록을 남겨 두고 `finishSetupOnAppear` 에서 받는다.
        guard screenVM.timerVM.modelContext != nil else { return }
        guard let raw = QuickStartShelf.takeRequestID() else { return }
        // 이미 도는 타이머는 덮지 않는다. 앱이 열렸으니 도는 타이머가 그대로 보인다.
        guard isIdle else { return }
        // 맥 메뉴 막대의 포모도로 — 저장한 설정이 아니라 이름 붙은 모양이다.
        if raw == Pomodoro.menuID {
            screenVM.startPomodoro()
            #if targetEnvironment(macCatalyst)
            if screenVM.showPermissionWarning { MenuBarManager.shared.bringAppForward() }
            #endif
            return
        }
        guard let id = UUID(uuidString: raw),
              let template = QuickStartPublisher.template(id: id, context: context) else { return }
        AnalyticsManager.log(.presetUsed(name: template.name))
        ActivityReporter.log("quick_start_used")
        screenVM.apply(template: template)
        #if targetEnvironment(macCatalyst)
        // 메뉴 막대에서 건 것이면 창이 뒤에 있다 — 알림 권한 경고가 시작을 붙잡았으면 보이게 앞으로.
        if screenVM.showPermissionWarning { MenuBarManager.shared.bringAppForward() }
        #endif
    }

    private func handleControlWidgetAction() {
        let shared = UserDefaults(suiteName: "group.leeo.toki")
        // 오래된 명령은 버린다(`SiriTimerCommand.lifetime`) — 몇 시간 뒤 앱을 연 순간 적용되면 안 된다.
        guard let action = SiriTimerCommand.take(from: shared) else { return }

        switch action {
        case "start":
            if screenVM.state == .idle || screenVM.state == .finished {
                if let siriDuration = shared?.object(forKey: "siriTimerDuration") as? Int, siriDuration > 0 {
                    shared?.removeObject(forKey: "siriTimerDuration")
                    // 다이얼이 담을 수 있는 시간으로 자른다 — 넘는 값이 다이얼·시간 시트에 그대로 들어가지 않게.
                    let seconds = min(siriDuration, TimeMapper.maxSeconds)
                    screenVM.mainMinutes = seconds / 60
                    screenVM.mainSeconds = seconds % 60
                    screenVM.initialConfiguration()
                }
                screenVM.start()
            }
        case "stop":
            if screenVM.state == .running || screenVM.state == .paused || screenVM.state == .overtime {
                screenVM.cancel()
            }
        case "pause":
            if screenVM.state == .running {
                screenVM.pause()
            }
        case "resume":
            if screenVM.state == .paused {
                screenVM.resume()
            }
        default:
            break
        }
    }
}

private extension View {
    /// 만족도·한 문장 의견을 이번 실행에 물을지. `enabled` 는 실행 내내 같은 값이어야 한다(바뀌면 화면이 다시 생긴다).
    @ViewBuilder
    func satisfactionCheck(enabled: Bool, policy: LeeoReviewPolicy) -> some View {
        if enabled {
            leeoSatisfactionCheck(RereminderSpec.self, policy: policy)
        } else {
            self
        }
    }
}
