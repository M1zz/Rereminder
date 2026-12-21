//
//  TimerShareLink.swift
//  Rereminder
//
//  **타이머를 링크로 보낸다.** 받은 사람은 설치 없이 App Clip 으로 그 타이머(시간 + 알림 자리)를 바로 건다.
//
//  주소는 친구에게 소개하기와 같은 초대 페이지다(`ShareAppRow.inviteURL`). 뒤에 타이머를 붙인다:
//  `?minutes=15&seconds=900&alerts=300,60`. 읽는 쪽은 `ClipTimerViewModel.handle(invocationURL:)`.
//
//  ⚠️ `minutes` 는 이 기능 전에 나간 클립이 읽는 이름이다(분 단위, 1~120). 빼지 말 것.
//  ⚠️ 클립은 120분까지, 반복·구간 이름·대본은 모른다. 시간과 알림 자리만 간다.
//  ⚠️ 받은 사람에게 본 앱이 깔려 있으면 클립이 아니라 초대 페이지가 열린다(본 앱은 이 주소를 받지 않는다).
//

import Foundation

enum TimerShareLink {
    static let maxSeconds = 120 * 60

    /// 보낼 수 있는 타이머인가(클립이 그릴 수 있는 길이).
    static func canShare(mainSeconds: Int) -> Bool {
        (10...maxSeconds).contains(mainSeconds)
    }

    static func url(mainSeconds: Int, offsets: [Int]) -> URL? {
        guard canShare(mainSeconds: mainSeconds),
              var components = URLComponents(url: ShareAppRow.inviteURL, resolvingAgainstBaseURL: false) else { return nil }
        var items = [URLQueryItem(name: "minutes", value: String(max(1, Int((Double(mainSeconds) / 60).rounded())))),
                     URLQueryItem(name: "seconds", value: String(mainSeconds))]
        let alerts = Set(offsets.filter { $0 > 0 && $0 < mainSeconds }).sorted(by: >)
        if !alerts.isEmpty {
            items.append(URLQueryItem(name: "alerts", value: alerts.map(String.init).joined(separator: ",")))
        }
        components.queryItems = items
        return components.url
    }
}
