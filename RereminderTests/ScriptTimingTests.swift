//
//  ScriptTimingTests.swift
//  RereminderTests
//

import XCTest
@testable import Rereminder

final class ScriptTimingTests: XCTestCase {
    func test_korean280CharactersIsAboutAMinute() {
        let text = String(repeating: "가나다라마바사아자차", count: 28)   // 280자
        XCTAssertEqual(ScriptTiming.seconds(for: text, pace: .normal), 60)
    }

    func test_spacesAndPunctuationAreNotCounted() {
        XCTAssertEqual(ScriptTiming.spokenCharacters("안녕, 하세요."), 5)
    }

    func test_numbersAndAcronymsReadLongerThanTheyLook() {
        // "2026" 은 4자지만 이천이십육, "API" 는 에이피아이
        XCTAssertGreaterThan(ScriptTiming.spokenCharacters("2026"), 4)
        XCTAssertGreaterThan(ScriptTiming.spokenCharacters("API"), 3)
    }

    func test_englishCountsWords() {
        let text = Array(repeating: "word", count: 140).joined(separator: " ")
        XCTAssertEqual(ScriptTiming.unit(for: text), .words(perMinute: 140))
        XCTAssertEqual(ScriptTiming.seconds(for: text, pace: .normal), 60)
    }

    func test_koreanWithAFewEnglishWordsStillCountsCharacters() {
        XCTAssertEqual(ScriptTiming.unit(for: "오늘은 API 설계를 이야기합니다"), .characters(perMinute: 280))
    }

    func test_slideBreaksAddAPause() {
        let one = "첫 장입니다"
        let two = "첫 장입니다\n\n둘째 장"
        XCTAssertEqual(ScriptTiming.slideCount(two), 2)
        XCTAssertGreaterThan(ScriptTiming.seconds(for: two), ScriptTiming.seconds(for: one) + 1)
    }

    func test_fasterPaceIsShorter() {
        let text = String(repeating: "가", count: 560)
        XCTAssertLessThan(ScriptTiming.seconds(for: text, pace: .fast), ScriptTiming.seconds(for: text, pace: .slow))
    }

    func test_fittedLengthRoundsUpToFiveSecondsAndNeverBelowTen() {
        XCTAssertNil(ScriptTiming.fittedLength(for: "   "))
        XCTAssertEqual(ScriptTiming.fittedLength(for: "가", pace: .normal), 10)
        let text = String(repeating: "가", count: 300)   // 64.3초 → 65
        XCTAssertEqual(ScriptTiming.fittedLength(for: text, pace: .normal), 65)
    }
}

final class ScheduledStartTests: XCTestCase {
    func test_phaseFollowsStartAndEnd() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let s = ScheduledStart(startAt: start, mainSeconds: 600, offsets: [60], rounds: 1)
        XCTAssertEqual(s.phase(now: start.addingTimeInterval(-1)), .upcoming)
        XCTAssertEqual(s.phase(now: start.addingTimeInterval(300)), .running)
        XCTAssertEqual(s.phase(now: start.addingTimeInterval(600)), .over)
    }

    func test_roundsLengthenTheWindow() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let s = ScheduledStart(startAt: start, mainSeconds: 60, offsets: [], rounds: 3)
        XCTAssertEqual(s.phase(now: start.addingTimeInterval(150)), .running)
    }

    func test_suggestedIsOnAFiveMinuteMarkAboutAnHourAhead() {
        let now = Date()
        let suggested = ScheduledStart.suggested(now: now)
        let minute = Calendar.current.component(.minute, from: suggested)
        XCTAssertEqual(minute % 5, 0)
        XCTAssertGreaterThan(suggested, now.addingTimeInterval(55 * 60))
    }
}
