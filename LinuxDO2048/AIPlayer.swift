//
//  AIPlayer.swift
//  LinuxDO2048
//
//  Created by AI on 2025/12/03.
//

import Foundation

class AIPlayer: AI2048Protocol {
  private let maxDepth = AppConfig.AIConfig.maxSearchDepth
  private let prob2 = 0.9
  private let prob4 = 0.1

  // 权重参数
  private let emptyWeight: Double = 270.0
  private let monotonicityWeight: Double = 47.0
  private let smoothWeight: Double = 0.1
  private let maxTileWeight: Double = 1.0

  func getBestMove(board: [[Int]]) -> MoveDirection {
    var bestScore = -Double.infinity
    var bestMove: MoveDirection = .noMove

    let moves: [MoveDirection] = [.upward, .down, .left, .right]

    for move in moves {
      let result = BoardEngine.simulateMoveSimple(board: board, direction: move)
      if result.moved {
        let score = expectimax(board: result.board, depth: maxDepth, isPlayerTurn: false)
        if score > bestScore {
          bestScore = score
          bestMove = move
        }
      }
    }

    return bestMove
  }

  private func expectimax(board: [[Int]], depth: Int, isPlayerTurn: Bool) -> Double {
    if depth == 0 {
      return evaluate(board: board)
    }

    if isPlayerTurn {
      var bestScore = -Double.infinity
      let moves: [MoveDirection] = [.upward, .down, .left, .right]
      var canMove = false

      for move in moves {
        let result = BoardEngine.simulateMoveSimple(board: board, direction: move)
        if result.moved {
          canMove = true
          let score = expectimax(board: result.board, depth: depth - 1, isPlayerTurn: false)
          bestScore = max(bestScore, score)
        }
      }

      // 如果没有合法移动，返回极小值
      return canMove ? bestScore : -Double.infinity
    } else {
      // Chance node (random tile generation)
      let emptyCells = getEmptyCells(board: board)
      if emptyCells.isEmpty {
        return expectimax(board: board, depth: depth - 1, isPlayerTurn: true)
      }

      var expectedScore = 0.0
      let weight = 1.0 / Double(emptyCells.count)

      // 为了性能，如果空位太多，只随机取几个样本或者只计算概率最高的
      // 这里我们遍历所有空位，但深度较浅时应该没问题
      for (row, col) in emptyCells {
        // 假设生成2
        var board2 = board
        board2[row][col] = 2
        expectedScore +=
          weight * prob2 * expectimax(board: board2, depth: depth - 1, isPlayerTurn: true)

        // 假设生成4
        var board4 = board
        board4[row][col] = 4
        expectedScore +=
          weight * prob4 * expectimax(board: board4, depth: depth - 1, isPlayerTurn: true)
      }

      return expectedScore
    }
  }

  // 评估函数
  private func evaluate(board: [[Int]]) -> Double {
    let emptyCount = Double(getEmptyCells(board: board).count)
    let smoothness = calculateSmoothness(board: board)
    let monotonicity = calculateMonotonicity(board: board)
    let maxTile = Double(board.flatMap { $0 }.max() ?? 0)

    return emptyWeight * emptyCount + monotonicityWeight * monotonicity + smoothWeight * smoothness
      + maxTileWeight * maxTile
  }

  private func getEmptyCells(board: [[Int]]) -> [(Int, Int)] {
    var cells: [(Int, Int)] = []
    for row in 0..<4 {
      for col in 0..<4 where board[row][col] == 0 {
        cells.append((row, col))
      }
    }
    return cells
  }

  // 计算平滑度（相邻方块值差异越小越好）
  private func calculateSmoothness(board: [[Int]]) -> Double {
    var smoothness = 0.0
    for row in 0..<4 {
      for col in 0..<4 where board[row][col] != 0 {
        let value = Double(log2(Double(board[row][col])))

        // Check right
        if col < 3 && board[row][col + 1] != 0 {
          let rightValue = Double(log2(Double(board[row][col + 1])))
          smoothness -= abs(value - rightValue)
        }

        // Check down
        if row < 3 && board[row + 1][col] != 0 {
          let downValue = Double(log2(Double(board[row + 1][col])))
          smoothness -= abs(value - downValue)
        }
      }
    }
    return smoothness
  }

  // 计算单调性（方块值是否沿某个方向递增/递减）
  private func calculateMonotonicity(board: [[Int]]) -> Double {
    // scores for [left/right, up/down]
    var totals = [0.0, 0.0, 0.0, 0.0]

    // Left/Right direction
    for row in 0..<4 {
      processMonotonicityLine(board: board, isRow: true, index: row, totals: &totals)
    }

    // Up/Down direction
    for col in 0..<4 {
      processMonotonicityLine(board: board, isRow: false, index: col, totals: &totals)
    }

    return max(totals[0], totals[1]) + max(totals[2], totals[3])
  }

  private func processMonotonicityLine(
    board: [[Int]], isRow: Bool, index: Int, totals: inout [Double]
  ) {
    var current = 0
    var next = current + 1
    while next < 4 {
      while next < 4 && getCellValue(board: board, isRow: isRow, index: index, position: next) == 0 {
        next += 1
      }
      if next >= 4 { next -= 1 }

      let currentValue = getCellValue(board: board, isRow: isRow, index: index, position: current)
      let nextValue = getCellValue(board: board, isRow: isRow, index: index, position: next)
      let currentLog = currentValue != 0 ? log2(Double(currentValue)) : 0
      let nextLog = nextValue != 0 ? log2(Double(nextValue)) : 0

      let offset = isRow ? 0 : 2
      if currentLog > nextLog {
        totals[offset] += nextLog - currentLog
      } else if nextLog > currentLog {
        totals[offset + 1] += currentLog - nextLog
      }

      current = next
      next += 1
    }
  }

  private func getCellValue(board: [[Int]], isRow: Bool, index: Int, position: Int) -> Int {
    return isRow ? board[index][position] : board[position][index]
  }
}
