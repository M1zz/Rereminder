//
//  DeviceConnectionHelpView.swift
//  Rereminder
//
//  "연결 안 됨"을 눌렀을 때 나오는 **무엇을 하면 되는지** 안내.
//
//  상태만 보여주고 끝내면 사용자는 "그래서 어쩌라고"에서 막힌다. 이 화면은 세 가지를 한다:
//   ① 지금 상태를 그대로 말해 주고 ② 순서대로 할 일을 알려 주고 ③ 그 자리에서 다시 확인한다.
//
//  ⚠️ 상태 판정은 여기서 하지 않는다 — 워치는 `WatchConnectivityManager.linkStatus`,
//     맥은 `DevicePresence`가 답한다. 화면은 받은 것만 그린다.
//  ⚠️ 맥의 "연결됨"은 실시간 연결이 아니라 **최근에 그 맥에서 앱이 켜져 있었다**는 뜻이다.
//     그래서 안내 아래에 그 뜻을 반드시 적어 둔다 — 안 그러면 "켜 뒀는데 왜 안 뜨지"가 된다.
//

import SwiftUI

struct DeviceConnectionHelpView: View {
    let device: DeviceOwnership.Device

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var watchLink = WatchConnectivityManager.shared
    @State private var macStatus: DevicePresence.Status = .away(lastSeen: nil)
    @State private var didCopyLink = false

    var body: some View {
        NavigationStack {
            List {
                statusSection
                stepsSection
                linkSection
                moreSection
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear(perform: refresh)
        }
    }

    // MARK: - 지금 상태

    private var statusSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(isConnected ? Color.green : Color.secondary)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(statusText)
                        .font(.body.weight(.semibold))
                    if let detail = statusDetail {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)

            Button {
                refresh()
            } label: {
                Label("Check again", systemImage: "arrow.clockwise")
            }
        } header: {
            Text("Status")
        }
    }

    // MARK: - 할 일

    private var stepsSection: some View {
        Section {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(verbatim: "\(index + 1)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.accentColor))
                    Text(step)
                        .font(.callout)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Try this")
        } footer: {
            switch device {
            case .mac:
                Text("\"Connected\" here means Rereminder was open on that Mac within the last 10 minutes — it isn't a live link.")
            case .watch:
                // ⚠️ 워치 앱은 아이폰에서 건 타이머를 받지 않는다. 손목에 닿는 길은 iOS 알림 전달뿐이고,
                //    그건 아이폰이 잠겨 있을 때만 일어난다(타이머가 도는 동안 화면은 켜 둔다).
                Text("A timer started on your Apple Watch alerts you on your wrist. A timer started on iPhone reaches your wrist only while iPhone is locked. The screen stays on while a timer runs, so press the side button to lock it.")
            }
        }
    }

    // MARK: - 내려받는 링크

    /// 맥·워치에서 받을 App Store 링크. 한 앱이라 주소도 하나다 — 그 기기에서 열면 그 기기용으로 받는다.
    /// 맥에 보내려면 복사해서 붙이거나(범용 클립보드) AirDrop·메시지로 보낸다(제보 2026-12-21).
    private static let storeLink = URL(string: "https://apps.apple.com/app/id6752551268")

    @ViewBuilder
    private var linkSection: some View {
        if let link = Self.storeLink {
            Section {
                Button {
                    UIPasteboard.general.url = link
                    #if os(iOS)
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    #endif
                    withAnimation { didCopyLink = true }
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        withAnimation { didCopyLink = false }
                    }
                } label: {
                    Label(didCopyLink ? String(localized: "Copied") : String(localized: "Copy Link"),
                          systemImage: didCopyLink ? "checkmark" : "doc.on.doc")
                }
                ShareLink(item: link) {
                    Label("Share App", systemImage: "square.and.arrow.up")
                }
            } footer: {
                Text(verbatim: "apps.apple.com/app/id6752551268")
            }
        }
    }

    private var moreSection: some View {
        Section {
            NavigationLink {
                MultiDeviceGuideView()
            } label: {
                Label("Use on All Your Devices", systemImage: "square.stack.3d.up.fill")
            }
        }
    }

    // MARK: - 기기별 내용

    private var title: LocalizedStringKey {
        device == .watch ? "Connect your Apple Watch" : "Connect your Mac"
    }

    private var symbol: String {
        switch device {
        case .watch: return isConnected ? "applewatch.radiowaves.left.and.right" : "applewatch.slash"
        case .mac:   return isConnected ? "laptopcomputer" : "laptopcomputer.slash"
        }
    }

    private var isConnected: Bool {
        switch device {
        case .watch:
            return watchLink.linkStatus == .connected
        case .mac:
            if case .connected = macStatus { return true }
            return false
        }
    }

    private var statusText: LocalizedStringKey {
        guard device == .watch else { return isConnected ? "Connected" : "Not connected" }
        switch watchLink.linkStatus {
        case .connected:       return "Connected"
        case .appNotInstalled: return "The app isn't installed on your Apple Watch"
        case .notPaired:       return "No Apple Watch is paired with this iPhone"
        case .notReachable,
             .unavailable:     return "Not connected"
        }
    }

    /// 맥은 마지막으로 켜져 있던 때를, 워치는 연결된 기기 이름을 보조로 보여준다.
    private var statusDetail: String? {
        switch macStatus {
        case .connected(let name):
            return device == .mac && !name.isEmpty ? name : nil
        case .away(let lastSeen):
            guard device == .mac, let lastSeen else { return nil }
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .full
            return String(format: String(localized: "Last active %@"),
                          formatter.localizedString(for: lastSeen, relativeTo: Date()))
        }
    }

    /// 순서대로 하면 되는 일. **하나라도 빠지면 연결이 안 되는 것들만** 적는다.
    private var steps: [LocalizedStringKey] {
        switch device {
        case .watch:
            return [
                "Wear your Apple Watch and keep it near this iPhone.",
                "On iPhone, open the Watch app → My Watch, and install Rereminder if it isn't there.",
                "If it still doesn't connect, check that Bluetooth and Wi-Fi are on for both devices.",
            ]
        case .mac:
            return [
                "Install Rereminder on your Mac from the App Store.",
                "Sign in to the same Apple Account on both devices and turn on iCloud Drive.",
                "Open Rereminder on your Mac — the remaining time appears in the menu bar.",
            ]
        }
    }

    private func refresh() {
        watchLink.refreshLinkStatus()
        NSUbiquitousKeyValueStore.default.synchronize()
        macStatus = DevicePresence.status(of: .mac)
    }
}
