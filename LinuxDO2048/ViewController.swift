//
//  ViewController.swift
//  LinuxDO2048
//

import Cocoa
import SnapKit
import GlyphixTextFx

class ViewController: NSViewController {

  private let webSocketManager = WebSocketManager()

  private lazy var tokenLabel: NSTextField = {
    let label = NSTextField(labelWithString: "Token:")
    return label
  }()

  private lazy var tokenTextField: NSTextField = {
    let textField = ShortcutTextField(frame: .zero)
    textField.placeholderString = "Enter JWT token"
    if let savedToken = UserDefaults.standard.string(forKey: "LinuxDO2048Token") {
      textField.stringValue = savedToken
    }
    return textField
  }()

  private lazy var cookieLabel: NSTextField = {
    let label = NSTextField(labelWithString: "Cookie:")
    return label
  }()

  private lazy var cookieTextField: NSTextField = {
    let textField = ShortcutTextField(frame: .zero)
    textField.placeholderString = "Paste full Cookie from browser (optional, for Cloudflare bypass)"
    return textField
  }()

  private lazy var connectButton: NSButton = {
    let button = NSButton(frame: .zero)
    button.title = "Connect"
    button.bezelStyle = .rounded
    button.target = self
    button.action = #selector(connectButtonTapped)
    return button
  }()

  private lazy var disconnectButton: NSButton = {
    let button = NSButton(frame: .zero)
    button.title = "Disconnect"
    button.bezelStyle = .rounded
    button.target = self
    button.action = #selector(disconnectButtonTapped)
    button.isEnabled = false
    return button
  }()

  private lazy var newGameButton: NSButton = {
    let button = NSButton(frame: .zero)
    button.title = "New Game"
    button.bezelStyle = .rounded
    button.target = self
    button.action = #selector(newGameButtonTapped)
    button.isEnabled = false
    return button
  }()

  private lazy var autoPlayButton: NSButton = {
    let button = NSButton(frame: .zero)
    button.title = "Auto Play"
    button.bezelStyle = .rounded
    button.target = self
    button.action = #selector(autoPlayButtonTapped)
    button.isEnabled = false
    return button
  }()

  private lazy var animationToggleButton: NSButton = {
    let button = NSButton(checkboxWithTitle: "Animations", target: self, action: #selector(animationToggleChanged))
    button.state = .on
    return button
  }()

  private lazy var scoreLabel: GlyphixTextLabel = {
    let label = GlyphixTextLabel()
    label.font = NSFont.systemFont(ofSize: 24, weight: .bold)
    label.textColor = .systemBlue
    label.countsDown = false
    label.isBlurEffectEnabled = false
    label.text = "Score: 0"
    return label
  }()

  private lazy var statusLabel: NSTextField = {
    let label = NSTextField(labelWithString: "Not connected")
    label.font = NSFont.systemFont(ofSize: 14)
    label.textColor = .secondaryLabelColor
    return label
  }()

  private lazy var spawnStatsLabel: NSTextField = {
    let label = NSTextField(labelWithString: "Spawn 2/4: -- / --")
    label.font = NSFont.systemFont(ofSize: 12)
    label.textColor = .secondaryLabelColor
    return label
  }()

  private lazy var gameView: GameView = {
    let view = GameView(frame: .zero)
    return view
  }()

  private lazy var instructionsLabel: NSTextField = {
    let label = NSTextField(labelWithString: "Click on game board, then use arrow keys to play")
    label.font = NSFont.systemFont(ofSize: 12)
    label.textColor = .secondaryLabelColor
    return label
  }()

  private var currentGameState: GameState?
  private let aiPlayer = AIPlayer()
  private var isAutoPlaying = false
  private var animationsEnabledByUser = true

  private struct PendingMove {
    let boardBefore: [[Int]]
    let scoreBefore: Int
    let direction: moveDirection
    let isAutoPlay: Bool
    let timestamp: TimeInterval
  }

  private var pendingMove: PendingMove?

  override func viewDidLoad() {
    super.viewDidLoad()

    webSocketManager.delegate = self
    setupUI()
    gameView.animationsEnabled = animationsEnabledByUser
  }

  override func viewDidAppear() {
    super.viewDidAppear()
    // 让view成为第一响应者，以接收键盘事件
    view.window?.makeFirstResponder(view)
  }

  override var acceptsFirstResponder: Bool {
    return true
  }

  private func setupUI() {
    view.wantsLayer = true
    view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

    let tokenStackView = NSStackView(views: [tokenLabel, tokenTextField])
    tokenStackView.orientation = .horizontal
    tokenStackView.spacing = 8

    let cookieStackView = NSStackView(views: [cookieLabel, cookieTextField])
    cookieStackView.orientation = .horizontal
    cookieStackView.spacing = 8

    let buttonStackView = NSStackView(views: [connectButton, disconnectButton, newGameButton, autoPlayButton, animationToggleButton])
    buttonStackView.orientation = .horizontal
    buttonStackView.spacing = 8

    let scoreStackView = NSStackView(views: [scoreLabel, statusLabel, spawnStatsLabel])
    scoreStackView.orientation = .vertical
    scoreStackView.spacing = 4
    scoreStackView.alignment = .leading

    view.addSubview(tokenStackView)
    view.addSubview(cookieStackView)
    view.addSubview(buttonStackView)
    view.addSubview(scoreStackView)
    view.addSubview(gameView)
    view.addSubview(instructionsLabel)

    tokenStackView.snp.makeConstraints { make in
      make.top.equalToSuperview().offset(20)
      make.leading.equalToSuperview().offset(20)
      make.trailing.equalToSuperview().offset(-20)
    }

    tokenTextField.snp.makeConstraints { make in
      make.width.greaterThanOrEqualTo(400)
    }

    cookieStackView.snp.makeConstraints { make in
      make.top.equalTo(tokenStackView.snp.bottom).offset(10)
      make.leading.equalToSuperview().offset(20)
      make.trailing.equalToSuperview().offset(-20)
    }

    cookieTextField.snp.makeConstraints { make in
      make.width.greaterThanOrEqualTo(400)
    }

    buttonStackView.snp.makeConstraints { make in
      make.top.equalTo(cookieStackView.snp.bottom).offset(10)
      make.leading.equalToSuperview().offset(20)
    }

    scoreStackView.snp.makeConstraints { make in
      make.top.equalTo(buttonStackView.snp.bottom).offset(20)
      make.leading.equalToSuperview().offset(20)
    }

    gameView.snp.makeConstraints { make in
      make.top.equalTo(scoreStackView.snp.bottom).offset(20)
      make.centerX.equalToSuperview()
      make.width.height.equalTo(370)
    }

    instructionsLabel.snp.makeConstraints { make in
      make.top.equalTo(gameView.snp.bottom).offset(20)
      make.centerX.equalToSuperview()
      make.bottom.lessThanOrEqualToSuperview().offset(-20)
    }

    // 添加点击手势，点击游戏区域时获取焦点
    let clickGesture = NSClickGestureRecognizer(target: self, action: #selector(gameViewClicked))
    gameView.addGestureRecognizer(clickGesture)
  }

  @objc private func gameViewClicked() {
    view.window?.makeFirstResponder(view)
  }

  override func keyDown(with event: NSEvent) {
    guard webSocketManager != nil, currentGameState?.gameOver == false else {
      super.keyDown(with: event)
      return
    }

    let direction: moveDirection
    switch event.keyCode {
    case 126: direction = .up
    case 125: direction = .down
    case 123: direction = .left
    case 124: direction = .right
    default: direction = .noMove
    }

    if direction != .noMove {
      if let state = currentGameState {
        pendingMove = PendingMove(
          boardBefore: state.board,
          scoreBefore: state.score,
          direction: direction,
          isAutoPlay: false,
          timestamp: Date().timeIntervalSince1970
        )
      }
      // 在发送移动前预测棋盘状态
      gameView.predictMove(direction: direction)
      webSocketManager.sendMove(direction: direction)
    } else {
      super.keyDown(with: event)
    }
  }

  @objc private func connectButtonTapped() {
    let token = tokenTextField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !token.isEmpty else {
      showAlert(message: "Please enter a valid token")
      return
    }

    // 保存 Token，方便下次自动填充
    UserDefaults.standard.set(token, forKey: "LinuxDO2048Token")

    let cookie = cookieTextField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    webSocketManager.connect(token: token, cookie: cookie.isEmpty ? nil : cookie)
    connectButton.isEnabled = false
    disconnectButton.isEnabled = true
    newGameButton.isEnabled = true
    autoPlayButton.isEnabled = true
    statusLabel.stringValue = "Connecting..."
  }

  @objc private func disconnectButtonTapped() {
    webSocketManager.disconnect()
    connectButton.isEnabled = true
    disconnectButton.isEnabled = false
    newGameButton.isEnabled = false
    autoPlayButton.isEnabled = false
    stopAutoPlay()
    statusLabel.stringValue = "Disconnected"
  }

  @objc private func newGameButtonTapped() {
    webSocketManager.startNewGame()
  }

  @objc private func autoPlayButtonTapped() {
    isAutoPlaying.toggle()
    if isAutoPlaying {
      autoPlayButton.title = "Stop Auto"
      // 自动播放时强制关闭动画，加快速度，并禁用开关
      gameView.animationsEnabled = false
      animationToggleButton.isEnabled = false
      runAutoPlayStep()
    } else {
      autoPlayButton.title = "Auto Play"
      // 恢复用户选择的动画开关状态
      animationToggleButton.isEnabled = true
      gameView.animationsEnabled = animationsEnabledByUser
    }
  }

  @objc private func animationToggleChanged() {
    animationsEnabledByUser = (animationToggleButton.state == .on)
    if !isAutoPlaying {
      gameView.animationsEnabled = animationsEnabledByUser
    }
  }

  private func runAutoPlayStep() {
    guard isAutoPlaying, let gameState = currentGameState, !gameState.gameOver else {
      return
    }

    // 在后台线程计算最佳移动，以免阻塞UI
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
          self.gameView.predictMove(direction: bestMove)
          self.webSocketManager.sendMove(direction: bestMove)
        } else {
          // 如果AI没有找到移动（比如卡住了），尝试随机移动或者停止
          // 这里简单地停止
          self.stopAutoPlay()
          self.showAlert(message: "AI cannot find a move!")
        }
      }
    }
  }

  private func stopAutoPlay() {
    isAutoPlaying = false
    autoPlayButton.title = "Auto Play"
  }

  private func showAlert(message: String) {
    let alert = NSAlert()
    alert.messageText = message
    alert.alertStyle = .informational
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }
}

extension ViewController: WebSocketManagerDelegate {
	  func didReceiveGameState(_ gameState: GameState) {
	    DispatchQueue.main.async { [weak self] in
	      guard let self = self else { return }
	      self.currentGameState = gameState
	      self.gameView.updateBoard(gameState.board)
	      self.scoreLabel.text = "Score: \(gameState.score)"

	      // 分析这一步中新生成的 2/4，并更新统计与 UI
	      if let move = self.pendingMove {
	        self.pendingMove = nil
	        GameAnalyticsManager.shared.recordStep(
	          boardBefore: move.boardBefore,
	          scoreBefore: move.scoreBefore,
	          direction: move.direction,
	          isAutoPlay: move.isAutoPlay,
	          timestamp: move.timestamp,
	          newState: gameState
	        )

	        let stats = GameAnalyticsManager.shared.currentSpawnStats()
	        if stats.total > 0 {
	          let p2 = Double(stats.two) / Double(stats.total) * 100.0
	          let p4 = Double(stats.four) / Double(stats.total) * 100.0
	          self.spawnStatsLabel.stringValue = String(
	            format: "Spawn 2/4: %.1f%% / %.1f%%", p2, p4)
	        } else {
	          self.spawnStatsLabel.stringValue = "Spawn 2/4: -- / --"
	        }
	      }

	      // 优先使用服务器返回的 message，如果没有再用本地默认文案
	      let serverMessage = gameState.message?.trimmingCharacters(in: .whitespacesAndNewlines)

	      if gameState.victory {
	        self.statusLabel.textColor = .systemGreen
	        self.statusLabel.stringValue =
	          (serverMessage?.isEmpty == false) ? serverMessage! : "Victory! You won!"
	      } else if gameState.gameOver {
	        self.statusLabel.textColor = .systemRed

		        if self.isAutoPlaying {
		          let base =
		            (serverMessage?.isEmpty == false) ? serverMessage! : "Game Over"
		          self.statusLabel.stringValue = "\(base) - Restarting..."
		          // 一段时间后自动重新开始
		          DispatchQueue.main.asyncAfter(deadline: .now() + AppConfig.Animation.autoPlayRestartDelay) {
	            guard self.isAutoPlaying else { return }
	            self.webSocketManager.startNewGame()
	          }
	        } else {
	          self.statusLabel.stringValue =
	            (serverMessage?.isEmpty == false) ? serverMessage! : "Game Over"
	        }
	      } else {
	        self.statusLabel.textColor = .systemGreen
	        if serverMessage?.isEmpty == false {
	          self.statusLabel.stringValue = serverMessage!
	        } else {
	          self.statusLabel.stringValue = "Playing..."
	        }

		        if self.isAutoPlaying {
		          // 自动播放时减少延迟，加快操作速度
		          DispatchQueue.main.asyncAfter(deadline: .now() + AppConfig.Animation.autoPlayStepDelay) {
		            self.runAutoPlayStep()
		          }
	        }
	      }
	    }
	  }

  func didDisconnect(error: Error?) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.connectButton.isEnabled = true
      self.disconnectButton.isEnabled = false
      self.autoPlayButton.isEnabled = false
      self.stopAutoPlay()
      self.statusLabel.stringValue = "Disconnected"
      self.statusLabel.textColor = .secondaryLabelColor

      if let error = error {
        self.showAlert(message: "Connection error: \(error.localizedDescription)")
      }
    }
  }
}
