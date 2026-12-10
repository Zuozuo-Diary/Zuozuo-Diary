import XCTest
import SwiftUI
@testable import ZuozuoViews

final class AppLockTests: XCTestCase {
    @MainActor func testSceneActivationOffersUnlockWithoutApplicationNotification() async throws {
        let suite = "lock-scene-" + UUID().uuidString; let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        var attempts = 0
        let lock = AppLock(preferences: preferences, evaluation: { attempts += 1; return false })
        lock.enabled = true; lock.unlocked = true
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let probe = WindowPrivacyShield.Probe()
        let window = UIWindow(windowScene: scene); let controller = UIViewController()
        window.rootViewController = controller; controller.view.addSubview(probe); window.isHidden = false
        let coordinator = WindowPrivacyShield.Coordinator(); coordinator.lock = lock
        defer { coordinator.dismiss(); window.isHidden = true; window.rootViewController = nil }
        coordinator.render(probe: probe)
        NotificationCenter.default.post(name: UIScene.willDeactivateNotification, object: scene)
        XCTAssertFalse(window.isUserInteractionEnabled); XCTAssertFalse(lock.unlocked)
        NotificationCenter.default.post(name: UIScene.didActivateNotification, object: scene)
        for _ in 0..<50 where attempts == 0 { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertEqual(attempts, 1)
        XCTAssertFalse(window.isUserInteractionEnabled, "An unsuccessful unlock must keep records covered")
    }
    @MainActor func testBackgroundInvalidatesInFlightAuthentication() async {
        let suite = "lock-" + UUID().uuidString; let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        var completion: CheckedContinuation<Bool, Never>?
        let lock = AppLock(preferences: preferences, evaluation: { await withCheckedContinuation { completion = $0 } })
        lock.enabled = true; lock.unlocked = true
        let task = Task { await lock.authenticate() }
        for _ in 0..<100 where completion == nil { await Task.yield() }
        XCTAssertTrue(lock.authenticating)
        lock.lock(background: true); completion?.resume(returning: true)
        let success = await task.value
        XCTAssertFalse(success); XCTAssertFalse(lock.unlocked)
    }
    @MainActor func testSuccessfulUnlockHidesWindowAndRestoresInteraction() async throws {
        let suite = "lock-window-" + UUID().uuidString; let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        var completion: CheckedContinuation<Bool, Never>?
        let lock = AppLock(preferences: preferences, evaluation: { await withCheckedContinuation { completion = $0 } }); lock.enabled = true; lock.unlocked = false
        let view = PrivacyTestHost(lock: lock)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene); window.rootViewController = UIHostingController(rootView: view); window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        for _ in 0..<50 where completion == nil { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertNotNil(completion); XCTAssertFalse(window.isUserInteractionEnabled)
        completion?.resume(returning: true)
        for _ in 0..<50 where !window.isUserInteractionEnabled { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertTrue(lock.unlocked); XCTAssertTrue(window.isUserInteractionEnabled)
        let visibleShield = scene.windows.filter { $0.windowLevel > .alert && !$0.isHidden }
        XCTAssertTrue(visibleShield.isEmpty)
    }
}

private struct PrivacyTestHost: View {
    let lock: AppLock
    var body: some View {
        Color.clear.background(WindowPrivacyShield(lock: lock, enabled: lock.enabled, unlocked: lock.unlocked, authenticating: lock.authenticating))
    }
}
