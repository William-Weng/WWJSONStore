//
//  Constant.swift
//  WWJSONStore
//
//  Created by William.Weng on 2026/12/18.
//

import Foundation

// MARK: - 設定型別
public extension WWJSONStore {

    /// 控制記憶體中的資料何時寫回磁碟
    enum SaveStrategy: Sendable {
        
        case immediate              // 每次修改（`update` / `set`）後立即寫入磁碟
        case debounced(Duration)    // 將短時間內的多次修改合併成一次寫入 (在指定時間內沒有新的修改後，才會執行存檔)
        case manual                 // 不自動存檔，由呼叫端自行呼叫 `save()`
    }
    
    /// 存檔失敗的錯誤，標示失敗發生時使用的存檔策略
    enum SaveStrategyError: Error {
        
        case immediate(Error)       // 立即寫入的錯誤
        case debounced(Error)       // 延遲合併寫入的錯誤
        case manual(Error)          // 不自動存檔的錯誤
    }
    
    /// JSON 檔案在磁碟上的排版方式
    enum Format: Sendable {
        
        case compact                // 單行 JSON，檔案最小
        case pretty                 // 縮排並依 key 排序，易讀且適合版本控制
    }

    /// `Date` 在 JSON 中的編碼與解碼方式。
    enum DateStrategy: Sendable {
        
        case iso8601                // ISO 8601 字串，例如 `2026-12-18T09:30:00Z`
        case secondsSince1970       // 自 1970 年起的秒數（數字）
        case millisecondsSince1970  // 自 1970 年起的毫秒數（數字）
        case deferredToDate         // Foundation 預設值（自 2001 年起的秒數）
    }
}

// MARK: - SaveStrategyError
public extension WWJSONStore.SaveStrategyError {
    
    /// 底層真正的錯誤
    var underlying: Error {
        
        switch self {
        case .immediate(let error), .debounced(let error), .manual(let error): return error
        }
    }
}

// MARK: - Foundation 型別轉換
extension WWJSONStore.Format {

    /// 對應 `JSONEncoder.outputFormatting`
    var outputFormatting: JSONEncoder.OutputFormatting {
        
        switch self {
        case .compact: return []
        case .pretty: return [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        }
    }
}

// MARK: - DateStrategy
extension WWJSONStore.DateStrategy {

    /// 對應 `JSONEncoder` 的日期編碼策略
    var encodingStrategy: JSONEncoder.DateEncodingStrategy {
        
        switch self {
        case .iso8601: return .iso8601
        case .secondsSince1970: return .secondsSince1970
        case .millisecondsSince1970: return .millisecondsSince1970
        case .deferredToDate: return .deferredToDate
        }
    }

    /// 對應 `JSONDecoder` 的日期解碼策略。
    var decodingStrategy: JSONDecoder.DateDecodingStrategy {
        
        switch self {
        case .iso8601: return .iso8601
        case .secondsSince1970: return .secondsSince1970
        case .millisecondsSince1970: return .millisecondsSince1970
        case .deferredToDate: return .deferredToDate
        }
    }
}
