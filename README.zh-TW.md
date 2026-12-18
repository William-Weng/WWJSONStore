[English](./README.md) | [正體中文](./README.zh-TW.md)

# [WWJSONStore](https://swiftpackageindex.com/William-Weng)

[![Swift-5.10](https://img.shields.io/badge/Swift-5.10-orange.svg)](https://developer.apple.com/swift/)
[![iOS-17.0](https://img.shields.io/badge/iOS-17.0-pink.svg?style=flat)](https://developer.apple.com/swift/)
![TAG](https://img.shields.io/github/v/tag/William-Weng/WWJSONStore)
![SPM](https://img.shields.io/badge/SPM-supported-brightgreen.svg)
[![LICENSE](https://img.shields.io/badge/LICENSE-MIT-yellow.svg?style=flat)](https://developer.apple.com/swift/)

以 JSON 為後端的輕量級資料儲存元件。整份資料以 `Codable` struct 常駐記憶體，所有修改都在 struct 上進行，存檔時以原子寫入整份寫回磁碟。使用 `actor` 確保多執行緒安全。

API 與 [WWPlistStore](https://github.com/<your-name>/WWPlistStore) 一致，需要與後端、網頁或 Defold 等其他平台交換資料時，可直接改用本套件。

https://github.com/user-attachments/assets/48c95f20-2f9e-4ae6-9cc1-96d5bc0e9e77

## 特色

- 支援任何 `Codable & Sendable` 的型別，巢狀結構可直接使用
- 以 `actor` 保護讀寫，避免競態
- 三種存檔策略：立即、延遲合併（debounce）、手動
- 原子寫入（`.atomic`），避免寫到一半造成檔案損毀
- 支援 `compact` 與 `pretty` 兩種輸出格式
- 可設定 `Date` 的編碼方式（預設 ISO 8601）
- 存檔錯誤統一透過 `onError` 回報，並標明是哪種策略造成的
- 沒有第三方相依

## 環境需求

- iOS 16+ / macOS 13+ / tvOS 16+ / watchOS 9+
- Swift 5.9+

## 安裝

```swift
dependencies: [
    .package(url: "https://github.com/William-Weng/WWJSONStore.git", from: "1.0.0")
]
```

## 快速開始

### 1. 定義資料模型

```swift
nonisolated struct Level: Codable, Sendable, Equatable {
    var id: Int
    var title: String
}

nonisolated struct AppData: Codable, Sendable {
    var version = 1
    var levels: [Level] = []
    var settings: [String: String] = [:]
}
```

> 如果專案的 **Default Actor Isolation** 設為 `MainActor`（Xcode 26 新專案的預設值），model 必須標示 `nonisolated`。

### 2. 建立 store

```swift
let url = WWJSONStore<AppData>.defaultURL(fileName: "data.json")

let store = try WWJSONStore<AppData>(
    url: url,
    defaultValue: AppData(),
    format: .pretty,
    strategy: .debounced(.seconds(1)),
    dateStrategy: .iso8601
)

await store.onError { error in
    print("Save failed:", error)
}
```

### 3. 讀取、修改與存檔

```swift
let data = await store.value

await store.update { data in
    data.levels.append(Level(id: 1, title: "Level 1"))
    data.settings["theme"] = "dark"
}

await store.set(AppData())
await store.save()
try await store.reload()
try await store.deleteFile()
```

## 存檔策略

| 策略 | 說明 |
|---|---|
| `.immediate` | 每次修改後立即寫入（預設） |
| `.debounced(Duration)` | 指定時間內沒有新的修改，才寫入一次 |
| `.manual` | 不自動存檔，由呼叫端呼叫 `save()` |

使用 `.debounced` 或 `.manual` 時，請在 App 進入背景前手動呼叫 `save()`。

## 輸出格式與日期

| 格式 | 說明 |
|---|---|
| `.pretty` | 縮排並依 key 排序，易讀且適合版本控制（預設） |
| `.compact` | 單行，檔案最小 |

| 日期策略 | 說明 |
|---|---|
| `.iso8601` | ISO 8601 字串（預設） |
| `.secondsSince1970` | 自 1970 起的秒數 |
| `.millisecondsSince1970` | 自 1970 起的毫秒數 |
| `.deferredToDate` | Foundation 預設（自 2001 起的秒數） |

寫入與讀取必須使用相同的 `dateStrategy`，否則解碼會失敗。

## 錯誤處理

```swift
await store.onError { error in
    switch error {
    case .immediate(let e): print("immediate:", e)
    case .debounced(let e): print("debounced:", e)
    case .manual(let e): print("manual:", e)
    }
}
```

- `update` 只有在傳入的閉包會拋錯時才需要 `try`（`rethrows`）
- `set`、`save()` 不會拋錯，失敗走 `onError`
- `init`、`reload()`、`deleteFile()` 仍會拋錯
- 檔案存在但內容損毀時，`init` 會拋出解碼錯誤

## 與 [WWPlistStore](https://github.com/William-Weng/WWPlistStore) 的差異

| 項目 | WWPlistStore | WWJSONStore |
|---|---|---|
| 格式 | binary / xml plist | compact / pretty JSON |
| `Date` | 原生支援 | 需設定 `dateStrategy`（預設 ISO 8601） |
| `Data` | 原生支援 | 編碼成 base64 字串 |
| `nil` | 欄位省略 | 依 `Codable` 實作，通常省略 |
| 跨平台 | 以 Apple 平台為主 | 任何語言與平台都能讀寫 |

## 使用限制

- 每次存檔都會重寫整份檔案，不適合大量或高頻寫入的資料
- 沒有查詢功能，需要時請在記憶體中過濾
- 字典的 key 建議使用 `String`。`[Int: Value]` 會被編碼成交錯的陣列
- 建議在 model 中加入 `version` 欄位，方便日後遷移

資料達到數千筆以上或需要查詢時，建議改用 SQLite、SwiftData 或 Core Data。

