//
//  GameDebugManagerTests.swift
//  LinuxDO2048
//
//  示例：如何使用 GameDebugManager
//

import Foundation

// swiftlint:disable:next function_body_length
func testGameDebugManager() {
  let debugManager = GameDebugManager()

  print("═══════════════════════════════════════════════════════")
  print("  2048 调试管理系统 - 测试用例")
  print("═══════════════════════════════════════════════════════")

  // 测试用例 1: 简单移动
  print("\n【测试 1】简单移动")
  let board1: [[Int]] = [
    [2, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
  ]
  debugManager.captureState(board1)
  debugManager.analyzeAndPrint(direction: .right)

  // 测试用例 2: 简单合并
  print("\n【测试 2】简单合并")
  let board2: [[Int]] = [
    [2, 2, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
  ]
  debugManager.captureState(board2)
  debugManager.analyzeAndPrint(direction: .right)

  // 测试用例 3: 你提到的问题场景
  print("\n【测试 3】三个2向右 - 修复后的正确行为")
  let board3: [[Int]] = [
    [2, 2, 2, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
  ]
  debugManager.captureState(board3)
  debugManager.analyzeAndPrint(direction: .right)

  // 测试用例 4: 复杂场景
  print("\n【测试 4】复杂合并场景")
  let board4: [[Int]] = [
    [2, 2, 2, 2],
    [4, 4, 0, 0],
    [8, 8, 0, 0],
    [0, 0, 0, 0],
  ]
  debugManager.captureState(board4)
  debugManager.analyzeAndPrint(direction: .right)

  // 测试用例 5: 向左移动
  print("\n【测试 5】向左移动")
  let board5: [[Int]] = [
    [0, 2, 2, 2],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
  ]
  debugManager.captureState(board5)
  debugManager.analyzeAndPrint(direction: .left)

  // 测试用例 6: 垂直移动
  print("\n【测试 6】向下移动")
  let board6: [[Int]] = [
    [2, 0, 0, 0],
    [2, 0, 0, 0],
    [2, 0, 0, 0],
    [0, 0, 0, 0],
  ]
  debugManager.captureState(board6)
  debugManager.analyzeAndPrint(direction: .down)

  // 测试用例 7: 向上移动
  print("\n【测试 7】向上移动")
  let board7: [[Int]] = [
    [0, 0, 0, 0],
    [2, 0, 0, 0],
    [2, 0, 0, 0],
    [2, 0, 0, 0],
  ]
  debugManager.captureState(board7)
  debugManager.analyzeAndPrint(direction: .upward)

  print("\n═══════════════════════════════════════════════════════")
  print("  测试完成")
  print("═══════════════════════════════════════════════════════\n")
}
