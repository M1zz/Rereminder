//
//  ProGate.swift
//  Rereminder
//
//  무료/Pro 기능 제한 게이트 (5+5 trial 모델)
//
//  **파는 축은 "알림 개수"가 아니라 "세션 운영"이다.**
//
//  왜 바꿨나: 이 앱이 기본 시계 앱 대신 설치될 이유는 "끝나기 전에 여러 번 알려 준다" 하나뿐인데,
//  바로 그것을 개수로 세면 무료 사용자가 손에 쥔 것은 **기능적으로 기본 타이머**다. 결제는
//  잔존 위에서만 일어나는데, 잔존이 생길 자리를 게이트가 먼저 막고 있었다. 게다가 그 벽에
//  걸리는 사람은 **발표자·강사·퍼실리테이터**(= 실제로 돈을 낼 사람)이고, 25/5로 고정된
//  포모도로 사용자는 알림 2개로 충분해 페이월을 한 번도 보지 않았다 — 정확히 반대로 작동했다.
//
//  잠금 원칙:
//  - 무료: 타이머, **예비 알림 무제한**, Live Activity, 소리/진동, Watch, 위젯, 커스텀 메시지,
//    테마/라벨 색상. ⚠️ **워치·맥을 유료로 돌리지 말 것** — 수업 중 강사 손목에서 진동하는
//    워치 화면은 다른 강사에게 보이는 유일한 광고다. 막으면 획득 경로를 스스로 끊는다.
//  - 유료 칸이 파는 것은 **쌓이는 것**(템플릿 무제한·전체 기록)과 **세션 운영**(구간 이름·대본)이다.
//
//  ⚠️ 이름은 "발표 모드"가 아니라 **"세션 모드"**다. 필라테스 강사는 "발표 모드"를 보고 자기
//     것이라고 생각하지 않는데, 실제로는 그가 이 기능의 주 사용자다("세션"은 강사·트레이너가
//     쓰는 말이고 학회 발표자에게도 통한다). 코드 식별자(`presentationMode`)는 계약이라 그대로다.
//
//  트림(`ProTier`, 2.3.3):
//  - 플러스 = 기억(`ProTier.plus`) — 템플릿 무제한 + 전체 기록
//  - Pro 전체(session) — 기억 + 세션 모드·대본
//    기억을 산 사람은 차액(proUpgrade)으로 올린다. 가격은 App Store Connect 가 원본이다.
//
//  무료 기간(`FreeUse`, 2.3.5): 문턱에 닿을 때까지는 **모든 기능이 열린다.**
//  ⚠️ 이 파일의 판정은 언제나 예전 판정보다 **넓어야** 한다 — 이미 누리던 것을 줄이지 않는다.
//     무료 기간에는 5+5 를 태우지 않고, 문턱 뒤에도 남은 횟수는 그대로다(`FreeUseTests`).
//
//  문턱 뒤 무료:
//  - 언제나 무료: 마지막 설정 복원, 저장해 둔 템플릿 불러오기, 오버타임
//  - 템플릿 저장은 `freeSavedSetups` 개까지(이미 더 있으면 지우지 않고 새로 저장만 막는다)
//  - 기록은 문턱 전 기록 + 최근 30일(`FreeUse.isRecordVisible`), 처음 열어 보는 5+5 는 전체
//  - 세션 모드는 5+5 가 남은 만큼
//

import Foundation
import LeeoKit

enum ProGate {

    // MARK: - Pro 기능 정의

    enum Feature: String, CaseIterable {
        /// 세션 모드 — 구간 이름·대본. ⚠️ `rawValue`("presentationMode")는 **바꾸지 말 것**:
        /// 분석 이벤트 슬라이스(`paywall_shown:presentationMode`)와 스냅샷이 이 문자열을 쓴다.
        /// 사람에게 보이는 이름만 "세션 모드"다.
        case presentationMode
        case overtimeTracking         // 오버타임 카운트
        /// **기억하기** — 템플릿 저장·불러오기 + 마지막 설정 복원.
        /// ⚠️ `rawValue`("unlimitedTemplates")는 **바꾸지 말 것**: 분석 이벤트 슬라이스와
        /// 스냅샷이 이 문자열을 쓴다. 파는 것이 "개수"에서 "기억"으로 바뀌었을 뿐이다.
        case unlimitedTemplates
        case timerHistory             // 타이머 사용 통계

        var displayName: String {
            switch self {
            case .presentationMode:       return "Session Mode"
            case .overtimeTracking:       return "Overtime Tracking"
            case .unlimitedTemplates:     return "Saved setups"
            case .timerHistory:           return "Timer History & Stats"
            }
        }

        var icon: String {
            switch self {
            case .presentationMode:       return "person.and.background.dotted"
            case .overtimeTracking:       return "timer.circle.fill"
            case .unlimitedTemplates:     return "bookmark.fill"
            case .timerHistory:           return "chart.bar.fill"
            }
        }

        /// 이 기능을 여는 가장 낮은 트림. 페이월은 이걸 보고 어느 트림을 앞에 세울지 정한다.
        var tier: ProTier {
            switch self {
            case .overtimeTracking:                return .free
            case .unlimitedTemplates, .timerHistory: return .plus
            case .presentationMode:                return .session
            }
        }

        /// 5+5 trial 적용 대상인지 (slot 기반 templates 는 제외)
        var supportsTrial: Bool {
            switch self {
            case .unlimitedTemplates, .overtimeTracking: return false
            default: return true
            }
        }
    }

    // MARK: - Free Limits

    // ⚠️ **예비 알림에는 한도가 없다.** 예전에 있던 `freePrealertLimit` 은 삭제됐다 —
    //    되살리지 말 것. 그 한도는 이 앱을 설치할 이유 자체를 무료 사용자에게서 빼앗았고,
    //    벽에 걸리는 사람이 하필 결제 가능성이 가장 큰 사람(발표자·강사·퍼실리테이터)이었다.
    //    자세한 근거는 파일 머리말 참고.
    //
    /// 문턱 뒤 무료로 **새로** 저장할 수 있는 설정 수의 한도. 시드는 세지 않는다.
    /// ⚠️ 한도를 넘게 갖고 있어도 지우거나 잠그지 않는다 — 새 저장만 막는다.
    static let freeSavedSetups = 3

    // MARK: - 무료 한도 선언 (LeeoGatePolicy)

    /// **무료로 어디까지 쓰나**의 단일 선언 — `RereminderSpec` 의 수익모델이 이 값을 싣는다.
    ///
    /// - 체험이 도는 세 기능은 **체험 한 바퀴 = `TrialCounter.firstStageLimit` 번**이다. 1차 페이월에서
    ///   "5번 더"를 받으면 같은 크기의 둘째 바퀴가 열린다(5+5). 둘째 바퀴의 판정도 같은 한도로 센다.
    /// - 기억(`unlimitedTemplates`)은 무료 몫이 없는 hard gate 라 `proOnly` 다(플러스 이상이 연다).
    /// - `warnWhenRemaining`: 한 바퀴에 이만큼 남으면 **벽에 닿기 전에** 미리 알린다(`nearLimitRemaining`).
    ///   벽에서 처음 듣는 것보다 전환·체감이 모두 낫다.
    /// ⚠️ 키는 `Feature.rawValue` 다 — 분석 슬라이스와 같은 문자열이라 바꾸지 말 것.
    static let gatePolicy = LeeoGatePolicy(
        freeLimits: Dictionary(uniqueKeysWithValues: Feature.allCases
            .filter(\.supportsTrial)
            .map { ($0.rawValue, TrialCounter.firstStageLimit) }),
        proOnly: [Feature.unlimitedTemplates.rawValue],
        warnWhenRemaining: 2,
        tiers: memberTiers
    )

    /// 회원 카드 · 감사가 읽는 등급(Plus 실버 · Pro). **판정에는 쓰지 않는다** — `features` 가 비어 있어서
    /// 무엇을 열고 막는지는 위 한도 · `ProTier` 그대로다. 이 앱은 LeeoKit 페이월을 쓰지 않으니 화면도 그대로다.
    /// ⚠️ Pro 칸에는 `entitlementIDs` 를 **모두** 적는다 — 빠진 Pro 상품이 있으면 그 사람을 아래 칸으로 읽는다.
    static let memberTiers: [LeeoTier] = [
        LeeoTier(id: "plus", name: "Plus",
                 productIDs: StoreManager.ProductID.allCases.filter { $0.tier == .plus }.map(\.rawValue),
                 features: []),
        LeeoTier(id: "pro", name: "Pro",
                 productIDs: StoreManager.ProductID.allCases.filter { $0.tier != .plus }.map(\.rawValue),
                 features: []),
    ]

    /// 이번에 쓰고 나면 **지금 바퀴에 몇 번 남는지** — 미리 알릴 때만 값이 있다(그 외에는 nil).
    ///
    /// 판정은 `LeeoGate` 가 `gatePolicy` 로 한다. 이 앱의 체험은 바퀴가 둘이라, 둘째 바퀴에서는
    /// 첫 바퀴만큼을 빼고 센다. 이미 막혔으면 nil 이다 — 그때는 페이월이 말한다.
    /// - Parameter isUnlocked: 이 기능이 이미 열려 있는가(Pro·트림). 테스트에서 주입한다.
    static func nearLimitRemaining(_ feature: Feature,
                                   used: Int? = nil,
                                   extended: Bool? = nil,
                                   isUnlocked: Bool? = nil) -> Int? {
        let unlocked = isUnlocked ?? (StoreManager.isProUser || StoreManager.tier >= feature.tier)
        guard feature.supportsTrial, !unlocked, !FreeUse.isActive else { return nil }
        let used = used ?? TrialCounter.count(for: feature)
        let extended = extended ?? TrialCounter.extensionAccepted(for: feature)
        // 첫 바퀴를 다 쓴 뒤 둘째 바퀴를 받지 않았다면 이미 벽이다.
        if used >= TrialCounter.firstStageLimit && !extended { return nil }
        let inRound = used >= TrialCounter.firstStageLimit ? used - TrialCounter.firstStageLimit : used
        let gate = LeeoGate(policy: gatePolicy, hasPro: false, isTrialActive: false)
        if case .allowedNearLimit(let remaining) = gate.evaluate(feature.rawValue, current: inRound) {
            return remaining
        }
        return nil
    }

    // MARK: - Gate Result

    enum PaywallStage: String {
        case first   // 5회 후 1차 페이월
        case second  // 10회 후 2차 페이월
    }

    enum GateResult {
        case allowed                                                    // Pro 사용자
        case allowedWithTrial(remaining: Int, stage: PaywallStage)      // 무료, 체험 가능
        case blocked(stage: PaywallStage)                               // 페이월 표시 필요

        var isAllowed: Bool {
            switch self {
            case .allowed, .allowedWithTrial: return true
            case .blocked: return false
            }
        }

        var trialRemaining: Int? {
            if case .allowedWithTrial(let r, _) = self { return r }
            return nil
        }
    }

    // MARK: - Evaluate (5+5 logic)

    static func evaluate(_ feature: Feature) -> GateResult {
        if StoreManager.isProUser { return .allowed }
        // 기억 트림은 기억 기능만 연다 — 세션 모드·오버타임·기록은 여전히 Pro 전체다.
        if StoreManager.tier >= feature.tier { return .allowed }
        // 무료 기간에는 전부 열린다. ⚠️ `recordUsage` 도 멈추므로 원래 갖고 있던 5+5 는 그대로 남는다.
        if FreeUse.isActive { return .allowed }

        // Trial 미지원 기능은 무조건 blocked
        guard feature.supportsTrial else {
            return .blocked(stage: .first)
        }

        let used = TrialCounter.count(for: feature)
        let firstLimit = TrialCounter.firstStageLimit
        let secondLimit = TrialCounter.secondStageLimit
        let extended = TrialCounter.extensionAccepted(for: feature)

        if used < firstLimit {
            return .allowedWithTrial(remaining: firstLimit - used, stage: .first)
        }
        if used < secondLimit && extended {
            return .allowedWithTrial(remaining: secondLimit - used, stage: .second)
        }
        if used < secondLimit && !extended {
            return .blocked(stage: .first)
        }
        return .blocked(stage: .second)
    }

    /// 사용자가 기능을 실제로 사용했을 때 호출 (Pro면 no-op)
    static func recordUsage(_ feature: Feature) {
        guard !StoreManager.isProUser, !FreeUse.isActive else { return }
        guard feature.supportsTrial else { return }
        TrialCounter.increment(feature)
        AnalyticsManager.log(.premiumFeatureUsed(
            feature: feature,
            trialCount: TrialCounter.count(for: feature)
        ))
    }

    /// 1차 페이월에서 "5번 더 체험" 수락
    static func acceptExtendedTrial(_ feature: Feature) {
        guard feature.supportsTrial else { return }
        TrialCounter.acceptExtension(for: feature)
    }

    // MARK: - Legacy Bool API (호환성 유지)

    static func isAvailable(_ feature: Feature) -> Bool {
        evaluate(feature).isAllowed
    }

    /// **템플릿을 개수 제한 없이 저장해도 되는가** — 기억 트림 이상이거나 무료 기간.
    /// 불러오기와 마지막 설정 복원은 이 판정을 보지 않는다(언제나 무료).
    static var canRememberSetup: Bool { StoreManager.canRememberSetup || FreeUse.isActive }

    /// 템플릿을 하나 더 저장해도 되는가.
    /// - Parameter currentCount: 사용자가 저장한 템플릿 수(시드 제외).
    static func canSaveTemplate(currentCount: Int) -> Bool {
        canRememberSetup || currentCount < freeSavedSetups
    }

    /// 발표 모드 사용 가능 여부
    static var canUsePresentationMode: Bool {
        evaluate(.presentationMode).isAllowed
    }

    /// 오버타임 추적 사용 가능 여부
    static var canUseOvertime: Bool {
        evaluate(.overtimeTracking).isAllowed
    }

    /// 타이머 통계 사용 가능 여부
    static var canUseHistory: Bool {
        evaluate(.timerHistory).isAllowed
    }

    // MARK: - 이 설치가 체험의 어디쯤인가 (익명 통계용)

    /// 체험이 도는 기능. `unlimitedTemplates` 는 hard gate 라 빠진다.
    private static var trialFeatures: [Feature] { Feature.allCases.filter(\.supportsTrial) }

    /// 체험을 **실제로 태우는 중**인가 — 한 번이라도 써 봤고, 아직 열려 있고, 아직 안 냈다.
    ///
    /// ⚠️ "아직 안 막혔다"로 세면 안 된다. 갓 깐 설치도 세 기능이 모두
    ///    `allowedWithTrial(remaining: 5)` 라서, 그렇게 세면 **신규 설치가 전부 체험자가 된다.**
    ///    다른 앱에서 신규 설치의 99%가 유료로 기록된 것과 같은 실수다.
    ///    그래서 `count > 0` (실제로 써 봤는가)을 반드시 함께 본다.
    static var isBurningTrial: Bool {
        guard !StoreManager.isProUser else { return false }
        return trialFeatures.contains { feature in
            guard TrialCounter.count(for: feature) > 0 else { return false }
            if case .allowedWithTrial = evaluate(feature) { return true }
            return false
        }
    }

    /// 체험을 다 써서 **지금 막혀 있는가.** 값을 낼 이유가 지금 있는 사람이다.
    ///
    /// 한 기능이라도 막혔으면 참이다 — 막힌 기능이 하나라도 있으면 그 사람 앞에는 벽이 서 있다.
    /// `isBurningTrial` 과 동시에 참일 수 있다(기록은 다 썼는데 발표 모드는 아직 남은 사람).
    /// 그때는 막힌 쪽이 더 급한 사실이라, 허브의 무리 카드가 막힘을 먼저 센다.
    static var isTrialExhausted: Bool {
        guard !StoreManager.isProUser else { return false }
        return trialFeatures.contains { !evaluate($0).isAllowed }
    }
}
