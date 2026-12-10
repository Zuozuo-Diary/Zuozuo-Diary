// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest
import UserNotifications
import ZuozuoCore
@testable import ZuozuoViews

final class CaptureIsolationTests: XCTestCase {
    func testDemoArgumentAloneCannotSelectOrSeedTestStorage() {
        let mode = DiaryLaunchMode.resolve(demo: true, arguments: ["--demo-data"], environment: [:], simulator: true, debug: true)
        XCTAssertEqual(mode, .normal)
        XCTAssertFalse(mode.seedsDemo(arguments: ["--demo-data"]))
    }

    func testCaptureRequiresExplicitScriptAndSimulator() {
        let environment = ["ZUOZUO_CAPTURE_DEMO": "1", "DAY_SCRIPT": "dayscript/ios.yaml"]
        XCTAssertEqual(DiaryLaunchMode.resolve(demo: true, arguments: [], environment: environment, simulator: true, debug: false), .capture)
        XCTAssertEqual(DiaryLaunchMode.resolve(demo: true, arguments: [], environment: environment, simulator: false, debug: false), .normal)
        XCTAssertEqual(DiaryLaunchMode.resolve(demo: true, arguments: [], environment: ["ZUOZUO_CAPTURE_DEMO": "1"], simulator: true, debug: true), .normal)
        XCTAssertEqual(DiaryLaunchMode.resolve(demo: false, arguments: ["--ui-testing", "--demo-data"], environment: [:], simulator: false, debug: false), .normal)
        let testing = DiaryLaunchMode.resolve(demo: false, arguments: ["--ui-testing"], environment: [:], simulator: true, debug: false)
        XCTAssertEqual(testing, .uiTest)
        XCTAssertFalse(testing.seedsDemo(arguments: []))
        XCTAssertTrue(testing.seedsDemo(arguments: ["--demo-data"]))
    }

    @MainActor func testIsolatedStoreUsesItsOwnSelectionAndLock() async throws {
        let suite = "capture-isolation-" + UUID().uuidString
        let preferences = try XCTUnwrap(UserDefaults(suiteName: suite))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        let standardSelection = UserDefaults.standard.object(forKey: "selectedPet") as? String
        let standardLock = UserDefaults.standard.object(forKey: "appLock") as? Bool
        defer { preferences.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: root) }
        preferences.set("isolated-pet", forKey: "selectedPet")
        let store = DiaryStore(root: root, preferences: preferences, notifications: NotificationService(preferences: preferences, systemEnabled: false))
        XCTAssertEqual(store.selectedID, "isolated-pet")
        await store.load()
        var pet = Pet(); pet.id = "test-pet"; pet.name = "Test Cat"
        try await store.savePet(pet)
        XCTAssertEqual(preferences.string(forKey: "selectedPet"), "test-pet")
        XCTAssertEqual(UserDefaults.standard.object(forKey: "selectedPet") as? String, standardSelection)
        let lock = AppLock(preferences: preferences, evaluation: { true })
        await lock.setEnabled(true)
        XCTAssertTrue(preferences.bool(forKey: "appLock"))
        XCTAssertEqual(UserDefaults.standard.object(forKey: "appLock") as? Bool, standardLock)
    }

    @MainActor func testDisabledNotificationsNeverReplaceRealPendingRequests() async throws {
        let suite = "capture-notifications-" + UUID().uuidString
        let preferences = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        preferences.set(["real-occurrence"], forKey: "scheduledReminderOccurrences")
        let client = FakeNotifications()
        client.requests["diary-reminder-real"] = UNNotificationRequest(identifier: "diary-reminder-real", content: UNMutableNotificationContent(), trigger: nil)
        let service = NotificationService(client: client, preferences: preferences, systemEnabled: false)
        await service.synchronize(DiaryData())
        XCTAssertNotNil(client.requests["diary-reminder-real"])
        XCTAssertEqual(client.addCount, 0)
        XCTAssertEqual(preferences.stringArray(forKey: "scheduledReminderOccurrences"), ["real-occurrence"])
        let allowed = try await service.requestPermission()
        XCTAssertFalse(allowed)
    }
}
