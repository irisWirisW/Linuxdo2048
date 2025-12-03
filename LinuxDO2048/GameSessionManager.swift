//
//  GameSessionManager.swift
//  LinuxDO2048
//
//  负责游戏会话、WebSocket、AI 自动播放、数据采集等业务逻辑，
//  ViewController 只负责 UI 展示和用户交互。
//

import Foundation

protocol GameSessionManagerDelegate: AnyObject {
  func gameSessionManager(
    _ manager: GameSessionManager,
    didUpdateGameState state: GameState,
    spawnStats: (two: Int, four: Int, total: Int)?
  )

  func gameSessionManagerDidDisconnect(_ manager: GameSessionManager, error: Error?)
}

final class GameSessionManager: NSObject {

  weak var delegate: GameSessionManagerDelegate?

  private let webSocketManager = WebSocketManager()
  private let aiPlayer = AIPlayer()

  private(set) var currentGameState: GameState?
  private(set) var isAutoPlaying: Bool = false

  private struct PendingMove {
    let boardBefore: [[Int]]
    let scoreBefore: Int
    let direction: moveDirection
    let isAutoPlay: Bool
    let timestamp: TimeInterval
  }

  private var pendingMove: PendingMove?

  override init() {
    super.init()
    webSocketManager.delegate = self
  }

  // MARK: - Public API

  func connect(token: String, cookie: String?) {
    webSocketManager.connect(token: token, cookie: cookie)
  }

  func disconnect() {
    stopAutoPlay()
    webSocketManager.disconnect()
  }

  func startNewGame() {
    webSocketManager.startNewGame()
  }

  func handleUserMove(direction: moveDirection) {
    guard direction != .noMove, let state = currentGameState, !state.gameOver else {
      return
    }

    pendingMove = PendingMove(
      boardBefore: state.board,
      scoreBefore: state.score,
      direction: direction,
      isAutoPlay: false,
      timestamp: Date().timeIntervalSince1970
    )

    webSocketManager.sendMove(direction: direction)
  }

  /// 切换自动播放状态，返回切换后的状态
  @discardableResult
  func toggleAutoPlay() -> Bool {
    isAutoPlaying.toggle()
    if isAutoPlaying {
      runAutoPlayStep()
    } else {
      stopAutoPlay()
    }
    return isAutoPlaying
  }

  // MARK: - Auto Play

  private func runAutoPlayStep() {
    guard isAutoPlaying, let gameState = currentGameState, !gameState.gameOver else {
      return
    }

    // 在后台线程计算最佳移动，以免阻塞 UI
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      guard let self = self else { return }

      let bestMove = self.aiPlayer.getBestMove(board: gameState.board)

      DispatchQueue.main.async {
        guard self.isAutoPlaying else { return }

        if bestMove != .noMove {
          self.pendingMove = PendingMove(
            boardBefore: gameState.board,
            scoreBefore: gameState.score,
            direction: bestMove,
            isAutoPlay: true,
            timestamp: Date().timeIntervalSince1970
          )
          self.webSocketManager.sendMove(direction: bestMove)
        } else {
          // AI 找不到可行移动时，停止自动播放
          self.stopAutoPlay()
        }
      }
    }
  }

  private func stopAutoPlay() {
    isAutoPlaying = false
  }
}

// MARK: - WebSocketManagerDelegate

extension GameSessionManager: WebSocketManagerDelegate {

  func didReceiveGameState(_ gameState: GameState) {
    currentGameState = gameState

    // 如果有挂起的移动，将其记录到 Analytics
    var spawnStats: (two: Int, four: Int, total: Int)?

    if let move = pendingMove {
      pendingMove = nil

      GameAnalyticsManager.shared.recordStep(
        boardBefore: move.boardBefore,
        scoreBefore: move.scoreBefore,
        direction: move.direction,
        isAutoPlay: move.isAutoPlay,
        timestamp: move.timestamp,
        newState: gameState
      )

      let stats = GameAnalyticsManager.shared.currentSpawnStats()
      spawnStats = stats
    }

    delegate?.gameSessionManager(self, didUpdateGameState: gameState, spawnStats: spawnStats)

    // 自动播放逻辑：继续下一步或在 Game Over 后重开
    if isAutoPlaying {
      if gameState.gameOver {
        DispatchQueue.main.asyncAfter(
          deadline: .now() + AppConfig.Animation.autoPlayRestartDelay
        ) { [weak self] in
          guard let self = self, self.isAutoPlaying else { return }
          self.startNewGame()
        }
      } else {
        DispatchQueue.main.asyncAfter(
          deadline: .now() + AppConfig.Animation.autoPlayStepDelay
        ) { [weak self] in
          self?.runAutoPlayStep()
        }
      }
    }
  }

  func didDisconnect(error: Error?) {
    stopAutoPlay()
    delegate?.gameSessionManagerDidDisconnect(self, error: error)
  }
}

