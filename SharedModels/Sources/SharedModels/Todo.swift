// Todo.swift: the shared data contract for a single todo item. Both backend and frontend
// depend on this package so they agree on the wire format without depending on each other.

import Foundation

public struct Todo: Codable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var isCompleted: Bool

    public init(id: UUID = UUID(), title: String, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}
