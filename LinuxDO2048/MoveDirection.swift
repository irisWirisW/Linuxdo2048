//
//  MoveDirection.swift
//  LinuxDO2048
//
//  棋盘移动方向的统一枚举类型
//

import Foundation

enum moveDirection: String, Codable {
  case left = "left"
  case right = "right"
  case up = "up"
  case down = "down"
  case noMove = ""
}

