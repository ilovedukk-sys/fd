import Foundation

enum LGError: Error {
    case notConnected
    case badFrame
    case tvError(code: String?, message: String?)
    case timedOut

    var localizedDescription: String {
        switch self {
        case .notConnected:
            return "Нет подключения к телевизору"
        case .badFrame:
            return "Некорректный ответ телевизора"
        case .tvError(_, let message):
            return message ?? "Ошибка телевизора"
        case .timedOut:
            return "Таймаут ответа телевизора"
        }
    }
}

final class LGWebOSClient {

    enum State: Equatable {
        case idle
        case connecting
        case awaitingPairing
        case connected
        case disconnected(String)
    }

    static let port = 3000

    let transport: WebSocketTransport

    private(set) var host: String?
    private(set) var state: State = .idle
    private(set) var clientKey: String?
    var onStateChange: ((State) -> Void)?

    private var storedClientKey: String?
    private var registerId: String?
    private var pairResponded = false
    private var pairCompletion: ((Result<String, LGError>) -> Void)?
    private var requestCounter = 0
    private var pending: [String: (Result<[String: Any], LGError>) -> Void] = [:]

    init(transport: WebSocketTransport = StarscreamTransport()) {
        self.transport = transport
        transport.onEvent = { [weak self] event in
            switch event {
            case .connected:
                self?.transportDidConnect()
            case .text(let text):
                self?.handle(text: text)
            case .disconnected(let error):
                self?.transportDidDisconnect(error: error)
            }
        }
    }

    var isConnected: Bool { state == .connected }

    func connect(host: String,
                 storedClientKey: String?,
                 completion: @escaping (Result<String, LGError>) -> Void) {
        resetPending()
        self.host = host
        self.storedClientKey = storedClientKey
        self.clientKey = nil
        self.pairCompletion = completion
        self.pairResponded = false
        setState(.connecting)
        guard let url = URL(string: "ws://\(host):\(Self.port)/") else {
            finishPairing(.failure(.badFrame))
            return
        }
        transport.connect(to: url)
    }

    func disconnect() {
        resetPending()
        registerId = nil
        host = nil
        transport.close()
        setState(.idle)
    }

    func request(uri: String,
                 payload: [String: Any] = [:],
                 timeout: TimeInterval = 8,
                 completion: ((Result<[String: Any], LGError>) -> Void)? = nil) {
        guard isConnected else {
            completion?(.failure(.notConnected))
            return
        }
        requestCounter += 1
        let id = "req-\(requestCounter)-\(UUID().uuidString.prefix(6))"
        if let completion = completion {
            pending[id] = completion
            let work = DispatchWorkItem(block: { [weak self] in
                if let callback = self?.pending.removeValue(forKey: id) {
                    callback(.failure(.timedOut))
                }
            })
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: work)
        }
        transport.send(json: Self.makeRequestFrame(id: id, uri: uri, payload: payload))
    }

    // MARK: - Frames

    static func makeRequestFrame(id: String, uri: String, payload: [String: Any]) -> [String: Any] {
        return [
            "type": "request",
            "id": id,
            "uri": uri,
            "payload": payload
        ]
    }

    static func makeRegisterFrame(clientKey: String?) -> [String: Any] {
        let manifest: [String: Any] = [
            "manifestVersion": 1,
            "permissions": [
                "LAUNCH", "LAUNCH_WEBAPP", "APP_TO_APP",
                "CONTROL_AUDIO", "CONTROL_DISPLAY",
                "CONTROL_INPUT_JOYSTICK", "CONTROL_INPUT_MEDIA_PLAYBACK",
                "CONTROL_INPUT_MEDIA_RECORDING", "CONTROL_INPUT_TEXT",
                "CONTROL_INPUT_TV", "CONTROL_POWER",
                "OPEN_NETWORK_NOTIFICATION", "OPEN_SETTING_APP",
                "READ_APP_STATUS", "READ_CURRENT_CHANNEL",
                "READ_INSTALLED_APPS", "READ_NETWORK_STATE",
                "READ_TV_CHANNEL_LIST", "READ_UPDATE_INFO",
                "UPDATE_FROM_REMOTE_APP", "WRITE_NOTIFICATION_TOAST",
                "WRITE_NOTIFICATION_ALERT", "WRITE_SETTINGS"
            ],
            "signatures": [[String: Any]](),
            "signed": [String: Any]()
        ]
        var frame: [String: Any] = [
            "type": "register",
            "forcePairing": false,
            "pairingType": "PROMPT",
            "manifest": manifest
        ]
        if let key = clientKey, !key.isEmpty {
            frame["client-key"] = key
        }
        return frame
    }

    // MARK: - Private

    private func transportDidConnect() {
        sendRegister(key: (storedClientKey ?? "").isEmpty ? nil : storedClientKey)
        if (storedClientKey ?? "").isEmpty {
            setState(.awaitingPairing)
        }
    }

    private func sendRegister(key: String?) {
        registerId = "reg-\(UUID().uuidString)"
        var frame = Self.makeRegisterFrame(clientKey: key)
        frame["id"] = registerId as Any
        transport.send(json: frame)
    }

    private func transportDidDisconnect(error: Error?) {
        resetPending()
        guard state != .idle else { return }
        if !pairResponded {
            finishPairing(.failure(.notConnected))
            setState(.disconnected("Не удалось подключиться к телевизору"))
        } else {
            setState(.disconnected(error?.localizedDescription ?? "Соединение потеряно"))
        }
    }

    private func handle(text: String) {
        guard let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data, options: []),
              let frame = object as? [String: Any],
              let type = frame["type"] as? String else { return }

        switch type {
        case "registered":
            let payload = frame["payload"] as? [String: Any]
            let key = payload?["client-key"] as? String
            clientKey = (key?.isEmpty == false) ? key : storedClientKey
            setState(.connected)
            finishPairing(.success(clientKey ?? ""))

        case "error":
            handle(frameType: "error", frame: frame)

        case "response":
            let id = frame["id"] as? String ?? ""
            let payload = frame["payload"] as? [String: Any] ?? [:]
            if let callback = pending.removeValue(forKey: id) {
                callback(.success(payload))
            }

        case "ping":
            transport.send(json: ["type": "pong"])

        default:
            break
        }
    }

    private func handle(frameType: String, frame: [String: Any]) {
        let payload = frame["payload"] as? [String: Any] ?? [:]
        let id = frame["id"] as? String
        let code = payload["errorCode"] as? String
        let message = payload["errorText"] as? String

        if let id = id, id == registerId {
            if code == "401" || (message ?? "").lowercased().contains("authenticat") {
                sendRegister(key: nil)
                setState(.awaitingPairing)
            } else if !pairResponded {
                finishPairing(.failure(.tvError(code: code, message: message)))
            }
            return
        }
        if let id = id, let callback = pending.removeValue(forKey: id) {
            callback(.failure(.tvError(code: code, message: message)))
        }
    }

    private func resetPending() {
        for (_, callback) in pending {
            callback(.failure(.notConnected))
        }
        pending.removeAll()
    }

    private func setState(_ newState: State) {
        guard state != newState else { return }
        state = newState
        onStateChange?(newState)
    }

    private func finishPairing(_ result: Result<String, LGError>) {
        guard !pairResponded else { return }
        pairResponded = true
        pairCompletion?(result)
        pairCompletion = nil
    }
}
