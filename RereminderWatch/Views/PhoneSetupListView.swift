//
//  PhoneSetupListView.swift
//  RereminderWatch
//
//  아이폰에서 맞춘 설정 목록(`PhoneSetups`). 고르면 알림 화면이 그 값으로 채워진 채 열리고,
//  거기서 종을 더하거나 빼고 시작한다. 맨 위는 아이폰 다이얼에 지금 맞춰 둔 설정이다.
//

import SwiftUI

struct PhoneSetupListView: View {
    let setups: [PhoneSetup]
    @Binding var path: [NavigationTarget]

    var body: some View {
        List(setups) { setup in
            Button {
                if let rounds = setup.rounds, rounds > 1 {
                    // 반복은 아이폰에서 맞춘 그대로 건다 — 알림 화면에서 고칠 수 없는 값이다
                    path.append(.timerViewRounds(mainDuration: setup.mainSeconds,
                                                 prealertOffsets: setup.offsets, rounds: rounds))
                } else if !Self.fitsAlertScreen(setup) {
                    // 알림 화면에 고를 칸이 하나도 없는 짧은 설정(2분 미만)은 반복처럼 그대로 건다.
                    // 예전에는 화면이 열리고 모든 칸과 시작 버튼이 막혀 있어 걸 방법이 없었다.
                    // 칸이 있으면 알림이 없더라도 화면을 연다 — 손목에서 알림을 더할 자리를 빼앗지 않는다.
                    path.append(.timerViewMultiple(mainDuration: setup.mainSeconds, prealertOffsets: setup.offsets))
                } else {
                    path.append(.phoneSetup(setup))
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    if let name = name(setup) {
                        Text(name)
                            .font(.headline)
                            .lineLimit(2)
                        Text(detail(setup))
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    } else {
                        // 이름이 없으면 시간이 곧 이름이다 — 같은 시간을 두 줄에 적지 않는다.
                        Text(detail(setup))
                            .font(.headline)
                            .monospacedDigit()
                    }
                }
                .padding(.vertical, DSSpacing.xs)
            }
        }
        .navigationTitle(Text("From iPhone"))
    }

    /// 알림 화면에 고를 수 있는 칸이 있는가 — 칸은 1분 단위이고 끝나기 1분 전까지다(`SetNotiViewModel.maxSelectableSeconds`).
    static func fitsAlertScreen(_ setup: PhoneSetup) -> Bool {
        max(0, setup.mainSeconds - 60) / 60 >= 1
    }

    /// 첫 줄에 적을 이름. 이름 없이 저장한 설정이면 nil.
    private func name(_ setup: PhoneSetup) -> String? {
        if setup.isCurrentDial { return String(localized: "iPhone dial") }
        return setup.name.isEmpty ? nil : setup.name
    }

    private func detail(_ setup: PhoneSetup) -> String {
        var clock = TimeModel.clock(setup.mainSeconds)
        if let rounds = setup.rounds, rounds > 1 { clock += " × \(rounds)" }
        guard !setup.offsets.isEmpty else { return clock }
        return "\(clock) \(String(localized: "· \(setup.offsets.count) alerts"))"
    }
}

private extension TimeModel {
    /// 25:00, 1:30:00
    static func clock(_ seconds: Int) -> String {
        let t = TimeModel.fromSecond(seconds)
        if t.hour > 0 { return String(format: "%d:%02d:%02d", t.hour, t.minute, t.second) }
        return String(format: "%d:%02d", t.minute, t.second)
    }
}
