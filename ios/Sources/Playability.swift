import Foundation

/// Whether audio may be read from the server right now.
enum StreamGate: Equatable {
    case open, signedOut, expired, offline, mobileDataOff

    static func evaluate(signedIn: Bool, expired: Bool, online: Bool, reachable: Bool?, metered: Bool, useMobileData: Bool) -> StreamGate {
        if !signedIn { return .signedOut }
        if expired { return .expired }
        if !online || reachable == false { return .offline }
        if metered && !useMobileData { return .mobileDataOff }
        return .open
    }

    var message: String {
        switch self {
        case .open: return "Cannot play this song"
        case .signedOut: return "Sign in to play songs that are not on this iPhone"
        case .expired: return "Sign-in expired. Sign in again in Settings"
        case .offline: return "Can't reach the server. Only songs on this iPhone play"
        case .mobileDataOff: return "Mobile data is off. Turn on Use mobile data in Settings."
        }
    }
}

/// What can play: a song on the phone always; another one only by streaming, through an open gate.
enum Playability {
    static func canStream(_ track: Track) -> Bool { track.localOnly != true && track.onServer != false }

    /// No audio anywhere yet: playing it first asks the server to fetch it.
    static func needsFetch(_ track: Track) -> Bool { track.localOnly != true && track.onServer == false }

    static func canPlay(_ track: Track, onPhone: Bool, gate: StreamGate) -> Bool {
        onPhone || (gate == .open && canStream(track))
    }
}
