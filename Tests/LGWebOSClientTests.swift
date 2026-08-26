import XCTest
@testable import LGRemote

final class LGWebOSClientTests: XCTestCase {

    private func makeConnectedClient(storedKey: String? = nil,
                                     host: String = "192.168.1.42",
                                     pairHandler: ((Result<String, LGError>) -> Void)? = nil) -> (LGWebOSClient, MockTransport) {
        let transport = MockTransport()
        let client = LGWebOSClient(transport: transport)
        client.connect(host: host, storedClientKey: storedKey) { result in
            pairHandler?(result)
        }
        transport.emit(.connected)
        transport.emitJSON(["type": "registered", "payload": ["client-key": "fresh-key"]])
        XCTAssertEqual(client.state, .connected)
        return (client, transport)
    }

    func testRegisterFrameContainsManifestAndPrompt() {
        let frame = LGWebOSClient.makeRegisterFrame(clientKey: nil)
        XCTAssertEqual(frame["type"] as? String, "register")
        XCTAssertEqual(frame["pairingType"] as? String, "PROMPT")
        XCTAssertNil(frame["client-key"])
        let manifest = frame["manifest"] as? [String: Any]
        XCTAssertNotNil(manifest)
        let permissions = manifest?["permissions"] as? [String]
        XCTAssertTrue(permissions?.contains("CONTROL_POWER") == true)
        XCTAssertTrue(permissions?.contains("READ_INSTALLED_APPS") == true)
    }

    func testRegisterFrameWithStoredKey() {
        let frame = LGWebOSClient.makeRegisterFrame(clientKey: "abc123")
        XCTAssertEqual(frame["client-key"] as? String, "abc123")
    }

    func testRequestFrameShape() {
        let frame = LGWebOSClient.makeRequestFrame(id: "req-1", uri: "ssap://audio/volumeUp", payload: [:])
        XCTAssertEqual(frame["type"] as? String, "request")
        XCTAssertEqual(frame["uri"] as? String, "ssap://audio/volumeUp")
        XCTAssertEqual(frame["id"] as? String, "req-1")
        XCTAssertNotNil(frame["payload"])
    }

    func testPairingSuccessStoresClientKey() {
        let transport = MockTransport()
        let client = LGWebOSClient(transport: transport)

        var pairedResult: Result<String, LGError>?
        client.connect(host: "10.0.0.5", storedClientKey: nil) { result in
            pairedResult = result
        }

        XCTAssertEqual(client.state, .awaitingPairing)

        transport.emit(.connected)
        XCTAssertEqual(transport.sentFrames.count, 1)
        let registerFrame = transport.sentFrames[0]
        XCTAssertEqual(registerFrame["pairingType"] as? String, "PROMPT")
        XCTAssertNil(registerFrame["client-key"])

        transport.emitJSON(["type": "registered", "payload": ["client-key": "key-777"]])

        XCTAssertEqual(client.clientKey, "key-777")
        XCTAssertEqual(client.state, .connected)
        XCTAssertEqual(try? pairedResult?.get(), "key-777")
    }

    func testAuthErrorTriggersFreshPairing() {
        let transport = MockTransport()
        let client = LGWebOSClient(transport: transport)

        var pairedResult: Result<String, LGError>?
        client.connect(host: "10.0.0.5", storedClientKey: "stale-key") { result in
            pairedResult = result
        }

        transport.emit(.connected)
        let firstRegister = transport.sentFrames[0]
        XCTAssertEqual(firstRegister["client-key"] as? String, "stale-key")

        let registerId = firstRegister["id"] as? String
        transport.emitJSON([
            "type": "error",
            "id": registerId ?? "",
            "payload": ["errorCode": "401", "errorText": "authentication failed"]
        ])

        XCTAssertEqual(client.state, .awaitingPairing)
        XCTAssertEqual(transport.sentFrames.count, 2)
        let secondRegister = transport.sentFrames[1]
        XCTAssertNil(secondRegister["client-key"])

        transport.emitJSON(["type": "registered", "payload": ["client-key": "new-key"]])
        XCTAssertEqual(client.clientKey, "new-key")
        XCTAssertEqual(client.state, .connected)
        XCTAssertEqual(try? pairedResult?.get(), "new-key")
    }

    func testResponseRoutedToPendingRequest() {
        let (client, transport) = makeConnectedClient()

        var payloadResult: Result<[String: Any], LGError>?
        client.request(uri: "ssap://audio/getStatus") { result in
            payloadResult = result
        }

        XCTAssertEqual(transport.sentFrames.last?["uri"] as? String, "ssap://audio/getStatus")
        let requestId = transport.sentFrames.last?["id"] as? String

        transport.emitJSON([
            "type": "response",
            "id": requestId ?? "",
            "payload": ["volume": 17, "muted": true]
        ])

        let payload = try? payloadResult?.get()
        XCTAssertEqual(payload?["volume"] as? Int, 17)
        XCTAssertEqual(payload?["muted"] as? Bool, true)
    }

    func testRequestBeforeConnectFailsImmediately() {
        let transport = MockTransport()
        let client = LGWebOSClient(transport: transport)

        var receivedError: LGError?
        client.request(uri: "ssap://audio/volumeUp") { result in
            if case .failure(let error) = result {
                receivedError = error
            }
        }
        XCTAssertTrue(receivedError is LGError)
        XCTAssertTrue(transport.sentFrames.isEmpty)
    }

    func testPingAnsweredWithPong() {
        let (client, transport) = makeConnectedClient()
        _ = client
        let framesBefore = transport.sentFrames.count
        transport.emitJSON(["type": "ping"])
        XCTAssertEqual(transport.sentFrames.count, framesBefore + 1)
        XCTAssertEqual(transport.sentFrames.last?["type"] as? String, "pong")
    }

    func testDisconnectResetsState() {
        let (client, transport) = makeConnectedClient()
        client.disconnect()
        XCTAssertEqual(client.state, .idle)
        XCTAssertTrue(transport.closed)
    }
}
