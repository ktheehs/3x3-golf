import Foundation

/// Frames in the table's local coordinate space, clear of the active fold.
struct TablePaneLayout: Equatable {
  let header: CGRect
  let field: CGRect
  let board: CGRect
  let controls: CGRect
  let cardAspectRatio: CGFloat
  let expanded: Bool
  let compactLandscape: Bool

  static func isCompactLandscape(_ size: CGSize) -> Bool {
    size.height < 500 && size.width >= 540 && size.width >= size.height * 1.35
  }

  // Size the cards to the viewport after reserving room for the turn prompt.
  // A small minimum keeps targets tappable when a pane has to scroll.
  var boardWidth: CGFloat {
    if !expanded { return min(board.width, max(278, (board.height - 54) * cardAspectRatio), 430) }
    let minimum: CGFloat = 210
    let available = (board.height - 64) * cardAspectRatio
    return min(board.width, max(minimum, available), 620)
  }

  var largeControls: Bool {
    expanded && !compactLandscape && controls.width >= 340 && controls.height >= 176
  }

  init(
    size: CGSize, division: CGRect?, headerHeight: CGFloat, fieldHeight: CGFloat,
    controlsHeight: CGFloat
  ) {
    let narrow = size.width < 600
    compactLandscape = division == nil && Self.isCompactLandscape(size)
    expanded = (!narrow || compactLandscape) && division == nil

    // In phone landscape, give the board the full safe height. The header,
    // a single scrollable row of opponents and the actions share the other side.
    if compactLandscape {
      let inset: CGFloat = 8
      let height = max(0, size.height - 2 * inset)
      let width = size.width - 3 * inset
      let left = min(width * 0.46, max(210, (height - 64) * 1.06))
      board = CGRect(x: inset, y: inset, width: left, height: height)
      cardAspectRatio = 1.06

      let x = board.maxX + inset
      let right = width - left
      header = CGRect(x: x, y: inset, width: right, height: min(headerHeight, height * 0.23))
      let remaining = max(0, height - header.height - 2 * inset)
      let actions = min(max(140, controlsHeight), remaining * 0.62)
      controls = CGRect(x: x, y: board.maxY - actions, width: right, height: actions)
      field = CGRect(x: x, y: header.maxY + inset, width: right, height: remaining - actions)
      return
    }

    let sideBySide = expanded && (size.height < 840 || size.width * 1.1 >= size.height)
    let margin: CGFloat = expanded ? 28 : 14
    let width = min(max(0, size.width - 2 * margin), expanded ? 1160 : .infinity)
    let inset = (size.width - width) / 2
    let bottom = size.height - 12

    if let division, division.height > division.width {
      let leftWidth = max(0, division.minX - 2 * inset)
      let rightWidth = max(0, size.width - division.maxX - 2 * inset)
      let rightX = division.maxX + inset
      header = CGRect(
        x: inset, y: 14, width: leftWidth,
        height: min(headerHeight, size.height * 0.3))
      field = CGRect(
        x: rightX, y: 14, width: rightWidth,
        height: min(fieldHeight, size.height * 0.6))
      board = CGRect(
        x: inset, y: header.maxY + 16, width: leftWidth,
        height: max(0, bottom - header.maxY - 16))
      controls = CGRect(
        x: rightX, y: field.maxY + 16, width: rightWidth,
        height: max(0, bottom - field.maxY - 16))
      cardAspectRatio = 0.96
      return
    }

    let topHeight = division?.minY ?? size.height
    let topPadding: CGFloat = narrow || size.height < 600 ? 16 : 28
    header = CGRect(
      x: inset, y: topPadding, width: width,
      height: min(headerHeight, max(0, topHeight * 0.3 - topPadding)))

    // In a wide window the entire left column is available for the board.
    // Group the field and piles on the right, reserving room for the held
    // card and discard action so drawing a card doesn't move the field.
    if sideBySide {
      let gap: CGFloat = size.width >= 900 ? 36 : 20
      let top = header.maxY + gap
      let height = max(0, bottom - top)
      let leftWidth = (width - gap) * 0.52
      board = CGRect(x: inset, y: top, width: leftWidth, height: height)
      let rightX = board.maxX + gap
      let rightWidth = width - gap - leftWidth
      let available = max(0, height - gap)
      let actionHeight = min(max(176, controlsHeight), available * 0.48)
      let opponentsHeight = min(fieldHeight, available - actionHeight)
      let fieldY = top + (available - opponentsHeight - actionHeight) / 2
      field = CGRect(x: rightX, y: fieldY, width: rightWidth, height: opponentsHeight)
      controls = CGRect(
        x: rightX, y: field.maxY + gap, width: rightWidth, height: actionHeight)
      cardAspectRatio = height < 500 ? 1.06 : 0.88
      return
    }

    // Leave a usable scroll target for the field even in a short, narrow window.
    let fieldLimit =
      division == nil
      ? max(64, topHeight * 0.44 - header.maxY - 22)
      : max(0, topHeight - header.maxY - 22)
    field = CGRect(
      x: inset, y: header.maxY + 10, width: width, height: min(fieldHeight, fieldLimit))

    let playTop = (division?.maxY ?? field.maxY) + 12
    let playHeight = max(0, bottom - playTop)
    if division != nil {
      let boardWidth = min(width * 0.58, 430)
      board = CGRect(x: inset, y: playTop, width: boardWidth, height: playHeight)
      controls = CGRect(
        x: board.maxX + 12, y: playTop, width: max(0, width - boardWidth - 12),
        height: playHeight)
      cardAspectRatio = 1.06
    } else {
      let actionHeight = min(
        expanded ? max(176, controlsHeight) : controlsHeight, playHeight * 0.45)
      controls = CGRect(x: inset, y: bottom - actionHeight, width: width, height: actionHeight)
      board = CGRect(
        x: inset, y: playTop, width: width,
        height: max(0, controls.minY - playTop - 12))
      cardAspectRatio = expanded && board.height >= 500 ? 0.88 : 1.06
    }
  }
}
