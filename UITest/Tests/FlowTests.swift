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
    let card = "Ready for a little longer?"
    func test1_upgrade() {
        app.launch(); see(words("Your week")); skipBackup(); shot("home-after-update")
        reach(button("Morning softness")); button("Morning softness").tap()
        see(words("Done once, today")); XCTAssertFalse(words(card).exists); shot("routine-top")
        app.swipeUp(velocity: .slow); sleep(1); shot("routine-photo-1"); app.swipeUp(velocity: .slow); sleep(1); shot("routine-photo-2")
    }
    func test2_longer() {
        app.launch(); skipBackup()
        reach(button("The desk reset")); button("The desk reset").tap()
        see(words(card)); reach(button("Hold 5 seconds longer")); shot("longer-card")
        button("Hold 5 seconds longer").tap(); sleep(2); XCTAssertFalse(words(card).exists); shot("longer-done")
    }
    func test3_moves() {
        app.launch(); skipBackup(); tab("Discover"); app.buttons["My moves"].firstMatch.tap(); sleep(1); shot("my-moves")
        reach(words("Photo move")); shot("photo-move")
    }
    func test4_practice() {
        app.launch(); skipBackup(); tab("Progress"); sleep(1); XCTAssertFalse(words("Where you’ve stretched").exists)
        tab("Routines"); reach(button("Morning softness")); button("Morning softness").tap()
        reach(button("Begin stretching")); button("Begin stretching").tap(); allow()
        see(longer, 20); shot("player-photo"); app.swipeUp(); sleep(1); shot("player-bottom")
        XCTAssertFalse(words("The halo is").exists); app.swipeDown(); app.swipeDown(); sleep(38)
        tap(app.buttons["End session"], until: app.alerts.buttons["End & save time practised"]); app.alerts.buttons["End & save time practised"].tap()
        see(button("Save & finish")); reach(button("Save & finish")); button("Save & finish").tap()
        tab("Progress"); reach(words("Where you’ve stretched")); app.swipeUp(velocity: .slow); sleep(1); shot("areas")
    }
    func test5_settings() {
        app.launch(); skipBackup(); tab("Settings")
        flip("Daily reminder"); allow(); sleep(1); shot("settings-reminder")
        XCTAssertEqual(app.switches["Daily reminder"].firstMatch.value as? String, "1")
        for n in 1...6 { XCTAssertFalse(button("Petal Stretch").exists); app.swipeUp(velocity: .slow); shot("settings-\(n)") }
    }
}

/// The plan and time were set by the script, a few minutes ahead.
final class C_Reminder: Base {
    func test1() {
        app.launch(); see(words("Your week")); skipBackup(); sleep(3); XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Planned for today: After ballet'")).firstMatch
        if banner.waitForExistence(timeout: 280) { shot("reminder"); return }
        // It may have come and gone between two looks.
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.005)).press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.9)))
        sleep(2); shot("notification-centre")
        XCTAssertTrue(banner.exists, "No reminder came")
    }
}

final class D_Looks: Base {
    func look(_ name: String, _ arguments: [String]) {
        app.launchArguments = arguments; app.launch(); see(app.tabBars.buttons["Discover"]); skipBackup(); shot(name + "-home")
        tab("Progress"); reach(words("Where you’ve stretched")); shot(name + "-areas-1"); app.swipeUp(velocity: .slow); sleep(1); shot(name + "-areas-2")
        tab("Routines"); reach(button("Lunge duet")); button("Lunge duet").tap()
        reach(button("Hold 5 seconds longer")); shot(name + "-longer"); reach(button("Not yet")); shot(name + "-not-yet")
    }
    func test1_dark() { look("dark", ["-appearance", "Dark"]) }
    func test2_large() {
        look("large", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        button("Not yet").tap(); sleep(2); XCTAssertFalse(words("Ready for a little longer?").exists)
    }
}
