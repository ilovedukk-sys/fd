import Foundation
import Network

struct DiscoveredTV: Equatable {
    let ip: String
    let name: String
}

final class SSDPDiscovery {

    struct Endpoint: Equatable {
        let host: String
        let location: String?
    }

    private var connection: NWConnection?
    private var hosts: [String] = []
    private var locations: [String: String] = [:]
    private var isRunning = false

    static func extractEndpoint(from response: String) -> Endpoint? {
        var location: String?
        for rawLine in response.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.lowercased().hasPrefix("location:") {
                location = String(line.dropFirst("location:".count)).trimmingCharacters(in: .whitespaces)
            }
        }
        guard var url = location, let schemeRange = url.range(of: "://") else { return nil }
        url = String(url[schemeRange.upperBound...])
        let hostPart = url.split(separator: "/").first.map(String.init) ?? url
        guard !hostPart.isEmpty else { return nil }
        let host: String
        if let colonIndex = hostPart.lastIndex(of: ":") {
            host = String(hostPart[hostPart.startIndex..<colonIndex])
        } else {
            host = hostPart
        }
        guard !host.isEmpty else { return nil }
        let fullLocation = location
        return Endpoint(host: host, location: fullLocation)
    }

    func search(timeout: TimeInterval = 6,
                completion: @escaping ([DiscoveredTV]) -> Void) {
        guard !isRunning else { return }
        isRunning = true
        hosts = []
        locations = [:]

        let parameters = NWParameters.udp
        parameters.allowLocalEndpointReuse = true
        let connection = NWConnection(host: "239.255.255.250",
                                      port: 1900,
                                      using: parameters)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.sendQueries()
                self?.receiveLoop()
            default:
                break
            }
        }
        connection.start(queue: DispatchQueue(label: "com.lgremote.ssdp"))

        DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
            self?.resolveNames(completion: completion)
        }
    }

    func stop() {
        isRunning = false
        connection?.cancel()
        connection = nil
    }

    private func sendQueries() {
        let targets = [
            "udap:rootservice",
            "urn:dial-multiscreen-org:service:dial:1",
            "urn:schemas-upnp-org:device:MediaRenderer:1"
        ]
        var packets: [Data] = []
        for target in targets {
            let message =
                "M-SEARCH * HTTP/1.1\r\n" +
                "HOST: 239.255.255.250:1900\r\n" +
                "MAN: \"ssdp:discover\"\r\n" +
                "MX: 2\r\n" +
                "ST: \(target)\r\n\r\n"
            packets.append(Data(message.utf8))
        }
        func sendBatch(index: Int) {
            guard index < packets.count, let connection = connection else { return }
            connection.send(content: packets[index], completion: .contentProcessed { _ in
                DispatchQueue.global().asyncAfter(deadline: .now() + 0.25) {
                    sendBatch(index: index + 1)
                }
            })
        }
        sendBatch(index: 0)
    }

    private func receiveLoop() {
        guard let connection = connection, isRunning else { return }
        connection.receiveMessage { [weak self] data, _, _, error in
            guard let self = self, self.isRunning else { return }
            if let data = data,
               let text = String(data: data, encoding: .utf8),
               let endpoint = Self.extractEndpoint(from: text),
               !self.hosts.contains(endpoint.host) {
                self.hosts.append(endpoint.host)
                if let location = endpoint.location {
                    self.locations[endpoint.host] = location
                }
            }
            if error == nil {
                self.receiveLoop()
            }
        }
    }

    private func resolveNames(completion: @escaping ([DiscoveredTV]) -> Void) {
        guard isRunning else { return }
        isRunning = false
        connection?.cancel()
        connection = nil
        let snapshot = hosts
        let locations = self.locations
        guard !snapshot.isEmpty else {
            DispatchQueue.main.async { completion([]) }
            return
        }
        let group = DispatchGroup()
        let lock = NSLock()
        var names: [String: String] = [:]
        for host in snapshot {
            group.enter()
            fetchFriendlyName(location: locations[host]) { name in
                lock.lock()
                names[host] = name
                lock.unlock()
                group.leave()
            }
        }
        group.notify(queue: .main) {
            let list = snapshot.map { DiscoveredTV(ip: $0, name: names[$0] ?? "LG Smart TV") }
            completion(list)
        }
    }

    private func fetchFriendlyName(location: String?, completion: @escaping (String) -> Void) {
        guard let location = location, let url = URL(string: location) else {
            completion("LG Smart TV")
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 3
        URLSession.shared.dataTask(with: request) { data, _, _ in
            var name = "LG Smart TV"
            if let data = data {
                let parser = XMLFriendlyNameParser(data: data)
                parser.parse()
                if let parsed = parser.friendlyName, !parsed.isEmpty {
                    name = parsed
                }
            }
            DispatchQueue.main.async { completion(name) }
        }.resume()
    }
}

final class XMLFriendlyNameParser: NSObject, XMLParserDelegate {

    private(set) var friendlyName: String?
    private var currentElement = ""
    private let parser: XMLParser

    init(data: Data) {
        parser = XMLParser(data: data)
        super.init()
        parser.delegate = self
    }

    func parse() {
        parser.parse()
    }

    func parser(_ parser: XMLParser,
                didStartElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName.lowercased()
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if currentElement == "friendlyname" {
            friendlyName = (friendlyName ?? "") + string
        }
    }
}
