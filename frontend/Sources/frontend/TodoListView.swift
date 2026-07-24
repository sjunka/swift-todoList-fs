// TodoListView.swift: the single window of the app, listing todos fetched from the backend.

import SwiftUI
import SharedModels

struct TodoListView: View {
    @State private var viewModel = TodoListViewModel()

    var body: some View {
        List(viewModel.todos) { todo in
            HStack {
                Text(todo.title)
                Spacer()
                if todo.isCompleted {
                    Image(systemName: "checkmark")
                }
            }
        }
        .frame(minWidth: 300, minHeight: 400)
        .task {
            await viewModel.loadTodos()
        }
    }
}
