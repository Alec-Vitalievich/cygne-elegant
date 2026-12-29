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
    func test1_upgrade() {
        app.launch()
        see(words("1 / 3 this week")); see(words("Your week")); skipBackup(); shot("home-after-update")
        reach(button("Morning softness")); button("Morning softness").tap()
        see(words("Done once, today")); shot("routine-done-once")
    }
    func test2_discover() {
        app.launch(); tab("Discover")
        see(button("Toward front splits")); shot("discover")
        let search = see(app.searchFields.firstMatch); search.tap(); search.typeText("splits\n")
        see(button("Toward front splits")); XCTAssertFalse(button("Before bed").exists); shot("discover-search")
        button("Toward front splits").tap()
        see(button("Try it now")); shot("flow")
        button("Add to my routines").tap()
        see(app.textFields["Routine name"]); XCTAssertEqual(app.textFields["Routine name"].value as? String, "Toward front splits")
        app.buttons["Save"].tap(); sleep(1)
        button("Add to my routines").tap()
        see(app.textFields["Routine name"]); XCTAssertEqual(app.textFields["Routine name"].value as? String, "Toward front splits · copy")
        app.buttons["Cancel"].tap()
    }
    func test3_player() {
        app.launch(); tab("Discover"); see(button("Toward front splits"))
        button("Toward front splits").tap(); see(button("Try it now")).tap(); allow()
        see(words("GET READY")); XCTAssertFalse(longer.exists); shot("player-ready")
        see(longer, 15)
        let before = left; longer.tap(); let after = left
        XCTAssertTrue((after - before) >= 10 && (after - before) <= 15, "\(before) became \(after)")
        tap(app.buttons["Pause"], until: app.buttons["Resume"])
        // While paused, Resume stretching covers the bottom of the page.
        app.swipeUp(velocity: .slow); shot("player-paused"); let paused = left; longer.tap(); longer.tap()
        XCTAssertEqual(left, paused + 30); shot("player-paused-longer"); app.swipeDown(); sleep(1)
        tap(app.buttons["Resume"], until: app.buttons["Pause"]); shot("player-running")
        tap(app.buttons["End session"], until: app.alerts.buttons["Keep stretching"])
        see(app.alerts.buttons["Keep stretching"]); XCTAssertTrue(app.alerts.buttons["End & save time practised"].exists); shot("end-question")
        app.alerts.buttons["Keep stretching"].tap(); sleep(33)
        tap(app.buttons["Skip interval"], until: words("TRANSITION"))
        XCTAssertTrue(words("TRANSITION").exists); XCTAssertFalse(longer.exists); shot("player-rest")
        tap(app.buttons["End session"], until: app.alerts.buttons["End & save time practised"]); app.alerts.buttons["End & save time practised"].tap()
        see(words("of 3 sessions this week")); shot("summary")
        reach(button("Save & finish")); button("Save & finish").tap()
        see(button("Try it now"))
    }
    func test4_settings() {
        app.launch(); tab("Settings")
        flip("Background tone & media controls (optional)")
        flip("Daily reminder"); allow(); sleep(1)
        flip("Only on days I’ve planned"); sleep(1); shot("reminder-settings")
        XCTAssertEqual(app.switches["Daily reminder"].firstMatch.value as? String, "1")
        XCTAssertEqual(app.switches["Only on days I’ve planned"].firstMatch.value as? String, "1")
        tab("Discover"); see(button("Toward front splits")).tap(); see(button("Try it now")).tap()
        see(words("STRETCH"), 45); sleep(1); XCTAssertFalse(longer.exists); shot("player-with-tone")
        tap(app.buttons["End session"], until: app.alerts.buttons["End & save time practised"]); app.alerts.buttons["End & save time practised"].tap()
        see(button("Save & finish")); reach(button("Save & finish")); button("Save & finish").tap()
        tab("Settings"); for _ in 0..<5 { app.swipeDown() }; flip("Background tone & media controls (optional)"); sleep(1)
        // Leaves the everyday reminder waiting, so the next check has to set the planned one.
        flip("Only on days I’ve planned"); sleep(2)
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
        tab("Discover"); let flow = button("Toward front splits"); see(flow); sleep(1); shot(name + "-discover")
        reach(flow)
        shot(name + "-row"); flow.tap()
        see(words("Toward front splits")); sleep(1); shot(name + "-flow")
        reach(button("Try it now")); button("Try it now").tap()
        see(longer, 20); shot(name + "-player"); reach(longer); shot(name + "-player-longer")
        tap(app.buttons["Pause"], until: app.buttons["Resume"])
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        tap(app.buttons["End session"], until: app.alerts.buttons["End & save time practised"]); shot(name + "-end"); app.alerts.buttons["End & save time practised"].tap()
    }
    func test1_dark() { look("dark", ["-appearance", "Dark"]) }
    func test2_large() { look("large", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]) }
}

/// Counts pauses that needed more than one tap while the timer runs.
final class E_Taps: Base {
    func test1() {
        app.launch(); skipBackup()
        reach(button("Morning softness")); button("Morning softness").tap()
        see(button("Begin stretching")).tap(); allow()
        var lost = 0
        for _ in 0..<15 {
            see(app.buttons["Pause"]).tap()
            if !app.buttons["Resume"].waitForExistence(timeout: 3) { lost += 1; tap(app.buttons["Pause"], until: app.buttons["Resume"]) }
            tap(app.buttons["Resume"], until: app.buttons["Pause"])
        }
        print("TAPS lost while running: \(lost) of 15")
    }
}
