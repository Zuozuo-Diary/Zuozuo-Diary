import SwiftUI
import LocalAuthentication

// Diagnostic-only app: one ordinary scene, no Day host or privacy overlay.
// It uses the production policy without warming up the authentication service.
@MainActor final class AuthenticationProbe: ObservableObject {
    @Published var status = "ready"
    private var context: LAContext?
    @Published private(set) var attempt = 0

    func record(_ event: String, details: [String: Any] = [:]) {
        var entry = details
        entry["event"] = event
        entry["time"] = Date().timeIntervalSince1970
        entry["attempt"] = attempt
        entry["applicationState"] = UIApplication.shared.applicationState.rawValue
        entry["sceneStates"] = UIApplication.shared.connectedScenes.map { $0.activationState.rawValue }
        entry["mainThread"] = Thread.isMainThread
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("authentication.jsonl")
        do {
            let data = try JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys]) + Data([10])
            if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
            let handle = try FileHandle(forWritingTo: url)
            defer { try? handle.close() }
            try handle.seekToEnd(); try handle.write(contentsOf: data)
        } catch { print("Probe logging error: \(error)") }
    }

    func authenticate() async {
        guard status != "pending" else { return }
        attempt += 1; status = "pending"
        let context = LAContext(); self.context = context
        record("evaluatePolicy.begin", details: ["notInteractiveRawValue": LAError.Code.notInteractive.rawValue])
        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Test local authentication")
            status = success ? "success" : "rejected"
            record("evaluatePolicy.return", details: ["success": success])
        } catch {
            let error = error as NSError
            status = "error-\(error.code)"
            record("evaluatePolicy.error", details: ["domain": error.domain, "code": error.code,
                "description": error.localizedDescription, "debugDescription": error.userInfo[NSDebugDescriptionErrorKey] as? String ?? ""])
        }
    }

    func sceneChanged(_ phase: ScenePhase) {
        record("scene.\(phase)")
        if phase == .background { context?.invalidate() }
    }
}

@main struct AuthenticationProbeApp: App {
    @StateObject private var probe = AuthenticationProbe()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 24) {
                Text("LocalAuthentication diagnostic")
                Text(probe.status).accessibilityIdentifier("probe-status")
                Text(String(probe.attempt)).accessibilityIdentifier("probe-attempt")
                Button("Authenticate") { Task { await probe.authenticate() } }
                    .accessibilityIdentifier("probe-authenticate").disabled(probe.status == "pending")
            }
            .onChange(of: phase) { _, value in probe.sceneChanged(value) }
        }
    }
}
