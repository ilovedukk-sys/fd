import Foundation

final class AppSession {

    static let shared = AppSession()

    let store = TVStore.shared
    let client = LGWebOSClient()
    lazy var keyboard = KeyboardService(client: client)

    private var pointer: PointerSocket?

    private init() {}

    func pointerForCurrentHost() -> PointerSocket? {
        guard let host = client.host else { return nil }
        if let existing = pointer, existing.host == host {
            return existing
        }
        pointer?.close()
        let socket = PointerSocket(host: host)
        pointer = socket
        return socket
    }

    func savePairingKeyIfAvailable(for host: String) {
        if let key = client.clientKey, !key.isEmpty {
            store.save(clientKey: key, for: host)
        }
    }

    func reset() {
        keyboard.deactivate()
        pointer?.close()
        pointer = nil
        client.disconnect()
    }
}
