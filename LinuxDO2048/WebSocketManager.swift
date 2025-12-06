//
//  WebSocketManager.swift
//  LinuxDO2048
//

import Foundation

protocol WebSocketManagerDelegate: AnyObject {
  func didReceiveGameState(_ gameState: GameState)
  func didReceiveErrorMessage(_ message: String)
  func didDisconnect(error: Error?)
}

class WebSocketManager: NSObject {
  weak var delegate: WebSocketManagerDelegate?
  private var webSocketTask: URLSessionWebSocketTask?
  private var urlSession: URLSession?

  /// Dedicated queue for URLSession delegate callbacks to avoid priority inversion
  private let delegateQueue: OperationQueue = {
    let queue = OperationQueue()
    queue.name = "com.linuxdo2048.websocket.delegate"
    queue.maxConcurrentOperationCount = 1
    queue.qualityOfService = .userInitiated
    return queue
  }()

  func connect(token: String, cookie: String? = nil) {
    guard let url = AppConfig.Network.websocketURL(token: token) else {
      return
    }

    var request = URLRequest(url: url)
    request.timeoutInterval = 30

    // 添加必要的请求头（顺序很重要，模拟真实浏览器）
    request.setValue("gzip, deflate, br", forHTTPHeaderField: "Accept-Encoding")
    request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
    request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
    request.setValue("no-cache", forHTTPHeaderField: "Pragma")
    request.setValue(AppConfig.Network.userAgent, forHTTPHeaderField: "User-Agent")
    request.setValue(AppConfig.Network.origin, forHTTPHeaderField: "Origin")

    // Sec-WebSocket headers (这些通常由系统自动添加，但确保它们存在)
    request.setValue(
      "permessage-deflate; client_max_window_bits", forHTTPHeaderField: "Sec-WebSocket-Extensions")
    request.setValue("13", forHTTPHeaderField: "Sec-WebSocket-Version")

    // 添加 Sec-Fetch headers（Cloudflare 可能会检查这些）
    request.setValue("websocket", forHTTPHeaderField: "Sec-Fetch-Dest")
    request.setValue("websocket", forHTTPHeaderField: "Sec-Fetch-Mode")
    request.setValue("same-origin", forHTTPHeaderField: "Sec-Fetch-Site")

    // 添加认证Cookie
    if let fullCookie = cookie {
      // 使用完整的Cookie字符串（包含Cloudflare相关的cookie）
      request.setValue(fullCookie, forHTTPHeaderField: "Cookie")
    } else {
      // 仅使用token
      request.setValue("auth_token=\(token)", forHTTPHeaderField: "Cookie")
    }

    Logger.network("🔌 Connecting to WebSocket...")
    Logger.network("📍 URL: \(url.absoluteString)")
    Logger.network {
      var lines: [String] = ["📋 Headers:"]
      request.allHTTPHeaderFields?.forEach { key, value in
        lines.append("   \(key): \(value)")
      }
      return lines.joined(separator: "\n")
    }

    let config = URLSessionConfiguration.default
    config.timeoutIntervalForRequest = 30
    config.timeoutIntervalForResource = 60

    urlSession = URLSession(
      configuration: config,
      delegate: self,
      delegateQueue: delegateQueue
    )
    webSocketTask = urlSession?.webSocketTask(with: request)
    webSocketTask?.resume()
    receiveMessage()
  }

  func disconnect() {
    webSocketTask?.cancel(with: .goingAway, reason: nil)
    webSocketTask = nil
  }

  func sendMove(direction: MoveDirection) {
    let moveMessage = MoveMessage(direction: direction)
    guard let jsonData = try? JSONEncoder().encode(moveMessage),
      let jsonString = String(data: jsonData, encoding: .utf8)
    else {
      return
    }

    Logger.network("📤 Sending move: \(jsonString)")

    let message = URLSessionWebSocketTask.Message.string(jsonString)
    webSocketTask?.send(message) { error in
      if let error = error {
        print("❌ Error sending message: \(error)")
      } else {
        print("✅ Move sent successfully")
      }
    }
  }

  func startNewGame() {
    let newGameMessage = NewGameMessage()
    guard let jsonData = try? JSONEncoder().encode(newGameMessage),
      let jsonString = String(data: jsonData, encoding: .utf8)
    else {
      return
    }

    Logger.network("📤 Sending new game request: \(jsonString)")

    let message = URLSessionWebSocketTask.Message.string(jsonString)
    webSocketTask?.send(message) { error in
      if let error = error {
        print("❌ Error sending new game request: \(error)")
      } else {
        print("✅ New game request sent successfully")
      }
    }
  }

  private func receiveMessage() {
    webSocketTask?.receive { [weak self] result in
      switch result {
      case .success(let message):
        switch message {
        case .string(let text):
          Logger.network("📥 Received message: \(text)")
          self?.handleMessage(text)
        case .data(let data):
          if let text = String(data: data, encoding: .utf8) {
            Logger.network("📥 Received data as text: \(text)")
            self?.handleMessage(text)
          }
        @unknown default:
          break
        }
        self?.receiveMessage()

      case .failure(let error):
        let nsError = error as NSError
        Logger.error("❌ WebSocket receive error: \(error)")
        Logger.error("   Error code: \(nsError.code)")
        Logger.error("   Error domain: \(nsError.domain)")
        Logger.error("   User info: \(nsError.userInfo)")

        // 检查是否是 Cloudflare 挑战导致的连接失败
        if nsError.code == -1011 {  // NSURLErrorBadServerResponse
          if let failureReason = nsError.userInfo["_NSURLErrorWebSocketHandshakeFailureReasonKey"]
            as? Int
          {
            Logger.error("   WebSocket Handshake Failure Reason: \(failureReason)")
            if failureReason == 0 {
              Logger.error("⚠️ This appears to be a Cloudflare challenge/bot protection issue")
              Logger.error(
                "   Please ensure your Cookie string includes a valid cf_clearance cookie")
            }
          }
        }

        DispatchQueue.main.async {
          self?.delegate?.didDisconnect(error: error)
        }
      }
    }
  }

  private func handleMessage(_ text: String) {
    guard let data = text.data(using: .utf8) else {
      Logger.error("⚠️ Failed to convert message to data: \(text)")
      return
    }

    // 优先尝试解析为游戏状态消息
    if let gameMessage = try? JSONDecoder().decode(GameMessage.self, from: data) {
      Logger.network("✅ Successfully decoded game state")
      DispatchQueue.main.async {
        self.delegate?.didReceiveGameState(gameMessage.data)
      }
      return
    }

    // 尝试解析为错误消息：{"type":"error","data":{"message":"..."}}
    struct ServerErrorMessage: Codable {
      struct ErrorData: Codable { let message: String }
      let type: String
      let data: ErrorData
    }

    if let errorMsg = try? JSONDecoder().decode(ServerErrorMessage.self, from: data),
      errorMsg.type == "error"
    {
      Logger.network("⚠️ Server error message: \(errorMsg.data.message)")
      DispatchQueue.main.async {
        self.delegate?.didReceiveErrorMessage(errorMsg.data.message)
      }
      return
    }

    // 既不是 game_state 也不是 error，记录解码失败方便排查
    Logger.error("⚠️ Failed to decode message: \(text)")
  }
}

extension WebSocketManager: URLSessionWebSocketDelegate {
  func urlSession(
    _ session: URLSession,
    webSocketTask: URLSessionWebSocketTask,
    didOpenWithProtocol protocol: String?
  ) {
    Logger.network("✅ WebSocket connected successfully!")
    if let proto = `protocol` {
      Logger.network("   Protocol: \(proto)")
    }
  }

  func urlSession(
    _ session: URLSession,
    webSocketTask: URLSessionWebSocketTask,
    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
    reason: Data?
  ) {
    Logger.network("🔌 WebSocket disconnected")
    Logger.network("   Close code: \(closeCode.rawValue)")
    if let reason = reason, let reasonString = String(data: reason, encoding: .utf8) {
      Logger.network("   Reason: \(reasonString)")
    }
    DispatchQueue.main.async {
      self.delegate?.didDisconnect(error: nil)
    }
  }
}

extension WebSocketManager: URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    didCompleteWithError error: Error?
  ) {
    if let error = error {
      Logger.error("❌ URLSession task completed with error:")
      Logger.error("   Error: \(error.localizedDescription)")
      Logger.error("   Code: \((error as NSError).code)")
      Logger.error("   Domain: \((error as NSError).domain)")

      if let response = task.response as? HTTPURLResponse {
        Logger.error("   HTTP Status: \(response.statusCode)")
        Logger.error("   Headers: \(response.allHeaderFields)")
      }
    }
  }

  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    didReceive challenge: URLAuthenticationChallenge,
    completionHandler:
      @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    Logger.network("🔐 Received authentication challenge")
    Logger.network(
      "   Authentication method: \(challenge.protectionSpace.authenticationMethod)"
    )

    // 对于服务器信任验证，接受证书（针对 Cloudflare 的 TLS）
    if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
      let serverTrust = challenge.protectionSpace.serverTrust
    {
      let credential = URLCredential(trust: serverTrust)
      completionHandler(.useCredential, credential)
    } else {
      completionHandler(.performDefaultHandling, nil)
    }
  }
}
