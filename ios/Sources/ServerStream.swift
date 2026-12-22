import AVFoundation
import Foundation

/// A player item that reads `GET /files/{id}` from the server, shared by the iPhone and Mac apps.
enum ServerStream {
    /// A streamed item keeps the header it was made with, so the token must outlive the song with room to spare.
    static func tokenLife(duration: Double?) -> TimeInterval { 900 + max(duration ?? 0, 0) }

    /// `refresh` asks for new credentials after a failed attempt. Nil when the server address is unusable.
    @MainActor
    static func item(for track: Track, settings: Settings, refresh: Bool, options extra: [String: Any] = [:]) async -> AVPlayerItem? {
        guard var c = URLComponents(string: settings.serverURL) else { return nil }
        c.path = Endpoints.file(track.id)
        guard let url = c.url else { return nil }
        var headers: [String: String] = [:]
        let token = refresh
            ? await AuthService.shared.refreshedToken()
            : await AuthService.shared.validToken(minimumLife: tokenLife(duration: track.duration))
        if let token {
            headers["Authorization"] = "Bearer \(token)"
        } else if !settings.token.isEmpty {
            headers["X-API-Token"] = settings.token
        }
        var options = extra
        if !headers.isEmpty { options["AVURLAssetHTTPHeaderFieldsKey"] = headers }
        return AVPlayerItem(asset: AVURLAsset(url: url, options: options))
    }
}
