import Foundation
import SharedModels
import Testing
@testable import frontend

private final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let (statusCode, data) = handler(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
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
            return (201, Data())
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
                return (201, Data())
            }
            getRequestCount += 1
            return (200, Data(#"[{"id":"00000000-0000-0000-0000-000000000001","title":"Buy milk","isCompleted":false}]"#.utf8))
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
        StubURLProtocol.handler = { _ in (500, Data()) }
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
                return (200, Data())
            }
            return (200, Data(#"[{"id":"00000000-0000-0000-0000-000000000001","title":"Buy milk","isCompleted":true}]"#.utf8))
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
                return (204, Data())
            }
            getRequestCount += 1
            return (200, Data("[]".utf8))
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
