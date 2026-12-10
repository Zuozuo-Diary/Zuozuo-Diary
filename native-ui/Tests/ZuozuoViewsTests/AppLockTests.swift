import XCTest
import SwiftUI
import LocalAuthentication
@testable import ZuozuoViews

final class AppLockTests: XCTestCase {
    @MainActor func testSceneActivationKeepsRecordsCoveredUntilExplicitUnlock() async throws {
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
        await Task.yield()
        XCTAssertEqual(attempts, 0, "Scene activation must not automatically start authentication")
        let success = await lock.authenticate()
        XCTAssertFalse(success); XCTAssertEqual(attempts, 1)
        coordinator.render(probe: probe)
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
    @MainActor func testCancelledThenSuccessfulUnlockRestoresInteraction() async throws {
        try await verifyFailedThenSuccessfulUnlock(.userCancel)
    }
    @MainActor func testRejectedCredentialsThenSuccessfulUnlockRestoresInteraction() async throws {
        try await verifyFailedThenSuccessfulUnlock(.authenticationFailed)
    }
    @MainActor private func verifyFailedThenSuccessfulUnlock(_ code: LAError.Code) async throws {
        let suite = "lock-window-" + UUID().uuidString; let preferences = UserDefaults(suiteName: suite)!
        defer { preferences.removePersistentDomain(forName: suite) }
        var completion: CheckedContinuation<Bool, Never>?
        var attempts = 0
        let lock = AppLock(preferences: preferences, evaluation: {
            attempts += 1
            if attempts == 1 { throw NSError(domain: LAError.errorDomain, code: code.rawValue) }
            return await withCheckedContinuation { completion = $0 }
        }); lock.enabled = true; lock.unlocked = false
        let view = PrivacyTestHost(lock: lock)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene); window.rootViewController = UIHostingController(rootView: view); window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        for _ in 0..<50 where window.isUserInteractionEnabled { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertFalse(window.isUserInteractionEnabled)
        let cancelled = await lock.authenticate()
        XCTAssertFalse(cancelled); XCTAssertFalse(lock.unlocked); XCTAssertFalse(lock.authenticating)
        XCTAssertEqual(lock.authenticationError?.domain, LAError.errorDomain)
        XCTAssertEqual(lock.authenticationError?.code, code.rawValue)
        XCTAssertFalse(lock.message.isEmpty)
        XCTAssertFalse(window.isUserInteractionEnabled)
        let task = Task { await lock.authenticate() }
        for _ in 0..<50 where completion == nil { try await Task.sleep(nanoseconds: 50_000_000) }
        let resume = try XCTUnwrap(completion)
        XCTAssertNil(lock.authenticationError); XCTAssertTrue(lock.message.isEmpty)
        XCTAssertFalse(window.isUserInteractionEnabled)
        resume.resume(returning: true)
        let success = await task.value; XCTAssertTrue(success)
        for _ in 0..<50 where !window.isUserInteractionEnabled { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertTrue(lock.unlocked); XCTAssertTrue(window.isUserInteractionEnabled)
        XCTAssertEqual(attempts, 2)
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
