//
//  AppConfig.swift
//  LinuxDO2048
//
//  集中管理项目中的可调配置项（网络、动画、AI、数据采集等）。
//

import Foundation

enum AIType {
  case expectimax  // 原有的 Expectimax 算法
  case smart  // 移植自 2048-AI 的智能算法
  case httpAPI  // 通过 HTTP API 调用外部 AI 服务
}

struct AppConfig {

  struct Network {
    /// WebSocket 基础地址（不包含 token 参数）
    static let websocketBaseURL = "wss://2048.linux.do/ws"
    static let origin = "https://2048.linux.do"
    // swiftlint:disable:next line_length
    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"

    static func websocketURL(token: String) -> URL? {
      return URL(string: "\(websocketBaseURL)?token=\(token)")
    }
  }

  struct Animation {
    /// GameView 动画每帧进度步长
    static let gameViewFrameStep: Double = 0.1

    /// 自动播放时两步之间的间隔（秒）
    static let autoPlayStepDelay: TimeInterval = 0.02

    /// 自动播放在 Game Over 后重新开始前的等待时间（秒）
    static let autoPlayRestartDelay: TimeInterval = 1.5
  }

  struct AIConfig {
    /// 当前使用的 AI 类型
    static let aiType: AIType = .smart

    /// expectimax 搜索深度（AIPlayer 使用）
    static let maxSearchDepth: Int = 3

    /// smart AI 搜索深度（SmartAI 使用）
    static let smartSearchDepth: Int = 3

    /// HTTP AI API 基础 URL
    static let httpAPIBaseURL = "http://127.0.0.1:5000"

    /// HTTP AI 请求超时时间（秒）
    static let httpAPITimeout: TimeInterval = 5.0

    /// HTTP AI 搜索深度（depth 参数）
    static let httpAPISearchDepth: Int = 5

    /// HTTP AI 是否使用定式库（use_tablebase 参数）
    static let httpAPIUseTablebase: Bool = false
  }

  struct Analytics {
    /// Application Support 子目录名
    static let directoryName = "LinuxDO2048"

    /// 压缩后的对局数据文件名
    static let binaryFileName = "game_sessions.bin"
  }

  struct Logging {
    #if DEBUG
      /// 是否启用详细的网络调试日志（连接、发送、收包等）
      static let enableNetworkDebug = true
    #else
      static let enableNetworkDebug = false
    #endif
  }
}
