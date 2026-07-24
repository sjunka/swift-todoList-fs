import Foundation
import Testing
@testable import SharedModels

@Suite
struct UpdateTodoRequestTests {
    @Test
    func decodesCompletionOnlyPayloadLeavingTitleNil() throws {
        let data = Data(#"{"isCompleted":true}"#.utf8)
        let request = try JSONDecoder().decode(UpdateTodoRequest.self, from: data)

        #expect(request.title == nil)
        #expect(request.isCompleted == true)
    }

    @Test
    func decodesTitleOnlyPayloadLeavingCompletionNil() throws {
        let data = Data(#"{"title":"Buy oat milk"}"#.utf8)
        let request = try JSONDecoder().decode(UpdateTodoRequest.self, from: data)

        #expect(request.title == "Buy oat milk")
        #expect(request.isCompleted == nil)
    }

    @Test
    func encodesOnlySetFields() throws {
        let request = UpdateTodoRequest(isCompleted: true)
        let data = try JSONEncoder().encode(request)
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        #expect(object?.keys.sorted() == ["isCompleted"])
    }
}
