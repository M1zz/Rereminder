import SwiftData
import XCTest
@testable import Rereminder

private typealias TimerTemplate = Rereminder.Timer

/// 앱 그룹 시절 기록 되찾기 — 없는 것만 더하고, 두 번 돌려도 늘지 않고, 그룹 파일은 그대로.
@MainActor
final class StoreRecoveryTests: XCTestCase {
    private var root: URL!
    private var defaults: UserDefaults!
    private let suite = "StoreRecoveryTests"
    private let schema = Schema([TimerTemplate.self, TimerRecord.self])
    private let a = UUID(), b = UUID(), c = UUID()

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "StoreRecoveryTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root.appending(path: "group"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appending(path: "app"), withIntermediateDirectories: true)
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
        defaults.removePersistentDomain(forName: suite)
    }

    private func open(_ url: URL) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
    }

    /// 템플릿 하나와 그 템플릿에 이어진 기록 하나씩(기록 id = 템플릿 id 로 둔다).
    private func makeStore(_ url: URL, ids: [UUID]) throws {
        let context = ModelContext(try open(url))
        for id in ids {
            let timer = TimerTemplate(id: id, name: id.uuidString, mainSeconds: 60, prealertOffsetsSec: [])
            context.insert(timer)
            context.insert(TimerRecord(id: id, finished: true, elapsedSeconds: 60, snapshotMainSeconds: 60,
                                       snapshotPrealertOffsetsSec: [], template: timer))
        }
        try context.save()
    }

    func test_addsOnlyMissingRowsOnceAndLeavesGroupFileAlone() throws {
        let group = root.appending(path: "group/default.store")
        let app = root.appending(path: "app/default.store")
        try makeStore(group, ids: [a, b])
        try makeStore(app, ids: [b, c])
        let groupBefore = try Data(contentsOf: group)
        let container = try open(app)

        XCTAssertEqual(StoreRecovery.run(into: container, opened: app, group: group, defaults: defaults), 2)
        XCTAssertTrue(defaults.bool(forKey: StoreRecovery.doneKey))

        // 열쇠를 지우고 다시 돌려도 더할 것이 없다
        defaults.removeObject(forKey: StoreRecovery.doneKey)
        XCTAssertEqual(StoreRecovery.run(into: container, opened: app, group: group, defaults: defaults), 0)

        let context = ModelContext(container)
        let timers = try context.fetch(FetchDescriptor<TimerTemplate>())
        let records = try context.fetch(FetchDescriptor<TimerRecord>())
        XCTAssertEqual(timers.map(\.id).sorted { $0.uuidString < $1.uuidString },
                       [a, b, c].sorted { $0.uuidString < $1.uuidString })
        XCTAssertEqual(Set(records.map(\.id)), [a, b, c])
        XCTAssertEqual(records.count, 3)
        for record in records { XCTAssertEqual(record.template?.id, record.id, "기록은 같은 id 의 템플릿에 이어진다") }
        XCTAssertEqual(try Data(contentsOf: group), groupBefore, "그룹 파일은 고치지 않는다")
    }

    func test_doesNothingAfterDone() throws {
        let group = root.appending(path: "group/default.store")
        let app = root.appending(path: "app/default.store")
        try makeStore(group, ids: [a])
        defaults.set(true, forKey: StoreRecovery.doneKey)
        XCTAssertEqual(StoreRecovery.run(into: try open(app), opened: app, group: group, defaults: defaults), 0)
    }

    func test_noGroupFileMarksDone() throws {
        let app = root.appending(path: "app/default.store")
        let group = root.appending(path: "group/default.store")
        XCTAssertEqual(StoreRecovery.run(into: try open(app), opened: app, group: group, defaults: defaults), 0)
        XCTAssertTrue(defaults.bool(forKey: StoreRecovery.doneKey))
    }

    func test_unreadableGroupFileMarksDone() throws {
        let app = root.appending(path: "app/default.store")
        let group = root.appending(path: "group/default.store")
        try Data("not a store".utf8).write(to: group)
        XCTAssertEqual(StoreRecovery.run(into: try open(app), opened: app, group: group, defaults: defaults), 0)
        XCTAssertTrue(defaults.bool(forKey: StoreRecovery.doneKey), "못 여는 파일은 다시 시도하지 않는다")
    }
}
