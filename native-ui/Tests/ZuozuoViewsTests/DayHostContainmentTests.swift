// Copyright 2026 1AliceLiu
// SPDX-License-Identifier: GPL-2.0-or-later
import XCTest
import SwiftUI
@testable import ZuozuoViews

final class DayHostContainmentTests: XCTestCase {
    @MainActor func testUnparentedHostingViewAttachesAndDetachesWithItsWindow() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let parent = UIViewController()
        window.rootViewController = parent; window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        let host = UIHostingController(rootView: Color.clear.background(DayHostContainment()))
        host.view.frame = parent.view.bounds
        // Reproduce the Day SwiftUI bridge: it retains the host but initially attaches only its view.
        parent.view.addSubview(host.view)
        for _ in 0..<50 where host.parent == nil { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertTrue(host.parent === parent)
        XCTAssertEqual(parent.children.filter { $0 === host }.count, 1)
        host.view.removeFromSuperview()
        for _ in 0..<50 where host.parent != nil { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertNil(host.parent)
    }

    @MainActor func testProbeDoesNotRemoveAnExistingParentRelationship() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let parent = UIViewController()
        window.rootViewController = parent; window.isHidden = false
        defer { window.isHidden = true; window.rootViewController = nil }
        let host = UIHostingController(rootView: Color.clear.background(DayHostContainment()))
        parent.addChild(host); parent.view.addSubview(host.view); host.didMove(toParent: parent)
        try await Task.sleep(nanoseconds: 100_000_000)
        host.view.removeFromSuperview()
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(host.parent === parent)
        host.willMove(toParent: nil); host.removeFromParent()
    }
}
