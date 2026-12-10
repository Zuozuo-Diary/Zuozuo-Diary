import XCTest
import UserNotifications
import ZuozuoCore
@testable import ZuozuoViews

@MainActor final class FakeNotifications: NotificationClient {
    var requests: [String: UNNotificationRequest] = [:]
    var addCount = 0
    var pauseNextAdd: CheckedContinuation<Void, Never>?
    var shouldPause = false
    func pending() async -> [UNNotificationRequest] { Array(requests.values) }
    func authorized() async -> Bool { true }
    func remove(_ identifiers: [String]) { for id in identifiers { requests.removeValue(forKey: id) } }
    func add(_ request: UNNotificationRequest) async throws {
        if shouldPause { shouldPause = false; await withCheckedContinuation { pauseNextAdd = $0 } }
        addCount += 1; requests[request.identifier] = request
    }
}

final class NotificationTests: XCTestCase {
    @MainActor func data() -> DiaryData {
        var data = DiaryData(); var pet = Pet(); pet.id = "pet"; pet.name = "测试猫"; data.pets = [pet]
        var reminder = Reminder(); reminder.petId = "pet"; reminder.id = "reminder"; reminder.title = "测试事项"; reminder.due = DiaryDate.time(Date().addingTimeInterval(-3600)); data.reminders = [reminder]
        return data
    }
    @MainActor func testOverdueOccurrenceAndTestNotificationArePreserved() async {
        let suite = "notifications-" + UUID().uuidString; let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        let fake = FakeNotifications(); let service = NotificationService(client: fake, preferences: preferences)
        let content = UNMutableNotificationContent(); fake.requests["diary-test"] = UNNotificationRequest(identifier: "diary-test", content: content, trigger: nil)
        let snapshot = data(); await service.synchronize(snapshot); XCTAssertEqual(fake.addCount, 1)
        await service.synchronize(snapshot); XCTAssertEqual(fake.addCount, 1)
        for id in fake.requests.keys.filter({ $0.hasPrefix("diary-reminder-") }) { fake.requests.removeValue(forKey: id) }
        await service.synchronize(snapshot); XCTAssertEqual(fake.addCount, 1)
        XCTAssertNotNil(fake.requests["diary-test"])
        service.resetHistory(); await service.synchronize(snapshot); XCTAssertEqual(fake.addCount, 2)
    }
    @MainActor func testNewerSnapshotWinsWhenOldAddFinishesLate() async {
        let suite = "notifications-" + UUID().uuidString; let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        let fake = FakeNotifications(); fake.shouldPause = true
        let service = NotificationService(client: fake, preferences: preferences)
        let snapshot = data()
        let first = Task { await service.synchronize(snapshot) }
        for _ in 0..<100 where fake.pauseNextAdd == nil { await Task.yield() }
        XCTAssertNotNil(fake.pauseNextAdd)
        var newer = snapshot; newer.reminders = []
        await service.synchronize(newer)
        fake.pauseNextAdd?.resume(); fake.pauseNextAdd = nil
        await first.value
        XCTAssertTrue(fake.requests.isEmpty)
    }
}
