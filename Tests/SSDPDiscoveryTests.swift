import XCTest
@testable import LGRemote

final class SSDPDiscoveryTests: XCTestCase {

    func testExtractHostFromSSDPResponse() {
        let response =
            "HTTP/1.1 200 OK\r\n" +
            "CACHE-CONTROL: max-age=1800\r\n" +
            "LOCATION: http://192.168.1.12:3000/dd.xml\r\n" +
            "SERVER: WebOS/1.0 UPnP/1.0\r\n" +
            "ST: udap:rootservice\r\n\r\n"
        let endpoint = SSDPDiscovery.extractEndpoint(from: response)
        XCTAssertEqual(endpoint?.host, "192.168.1.12")
        XCTAssertEqual(endpoint?.location, "http://192.168.1.12:3000/dd.xml")
    }

    func testExtractHostWithoutPort() {
        let response = "HTTP/1.1 200 OK\r\nLOCATION: http://192.168.1.99/desc.xml\r\n"
        XCTAssertEqual(SSDPDiscovery.extractEndpoint(from: response)?.host, "192.168.1.99")
    }

    func testMissingLocationReturnsNil() {
        let response = "HTTP/1.1 200 OK\r\nST: udap:rootservice\r\n"
        XCTAssertNil(SSDPDiscovery.extractEndpoint(from: response))
    }

    func testMalformedLocationReturnsNil() {
        let response = "HTTP/1.1 200 OK\r\nLOCATION: not a url\r\n"
        XCTAssertNil(SSDPDiscovery.extractEndpoint(from: response))
    }
}
