import XCTest
import LocalAuthentication

final class DiaryUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }
    @MainActor func application() -> XCUIApplication {
        XCUIApplication(bundleIdentifier: ProcessInfo.processInfo.environment["ZUOZUO_APP_ID"] ?? "com.aliceliu.zuozuodiary.appfair")
    }
    @MainActor func launch(demo: Bool) -> XCUIApplication {
        let app = application(); app.launchArguments = ["--ui-testing", "--reset-ui-data"] + (demo ? ["--demo-data"] : [])
        app.launch(); return app
    }
    @MainActor func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    @MainActor func tab(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        // iPhone exposes a tab bar; iPad's floating tabs are accessibility cells.
        let phone = app.tabBars.buttons[title]
        if phone.exists { return phone }
        let tablet = app.cells.matching(NSPredicate(format: "label == %@", title)).firstMatch
        if tablet.exists { return tablet }
        return app.buttons.matching(identifier: title).firstMatch
    }
    @MainActor func testFourPagesAndReportPreview() throws {
        let app = launch(demo: true)
        XCTAssertTrue(app.buttons["quick-饮食"].waitForExistence(timeout: 15)); shot(app, "today")
        tab(app, "记录").tap(); XCTAssertTrue(app.textFields["record-search"].waitForExistence(timeout: 5)); shot(app, "records")
        tab(app, "报告").tap(); XCTAssertTrue(app.staticTexts["体重变化"].waitForExistence(timeout: 5)); shot(app, "reports")
        let preview = app.buttons["preview-report"]
        for _ in 0..<8 where !preview.isHittable { app.swipeUp() }
        XCTAssertTrue(preview.isHittable); shot(app, "insights"); preview.tap()
        XCTAssertTrue(app.buttons["download-report"].waitForExistence(timeout: 15)); shot(app, "pdf-preview")
        app.buttons["关闭"].tap(); tab(app, "宠物").tap()
        XCTAssertTrue(app.buttons["add-pet"].waitForExistence(timeout: 5)); shot(app, "pets")
    }
    @MainActor func testCreatePetAndWeightPersistsAcrossRelaunch() {
        let app = launch(demo: false); tab(app, "宠物").tap(); app.buttons["add-pet"].tap()
        let name = app.textFields["pet-name"]; XCTAssertTrue(name.waitForExistence(timeout: 5)); name.tap(); name.typeText("Test Cat"); app.buttons["save-pet"].tap()
        tab(app, "今天").tap(); let quick = app.buttons["quick-体重"]; XCTAssertTrue(quick.waitForExistence(timeout: 5)); quick.tap()
        let weight = app.textFields["weight-value"]; XCTAssertTrue(weight.waitForExistence(timeout: 5)); weight.tap(); weight.typeText("3.2"); app.buttons["save-entry"].tap()
        XCTAssertTrue(app.staticTexts["体重 · 3.2 kg"].waitForExistence(timeout: 5))
        app.terminate(); app.launchArguments = ["--ui-testing"]; app.launch()
        XCTAssertTrue(app.staticTexts["体重 · 3.2 kg"].waitForExistence(timeout: 10))
    }
    @MainActor func testLockCoversPresentedEditorAfterBackground() {
        let app = application(); app.launchArguments = ["--ui-testing", "--reset-ui-data", "--demo-data", "--lock-on-background"]; app.launch()
        let quick = app.buttons["quick-体重"]; XCTAssertTrue(quick.waitForExistence(timeout: 15)); quick.tap()
        XCTAssertTrue(app.textFields["weight-value"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(app.staticTexts["privacy-lock-cover"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.textFields["weight-value"].isHittable)
        shot(app, "locked-editor")
    }
    @MainActor func testPersistedLockShowsUnlockOnColdLaunch() {
        let app = application()
        app.launchArguments = ["--ui-testing", "--reset-ui-data", "--demo-data", "--lock-at-launch"]
        app.launch()
        XCTAssertTrue(app.staticTexts["privacy-lock-cover"].waitForExistence(timeout: 15))
        app.terminate(); app.launchArguments = ["--ui-testing"]; app.launch()
        XCTAssertTrue(app.staticTexts["privacy-lock-cover"].waitForExistence(timeout: 15))
        let unlock = app.buttons["解锁"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 10)); XCTAssertTrue(unlock.isHittable); XCTAssertTrue(unlock.isEnabled)
        XCTAssertFalse(app.buttons["quick-体重"].isHittable)
        shot(app, "cold-launch-lock")
        let errors = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'authentication-error-'"))
        XCTAssertEqual(errors.count, 0, "A fresh unlock must not reuse a previous error")
        unlock.tap()
        // A system prompt hides the app's Unlock action. A simulator may instead
        // reject credentials; accept only that exact LAError, never a host/presentation error.
        let rejectionID = "authentication-error-\(LAError.errorDomain)-\(LAError.Code.authenticationFailed.rawValue)"
        let rejection = app.staticTexts[rejectionID]
        let outcome = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !unlock.exists || rejection.exists }, object: nil)
        let result = XCTWaiter.wait(for: [outcome], timeout: 10)
        let authentication = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        authentication.name = "authentication-outcome"; authentication.lifetime = .keepAlways; add(authentication)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = "authentication-domain-code"; hierarchy.lifetime = .keepAlways; add(hierarchy)
        let systemHierarchy = XCTAttachment(string: XCUIApplication(bundleIdentifier: "com.apple.springboard").debugDescription)
        systemHierarchy.name = "authentication-system-hierarchy"; systemHierarchy.lifetime = .keepAlways; add(systemHierarchy)
        XCTAssertEqual(result, .completed, "Expected a system prompt or LAError.authenticationFailed; inspect authentication-domain-code")
        for error in errors.allElementsBoundByIndex { XCTAssertEqual(error.identifier, rejectionID) }
        if rejection.exists {
            XCTAssertTrue(unlock.isEnabled); XCTAssertTrue(unlock.isHittable)
            XCTAssertFalse(app.buttons["quick-体重"].isHittable)
        }
        // Home dismisses the system request. UIKit may return userCancel or systemCancel
        // before didEnterBackground invalidates the generation; both must keep records locked.
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(unlock.waitForExistence(timeout: 10))
        let retry = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true AND hittable == true"), object: unlock)
        XCTAssertEqual(XCTWaiter.wait(for: [retry], timeout: 10), .completed)
        XCTAssertFalse(app.buttons["quick-体重"].isHittable)
        shot(app, "authentication-retry")
        let allowedAfterCancellation = [LAError.Code.authenticationFailed, .userCancel, .systemCancel].map {
            "authentication-error-\(LAError.errorDomain)-\($0.rawValue)"
        }
        for error in errors.allElementsBoundByIndex {
            XCTAssertTrue(allowedAfterCancellation.contains(error.identifier), "Unexpected error after deliberate cancellation: \(error.identifier)")
        }
    }
    @MainActor func testAppFairSettingsReturnsToDiary() {
        let app = launch(demo: true)
        XCTAssertTrue(app.buttons["quick-饮食"].waitForExistence(timeout: 15))
        tab(app, "宠物").tap()
        let settings = app.buttons["appfair-settings"]
        for _ in 0..<10 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable); settings.tap()
        let done = app.buttons.matching(NSPredicate(format: "label == 'Done' OR label == '完成'")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 15))
        XCTAssertTrue(app.tables["prefs_group:appfair"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'The App Fair Project'")).firstMatch.exists)
        shot(app, "appfair-settings")
        done.tap()
        XCTAssertTrue(tab(app, "今天").waitForExistence(timeout: 10))
        tab(app, "今天").tap()
        XCTAssertTrue(app.buttons["quick-饮食"].waitForExistence(timeout: 10))
        app.buttons["quick-体重"].tap()
        let weight = app.textFields["weight-value"]
        XCTAssertTrue(weight.waitForExistence(timeout: 5)); weight.tap(); weight.typeText("4.3")
        app.buttons["save-entry"].tap()
        XCTAssertTrue(app.staticTexts["体重 · 4.3 kg"].waitForExistence(timeout: 10))
    }
    @MainActor func testBackupAndFilePickerPresentInDayHost() {
        let app = launch(demo: true)
        XCTAssertTrue(app.buttons["quick-饮食"].waitForExistence(timeout: 15))
        tab(app, "宠物").tap()
        let backup = app.buttons["export-backup"]
        for _ in 0..<8 where !backup.isHittable { app.swipeUp() }
        XCTAssertTrue(backup.isHittable); backup.tap()
        XCTAssertTrue(app.staticTexts["完整备份已生成"].waitForExistence(timeout: 15)); shot(app, "backup-preview")
        app.buttons["关闭"].tap()
        app.buttons["restore-backup"].tap()
        let cancel = app.buttons.matching(NSPredicate(format: "label == 'Cancel' OR label == '取消'")).firstMatch
        // The system Files provider takes longer to initialize on a fresh simulator.
        XCTAssertTrue(cancel.waitForExistence(timeout: 45)); shot(app, "backup-file-picker")
        cancel.tap()
        XCTAssertTrue(tab(app, "今天").waitForExistence(timeout: 10))
    }
    @MainActor func testPhotoPickerReturnsToPresentedEditor() {
        let app = launch(demo: true)
        let quick = app.buttons["quick-体重"]
        XCTAssertTrue(quick.waitForExistence(timeout: 15)); quick.tap()
        let photos = app.buttons["select-photos"]
        for _ in 0..<8 where !photos.isHittable { app.swipeUp() }
        XCTAssertTrue(photos.isHittable); photos.tap()
        let cancel = app.buttons.matching(NSPredicate(format: "label == 'Cancel' OR label == '取消'")).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 45)); shot(app, "photo-picker")
        cancel.tap()
        XCTAssertTrue(app.buttons["save-entry"].waitForExistence(timeout: 10))
        app.buttons["取消"].tap()
        XCTAssertTrue(quick.waitForExistence(timeout: 10))
    }
    @MainActor func testRemovingFocusedFoodDoesNotChangeOtherRows() {
        let app = launch(demo: true); XCTAssertTrue(app.buttons["quick-饮食"].waitForExistence(timeout: 15)); app.buttons["quick-饮食"].tap()
        for i in 0..<3 {
            if i > 0 {
                if app.buttons["收起键盘"].exists { app.buttons["收起键盘"].tap() }
                let add = app.buttons["add-food"]
                guard reveal(app, element: add) else { return }; add.tap()
            }
            let name = app.textFields["food-name-\(i)"]
            guard reveal(app, element: name) else { return }
            name.tap(); name.typeText(["Alpha", "Beta", "Gamma"][i])
            let amount = app.textFields["food-amount-\(i)"]
            guard reveal(app, element: amount) else { return }; amount.tap(); amount.typeText(String(i + 1))
        }
        let third = app.textFields["food-name-2"]
        guard reveal(app, element: third, towardsEnd: false) else { return }; third.tap()
        let firstRemove = app.buttons["remove-food-0"]
        guard reveal(app, element: firstRemove, towardsEnd: false) else { return }; firstRemove.tap()
        let lastName = app.textFields["food-name-1"]
        guard reveal(app, element: lastName) else { return }
        XCTAssertEqual(lastName.value as? String, "Gamma", "Deleting the first food must retain the last food's identity")
        lastName.tap(); lastName.typeText("Tail")
        app.buttons["save-entry"].tap()
        XCTAssertTrue(app.staticTexts["饮食 · Beta 2克、GammaTail 3克"].waitForExistence(timeout: 10))
    }
    @MainActor func reveal(_ app: XCUIApplication, element: XCUIElement, towardsEnd: Bool = true) -> Bool {
        // Form virtualizes off-screen fields. Use row identifiers and short drags inside the unobscured area.
        let form = app.collectionViews.firstMatch
        for _ in 0..<16 {
            let bars = app.navigationBars
            let top = max(form.frame.minY, bars.count > 0 ? bars.element(boundBy: bars.count - 1).frame.maxY : form.frame.minY) + 18
            let bottom = min(form.frame.maxY - 40, app.keyboards.firstMatch.exists ? app.keyboards.firstMatch.frame.minY - 50 : form.frame.maxY - 40)
            // UIKit can report an off-screen Form control as hittable. Its first tap only
            // scrolls it into view, so require the control's center in the unobscured viewport.
            if element.exists && element.isHittable && element.frame.midY > top && element.frame.midY < bottom { return true }
            var down = towardsEnd
            if element.exists { down = element.frame.midY > (top + bottom) / 2 }
            let high = top + (bottom - top) * 0.25, low = top + (bottom - top) * 0.75
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let start = origin.withOffset(CGVector(dx: form.frame.midX, dy: down ? low : high))
            let end = origin.withOffset(CGVector(dx: form.frame.midX, dy: down ? high : low))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        shot(app, "food-scroll-failure")
        let hierarchy = XCTAttachment(string: app.debugDescription); hierarchy.name = "food-editor-hierarchy"; hierarchy.lifetime = .keepAlways; add(hierarchy)
        XCTFail("Unable to reveal the requested control in the food editor"); return false
    }
}
