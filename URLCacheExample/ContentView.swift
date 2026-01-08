import Foundation
import SwiftUI

struct ContentView: View {
    private static let port: UInt16 = 8080
    private let httpServer = HTTPServer()
    @State private var isRunningServer = false
    @State private var text = ""
    @State private var cacheControl = CacheControlExample.publicMaxAge10
    @State private var cachePolicy = URLRequest.CachePolicy.useProtocolCachePolicy

    init() {
        httpServer.onRequest = { [self] server, request, fileHandle in
            let method = CFHTTPMessageCopyRequestMethod(request)!.takeRetainedValue() as String
            let url = CFHTTPMessageCopyRequestURL(request)!.takeRetainedValue() as URL
            switch (method, url.path) {
            case ("GET", "/"):
                let response = CFHTTPMessageCreateResponse(kCFAllocatorDefault, 200, nil, kCFHTTPVersion1_1).takeRetainedValue()
                CFHTTPMessageSetHeaderFieldValue(response, "Content-Type" as CFString, "application/json" as CFString)
                CFHTTPMessageSetHeaderFieldValue(response, "Cache-Control" as CFString, self.cacheControl.rawValue as CFString)
                let body = Data(#"{"foo": "bar"}"#.utf8)
                CFHTTPMessageSetBody(response, body as CFData)
                assert(CFHTTPMessageIsHeaderComplete(response))
                let data = CFHTTPMessageCopySerializedMessage(response)!.takeRetainedValue() as Data
                try? fileHandle.write(contentsOf: data)
            default:
                let response = CFHTTPMessageCreateResponse(kCFAllocatorDefault, 404, nil, kCFHTTPVersion1_1).takeRetainedValue()
                CFHTTPMessageSetHeaderFieldValue(response, "Content-Type" as CFString, "application/json" as CFString)
                let body = Data(#"{"error": "Not Found"}"#.utf8)
                CFHTTPMessageSetBody(response, body as CFData)
                assert(CFHTTPMessageIsHeaderComplete(response))
                let data = CFHTTPMessageCopySerializedMessage(response)!.takeRetainedValue() as Data
                try? fileHandle.write(contentsOf: data)
            }
        }
    }

    var body: some View {
        VStack {
            Toggle("Run Server", isOn: $isRunningServer)
            Picker("Cache Control", selection: $cacheControl) {
                ForEach(CacheControlExample.allCases, id: \.rawValue) { cacheControl in
                    Text(cacheControl.rawValue).tag(cacheControl)
                }
            }
            Picker("Cache Policy", selection: $cachePolicy) {
                ForEach(URLRequest.CachePolicy.allCases, id: \.rawValue) { cachePolicy in
                    Text(cachePolicy.name).tag(cachePolicy)
                }
            }
            Button("Send Request") {
                var request = URLRequest(url: URL(string: "http://localhost:8080/")!)
                request.cachePolicy = cachePolicy
                Task {
                    do {
                        let (data, _) = try await URLSession.shared.data(for: request)
                        text = String(data: data, encoding: .utf8) ?? ""
                    } catch {
                        text = error.localizedDescription
                    }
                }
            }
            Button("Clear Cache", role: .destructive) {
                URLSession.shared.configuration.urlCache!.removeAllCachedResponses()
            }
            ZStack {
                Color.black
                Text(text)
                    .foregroundStyle(Color.green)
            }
        }
        .onChange(of: isRunningServer) {
            if isRunningServer {
                do {
                    try httpServer.start(port: Self.port)
                } catch {
                    isRunningServer = false
                }
            } else {
                httpServer.stop()
            }
        }
        .padding()
    }
}

extension URLRequest.CachePolicy {
    fileprivate var name: String {
        switch rawValue {
        case 0: "useProtocolCachePolicy"
        case 1: "reloadIgnoringLocalCacheData"
        case 2: "returnCacheDataElseLoad"
        case 3: "returnCacheDataDontLoad"
        case 4: "reloadIgnoringLocalAndRemoteCacheData"
        case 5: "reloadRevalidatingCacheData"
        default: "(unknown)"
        }
    }

    fileprivate static var allCases: [Self] {
        [
            .useProtocolCachePolicy,
            .reloadIgnoringLocalCacheData,
            .returnCacheDataElseLoad,
            .returnCacheDataDontLoad,
            .reloadIgnoringLocalAndRemoteCacheData,
            .reloadRevalidatingCacheData,
        ]
    }
}

enum CacheControlExample: String, CaseIterable {
    case none = ""
    case publicMaxAge10 = "public, max-age=10"
    case mustRevalidate = "must-revalidate"
    case noCache = "no-cache"
    case noStore = "no-store"
}

#Preview {
    ContentView()
}
