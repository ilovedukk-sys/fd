import Foundation

final class TVStore {

    static let shared = TVStore(defaults: .standard)

    private let defaults: UserDefaults

    private enum Keys {
        static let lastHost = "lgremote.lastHost"
        static let knownHosts = "lgremote.knownHosts"
        static func clientKey(for host: String) -> String { "lgremote.clientKey.\(host)" }
    }

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var lastHost: String? {
        get { defaults.string(forKey: Keys.lastHost) }
        set { defaults.set(newValue, forKey: Keys.lastHost) }
    }

    var knownHosts: [String] {
        get { defaults.stringArray(forKey: Keys.knownHosts) ?? [] }
        set { defaults.set(newValue, forKey: Keys.knownHosts) }
    }

    func remember(host: String) {
        lastHost = host
        var hosts = knownHosts.filter { $0 != host }
        hosts.insert(host, at: 0)
        knownHosts = Array(hosts.prefix(10))
    }

    func clientKey(for host: String) -> String? {
        let key = defaults.string(forKey: Keys.clientKey(for: host))
        return (key?.isEmpty == true) ? nil : key
    }

    func save(clientKey: String, for host: String) {
        defaults.set(clientKey, forKey: Keys.clientKey(for: host))
    }

    func removePairing(for host: String) {
        defaults.removeObject(forKey: Keys.clientKey(for: host))
    }
}
