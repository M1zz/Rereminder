//
//  SectionTextSyncTests.swift
//  RereminderTests
//
//  구간 이름·대본 동기화의 판정 — 더 나중에 고친 쪽이 이기고, 빈 기기가 다른 기기의 대본을 지우지 않는다.
//

import XCTest
@testable import Rereminder

final class SectionTextSyncTests: XCTestCase {
    private let me = "mac"
    private let other = "iphone"
    private let t0 = Date(timeIntervalSince1970: 1_000_000)

    private func payload(from device: String, at date: Date, script: String = "안녕하세요") -> SectionTextSync.Payload {
        SectionTextSync.Payload(text: .init(names: [0: "도입"], scripts: [0: script]),
                                updatedAt: date, sourceDeviceID: device)
    }

    private func decide(_ remote: SectionTextSync.Payload?, local: Date?, empty: Bool = false) -> SectionTextSync.Decision {
        SectionTextSync.decide(remote: remote, localUpdatedAt: local, localIsEmpty: empty, deviceID: me)
    }

    func test_nothingAnywhere_doesNothing() {
        XCTAssertEqual(decide(nil, local: nil, empty: true), .none)
    }

    func test_onlyLocalText_isPushed() {
        XCTAssertEqual(decide(nil, local: nil), .pushLocal)
        XCTAssertEqual(decide(nil, local: t0), .pushLocal)
    }

    func test_newerRemote_wins() {
        XCTAssertEqual(decide(payload(from: other, at: t0.addingTimeInterval(5)), local: t0), .applyRemote)
    }

    func test_newerLocal_isPushed() {
        XCTAssertEqual(decide(payload(from: other, at: t0), local: t0.addingTimeInterval(5)), .pushLocal)
    }

    func test_sameTime_doesNothing() {
        XCTAssertEqual(decide(payload(from: other, at: t0), local: t0), .none)
    }

    /// 업데이트 전부터 이 기기에 있던 글(시각 없음)보다, 업데이트 뒤 다른 기기에서 고친 글이 이긴다.
    func test_unstampedLocal_takesRemote() {
        XCTAssertEqual(decide(payload(from: other, at: t0), local: nil), .applyRemote)
        XCTAssertEqual(decide(payload(from: other, at: t0), local: nil, empty: true), .applyRemote)
    }

    func test_ownEcho_isIgnored_unlessEditedSince() {
        XCTAssertEqual(decide(payload(from: me, at: t0), local: t0), .none)
        XCTAssertEqual(decide(payload(from: me, at: t0), local: t0.addingTimeInterval(3)), .pushLocal)
    }

    func test_payloadRoundTripsSectionNumbers() throws {
        let text = SectionTextSync.Text(names: [0: "도입", 2: "마무리"], scripts: [1: "본론 대본"])
        let payload = SectionTextSync.Payload(text: text, updatedAt: t0, sourceDeviceID: me)
        let decoded = try JSONDecoder().decode(SectionTextSync.Payload.self, from: JSONEncoder().encode(payload))
        XCTAssertEqual(decoded.text, text)
    }

    func test_whitespaceOnlyCountsAsEmpty() {
        XCTAssertTrue(SectionTextSync.Text(names: [0: "  "], scripts: [1: "\n"]).isEmpty)
        XCTAssertFalse(SectionTextSync.Text(names: [:], scripts: [1: "글"]).isEmpty)
    }

    func test_macZoomSteps_areClamped() {
        XCTAssertEqual(MacTextSize.clamped(-3), 0)
        XCTAssertEqual(MacTextSize.clamped(99), MacTextSize.steps.count - 1)
        XCTAssertEqual(MacTextSize.scale(forStep: MacTextSize.defaultStep), 1.2)
    }
}
