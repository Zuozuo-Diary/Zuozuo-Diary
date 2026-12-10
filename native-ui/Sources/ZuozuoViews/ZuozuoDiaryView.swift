// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI
import UIKit
import ZuozuoCore

/// The single native diary instance mounted by Day. Normal launches use the local repository.
public struct ZuozuoDiaryView: View {
    @State private var store: DiaryStore
    @State private var lock = AppLock()
    @State private var inactive = UIApplication.shared.applicationState != .active

    private let capturePage: Int
    private let captureDemo: Bool

    public init(page: Int, demo: Bool) {
        capturePage = page
        captureDemo = demo && CaptureSession.enabled
        #if DEBUG || targetEnvironment(simulator)
        if captureDemo {
            _store = State(initialValue: DiaryStore(root: CaptureSession.root))
        } else if ProcessInfo.processInfo.arguments.contains("--ui-testing") {
            _store = State(initialValue: DiaryStore(root: CaptureSession.uiTestRoot))
        } else { _store = State(initialValue: DiaryStore()) }
        if ProcessInfo.processInfo.arguments.contains("--lock-on-background") {
            let testingLock = AppLock(); testingLock.enabled = true; testingLock.unlocked = true
            _lock = State(initialValue: testingLock)
        }
        #else
        _store = State(initialValue: DiaryStore())
        #endif
    }

    public var body: some View {
        RootView(capturePage: captureDemo ? capturePage : -1).environment(store).environment(lock)
            .background(DayHostContainment())
            .background(WindowPrivacyShield(lock: lock, inactive: inactive, enabled: lock.enabled, unlocked: lock.unlocked, authenticating: lock.authenticating))
            .tint(Theme.green)
            .environment(\.locale, Locale(identifier: "zh_Hans_CN"))
            .task {
                await store.load()
                #if DEBUG || targetEnvironment(simulator)
                if (captureDemo || ProcessInfo.processInfo.arguments.contains("--demo-data")) && store.data.pets.isEmpty {
                    await store.attempt { try await store.mutate { $0 = DemoData.make() } }
                }
                #endif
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
