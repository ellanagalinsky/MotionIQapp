import Foundation

/// DNS-over-HTTPS (DoH) resolver. Bypasses the OS resolver entirely by
/// hitting Cloudflare's `1.1.1.1/dns-query` endpoint directly — no
/// `getaddrinfo`, no `mDNSResponder`, no system DNS cache.
///
/// Why this exists: when the simulator's resolver returns `EAI_NONAME`
/// for a hostname that resolves cleanly from the host's terminal, the
/// CFNetwork resolver inside the app process is genuinely broken and
/// no amount of `URLSession.shared` retry will fix it. DoH lets us
/// short-circuit the broken path because the request is just a plain
/// HTTPS GET to a hardcoded Cloudflare anycast IP.
enum DNSOverHTTPS {

    /// Cloudflare anycast IPs that serve DoH on `https://<ip>/dns-query`.
    /// These IPs are extraordinarily stable (Cloudflare has run them
    /// since 2018) so hardcoding them is acceptable for a fallback path.
    /// Cert at these IPs has SANs for `one.one.one.one`, `1.1.1.1`,
    /// `1.0.0.1`, etc., so TLS validates cleanly.
    private static let dohEndpoints = [
        "https://1.1.1.1/dns-query",
        "https://1.0.0.1/dns-query"
    ]

    /// Resolves the hostname to a list of IPv4 addresses via DoH.
    /// Tries each Cloudflare endpoint in order; returns the first that
    /// answers. Throws if every endpoint fails or returns empty.
    static func resolveIPv4(_ hostname: String) async throws -> [String] {
        var lastError: Error?
        for endpoint in dohEndpoints {
            do {
                let ips = try await query(endpoint: endpoint, hostname: hostname, type: 1)
                if !ips.isEmpty { return ips }
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError ?? URLError(.cannotFindHost)
    }

    /// Performs one DoH query. Uses Cloudflare's JSON API which is the
    /// simplest format to parse — `?name=<host>&type=<n>` returns a
    /// JSON envelope with an `Answer` array of `{name, type, data}`.
    private static func query(
        endpoint: String,
        hostname: String,
        type: Int
    ) async throws -> [String] {
        var components = URLComponents(string: endpoint)!
        components.queryItems = [
            URLQueryItem(name: "name", value: hostname),
            URLQueryItem(name: "type", value: String(type))
        ]
        guard let url = components.url else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.setValue("application/dns-json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 5
        request.cachePolicy = .reloadIgnoringLocalCacheData

        // Fresh ephemeral session so this query doesn't share cache state
        // with the broken Supabase fetch path.
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 6
        config.waitsForConnectivity = false
        let session = URLSession(configuration: config)

        let (data, _) = try await session.data(for: request)
        let envelope = try JSONDecoder().decode(DoHResponse.self, from: data)
        return envelope.Answer?.compactMap { record in
            // Only return A records (type 1)
            record.type == 1 ? record.data : nil
        } ?? []
    }

    /// Cloudflare DoH JSON shape.
    private struct DoHResponse: Decodable {
        let Answer: [DoHAnswer]?
    }
    private struct DoHAnswer: Decodable {
        let name: String
        let type: Int
        let data: String
    }
}
