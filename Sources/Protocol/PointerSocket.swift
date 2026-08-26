import Foundation
import CoreGraphics

final class PointerSocket {

    let host: String
    private let transportProvider: () -> WebSocketTransport
    private var transport: WebSocketTransport?
    private(set) var isOpen = false

    init(host: String, transportProvider: @escaping () -> WebSocketTransport = { StarscreamTransport() }) {
        self.host = host
        self.transportProvider = transportProvider
    }

    func open(completion: @escaping (Bool) -> Void) {
        if isOpen {
            completion(true)
            return
        }
        guard let url = URL(string: "ws://\(host):\(LGWebOSClient.port)/ssap://pointer/inputSocket?type=pointer") else {
            completion(false)
            return
        }
        let transport = transportProvider()
        transport.onEvent = { [weak self] event in
            switch event {
            case .connected:
                self?.isOpen = true
                completion(true)
            case .disconnected:
                self?.isOpen = false
                self?.transport = nil
            case .text:
                break
            }
        }
        self.transport = transport
        transport.connect(to: url)
    }

    func close() {
        transport?.close()
        transport = nil
        isOpen = false
    }

    func move(dx: Double, dy: Double) {
        send(["type": "move", "dx": dx, "dy": dy])
    }

    func click() {
        send(["type": "click"])
    }

    func scroll(dx: Double, dy: Double) {
        send(["type": "scroll", "dx": dx, "dy": dy])
    }

    func pressButton(_ name: String) {
        send(["type": "button", "name": name])
    }

    private func send(_ json: [String: Any]) {
        guard isOpen else { return }
        transport?.send(json: json)
    }
}
