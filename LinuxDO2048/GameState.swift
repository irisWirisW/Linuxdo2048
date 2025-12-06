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
  let message: String?

  enum CodingKeys: String, CodingKey {
    case board
    case score
    case gameOver = "game_over"
    case victory
    case message
  }
}

enum GameMessageType: Codable {
  case gameState
  case other(String)

  init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let raw = try container.decode(String.self)
    switch raw {
    case "game_state":
      self = .gameState
    default:
      self = .other(raw)
    }
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    switch self {
    case .gameState:
      try container.encode("game_state")
    case .other(let raw):
      try container.encode(raw)
    }
  }
}

struct GameMessage: Codable {
  let type: GameMessageType
  let data: GameState
}

struct MoveData: Codable {
  let direction: MoveDirection
}

struct MoveMessage: Codable {
  let type: String
  let data: MoveData

  init(direction: MoveDirection) {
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
