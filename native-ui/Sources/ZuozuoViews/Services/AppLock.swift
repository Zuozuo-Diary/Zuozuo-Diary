import LocalAuthentication
import Observation
import Foundation

@Observable @MainActor
final class AppLock {
    var enabled: Bool
    var unlocked: Bool
    var authenticating = false
    var message = ""
    private(set) var authenticationError: NSError?
    private let preferences: UserDefaults
    private let evaluation: (() async throws -> Bool)?
    private var generation = 0
    private var context: LAContext?
    init(preferences: UserDefaults = .standard, evaluation: (() async throws -> Bool)? = nil) {
        self.preferences = preferences; self.evaluation = evaluation
        let saved = preferences.bool(forKey: "appLock")
        enabled = saved; unlocked = !saved
    }
    func authenticate() async -> Bool {
        guard !authenticating else { return false }
        message = ""; authenticationError = nil
        authenticating = true; defer { authenticating = false }
        let ticket = generation
        do {
            let success: Bool
            if let evaluation { success = try await evaluation() }
            else {
                let context = LAContext(); self.context = context
                success = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "解锁你的宠物照护记录")
            }
            guard ticket == generation else { return false }
            unlocked = success; message = ""; return success
        } catch {
            if ticket == generation {
                authenticationError = error as NSError
                message = error.localizedDescription
            }
            return false
        }
    }
    func setEnabled(_ value: Bool) async {
        if await authenticate() { enabled = value; preferences.set(value, forKey: "appLock"); unlocked = true }
    }
    func lock(background: Bool = false) {
        guard enabled && (background || !authenticating) else { return }
        unlocked = false
        if background { generation += 1; context?.invalidate() }
    }
}
