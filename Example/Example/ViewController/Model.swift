//
//  Model.swift
//  Example
//
//  Created by William.Weng on 2026/12/18.
//

import Foundation

// MARK: - Model（巢狀結構都可以直接 Codable）
nonisolated struct Level: Codable, Sendable, Equatable {
    var id: Int
    var title: String
}

nonisolated struct AppData: Codable, Sendable {
    var version = 1
    var levels: [Level] = []
    var settings: [String: String] = [:]
    var updatedAt: Date?
}
