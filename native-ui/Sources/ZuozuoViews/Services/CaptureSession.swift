// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import Foundation

@MainActor enum CaptureSession {
    static var loaded = false
    static var page: Int32 = -1
    static let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("zuozuo-capture-" + UUID().uuidString, isDirectory: true)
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
