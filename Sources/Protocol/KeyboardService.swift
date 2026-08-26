import Foundation

final class KeyboardService {

    private let client: LGWebOSClient
    private var socket: WebSocketTransport?
    private(set) var isActive = false
    private var activating = false

    init(client: LGWebOSClient) {
        self.client = client
    }

    func activate(completion: @escaping (Bool) -> Void) {
        if isActive {
            completion(true)
            return
        }
        if activating { return }
        guard let host = client.host else {
            completion(false)
            return
        }
        activating = true
        client.request(uri: SSAP.signKeyboard, payload: ["type": "sign"]) { [weak self] result in
            guard let self = self else { return }
            self.activating = false
            switch result {
            case .success(let payload):
                guard let path = payload["socketPath"] as? String,
                      !path.isEmpty,
                      let url = URL(string: "ws://\(host):\(LGWebOSClient.port)\(path)") else {
                    completion(false)
                    return
                }
                let transport = StarscreamTransport()
                transport.onEvent = { [weak self] event in
                    switch event {
                    case .connected:
                        self?.isActive = true
                        completion(true)
                    case .disconnected:
                        self?.socket = nil
                        self?.isActive = false
                    case .text:
                        break
                    }
                }
                self.socket = transport
                transport.connect(to: url)
            case .failure:
                completion(false)
            }
        }
    }

    func deactivate() {
        socket?.close()
        socket = nil
        isActive = false
        activating = false
    }

    func send(text: String) {
        guard isActive else { return }
        socket?.send(json: ["type": "keyboardinput", "value": text])
    }

    func sendButton(_ name: String) {
        guard isActive else { return }
        socket?.send(json: ["type": "button", "name": name])
    }
}
