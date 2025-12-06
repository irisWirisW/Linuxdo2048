//
//  HTTPAIPlayer.swift
//  LinuxDO2048
//
//  通过 HTTP API 调用外部 Python AI 服务
//

import Foundation

class HTTPAIPlayer: AI2048Protocol {
  private let baseURL: String
  private let timeout: TimeInterval
  private let searchDepth: Int
  private let useTablebase: Bool

  init(
    baseURL: String = AppConfig.AIConfig.httpAPIBaseURL,
    timeout: TimeInterval = AppConfig.AIConfig.httpAPITimeout,
    searchDepth: Int = AppConfig.AIConfig.httpAPISearchDepth,
    useTablebase: Bool = AppConfig.AIConfig.httpAPIUseTablebase
  ) {
    self.baseURL = baseURL
    self.timeout = timeout
    self.searchDepth = searchDepth
    self.useTablebase = useTablebase
  }

  // swiftlint:disable:next function_body_length
  func getBestMove(board: [[Int]]) -> MoveDirection {
    let semaphore = DispatchSemaphore(value: 0)
    var result: MoveDirection = .noMove

    // 构建请求 URL
    guard let url = URL(string: "\(baseURL)/api/next_move") else {
      Logger.error("[HTTPAIPlayer] Invalid URL: \(baseURL)")
      return .noMove
    }

    // 构建请求体
    let requestBody: [String: Any] = [
      "board": board,
      "depth": searchDepth,
      "use_tablebase": useTablebase,
    ]

    guard let jsonData = try? JSONSerialization.data(withJSONObject: requestBody) else {
      Logger.error("[HTTPAIPlayer] Failed to serialize request body")
      return .noMove
    }

    // 创建请求
    var request = URLRequest(url: url, timeoutInterval: timeout)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = jsonData

    // 发送请求
    let task = URLSession.shared.dataTask(with: request) { data, _, error in
      defer { semaphore.signal() }

      if let error = error {
        Logger.error("[HTTPAIPlayer] Request failed: \(error.localizedDescription)")
        return
      }

      guard let data = data else {
        Logger.error("[HTTPAIPlayer] No data received")
        return
      }

      // 解析响应
      guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        Logger.error("[HTTPAIPlayer] Failed to parse response JSON")
        return
      }

      guard let success = json["success"] as? Bool, success else {
        let errorMsg = json["error"] as? String ?? "Unknown error"
        Logger.error("[HTTPAIPlayer] API returned error: \(errorMsg)")
        return
      }

      guard let moveString = json["move"] as? String else {
        Logger.error("[HTTPAIPlayer] Missing 'move' field in response")
        return
      }

      // 将字符串转换为 MoveDirection
      result = self.parseMoveDirection(moveString)

      #if DEBUG
        let source = json["source"] as? String ?? "unknown"
        let nodesEvaluated = json["nodes_evaluated"] as? Int ?? 0
        print(
          "[HTTPAIPlayer] Move: \(moveString), Source: \(source), Nodes: \(nodesEvaluated)")
      #endif
    }

    task.resume()
    semaphore.wait()

    return result
  }

  private func parseMoveDirection(_ move: String) -> MoveDirection {
    switch move.lowercased() {
    case "up": return .upward
    case "down": return .down
    case "left": return .left
    case "right": return .right
    default:
      #if DEBUG
        print("[HTTPAIPlayer] Unknown move direction: \(move)")
      #endif
      return .noMove
    }
  }
}
