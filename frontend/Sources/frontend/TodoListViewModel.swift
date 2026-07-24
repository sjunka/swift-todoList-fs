// TodoListViewModel.swift: fetches todos from the backend over HTTP and publishes them to the
// view. Main-actor isolated since it drives UI state.

import Foundation
import SharedModels

@MainActor
@Observable
final class TodoListViewModel {
    private(set) var todos: [Todo] = []
    var newTodoTitle: String = ""

    func loadTodos() async {
        do {
            let url = ServerConfig.baseURL.appendingPathComponent("todos")
            let (data, _) = try await URLSession.shared.data(from: url)
            todos = try JSONDecoder().decode([Todo].self, from: data)
        } catch {
            print("Failed to load todos: \(error)")
        }
    }

    func toggleCompletion(of todo: Todo) async {
        do {
            try await send(
                path: "todos/\(todo.id)",
                method: "PUT",
                body: UpdateTodoRequest(isCompleted: !todo.isCompleted),
                expectedStatus: 200
            )
            await loadTodos()
        } catch {
            print("Failed to update todo: \(error)")
        }
    }

    func deleteTodo(_ todo: Todo) async {
        do {
            try await send(path: "todos/\(todo.id)", method: "DELETE", expectedStatus: 204)
            await loadTodos()
        } catch {
            print("Failed to delete todo: \(error)")
        }
    }

    func createTodo() async {
        let trimmedTitle = newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        do {
            try await send(
                path: "todos",
                method: "POST",
                body: CreateTodoRequest(title: trimmedTitle),
                expectedStatus: 201
            )
            newTodoTitle = ""
            await loadTodos()
        } catch {
            print("Failed to create todo: \(error)")
        }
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
            throw URLError(.badServerResponse)
        }
    }
}
