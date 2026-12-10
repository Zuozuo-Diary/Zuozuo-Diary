// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

enum DiaryLaunchMode: Equatable {
    case normal, capture, uiTest

    static func resolve(demo: Bool, arguments: [String], environment: [String: String], simulator: Bool, debug: Bool) -> Self {
        if simulator && demo && environment["ZUOZUO_CAPTURE_DEMO"] == "1" && !(environment["DAY_SCRIPT"] ?? "").isEmpty { return .capture }
        if (simulator || debug) && arguments.contains("--ui-testing") { return .uiTest }
        return .normal
    }

    func seedsDemo(arguments: [String]) -> Bool {
        self == .capture || (self == .uiTest && arguments.contains("--demo-data"))
    }
}

@MainActor enum CaptureSession {
    static var loaded = false
    static var page: Int32 = -1
    static let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("zuozuo-capture-" + UUID().uuidString, isDirectory: true)
    static let preferences = isolatedPreferences(suffix: UUID().uuidString, reset: true)
    static let uiPreferences = isolatedPreferences(suffix: "ui-tests", reset: ProcessInfo.processInfo.arguments.contains("--reset-ui-data"))

    private static func isolatedPreferences(suffix: String, reset: Bool) -> UserDefaults {
        let suite = (Bundle.main.bundleIdentifier ?? "zuozuo") + ".isolated." + suffix
        guard let preferences = UserDefaults(suiteName: suite) else { preconditionFailure("Unable to create isolated test preferences") }
        if reset { preferences.removePersistentDomain(forName: suite) }
        return preferences
    }

    static func mode(demo: Bool) -> DiaryLaunchMode {
        #if targetEnvironment(simulator)
        let simulator = true
        #else
        let simulator = false
        #endif
        #if DEBUG
        let debug = true
        #else
        let debug = false
        #endif
        return .resolve(demo: demo, arguments: ProcessInfo.processInfo.arguments,
                        environment: ProcessInfo.processInfo.environment, simulator: simulator, debug: debug)
    }
    static var enabled: Bool {
        #if targetEnvironment(simulator)
        let env = ProcessInfo.processInfo.environment
        return env["ZUOZUO_CAPTURE_DEMO"] == "1" && !(env["DAY_SCRIPT"] ?? "").isEmpty
        #else
        return false
        #endif
    }
    static let uiTestRoot: URL = {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("isolated-ui-tests", isDirectory: true)
        if ProcessInfo.processInfo.arguments.contains("--reset-ui-data") { try? FileManager.default.removeItem(at: root) }
        return root
    }()
}

@_cdecl("zuozuo_capture_status")
public func zuozuoCaptureStatus() -> Int32 {
    MainActor.assumeIsolated {
        CaptureSession.enabled && CaptureSession.loaded ? CaptureSession.page : -1
    }
}
