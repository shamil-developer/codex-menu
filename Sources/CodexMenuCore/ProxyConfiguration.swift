import Foundation

public enum ProxyConfiguration: Equatable {
    case automatic
    case explicit(String)

    public init?(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            self = .automatic
            return
        }

        guard let url = URLComponents(string: value),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil,
              url.path.isEmpty || url.path == "/",
              url.query == nil, url.fragment == nil,
              url.port.map({ (1...65535).contains($0) }) ?? true,
              let address = url.url?.absoluteString else { return nil }
        self = .explicit(address)
    }

    public var address: String {
        guard case .explicit(let address) = self else { return "" }
        return address
    }

    public func environment(for inherited: [String: String]) -> [String: String] {
        guard case .explicit(let address) = self else { return inherited }
        var environment = inherited
        for key in ["HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "http_proxy", "https_proxy", "all_proxy"] {
            environment[key] = address
        }
        environment.removeValue(forKey: "NO_PROXY")
        environment.removeValue(forKey: "no_proxy")
        return environment
    }
}
