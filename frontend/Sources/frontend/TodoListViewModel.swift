// TodoListViewModel.swift: fetches todos from the backend over HTTP and publishes them to the
// view. Main-actor isolated since it drives UI state.

import Foundation
import SharedModels

@MainActor
@Observable
final class TodoListViewModel {
    private(set) var todos: [Todo] = []

    func loadTodos() async {
        do {
            let url = ServerConfig.baseURL.appendingPathComponent("todos")
            let (data, _) = try await URLSession.shared.data(from: url)
            todos = try JSONDecoder().decode([Todo].self, from: data)
        } catch {
            print("Failed to load todos: \(error)")
        }
    }
}
