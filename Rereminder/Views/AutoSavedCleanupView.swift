//
//  AutoSavedCleanupView.swift
//  Rereminder
//
//  무료 기간에 앱이 **저절로** 저장한 설정을 지운다고 알리는 화면(`AutoSavedSetups`). 문턱을 넘은 무료 사용자에게 한 번.
//
//  ⚠️ 말없이 지우지 않는다 — 지울 목록을 그대로 보여 주고, 남겨 달라고 하면 남긴다(2026-12-02 결정).
//     후보에는 직접 저장한 것이 섞일 수 있다(표시가 생기기 전의 것은 날짜로 어림한다). 목록이 그 안전장치다.
//  ⚠️ 지워도 실행 기록은 남는다(`TimerConfigService.deleteKeepingHistory`). 문구가 그렇게 약속한다.
//

import SwiftUI

struct AutoSavedCleanupView: View {
    let templates: [Timer]
    let onRemove: () -> Void
    let onKeep: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "tray.full")
                    .font(.largeTitle)
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)

                Text("We'll remove setups the app saved for you")
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)

                Text("While you used Rereminder for free, the app saved your setup each time you started a timer. We'll remove these so they don't take up your free saved setups. Your history stays.")
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(templates, id: \.id) { template in
                        Label {
                            Text(verbatim: template.displayName)
                                .font(.body)
                        } icon: {
                            Image(systemName: "timer")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.dsCard))

                Text("If you keep them, they won't count toward your free saved setups.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                Button {
                    onRemove()
                    dismiss()
                } label: {
                    Text("Remove them")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    onKeep()
                    dismiss()
                } label: {
                    Text("Keep them")
                        .font(.body)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
            }
            .padding(24)
            .background(.bar)
        }
        // 고르지 않고 쓸어내려 닫으면 아무것도 지우지 않고 다음에 다시 묻는다 — 말없이 지우지 않는다.
    }
}
