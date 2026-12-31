import UIKit
import XCTest

final class ResumeTests: XCTestCase {
  @MainActor private func startGame() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-GolfUITest"]
    app.launch()
    app.buttons["New game"].tap()
    app.buttons["Start game"].tap()
    let replace = app.buttons["Replace game"]
    if replace.waitForExistence(timeout: 1) { replace.tap() }
    let stock = app.buttons["Draw from stock"]
    XCTAssertTrue(stock.waitForExistence(timeout: 5))
    return app
  }

  @MainActor func testRotationKeepsHeldCard() {
    let device = XCUIDevice.shared
    device.orientation = .portrait
    defer { device.orientation = .portrait }
    let app = startGame()
    app.buttons["Draw from stock"].tap()
    let held = app.staticTexts["heldCard"]
    XCTAssertTrue(held.waitForExistence(timeout: 3))
    let label = held.label
    let card = app.buttons["Face down card, bottom right"]
    var rotations: [UIDeviceOrientation] = [.landscapeLeft, .landscapeRight, .portrait]
    if UIDevice.current.userInterfaceIdiom == .pad {
      rotations.insert(.portraitUpsideDown, at: 1)
    }
    for orientation in rotations {
      device.orientation = orientation
      let window = app.windows.firstMatch.frame
      XCTAssertEqual(window.width > window.height, orientation.isLandscape)
      XCTAssertEqual(held.label, label)
      XCTAssertTrue(card.isHittable)
      XCTAssertTrue(app.buttons["Discard and flip"].isHittable)
    }
    card.tap()
    XCTAssertTrue(held.waitForNonExistence(timeout: 3))
  }

  @MainActor func testResumeStockDraw() {
    let app = startGame()
    app.buttons["Draw from stock"].tap()
    let held = app.staticTexts["heldCard"]
    XCTAssertTrue(held.waitForExistence(timeout: 3))
    let label = held.label
    app.terminate()
    app.launch()
    app.buttons["continueGame"].tap()
    XCTAssertTrue(held.waitForExistence(timeout: 5))
    XCTAssertEqual(held.label, label)
    app.buttons["Discard and flip"].tap()
    XCTAssertTrue(app.staticTexts["Flip a hidden card"].waitForExistence(timeout: 3))
    app.buttons["Face down card, top left"].tap()
  }

  @MainActor func testPauseAndResumeDuringComputerTurns() {
    let app = startGame()
    app.buttons["Draw from stock"].tap()
    app.buttons["Face down card, top left"].tap()
    let opponent = app.staticTexts.matching(
      NSPredicate(format: "label ENDSWITH %@", " is playing")
    ).firstMatch
    XCTAssertTrue(opponent.waitForExistence(timeout: 3))
    app.buttons["Menu"].tap()
    app.buttons["Resume"].tap()
    XCTAssertTrue(app.staticTexts["Draw a card"].waitForExistence(timeout: 20))
    app.buttons["Draw from stock"].tap()
    XCTAssertTrue(app.staticTexts["heldCard"].waitForExistence(timeout: 3))
  }
}
