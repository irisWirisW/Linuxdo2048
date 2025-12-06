//
//  Logger.swift
//  LinuxDO2048
//
//  简单日志工具，用于集中控制日志量。
//

import Foundation

enum Logger {

  static func network(_ message: @autoclosure () -> String) {
    guard AppConfig.Logging.enableNetworkDebug else { return }
    print(message())
  }

  static func network(_ message: () -> String) {
    guard AppConfig.Logging.enableNetworkDebug else { return }
    print(message())
  }

  static func error(_ message: @autoclosure () -> String) {
    // 错误日志默认总是输出
    print(message())
  }

  static func error(_ message: () -> String) {
    print(message())
  }
}
