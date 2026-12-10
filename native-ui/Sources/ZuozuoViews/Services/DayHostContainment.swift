// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI
import UIKit

/// Day 0.7 retains a hosting controller without parenting it. Attach only its outer
/// unparented controller to the containing Day controller, and undo our own attachment on unmount.
struct DayHostContainment: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ view: Probe, context: Context) { view.scheduleAttachment() }
    static func dismantleUIView(_ view: Probe, coordinator: ()) { view.detach() }

    final class Probe: UIView {
        weak var attachedHost: UIViewController?
        weak var attachedParent: UIViewController?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { detach() } else { scheduleAttachment() }
        }
        func scheduleAttachment() {
            DispatchQueue.main.async { [weak self] in self?.attachIfNeeded() }
        }
        func attachIfNeeded() {
            guard let window else { return }
            var responder: UIResponder? = self
            var host: UIViewController?
            while let next = responder?.next {
                responder = next
                if let controller = next as? UIViewController { host = controller; break }
            }
            guard var host else { return }
            while let parent = host.parent { host = parent }
            guard host !== window.rootViewController, host.parent == nil,
                  host.view.window === window, let container = host.view.superview else { return }
            responder = container
            var parent: UIViewController?
            while let current = responder {
                if let controller = current as? UIViewController, controller !== host { parent = controller; break }
                responder = current.next
            }
            guard let parent, parent.view.window === window else { return }
            parent.addChild(host)
            host.didMove(toParent: parent)
            attachedHost = host; attachedParent = parent
        }
        func detach() {
            if let host = attachedHost, let parent = attachedParent, host.parent === parent {
                host.willMove(toParent: nil)
                host.removeFromParent()
            }
            attachedHost = nil; attachedParent = nil
        }
    }
}
