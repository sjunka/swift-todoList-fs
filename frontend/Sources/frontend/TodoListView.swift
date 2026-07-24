// TodoListView.swift: the single window of the app, listing todos fetched from the backend
// and offering a text field to create new ones.

import SwiftUI
import SharedModels

struct TodoListView: View {
    @State private var viewModel = TodoListViewModel()

    var body: some View {
        VStack {
            TextField("New todo", text: $viewModel.newTodoTitle)
                .onSubmit {
                    Task { await viewModel.createTodo() }
                }
                .padding()

            List(viewModel.todos) { todo in
                HStack {
                    Text(todo.title)
                        .strikethrough(todo.isCompleted)
                        .foregroundStyle(todo.isCompleted ? .secondary : .primary)
                    Spacer()
                    if todo.isCompleted {
                        Image(systemName: "checkmark")
                    }
                    Button {
                        Task { await viewModel.deleteTodo(todo) }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    Task { await viewModel.toggleCompletion(of: todo) }
                }
            }
        }
        .frame(minWidth: 300, minHeight: 400)
        .task {
            await viewModel.loadTodos()
        }
    }
}
