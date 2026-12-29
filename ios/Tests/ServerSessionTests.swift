import XCTest
@testable import AudioPlayer

/// Takes every request while registered, so nothing here reaches a real server.
private final class SessionStub: URLProtocol {
    static var answers: [String: (status: Int, cookie: String?, body: String)] = [:]
    static var seen: [(request: URLRequest, body: String)] = []

    override class func canInit(with _: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var chunk = [UInt8](repeating: 0, count: 1024)
            while case let n = stream.read(&chunk, maxLength: chunk.count), n > 0 { body.append(contentsOf: chunk[0..<n]) }
            stream.close()
        }
        if request.url?.host == "session.test" { Self.seen.append((request, String(data: body, encoding: .utf8) ?? "")) }
        let answer = Self.answers[request.url?.path ?? ""] ?? (status: 404, cookie: nil, body: "{}")
        // The attributes are the ones the server sends.
        let headers = answer.cookie.map { ["Set-Cookie": "__Host-session=\($0); HttpOnly; Max-Age=2592000; Path=/; SameSite=strict; Secure"] }
        let response = HTTPURLResponse(url: request.url!, statusCode: answer.status, httpVersion: nil, headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(answer.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor
final class ServerSessionTests: XCTestCase {
    private let base = "https://session.test"
    private let auth = AuthService.shared
    private var saved: AuthService.Session?

    override func setUp() {
        super.setUp()
        saved = auth.session
        auth.signOut()
        SessionStub.answers = [:]
        SessionStub.seen = []
        URLProtocol.registerClass(SessionStub.self)
    }

    override func tearDown() {
        auth.signOut()
        auth.store(saved)
        URLProtocol.unregisterClass(SessionStub.self)
        super.tearDown()
    }

    private func apple(idTokenLife: TimeInterval, cookie: String? = nil, cookieLife: TimeInterval = 29 * 86400) -> AuthService.Session {
        let server = cookie.map { ServerSession(cookie: $0, expiry: Date().addingTimeInterval(cookieLife), origin: base) }
        return AuthService.Session(provider: .apple, email: "a@example.com", idToken: "id-token",
                                   expiry: Date().addingTimeInterval(idTokenLife), refreshToken: nil, server: server)
    }

    private var paths: [String] { SessionStub.seen.compactMap { $0.request.url?.path } }

    func testTheIDTokenIsExchangedOnceAndTheSessionOutlivesIt() async {
        SessionStub.answers["/auth/session"] = (200, "abc.def", "{}")
        auth.store(apple(idTokenLife: 3600))
        async let first = auth.headers(for: base, legacyToken: "")
        async let second = auth.headers(for: base, legacyToken: "")
        let both = await [first, second]
        let expected = ["Cookie": "__Host-session=abc.def", "X-Requested-With": "audioplayer"]
        XCTAssertEqual(both, [expected, expected])
        XCTAssertEqual(paths, ["/auth/session"])
        XCTAssertEqual(SessionStub.seen.first?.request.httpMethod, "POST")
        XCTAssertEqual(SessionStub.seen.first?.request.value(forHTTPHeaderField: "X-Requested-With"), "audioplayer")
        XCTAssertEqual(SessionStub.seen.first?.body, #"{"id_token":"id-token"}"#)
        XCTAssertEqual(auth.session?.server?.expiry.timeIntervalSinceNow ?? 0, 30 * 86400, accuracy: 60)

        var dayLater = auth.session!
        dayLater.expiry = Date().addingTimeInterval(-60)
        auth.store(dayLater)
        XCTAssertFalse(auth.expired)
        let later = await auth.headers(for: base, legacyToken: "")
        XCTAssertEqual(later, expected)
        XCTAssertEqual(paths, ["/auth/session"])
    }

    func testAServerWithoutASessionStillGetsTheIDToken() async {
        auth.store(apple(idTokenLife: 3600))
        let headers = await auth.headers(for: base, legacyToken: "legacy")
        XCTAssertEqual(headers, ["Authorization": "Bearer id-token"])
        XCTAssertNil(auth.session?.server)
    }

    func testTheCookieGoesOnlyToItsOwnServerOverHTTPS() async {
        auth.store(apple(idTokenLife: -60, cookie: "abc.def"))
        let other = await auth.headers(for: "https://other.test", legacyToken: "legacy")
        XCTAssertEqual(other, ["X-API-Token": "legacy"])
        let plain = await auth.headers(for: "http://session.test", legacyToken: "")
        XCTAssertEqual(plain, [:])
        XCTAssertEqual(ServerSession.origin(of: "HTTPS://Session.Test:8443/path"), "https://session.test:8443")
    }

    func testAnAgeingCookieIsRenewedThroughAuthMe() async {
        SessionStub.answers["/auth/me"] = (200, "new.cookie", "{}")
        auth.store(apple(idTokenLife: -60, cookie: "old.cookie", cookieLife: 5 * 86400))
        XCTAssertTrue(auth.session!.server!.needsRenewal())
        await auth.checkServerSession()
        XCTAssertEqual(SessionStub.seen.first?.request.value(forHTTPHeaderField: "Cookie"), "__Host-session=old.cookie")
        XCTAssertEqual(auth.session?.server?.cookie, "new.cookie")
        XCTAssertFalse(auth.session!.server!.needsRenewal())
    }

    func testARefusedCookieIsDroppedAndAsksToSignInAgain() async {
        SessionStub.answers["/auth/me"] = (401, nil, #"{"detail":"bad token"}"#)
        auth.store(apple(idTokenLife: -60, cookie: "abc.def"))
        XCTAssertFalse(auth.expired)
        await auth.checkServerSession()
        XCTAssertNil(auth.session?.server)
        XCTAssertTrue(auth.expired)
    }

    func testARefusedRequestSaysSignInAgain() async {
        SessionStub.answers["/albums"] = (401, nil, #"{"error":"bad_token","detail":"bad token"}"#)
        do {
            _ = try await APIClient(baseURL: base, token: "t").fetch("/albums")
            XCTFail("expected a refusal")
        } catch {
            XCTAssertEqual(error.localizedDescription, "Sign in again in Settings")
        }
    }

    func testASignInStoredByAnEarlierBuildStillReads() throws {
        let old = #"{"provider":"apple","idToken":"x","expiry":0}"#
        let session = try JSONDecoder().decode(AuthService.Session.self, from: Data(old.utf8))
        XCTAssertNil(session.server)
        XCTAssertTrue(session.isExpired())
        var google = session
        google.provider = .google
        google.refreshToken = "r"
        XCTAssertFalse(google.isExpired())
    }
}
