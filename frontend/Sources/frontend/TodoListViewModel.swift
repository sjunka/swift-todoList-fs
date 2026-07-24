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
            var request = URLRequest(url: ServerConfig.baseURL.appendingPathComponent("todos/\(todo.id)"))
            request.httpMethod = "PUT"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(UpdateTodoRequest(isCompleted: !todo.isCompleted))

            let (_, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }

            await loadTodos()
        } catch {
            print("Failed to update todo: \(error)")
        }
    }

    func createTodo() async {
        let trimmedTitle = newTodoTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        do {
            var request = URLRequest(url: ServerConfig.baseURL.appendingPathComponent("todos"))
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(CreateTodoRequest(title: trimmedTitle))

            let (_, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 201 else {
                throw URLError(.badServerResponse)
            }

            newTodoTitle = ""
            await loadTodos()
        } catch {
            print("Failed to create todo: \(error)")
        }
    }
}
