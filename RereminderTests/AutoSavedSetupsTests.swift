//
//  AutoSavedSetupsTests.swift
//  RereminderTests
//
//  무료 기간에 앱이 저절로 저장한 설정(`AutoSavedSetups`).
//  지키는 것: 저절로 저장한 것은 무료 저장 몫을 쓰지 않는다 · 직접 저장한 것은 후보가 아니다 ·
//  지운다고 한 번만 묻고, 남기면 남긴다.
//

import XCTest
@testable import Rereminder

final class AutoSavedSetupsTests: XCTestCase {

    private var suiteName = ""
    private let opened = AutoSavedSetups.freeUseOpenedAt

    override func setUp() {
        super.setUp()
        suiteName = "AutoSavedSetupsTests.\(UUID().uuidString)"
        FreeUse.defaults = UserDefaults(suiteName: suiteName) ?? .standard
    }

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        FreeUse.defaults = .standard
        super.tearDown()
    }

    private func template(_ id: UUID = UUID(), daysAfterOpen: Double, favorite: Bool = false,
                          presentation: Bool = false, seed: Bool = false) -> AutoSavedSetups.Template {
        .init(id: id, createdAt: opened.addingTimeInterval(daysAfterOpen * 86_400),
              isFavorite: favorite, isPresentation: presentation, isSeed: seed)
    }

    // MARK: - 후보

    func testRecordedIDsAreAlwaysCandidates() {
        let id = UUID()
        let result = AutoSavedSetups.candidates([template(id, daysAfterOpen: -100, favorite: true)],
                                                recorded: [id], reachedAt: nil, isNewInstall: true)
        XCTAssertEqual(result, [id])
    }

    /// 기록이 생기기 전의 것은 무료 기간 안에 만들어진, 즐겨찾기 · 세션 · 시드가 아닌 것만.
    func testUnrecordedTemplatesAreJudgedByDateAndKind() {
        let inPeriod = template(daysAfterOpen: 3)
        let beforePeriod = template(daysAfterOpen: -3)
        let favorite = template(daysAfterOpen: 3, favorite: true)
        let session = template(daysAfterOpen: 3, presentation: true)
        let seed = template(daysAfterOpen: 3, seed: true)
        let afterThreshold = template(daysAfterOpen: 20)

        let result = AutoSavedSetups.candidates(
            [inPeriod, beforePeriod, favorite, session, seed, afterThreshold],
            recorded: [], reachedAt: opened.addingTimeInterval(10 * 86_400), isNewInstall: false)
        XCTAssertEqual(result, [inPeriod.id])
    }

    /// 백지로 시작한 설치는 저절로 저장되지 않았다 — 기록 없는 것은 전부 직접 저장한 것이다.
    func testNewInstallHasNoUnrecordedCandidates() {
        let result = AutoSavedSetups.candidates([template(daysAfterOpen: 3)],
                                                recorded: [], reachedAt: nil, isNewInstall: true)
        XCTAssertTrue(result.isEmpty)
    }

    // MARK: - 무료 저장 몫

    func testRecordedSetupDoesNotCountUntilSavedByHand() {
        let id = UUID()
        AutoSavedSetups.record(id)
        XCTAssertTrue(AutoSavedSetups.isExcludedFromQuota(id))

        AutoSavedSetups.forget(id)
        XCTAssertFalse(AutoSavedSetups.isExcludedFromQuota(id), "직접 저장하면 그 사람의 것이다")
    }

    // MARK: - 묻기

    func testOffersOnceAfterThresholdToUnpaidUsersWithCandidates() {
        XCTAssertFalse(AutoSavedSetups.shouldOffer(isPaid: false, hasCandidates: true), "아직 무료 기간이다")

        FreeUse.markReachedForTesting()
        XCTAssertTrue(AutoSavedSetups.shouldOffer(isPaid: false, hasCandidates: true))
        XCTAssertFalse(AutoSavedSetups.shouldOffer(isPaid: true, hasCandidates: true), "결제한 사람에게는 원래 권리다")
        XCTAssertFalse(AutoSavedSetups.shouldOffer(isPaid: false, hasCandidates: false))

        AutoSavedSetups.markCleaned()
        XCTAssertFalse(AutoSavedSetups.shouldOffer(isPaid: false, hasCandidates: true), "한 번만 묻는다")
    }

    /// 남기기로 한 것은 남고, 무료 저장 몫도 쓰지 않는다.
    func testKeepingStopsAskingAndKeepsThemOutOfQuota() {
        FreeUse.markReachedForTesting()
        let id = UUID()
        AutoSavedSetups.markKept([id])
        XCTAssertTrue(AutoSavedSetups.isExcludedFromQuota(id))
        XCTAssertFalse(AutoSavedSetups.shouldOffer(isPaid: false, hasCandidates: true))
    }
}
