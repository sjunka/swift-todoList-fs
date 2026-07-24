// CreateTodoRequest.swift: the wire contract for creating a todo. Carries only a title —
// the server owns identity and completion state, so a client cannot supply or forge either.

public struct CreateTodoRequest: Codable, Sendable {
    public let title: String

    public init(title: String) {
        self.title = title
    }
}
