//
//  FinishBell.swift
//  Rereminder
//
//  **끝에서 울리는 종.** 타이머가 도는 동안 링의 12시(남은 시간이 0 이 되는 자리)에 선다.
//
//  사람이 정하는 종이 아니다 — 끝에서 울리는 것은 당연하다. 그래도 적어 둔다(제보 2026-12-21):
//  링 위의 종이 "울리는 자리"를 뜻하는데 끝에만 종이 없으면, 끝에서는 안 울리는 것처럼 읽힌다.
//
//  누르면 **끝을 어떻게 알릴지** 고른다: 알림 한 번, 또는 끌 때까지 화면을 덮고 울리는 알람(AlarmKit).
//  설정 ▸ 알림 설정의 "끝나면 알람으로 울리기"와 같은 스위치(같은 키)다. 알람이면 종이 자명종으로 바뀐다.
//
//  ⚠️ 권한은 스위치를 켜는 순간 묻고, 거부당하면 되돌린다. 켜져 있는데 울리지 않는 것이 가장 나쁘다.
//  ⚠️ 도는 중에 바꾸면 이미 깔린 종료 알림을 다시 깔아야 한다(`onChange` → `TimerEngine.refreshFinishDelivery`).
//  ⚠️ 맥(Catalyst)·visionOS 에는 AlarmKit 이 없다. 거기서는 눌리지 않는 표시다.
//

import SwiftUI

struct FinishBell: View {
    /// 마지막 구간의 색 — 이 종이 끝내는 구간이다(다른 종과 같은 규칙).
    let color: Color
    let lineWidth: CGFloat
    /// 스위치가 바뀌어 종료 알림을 다시 깔아야 한다.
    let onChange: () -> Void

    @AppStorage(RereminderAlarmManager.enabledKey) private var usesAlarm = false
    @State private var showOption = false
    @State private var showPermissionDenied = false

    private static var canUseAlarm: Bool {
        #if targetEnvironment(macCatalyst) || os(visionOS)
        return false
        #else
        return true
        #endif
    }

    private var symbol: String { usesAlarm && Self.canUseAlarm ? "alarm.fill" : "bell.fill" }

    var body: some View {
        if Self.canUseAlarm {
            Button { showOption = true } label: { mark }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "End with a full alarm"))
                .accessibilityAddTraits(usesAlarm ? .isSelected : [])
                .popover(isPresented: $showOption) {
                    option.presentationCompactAdaptation(.popover)
                }
                .alert("Alarm permission needed", isPresented: $showPermissionDenied) {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Allow alarms for Rereminder in Settings to use the full alarm.")
                }
        } else {
            mark.accessibilityHidden(true)
        }
    }

    private var mark: some View {
        ZStack {
            Circle().fill(color)
            Image(systemName: symbol)
                .font(.system(size: lineWidth * 0.56, weight: .bold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: lineWidth * 1.15, height: lineWidth * 1.15)
        // 종은 작아도 누르는 자리는 넉넉해야 한다
        .frame(width: 44, height: 44)
        .contentShape(Circle())
    }

    private var option: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(String(localized: "End with a full alarm"), isOn: $usesAlarm)
                .font(.body.weight(.semibold))
            Label("Rings at alarm volume, through Silent Mode and Focus", systemImage: "speaker.wave.3.fill")
            Label("Keeps ringing until you press Stop", systemImage: "bell.badge.fill")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(16)
        .frame(width: 300)
        .onChange(of: usesAlarm) { _, isOn in
            guard isOn else { return onChange() }
            Task { @MainActor in
                if await RereminderAlarmManager.shared.requestAuthorization() {
                    onChange()
                } else {
                    usesAlarm = false
                    showOption = false
                    showPermissionDenied = true
                }
            }
        }
    }
}
