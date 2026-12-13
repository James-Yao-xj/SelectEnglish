import Foundation

// Synthetic intercepted responses only. No live services, app objects or credentials.
private final class SampleProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let url = request.url, let length = Int(url.lastPathComponent) else { return }
        let status = url.path.hasPrefix("/failure/") ? 502 : 200
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        if status == 502 { return } // Intentionally stalled error body.
        client?.urlProtocol(self, didLoad: Data(repeating: 65, count: length))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@main enum ResponseProbe {
    static func main() async throws { try await run() }
    nonisolated static func run() async throws {
        DispatchQueue.global().asyncAfter(deadline: .now() + 15) { exit(2) }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [SampleProtocol.self]
        config.urlCache = nil
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        for size in [8192, 262144, 1048576] {
            let request = URLRequest(url: URL(string: "https://probe.invalid/sample/\(size)")!)
            for mode in ["data", "bytes", "bytes", "data"] {
                let start = ProcessInfo.processInfo.systemUptime
                var data = Data()
                if mode == "data" {
                    data = try await session.data(for: request).0
                } else {
                    let (bytes, _) = try await session.bytes(for: request)
                    for try await byte in bytes {
                        if data.count >= 4194304 { bytes.task.cancel(); exit(1) }
                        data.append(byte)
                    }
                }
                let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
                guard data.count == size, data.first == 65, data.last == 65 else { exit(1) }
                print(size, mode, String(format: "%.2f ms",ms))
            }
        }
        let (bytes, response) = try await session.bytes(for: URLRequest(url: URL(string: "https://probe.invalid/failure/0")!))
        guard (response as? HTTPURLResponse)?.statusCode == 502 else { exit(1) }
        bytes.task.cancel()
        print("Received HTTP 502 before any response body")
    }
}
