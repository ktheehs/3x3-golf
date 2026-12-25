import Foundation

/// Frames in the table's local coordinate space, clear of the active fold.
struct TablePaneLayout: Equatable {
  let header: CGRect
  let field: CGRect
  let board: CGRect
  let controls: CGRect
  let cardAspectRatio: CGFloat

  init(
    size: CGSize, division: CGRect?, headerHeight: CGFloat, fieldHeight: CGFloat,
    controlsHeight: CGFloat
  ) {
    let narrow = size.width < 600
    let inset: CGFloat = narrow || division != nil ? 14 : 28
    let width = max(0, size.width - 2 * inset)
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
    let topPadding: CGFloat = narrow ? 16 : 28
    header = CGRect(
      x: inset, y: topPadding, width: width,
      height: min(headerHeight, max(0, topHeight * 0.3 - topPadding)))
    field = CGRect(
      x: inset, y: header.maxY + 10, width: width,
      height: min(
        fieldHeight,
        max(
          0,
          topHeight * (division == nil ? 0.44 : 1)
            - header.maxY - 22)))

    let playTop = (division?.maxY ?? field.maxY) + 12
    let playHeight = max(0, bottom - playTop)
    if division != nil {
      let boardWidth = min(width * 0.58, 430)
      board = CGRect(x: inset, y: playTop, width: boardWidth, height: playHeight)
      controls = CGRect(
        x: board.maxX + 12, y: playTop, width: max(0, width - boardWidth - 12),
        height: playHeight)
      cardAspectRatio = 1.06
    } else if narrow {
      let actionHeight = min(controlsHeight, playHeight * 0.45)
      controls = CGRect(x: inset, y: bottom - actionHeight, width: width, height: actionHeight)
      board = CGRect(
        x: inset, y: playTop, width: width,
        height: max(0, controls.minY - playTop - 12))
      cardAspectRatio = 1.06
    } else {
      let boardWidth = min(width * 0.62, max(310, (playHeight - 66) * 0.88), 540)
      let controlsWidth = min(360, max(0, width - boardWidth - 24))
      let left = inset + (width - boardWidth - 24 - controlsWidth) / 2
      board = CGRect(x: left, y: playTop, width: boardWidth, height: playHeight)
      controls = CGRect(x: board.maxX + 24, y: playTop, width: controlsWidth, height: playHeight)
      cardAspectRatio = 0.88
    }
  }
}
