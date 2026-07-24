// TodoApp.swift: app entry point, opens the single window that lists todos.

import SwiftUI

@main
struct TodoApp: App {
    var body: some Scene {
        WindowGroup {
            TodoListView()
        }
    }
}
