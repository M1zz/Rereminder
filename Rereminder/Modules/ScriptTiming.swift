//
//  ScriptTiming.swift
//  Rereminder
//
//  대본을 소리 내어 읽으면 몇 분이 걸리나 — **글자 수 ÷ 분당 말하는 양**.
//
//  왜: 발표자는 "이 대본이 5분 구간에 들어가나"를 리허설 전에 알고 싶다. 반대로 대본을 먼저 써 둔 사람은
//  구간 길이를 대본에 맞추고 싶다(제보 2026-12-03). 두 방향 모두 이 어림 하나를 쓴다.
//
//  기준(공백 제외 글자 · 단어)
//   • 한국어 분당 280자 · 일본어 350자 · 중국어 230자 — 차분한 발표 속도
//   • 그 밖의 언어(띄어 쓰는 언어)는 분당 140단어
//   • 소리 내면 글자보다 길어지는 것: 숫자("2026" → 이천이십육)와 CJK 글 속의 로마자 약어("API" → 에이피아이)
//   • 장표 경계(빈 줄, `ScriptSlides` 와 같은 규칙)마다 2초 — 넘기고 숨 고르는 몫
//
//  ⚠️ 어림이다. 실제 발표는 긴장으로 10~20% 빨라지는 일이 많다 — 문구에 "정확히"라고 쓰지 말 것.
//     내 속도를 고를 수 있다(`Pace`, 기기에 남는다).
//

import Foundation

enum ScriptTiming {

    /// 말하는 빠르기 — 같은 대본도 사람마다 다르다.
    enum Pace: String, CaseIterable, Identifiable {
        case slow, normal, fast
        var id: String { rawValue }

        var factor: Double {
            switch self {
            case .slow: return 0.85
            case .normal: return 1.0
            case .fast: return 1.2
            }
        }

        private static let key = "rereminder.scriptPace"

        static var current: Pace {
            get { Pace(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .normal }
            set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
        }
    }

    /// 대본을 어떻게 세나 — 글자로(한중일) 또는 단어로(띄어 쓰는 언어).
    enum Unit: Equatable {
        case characters(perMinute: Double)
        case words(perMinute: Double)
    }

    /// 장표를 넘기는 몫(초)
    static let pausePerSlide: Double = 2

    /// 읽는 데 걸리는 시간(초). 비어 있으면 0.
    static func seconds(for text: String, pace: Pace = .current) -> Int {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        let unit = unit(for: trimmed)
        let spoken: Double
        let perMinute: Double
        switch unit {
        case .characters(let rate):
            spoken = spokenCharacters(trimmed)
            perMinute = rate
        case .words(let rate):
            spoken = Double(wordCount(trimmed))
            perMinute = rate
        }
        let reading = spoken / (perMinute * pace.factor) * 60
        let pauses = Double(max(0, slideCount(trimmed) - 1)) * pausePerSlide
        // 글이 있으면 적어도 1초 — 0 은 "대본 없음"이다.
        return max(1, Int((reading + pauses).rounded()))
    }

    /// 구간 길이로 쓸 값 — 5초 단위로 올리고, 10초보다 짧게 두지 않는다.
    static func fittedLength(for text: String, pace: Pace = .current) -> Int? {
        let raw = seconds(for: text, pace: pace)
        guard raw > 0 else { return nil }
        return max(10, Int((Double(raw) / 5).rounded(.up)) * 5)
    }

    // MARK: - 세기

    static func unit(for text: String) -> Unit {
        var hangul = 0, kana = 0, han = 0, letters = 0
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0xAC00...0xD7A3, 0x1100...0x11FF, 0x3130...0x318F: hangul += 1
            case 0x3040...0x30FF: kana += 1
            case 0x4E00...0x9FFF, 0x3400...0x4DBF: han += 1
            default:
                if CharacterSet.letters.contains(scalar) { letters += 1 }
            }
        }
        let cjk = hangul + kana + han
        // 글의 절반이 넘게 한중일 글자면 글자로 센다
        guard cjk > 0, cjk * 2 >= cjk + letters else { return .words(perMinute: 140) }
        if hangul >= kana + han { return .characters(perMinute: 280) }
        if kana > 0 { return .characters(perMinute: 350) }
        return .characters(perMinute: 230)
    }

    /// 한중일 글에서 소리 낼 글자 수 — 공백·문장부호는 빼고, 숫자와 로마자 약어는 소리 나는 만큼 늘린다.
    static func spokenCharacters(_ text: String) -> Double {
        var count = 0.0
        var digitRun = 0
        func flushDigits() {
            // 한 자리는 한 음절, 자리가 늘면 "천·백·십" 이 붙는다 — 자리마다 1.3음절로 어림한다(2026 → 이천이십육 5).
            if digitRun > 0 { count += digitRun == 1 ? 1 : Double(digitRun) * 1.3 }
            digitRun = 0
        }
        for scalar in text.unicodeScalars {
            if CharacterSet.decimalDigits.contains(scalar) {
                digitRun += 1
                continue
            }
            flushDigits()
            if CharacterSet.whitespacesAndNewlines.contains(scalar)
                || CharacterSet.punctuationCharacters.contains(scalar)
                || CharacterSet.symbols.contains(scalar) {
                continue
            }
            // 한중일 글 속 로마자는 대개 약어로 읽힌다 — "API" 는 3자지만 "에이피아이" 다섯 음절이다.
            if scalar.isASCII, CharacterSet.letters.contains(scalar) {
                count += 1.7
            } else {
                count += 1
            }
        }
        flushDigits()
        return count
    }

    static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0.isNewline }
            .filter { $0.contains { $0.isLetter || $0.isNumber } }
            .count
    }

    /// 빈 줄로 나뉜 장표 수 — `ScriptSlides` 와 같은 경계.
    static func slideCount(_ text: String) -> Int {
        text.components(separatedBy: "\n")
            .split { $0.trimmingCharacters(in: .whitespaces).isEmpty }
            .count
    }
}
