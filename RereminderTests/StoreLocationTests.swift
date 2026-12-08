import XCTest
@testable import Rereminder

/// 저장 파일을 앱 그룹 밖으로 옮기는 일(0xdead10cc) — 한 번만, 아무것도 잃지 않고.
final class StoreLocationTests: XCTestCase {
    private var root: URL!
    private var defaults: UserDefaults!
    private let suite = "StoreLocationTests"

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "StoreLocationTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
        defaults.removePersistentDomain(forName: suite)
    }

    func test_copiesOldStoreWithSidecarsAndKeepsOriginal() throws {
        let old = root.appending(path: "group/default.store")
        let new = root.appending(path: "app/default.store")
        try FileManager.default.createDirectory(at: old.deletingLastPathComponent(), withIntermediateDirectories: true)
        for name in ["default.store", "default.store-wal", "default.store-shm"] {
            try Data(name.utf8).write(to: old.deletingLastPathComponent().appending(path: name))
        }

        let opened = StoreLocation.resolve(old: old, new: new, defaults: defaults)

        XCTAssertEqual(opened, new)
        for name in ["default.store", "default.store-wal", "default.store-shm"] {
            let copied = new.deletingLastPathComponent().appending(path: name)
            XCTAssertEqual(try Data(contentsOf: copied), Data(name.utf8))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: old.path), "옛 파일은 백업으로 남는다")
        XCTAssertTrue(defaults.bool(forKey: StoreLocation.movedKey))
    }

    func test_newInstallOpensNewPlace() {
        let new = root.appending(path: "app/default.store")
        let opened = StoreLocation.resolve(old: root.appending(path: "group/default.store"), new: new, defaults: defaults)
        XCTAssertEqual(opened, new)
        XCTAssertTrue(defaults.bool(forKey: StoreLocation.movedKey))
    }

    func test_doesNotOverwriteAfterMove() throws {
        let old = root.appending(path: "group/default.store")
        let new = root.appending(path: "app/default.store")
        try FileManager.default.createDirectory(at: old.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: new.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: old)
        try Data("new".utf8).write(to: new)
        defaults.set(true, forKey: StoreLocation.movedKey)

        XCTAssertEqual(StoreLocation.resolve(old: old, new: new, defaults: defaults), new)
        XCTAssertEqual(try Data(contentsOf: new), Data("new".utf8), "옮긴 뒤에 쌓인 기록을 옛 파일로 덮지 않는다")
    }
}
