import Foundation
@testable import LGRemote

final class MockTransport: WebSocketTransport {

    var onEvent: ((TransportEvent) -> Void)?

    private(set) var sentFrames: [[String: Any]] = []
    private(set) var connectCount = 0
    private(set) var closed = false

    func connect(to url: URL) {
        connectCount += 1
    }

    func send(text: String) {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data, options: []),
              let frame = object as? [String: Any] else { return }
        sentFrames.append(frame)
    }

    func close() {
        closed = true
    }

    func emit(_ event: TransportEvent) {
        onEvent?(event)
    }

    func emitJSON(_ json: [String: Any]) {
        emit(.text(serialize(json)))
    }

    private func serialize(_ json: [String: Any]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: json, options: [])
        return String(data: data, encoding: .utf8)!
    }
}
