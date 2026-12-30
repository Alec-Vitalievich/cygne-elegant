import XCTest

class Base: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.personal.petalstretch")
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { if (testRun?.failureCount ?? 0) > 0 { shot("FAILED"); print(app.debugDescription) } }
    func shot(_ name: String) {
        let file = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        file.name = name; file.lifetime = .keepAlways; add(file)
    }
    func button(_ text: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }
    func words(_ text: String) -> XCUIElement { app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }
    @discardableResult func see(_ element: XCUIElement, _ seconds: Double = 40, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(element.waitForExistence(timeout: seconds), "Missing \(element)", line: line); return element
    }
    func reach(_ element: XCUIElement, line: UInt = #line) {
        for _ in 0..<14 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists && element.isHittable, "Can't reach \(element)", line: line)
    }
    func tab(_ name: String) { see(app.tabBars.buttons[name]).tap() }
    func flip(_ name: String) { let s = app.switches[name].firstMatch; reach(s); s.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap() }
    func skipBackup() { let b = app.alerts.buttons["Not now"]; if b.waitForExistence(timeout: 8) { b.tap() } }
    func allow() { let ok = springboard.buttons["Allow"]; if ok.waitForExistence(timeout: 5) { ok.tap() } }
    /// Taps until the next thing shows, and says when a tap was lost.
    func tap(_ element: XCUIElement, until next: XCUIElement, line: UInt = #line) {
        for n in 1...4 {
            see(element, line: line).tap()
            if next.waitForExistence(timeout: 4) { if n > 1 { print("TAPS \(name) line \(line): needed \(n)") }; return }
        }
        XCTFail("Missing \(next)", line: line)
    }
    /// Seconds on the timer now.
    var left: Int {
        let label = see(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'seconds remaining'")).firstMatch).label
        return Int(label.prefix { $0.isNumber }) ?? -1
    }
    var longer: XCUIElement { button("Hold 15 seconds longer") }
    var weekday: String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "EEEE"; return f.string(from: Date()) }
}

final class A_Previous: Base {
    func test1() {
        app.launch()
        reach(button("Morning softness")); button("Morning softness").tap()
        see(button("Begin stretching")).tap(); allow()
        sleep(42)
        tap(app.buttons["End session"], until: button("End & save")); tap(button("End & save"), until: button("Save & finish")); reach(button("Save & finish")); button("Save & finish").tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.swipeDown()
        see(button("Plan your week")).tap()
        let add = app.buttons["Add a routine to \(weekday)"]; reach(add); add.tap()
        see(app.buttons["After ballet"]).tap()
        app.buttons["Save"].tap()
        see(words("Your week")); shot("old-home")
        tab("Settings"); flip("Gentle haptics on screen"); sleep(1); shot("old-settings")
    }
}

final class B_New: Base {
    /// The bottom of a long page, first a starter flow and then the new one.
    func test0_scroll() {
        app.launch(); skipBackup(); tab("Discover"); see(button("Toward front splits")).tap(); see(button("Try it now"))
        for _ in 0..<12 { app.swipeUp() }; shot("starter-bottom"); app.navigationBars.buttons.firstMatch.tap()
        see(button("A flow for today")).tap(); see(button("Begin stretching"))
        app.buttons["Upper body"].tap(); app.buttons["10 min"].tap(); sleep(1)
        for n in 0..<12 { app.swipeUp(); print("TAPS swipe \(n)") }; shot("flow-bottom")
        XCTAssertTrue(words("everyday stretches, not an").exists)
    }
    func test1_flow() {
        app.launch(); skipBackup(); tab("Discover"); see(button("A flow for today")); shot("discover"); button("A flow for today").tap()
        see(button("Begin stretching")); shot("flow-first")
        app.buttons["Upper body"].tap(); app.buttons["5 min"].tap(); sleep(1); shot("flow-upper-5")
        reach(button("Show me another")); button("Show me another").tap(); sleep(1); app.swipeUp(velocity: .slow); sleep(1); shot("flow-another")
        app.swipeDown(); reach(button("Begin stretching")); button("Begin stretching").tap(); allow()
        see(longer, 25); shot("flow-player"); sleep(34)
        tap(app.buttons["End session"], until: app.alerts.buttons["End & save time practised"]); app.alerts.buttons["End & save time practised"].tap()
        see(button("Save & finish")); shot("flow-summary"); reach(button("Save & finish")); button("Save & finish").tap()
        reach(button("Add to my routines")); button("Add to my routines").tap()
        see(app.textFields["Routine name"]); XCTAssertEqual(app.textFields["Routine name"].value as? String, "Upper body · 5 minutes")
        app.buttons["Save"].tap(); sleep(2)
        tab("Progress"); see(words("Your weekly intention")); shot("progress")
    }
    /// Saves a full backup with the app's button, then clears the journal.
    func test2_backup() {
        app.launch(); skipBackup(); tab("Settings")
        reach(button("Back up everything")); button("Back up everything").tap(); sleep(6); shot("backup-picker")
        let save = app.buttons["Save"].firstMatch; see(save); save.tap(); sleep(3)
        let replace = app.buttons["Replace"].firstMatch; if replace.exists { replace.tap() }
        see(app.alerts.buttons["OK"]); shot("backup-saved"); app.alerts.buttons["OK"].tap()
        reach(button("Clear session history")); button("Clear session history").tap()
        see(button("Clear history")).tap(); sleep(2); tab("Progress"); shot("cleared")
    }
    func test3_restore() {
        app.launch(); skipBackup(); tab("Settings")
        reach(button("Restore or import a file")); button("Restore or import a file").tap(); sleep(6); shot("restore-picker")
        let file = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Cygne-Elegant-Backup'")).firstMatch
        see(file); file.tap(); sleep(3)
        let open = app.buttons["Open"].firstMatch; if open.exists && open.isHittable { open.tap() }
        see(app.alerts.buttons["Replace"]); shot("restore-question"); app.alerts.buttons["Replace"].tap()
        see(app.alerts.staticTexts["Your backup has been restored."]); shot("restored"); app.alerts.buttons["OK"].tap()
        tab("Discover"); see(button("My moves")).tap(); see(words("Photo move")); sleep(1); shot("restored-photo")
    }
    func test4_reminder() {
        app.launch(); skipBackup(); tab("Settings"); flip("Daily reminder"); allow(); sleep(3)
        XCTAssertEqual(app.switches["Daily reminder"].firstMatch.value as? String, "1")
    }
}

final class D_Looks: Base {
    func look(_ name: String, _ arguments: [String]) {
        app.launchArguments = arguments; app.launch(); see(app.tabBars.buttons["Discover"]); skipBackup()
        tab("Discover"); reach(button("A flow for today")); shot(name + "-discover"); button("A flow for today").tap()
        see(words("Where")); sleep(1); shot(name + "-flow-1"); app.swipeUp(velocity: .slow); sleep(1); shot(name + "-flow-2")
        reach(button("Add to my routines")); shot(name + "-flow-3")
        tab("Progress"); reach(words("The last seven days")); app.swipeUp(velocity: .slow); sleep(1); shot(name + "-chart")
    }
    func test1_dark() { look("dark", ["-appearance", "Dark"]) }
    func test2_large() { look("large", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]) }
}
