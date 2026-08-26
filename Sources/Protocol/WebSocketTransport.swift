import Foundation

enum TransportEvent {
    case connected
    case text(String)
    case disconnected(Error?)
}

protocol WebSocketTransport: AnyObject {
    var onEvent: ((TransportEvent) -> Void)? { get set }
    func connect(to url: URL)
    func send(text: String)
    func close()
}

extension WebSocketTransport {
    func send(json: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(json),
              let data = try? JSONSerialization.data(withJSONObject: json, options: []),
              let string = String(data: data, encoding: .utf8) else { return }
        send(text: string)
    }
}
