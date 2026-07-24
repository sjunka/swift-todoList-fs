import Foundation
import SharedModels
import Testing
@testable import frontend

private enum StubResponse {
    case success(Int, Data)
    case connectionFailure
}

private final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) -> StubResponse)?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        switch handler(request) {
        case .success(let statusCode, let data):
            let response = HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        case .connectionFailure:
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost))
        }
    }

    override func stopLoading() {}
}

@Suite(.serialized)
struct TodoListViewModelTests {
    @Test
    func emptyTitleIsRejectedWithoutSendingARequest() async {
        var requestSent = false
        StubURLProtocol.handler = { _ in
            requestSent = true
            return .success(201, Data())
        }
        URLProtocol.registerClass(StubURLProtocol.self)
        defer {
            StubURLProtocol.handler = nil
            URLProtocol.unregisterClass(StubURLProtocol.self)
        }

        let viewModel = await TodoListViewModel()
        await MainActor.run { viewModel.newTodoTitle = "   " }
        await viewModel.createTodo()

        #expect(requestSent == false)
        #expect(await viewModel.newTodoTitle == "   ")
    }

    @Test
    func successfulCreateClearsFieldAndRefetchesList() async throws {
        var getRequestCount = 0
        StubURLProtocol.handler = { request in
            if request.httpMethod == "POST" {
                return .success(201, Data())
            }
            getRequestCount += 1
            return .success(200, Data(#"[{"id":"00000000-0000-0000-0000-000000000001","title":"Buy milk","isCompleted":false}]"#.utf8))
        }
        URLProtocol.registerClass(StubURLProtocol.self)
        defer {
            StubURLProtocol.handler = nil
            URLProtocol.unregisterClass(StubURLProtocol.self)
        }

        let viewModel = await TodoListViewModel()
        await MainActor.run { viewModel.newTodoTitle = "Buy milk" }
        await viewModel.createTodo()

        #expect(await viewModel.newTodoTitle == "")
        #expect(getRequestCount == 1)
        #expect(await viewModel.todos.map(\.title) == ["Buy milk"])
    }

    @Test
    func failedCreateRetainsTypedText() async throws {
        StubURLProtocol.handler = { _ in .success(500, Data()) }
        URLProtocol.registerClass(StubURLProtocol.self)
        defer {
            StubURLProtocol.handler = nil
            URLProtocol.unregisterClass(StubURLProtocol.self)
        }

        let viewModel = await TodoListViewModel()
        await MainActor.run { viewModel.newTodoTitle = "Buy milk" }
        await viewModel.createTodo()

        #expect(await viewModel.newTodoTitle == "Buy milk")
    }

    @Test
    func togglingCompletionSendsPatchAndRefetchesList() async throws {
        var putRequestBody: Data?
        StubURLProtocol.handler = { request in
            if request.httpMethod == "PUT" {
                putRequestBody = request.httpBodyStreamData() ?? request.httpBody
                return .success(200, Data())
            }
            return .success(200, Data(#"[{"id":"00000000-0000-0000-0000-000000000001","title":"Buy milk","isCompleted":true}]"#.utf8))
        }
        URLProtocol.registerClass(StubURLProtocol.self)
        defer {
            StubURLProtocol.handler = nil
            URLProtocol.unregisterClass(StubURLProtocol.self)
        }

        let viewModel = await TodoListViewModel()
        let todo = Todo(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, title: "Buy milk", isCompleted: false)
        await viewModel.toggleCompletion(of: todo)

        #expect(putRequestBody != nil)
        #expect(await viewModel.todos.first?.isCompleted == true)
    }

    @Test
    func deletingTodoSendsDeleteAndRefetchesList() async throws {
        var deleteRequestMethod: String?
        var getRequestCount = 0
        StubURLProtocol.handler = { request in
            if request.httpMethod == "DELETE" {
                deleteRequestMethod = request.httpMethod
                return .success(204, Data())
            }
            getRequestCount += 1
            return .success(200, Data("[]".utf8))
        }
        URLProtocol.registerClass(StubURLProtocol.self)
        defer {
            StubURLProtocol.handler = nil
            URLProtocol.unregisterClass(StubURLProtocol.self)
        }

        let viewModel = await TodoListViewModel()
        let todo = Todo(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, title: "Buy milk", isCompleted: false)
        await viewModel.deleteTodo(todo)

        #expect(deleteRequestMethod == "DELETE")
        #expect(getRequestCount == 1)
        #expect(await viewModel.todos.isEmpty)
    }

    @Test
    func serverErrorSetsMessageAndRetryRepeatsTheSameRequest() async throws {
        var requestCount = 0
        StubURLProtocol.handler = { _ in
            requestCount += 1
            return requestCount == 1 ? .success(500, Data()) : .success(200, Data("[]".utf8))
        }
        URLProtocol.registerClass(StubURLProtocol.self)
        defer {
            StubURLProtocol.handler = nil
            URLProtocol.unregisterClass(StubURLProtocol.self)
        }

        let viewModel = await TodoListViewModel()
        await viewModel.loadTodos()

        #expect(await viewModel.errorMessage?.contains("500") == true)

        await viewModel.retryLastFailedAction()

        #expect(requestCount == 2)
        #expect(await viewModel.errorMessage == nil)
    }

    @Test
    func connectionFailureAndServerErrorProduceDifferentMessages() async throws {
        StubURLProtocol.handler = { _ in .success(500, Data()) }
        URLProtocol.registerClass(StubURLProtocol.self)
        let viewModel = await TodoListViewModel()
        await viewModel.loadTodos()
        let serverErrorMessage = await viewModel.errorMessage

        StubURLProtocol.handler = { _ in .connectionFailure }
        let connectionViewModel = await TodoListViewModel()
        await connectionViewModel.loadTodos()
        let connectionErrorMessage = await connectionViewModel.errorMessage

        StubURLProtocol.handler = nil
        URLProtocol.unregisterClass(StubURLProtocol.self)

        #expect(serverErrorMessage?.contains("status") == true)
        #expect(connectionErrorMessage?.contains("status") == false)
        #expect(serverErrorMessage != connectionErrorMessage)
    }
}

private extension URLRequest {
    func httpBodyStreamData() -> Data? {
        guard let stream = httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 1024
        var buffer = [UInt8](repeating: 0, count: bufferSize)
        while stream.hasBytesAvailable {
            let read = stream.read(&buffer, maxLength: bufferSize)
            if read > 0 { data.append(buffer, count: read) }
            else { break }
        }
        return data
    }
}
