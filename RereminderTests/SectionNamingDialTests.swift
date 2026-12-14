//
//  SectionNamingDialTests.swift
//  RereminderTests
//
//  세션 모드에서 구간 이름을 고치는 동안만 원이 비킨다. 포커스가 풀리면 원과 시작 버튼이
//  **반드시** 돌아와야 한다 — 예전에는 "편집 중" 값이 따로 남아 원이 돌아오지 않았다(QA-1).
//

import XCTest
@testable import Rereminder

final class SectionNamingDialTests: XCTestCase {

    private func naming(_ focused: Int?, holding: Bool,
                        presentation: Bool = true, editable: Bool = true) -> Bool {
        TimerMainView.isNamingSections(focusedIndex: focused, isHolding: holding,
                                       isPresentationMode: presentation, isTimeEditable: editable)
    }

    func testDialStepsAsideWhileEditingName() {
        XCTAssertTrue(naming(0, holding: false))
    }

    /// ✓ 를 누르고 잠깐의 틈이 지나면 원이 돌아온다.
    func testDialReturnsWhenFocusGoneAndHoldOver() {
        XCTAssertFalse(naming(nil, holding: false))
    }

    /// 구간 1 → 2 로 옮기는 틈에는 원이 튀어나오지 않는다.
    func testHoldBridgesFocusMove() {
        XCTAssertTrue(naming(nil, holding: true))
    }

    /// 도는 중이거나 세션 모드가 아니면 무엇이 남아 있어도 원(정지 버튼)을 가리지 않는다.
    func testNeverHidesDialWhenRunningOrNotSession() {
        XCTAssertFalse(naming(0, holding: true, editable: false))
        XCTAssertFalse(naming(0, holding: true, presentation: false))
    }
}
