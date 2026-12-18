import Foundation
import SwiftData

/// 앱 그룹 시절의 템플릿 · 기록을 한 번 되찾는다.
///
/// 위젯 전 판을 쓰던 사람은 앱 폴더에 `default.store` 가 이미 있어서, `StoreLocation` 이 앱 그룹의 파일을
/// 복사하지 않고 앱 폴더 것을 열었다. 앱 그룹 시절에 쌓은 기록은 그룹 파일에만 남아 안 보였다.
/// 그 파일을 읽어 지금 저장소에 **없는 id 만** 더한다 — iCloud 로 이미 메워진 사람에게는 아무것도 더하지 않는다.
///
/// 그룹 파일은 건드리지 않는다. 임시 폴더에 복사해 그 사본을 연다(옛 스키마면 사본만 고쳐진다).
/// 복사 · 저장이 실패하면 열쇠를 남기지 않아 다음 실행에서 다시 한다. 사본을 열 수 없으면(못 읽는 스키마) 그만둔다.
enum StoreRecovery {
    static let doneKey = "recoveredAppGroupStore.v1"

    /// 되찾아 더한 행 수. 할 일이 없었거나 이미 했으면 0.
    @discardableResult
    static func run(into container: ModelContainer, opened: URL, group: URL?,
                    defaults: UserDefaults = .standard, fileManager fm: FileManager = .default) -> Int {
        guard !defaults.bool(forKey: doneKey) else { return 0 }
        guard let group, fm.fileExists(atPath: group.path) else {
            defaults.set(true, forKey: doneKey)   // 그룹 파일이 없다 — 되찾을 것이 없다
            return 0
        }
        // 이번 실행이 그룹 파일을 바로 열었다(옮기기가 실패) — 기록은 보인다. 옮긴 뒤에 다시 본다.
        guard group.standardizedFileURL != opened.standardizedFileURL else { return 0 }

        let scratch = fm.temporaryDirectory.appending(path: "StoreRecovery-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: scratch) }
        let copy: URL
        do {
            copy = try copyStore(group, to: scratch, fileManager: fm)
        } catch {
            RereminderApp.log.error("앱 그룹 기록을 복사하지 못해 다음에 다시 봅니다: \(String(describing: error), privacy: .public)")
            return 0
        }

        let source: ModelContainer
        do {
            source = try ModelContainer(
                for: container.schema,
                configurations: ModelConfiguration(schema: container.schema, url: copy, cloudKitDatabase: .none)
            )
        } catch {
            RereminderApp.log.error("앱 그룹 기록을 열 수 없어 되찾기를 그만둡니다: \(String(describing: error), privacy: .public)")
            defaults.set(true, forKey: doneKey)
            return 0
        }

        do {
            let added = try merge(from: ModelContext(source), into: ModelContext(container))
            defaults.set(true, forKey: doneKey)
            if added > 0 { RereminderApp.log.notice("앱 그룹 시절 기록 \(added)개를 되찾았다") }
            return added
        } catch {
            RereminderApp.log.error("앱 그룹 기록을 옮기지 못해 다음에 다시 봅니다: \(String(describing: error), privacy: .public)")
            return 0
        }
    }

    /// 지금 저장소에 없는 id 의 템플릿 · 기록만 더한다. 기록은 같은 id 의 템플릿에 다시 잇는다.
    static func merge(from source: ModelContext, into target: ModelContext) throws -> Int {
        var timers = Dictionary(try target.fetch(FetchDescriptor<Timer>()).map { ($0.id, $0) },
                                uniquingKeysWith: { first, _ in first })
        let recordIDs = Set(try target.fetch(FetchDescriptor<TimerRecord>()).map(\.id))
        var added = 0

        for old in try source.fetch(FetchDescriptor<Timer>()) where timers[old.id] == nil {
            let timer = Timer(id: old.id, name: old.name, mainSeconds: old.mainSeconds,
                              prealertOffsetsSec: old.prealertOffsetsSec, prealertMessages: old.prealertMessages,
                              finishMessage: old.finishMessage, label: old.label, colorHex: old.colorHex,
                              isFavorite: old.isFavorite, isPresentation: old.isPresentation,
                              sectionsData: old.sectionsData, rounds: old.rounds,
                              createdAt: old.createdAt, lastUsedAt: old.lastUsedAt)
            target.insert(timer)
            timers[old.id] = timer
            added += 1
        }
        for old in try source.fetch(FetchDescriptor<TimerRecord>()) where !recordIDs.contains(old.id) {
            target.insert(TimerRecord(id: old.id, date: old.date, finished: old.finished,
                                      elapsedSeconds: old.elapsedSeconds,
                                      snapshotMainSeconds: old.snapshotMainSeconds,
                                      snapshotPrealertOffsetsSec: old.snapshotPrealertOffsetsSec,
                                      isPresentation: old.isPresentation,
                                      template: old.template.flatMap { timers[$0.id] }))
            added += 1
        }
        if target.hasChanges { try target.save() }
        return added
    }

    /// 저장 파일과 곁 파일(-wal · -shm · 외부 저장 폴더)을 `folder` 에 복사하고 사본의 주소를 돌려준다.
    private static func copyStore(_ store: URL, to folder: URL, fileManager fm: FileManager) throws -> URL {
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let dir = store.deletingLastPathComponent()
        let name = store.lastPathComponent
        let base = store.deletingPathExtension().lastPathComponent
        for item in [name, name + "-wal", name + "-shm", ".\(base)_SUPPORT", ".\(name)_SUPPORT"]
        where fm.fileExists(atPath: dir.appending(path: item).path) {
            try fm.copyItem(at: dir.appending(path: item), to: folder.appending(path: item))
        }
        return folder.appending(path: name)
    }
}
