[English](./README.md) | [正體中文](./README.zh-TW.md)

# [WWJSONStore](https://swiftpackageindex.com/William-Weng)

[![Swift-5.10](https://img.shields.io/badge/Swift-5.10-orange.svg)](https://developer.apple.com/swift/)
[![iOS-17.0](https://img.shields.io/badge/iOS-17.0-pink.svg?style=flat)](https://developer.apple.com/swift/)
![TAG](https://img.shields.io/github/v/tag/William-Weng/WWJSONStore)
![SPM](https://img.shields.io/badge/SPM-supported-brightgreen.svg)
[![LICENSE](https://img.shields.io/badge/LICENSE-MIT-yellow.svg?style=flat)](https://developer.apple.com/swift/)

A lightweight JSON-backed data store. The whole value lives in memory as a `Codable` struct, every change is made directly on that struct, and the entire value is written back to disk atomically. An `actor` keeps reads and writes thread-safe.

The API mirrors [WWPlistStore](https://github.com/<your-name>/WWPlistStore), so you can switch to this package when you need to exchange data with a backend, a web client, or another platform such as Defold.

https://github.com/user-attachments/assets/48c95f20-2f9e-4ae6-9cc1-96d5bc0e9e77

## Features

- Works with any `Codable & Sendable` type, including nested structures
- `actor`-protected reads and writes, so no data races
- Three save strategies: immediate, debounced, and manual
- Atomic writes (`.atomic`) to prevent corrupted files
- Two output formats: `compact` and `pretty`
- Configurable `Date` encoding (ISO 8601 by default)
- All save errors are reported through `onError`, tagged with the strategy that produced them
- No third-party dependencies

## Requirements

- iOS 16+ / macOS 13+ / tvOS 16+ / watchOS 9+
- Swift 5.9+

## Installation

```swift
dependencies: [
    .package(url: "https://github.com/William-Weng/WWJSONStore.git", from: "1.0.0")
]
```

## Quick Start

### 1. Define your model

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

> If your project's **Default Actor Isolation** is `MainActor` (the default for new projects in Xcode 26), models must be marked `nonisolated`.

### 2. Create a store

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

### 3. Read, modify, and save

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

## Save Strategies

| Strategy | Description |
|---|---|
| `.immediate` | Writes right after every change (default) |
| `.debounced(Duration)` | Writes once, after no further change for the given duration |
| `.manual` | Never saves automatically; call `save()` yourself |

When using `.debounced` or `.manual`, call `save()` before the app goes to the background.

## Output Format and Dates

| Format | Description |
|---|---|
| `.pretty` | Indented with sorted keys; readable and diff-friendly (default) |
| `.compact` | Single line; smallest file |

| Date strategy | Description |
|---|---|
| `.iso8601` | ISO 8601 string (default) |
| `.secondsSince1970` | Seconds since 1970 |
| `.millisecondsSince1970` | Milliseconds since 1970 |
| `.deferredToDate` | Foundation default (seconds since 2001) |

Reading and writing must use the same `dateStrategy`, otherwise decoding fails.

## Error Handling

```swift
await store.onError { error in
    switch error {
    case .immediate(let e): print("immediate:", e)
    case .debounced(let e): print("debounced:", e)
    case .manual(let e): print("manual:", e)
    }
}
```

- `update` only needs `try` when the closure you pass in can throw (`rethrows`)
- `set` and `save()` do not throw; failures go to `onError`
- `init`, `reload()`, and `deleteFile()` can still throw
- If the file exists but is corrupted, `init` throws a decoding error

## Differences from [WWPlistStore](https://github.com/William-Weng/WWPlistStore)

| | WWPlistStore | WWJSONStore |
|---|---|---|
| Format | binary / xml plist | compact / pretty JSON |
| `Date` | Native | Needs a `dateStrategy` (ISO 8601 by default) |
| `Data` | Native | Encoded as a base64 string |
| `nil` | Field omitted | Depends on the `Codable` implementation; usually omitted |
| Portability | Mostly Apple platforms | Readable and writable from any language |

## Limitations

- Every save rewrites the entire file, so it is not suited to large or frequently written data
- No querying; filter in memory when needed
- Use `String` keys for dictionaries. A `[Int: Value]` dictionary is encoded as an alternating array
- Add a `version` field to your model to make future migrations possible

For thousands of records or any need for queries, consider SQLite, SwiftData, or Core Data.

