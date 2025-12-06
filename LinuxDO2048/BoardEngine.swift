//
//  BoardEngine.swift
//  LinuxDO2048
//
//  公共 2048 棋盘逻辑:
//  - GameView 动画预测
//  - GameDebugManager 调试分析
//  - AIPlayer 搜索模拟
//

import Foundation

struct BoardEngine {

  /// 完整模拟一次移动，返回新棋盘以及合并信息
  static func simulateMove(board: [[Int]], direction: MoveDirection) -> MergeResult {
    // swiftlint:disable:previous cyclomatic_complexity function_body_length
    var newBoard = Array(repeating: Array(repeating: 0, count: 4), count: 4)
    var merges: [MergeInfo] = []

    switch direction {
    case .upward:
      for col in 0..<4 {
        let originalPositions = (0..<4).compactMap { row in
          board[row][col] != 0 ? row : nil
        }
        let values = originalPositions.map { board[$0][col] }
        let (mergedValues, mergePairs) = mergeValuesWithTracking(values)

        for (index, value) in mergedValues.enumerated() {
          newBoard[index][col] = value
        }

        for (resultIndex, source1Index, source2Index) in mergePairs {
          merges.append(
            MergeInfo(
              resultRow: resultIndex, resultCol: col,
              source1Row: originalPositions[source1Index], source1Col: col,
              source2Row: originalPositions[source2Index], source2Col: col,
              value: mergedValues[resultIndex]
            ))
        }
      }

    case .down:
      for col in 0..<4 {
        let originalPositions = (0..<4).reversed().compactMap { row in
          board[row][col] != 0 ? row : nil
        }
        let values = originalPositions.map { board[$0][col] }
        let (mergedValues, mergePairs) = mergeValuesWithTracking(values)

        for (index, value) in mergedValues.enumerated() {
          newBoard[3 - index][col] = value
        }

        for (resultIndex, source1Index, source2Index) in mergePairs {
          merges.append(
            MergeInfo(
              resultRow: 3 - resultIndex, resultCol: col,
              source1Row: originalPositions[source1Index], source1Col: col,
              source2Row: originalPositions[source2Index], source2Col: col,
              value: mergedValues[resultIndex]
            ))
        }
      }

    case .left:
      for row in 0..<4 {
        let originalPositions = (0..<4).compactMap { col in
          board[row][col] != 0 ? col : nil
        }
        let values = originalPositions.map { board[row][$0] }
        let (mergedValues, mergePairs) = mergeValuesWithTracking(values)

        for (index, value) in mergedValues.enumerated() {
          newBoard[row][index] = value
        }

        for (resultIndex, source1Index, source2Index) in mergePairs {
          merges.append(
            MergeInfo(
              resultRow: row, resultCol: resultIndex,
              source1Row: row, source1Col: originalPositions[source1Index],
              source2Row: row, source2Col: originalPositions[source2Index],
              value: mergedValues[resultIndex]
            ))
        }
      }

    case .right:
      for row in 0..<4 {
        let originalPositions = (0..<4).reversed().compactMap { col in
          board[row][col] != 0 ? col : nil
        }
        let values = originalPositions.map { board[row][$0] }
        let (mergedValues, mergePairs) = mergeValuesWithTracking(values)

        for (index, value) in mergedValues.enumerated() {
          newBoard[row][3 - index] = value
        }

        for (resultIndex, source1Index, source2Index) in mergePairs {
          merges.append(
            MergeInfo(
              resultRow: row, resultCol: 3 - resultIndex,
              source1Row: row, source1Col: originalPositions[source1Index],
              source2Row: row, source2Col: originalPositions[source2Index],
              value: mergedValues[resultIndex]
            ))
        }
      }

    case .noMove:
      return MergeResult(board: board, merges: [])
    }

    return MergeResult(board: newBoard, merges: merges)
  }

  /// 简化版：只关心是否移动 + 新棋盘（供 AI 使用）
  static func simulateMoveSimple(
    board: [[Int]],
    direction: MoveDirection
  ) -> (moved: Bool, board: [[Int]]) {
    let result = simulateMove(board: board, direction: direction)
    let moved = result.board != board
    return (moved, result.board)
  }

  /// 合并一维数组并追踪合并对 (结果索引, 源1索引, 源2索引)
  private static func mergeValuesWithTracking(_ values: [Int]) -> ([Int], [(Int, Int, Int)]) {
    // swiftlint:disable:previous large_tuple
    var result: [Int] = []
    // swiftlint:disable:next large_tuple
    var mergePairs: [(Int, Int, Int)] = []
    var idx = 0
    var resultIndex = 0

    while idx < values.count {
      if idx + 1 < values.count && values[idx] == values[idx + 1] {
        result.append(values[idx] * 2)
        mergePairs.append((resultIndex, idx, idx + 1))
        idx += 2
      } else {
        result.append(values[idx])
        idx += 1
      }
      resultIndex += 1
    }
    return (result, mergePairs)
  }
}
