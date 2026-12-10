import XCTest

final class AuthenticationProbeTests: XCTestCase {
    @MainActor func testColdAndExplicitRetry() {
        // Preserve the first failure and still collect the second, explicit attempt.
        // A successful second attempt never converts the first failure into a pass.
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launch()
        let button = app.buttons["probe-authenticate"]
        let status = app.staticTexts["probe-status"]
        let counter = app.staticTexts["probe-attempt"]
        guard button.waitForExistence(timeout: 20) else { XCTFail("Probe did not launch"); return }
        let service = XCUIApplication(bundleIdentifier: "com.apple.LocalAuthenticationUIService")
        for attempt in 1...2 {
            button.tap()
            let outcome = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                // An inactive app may be absent from AX while the remote UI is visible.
                // Require the current attempt for app results, not for a real system control.
                if counter.exists && counter.label == String(attempt) && status.exists && status.label != "pending" { return true }
                let cancel = service.buttons["Cancel"]
                return cancel.exists && cancel.isEnabled && cancel.isHittable
            }, object: nil)
            let result = XCTWaiter.wait(for: [outcome], timeout: 12)
            let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screen.name = "attempt-\(attempt)-screen"; screen.lifetime = .keepAlways; add(screen)
            for (name, application) in [("app", app), ("service", service), ("springboard", XCUIApplication(bundleIdentifier: "com.apple.springboard"))] {
                let hierarchy = XCTAttachment(string: application.state == .notRunning ? "Application is not running" : application.debugDescription)
                hierarchy.name = "attempt-\(attempt)-\(name)"; hierarchy.lifetime = .keepAlways; add(hierarchy)
            }
            XCTAssertEqual(result, .completed, "No observable authentication outcome on attempt \(attempt); inspect service logs and AX")
            if status.exists {
                XCTAssertTrue(status.label == "pending" || status.label == "success", "Attempt \(attempt): \(status.label)")
            }
            XCUIDevice.shared.press(.home); app.activate()
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true AND hittable == true"), object: button)
            guard XCTWaiter.wait(for: [ready], timeout: 15) == .completed else {
                XCTFail("Explicit retry is not ready"); return
            }
        }
    }
}
