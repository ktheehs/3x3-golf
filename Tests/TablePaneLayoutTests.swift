import XCTest

@testable import GolfCore

final class TablePaneLayoutTests: XCTestCase {
  private func layout(
    _ size: CGSize, division: CGRect? = nil, controls: CGFloat = 166
  ) -> TablePaneLayout {
    TablePaneLayout(
      size: size, division: division, headerHeight: 58, fieldHeight: 240, controlsHeight: controls)
  }

  func testFullScreenIPadsFitBoardAndKeepPilesStableAcrossDraw() {
    for portrait in [
      CGSize(width: 744, height: 1080), CGSize(width: 768, height: 980),
      CGSize(width: 834, height: 1150), CGSize(width: 1024, height: 1320),
    ] {
      for size in [portrait, CGSize(width: portrait.height + 44, height: portrait.width - 44)] {
        let table = layout(size)
        XCTAssertEqual(table, layout(size, controls: 160))
        XCTAssertTrue(table.largeControls)
        XCTAssertEqual(table.field.height, 240)
        XCTAssertGreaterThan(table.boardWidth, 320)
        // Three rows, with two 7pt gaps and 10pt padding on each side.
        let gridHeight = (table.boardWidth - 34) / table.cardAspectRatio + 34
        XCTAssertLessThanOrEqual(gridHeight + 54, table.board.height)
        if size.height > size.width {
          XCTAssertLessThan(table.field.maxY, table.board.minY)
          XCTAssertLessThan(table.board.maxY, table.controls.minY)
        } else {
          XCTAssertLessThan(table.board.maxX, table.field.minX)
          XCTAssertLessThan(table.board.maxX, table.controls.minX)
        }
      }
    }
  }

  func testResizedWindowsKeepAllFourPanesAccessible() {
    for width in [320, 375, 500, 599, 600, 640, 820, 1024, 1366, 1600] {
      for height in [360, 520, 700, 839, 840, 980, 1280] {
        let size = CGSize(width: width, height: height)
        let bounds = CGRect(origin: .zero, size: size)
        let table = TablePaneLayout(
          size: size, division: nil, headerHeight: 100, fieldHeight: 460, controlsHeight: 300)
        let frames = [table.header, table.field, table.board, table.controls]
        for (i, frame) in frames.enumerated() {
          XCTAssertTrue(bounds.contains(frame), "\(size) \(frame)")
          XCTAssertGreaterThanOrEqual(frame.height, 44)
          for other in frames.dropFirst(i + 1) {
            XCTAssertFalse(frame.intersects(other), "\(size) \(frame) \(other)")
          }
        }
        XCTAssertLessThanOrEqual(table.boardWidth, table.board.width)
        XCTAssertGreaterThanOrEqual((table.boardWidth - 34) / 3, 44)
      }
    }
  }

  func testLandscapePhonesFitHeldCardAndEntireBoard() {
    // Usable dimensions after landscape safe area insets.
    for size in [
      CGSize(width: 568, height: 320), CGSize(width: 667, height: 375),
      CGSize(width: 724, height: 354), CGSize(width: 750, height: 369),
      CGSize(width: 842, height: 419),
    ] {
      let draw = layout(size, controls: 74)
      let held = layout(size, controls: 140)
      XCTAssertEqual(draw, held)
      XCTAssertTrue(held.compactLandscape)
      XCTAssertFalse(held.largeControls)
      XCTAssertLessThan(held.board.maxX, held.header.minX)
      XCTAssertLessThan(held.header.maxY, held.field.minY)
      XCTAssertLessThan(held.field.maxY, held.controls.minY)
      XCTAssertGreaterThanOrEqual(held.field.height, 86)
      XCTAssertGreaterThanOrEqual(held.controls.height, 140)
      let gridHeight = (held.boardWidth - 34) / held.cardAspectRatio + 34
      XCTAssertLessThanOrEqual(gridHeight + 54, held.board.height)
    }
  }

  func testPhoneAndFoldedLayouts() {
    let phone = layout(CGSize(width: 390, height: 800))
    XCTAssertFalse(phone.expanded)
    XCTAssertLessThan(phone.board.maxY, phone.controls.minY)
    let size = CGSize(width: 800, height: 740)
    for fold in [
      CGRect(x: 388, y: 0, width: 24, height: 740),
      CGRect(x: 0, y: 358, width: 800, height: 24),
    ] {
      let table = layout(size, division: fold)
      XCTAssertFalse(table.expanded)
      for pane in [table.header, table.field, table.board, table.controls] {
        XCTAssertFalse(pane.intersects(fold))
      }
    }
  }
}
