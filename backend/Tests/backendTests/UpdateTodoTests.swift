import Foundation
import Hummingbird
import HummingbirdTesting
import SharedModels
import Testing
@testable import backend

@Suite
struct UpdateTodoTests {
    @Test
    func updatingByIdentifierReturnsTheUpdatedTodo() async throws {
        let seed = Todo(title: "Buy milk")
        let router = buildRouter(store: TodoStore(seed: [seed]))
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            let body = try JSONEncoder().encode(UpdateTodoRequest(isCompleted: true))
            try await client.execute(uri: "/todos/\(seed.id)", method: .put, body: ByteBuffer(data: body)) { response in
                #expect(response.status == .ok)
                let todo = try JSONDecoder().decode(Todo.self, from: response.body)
                #expect(todo.isCompleted == true)
            }
        }
    }

    @Test
    func supplyingOnlyCompletionLeavesTitleUnchanged() async throws {
        let seed = Todo(title: "Buy milk")
        let router = buildRouter(store: TodoStore(seed: [seed]))
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            let body = try JSONEncoder().encode(UpdateTodoRequest(isCompleted: true))
            try await client.execute(uri: "/todos/\(seed.id)", method: .put, body: ByteBuffer(data: body)) { response in
                let todo = try JSONDecoder().decode(Todo.self, from: response.body)
                #expect(todo.title == "Buy milk")
            }
        }
    }

    @Test
    func supplyingOnlyTitleLeavesCompletionUnchanged() async throws {
        let seed = Todo(title: "Buy milk", isCompleted: true)
        let router = buildRouter(store: TodoStore(seed: [seed]))
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            let body = try JSONEncoder().encode(UpdateTodoRequest(title: "Buy oat milk"))
            try await client.execute(uri: "/todos/\(seed.id)", method: .put, body: ByteBuffer(data: body)) { response in
                let todo = try JSONDecoder().decode(Todo.self, from: response.body)
                #expect(todo.title == "Buy oat milk")
                #expect(todo.isCompleted == true)
            }
        }
    }

    @Test
    func updatingAnUnknownIdentifierReturnsNotFound() async throws {
        let router = buildRouter(store: TodoStore())
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            let body = try JSONEncoder().encode(UpdateTodoRequest(isCompleted: true))
            try await client.execute(uri: "/todos/\(UUID())", method: .put, body: ByteBuffer(data: body)) { response in
                #expect(response.status == .notFound)
            }
        }
    }
}
