//
//  GameDebugManager.swift
//  LinuxDO2048
//

import Foundation

// 方块移动信息
struct TileMovement {
  let value: Int
  let fromRow: Int
  let fromCol: Int
  let toRow: Int
  let toCol: Int
  let isPartOfMerge: Bool  // 是否参与合并
}

// 移动分析结果
struct MoveAnalysis {
  let direction: String
  let originalBoard: [[Int]]
  let resultBoard: [[Int]]
  let movements: [TileMovement]
  let merges: [MergeInfo]
  let newTilePositions: [(row: Int, col: Int)]
}

class GameDebugManager {
  private var currentBoard: [[Int]] = []

  // 捕获当前棋盘状态
  func captureState(_ board: [[Int]]) {
    currentBoard = board
  }

  // 分析移动
  func analyzeMove(direction: String) -> MoveAnalysis {
    guard !currentBoard.isEmpty else {
      return MoveAnalysis(
        direction: direction,
        originalBoard: [],
        resultBoard: [],
        movements: [],
        merges: [],
        newTilePositions: []
      )
    }

    // 使用相同的模拟函数
    let result = simulateMove(board: currentBoard, direction: direction)

    // 追踪每个方块的移动
    var movements: [TileMovement] = []
    
    // 记录合并的位置
    var mergePositions = Set<String>()
    for merge in result.merges {
      mergePositions.insert("\(merge.source1Row),\(merge.source1Col)")
      mergePositions.insert("\(merge.source2Row),\(merge.source2Col)")
    }

    // 分析移动（不包括合并）
    for row in 0..<4 {
      for col in 0..<4 {
        let originalValue = currentBoard[row][col]
        if originalValue == 0 { continue }

        let posKey = "\(row),\(col)"
        let isPartOfMerge = mergePositions.contains(posKey)

        // 找到这个方块移动到哪里了
        if let targetPos = findTargetPosition(
          value: originalValue,
          fromRow: row,
          fromCol: col,
          resultBoard: result.board,
          merges: result.merges,
          isPartOfMerge: isPartOfMerge
        ) {
          movements.append(
            TileMovement(
              value: originalValue,
              fromRow: row,
              fromCol: col,
              toRow: targetPos.row,
              toCol: targetPos.col,
              isPartOfMerge: isPartOfMerge
            ))
        }
      }
    }

    return MoveAnalysis(
      direction: direction,
      originalBoard: currentBoard,
      resultBoard: result.board,
      movements: movements,
      merges: result.merges,
      newTilePositions: []
    )
  }

  // 查找方块的目标位置
  private func findTargetPosition(
    value: Int,
    fromRow: Int,
    fromCol: Int,
    resultBoard: [[Int]],
    merges: [MergeInfo],
    isPartOfMerge: Bool
  ) -> (row: Int, col: Int)? {
    
    if isPartOfMerge {
      // 如果是合并的一部分，找到合并的目标位置
      for merge in merges {
        if (merge.source1Row == fromRow && merge.source1Col == fromCol) ||
           (merge.source2Row == fromRow && merge.source2Col == fromCol) {
          return (merge.resultRow, merge.resultCol)
        }
      }
    }
    
    return nil
  }

  // 打印分析结果
  func printAnalysis(_ analysis: MoveAnalysis) {
    let directionArrow = getDirectionArrow(analysis.direction)
    
    print("\n┌─────────────────────────────────────────────────────┐")
    print("│  移动方向: \(analysis.direction) \(directionArrow)")
    print("├─────────────────────────────────────────────────────┤")
    print("│  原始棋盘:")
    printBoard(analysis.originalBoard, prefix: "│   ")
    print("├─────────────────────────────────────────────────────┤")
    print("│  结果棋盘:")
    printBoard(analysis.resultBoard, prefix: "│   ")
    print("├─────────────────────────────────────────────────────┤")
    
    if !analysis.movements.isEmpty {
      print("│  方块移动详情:")
      for movement in analysis.movements {
        let moveType = movement.isPartOfMerge ? "参与合并 ⚡" : "移动"
        let moved = movement.fromRow != movement.toRow || movement.fromCol != movement.toCol
        
        if moved {
          print(
            "│   ✦ [\(movement.value)] (\(movement.fromRow),\(movement.fromCol)) → (\(movement.toRow),\(movement.toCol)) \(moveType)"
          )
        }
      }
    } else {
      print("│   (无方块移动)")
    }
    
    if !analysis.merges.isEmpty {
      print("│")
      print("│  合并详情:")
      for merge in analysis.merges {
        let sourceValue = merge.value / 2
        print(
          "│   🔀 (\(merge.source1Row),\(merge.source1Col)) + (\(merge.source2Row),\(merge.source2Col)): \(sourceValue) + \(sourceValue) = \(merge.value)"
        )
      }
    }
    
    print("└─────────────────────────────────────────────────────┘\n")
  }

  // 打印棋盘
  private func printBoard(_ board: [[Int]], prefix: String) {
    for row in board {
      let rowStr = row.map { value in
        if value == 0 {
          return "   ."
        } else {
          return String(format: "%4d", value)
        }
      }.joined()
      print("\(prefix)\(rowStr)")
    }
  }

  // 获取方向箭头
  private func getDirectionArrow(_ direction: String) -> String {
    switch direction {
    case "up": return "⬆️"
    case "down": return "⬇️"
    case "left": return "⬅️"
    case "right": return "➡️"
    default: return "❓"
    }
  }

  // 模拟移动（使用 BoardEngine，与 GameView/AI 保持一致）
  private func simulateMove(board: [[Int]], direction: String) -> MergeResult {
    let dir: moveDirection
    switch direction {
    case "up": dir = .up
    case "down": dir = .down
    case "left": dir = .left
    case "right": dir = .right
    default: dir = .noMove
    }
    return BoardEngine.simulateMove(board: board, direction: dir)
  }

  // 便捷方法：分析并立即打印
  func analyzeAndPrint(direction: String) {
    let analysis = analyzeMove(direction: direction)
    printAnalysis(analysis)
  }
}

enum moveDirection: String, Codable {
  case left = "left"
  case right = "right"
  case up = "up"
  case down = "down"
  case noMove = ""
}
