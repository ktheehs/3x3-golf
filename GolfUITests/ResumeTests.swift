import XCTest

final class ResumeTests: XCTestCase {
  @MainActor func testResumeStockDraw() {
    let app = XCUIApplication()
    app.launchArguments = ["-GolfUITest"]
    app.launch()
    app.buttons["New game"].tap()
    app.buttons["Start game"].tap()
    let replace = app.buttons["Replace game"]
    if replace.waitForExistence(timeout: 1) { replace.tap() }
    let stock = app.buttons["Draw from stock"]
    XCTAssertTrue(stock.waitForExistence(timeout: 5))
    stock.tap()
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
}
