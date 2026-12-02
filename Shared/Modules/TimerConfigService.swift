//
//  TimerConfigService.swift
//  Rereminder
//
//  타이머 템플릿 CRUD & 설정 관리
//  TimerScreenViewModel에서 분리
//

import Foundation
import OSLog
import SwiftData

@MainActor
final class TimerConfigService {

    private var context: ModelContext?

    /// 저장 실패는 화면에 오류가 뜨지 않는다(2.2.3 의 "저장이 안 된다" 제보가 그랬다) — 기록으로 남긴다.
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.xa.toki", category: "templates")
    /// 템플릿 저장(중복 비교 + 저장 + 정리)이 얼마나 걸리는지 Instruments 에서 본다.
    private static let signposter = OSSignposter(subsystem: Bundle.main.bundleIdentifier ?? "com.xa.toki",
                                                 category: "templates")

    /// 저장해 둘 수 있는 템플릿의 최대 개수. **결제 여부로 갈리지 않는다.**
    ///
    /// ⚠️ 무료를 0 으로 두지 말 것. 무료의 뜻은 "저장을 하지 않는다"(`saveIfNeeded` 첫 줄)이지
    ///    "저장한 뒤 지운다"가 아닌데, 한도를 0 으로 두면 아래 정리 루프가 **시드 템플릿까지
    ///    통째로** 지웠다 — 무료 사용자는 타이머를 한 번 시작하는 것만으로(시작이
    ///    `saveIfNeeded` 를 부른다) 칩이 전부 사라졌다. "템플릿이 저장되지 않는다"는 제보의 정체.
    private let maxTemplates = 100

    func attachContext(_ ctx: ModelContext) {
        self.context = ctx
    }

    // MARK: - Seed Data

    /// 첫 실행 시 심는 기본 템플릿 한 줄 — 이름 없는 큰 튜플로 두면 어느 자리가 무엇인지 읽히지 않는다
    private struct SeedTemplate {
        let name: String
        let mainSec: Int
        let offsets: [Int]
        let label: String
        let colorHex: String
    }

    /// 첫 실행 시 시나리오별 기본 프리셋 템플릿 삽입
    func seedIfNeeded() {
        guard let ctx = context else { return }
        let key = "hasSeededTemplates"
        guard !UserDefaults.standard.bool(forKey: key) else { return }

        // 이미 템플릿이 있으면 시드 불필요 (기존 사용자)
        if !fetchRecents().isEmpty {
            UserDefaults.standard.set(true, forKey: key)
            return
        }

        let seeds: [SeedTemplate] = [
            SeedTemplate(name: "Presentation 30 min", mainSec: 1800, offsets: [600, 300, 60],
                         label: "Presentation", colorHex: "#FF3B30"),
            SeedTemplate(name: "Mentoring 40 min", mainSec: 2400, offsets: [600, 300, 60],
                         label: "Mentoring", colorHex: "#34C759"),
            SeedTemplate(name: "Study 25 min", mainSec: 1500, offsets: [300, 60],
                         label: "Study", colorHex: "#5AC8FA"),
            SeedTemplate(name: "Exercise 30 min", mainSec: 1800, offsets: [300, 60],
                         label: "Exercise", colorHex: "#FF2D55"),
            SeedTemplate(name: "Meeting 60 min", mainSec: 3600, offsets: [600, 300],
                         label: "Meeting", colorHex: "#007AFF"),
        ]

        for s in seeds {
            let t = Timer(
                name: s.name,
                mainSeconds: s.mainSec,
                prealertOffsetsSec: s.offsets,
                label: s.label,
                colorHex: s.colorHex,
                isFavorite: true
            )
            ctx.insert(t)
        }

        do {
            try ctx.save()
            UserDefaults.standard.set(true, forKey: key)
        } catch {
            Self.log.error("시드 템플릿 저장 실패: \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - Template CRUD

    /// 최근 템플릿 조회 (생성일 역순)
    func fetchRecents() -> [Timer] {
        guard let ctx = context else { return [] }
        let desc = FetchDescriptor<Timer>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        let recents = (try? ctx.fetch(desc)) ?? []
        // 익명 사용 스냅샷이 실어 보낼 "현재 템플릿 수" 미러 — 개수만, 이름·내용은 나가지 않는다.
        UsageMetrics.setTemplateCount(recents.count)
        return recents
    }

    /// 같은 설정의 템플릿이 없을 때만 저장하고, 최대 개수를 넘으면 오래된 것을 지운다.
    ///
    /// ⚠️ **돈을 내지 않은 사람의 템플릿은 어떤 경우에도 지우지 않는다.**
    ///    저장이 막히는 것과 갖고 있던 템플릿이 사라지는 것은 전혀 다른 일이다.
    /// ⚠️ 시작할 때 저절로 저장하는 것(`automatic`)은 무료 몫을 쓰지 않는다 — 쓰면 사용자가 고르지도
    ///    않은 설정이 한도를 채워, 정작 저장을 누를 때 막힌다.
    ///
    /// 중복은 **전체 템플릿**과 견준다. 맨 앞 하나만 보면 A·B 를 번갈아 쓸 때마다 같은 설정이
    /// 다시 쌓여 칩이 복사본으로 채워진다(시작할 때마다 이 함수가 불린다).
    ///
    /// - Returns: 이 설정이 템플릿으로 남아 있으면 true (새로 저장했거나 이미 있었거나).
    @discardableResult
    func saveIfNeeded(
        mainSec: Int,
        offsets: [Int],
        prealertMessages: [Int: String],
        finishMessage: String?,
        sectionsData: Data? = nil,
        rounds: Int = 1,
        automatic: Bool = false
    ) -> Bool {
        if automatic {
            guard ProGate.canRememberSetup else { return false }
        } else {
            // 앱이 저절로 저장한 것은 몫에 넣지 않는다 — 사용자가 고른 설정이 아니다(`AutoSavedSetups`).
            let saved = fetchRecents().filter {
                !Timer.seedTemplateNames.contains($0.name) && !AutoSavedSetups.isExcludedFromQuota($0.id)
            }.count
            guard ProGate.canSaveTemplate(currentCount: saved) else { return false }
        }
        guard let ctx = context else { return false }
        let interval = Self.signposter.beginInterval("saveTemplate")
        defer { Self.signposter.endInterval("saveTemplate", interval) }

        let normalizedFinish = (finishMessage?.isEmpty ?? true) ? nil : finishMessage

        // ⚠️ 견주기 전에 **저장될 모양으로 맞춘다**. `Timer.validateInPlace` 가 범위를 벗어난
        //    값을 걸러내고 오름차순으로 정렬해 저장하므로, 받은 순서 그대로 비교하면
        //    [300, 60] 과 저장된 [60, 300] 이 다른 것이 되어 같은 설정이 매번 새로 쌓인다.
        let normalizedOffsets = Array(Set(offsets.filter { $0 > 0 && $0 < mainSec })).sorted()

        // 중복 체크 — 이미 같은 설정이 있으면 저장한 것과 같다
        let existing = fetchRecents().first { template in
            template.mainSeconds == mainSec
                && template.prealertOffsetsSec == normalizedOffsets
                && template.prealertMessages == prealertMessages
                && template.finishMessage == normalizedFinish
                && template.rounds == max(1, rounds)
        }
        if let existing {
            // 저절로 저장돼 있던 설정을 사람이 직접 저장했다 — 이제 그 사람의 것이다.
            if !automatic { AutoSavedSetups.forget(existing.id) }
            // 같은 설정에 구간 이름·대본만 고쳐 다시 저장했으면 그 글을 새로 싣는다.
            if let sectionsData, existing.sectionsData != sectionsData {
                existing.sectionsData = sectionsData
                try? ctx.save()
            }
            return true
        }

        let entry = Timer(
            name: makeTemplateName(mainSec: mainSec, offsets: normalizedOffsets),
            mainSeconds: mainSec,
            prealertOffsetsSec: normalizedOffsets,
            prealertMessages: prealertMessages,
            finishMessage: normalizedFinish,
            sectionsData: sectionsData,
            rounds: rounds
        )
        ctx.insert(entry)
        do {
            try ctx.save()
            AnalyticsManager.log(.presetSaved(name: entry.name, durationSeconds: mainSec))
            // 무료 기간이라 저장된 것만 적는다 — 결제한 사람의 저절로 저장은 원래 권리다.
            if automatic, !StoreManager.canRememberSetup { AutoSavedSetups.record(entry.id) }
        } catch {
            Self.log.error("타이머 템플릿 저장 실패: \(String(describing: error), privacy: .public)")
            ctx.delete(entry)
            return false
        }

        // 최대 개수 초과 시 오래된 것부터 삭제
        let recents = fetchRecents()
        if StoreManager.canRememberSetup, recents.count > maxTemplates {
            // ⚠️ 즐겨찾기와 실행 기록이 달린 템플릿은 지우지 않는다. 기존 사용자는 실행마다 그 설정이 기록에 물려
            //    템플릿 수에 함께 쌓이므로(`TimerViewModel.recordLink`), 오래 쓴 결제자는 새 설정을 걸 때마다
            //    아끼던 즐겨찾기가 지워졌고, 템플릿을 지우면 기록도 함께 지워져(`runs` 의 cascade) 지난 기록까지 사라졌다.
            for old in recents.dropFirst(maxTemplates) where !old.isFavorite && (old.runs ?? []).isEmpty {
                ctx.delete(old)
            }
            do {
                try ctx.save()
            } catch {
                Self.log.error("오래된 템플릿 삭제 실패: \(String(describing: error), privacy: .public)")
            }
        }
        return true
    }

    // MARK: - 무료 기간에 저절로 저장된 설정 정리

    /// 정리할 후보 템플릿 (`AutoSavedSetups.candidates`).
    func autoSavedCleanupCandidates(isNewInstall: Bool) -> [Timer] {
        let all = fetchRecents()
        let ids = Set(AutoSavedSetups.candidates(
            all.map { .init(id: $0.id, createdAt: $0.createdAt, isFavorite: $0.isFavorite,
                            isPresentation: $0.isPresentation,
                            isSeed: Timer.seedTemplateNames.contains($0.name)) },
            recorded: AutoSavedSetups.ids, reachedAt: FreeUse.reachedAt, isNewInstall: isNewInstall))
        return all.filter { ids.contains($0.id) }
    }

    /// 템플릿을 지운다. ⚠️ 실행 기록은 남긴다 — 관계가 cascade 라 그냥 지우면 그 설정으로 돈 기록까지 사라진다.
    /// - Returns: 저장에 성공했으면 true.
    @discardableResult
    func deleteKeepingHistory(_ templates: [Timer]) -> Bool {
        guard let ctx = context, !templates.isEmpty else { return true }
        for template in templates {
            for record in template.runs ?? [] { record.template = nil }
            template.runs = []
            ctx.delete(template)
        }
        do {
            try ctx.save()
            return true
        } catch {
            Self.log.error("저절로 저장된 템플릿 정리 실패: \(String(describing: error), privacy: .public)")
            ctx.rollback()
            return false
        }
    }

    // MARK: - Template Name 생성

    /// 저장용 영어 이름. 화면에는 `Timer.displayName` 이 지금 언어로 다시 써서 보여 준다
    func makeTemplateName(mainSec: Int, offsets: [Int]) -> String {
        Timer.generatedName(mainSec: mainSec, offsets: offsets)
    }

    /// 시간 기반 자동 이름 생성 (Live Activity 등에서 사용)
    func makeAutoName(mainSec: Int) -> String {
        mainSec >= 60 ? TimeMapper.durationText(mainSec) : String(localized: "Timer")
    }
}
