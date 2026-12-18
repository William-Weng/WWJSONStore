//
//  WWJSONStore.swift
//  WWJSONStore
//
//  Created by William.Weng on 2026/12/18.
//

import Foundation

/// 以 JSON 為後端的輕量儲存元件，適用於任何 `Codable & Sendable` 的資料
///
/// 整份資料常駐記憶體，所有修改都在 `value` 上進行 (存檔時整份以原子寫入的方式寫回磁碟；使用 `actor` 確保多執行緒下的讀寫安全)
public actor WWJSONStore<Value: Codable & Sendable> {
    
    public nonisolated let url: URL                                     // 檔案位置。標記為 `nonisolated`，不用 `await` 就能讀取
    public private(set) var value: Value                                // 目前記憶體中的資料。外部只能讀取，修改必須透過 `update` 或 `set`，這樣每次修改都會觸發存檔邏輯
    
    private let format: Format                                          // JSON 排版方式（compact / pretty）
    private let strategy: SaveStrategy                                  // 存檔策略（立即 / 延遲合併 / 手動）
    private let dateStrategy: DateStrategy                              // 日期的編碼與解碼方式
    
    private var pendingSave: Task<Void, Never>?                         // 等待中的延遲存檔任務，新的修改進來時會取消並重新計時
    private var errorHandler: (@Sendable (SaveStrategyError) -> Void)?  // 存檔失敗時的回呼，透過 `onError(_:)` 設定
    
    /// 建立儲存元件
    /// - Parameters:
    ///   - url: 檔案位置
    ///   - defaultValue: 檔案不存在時使用的預設值
    ///   - format: JSON 排版，預設為 `.pretty`
    ///   - strategy: 存檔策略，預設為 `.immediate`
    ///   - dateStrategy: 日期的編碼方式，預設為 `.iso8601`
    /// - Throws: 檔案存在但讀取或解碼失敗時拋出錯誤
    public init(url: URL, defaultValue: Value, format: Format = .pretty, strategy: SaveStrategy = .immediate, dateStrategy: DateStrategy = .iso8601) throws {

        self.url = url
        self.format = format
        self.strategy = strategy
        self.dateStrategy = dateStrategy

        if FileManager.default.fileExists(atPath: url.path) {
            let data = try Data(contentsOf: url)
            self.value = try Self.makeDecoder(dateStrategy).decode(Value.self, from: data)
        } else {
            self.value = defaultValue
        }
    }
}

// MARK: - 便利方法
public extension WWJSONStore {
    
    /// 組出預設檔案位置：`<directory>/<fileName>`
    /// - Parameters:
    ///   - fileName: 檔名，例如 `"data.json"`
    ///   - directory: 存放目錄，預設為 Documents
    static func defaultURL(fileName: String, directory: URL = .documentsDirectory) -> URL {
        directory.appending(path: fileName)
    }
}

// MARK: - 修改與存取
public extension WWJSONStore {

    /// 設定或更新存檔錯誤的回呼
    func onError(_ handler: (@Sendable (SaveStrategyError) -> Void)?) {
        errorHandler = handler
    }

    /// 就地修改資料，並依存檔策略觸發存檔。
    /// 只有 `body` 拋出的錯誤會往外拋；存檔錯誤走 `onError`。
    @discardableResult
    func update<R>(_ body: (inout Value) throws -> R) rethrows -> R {

        let result = try body(&value)
        scheduleSave()

        return result
    }

    /// 以新值取代整份資料，並依存檔策略觸發存檔
    func set(_ newValue: Value) {
        value = newValue
        scheduleSave()
    }

    /// 捨棄記憶體中的修改，重新從磁碟載入；會先取消等待中的延遲存檔。檔案不存在時，記憶體中的值維持不變。
    func reload() throws {

        pendingSave?.cancel()
        pendingSave = nil

        guard FileManager.default.fileExists(atPath: url.path) else { return }

        let data = try Data(contentsOf: url)
        value = try Self.makeDecoder(dateStrategy).decode(Value.self, from: data)
    }
    
    /// 立即寫入磁碟，並取消等待中的延遲存檔；失敗時會透過 `onError` 回報
    func save() {

        pendingSave?.cancel()
        pendingSave = nil

        do {
            try writeToDisk()
        } catch {
            report(error)
        }
    }

    /// 刪除磁碟上的檔案，記憶體中的資料不受影響
    func deleteFile() throws {

        pendingSave?.cancel()
        pendingSave = nil
        
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }
}

// MARK: - 內部實作
private extension WWJSONStore {

    /// 依設定建立 JSONEncoder
    static func makeEncoder(_ format: Format, _ dateStrategy: DateStrategy) -> JSONEncoder {
        
        let encoder = JSONEncoder()
        
        encoder.outputFormatting = format.outputFormatting
        encoder.dateEncodingStrategy = dateStrategy.encodingStrategy
        
        return encoder
    }

    /// 依設定建立 JSONDecoder
    static func makeDecoder(_ dateStrategy: DateStrategy) -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = dateStrategy.decodingStrategy
        return decoder
    }

    /// 依存檔策略決定何時寫入；在 `update` / `set` 修改資料後呼叫
    func scheduleSave() {
        
        switch strategy {
        case .immediate: save()                                 // 立即寫入
        case .debounced(let delay): debounceSave(delay: delay)  // 延遲合併寫入
        case .manual: break                                     // 不自動存檔，交給呼叫端
        }
    }

    /// 延遲合併存檔 (每次呼叫都會取消上一次的計時並重新等待，只有在 `delay` 期間內沒有新的修改，才會真正寫入)
    func debounceSave(delay: Duration) {

        // 取消上一次尚未執行的存檔任務，重新計時
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in

            // 被取消時 sleep 會拋錯，這裡用 try? 忽略，所以下一行要再檢查一次
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }

            // weak self：store 被釋放後，等待中的存檔就不會執行
            await self?.save()
        }
    }

    /// 實際編碼並原子寫入，錯誤直接拋出，由呼叫端統一處理
    func writeToDisk() throws {

        // 確保上層目錄存在（第一次存檔時目錄可能還沒建立）
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        // .atomic：先寫到暫存檔再替換，避免寫到一半造成檔案損毀
        let data = try Self.makeEncoder(format, dateStrategy).encode(value)
        try data.write(to: url, options: .atomic)
    }
    
    /// 依目前策略包裝錯誤後回報給 `onError`，讓呼叫端能分辨錯誤是在哪種存檔策略下發生的
    func report(_ error: Error) {

        let wrapped: SaveStrategyError

        switch strategy {
        case .immediate: wrapped = .immediate(error)
        case .debounced: wrapped = .debounced(error)
        case .manual: wrapped = .manual(error)
        }

        errorHandler?(wrapped)
    }
}
