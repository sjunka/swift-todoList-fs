// TodoListViewModel.swift: fetches todos from the backend over HTTP and publishes them to the
// view. Main-actor isolated since it drives UI state.

import Foundation
import SharedModels

@MainActor
@Observable
final class TodoListViewModel {
    private(set) var todos: [Todo] = []
    private(set) var errorMessage: String?
    var newTodoTitle: String = ""

    private var retryAction: (() async -> Void)?

    func loadTodos() async {
        await run(retry: { await self.loadTodos() }) {
            try await fetchTodos()
        }
    }

    func toggleCompletion(of todo: Todo) async {
        await run(retry: { await self.toggleCompletion(of: todo) }) {
            try await send(
                path: "todos/\(todo.id)",
                method: "PUT",
                body: UpdateTodoRequest(isCompleted: !todo.isCompleted),
                expectedStatus: 200
            )
            try await fetchTodos()
        }
    }

    func deleteTodo(_ todo: Todo) async {
        await run(retry: { await self.deleteTodo(todo) }) {
            try await send(path: "todos/\(todo.id)", method: "DELETE", expectedStatus: 204)
            try await fetchTodos()
        }
    }

    func createTodo() async {
        let trimmedTitle = newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        await run(retry: { await self.createTodo() }) {
            try await send(
                path: "todos",
                method: "POST",
                body: CreateTodoRequest(title: trimmedTitle),
                expectedStatus: 201
            )
            newTodoTitle = ""
            try await fetchTodos()
        }
    }

    private func fetchTodos() async throws {
        let url = ServerConfig.baseURL.appendingPathComponent("todos")
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw UnexpectedStatusCode(statusCode: statusCode)
        }
        todos = try JSONDecoder().decode([Todo].self, from: data)
    }

    func retryLastFailedAction() async {
        await retryAction?()
    }

    private func run(retry: @escaping () async -> Void, _ work: () async throws -> Void) async {
        do {
            try await work()
            errorMessage = nil
            retryAction = nil
        } catch {
            errorMessage = message(for: error)
            retryAction = retry
        }
    }

    private func message(for error: Error) -> String {
        if let unexpectedStatus = error as? UnexpectedStatusCode {
            return "The server responded with an error (status \(unexpectedStatus.statusCode))."
        }
        return "Couldn't reach the server: \(error.localizedDescription)"
    }

    private func send(path: String, method: String, body: some Encodable, expectedStatus: Int) async throws {
        var request = URLRequest(url: ServerConfig.baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        try await send(request, expectedStatus: expectedStatus)
    }

    private func send(path: String, method: String, expectedStatus: Int) async throws {
        var request = URLRequest(url: ServerConfig.baseURL.appendingPathComponent(path))
        request.httpMethod = method
        try await send(request, expectedStatus: expectedStatus)
    }

    private func send(_ request: URLRequest, expectedStatus: Int) async throws {
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == expectedStatus else {
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw UnexpectedStatusCode(statusCode: statusCode)
        }
    }
}

/// Thrown when the server responds but not with the status code a request expected, so it can be
/// told apart from a connection-level failure (refused connection, timeout, etc.).
private struct UnexpectedStatusCode: Error {
    let statusCode: Int
}
