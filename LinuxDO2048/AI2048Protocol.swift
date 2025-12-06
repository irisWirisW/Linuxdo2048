//
//  AI2048Protocol.swift
//  LinuxDO2048
//
//  定义 2048 AI 的统一接口
//

import Foundation

protocol AI2048Protocol {
  /// 根据当前棋盘状态，计算并返回最佳移动方向
  func getBestMove(board: [[Int]]) -> MoveDirection
}
