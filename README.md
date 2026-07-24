# Swift Todo Monorepo

A minimal full-stack todo app: a Hummingbird REST API, a SwiftUI client, and a
shared Swift package that defines the contract between them. Built as a
learning exercise, ticket by ticket — see the [Blocked by] chain on issue #7
for the build order.

## Architecture

Three packages, one direction of dependency:

```
SharedModels  <---  backend
      ^
      |
   frontend
```

`SharedModels` has no dependency on either app. `backend` and `frontend` both
depend on it and never on each other. The client talks to the server only
over HTTP.

### Why three packages instead of one

The point of the exercise is that client and server *cannot* silently drift
apart on wire format — `Todo`, `CreateTodoRequest`, and `UpdateTodoRequest`
are defined once, in `SharedModels`, and both sides compile against the same
type. The cost is real: three `Package.swift` manifests, three build graphs,
and a change to a shared type touches two consumers instead of one. For a
three-type contract that cost is small; it would not stay small if the
domain grew much past this.

### Why macOS instead of the iOS the original brief asked for

[`GOAL.md`](GOAL.md) (the original prompt, left untouched — see ticket #7)
asked for a SwiftUI *iOS* frontend. The frontend target here builds for
macOS 14+ instead. Cost: no touch-input testing, no iOS-only APIs, and the
UI shown in this repo is a desktop window, not a phone screen. Benefit: it
runs with `swift run` and no simulator, so anyone with `swift build` can see
the whole stack working without opening Xcode or booting a simulator. Since
`SharedModels` still targets iOS 17+ as well, retargeting `frontend` at an
iOS platform later would not require touching the contract layer.

### Why the server owns identity

`CreateTodoRequest` carries only a `title`. A client cannot supply or forge
an `id` or an `isCompleted` value at creation time — `Todo.init` always
mints a fresh `UUID` and defaults `isCompleted` to `false` server-side. Cost:
the client can't do offline-first creation with a pre-assigned id it later
reconciles; every create is a round trip before the item has a real
identity.

### Why one partial-update endpoint instead of a toggle

`PUT /todos/:id` takes an `UpdateTodoRequest` with two optional fields:
`title` and `isCompleted`. `nil` means "leave this alone," not "clear it."
One endpoint serves renaming and completion-toggling, so the client sends
only the field it's changing. Cost: the semantics of "optional means
untouched" have to be documented and remembered — a naive reader could
expect `nil` to mean "clear the title," which it explicitly does not.

### Why the client refetches the whole list after every mutation

`TodoListViewModel` calls `fetchTodos()` after every create, update, and
delete rather than merging the single returned `Todo` into local state. Cost:
an extra round trip per mutation, and it won't scale to a list large enough
for that refetch to be noticeable. Benefit: the client never has to
reconcile ordering, or handle a create/delete racing another client's write
— the server's list is always the source of truth, and there is no local
merge logic to get subtly wrong.

### Why an actor rather than a lock

`TodoStore` (`backend/Sources/backend/App.swift`) is a Swift `actor`, not a
class guarded by `NSLock` or `DispatchSemaphore`. Swift 6 strict concurrency
checking means a lock-guarded class needs `@unchecked Sendable` and manual
discipline to prove every access is guarded — the compiler can't check it.
An actor gets the same mutual exclusion with the compiler enforcing isolation
at every call site; the cost is that every store method becomes `async`, so
callers (the route handlers) must `await` even trivial reads.

### Why there are no tests for the documentation itself, but why the app has some anyway

The original brief (`GOAL.md`) said not to include tests. That guidance was
overridden as the ticket chain went on: `backend`, `frontend`, and
`SharedModels` each ended up with a test target once the contract got
non-trivial enough (partial updates, retry-on-failure, request-decoding
edge cases) that "no tests" would have cost more than it saved. Where a
seam still has none — end-to-end tests exercising both processes over a
real socket, and UI/snapshot tests for `TodoListView` — is because a
process-boundary or UI-rendering seam needs a different test strategy
(`HummingbirdTesting` against a real port, or `ViewInspector`/snapshot
tooling) than the in-process router tests and view-model tests already
written. Deferring those costs nothing today because the existing tests
already cover the router's behavior and the view model's request-building
logic — the missing layer is "does the real socket and rendered view agree
with that," which nothing currently exercises or blocks.

## Folder map

```
SharedModels/
  Package.swift
  Sources/SharedModels/
    Todo.swift                 — the wire contract for a todo item
    CreateTodoRequest.swift    — POST /todos request body
    UpdateTodoRequest.swift    — PUT /todos/:id request body
    ServerAddress.swift        — host/port shared by server and client
  Tests/SharedModelsTests/     — Codable edge cases for the two request types

backend/
  Package.swift
  Sources/backend/
    App.swift                 — TodoStore actor + router (GET/POST/PUT/DELETE /todos)
    Entrypoint.swift          — @main, seeds the store, starts the HTTP server
  Tests/backendTests/         — router tests via HummingbirdTesting, no real socket

frontend/
  Package.swift
  Sources/frontend/
    TodoApp.swift              — @main, opens the one window
    TodoListView.swift         — the list UI: create, toggle, delete, error banner
    TodoListViewModel.swift    — HTTP calls, retry-on-failure state
    ServerConfig.swift         — base URL built from SharedModels.ServerAddress
  Tests/frontendTests/        — view-model tests against a stubbed URLProtocol
```

## Running it

Requires Swift 6 and Xcode 16 (or a Swift 6 toolchain) on macOS.

Start the backend first — the frontend needs it running at `127.0.0.1:8080`:

```bash
cd backend
swift run backend
# Listening on 127.0.0.1:8080
```

In a second terminal, run the frontend:

```bash
cd frontend
swift run frontend
```

A window opens showing the two seeded todos ("Buy groceries", "Write ticket
2 report"). Type in the text field and press Return to create one, tap a row
to toggle completion, tap the trash icon to delete.

Run the test suites (each package independently, from its own directory):

```bash
cd SharedModels && swift test
cd backend && swift test
cd frontend && swift test
```

## API contract

Base URL: `http://127.0.0.1:8080`. All bodies are JSON.

### `GET /todos` — list all todos

```bash
curl http://127.0.0.1:8080/todos
```
```json
[{"id":"BF55A47D-7D6C-4AEB-92D5-52DB6014EE09","title":"Buy groceries","isCompleted":false}]
```

### `POST /todos` — create a todo

Only `title` is accepted; a blank or whitespace-only title is rejected.

```bash
curl -X POST http://127.0.0.1:8080/todos \
  -H 'Content-Type: application/json' \
  -d '{"title":"Write the README"}'
```
```json
{"id":"EC85D536-5110-4DB2-816F-A3D9A128DB03","title":"Write the README","isCompleted":false}
```
Status `201 Created`. A blank title returns `400` with `{"error":"Title must not be empty"}`.

### `PUT /todos/:id` — partially update a todo

Both fields are optional; omitted fields are left unchanged.

```bash
curl -X PUT http://127.0.0.1:8080/todos/BF55A47D-7D6C-4AEB-92D5-52DB6014EE09 \
  -H 'Content-Type: application/json' \
  -d '{"isCompleted":true}'
```
```json
{"id":"BF55A47D-7D6C-4AEB-92D5-52DB6014EE09","title":"Buy groceries","isCompleted":true}
```
Status `200 OK`. An unknown id returns `404` with `{"error":"Todo not found"}`.

### `DELETE /todos/:id` — delete a todo

```bash
curl -X DELETE http://127.0.0.1:8080/todos/BF55A47D-7D6C-4AEB-92D5-52DB6014EE09
```
No body, status `204 No Content`. An unknown or already-deleted id returns
`404` with `{"error":"Todo not found"}`.

Every example above was run against a live `swift run backend` instance
while writing this document.
