import XCTest

/// Opens each of the four tabs and keeps a picture of it.
@MainActor
final class N160TabsUITests: XCTestCase {
    func testFourTabs() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-hasCompletedOnboarding", "YES", "-simulationMode", "YES", "-disableLiveActivity", "YES"]
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 20))
        keep(app, "2-maps")

        tabs.buttons["Cluster Link"].tap()
        XCTAssertTrue(app.navigationBars["Cluster Link"].waitForExistence(timeout: 10))
        keep(app, "1-cluster-link")
        let test = app.buttons["clusterTestLink"]
        for _ in 0..<5 where !test.isHittable { app.swipeUp() }
        test.tap()
        XCTAssertTrue(app.descendants(matching: .any)["clusterTestBlocked"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["clusterTest-Turn right"].isEnabled, "nothing can be sent without the bike")
        keep(app, "1b-test-the-dash")

        tabs.buttons["Trips"].tap()
        XCTAssertTrue(app.navigationBars["Trips"].waitForExistence(timeout: 10))
        keep(app, "3-trips")

        tabs.buttons["Documents"].tap()
        let unlock = app.buttons["unlockDocuments"]
        XCTAssertTrue(unlock.waitForExistence(timeout: 10))
        unlock.tap()
        // iOS, not the app, asks for the passcode; the simulator accepts any.
        let passcode = XCUIApplication(bundleIdentifier: "com.apple.springboard").secureTextFields.firstMatch
        if passcode.waitForExistence(timeout: 10) {
            passcode.tap()
            passcode.typeText("1234\n")
        }
        let licence = app.buttons["document-licence"]
        XCTAssertTrue(licence.waitForExistence(timeout: 10))
        keep(app, "4-documents")
        licence.tap()
        XCTAssertTrue(app.buttons["Choose a photo"].firstMatch.waitForExistence(timeout: 10))
        keep(app, "4b-licence")
    }

    /// The map was once made before UIKit was running, and the first held-back touch ended the app.
    func testZoomingTheMapKeepsTheAppRunning() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-hasCompletedOnboarding", "YES", "-simulationMode", "YES", "-disableLiveActivity", "YES"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let map = app.maps.firstMatch
        XCTAssertTrue(map.waitForExistence(timeout: 10))
        let spot = map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        for _ in 0..<3 {
            map.pinch(withScale: 2.5, velocity: 3)
            map.pinch(withScale: 0.4, velocity: -3)
            spot.tap()
            spot.doubleTap()
            spot.press(forDuration: 0.05, thenDragTo: map.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.35)))
            XCTAssertEqual(app.state, .runningForeground)
        }
        keep(app, "2b-map-zoomed")
    }

    private func keep(_ app: XCUIApplication, _ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
