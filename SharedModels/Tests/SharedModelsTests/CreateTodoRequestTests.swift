import Foundation
import Testing
@testable import SharedModels

@Suite
struct CreateTodoRequestTests {
    @Test
    func encodesOnlyTitle() throws {
        let request = CreateTodoRequest(title: "Buy milk")
        let data = try JSONEncoder().encode(request)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        #expect(object?.keys.sorted() == ["title"])
        #expect(object?["title"] as? String == "Buy milk")
    }

    @Test
    func decodesFromTitleOnlyPayload() throws {
        let data = Data(#"{"title":"Buy milk"}"#.utf8)
        let request = try JSONDecoder().decode(CreateTodoRequest.self, from: data)

        #expect(request.title == "Buy milk")
    }

    @Test
    func ignoresClientSuppliedIdentifierField() throws {
        let data = Data(#"{"title":"Buy milk","id":"00000000-0000-0000-0000-000000000000"}"#.utf8)
        let request = try JSONDecoder().decode(CreateTodoRequest.self, from: data)

        #expect(request.title == "Buy milk")
    }
}
