import AVFoundation
import Combine
import Network

/// Streaming on the iPhone (IOS-140): lets the shared player read songs that are not on the phone from the server,
/// and keeps the views informed of whether that is possible now. Songs on the phone never depend on any of this.
@MainActor
final class StreamingPlayback: ObservableObject {
    private static let maxSkips = 3

    /// A playback problem to tell the person once.
    @Published var notice: String?

    private let monitor = NWPathMonitor()
    private var online = true
    private var metered = false
    private weak var player: PlayerService?
    private weak var settings: Settings?
    private weak var library: LibraryStore?
    private weak var server: ServerLink?
    private var bag = Set<AnyCancellable>()
    private var skipped = 0

    var gate: StreamGate {
        guard let settings else { return .signedOut }
        let auth = AuthService.shared
        return StreamGate.evaluate(signedIn: ServerLink.hasCredentials(settings),
                                   expired: auth.expired && auth.session?.provider == .apple && settings.token.isEmpty,
                                   online: online, reachable: server?.reachable,
                                   metered: metered, useMobileData: settings.useMobileData)
    }

    func canPlay(_ track: Track) -> Bool {
        Playability.canPlay(track, onPhone: library?.contains(track.id) == true, gate: gate)
    }

    /// Not on the phone, but it plays now by streaming.
    func streams(_ track: Track) -> Bool {
        library?.contains(track.id) != true && canPlay(track)
    }

    func install(player: PlayerService, settings: Settings, library: LibraryStore, server: ServerLink) {
        guard self.player == nil else { return }
        self.player = player
        self.settings = settings
        self.library = library
        self.server = server

        player.needsFactory = { !FileManager.default.fileExists(atPath: $0.fileURL.path) }
        player.canPlay = { [weak self] in self?.canPlay($0) ?? true }
        player.itemFactory = { [weak settings] track, refresh in
            let cellular = UserDefaults.standard.bool(forKey: Settings.useMobileDataKey)
            let options: [String: Any] = [AVURLAssetAllowsCellularAccessKey: cellular,
                                          AVURLAssetAllowsExpensiveNetworkAccessKey: cellular,
                                          AVURLAssetAllowsConstrainedNetworkAccessKey: cellular]
            if let settings, let item = await ServerStream.item(for: track, settings: settings, refresh: refresh, options: options) {
                return item
            }
            return AVPlayerItem(url: track.fileURL)
        }

        player.$failedTrackID.compactMap { $0 }.receive(on: DispatchQueue.main)
            .sink { [weak self] id in self?.playbackFailed(id) }.store(in: &bag)
        player.clock.$position.sink { [weak self] position in if position > 0.5 { self?.skipped = 0 } }.store(in: &bag)
        server.$reachable.removeDuplicates().sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        settings.$useMobileData.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        AuthService.shared.$session.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.accountChanged() }.store(in: &bag)

        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            let metered = path.isExpensive || path.isConstrained
            Task { @MainActor in self?.pathChanged(online: online, metered: metered) }
        }
        monitor.start(queue: DispatchQueue(label: "streaming.path"))
    }

    private func pathChanged(online newOnline: Bool, metered newMetered: Bool) {
        guard online != newOnline || metered != newMetered else { return }
        objectWillChange.send()
        online = newOnline
        metered = newMetered
        if newOnline, let settings, let server { Task { await server.check(settings: settings) } }
    }

    private func accountChanged() {
        objectWillChange.send()
        guard let settings, !ServerLink.hasCredentials(settings) else { return }
        player?.releaseStream()
    }

    /// A streamed song that cannot be read is skipped when it was playing, a few times in a row at most.
    private func playbackFailed(_ id: String) {
        guard let player, let track = player.current, track.id == id, library?.contains(id) != true else { return }
        let reason = gate.message
        guard player.failedWhilePlaying, skipped < Self.maxSkips, player.hasNext else {
            notice = reason
            return
        }
        skipped += 1
        notice = "\(reason). Skipped \"\(track.title)\""
        player.next()
    }
}
