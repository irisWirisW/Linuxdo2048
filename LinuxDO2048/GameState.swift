//
//  GameState.swift
//  LinuxDO2048
//

import Foundation

struct GameState: Codable {
  let board: [[Int]]
  let score: Int
  let gameOver: Bool
  let victory: Bool

  enum CodingKeys: String, CodingKey {
    case board
    case score
    case gameOver = "game_over"
    case victory
  }
}

struct GameMessage: Codable {
  let type: String
  let data: GameState
}

struct MoveData: Codable {
  let direction: moveDirection
}

struct MoveMessage: Codable {
  let type: String
  let data: MoveData

  init(direction: moveDirection) {
    self.type = "move"
    self.data = MoveData(direction: direction)
  }
}

struct NewGameMessage: Codable {
  let type: String
  let data: EmptyData

  struct EmptyData: Codable {}

  init() {
    self.type = "new_game"
    self.data = EmptyData()
  }
}
