import Foundation
import Hummingbird
import HummingbirdTesting
import SharedModels
import Testing
@testable import backend

@Suite
struct CreateTodoTests {
    @Test
    func createReturnsCreatedStatusAndNewTodo() async throws {
        let router = buildRouter(store: TodoStore())
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            let body = try JSONEncoder().encode(CreateTodoRequest(title: "Buy milk"))
            try await client.execute(uri: "/todos", method: .post, body: ByteBuffer(data: body)) { response in
                #expect(response.status == .created)
                let todo = try JSONDecoder().decode(Todo.self, from: response.body)
                #expect(todo.title == "Buy milk")
                #expect(todo.isCompleted == false)
            }
        }
    }

    @Test
    func serverGeneratesIdentifierIgnoringClientSuppliedOne() async throws {
        let router = buildRouter(store: TodoStore())
        let app = Application(responder: router.buildResponder())
        let forgedId = UUID()

        try await app.test(.router) { client in
            let payload = "{\"title\":\"Buy milk\",\"id\":\"\(forgedId.uuidString)\"}"
            try await client.execute(uri: "/todos", method: .post, body: ByteBuffer(string: payload)) { response in
                #expect(response.status == .created)
                let todo = try JSONDecoder().decode(Todo.self, from: response.body)
                #expect(todo.id != forgedId)
            }
        }
    }

    @Test
    func createdTodoAppearsInSubsequentListRequest() async throws {
        let router = buildRouter(store: TodoStore())
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            let body = try JSONEncoder().encode(CreateTodoRequest(title: "Buy milk"))
            try await client.execute(uri: "/todos", method: .post, body: ByteBuffer(data: body)) { _ in }

            try await client.execute(uri: "/todos", method: .get) { response in
                let todos = try JSONDecoder().decode([Todo].self, from: response.body)
                #expect(todos.contains { $0.title == "Buy milk" })
            }
        }
    }

    @Test
    func rejectsWhitespaceOnlyTitle() async throws {
        let router = buildRouter(store: TodoStore())
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            let body = try JSONEncoder().encode(CreateTodoRequest(title: "   "))
            try await client.execute(uri: "/todos", method: .post, body: ByteBuffer(data: body)) { response in
                #expect(response.status == .badRequest)
            }
        }
    }
}
