import Foundation
import Starscream

final class StarscreamTransport: WebSocketTransport {

    var onEvent: ((TransportEvent) -> Void)?

    private var socket: WebSocket?

    func connect(to url: URL) {
        let socket = WebSocket(url: url)
        socket.callbackQueue = DispatchQueue.main
        socket.onEvent = { [weak self] event in
            self?.handle(event)
        }
        self.socket = socket
        socket.connect()
    }

    func send(text: String) {
        socket?.write(string: text)
    }

    func close() {
        socket?.disconnect()
        socket = nil
    }

    private func handle(_ event: WebSocketEvent) {
        switch event {
        case .connected:
            onEvent?(.connected)
        case .text(let string):
            onEvent?(.text(string))
        case .disconnected:
            detach()
            onEvent?(.disconnected(nil))
        case .cancelled:
            detach()
            onEvent?(.disconnected(nil))
        case .error(let error):
            detach()
            onEvent?(.disconnected(error))
        default:
            break
        }
    }

    private func detach() {
        socket?.onEvent = nil
        socket = nil
    }
}
