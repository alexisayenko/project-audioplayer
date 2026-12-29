import Foundation

/// The server's own sign-in (IOS-018): a sliding 30-day cookie bought with a provider ID token, which lives a day at most.
struct ServerSession: Codable, Equatable {
    var cookie: String
    var expiry: Date
    /// The only server the cookie is sent to.
    var origin: String

    private static let cookieName = "__Host-session"
    private static let lifetime: TimeInterval = 30 * 24 * 3600
    /// The server re-issues a cookie with less than 15 days left; a day of margin covers clock differences.
    private static let renewalWindow: TimeInterval = 14 * 24 * 3600
    private static let csrfHeader = "X-Requested-With"
    private static let csrfValue = "audioplayer"

    var headers: [String: String] { ["Cookie": "\(Self.cookieName)=\(cookie)", Self.csrfHeader: Self.csrfValue] }

    /// Nil for anything but HTTPS: the cookie is `Secure`.
    static func origin(of base: String) -> String? {
        guard let c = URLComponents(string: base), c.scheme?.lowercased() == "https", let host = c.host, !host.isEmpty else { return nil }
        return "https://" + host.lowercased() + (c.port.map { ":\($0)" } ?? "")
    }

    func isLive(for origin: String, at now: Date = Date()) -> Bool {
        self.origin == origin && expiry.timeIntervalSince(now) > 60
    }

    func needsRenewal(at now: Date = Date()) -> Bool { expiry.timeIntervalSince(now) < Self.renewalWindow }

    init(cookie: String, expiry: Date, origin: String) {
        self.cookie = cookie
        self.expiry = expiry
        self.origin = origin
    }

    private init?(response: HTTPURLResponse, origin: String) {
        guard response.statusCode == 200, let header = response.value(forHTTPHeaderField: "Set-Cookie"), let url = URL(string: origin),
              let set = HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": header], for: url).first(where: { $0.name == Self.cookieName }),
              !set.value.isEmpty else { return nil }
        self.init(cookie: set.value, expiry: set.expiresDate ?? Date().addingTimeInterval(Self.lifetime), origin: origin)
    }

    private static func send(_ path: String, origin: String, headers: [String: String], body: Data? = nil) async -> HTTPURLResponse? {
        guard let url = URL(string: origin + path) else { return nil }
        var req = URLRequest(url: url)
        req.httpShouldHandleCookies = false
        req.timeoutInterval = 20
        for (name, value) in headers { req.setValue(value, forHTTPHeaderField: name) }
        if let body {
            req.httpMethod = "POST"
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return try? await URLSession.shared.data(for: req).1 as? HTTPURLResponse
    }

    /// `POST /auth/session`. `status` is nil when the server did not answer.
    static func open(origin: String, idToken: String) async -> (status: Int?, session: ServerSession?) {
        guard let body = try? JSONEncoder().encode(["id_token": idToken]),
              let response = await send(Endpoints.authSession, origin: origin, headers: [csrfHeader: csrfValue], body: body)
        else { return (nil, nil) }
        return (response.statusCode, ServerSession(response: response, origin: origin))
    }

    enum Check: Equatable {
        case keep
        case renewed(ServerSession)
        case refused
    }

    /// `GET /auth/me`: the server re-issues an ageing cookie here and answers 401 to one it no longer accepts.
    func check() async -> Check {
        guard let response = await Self.send(Endpoints.authMe, origin: origin, headers: headers) else { return .keep }
        if response.statusCode == 401 { return .refused }
        return ServerSession(response: response, origin: origin).map(Check.renewed) ?? .keep
    }
}
