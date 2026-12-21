//
//  AngleCalculator.swift
//  Rereminder
//
//  시간 ↔ 각도 변환 유틸리티 (순수 함수)
//  TimerScreenViewModel에서 분리
//

import Foundation

enum TimeMapper {
    static let secondsPerDegree = 10.0  // 1° = 10초
    static let maxSeconds = 7200        // 120분
    static let maxAngle = Double(maxSeconds) / secondsPerDegree  // 720도 (2바퀴)
    static let tickCount = 60
    /// 한 바퀴에 담기는 시간(초) — 1° = 10초 × 360°. "60분을 넘었나"를 묻는 곳이 전부 이 값을 본다.
    static let secondsPerLap = Int(secondsPerDegree) * 360

    /// 분 단위 상한 — 수동 입력 피커처럼 "몇 분까지 고를 수 있나"를 묻는 곳은 전부 이 값을 본다.
    ///
    /// ⚠️ 여기 말고 다른 데서 60 을 따로 적어 두면, 다이얼로 110분을 맞춘 뒤 수동 입력을 열었을 때
    ///    현재 값(110)이 목록에 없어 휠이 아무 반응도 하지 않는다. 실제로 났던 버그다.
    static var maxMinutes: Int { maxSeconds / 60 }

    /// 분·초 입력을 다이얼이 받을 수 있는 범위로 자른다.
    /// 초는 0~59, 합계는 `maxSeconds` 를 넘지 않는다(넘으면 상한 시각으로 맞춘다).
    static func clampedInput(minutes: Int, seconds: Int) -> (minutes: Int, seconds: Int) {
        let safeSeconds = max(0, min(59, seconds))
        let total = min(maxSeconds, max(0, minutes) * 60 + safeSeconds)
        return (total / 60, total % 60)
    }

    /// 알림이 걸려 있을 때 설정할 수 있는 **가장 짧은 시간**(초).
    ///
    /// 알림은 "종료 N분 전"이라 전체 시간보다 짧아야만 존재할 수 있다. 그래서 전체 시간을
    /// 알림 지점보다 짧게 줄이면 그 알림이 조용히 사라진다 — 사용자는 알림을 지운 적이 없는데.
    /// 줄이는 쪽을 여기서 막고, 지우려면 알림을 먼저 끄게 한다.
    ///
    /// 가장 이른 알림(= 가장 큰 offset)보다 한 칸(10초) 더 길어야 그 알림이 살아남는다.
    static func minimumSeconds(forAlertOffsets offsets: Set<Int>) -> Int {
        guard let earliest = offsets.filter({ $0 > 0 }).max() else { return 0 }
        return min(maxSeconds, earliest + Int(secondsPerDegree))
    }

    /// 초 → "M:SS" (분에 0을 채우지 않는 짧은 표기 — 칩·배지처럼 자리가 좁은 곳)
    /// 0을 채우는 "MM:SS" 는 `formatTime(minutes:seconds:)`.
    static func mmss(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func secondsToAngle(from s: Int) -> Double {
        let clamped = max(0, min(s, maxSeconds))
        return Double(clamped) / secondsPerDegree
    }

    static func angleToSeconds(from a: Double) -> Int {
        let clamped = max(0, min(a, maxAngle))
        return Int(round(clamped)) * Int(secondsPerDegree)
    }

    // MARK: - 한 바퀴의 길이 (총 시간에 맞춰 줄어드는 다이얼)
    //
    // 원 한 바퀴가 늘 60분이면 5분·10분짜리 타이머는 12시 근처 좁은 호에 종까지 몰려 잡기 어렵다
    // (10분 + 3분·1분 전 알림 = 60° 안에 노브 셋). 그래서 총 시간이 10분 이하면 **한 바퀴가 10분**이 된다.
    // (기본값에서) 12분 → 15분 원, 45분 → 60분 원. 60분을 넘으면 예전처럼 60분 원의 두 번째 바퀴(안쪽 줄)다.
    //
    // ⚠️ 한 바퀴 길이를 받는 아래 변형들을 쓸 것. 받지 않는 위 함수들은 60분 원 고정이다(App Clip 이 쓴다).
    // ⚠️ 끄는 동안에는 바퀴 길이를 바꾸지 않는다 — 손가락 밑에서 좌표가 바뀌면 핸들이 튄다.
    //    손을 뗀 뒤에 맞춘다(`TimerScreenViewModel.dialLapSeconds`).

    /// 짧은 타이머의 한 바퀴. 총 시간이 이 아래면 원이 이 길이로 넓어진다.
    /// 기본은 15분이고 설정 ▸ 화면에서 고른다(제보 2026-12-21: 10분은 너무 낮아 12분·15분 타이머가 60분 원에 몰렸다).
    static let shortLapKey = "dial.shortLapSeconds"
    static let defaultShortLapSeconds = 900
    static let shortLapChoices = [300, 600, 900, 1200, 1800]

    static var shortLapSeconds: Int {
        let saved = UserDefaults.standard.integer(forKey: shortLapKey)
        return shortLapChoices.contains(saved) ? saved : defaultShortLapSeconds
    }

    /// 이 총 시간을 그릴 원의 한 바퀴 길이(초).
    static func lapSeconds(fitting totalSeconds: Int, shortLap: Int = shortLapSeconds) -> Int {
        totalSeconds <= shortLap ? shortLap : secondsPerLap
    }

    /// 한 바퀴가 `lapSeconds` 인 원에서 초 → 각도. 두 바퀴까지.
    static func secondsToAngle(from s: Int, lapSeconds: Int) -> Double {
        let clamped = max(0, min(s, maxSeconds(lapSeconds: lapSeconds)))
        return Double(clamped) * 360 / Double(max(1, lapSeconds))
    }

    /// 한 바퀴가 `lapSeconds` 인 원에서 각도 → 초. 어느 원에서든 **10초 단위**로 맞춘다.
    static func angleToSeconds(from a: Double, lapSeconds: Int) -> Int {
        let raw = max(0, a) * Double(max(1, lapSeconds)) / 360
        let snapped = Int((raw / secondsPerDegree).rounded()) * Int(secondsPerDegree)
        return min(snapped, maxSeconds(lapSeconds: lapSeconds))
    }

    /// 그 원에서 끌어서 닿는 가장 긴 시간 — 두 바퀴. 10분 원은 20분까지 가고, 놓으면 60분 원으로 넘어간다.
    static func maxSeconds(lapSeconds: Int) -> Int {
        min(maxSeconds, lapSeconds * 2)
    }

    /// 드래그 시 스냅 처리 (가장 가까운 정수 각도로)
    static func snappedAngle(from rawAngle: Double) -> Double {
        let totalSeconds = rawAngle * secondsPerDegree
        let snappedSeconds = (totalSeconds / secondsPerDegree).rounded() * secondsPerDegree
        return snappedSeconds / secondsPerDegree
    }

    /// 드래그 제스처에서 새 각도 계산
    static func angleDelta(from location: CGPoint, currentAngle: Double) -> Double {
        let vector = CGVector(dx: location.x, dy: location.y)
        let radians = atan2(vector.dy, vector.dx)
        var newAngle = radians * 180 / .pi
        if newAngle < 0 { newAngle = 360 + newAngle }

        var d = newAngle - fmod(currentAngle, 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }

        var next = currentAngle + d
        if next > maxAngle { next = maxAngle }
        if next < 0 { next = 0 }

        return snappedAngle(from: next)
    }

    // MARK: - 드래그 각도 추적
    //
    // `angleDelta` 는 "지금 표시 중인 각도"를 기준으로 최단 방향을 찾는다.
    // 그런데 그 각도는 범위 밖으로 못 나가게 잘린 값이라, 손가락이 범위를 크게 벗어나면
    // 최단 방향이 뒤집혀 핸들이 반대편으로 순간이동한다.
    // (예: 종을 총 시간 너머로 계속 끌면 0 으로 튐 / 흰 핸들을 0 아래로 끌면 30분으로 튐)
    //
    // 아래 두 함수는 **자르지 않은 손가락 각도만** 이어 붙인다.
    // 잘린 값이 되먹이지 않으므로 튈 일이 없고, 자르는 건 화면에 그릴 때 한 번만 하면 된다.

    /// 원 중심 기준 좌표 → 링 각도 (12시 = 0°, 시계 방향, 0~360)
    static func ringAngle(at point: CGPoint, center: CGPoint) -> Double {
        let radians = atan2(point.y - center.y, point.x - center.x)
        let angle = radians * 180 / .pi + 90
        let wrapped = angle.truncatingRemainder(dividingBy: 360)
        return wrapped < 0 ? wrapped + 360 : wrapped
    }

    /// 0~360 각도를 직전 각도에 이어 붙인다 (359° → 1° 를 -358° 가 아니라 +2° 로 읽는다).
    /// 반환값은 자르지도 스냅하지도 않은 연속 각도라 두 바퀴째까지 그대로 이어진다.
    static func unwrappedAngle(_ angle: Double, continuing previous: Double) -> Double {
        let remainder = previous.truncatingRemainder(dividingBy: 360)
        let previousInCircle = remainder < 0 ? remainder + 360 : remainder

        var delta = angle - previousInCircle
        if delta > 180 { delta -= 360 }
        if delta < -180 { delta += 360 }

        return previous + delta
    }

    /// 초 → "MM:SS" 포맷
    static func formatTime(minutes: Int, seconds: Int) -> String {
        String(format: "%02d:%02d", minutes, seconds)
    }

    /// TimeInterval → "MM:SS" (오버타임 시 +MM:SS)
    static func formatRemaining(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded())
        if total < 0 {
            let absTotal = abs(total)
            return String(format: "+%02d:%02d", absTotal / 60, absTotal % 60)
        } else {
            return String(format: "%02d:%02d", total / 60, total % 60)
        }
    }

    /// 초 → "20:00", 한 시간이 넘으면 "1:05:00".
    ///
    /// `mmss` 는 분에 0을 채우지 않는 짧은 표기라 3600초를 넘으면 "65:00" 이 된다.
    /// 구간 막대·구간 리스트처럼 **한 시간이 넘는 구간이 실제로 나올 수 있는 곳**은 이걸 쓴다.
    static func clockText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, secs)
            : String(format: "%d:%02d", minutes, secs)
    }

    /// 초 → "25분" / "25 min" / "25分" / "1시간 30분" — **사람이 읽는 길이**, 기기 언어를 따른다.
    ///
    /// ⚠️ "\(m)min"·"\(m)m" 처럼 단위를 문자열로 붙이지 말 것 — 한국어 앱에서도 "min" 이 그대로
    /// 나갔다. 시스템 포맷터가 언어별 단위·띄어쓰기·어순까지 맞춰 준다.
    /// - Parameter narrow: 좁은 자리(기록 목록 등)용. 영어에서 "1h 30m", 한국어는 그대로 "1시간 30분"
    static func durationText(_ seconds: Int, narrow: Bool = false) -> String {
        let style = Duration.UnitsFormatStyle(
            allowedUnits: [.hours, .minutes, .seconds],
            width: narrow ? .narrow : .abbreviated
        )
        return Duration.seconds(max(0, seconds)).formatted(style)
    }
}
