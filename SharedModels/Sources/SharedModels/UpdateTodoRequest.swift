// UpdateTodoRequest.swift: the wire contract for updating a todo. Both fields are optional —
// nil means leave the stored value alone, not clear it. Lets one endpoint serve renaming and
// completion toggling without forcing a caller to resend fields it isn't changing.

public struct UpdateTodoRequest: Codable, Sendable {
    public var title: String?
    public var isCompleted: Bool?

    public init(title: String? = nil, isCompleted: Bool? = nil) {
        self.title = title
        self.isCompleted = isCompleted
    }
}
