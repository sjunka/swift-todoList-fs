import Foundation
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
}
