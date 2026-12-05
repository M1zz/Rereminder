//
//  CloudTimerRelay.swift
//  Rereminder
//
//  맥에서 건 타이머가 **주머니 속 아이폰에도** 닿게 하는 길 — CloudKit 레코드 하나 + 조용한 푸시.
//
//  왜: 기기 사이 타이머는 iCloud 키-값 저장소(`CloudTimerSyncManager`)로 맞춰 왔는데, KVS 는 앱을 깨우지 못한다.
//  그래서 맥에서 걸면 아이폰은 다음에 앱을 열 때까지 몰랐고, 그동안 아이폰 알림도(잠긴 아이폰이 넘겨주는) 워치 알림도
//  울리지 않았다(제보 2026-12-03). CloudKit 은 바뀐 레코드를 다른 기기에 **조용한 푸시**로 알려 앱을 뒤에서 깨운다.
//
//  규칙
//   • KVS 는 그대로 둔다 — 앱이 앞에 있을 때는 그쪽이 빠르다. 두 길이 같은 스냅샷(사전)을 싣고, 받는 쪽은
//     `CloudTimerSyncManager.apply` 한 곳에서 자기 것 무시·더 새 것만 적용으로 거른다.
//   • 뒤에서 깨어난 실행에는 화면이 없다 — 엔진 하나로 알림만 깐다(`onSnapshotWithoutScreen`). 엔진은 상태를
//     앱 그룹에 적으므로 나중에 앱을 열면 그 타이머가 그대로 이어진다. 화면이 서면 그 엔진의 틱은 멈춘다.
//   • ⚠️ 조용한 푸시는 시스템이 늦추거나 거를 수 있고, 사용자가 앱을 쓸어 올려 종료했으면 오지 않는다.
//     "되도록 닿게" 하는 길이지 보장이 아니다 — 문구에 "언제나"라고 쓰지 말 것.
//   • ⚠️ 레코드 타입 `ActiveTimer` 는 개발 환경에서 처음 저장할 때 생긴다. **배포 전에 CloudKit Console 에서
//     Production 으로 배포할 것**(`docs/OPERATIONS_CHECKLIST.md`). 안 하면 출시 빌드에서 저장·구독이 실패한다(조용히).
//

import CloudKit
import LeeoKit
import OSLog
import UIKit

@MainActor
final class CloudTimerRelay {
    static let shared = CloudTimerRelay()

    static let recordType = "ActiveTimer"
    private static let subscriptionID = "activeTimer-changes"
    private static let subscribedKey = "cloudTimerRelay.subscribed.v1"

    private let log = Logger(subsystem: "com.xa.toki", category: "cloudTimerRelay")
    private lazy var database = CKContainer(identifier: RereminderApp.cloudContainer).privateCloudDatabase
    /// 사용자 하나에 레코드 하나 — 지금 도는 타이머는 하나뿐이다.
    private let recordID = CKRecord.ID(recordName: "activeTimer")

    /// 화면 없이 깨어난 실행에서 알림을 깔아 둔 엔진.
    private var headlessEngine: TimerEngine?
    private var isStarted = false

    private init() {}

    /// 앱이 켜질 때 한 번. 보내는 길을 꽂고, 푸시를 받을 준비를 한다.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        let sync = CloudTimerSyncManager.shared
        sync.onPushed = { [weak self] dict in self?.save(dict) }
        sync.onSnapshotWithoutScreen = { [weak self] snapshot in self?.applyWithoutScreen(snapshot) }
        UIApplication.shared.registerForRemoteNotifications()
        Task { await ensureSubscription() }
    }

    /// 화면이 섰다 — 뒤에서 깔아 둔 엔진은 물러난다(알림·저장 상태는 그대로, 틱만 멈춘다).
    func screenDidAppear() {
        headlessEngine?.stopTickingOnly()
        headlessEngine = nil
    }

    // MARK: - Send

    private func save(_ dict: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let json = String(data: data, encoding: .utf8) else { return }
        let record = CKRecord(recordType: Self.recordType, recordID: recordID)
        record["payload"] = json as CKRecordValue
        let op = CKModifyRecordsOperation(recordsToSave: [record], recordIDsToDelete: nil)
        // 서버의 이전 것과 견주지 않고 덮는다 — 받는 쪽이 `updatedAt` 으로 더 새 것만 쓴다.
        op.savePolicy = .allKeys
        op.qualityOfService = .userInitiated
        op.modifyRecordsResultBlock = { [log] result in
            if case .failure(let error) = result {
                log.error("타이머 레코드 저장 실패: \(error.localizedDescription, privacy: .public)")
            }
            // 레코드 타입은 처음 저장할 때 생긴다 — 그 전에는 구독이 실패하므로 저장 뒤에 다시 시도한다.
            Task { @MainActor in await CloudTimerRelay.shared.ensureSubscription() }
        }
        database.add(op)
    }

    // MARK: - Receive

    /// 조용한 푸시가 왔다. 우리 구독이면 레코드를 읽어 적용한다.
    func handleRemoteNotification(subscriptionID: String?) async -> UIBackgroundFetchResult {
        guard subscriptionID == Self.subscriptionID else { return .noData }
        return await fetchAndApply() ? .newData : .noData
    }

    /// 레코드를 읽어 적용한다. 앱을 열 때도 부른다 — 푸시를 놓쳤어도 KVS 보다 먼저 닿아 있을 수 있다.
    @discardableResult
    func fetchAndApply() async -> Bool {
        // 꺼져 있으면(킬스위치·세이프 모드·스크린샷 실행) 컨테이너를 열지도 않는다 — 권한 없는 복사본은 여는 순간 죽는다.
        guard isStarted else { return false }
        do {
            let record = try await database.record(for: recordID)
            guard let json = record["payload"] as? String,
                  let data = json.data(using: .utf8),
                  let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
            CloudTimerSyncManager.shared.apply(dict)
            return true
        } catch {
            return false
        }
    }

    private func applyWithoutScreen(_ snapshot: CloudTimerSnapshot) {
        switch snapshot.state {
        case .running:
            guard let endDate = snapshot.endDate, endDate > Date() else { return }
            let engine = headlessEngine ?? TimerEngine()
            headlessEngine = engine
            engine.applyRemoteRunning(mainSeconds: snapshot.mainSeconds,
                                      prealertOffsetsSec: snapshot.prealertOffsets,
                                      name: snapshot.name,
                                      endDate: endDate)
        case .paused:
            guard snapshot.mainSeconds > 0 else { return }
            let engine = headlessEngine ?? TimerEngine()
            headlessEngine = engine
            engine.applyRemotePause(mainSeconds: snapshot.mainSeconds,
                                    prealertOffsetsSec: snapshot.prealertOffsets,
                                    name: snapshot.name,
                                    remaining: snapshot.remaining)
        case .idle:
            headlessEngine?.stopTickingOnly()
            headlessEngine = nil
            Task { await TimerEngine.stopWithoutScreen() }
        }
    }

    // MARK: - Subscription

    private func ensureSubscription() async {
        guard !UserDefaults.standard.bool(forKey: Self.subscribedKey) else { return }
        let subscription = CKQuerySubscription(recordType: Self.recordType,
                                               predicate: NSPredicate(value: true),
                                               subscriptionID: Self.subscriptionID,
                                               options: [.firesOnRecordCreation, .firesOnRecordUpdate])
        let info = CKSubscription.NotificationInfo()
        // 소리도 배너도 없이 앱만 깨운다 — 알림은 깨어난 앱이 제 시각에 맞춰 직접 깐다.
        info.shouldSendContentAvailable = true
        subscription.notificationInfo = info
        do {
            _ = try await database.save(subscription)
            UserDefaults.standard.set(true, forKey: Self.subscribedKey)
        } catch {
            log.error("타이머 구독 실패: \(error.localizedDescription, privacy: .public)")
        }
    }
}

/// 조용한 푸시를 받는 자리 — SwiftUI 앱에는 원격 알림을 받는 길이 앱 델리게이트뿐이다.
final class RereminderAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // KVS 동기화와 같은 킬스위치·세이프 모드·스크린샷 판정을 따른다(`RereminderApp.init`).
        if LeeoRemoteFlags.isEnabled(RereminderFlag.cloudSyncEnabled),
           !RereminderApp.isSafeLaunch, !RereminderApp.isScreenshotRun {
            CloudTimerRelay.shared.start()
        }
        return true
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        // 사전은 여기서 풀어 구독 이름만 넘긴다(사전은 Sendable 이 아니다).
        let subscriptionID = CKNotification(fromRemoteNotificationDictionary: userInfo)?.subscriptionID
        Task { @MainActor in
            completionHandler(await CloudTimerRelay.shared.handleRemoteNotification(subscriptionID: subscriptionID))
        }
    }
}
