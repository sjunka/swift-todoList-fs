import Foundation
import Hummingbird
import HummingbirdTesting
import SharedModels
import Testing
@testable import backend

@Suite
struct DeleteTodoTests {
    @Test
    func deletingByIdentifierReturnsNoContent() async throws {
        let seed = Todo(title: "Buy milk")
        let router = buildRouter(store: TodoStore(seed: [seed]))
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            try await client.execute(uri: "/todos/\(seed.id)", method: .delete) { response in
                #expect(response.status == .noContent)
            }
        }
    }

    @Test
    func deletedTodoNoLongerAppearsInList() async throws {
        let seed = Todo(title: "Buy milk")
        let router = buildRouter(store: TodoStore(seed: [seed]))
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            try await client.execute(uri: "/todos/\(seed.id)", method: .delete) { _ in }
            try await client.execute(uri: "/todos", method: .get) { response in
                let todos = try JSONDecoder().decode([Todo].self, from: response.body)
                #expect(todos.isEmpty)
            }
        }
    }

    @Test
    func deletingAnUnknownIdentifierReturnsNotFound() async throws {
        let router = buildRouter(store: TodoStore())
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            try await client.execute(uri: "/todos/\(UUID())", method: .delete) { response in
                #expect(response.status == .notFound)
            }
        }
    }

    @Test
    func deletingTheSameTodoTwiceReturnsNotFoundTheSecondTime() async throws {
        let seed = Todo(title: "Buy milk")
        let router = buildRouter(store: TodoStore(seed: [seed]))
        let app = Application(responder: router.buildResponder())

        try await app.test(.router) { client in
            try await client.execute(uri: "/todos/\(seed.id)", method: .delete) { _ in }
            try await client.execute(uri: "/todos/\(seed.id)", method: .delete) { response in
                #expect(response.status == .notFound)
            }
        }
    }
}
