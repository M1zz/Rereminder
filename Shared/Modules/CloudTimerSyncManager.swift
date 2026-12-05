//
//  CloudTimerSyncManager.swift
//  Rereminder
//
//  iCloud Key-Value Store 기반 기기 간(iPhone ↔ Mac) 타이머 상태 동기화
//
//  설계:
//  - 타이머 상태 전체를 스냅샷 1개(cloudTimerSnapshot 키)로 저장, 최신 updatedAt 승리
//  - endDate를 절대 시각으로 전송 → 동기화 지연이 있어도 남은 시간 계산은 정확
//  - sourceDeviceID로 자기 기기가 보낸 스냅샷(에코)은 무시
//  - 수신 콜백은 TimerScreenViewModel에서만 등록 (WatchConnectivityManager와 동일 패턴)
//  - KVS는 앱을 깨우지 못하므로 cold launch 시 applyStoredSnapshotIfNeeded()로 보완
//

import Foundation
#if canImport(UIKit)
import UIKit
#endif

struct CloudTimerSnapshot {
    enum State: String {
        case running, paused, idle
    }

    let state: State
    let mainSeconds: Int
    let prealertOffsets: [Int]
    let name: String
    /// running일 때 타이머 종료 절대 시각
    let endDate: Date?
    /// paused일 때 남은 시간(초)
    let remaining: TimeInterval
    let updatedAt: Date
    let sourceDeviceName: String
}

@MainActor
final class CloudTimerSyncManager: ObservableObject {
    static let shared = CloudTimerSyncManager()

    /// 다른 기기에서 변경된 타이머 상태 수신 콜백
    var onRemoteSnapshot: ((CloudTimerSnapshot) -> Void)?

    /// 화면(`TimerScreenViewModel`)이 아직 없을 때 받은 상태 — 조용한 푸시가 앱을 뒤에서 깨운 경우다(`CloudTimerRelay`).
    /// 이때는 화면 없이 알림만 깔아 둔다. ⚠️ `lastAppliedAt` 을 올리지 않는다 — 화면이 뜨면 같은 상태를 다시 받아 그린다.
    var onSnapshotWithoutScreen: ((CloudTimerSnapshot) -> Void)?

    /// 보낸 스냅샷을 KVS 말고 한 길로 더 보낸다(`CloudTimerRelay` — CloudKit + 조용한 푸시).
    /// KVS 는 앱을 깨우지 못해, 맥에서 건 타이머를 주머니 속 아이폰이 몰랐다.
    var onPushed: (([String: Any]) -> Void)?

    private let store = NSUbiquitousKeyValueStore.default
    private static let snapshotKey = "cloudTimerSnapshot"
    nonisolated private static let deviceIDKey = "cloudSyncDeviceID"

    /// 이 기기의 동기화 식별자 — **기기 존재 표시(DevicePresence)도 같은 값을 쓴다.**
    /// (따로 만들면 같은 기기가 두 개로 보인다.)
    nonisolated static var deviceIdentifier: String {
        if let saved = UserDefaults.standard.string(forKey: deviceIDKey) { return saved }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: deviceIDKey)
        return id
    }

    /// 사람이 읽는 기기 이름 — 존재 표시에도 같은 값을 쓴다.
    static var deviceDisplayName: String { currentDeviceName }

    private let deviceID: String

    /// 마지막으로 적용한 스냅샷 시각 — 같은 스냅샷의 중복 적용 방지
    private var lastAppliedAt: Date = .distantPast

    private init() {
        deviceID = Self.deviceIdentifier

        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: store,
            queue: .main
        ) { [weak self] note in
            let changedKeys = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
            Task { @MainActor [weak self] in
                self?.handleExternalChange(changedKeys: changedKeys)
            }
        }
        store.synchronize()
    }

    // MARK: - Send

    func pushRunning(mainSeconds: Int, prealertOffsets: [Int], name: String, endDate: Date) {
        push(state: .running, mainSeconds: mainSeconds, prealertOffsets: prealertOffsets,
             name: name, endDate: endDate, remaining: 0)
    }

    func pushPaused(mainSeconds: Int, prealertOffsets: [Int], name: String, remaining: TimeInterval) {
        push(state: .paused, mainSeconds: mainSeconds, prealertOffsets: prealertOffsets,
             name: name, endDate: nil, remaining: remaining)
    }

    func pushIdle() {
        push(state: .idle, mainSeconds: 0, prealertOffsets: [], name: "", endDate: nil, remaining: 0)
    }

    private func push(state: CloudTimerSnapshot.State, mainSeconds: Int, prealertOffsets: [Int],
                      name: String, endDate: Date?, remaining: TimeInterval) {
        #if DEBUG
        // 스크린샷 장면(`ScreenshotScene`)은 맥에서 진짜 앱과 같은 자리로 돈다 — 그 타이머를 남에게 알리지 않는다.
        if UserDefaults.standard.string(forKey: "screenshotScene") != nil { return }
        #endif
        var dict: [String: Any] = [
            "state": state.rawValue,
            "mainSeconds": mainSeconds,
            "prealertOffsets": prealertOffsets,
            "name": name,
            "remaining": remaining,
            "updatedAt": Date().timeIntervalSince1970,
            "sourceDeviceID": deviceID,
            "sourceDeviceName": Self.currentDeviceName,
            // 어느 종류의 기기가 보냈는지 — "맥이 연결돼 있나"를 이 값으로 판단한다
            // (DevicePresence). 없으면 그 기기는 종류를 모르는 채로 무시된다.
            "sourcePlatform": Self.currentPlatform,
        ]
        if let endDate {
            dict["endDate"] = endDate.timeIntervalSince1970
        }
        store.set(dict, forKey: Self.snapshotKey)
        store.synchronize()
        onPushed?(dict)
    }

    // MARK: - Receive

    private func handleExternalChange(changedKeys: [String]?) {
        if let changedKeys, !changedKeys.contains(Self.snapshotKey) { return }
        applyStoredSnapshotIfNeeded()
    }

    /// 현재 KVS에 저장된 최신 스냅샷을 읽어 콜백으로 전달
    /// cold launch 시(로컬 복원 이후)에도 호출해서 다른 기기의 마지막 상태를 반영한다
    func applyStoredSnapshotIfNeeded() {
        guard let dict = store.dictionary(forKey: Self.snapshotKey) else { return }
        apply(dict)
    }

    /// 다른 기기가 보낸 스냅샷 하나를 적용한다 — KVS 와 CloudKit 두 길이 같은 판정(자기 것 무시·더 새 것만)을 거친다.
    func apply(_ dict: [String: Any]) {
        guard let stateRaw = dict["state"] as? String,
              let state = CloudTimerSnapshot.State(rawValue: stateRaw),
              let updatedAtEpoch = dict["updatedAt"] as? Double else { return }

        guard (dict["sourceDeviceID"] as? String) != deviceID else { return }

        let updatedAt = Date(timeIntervalSince1970: updatedAtEpoch)
        guard updatedAt > lastAppliedAt else { return }

        // 다른 기기가 적은 값을 그대로 믿지 않는다 — 무한대·NaN 이 시간 계산과 `Int()` 에 들어가면 앱이 죽는다.
        let mainSeconds = dict["mainSeconds"] as? Int ?? 0
        let endEpoch = dict["endDate"] as? Double
        let remaining = dict["remaining"] as? Double ?? 0
        guard updatedAtEpoch.isFinite,
              (0...Int(TimerSyncData.maxDuration)).contains(mainSeconds),
              remaining.isFinite, abs(remaining) <= TimerSyncData.maxDuration,
              endEpoch?.isFinite ?? true else { return }

        let snapshot = CloudTimerSnapshot(
            state: state,
            mainSeconds: mainSeconds,
            prealertOffsets: dict["prealertOffsets"] as? [Int] ?? [],
            name: dict["name"] as? String ?? "",
            endDate: endEpoch.map(Date.init(timeIntervalSince1970:)),
            remaining: remaining,
            updatedAt: updatedAt,
            sourceDeviceName: dict["sourceDeviceName"] as? String ?? ""
        )
        if let onRemoteSnapshot {
            lastAppliedAt = updatedAt
            onRemoteSnapshot(snapshot)
        } else {
            onSnapshotWithoutScreen?(snapshot)
        }
    }

    /// 기기 종류 — `DevicePresence.Platform` 과 같은 문자열을 쓴다(따로 정의하면 갈라진다).
    nonisolated static var currentPlatform: String {
        #if targetEnvironment(macCatalyst)
        return "mac"
        #elseif os(iOS)
        return "phone"
        #else
        return "other"
        #endif
    }

    private static var currentDeviceName: String {
        #if canImport(UIKit)
        return UIDevice.current.name
        #else
        return ProcessInfo.processInfo.hostName
        #endif
    }
}
