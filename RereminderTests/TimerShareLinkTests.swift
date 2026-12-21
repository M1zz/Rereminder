//
//  TimerShareLinkTests.swift
//  RereminderTests
//
//  타이머를 초대 링크로 보낸다. 받는 쪽(App Clip)이 읽는 이름과 값이 어긋나면 엉뚱한 타이머가 걸린다.
//

import XCTest
@testable import Rereminder

final class TimerShareLinkTests: XCTestCase {

    func test_링크에_시간과_알림_자리가_실린다() throws {
        let url = try XCTUnwrap(TimerShareLink.url(mainSeconds: 900, offsets: [60, 300]))
        XCTAssertTrue(url.absoluteString.hasPrefix(ShareAppRow.inviteURL.absoluteString))
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        XCTAssertEqual(value("seconds"), "900")
        XCTAssertEqual(value("minutes"), "15", "예전 클립은 분만 읽는다")
        XCTAssertEqual(value("alerts"), "300,60")
    }

    func test_시간_밖의_알림은_싣지_않는다() throws {
        let url = try XCTUnwrap(TimerShareLink.url(mainSeconds: 600, offsets: [0, 600, 900]))
        XCTAssertFalse(url.absoluteString.contains("alerts"))
    }

    func test_클립이_그릴_수_없는_길이는_보내지_않는다() {
        XCTAssertNil(TimerShareLink.url(mainSeconds: 0, offsets: []))
        XCTAssertNil(TimerShareLink.url(mainSeconds: 121 * 60, offsets: [60]))
        XCTAssertNotNil(TimerShareLink.url(mainSeconds: 120 * 60, offsets: [60]))
    }
}
