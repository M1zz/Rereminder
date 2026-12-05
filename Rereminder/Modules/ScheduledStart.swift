//
//  ScheduledStart.swift
//  Rereminder
//
//  **정한 날, 정한 시각에 저절로 시작하는 타이머** — 예: 12월 10일 오후 2시에 30분 발표 타이머.
//
//  규칙
//   • 예약은 하나뿐이다. 손으로 다른 타이머를 걸면 예약은 물러난다(`TimerViewModel.start`).
//   • 알림(시작·예비·종료)은 **예약하는 순간 미리 깐다**(`TimerEngine.scheduleAhead`). 앱이 꺼져 있어도
//     제시각에 울린다. 앱은 정한 시각에 스스로 깨어날 수 없으므로, 화면의 타이머는 그 시각이 지나 앱을 열 때
//     **그 시각부터 돈 것으로** 이어받는다(`TimerScreenViewModel.adoptScheduledStartIfDue`).
//   • ⚠️ 잠금화면 Live Activity 는 앱이 앞에 있어야 세울 수 있어, 앱을 열기 전에는 뜨지 않는다.
//   • 예약은 이 기기에만 있다. 시작해서 이어받는 순간부터는 다른 기기에도 평소처럼 넘어간다.
//

import Foundation

struct ScheduledStart: Codable, Equatable {
    var startAt: Date
    var mainSeconds: Int
    var offsets: [Int]
    var rounds: Int

    /// 끝나는 시각 — 이 뒤에 앱을 열면 이어받을 것이 없다(알림은 이미 다 울렸다).
    var endAt: Date {
        startAt.addingTimeInterval(RoundSchedule.total(roundSeconds: TimeInterval(mainSeconds), rounds: max(1, rounds)))
    }

    private static let key = "rereminder.scheduledStart.v1"

    static var current: ScheduledStart? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(ScheduledStart.self, from: data)
    }

    static func save(_ value: ScheduledStart) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// 고를 수 있는 가장 이른 시각 — 지금부터 1분 뒤. 그보다 가까우면 그냥 시작하면 된다.
    static func earliest(now: Date = Date()) -> Date { now.addingTimeInterval(60) }

    /// 처음 열었을 때 고를 시각 — 다음 정각 이후 5분 단위.
    static func suggested(now: Date = Date(), calendar: Calendar = .current) -> Date {
        let inAnHour = now.addingTimeInterval(3600)
        var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: inAnHour)
        parts.minute = ((parts.minute ?? 0) / 5) * 5
        return calendar.date(from: parts) ?? inAnHour
    }

    enum Phase: Equatable {
        /// 아직 시작 전
        case upcoming
        /// 시작했고 아직 끝나지 않았다 — 이어받는다
        case running
        /// 이미 끝났다 — 치운다
        case over
    }

    func phase(now: Date = Date()) -> Phase {
        if now < startAt { return .upcoming }
        return now < endAt ? .running : .over
    }
}
