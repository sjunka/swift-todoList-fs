// main.swift: backend entry point. Wires up an actor-isolated in-memory todo store to a
// Hummingbird HTTP router and starts the server.

import Foundation
import Hummingbird
import NIOCore
import SharedModels

actor TodoStore {
    private var todos: [UUID: Todo] = [:]
    private var order: [UUID] = []

    init(seed: [Todo] = []) {
        for todo in seed {
            order.append(todo.id)
            todos[todo.id] = todo
        }
    }

    func create(_ todo: Todo) {
        if todos[todo.id] == nil { order.append(todo.id) }
        todos[todo.id] = todo
    }

    func read() -> [Todo] {
        order.compactMap { todos[$0] }
    }

    func update(_ id: UUID, title: String, isCompleted: Bool) -> Todo? {
        guard var todo = todos[id] else { return nil }
        todo.title = title
        todo.isCompleted = isCompleted
        todos[id] = todo
        return todo
    }

    func delete(_ id: UUID) -> Bool {
        guard todos.removeValue(forKey: id) != nil else { return false }
        order.removeAll { $0 == id }
        return true
    }
}

let todoStore = TodoStore(seed: [
    Todo(title: "Buy groceries"),
    Todo(title: "Write ticket 2 report")
])

struct CreateTodoRequest: Decodable {
    let title: String
}

struct UpdateTodoRequest: Decodable {
    let title: String
    let isCompleted: Bool
}

func jsonResponse<T: Encodable>(_ value: T, status: HTTPResponse.Status = .ok) throws -> Response {
    let encoder = JSONEncoder()
    let data = try encoder.encode(value)
    var buffer = ByteBufferAllocator().buffer(capacity: data.count)
    buffer.writeBytes(data)
    var headers = HTTPFields()
    headers[.contentType] = "application/json"
    return Response(status: status, headers: headers, body: ResponseBody(byteBuffer: buffer))
}

func extractIdFromPath(_ request: Request) -> UUID? {
    guard let idStr = request.uri.path.components(separatedBy: "/").last, !idStr.isEmpty else {
        return nil
    }
    return UUID(uuidString: idStr)
}

func errorResponse(_ message: String, status: HTTPResponse.Status) throws -> Response {
    try jsonResponse(["error": message], status: status)
}

@main
struct App {
    static func main() async throws {
        let router = Router()

        router.get("/todos") { _, context -> Response in
            try jsonResponse(await todoStore.read())
        }

        router.post("/todos") { request, context -> Response in
            let body = try await request.decode(as: CreateTodoRequest.self, context: context)
            let todo = Todo(title: body.title)
            await todoStore.create(todo)
            return try jsonResponse(todo, status: .created)
        }

        router.put("/todos/:id") { request, context -> Response in
            guard let uuid = extractIdFromPath(request) else {
                return try errorResponse("Invalid id", status: .badRequest)
            }
            let body = try await request.decode(as: UpdateTodoRequest.self, context: context)
            guard let updated = await todoStore.update(uuid, title: body.title, isCompleted: body.isCompleted) else {
                return try errorResponse("Todo not found", status: .notFound)
            }
            return try jsonResponse(updated)
        }

        router.delete("/todos/:id") { request, context -> Response in
            guard let uuid = extractIdFromPath(request) else {
                return try errorResponse("Invalid id", status: .badRequest)
            }
            let deleted = await todoStore.delete(uuid)
            if deleted {
                return Response(status: .ok)
            } else {
                return try errorResponse("Todo not found", status: .notFound)
            }
        }

        let app = Application(router: router, configuration: .init(address: .hostname(ServerAddress.host, port: ServerAddress.port)))
        print("Listening on \(ServerAddress.host):\(ServerAddress.port)")
        fflush(stdout)
        try await app.runService()
    }
}
