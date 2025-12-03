//
//  AppConfig.swift
//  LinuxDO2048
//
//  集中管理项目中的可调配置项（网络、动画、AI、数据采集等）。
//

import Foundation

struct AppConfig {

  struct Network {
    /// WebSocket 基础地址（不包含 token 参数）
    static let websocketBaseURL = "wss://2048.linux.do/ws"
    static let origin = "https://2048.linux.do"
    static let userAgent =
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"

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

  struct AI {
    /// expectimax 搜索深度
    static let maxSearchDepth: Int = 3
  }

  struct Analytics {
    /// Application Support 子目录名
    static let directoryName = "LinuxDO2048"

    /// 压缩后的对局数据文件名
    static let binaryFileName = "game_sessions.bin"
  }
}

