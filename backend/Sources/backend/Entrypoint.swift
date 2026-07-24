// Entrypoint.swift: backend entry point. Wires up an actor-isolated in-memory todo store to a
// Hummingbird HTTP router and starts the server.

import Foundation
import Hummingbird
import SharedModels

@main
struct App {
    static func main() async throws {
        let todoStore = TodoStore(seed: [
            Todo(title: "Buy groceries"),
            Todo(title: "Write ticket 2 report")
        ])
        let router = buildRouter(store: todoStore)
        let app = Application(router: router, configuration: .init(address: .hostname(ServerAddress.host, port: ServerAddress.port)))
        print("Listening on \(ServerAddress.host):\(ServerAddress.port)")
        fflush(stdout)
        try await app.runService()
    }
}
