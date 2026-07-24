import Foundation
import Hummingbird
import NIOCore
import SharedModels

actor TodoStore {
    private var todos: [UUID: Todo] = [:]

    func create(_ todo: Todo) {
        todos[todo.id] = todo
    }

    func read() -> [Todo] {
        todos.values.sorted { $0.id.uuidString < $1.id.uuidString }
    }

    func update(_ id: UUID, title: String, isCompleted: Bool) -> Todo? {
        guard var todo = todos[id] else { return nil }
        todo.title = title
        todo.isCompleted = isCompleted
        todos[id] = todo
        return todo
    }

    func delete(_ id: UUID) -> Bool {
        todos.removeValue(forKey: id) != nil
    }
}

let todoStore = TodoStore()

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

extension Todo: ResponseGenerator {
    public func response(from request: Request, context: some RequestContext) throws -> Response {
        try jsonResponse(self)
    }
}

@main
struct App {
    static func main() async throws {
        let router = Router()

        router.get("/todos") { _, context -> [Todo] in
            await todoStore.read()
        }

        router.post("/todos") { request, context -> Todo in
            let body = try await request.decode(as: CreateTodoRequest.self, context: context)
            let todo = Todo(title: body.title)
            await todoStore.create(todo)
            return todo
        }

        router.put("/todos/:id") { request, context -> Response in
            guard let uuid = extractIdFromPath(request) else {
                return try jsonResponse(["error": "Invalid id"], status: .badRequest)
            }
            let body = try await request.decode(as: UpdateTodoRequest.self, context: context)
            guard let updated = await todoStore.update(uuid, title: body.title, isCompleted: body.isCompleted) else {
                return try jsonResponse(["error": "Todo not found"], status: .notFound)
            }
            return try updated.response(from: request, context: context)
        }

        router.delete("/todos/:id") { request, context -> Response in
            guard let uuid = extractIdFromPath(request) else {
                return try jsonResponse(["error": "Invalid id"], status: .badRequest)
            }
            let deleted = await todoStore.delete(uuid)
            if deleted {
                return Response(status: .ok)
            } else {
                return try jsonResponse(["error": "Todo not found"], status: .notFound)
            }
        }

        let app = Application(router: router, configuration: .init(address: .hostname("127.0.0.1", port: 8080)))
        try await app.runService()
    }
}
