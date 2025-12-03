//
//  WebSocketManager.swift
//  LinuxDO2048
//

import Foundation

protocol WebSocketManagerDelegate: AnyObject {
    func didReceiveGameState(_ gameState: GameState)
    func didDisconnect(error: Error?)
}

class WebSocketManager: NSObject {
    weak var delegate: WebSocketManagerDelegate?
    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?

    func connect(token: String, cookie: String? = nil) {
        guard let url = URL(string: "wss://2048.linux.do/ws?token=\(token)") else {
            return
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 30

        // 添加必要的请求头
        request.setValue("gzip, deflate, br, zstd", forHTTPHeaderField: "Accept-Encoding")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        request.setValue("https://2048.linux.do", forHTTPHeaderField: "Origin")
        request.setValue("no-cache", forHTTPHeaderField: "Pragma")
        request.setValue("permessage-deflate; client_max_window_bits", forHTTPHeaderField: "Sec-WebSocket-Extensions")
        request.setValue("13", forHTTPHeaderField: "Sec-WebSocket-Version")
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")

        // 添加认证Cookie
        if let fullCookie = cookie {
            // 使用完整的Cookie字符串（包含Cloudflare相关的cookie）
            request.setValue(fullCookie, forHTTPHeaderField: "Cookie")
        } else {
            // 仅使用token
            request.setValue("auth_token=\(token)", forHTTPHeaderField: "Cookie")
        }

        print("🔌 Connecting to WebSocket...")
        print("📍 URL: \(url.absoluteString)")
        print("📋 Headers:")
        request.allHTTPHeaderFields?.forEach { key, value in
            print("   \(key): \(value)")
        }

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60

        urlSession = URLSession(configuration: config, delegate: self, delegateQueue: OperationQueue.main)
        webSocketTask = urlSession?.webSocketTask(with: request)
        webSocketTask?.resume()
        receiveMessage()
    }

    func disconnect() {
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
    }

    func sendMove(direction: moveDirection) {
        let moveMessage = MoveMessage(direction: direction)
        guard let jsonData = try? JSONEncoder().encode(moveMessage),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return
        }

        print("📤 Sending move: \(jsonString)")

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
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return
        }

        print("📤 Sending new game request: \(jsonString)")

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
                    print("📥 Received message: \(text)")
                    self?.handleMessage(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        print("📥 Received data as text: \(text)")
                        self?.handleMessage(text)
                    }
                @unknown default:
                    break
                }
                self?.receiveMessage()

            case .failure(let error):
                print("❌ WebSocket receive error: \(error)")
                print("   Error code: \((error as NSError).code)")
                print("   Error domain: \((error as NSError).domain)")
                print("   User info: \((error as NSError).userInfo)")
                self?.delegate?.didDisconnect(error: error)
            }
        }
    }

    private func handleMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let gameMessage = try? JSONDecoder().decode(GameMessage.self, from: data) else {
            print("⚠️ Failed to decode message: \(text)")
            return
        }

        print("✅ Successfully decoded game state")
        self.delegate?.didReceiveGameState(gameMessage.data)
    }
}

extension WebSocketManager: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        print("✅ WebSocket connected successfully!")
        if let proto = `protocol` {
            print("   Protocol: \(proto)")
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        print("🔌 WebSocket disconnected")
        print("   Close code: \(closeCode.rawValue)")
        if let reason = reason, let reasonString = String(data: reason, encoding: .utf8) {
            print("   Reason: \(reasonString)")
        }
        self.delegate?.didDisconnect(error: nil)
    }
}

extension WebSocketManager: URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            print("❌ URLSession task completed with error:")
            print("   Error: \(error.localizedDescription)")
            print("   Code: \((error as NSError).code)")
            print("   Domain: \((error as NSError).domain)")

            if let response = task.response as? HTTPURLResponse {
                print("   HTTP Status: \(response.statusCode)")
                print("   Headers: \(response.allHeaderFields)")
            }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        print("🔐 Received authentication challenge")
        print("   Authentication method: \(challenge.protectionSpace.authenticationMethod)")
        completionHandler(.performDefaultHandling, nil)
    }
}
