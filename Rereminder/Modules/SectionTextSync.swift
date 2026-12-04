//
//  SectionTextSync.swift
//  Rereminder
//
//  구간 이름·대본을 **내 다른 기기와 맞춘다** — 맥에서 쓴 대본을 아이폰에서 읽고, 아이폰에서 고친 것을 맥에서 이어 쓴다.
//
//  왜: 대본은 기기 안(`rereminder.sectionText.v1`)에만 있어, 맥에서 공들여 쓴 대본이 발표 때 든 아이폰에는
//  없었다(제보 2026-12-04, "스크립트를 맥에서 편집하고 아이폰과 동기화가 잘 되게").
//
//  규칙
//   • 길은 iCloud 키-값 저장소 하나다(타이머 동기화 `CloudTimerSyncManager` 와 같은 저장소, 다른 키).
//     글은 앱이 앞에 있을 때 쓰고 읽으므로 앱을 깨우는 푸시까지는 필요 없다.
//   • **더 나중에 고친 쪽이 이긴다**(`decide`). 고칠 때마다 시각을 적고, 받은 것이 더 새것일 때만 덮는다.
//     자기가 보낸 것은 무시한다.
//   • 업데이트 전부터 대본이 있던 기기는 시각이 없다 — 처음 켤 때 지금 시각을 찍어 올린다. 빈 기기는 올리지 않는다
//     (빈 것을 올리면 다른 기기의 대본을 지운다).
//   • 글자마다 보내지 않는다 — 쓰는 동안은 1.5초 쉬면 보낸다(`pushDelay`). 앱이 뒤로 가면 바로 보낸다.
//   • 킬스위치·세이프 모드·스크린샷 실행에서는 켜지 않는다(`start`, 타이머 동기화와 같은 판정).
//   • ⚠️ 키-값 저장소는 앱 전체 1MB 다. 글이 너무 길면(`maxBytes`) 보내지 않고 기기에만 남긴다.
//

import Foundation
import OSLog
import UIKit

@MainActor
final class SectionTextSync {
    static let shared = SectionTextSync()

    /// 구간 번호 → 글. 이름과 대본 두 벌.
    struct Text: Equatable {
        var names: [Int: String]
        var scripts: [Int: String]

        var isEmpty: Bool {
            (Array(names.values) + Array(scripts.values))
                .allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
    }

    /// 저장소에 실리는 한 벌.
    struct Payload: Codable, Equatable {
        var names: [String: String]
        var scripts: [String: String]
        var updatedAt: Date
        var sourceDeviceID: String

        init(text: Text, updatedAt: Date, sourceDeviceID: String) {
            names = Dictionary(uniqueKeysWithValues: text.names.map { (String($0.key), $0.value) })
            scripts = Dictionary(uniqueKeysWithValues: text.scripts.map { (String($0.key), $0.value) })
            self.updatedAt = updatedAt
            self.sourceDeviceID = sourceDeviceID
        }

        var text: Text {
            Text(names: Dictionary(uniqueKeysWithValues: names.compactMap { k, v in Int(k).map { ($0, v) } }),
                 scripts: Dictionary(uniqueKeysWithValues: scripts.compactMap { k, v in Int(k).map { ($0, v) } }))
        }
    }

    enum Decision: Equatable {
        /// 받은 것을 이 기기에 덮는다
        case applyRemote
        /// 이 기기의 것을 올린다(받은 것이 없거나 더 오래됐다)
        case pushLocal
        /// 할 일 없음
        case none
    }

    /// 받은 것과 이 기기의 것 중 무엇을 남기나 — 순수 함수(`SectionTextSyncTests`).
    /// - Parameters:
    ///   - localUpdatedAt: 이 기기에서 마지막으로 고친 시각. 업데이트 전부터 있던 글이면 nil.
    ///   - localIsEmpty: 이 기기에 글이 하나도 없나
    nonisolated static func decide(remote: Payload?, localUpdatedAt: Date?, localIsEmpty: Bool,
                                   deviceID: String) -> Decision {
        guard let remote else {
            return localIsEmpty ? .none : .pushLocal
        }
        if remote.sourceDeviceID == deviceID {
            // 내가 올린 것 — 그 뒤로 또 고쳤으면 다시 올린다.
            if let localUpdatedAt, localUpdatedAt > remote.updatedAt { return .pushLocal }
            return .none
        }
        guard let localUpdatedAt else {
            // 시각 없는 글(업데이트 전) — 비어 있으면 받고, 있으면 다른 기기의 것이 이긴다.
            // 그 기기가 시각을 찍었다는 건 업데이트 뒤에 손을 댔다는 뜻이다.
            return .applyRemote
        }
        if remote.updatedAt > localUpdatedAt { return .applyRemote }
        if localUpdatedAt > remote.updatedAt { return .pushLocal }
        return .none
    }

    /// 받은 글을 화면에 적용한다(`TimerScreenViewModel`).
    var onRemoteText: ((Text) -> Void)?
    /// 지금 이 기기의 글을 읽는다.
    var currentText: (() -> Text)?

    nonisolated static let storeKey = "sectionText.v1"
    private static let updatedAtKey = "rereminder.sectionText.updatedAt"
    static let pushDelay: TimeInterval = 1.5
    static let maxBytes = 512 * 1024

    private let store = NSUbiquitousKeyValueStore.default
    private let deviceID = CloudTimerSyncManager.deviceIdentifier
    private let log = Logger(subsystem: "com.xa.toki", category: "sectionTextSync")
    private var isStarted = false
    private var pendingPush: DispatchWorkItem?

    private init() {}

    /// 이 기기에서 마지막으로 고친 시각.
    private var localUpdatedAt: Date? {
        get { UserDefaults.standard.object(forKey: Self.updatedAtKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: Self.updatedAtKey) }
    }

    /// 앱이 켜질 때 한 번(`RereminderApp`, 타이머 동기화와 같은 조건).
    func start() {
        guard !isStarted else { return }
        isStarted = true
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: store, queue: .main
        ) { note in
            let keys = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
            guard keys?.contains(Self.storeKey) ?? true else { return }
            Task { @MainActor in SectionTextSync.shared.reconcile() }
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in
                SectionTextSync.shared.store.synchronize()
                SectionTextSync.shared.reconcile()
            }
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in SectionTextSync.shared.flush() }
        }
        store.synchronize()
    }

    /// 이 기기에서 글을 고쳤다 — 시각을 찍고 잠시 뒤 올린다.
    func localDidChange() {
        localUpdatedAt = Date()
        guard isStarted else { return }
        pendingPush?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.push() }
        pendingPush = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.pushDelay, execute: work)
    }

    /// 기다리는 것이 있으면 지금 올린다.
    func flush() {
        guard let work = pendingPush else { return }
        work.cancel()
        pendingPush = nil
        push()
    }

    /// 저장소의 것과 이 기기의 것을 견주어 받거나 올린다. 화면이 서거나 앞으로 올 때 부른다.
    func reconcile() {
        guard isStarted, let currentText else { return }
        // 쓰는 중이면 손대지 않는다 — 곧 올라간다.
        guard pendingPush == nil else { return }
        let remote = storedPayload()
        let local = currentText()
        switch Self.decide(remote: remote, localUpdatedAt: localUpdatedAt,
                           localIsEmpty: local.isEmpty, deviceID: deviceID) {
        case .applyRemote:
            guard let remote else { return }
            localUpdatedAt = remote.updatedAt
            if remote.text != local { onRemoteText?(remote.text) }
        case .pushLocal:
            if localUpdatedAt == nil { localUpdatedAt = Date() }
            push()
        case .none:
            break
        }
    }

    // MARK: - 저장소

    private func storedPayload() -> Payload? {
        guard let data = store.data(forKey: Self.storeKey) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    private func push() {
        pendingPush = nil
        guard isStarted, let text = currentText?() else { return }
        let payload = Payload(text: text, updatedAt: localUpdatedAt ?? Date(), sourceDeviceID: deviceID)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        guard data.count <= Self.maxBytes else {
            log.error("대본이 너무 길어 동기화하지 않는다: \(data.count) bytes")
            return
        }
        store.set(data, forKey: Self.storeKey)
        store.synchronize()
    }
}
