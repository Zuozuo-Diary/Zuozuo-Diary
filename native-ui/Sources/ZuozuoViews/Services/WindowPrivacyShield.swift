import SwiftUI
import UIKit

/// A separate higher-level window also covers presented editors, file pickers and PDF sheets.
struct WindowPrivacyShield: UIViewRepresentable {
    let lock: AppLock
    // Explicit values keep the UIKit bridge subscribed to successful authentication and settings changes.
    let enabled: Bool
    let unlocked: Bool
    let authenticating: Bool
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> Probe {
        let probe = Probe(); let coordinator = context.coordinator
        probe.onAttach = { [weak coordinator, weak probe] in if let probe { coordinator?.render(probe: probe) } }
        return probe
    }
    func updateUIView(_ probe: Probe, context: Context) {
        context.coordinator.lock = lock
        context.coordinator.render(probe: probe)
    }
    static func dismantleUIView(_ uiView: Probe, coordinator: Coordinator) { coordinator.dismiss() }
    final class Probe: UIView {
        var onAttach: (() -> Void)?
        override func didMoveToWindow() { super.didMoveToWindow(); onAttach?() }
    }
    @MainActor final class Coordinator {
        var lock: AppLock?
        var shield: UIWindow?
        weak var original: UIWindow?
        var suspended = false
        var observers: [NSObjectProtocol] = []
        func render(probe: Probe) {
            guard let lock, let window = probe.window, let scene = window.windowScene else { return }
            original = window
            if observers.isEmpty {
                observers.append(NotificationCenter.default.addObserver(forName: UIScene.willDeactivateNotification, object: scene, queue: .main) { [weak self, weak probe] _ in
                    MainActor.assumeIsolated {
                        guard let self, let probe else { return }
                        self.suspended = true; self.lock?.lock(); self.render(probe: probe)
                    }
                })
                observers.append(NotificationCenter.default.addObserver(forName: UIScene.didActivateNotification, object: scene, queue: .main) { [weak self, weak probe] _ in
                    MainActor.assumeIsolated {
                        guard let self, let probe else { return }
                        self.suspended = false; self.render(probe: probe)
                    }
                })
                observers.append(NotificationCenter.default.addObserver(forName: UIScene.didEnterBackgroundNotification, object: scene, queue: .main) { [weak self, weak probe] _ in
                    MainActor.assumeIsolated {
                        guard let self, let probe else { return }
                        self.suspended = true; self.lock?.lock(background: true); self.render(probe: probe)
                    }
                })
            }
            // Keep the privacy cover visible while the owning scene is inactive,
            // including when the system authentication interface is on screen.
            let inactive = scene.activationState != .foregroundActive || suspended
            let covered = lock.enabled && (inactive || !lock.unlocked)
            if shield == nil && covered {
                let cover = UIWindow(windowScene: scene)
                cover.windowLevel = .alert + 1
                cover.accessibilityViewIsModal = true
                shield = cover
            }
            if let shield {
                let content = LockCover(lock: lock, inactive: inactive)
                if let host = shield.rootViewController as? UIHostingController<LockCover> { host.rootView = content }
                else { shield.rootViewController = UIHostingController(rootView: content) }
                shield.isHidden = !covered
            }
            window.isUserInteractionEnabled = !covered
            window.accessibilityElementsHidden = covered
        }
        func dismiss() {
            shield?.isHidden = true; shield = nil
            for token in observers { NotificationCenter.default.removeObserver(token) }; observers = []
            original?.isUserInteractionEnabled = true; original?.accessibilityElementsHidden = false
        }
    }
}

private struct LockCover: View {
    let lock: AppLock
    let inactive: Bool
    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "lock.shield").font(.system(size: 42)).foregroundStyle(Theme.green)
                Text("左左日记已锁定").font(.title2.bold()).accessibilityIdentifier("privacy-lock-cover")
                if !inactive {
                    Text(lock.message).font(.footnote).foregroundStyle(.secondary)
                        .accessibilityIdentifier(lock.authenticationError.map { "authentication-error-\($0.domain)-\($0.code)" } ?? "authentication-message")
                    Button("解锁") { Task { _ = await lock.authenticate() } }.buttonStyle(.borderedProminent).disabled(lock.authenticating)
                }
            }.padding(28)
        }
        .tint(Theme.green)
    }
}
