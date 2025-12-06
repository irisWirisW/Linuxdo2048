//
//  GameAnalyticsManager.swift
//  LinuxDO2048
//
//  收集对局数据，用于统计 2/4 出现概率以及后续 AI 训练。
//

import Compression
import Foundation

struct SpawnStats {
  let two: Int
  let four: Int
  let total: Int
}

struct GameStepLog: Codable {
  let stepIndex: Int
  let timestamp: TimeInterval
  let boardBefore: [[Int]]
  let boardAfter: [[Int]]
  let action: String
  let scoreBefore: Int
  let scoreAfter: Int
  let reward: Int
  let newTileRow: Int?
  let newTileCol: Int?
  let newTileValue: Int?
  let isAutoPlay: Bool
  let done: Bool
}

struct GameSessionLog: Codable {
  let gameId: String
  let startTime: TimeInterval
  let endTime: TimeInterval
  let finalScore: Int
  let maxTile: Int
  let victory: Bool
  let totalSteps: Int
  let totalNewTiles: Int
  let count2: Int
  let count4: Int
  let steps: [GameStepLog]
}

final class GameAnalyticsManager {

  static let shared = GameAnalyticsManager()

  private init() {}

  private var currentGameId: String?
  private var sessionStartTime: TimeInterval = 0
  private var steps: [GameStepLog] = []
  private var stepCounter: Int = 0

  private var count2: Int = 0
  private var count4: Int = 0
  private var totalNewTiles: Int = 0

  private var lastStepEndedGame: Bool = false

  // 当前对局的 2/4 统计
  func currentSpawnStats() -> SpawnStats {
    return SpawnStats(two: count2, four: count4, total: totalNewTiles)
  }

  private func ensureSessionStarted(at time: TimeInterval) {
    if currentGameId == nil || lastStepEndedGame {
      currentGameId = UUID().uuidString
      sessionStartTime = time
      steps = []
      stepCounter = 0
      count2 = 0
      count4 = 0
      totalNewTiles = 0
      lastStepEndedGame = false
    }
  }

  // swiftlint:disable:next function_parameter_count function_body_length
  func recordStep(
    boardBefore: [[Int]],
    scoreBefore: Int,
    direction: MoveDirection,
    isAutoPlay: Bool,
    timestamp: TimeInterval,
    newState: GameState
  ) {
    ensureSessionStarted(at: timestamp)

    // 使用 BoardEngine 预测移动结果（不含新块）
    let simulated = BoardEngine.simulateMove(
      board: boardBefore,
      direction: direction
    ).board

    var newRow: Int?
    var newCol: Int?
    var newValue: Int?

    for row in 0..<4 {
      for col in 0..<4 {
        let beforeVal = simulated[row][col]
        let afterVal = newState.board[row][col]
        if beforeVal != afterVal {
          if beforeVal == 0 && afterVal > 0 {
            // 认为是在这里生成了新块
            newRow = row
            newCol = col
            newValue = afterVal
          }
        }
      }
    }

    if let value = newValue {
      totalNewTiles += 1
      if value == 2 {
        count2 += 1
      } else if value == 4 {
        count4 += 1
      }
    }

    stepCounter += 1
    let reward = newState.score - scoreBefore

    let step = GameStepLog(
      stepIndex: stepCounter,
      timestamp: timestamp,
      boardBefore: boardBefore,
      boardAfter: newState.board,
      action: direction.rawValue,
      scoreBefore: scoreBefore,
      scoreAfter: newState.score,
      reward: reward,
      newTileRow: newRow,
      newTileCol: newCol,
      newTileValue: newValue,
      isAutoPlay: isAutoPlay,
      done: newState.gameOver
    )

    steps.append(step)
    lastStepEndedGame = newState.gameOver

    if newState.gameOver {
      finalizeSession(finalState: newState, timestamp: timestamp)
    }
  }

  private func finalizeSession(finalState: GameState, timestamp: TimeInterval) {
    guard let gameId = currentGameId else { return }

    let maxTile = finalState.board.flatMap { $0 }.max() ?? 0
    let session = GameSessionLog(
      gameId: gameId,
      startTime: sessionStartTime,
      endTime: timestamp,
      finalScore: finalState.score,
      maxTile: maxTile,
      victory: finalState.victory,
      totalSteps: steps.count,
      totalNewTiles: totalNewTiles,
      count2: count2,
      count4: count4,
      steps: steps
    )

    appendSessionToDisk(session)

    // 保留统计供 UI 展示，但重置会在下一次 ensureSessionStarted 中完成
    currentGameId = nil
  }

  private func analyticsDirectory() -> URL? {
    let fileManager = FileManager.default
    guard
      let base = fileManager.urls(
        for: .applicationSupportDirectory,
        in: .userDomainMask
      ).first
    else {
      return nil
    }
    let dir = base.appendingPathComponent(
      AppConfig.Analytics.directoryName,
      isDirectory: true
    )
    if !fileManager.fileExists(atPath: dir.path) {
      try? fileManager.createDirectory(
        at: dir,
        withIntermediateDirectories: true,
        attributes: nil
      )
    }
    return dir
  }

  private func appendSessionToDisk(_ session: GameSessionLog) {
    guard let dir = analyticsDirectory() else { return }
    let fileURL = dir.appendingPathComponent(AppConfig.Analytics.binaryFileName)

    let encoder = JSONEncoder()
    encoder.outputFormatting = []
    guard let jsonData = try? encoder.encode(session) else { return }

    // 使用 LZFSE 压缩 JSON 数据（如果失败则退回未压缩 JSON）
    let compressedData = lzfseCompress(jsonData) ?? jsonData

    // 简单的记录格式：
    // [4 字节小端长度][压缩数据]
    var lengthLE = UInt32(compressedData.count).littleEndian
    let header = Data(bytes: &lengthLE, count: MemoryLayout<UInt32>.size)
    var record = Data()
    record.append(header)
    record.append(compressedData)

    let fileManager = FileManager.default
    if fileManager.fileExists(atPath: fileURL.path) {
      if let handle = try? FileHandle(forWritingTo: fileURL) {
        defer { try? handle.close() }
        do {
          try handle.seekToEnd()
          try handle.write(contentsOf: record)
        } catch {
          // ignore write error
        }
      }
    } else {
      do {
        try record.write(to: fileURL, options: .atomic)
      } catch {
        // ignore write error
      }
    }
  }

  /// 使用 Compression 框架进行 LZFSE 压缩的辅助方法
  private func lzfseCompress(_ data: Data) -> Data? {
    guard !data.isEmpty else { return data }

    return data.withUnsafeBytes { (srcBuffer: UnsafeRawBufferPointer) -> Data? in
      guard
        let srcBase = srcBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self)
      else {
        return nil
      }

      // 目标缓冲区长度至少为源长度；如果返回 0 说明压缩失败
      let destBuffer = UnsafeMutablePointer<UInt8>.allocate(
        capacity: data.count
      )
      defer { destBuffer.deallocate() }

      let compressedSize = compression_encode_buffer(
        destBuffer,
        data.count,
        srcBase,
        data.count,
        nil,
        COMPRESSION_LZFSE
      )

      guard compressedSize > 0 else {
        return nil
      }

      return Data(bytes: destBuffer, count: compressedSize)
    }
  }
}
