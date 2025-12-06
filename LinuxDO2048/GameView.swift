//
//  GameView.swift
//  LinuxDO2048
//

import AppKit

// 方块数据 - 每个方块有唯一ID用于追踪
struct TileData: Equatable {
  let id: UUID
  let value: Int
  let row: Int
  let col: Int

  static func == (lhs: TileData, rhs: TileData) -> Bool {
    return lhs.id == rhs.id
  }
}

// 动画方块 - 包含移动和状态信息
struct AnimatedTile {
  let id: UUID
  let value: Int
  let toRow: Int
  let toCol: Int
  let fromRow: Int
  let fromCol: Int
  let isNew: Bool  // 新生成的方块
  let isMergedResult: Bool  // 是合并的结果
}

// 合并信息 - 追踪哪些位置的方块合并了
struct MergeInfo {
  let resultRow: Int
  let resultCol: Int
  let source1Row: Int
  let source1Col: Int
  let source2Row: Int
  let source2Col: Int
  let value: Int
}

// 模拟移动的结果
struct MergeResult {
  let board: [[Int]]
  let merges: [MergeInfo]
}

// 绘制方块的数据
struct TileDrawData {
  let value: Int
  let row: CGFloat
  let col: CGFloat
  let scale: CGFloat
  let opacity: CGFloat
  let isMerged: Bool
}

class GameView: NSView {
  // swiftlint:disable:previous type_body_length
  private var board: [[Int]] = Array(repeating: Array(repeating: 0, count: 4), count: 4)
  private var tiles: [TileData] = []  // 当前棋盘上的所有方块
  private var animatingTiles: [AnimatedTile] = []

  private let tileSize: CGFloat = 80
  private let spacing: CGFloat = 10
  private var displayLink: CVDisplayLink?
  private var animationProgress: CGFloat = 0.0
  private var isAnimating = false

  // 预测数据
  private var predictedBoard: [[Int]]?
  private var predictedMerges: [MergeInfo] = []
  private var previousTiles: [TileData] = []
  private var lastMoveDirection: MoveDirection = .noMove

  // 是否启用动画（自动播放时可以关闭以提升速度）
  var animationsEnabled: Bool = true

  override var isFlipped: Bool { true }

  override init(frame frameRect: NSRect) {
    super.init(frame: frameRect)
    setupDisplayLink()
  }

  required init?(coder: NSCoder) {
    super.init(coder: coder)
    setupDisplayLink()
  }

  deinit {
    if let displayLink = displayLink {
      CVDisplayLinkStop(displayLink)
    }
  }

  private func setupDisplayLink() {
    CVDisplayLinkCreateWithActiveCGDisplays(&displayLink)
    if let displayLink = displayLink {
      CVDisplayLinkSetOutputCallback(
        displayLink,
        { (_, _, _, _, _, userInfo) -> CVReturn in
          guard let view = unsafeBitCast(userInfo, to: GameView.self) as GameView? else {
            return kCVReturnSuccess
          }
          DispatchQueue.main.async {
            view.updateAnimation()
          }
          return kCVReturnSuccess
        }, Unmanaged.passUnretained(self).toOpaque())
      CVDisplayLinkStart(displayLink)
    }
  }

  private func updateAnimation() {
    guard isAnimating else { return }

    animationProgress += CGFloat(AppConfig.Animation.gameViewFrameStep)

    if animationProgress >= 1.0 {
      animationProgress = 1.0
      isAnimating = false
      predictedBoard = nil
    }

    needsDisplay = true
  }

  // 在移动前调用，保存当前状态
  func predictMove(direction: MoveDirection) {
    guard animationsEnabled else { return }
    lastMoveDirection = direction
    previousTiles = tiles
    let result = simulateMove(board: board, direction: direction)
    predictedBoard = result.board
    predictedMerges = result.merges
  }

  // 简单模拟移动（不包括新方块生成）
  private func simulateMove(board: [[Int]], direction: MoveDirection) -> MergeResult {
    return BoardEngine.simulateMove(board: board, direction: direction)
  }

  func updateBoard(_ newBoard: [[Int]]) {
    self.board = newBoard

    // 创建新的方块列表
    var newTiles: [TileData] = []
    for row in 0..<4 {
      for col in 0..<4 where newBoard[row][col] != 0 {
        newTiles.append(TileData(id: UUID(), value: newBoard[row][col], row: row, col: col))
      }
    }

    // 如果有预测数据，使用它来创建动画
    if animationsEnabled, let predicted = predictedBoard {
      createAnimations(
        oldTiles: previousTiles,
        predictedBoard: predicted,
        predictedMerges: predictedMerges,
        actualBoard: newBoard,
        newTiles: newTiles
      )
      self.predictedBoard = nil
      self.predictedMerges = []
    }

    tiles = newTiles
    needsDisplay = true
  }

  private func createAnimations(
    oldTiles: [TileData], predictedBoard: [[Int]], predictedMerges: [MergeInfo],
    actualBoard: [[Int]], newTiles: [TileData]
  ) {
    var animated: [AnimatedTile] = []
    var usedOldTiles = Set<UUID>()

    // 第一步：处理合并的方块
    processMergeAnimations(
      merges: predictedMerges, oldTiles: oldTiles,
      animated: &animated, usedOldTiles: &usedOldTiles)

    // 第二步：处理只是移动的方块
    processMoveAnimations(
      predictedBoard: predictedBoard, predictedMerges: predictedMerges, oldTiles: oldTiles,
      animated: &animated, usedOldTiles: &usedOldTiles)

    // 第三步：找出新生成的方块
    processNewTileAnimations(
      actualBoard: actualBoard, predictedBoard: predictedBoard, animated: &animated)

    animatingTiles = animated
    animationProgress = 0.0
    isAnimating = !animated.isEmpty
  }

  private func processMergeAnimations(
    merges: [MergeInfo], oldTiles: [TileData],
    animated: inout [AnimatedTile], usedOldTiles: inout Set<UUID>
  ) {
    for merge in merges {
      guard
        let tile1 = findTileAt(
          row: merge.source1Row, col: merge.source1Col, in: oldTiles, excluding: usedOldTiles),
        let tile2 = findTileAt(
          row: merge.source2Row, col: merge.source2Col, in: oldTiles, excluding: usedOldTiles)
      else { continue }

      usedOldTiles.insert(tile1.id)
      usedOldTiles.insert(tile2.id)

      // 两个方块都移动到合并位置
      animated.append(
        AnimatedTile(
          id: tile1.id, value: tile1.value, toRow: merge.resultRow, toCol: merge.resultCol,
          fromRow: tile1.row, fromCol: tile1.col, isNew: false, isMergedResult: false
        ))
      animated.append(
        AnimatedTile(
          id: tile2.id, value: tile2.value, toRow: merge.resultRow, toCol: merge.resultCol,
          fromRow: tile2.row, fromCol: tile2.col, isNew: false, isMergedResult: false
        ))
      // 合并后的结果方块
      animated.append(
        AnimatedTile(
          id: UUID(), value: merge.value, toRow: merge.resultRow, toCol: merge.resultCol,
          fromRow: merge.resultRow, fromCol: merge.resultCol, isNew: false, isMergedResult: true))
    }
  }

  private func processMoveAnimations(
    predictedBoard: [[Int]], predictedMerges: [MergeInfo], oldTiles: [TileData],
    animated: inout [AnimatedTile], usedOldTiles: inout Set<UUID>
  ) {
    for row in 0..<4 {
      for col in 0..<4 {
        let predictedValue = predictedBoard[row][col]
        guard predictedValue != 0 else { continue }
        guard !predictedMerges.contains(where: { $0.resultRow == row && $0.resultCol == col })
        else { continue }

        let constraint: (TileData) -> Bool = { tile in
          switch self.lastMoveDirection {
          case .upward, .down: return tile.col == col
          case .left, .right: return tile.row == row
          case .noMove: return true
          }
        }

        if let oldTile = findMatchingTile(
          value: predictedValue, in: oldTiles, excluding: usedOldTiles, constraint: constraint) {
          usedOldTiles.insert(oldTile.id)
          animated.append(
            AnimatedTile(
              id: oldTile.id, value: predictedValue, toRow: row, toCol: col,
              fromRow: oldTile.row, fromCol: oldTile.col, isNew: false, isMergedResult: false))
        }
      }
    }
  }

  private func processNewTileAnimations(
    actualBoard: [[Int]], predictedBoard: [[Int]], animated: inout [AnimatedTile]
  ) {
    for row in 0..<4 {
      for col in 0..<4 {
        let actualValue = actualBoard[row][col]
        if actualValue > 0 && predictedBoard[row][col] == 0 {
          animated.append(
            AnimatedTile(
              id: UUID(), value: actualValue, toRow: row, toCol: col,
              fromRow: row, fromCol: col, isNew: true, isMergedResult: false))
        }
      }
    }
  }

  // 在指定位置查找方块
  private func findTileAt(
    row: Int,
    col: Int,
    in tiles: [TileData],
    excluding: Set<UUID>
  ) -> TileData? {
    return tiles.first { $0.row == row && $0.col == col && !excluding.contains($0.id) }
  }

  private func findMatchingTile(
    value: Int,
    in tiles: [TileData],
    excluding: Set<UUID>,
    constraint: (TileData) -> Bool
  ) -> TileData? {
    return tiles.first { $0.value == value && !excluding.contains($0.id) && constraint($0) }
  }

  // swiftlint:disable:next function_body_length cyclomatic_complexity
  override func draw(_ dirtyRect: NSRect) {
    super.draw(dirtyRect)

    guard let context = NSGraphicsContext.current?.cgContext else { return }

    // Background
    context.setFillColor(CGColor(red: 0.73, green: 0.67, blue: 0.63, alpha: 1.0))
    context.fill(bounds)

    // 绘制空格子背景
    for row in 0..<4 {
      for col in 0..<4 {
        let posX = spacing + CGFloat(col) * (tileSize + spacing)
        let posY = spacing + CGFloat(row) * (tileSize + spacing)
        let rect = NSRect(x: posX, y: posY, width: tileSize, height: tileSize)

        context.setFillColor(CGColor(red: 0.80, green: 0.76, blue: 0.71, alpha: 0.6))
        let path = CGPath(roundedRect: rect, cornerWidth: 5, cornerHeight: 5, transform: nil)
        context.addPath(path)
        context.fillPath()
      }
    }

    // 绘制方块
    let tilesToDraw: [TileDrawData]

    if isAnimating && !animatingTiles.isEmpty {
      let progress = easeOutQuad(animationProgress)
      tilesToDraw = animatingTiles.map { tile in
        if tile.isNew {
          // 新方块：在原地从小到大
          return TileDrawData(
            value: tile.value, row: CGFloat(tile.toRow), col: CGFloat(tile.toCol),
            scale: progress, opacity: 1.0, isMerged: false
          )
        } else if tile.isMergedResult {
          // 合并结果方块：在目标位置，从小到大弹出，渐显
          let scale: CGFloat = 1.0 + 0.2 * sin(progress * .pi)
          return TileDrawData(
            value: tile.value, row: CGFloat(tile.toRow), col: CGFloat(tile.toCol),
            scale: scale, opacity: progress, isMerged: true
          )
        } else {
          // 移动的方块：从起点到终点
          let currentRow =
            CGFloat(tile.fromRow) + (CGFloat(tile.toRow) - CGFloat(tile.fromRow)) * progress
          let currentCol =
            CGFloat(tile.fromCol) + (CGFloat(tile.toCol) - CGFloat(tile.fromCol)) * progress

          // 检查这个方块是否正在参与合并（移动到目标但不是合并结果）
          let isMovingToMerge = tile.fromRow != tile.toRow || tile.fromCol != tile.toCol
          let opacity: CGFloat = isMovingToMerge ? (1.0 - progress * 0.5) : 1.0

          return TileDrawData(
            value: tile.value, row: currentRow, col: currentCol,
            scale: 1.0, opacity: opacity, isMerged: false
          )
        }
      }
    } else {
      tilesToDraw = tiles.map { tile in
        TileDrawData(
          value: tile.value, row: CGFloat(tile.row), col: CGFloat(tile.col), scale: 1.0,
          opacity: 1.0, isMerged: false)
      }
    }

    for tileData in tilesToDraw {
      let posX = spacing + tileData.col * (tileSize + spacing)
      let posY = spacing + tileData.row * (tileSize + spacing)

      let scaledSize = tileSize * tileData.scale
      let tileOffset = (tileSize - scaledSize) / 2
      let rect = NSRect(
        x: posX + tileOffset, y: posY + tileOffset, width: scaledSize, height: scaledSize)

      // 应用透明度
      context.saveGState()
      context.setAlpha(tileData.opacity)

      let color = colorForValue(tileData.value)
      context.setFillColor(color)
      let path = CGPath(roundedRect: rect, cornerWidth: 5, cornerHeight: 5, transform: nil)
      context.addPath(path)
      context.fillPath()

      // 文字
      let text = "\(tileData.value)"
      let textColor =
        tileData.value <= 4
        ? CGColor(red: 0.47, green: 0.43, blue: 0.40, alpha: tileData.opacity)
        : CGColor(red: 0.98, green: 0.97, blue: 0.94, alpha: tileData.opacity)
      let fontSize: CGFloat = tileData.value < 100 ? 32 : (tileData.value < 1000 ? 28 : 24)

      let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: fontSize * tileData.scale),
        .foregroundColor: NSColor(cgColor: textColor) ?? NSColor.white,
      ]

      let attributedString = NSAttributedString(string: text, attributes: attributes)
      let textSize = attributedString.size()
      let textRect = NSRect(
        x: posX + (tileSize - textSize.width) / 2,
        y: posY + (tileSize - textSize.height) / 2,
        width: textSize.width,
        height: textSize.height
      )
      attributedString.draw(in: textRect)

      // 恢复透明度
      context.restoreGState()
    }
  }

  private func easeOutQuad(_ progress: CGFloat) -> CGFloat {
    return progress * (2.0 - progress)
  }

  private func colorForValue(_ value: Int) -> CGColor {
    switch value {
    case 0: return CGColor(red: 0.80, green: 0.76, blue: 0.71, alpha: 1.0)
    case 2: return CGColor(red: 0.93, green: 0.89, blue: 0.85, alpha: 1.0)
    case 4: return CGColor(red: 0.93, green: 0.88, blue: 0.78, alpha: 1.0)
    case 8: return CGColor(red: 0.95, green: 0.69, blue: 0.47, alpha: 1.0)
    case 16: return CGColor(red: 0.96, green: 0.58, blue: 0.39, alpha: 1.0)
    case 32: return CGColor(red: 0.96, green: 0.49, blue: 0.37, alpha: 1.0)
    case 64: return CGColor(red: 0.96, green: 0.37, blue: 0.23, alpha: 1.0)
    case 128: return CGColor(red: 0.93, green: 0.81, blue: 0.45, alpha: 1.0)
    case 256: return CGColor(red: 0.93, green: 0.80, blue: 0.38, alpha: 1.0)
    case 512: return CGColor(red: 0.93, green: 0.78, blue: 0.31, alpha: 1.0)
    case 1024: return CGColor(red: 0.93, green: 0.77, blue: 0.25, alpha: 1.0)
    case 2048: return CGColor(red: 0.93, green: 0.76, blue: 0.18, alpha: 1.0)
    case 4096: return CGColor(red: 0.94, green: 0.23, blue: 0.23, alpha: 1.0)  // 红色
    case 8192: return CGColor(red: 0.85, green: 0.11, blue: 0.28, alpha: 1.0)  // 深红色
    case 16384: return CGColor(red: 0.58, green: 0.15, blue: 0.69, alpha: 1.0)  // 紫色
    case 32768: return CGColor(red: 0.36, green: 0.21, blue: 0.71, alpha: 1.0)  // 深紫色
    case 65536: return CGColor(red: 0.13, green: 0.29, blue: 0.73, alpha: 1.0)  // 蓝色
    case 131072: return CGColor(red: 0.09, green: 0.46, blue: 0.82, alpha: 1.0)  // 亮蓝色
    default: return CGColor(red: 0.24, green: 0.22, blue: 0.20, alpha: 1.0)  // 黑色（超高数值）
    }
  }
}
