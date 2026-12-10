// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI
import UIKit
import ZuozuoCore

/// The single native diary instance mounted by Day. Normal launches use the local repository.
public struct ZuozuoDiaryView: View {
    @State private var store: DiaryStore
    @State private var lock: AppLock
    @State private var inactive = UIApplication.shared.applicationState != .active

    private let capturePage: Int
    private let captureDemo: Bool
    private let launchMode: DiaryLaunchMode

    public init(page: Int, demo: Bool) {
        capturePage = page
        let mode = CaptureSession.mode(demo: demo)
        launchMode = mode
        captureDemo = mode == .capture
        if mode == .normal {
            _store = State(initialValue: DiaryStore())
            _lock = State(initialValue: AppLock())
        } else {
            let preferences = mode == .capture ? CaptureSession.preferences : CaptureSession.uiPreferences
            let root = mode == .capture ? CaptureSession.root : CaptureSession.uiTestRoot
            _store = State(initialValue: DiaryStore(root: root, preferences: preferences,
                notifications: NotificationService(preferences: preferences, systemEnabled: false)))
            let arguments = ProcessInfo.processInfo.arguments
            if mode == .uiTest && arguments.contains("--lock-at-launch") { preferences.set(true, forKey: "appLock") }
            let isolatedLock = AppLock(preferences: preferences)
            if mode == .uiTest && arguments.contains("--lock-on-background") {
                isolatedLock.enabled = true; isolatedLock.unlocked = true
            }
            _lock = State(initialValue: isolatedLock)
        }
    }

    public var body: some View {
        RootView(capturePage: captureDemo ? capturePage : -1).environment(store).environment(lock)
            .background(DayHostContainment())
            .background(WindowPrivacyShield(lock: lock, inactive: inactive, enabled: lock.enabled, unlocked: lock.unlocked, authenticating: lock.authenticating))
            .tint(Theme.green)
            .environment(\.locale, Locale(identifier: "zh_Hans_CN"))
            .task {
                inactive = UIApplication.shared.applicationState != .active
                await store.load()
                #if DEBUG || targetEnvironment(simulator)
                if launchMode.seedsDemo(arguments: ProcessInfo.processInfo.arguments) && store.data.pets.isEmpty {
                    await store.attempt { try await store.mutate { $0 = DemoData.make() } }
                }
                #endif
                inactive = UIApplication.shared.applicationState != .active
                if captureDemo { CaptureSession.loaded = store.loaded && store.loadError == nil && !store.data.pets.isEmpty }
            }
            // UIKit hosting does not inject scenePhase. Observe real application transitions.
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                inactive = true; lock.lock()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                inactive = true; lock.lock(background: true)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                inactive = false
                if store.loaded && store.loadError == nil { Task { await store.notifications.synchronize(store.data) } }
            }
            .privacySensitive(lock.enabled)
    }
}
