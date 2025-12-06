//
//  SmartAI.swift
//  LinuxDO2048
//
//  移植自 2048-AI 项目的 smart_ai.js
//  使用前瞻搜索算法，基于单调性和空位数量评估棋盘质量
//

import Foundation

class SmartAI: AI2048Protocol {
  private let searchDepth: Int
  private let emptyCellWeight: Double = 8.0

  init(searchDepth: Int = 3) {
    self.searchDepth = searchDepth
  }

  /// 获取最佳移动
  func getBestMove(board: [[Int]]) -> MoveDirection {
    let originalQuality = gridQuality(board: board)
    let results = planAhead(board: board, numMoves: searchDepth, originalQuality: originalQuality)
    let bestResult = chooseBestMove(results: results, originalQuality: originalQuality)
    return bestResult.direction
  }

  // MARK: - 搜索结果结构

  private struct SearchResult {
    var quality: Double  // 棋盘质量
    var probability: Double  // 该质量出现的概率
    var qualityLoss: Double  // 质量损失的期望值
    var direction: MoveDirection
  }

  // MARK: - 前瞻搜索

  /// 向前搜索若干步，返回每个方向的最坏情况质量评估
  private func planAhead(board: [[Int]], numMoves: Int, originalQuality: Double) -> [SearchResult?] {
    var results: [SearchResult?] = Array(repeating: nil, count: 4)
    let moves: [MoveDirection] = [.upward, .right, .down, .left]

    for (index, move) in moves.enumerated() {
      results[index] = evaluateMove(
        board: board, direction: move, numMoves: numMoves, originalQuality: originalQuality)
    }

    return results
  }

  /// 评估单个移动方向
  private func evaluateMove(
    board: [[Int]],
    direction: MoveDirection,
    numMoves: Int,
    originalQuality: Double
  ) -> SearchResult? {
    let simulationResult = BoardEngine.simulateMoveSimple(board: board, direction: direction)

    if !simulationResult.moved {
      return nil
    }

    let testBoard = simulationResult.board
    var result = SearchResult(
      quality: -1,
      probability: 1,
      qualityLoss: 0,
      direction: direction
    )

    let cellsToTest = selectCellsToTest(board: testBoard)
    if cellsToTest.isEmpty {
      return nil
    }

    // 在每个可能的位置生成2（简化：只考虑生成2）
    for (row, col) in cellsToTest {
      var testBoard2 = testBoard
      testBoard2[row][col] = 2

      let tileResult = evaluateTileSpawn(
        board: testBoard2, numMoves: numMoves, originalQuality: originalQuality)

      // 取最坏情况（质量最低）
      if result.quality == -1 || tileResult.quality < result.quality {
        result.quality = tileResult.quality
        result.probability = tileResult.probability / Double(cellsToTest.count)
      } else if tileResult.quality == result.quality {
        result.probability += tileResult.probability / Double(cellsToTest.count)
      }

      result.qualityLoss += tileResult.qualityLoss / Double(cellsToTest.count)
    }

    return result
  }

  /// 选择要测试的空位（性能优化：只考虑相邻有方块的位置）
  private func selectCellsToTest(board: [[Int]]) -> [(Int, Int)] {
    let availableCells = getEmptyCells(board: board)
    let adjacentCells = availableCells.filter { cell in
      hasAdjacentTile(board: board, row: cell.0, col: cell.1)
    }
    return adjacentCells.isEmpty ? availableCells : adjacentCells
  }

  private struct TileSpawnEvaluation {
    let quality: Double
    let probability: Double
    let qualityLoss: Double
  }

  /// 评估在特定位置生成方块后的结果
  private func evaluateTileSpawn(
    board: [[Int]],
    numMoves: Int,
    originalQuality: Double
  ) -> TileSpawnEvaluation {
    if numMoves > 1 {
      // 递归搜索
      let subResults = planAhead(
        board: board, numMoves: numMoves - 1, originalQuality: originalQuality)
      let subBestResult = chooseBestMove(results: subResults, originalQuality: originalQuality)
      return TileSpawnEvaluation(
        quality: subBestResult.quality,
        probability: subBestResult.probability,
        qualityLoss: subBestResult.qualityLoss
      )
    } else {
      // 叶子节点，直接评估
      let tileQuality = gridQuality(board: board)
      return TileSpawnEvaluation(
        quality: tileQuality,
        probability: 1,
        qualityLoss: max(originalQuality - tileQuality, 0)
      )
    }
  }

  // MARK: - 选择最佳移动

  /// 选择质量损失最小的移动
  private func chooseBestMove(results: [SearchResult?], originalQuality: Double) -> SearchResult {
    var bestResult: SearchResult?

    for result in results {
      guard let result = result else { continue }

      if bestResult == nil {
        bestResult = result
        continue
      }

      guard let best = bestResult else { continue }

      // 优先选择质量损失最小的
      // 如果损失相同，选择质量最高的
      // 如果质量也相同，选择概率最小的（更保守）
      let isBetterLoss = result.qualityLoss < best.qualityLoss
      let isSameLossBetterQuality =
        result.qualityLoss == best.qualityLoss && result.quality > best.quality
      let isSameQualityLowerProb =
        result.qualityLoss == best.qualityLoss && result.quality == best.quality
        && result.probability < best.probability

      if isBetterLoss || isSameLossBetterQuality || isSameQualityLowerProb {
        bestResult = result
      }
    }

    // 如果没有找到任何有效移动，默认返回向上
    if bestResult == nil {
      bestResult = SearchResult(
        quality: -1,
        probability: 1,
        qualityLoss: originalQuality,
        direction: .upward
      )
    }

    return bestResult!
  }

  // MARK: - 棋盘质量评估

  /// 计算棋盘质量（基于单调性和空位数量）
  private func gridQuality(board: [[Int]]) -> Double {
    let monoScore = calculateMonotonicityScore(board: board)
    let emptyScore = Double(getEmptyCells(board: board).count) * emptyCellWeight
    return monoScore + emptyScore
  }

  /// 计算单调性分数（移植自JS版本的逻辑）
  private func calculateMonotonicityScore(board: [[Int]]) -> Double {
    var monoScore = 0.0

    // 遍历每一列
    for col in 0..<4 {
      var prevValue = -1
      var incScore = 0
      var decScore = 0

      for row in 0..<4 {
        let tileValue = board[row][col]
        incScore += tileValue

        if tileValue <= prevValue || prevValue == -1 {
          decScore += tileValue
          if tileValue < prevValue {
            incScore -= prevValue
          }
        }

        prevValue = tileValue
      }

      monoScore += Double(max(incScore, decScore))
    }

    // 遍历每一行
    for row in 0..<4 {
      var prevValue = -1
      var incScore = 0
      var decScore = 0

      for col in 0..<4 {
        let tileValue = board[row][col]
        incScore += tileValue

        if tileValue <= prevValue || prevValue == -1 {
          decScore += tileValue
          if tileValue < prevValue {
            incScore -= prevValue
          }
        }

        prevValue = tileValue
      }

      monoScore += Double(max(incScore, decScore))
    }

    return monoScore
  }

  // MARK: - 辅助方法

  private func getEmptyCells(board: [[Int]]) -> [(Int, Int)] {
    var cells: [(Int, Int)] = []
    for row in 0..<4 {
      for col in 0..<4 where board[row][col] == 0 {
        cells.append((row, col))
      }
    }
    return cells
  }

  /// 检查某个位置是否有相邻的方块
  private func hasAdjacentTile(board: [[Int]], row: Int, col: Int) -> Bool {
    let directions = [(-1, 0), (1, 0), (0, -1), (0, 1)]

    for direction in directions {
      let newRow = row + direction.0
      let newCol = col + direction.1

      if newRow >= 0 && newRow < 4 && newCol >= 0 && newCol < 4 {
        if board[newRow][newCol] != 0 {
          return true
        }
      }
    }

    return false
  }
}
