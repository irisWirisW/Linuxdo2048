# LinuxDO2048 对局数据压缩存储设计

本文档说明当前版本客户端如何将每局游戏数据压缩为二进制并持久化到本地，用于后续离线分析和 AI 训练。

## 写入位置

- 路径：`~/Library/Application Support/LinuxDO2048/game_sessions.bin`
- 文件由客户端追加写入（append-only），每一局游戏对应一个「记录」（record）。

## 数据内容（逻辑结构）

在内存中，每一局对局被组织为一个 `GameSessionLog`：

```swift
struct GameStepLog: Codable {
  let stepIndex: Int
  let timestamp: TimeInterval
  let boardBefore: [[Int]]
  let boardAfter: [[Int]]
  let action: String              // moveDirection.rawValue
  let scoreBefore: Int
  let scoreAfter: Int
  let reward: Int                 // scoreAfter - scoreBefore
  let newTileRow: Int?
  let newTileCol: Int?
  let newTileValue: Int?          // 新生成的 2 或 4
  let isAutoPlay: Bool
  let done: Bool                  // 是否 game_over
}

struct GameSessionLog: Codable {
  let gameId: String
  let startTime: TimeInterval
  let endTime: TimeInterval
  let finalScore: Int
  let maxTile: Int
  let victory: Bool
  let totalSteps: Int
  let totalNewTiles: Int
  let count2: Int                 // 本局生成 2 的次数
  let count4: Int                 // 本局生成 4 的次数
  let steps: [GameStepLog]
}
```

`GameAnalyticsManager` 会在每步落子后，通过 `BoardEngine` 推断新生成块的位置和值（2 或 4），并累加 `count2/count4/totalNewTiles`。在 `game_over == true` 时，构建最终的 `GameSessionLog` 并写入磁盘。

## 二进制编码与压缩方式

### 1. JSON 编码

每个 `GameSessionLog` 首先使用 `JSONEncoder` 转为 JSON：

```swift
let encoder = JSONEncoder()
encoder.outputFormatting = []
let jsonData = try encoder.encode(session)
```

### 2. LZFSE 压缩

在 macOS 10.15+ 上，使用苹果内置的 `Compression` 框架和 `Data.compressed(using:)` 进行压缩：

```swift
import Compression

let compressedData = try jsonData.compressed(using: .lzfse)
```

- 算法：`lzfse`
- 选择理由：苹果自带、速度和压缩比在日志类数据上较均衡，便于后续在 macOS/iOS 上解压。

如果当前系统版本不支持 `compressed(using:)`，则回退为**不压缩**，直接写入原始 JSON（但仍然带长度前缀，见下一节）。

### 3. 记录格式（Record Format）

最终写入文件的每条记录结构如下：

```text
┌───────────────┬───────────────────────────────┐
│ 4 字节长度 L  │   L 字节压缩后的 payload      │
└───────────────┴───────────────────────────────┘
```

- 长度 `L`：无符号 32 位整数，**小端序**（little-endian），表示后面压缩数据的字节数。
- payload：  
  - macOS 10.15+：`jsonData` 经 LZFSE 压缩后的二进制；  
  - 旧系统回退：原始 `jsonData`。

多个对局按顺序拼接在同一个文件中：

```text
[len1][payload1][len2][payload2][len3][payload3]...
```

## 读取示例（伪代码）

下面是离线分析时读取 `game_sessions.bin` 的基本流程（Swift 伪代码）：

```swift
import Foundation
import Compression

let url = URL(fileURLWithPath: "path/to/game_sessions.bin")
let data = try Data(contentsOf: url)
var offset = 0

while offset + 4 <= data.count {
  // 读取长度（小端 UInt32）
  let lengthData = data[offset..<offset+4]
  let length = lengthData.withUnsafeBytes { ptr -> UInt32 in
    return ptr.load(as: UInt32.self).littleEndian
  }
  offset += 4

  guard offset + Int(length) <= data.count else { break }
  let payload = data[offset..<offset+Int(length)]
  offset += Int(length)

  let decodedJSON: Data
  if #available(macOS 10.15, *) {
    // 尝试按 LZFSE 解压
    if let decompressed = try? Data(payload).decompressed(using: .lzfse) {
      decodedJSON = decompressed
    } else {
      // 如果解压失败，尝试当作未压缩 JSON 使用
      decodedJSON = Data(payload)
    }
  } else {
    decodedJSON = Data(payload)
  }

  let session = try JSONDecoder().decode(GameSessionLog.self, from: decodedJSON)
  // 在这里处理 session，例如统计 count2/count4 等
}
```

> 当前项目中只实现了写入逻辑，读取逻辑可以在离线分析工具或训练脚本中按以上格式实现。

## 与旧版 JSONL 的关系

- 之前版本写入的是 `game_sessions.jsonl`（JSON Lines 文本文件），每行一局对局数据，未压缩。  
- 当前版本改为写入 `game_sessions.bin`，按上文定义的「长度前缀 + LZFSE 压缩 JSON」格式保存。  
- 旧文件不会再被追加写入，但仍然保留在磁盘上，可按 JSONL 方式直接读取。

