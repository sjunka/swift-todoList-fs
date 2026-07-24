# Full-Stack Swift Monorepo Todo Application Prompt

Act as an expert Full-Stack Swift Developer. Generate a complete, minimal, and fully functioning Todo application code solution using a monorepo setup. The application consists of a Hummingbird (v2.x) REST API backend server, a SwiftUI iOS frontend application, and a shared local Swift Package for data models.

Do not include unit tests, deployment configurations, or complex database setups. Use in-memory storage for simplicity. Ensure all Swift code adheres to Swift 6 concurrency safety standards using modern async/await syntax.

Structure the response by outputting the specific files and code blocks listed below.

---

# 1. SHARED DTO MODULE

Create a shared data model package so both the frontend and backend can share the exact same structural contract.

## File: `SharedModels/Package.swift`

- Provide a standard Package definition named `SharedModels` targeting macOS 14+ / iOS 17+.
- Export a library named `SharedModels`.

## File: `SharedModels/Sources/SharedModels/Todo.swift`

- Create a `Todo` struct that conforms to `Codable` and `Identifiable`.
- Properties:
  - `id: UUID`
  - `title: String`
  - `isCompleted: Bool`

---

# 2. HUMMINGBIRD BACKEND REST API

Create a lightweight REST API server using Hummingbird 2.x.

## File: `backend/Package.swift`

- Define a package targeting macOS 14+ or Linux.
- Add dependencies for Hummingbird (`com.hummingbird-project/hummingbird`).
- Add the local package dependency:

  ```swift
  .package(path: "../SharedModels")
  ```
