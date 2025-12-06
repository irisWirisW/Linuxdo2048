//
//  ViewController.swift
//  LinuxDO2048
//

import Cocoa
import GlyphixTextFx
import SnapKit

class ViewController: NSViewController {
  // swiftlint:disable:previous type_body_length
  private let sessionManager = GameSessionManager()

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
    let button = NSButton(
      checkboxWithTitle: "Animations", target: self, action: #selector(animationToggleChanged))
    button.state = .on
    return button
  }()

  private lazy var aiTypeLabel: NSTextField = {
    let label = NSTextField(labelWithString: "AI:")
    return label
  }()

  private lazy var aiTypePopUp: NSPopUpButton = {
    let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
    popUp.addItem(withTitle: "Smart AI")
    popUp.addItem(withTitle: "Expectimax AI")
    popUp.addItem(withTitle: "HTTP AI")

    // 根据当前AI类型设置默认选项
    switch sessionManager.currentAIType {
    case .smart:
      popUp.selectItem(at: 0)
    case .expectimax:
      popUp.selectItem(at: 1)
    case .httpAPI:
      popUp.selectItem(at: 2)
    }

    popUp.target = self
    popUp.action = #selector(aiTypeChanged)
    return popUp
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

  private var animationsEnabledByUser = true

  override func viewDidLoad() {
    super.viewDidLoad()

    sessionManager.delegate = self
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

  // swiftlint:disable:next function_body_length
  private func setupUI() {
    view.wantsLayer = true
    view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

    let tokenStackView = NSStackView(views: [tokenLabel, tokenTextField])
    tokenStackView.orientation = .horizontal
    tokenStackView.spacing = 8

    let cookieStackView = NSStackView(views: [cookieLabel, cookieTextField])
    cookieStackView.orientation = .horizontal
    cookieStackView.spacing = 8

    let aiStackView = NSStackView(views: [aiTypeLabel, aiTypePopUp])
    aiStackView.orientation = .horizontal
    aiStackView.spacing = 8
    aiStackView.alignment = .centerY

    let buttonStackView = NSStackView(views: [
      connectButton, disconnectButton, newGameButton,
      autoPlayButton, animationToggleButton,
    ])
    buttonStackView.orientation = .horizontal
    buttonStackView.spacing = 8

    let scoreStackView = NSStackView(views: [scoreLabel, statusLabel, spawnStatsLabel])
    scoreStackView.orientation = .vertical
    scoreStackView.spacing = 4
    scoreStackView.alignment = .leading

    view.addSubview(tokenStackView)
    view.addSubview(cookieStackView)
    view.addSubview(buttonStackView)
    view.addSubview(aiStackView)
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

    aiStackView.snp.makeConstraints { make in
      make.top.equalTo(buttonStackView.snp.bottom).offset(10)
      make.leading.equalToSuperview().offset(20)
    }

    aiTypePopUp.snp.makeConstraints { make in
      make.width.greaterThanOrEqualTo(130)
    }

    scoreStackView.snp.makeConstraints { make in
      make.top.equalTo(aiStackView.snp.bottom).offset(20)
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
    let direction: MoveDirection
    switch event.keyCode {
    case 126: direction = .upward
    case 125: direction = .down
    case 123: direction = .left
    case 124: direction = .right
    default: direction = .noMove
    }

    if direction != .noMove {
      // 在发送移动前预测棋盘状态
      gameView.predictMove(direction: direction)
      sessionManager.handleUserMove(direction: direction)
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
    sessionManager.connect(token: token, cookie: cookie.isEmpty ? nil : cookie)
    connectButton.isEnabled = false
    disconnectButton.isEnabled = true
    newGameButton.isEnabled = true
    autoPlayButton.isEnabled = true
    statusLabel.stringValue = "Connecting..."

    // 连接后将键盘输入焦点移到游戏区域（ViewController 接收方向键）
    view.window?.makeFirstResponder(view)
  }

  @objc private func disconnectButtonTapped() {
    sessionManager.disconnect()
    connectButton.isEnabled = true
    disconnectButton.isEnabled = false
    newGameButton.isEnabled = false
    autoPlayButton.isEnabled = false
    statusLabel.stringValue = "Disconnected"
  }

  @objc private func newGameButtonTapped() {
    sessionManager.startNewGame()
  }

  @objc private func autoPlayButtonTapped() {
    let isAutoPlaying = sessionManager.toggleAutoPlay()
    if isAutoPlaying {
      autoPlayButton.title = "Stop Auto"
      // 自动播放时强制关闭动画，加快速度，并禁用开关
      gameView.animationsEnabled = false
      animationToggleButton.isEnabled = false
    } else {
      autoPlayButton.title = "Auto Play"
      // 恢复用户选择的动画开关状态
      animationToggleButton.isEnabled = true
      gameView.animationsEnabled = animationsEnabledByUser
    }
  }

  @objc private func animationToggleChanged() {
    animationsEnabledByUser = (animationToggleButton.state == .on)
    if !sessionManager.isAutoPlaying {
      gameView.animationsEnabled = animationsEnabledByUser
    }
  }

  @objc private func aiTypeChanged() {
    let selectedIndex = aiTypePopUp.indexOfSelectedItem
    let newAIType: AIType
    switch selectedIndex {
    case 0: newAIType = .smart
    case 1: newAIType = .expectimax
    case 2: newAIType = .httpAPI
    default: newAIType = .smart
    }

    // 如果正在自动播放，先停止
    if sessionManager.isAutoPlaying {
      _ = sessionManager.toggleAutoPlay()
      autoPlayButton.title = "Auto Play"
      animationToggleButton.isEnabled = true
      gameView.animationsEnabled = animationsEnabledByUser
    }

    // 切换AI
    sessionManager.switchAI(to: newAIType)

    // 更新状态标签
    let aiName: String
    switch newAIType {
    case .smart: aiName = "Smart AI"
    case .expectimax: aiName = "Expectimax AI"
    case .httpAPI: aiName = "HTTP AI"
    }
    statusLabel.textColor = .systemBlue
    statusLabel.stringValue = "Switched to \(aiName)"

    // 2秒后恢复原状态
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
      guard let self = self else { return }
      if self.sessionManager.currentGameState != nil {
        self.statusLabel.textColor = .systemGreen
        self.statusLabel.stringValue = "Playing..."
      }
    }
  }

  private func showAlert(message: String) {
    let alert = NSAlert()
    alert.messageText = message
    alert.alertStyle = .informational
    alert.addButton(withTitle: "OK")
    alert.runModal()
  }
}

extension ViewController: GameSessionManagerDelegate {
  func gameSessionManager(
    _ manager: GameSessionManager,
    didUpdateGameState gameState: GameState,
    spawnStats: SpawnStats?
  ) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }

      self.gameView.updateBoard(gameState.board)
      self.scoreLabel.text = "Score: \(gameState.score)"

      if let stats = spawnStats, stats.total > 0 {
        let percent2 = Double(stats.two) / Double(stats.total) * 100.0
        let percent4 = Double(stats.four) / Double(stats.total) * 100.0
        self.spawnStatsLabel.stringValue = String(
          format: "Spawn 2/4: %.1f%% / %.1f%%", percent2, percent4)
      } else {
        self.spawnStatsLabel.stringValue = "Spawn 2/4: -- / --"
      }

      // 优先使用服务器返回的 message，如果没有再用本地默认文案
      let serverMessage = gameState.message?.trimmingCharacters(in: .whitespacesAndNewlines)

      if gameState.victory {
        self.statusLabel.textColor = .systemGreen
        self.statusLabel.stringValue =
          (serverMessage?.isEmpty == false) ? serverMessage! : "Victory! You won!"
      } else if gameState.gameOver {
        self.statusLabel.textColor = .systemRed

        if self.sessionManager.isAutoPlaying {
          let base =
            (serverMessage?.isEmpty == false) ? serverMessage! : "Game Over"
          self.statusLabel.stringValue = "\(base) - Restarting..."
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
      }
    }
  }

  func gameSessionManagerDidDisconnect(_ manager: GameSessionManager, error: Error?) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.connectButton.isEnabled = true
      self.disconnectButton.isEnabled = false
      self.autoPlayButton.isEnabled = false
      self.autoPlayButton.title = "Auto Play"
      self.animationToggleButton.isEnabled = true
      self.gameView.animationsEnabled = self.animationsEnabledByUser
      self.statusLabel.stringValue = "Disconnected"
      self.statusLabel.textColor = .secondaryLabelColor

      if let error = error {
        self.showAlert(message: "Connection error: \(error.localizedDescription)")
      }
    }
  }

  func gameSessionManager(_ manager: GameSessionManager, didReceiveErrorMessage message: String) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.statusLabel.textColor = .systemOrange
      self.statusLabel.stringValue = message
    }
  }
  // swiftlint:disable:next file_length
}
