import AVFoundation
import Combine
import MediaPlayer

/// Position and length of the current song; split from PlayerService so the 0.5 s ticks refresh only the views that show them.
@MainActor
final class PlaybackClock: ObservableObject {
    @Published fileprivate(set) var position: Double = 0
    @Published fileprivate(set) var duration: Double = 0
}

/// Plays a queue of tracks (files on the device, or items from `itemFactory` that stream) with background audio and lock-screen controls.
@MainActor
final class PlayerService: ObservableObject {
    @Published private(set) var queue: [Track] = []
    @Published private(set) var index: Int?
    @Published private(set) var isPlaying = false
    let clock = PlaybackClock()
    private(set) var position: Double {
        get { clock.position }
        set { clock.position = newValue }
    }
    private(set) var duration: Double {
        get { clock.duration }
        set { clock.duration = newValue }
    }

    @Published private(set) var queueTags: [String] = []
    @Published var shuffle = UserDefaults.standard.bool(forKey: "shuffle") {
        didSet { UserDefaults.standard.set(shuffle, forKey: "shuffle"); played = current.map { [$0.id] } ?? []; history = [] }
    }
    @Published var repeatMode = RepeatMode(rawValue: UserDefaults.standard.string(forKey: "repeat") ?? "") ?? .off {
        didSet { UserDefaults.standard.set(repeatMode.rawValue, forKey: "repeat") }
    }

    typealias RepeatMode = PlaybackRepeat

    @Published var volume: Double = 1 { didSet { player.volume = Float(volume) } }
    /// Set when the current item could not be played; cleared when another song loads.
    @Published private(set) var failedTrackID: String?

    /// Builds the item for a song; the default plays the file in Documents. Both apps stream from the server through it.
    /// The flag asks for fresh credentials after a failed attempt.
    var itemFactory: ((Track, Bool) async -> AVPlayerItem)?
    /// Which songs go to `itemFactory`; the others play their file at once. The iPhone app answers no for songs on the phone.
    var needsFactory: @MainActor (Track) -> Bool = { _ in true }
    /// Songs that answer no are passed over by next, previous and the end of a song.
    var canPlay: @MainActor (Track) -> Bool = { _ in true }
    /// Whether the failed song was meant to be playing when it failed; read it with `failedTrackID`.
    private(set) var failedWhilePlaying = false
    /// Title and artist for Now Playing; the default is the song's own fields.
    var nowPlayingText: ((Track) -> (title: String, artist: String))?
    /// Called with the item that now plays, or nil when the player holds none.
    var itemObserver: ((AVPlayerItem?) -> Void)?

    /// Recent play counts per song for the shuffle (IOS-105); nil or a nil result means no data, so the shuffle is uniform.
    var shuffleCounts: (@MainActor () -> [String: Int]?)?

    /// Server address and token for covers; the apps set it to their `Settings`, the default reads the stored values.
    var artworkServer: @MainActor () -> ArtworkServer = {
        let settings = Settings()
        return ArtworkServer(base: settings.serverURL, token: settings.token)
    }

    private let player = AVPlayer()
    private let recorder = PlayRecorder()
    private var ranker = ShuffleRanker()
    private var rng = SystemRandomNumberGenerator()
    private var attachedID: String?
    private var timeObserver: Any?
    private var played: [String] = []
    private var history: [String] = []
    private var manual: Set<String> = []
    private var viaTags: [String: Set<String>] = [:]
    private var artwork: MPMediaItemArtwork?
    private var artworkID: String?
    private var artworkTask: Task<Void, Never>?
    private var statusObserver: AnyCancellable?
    private var itemTask: Task<Void, Never>?
    private var needsItem = false
    private var retried: (id: String, at: Date)?
    /// An item is being built; the player holds the previous one, so its ticks do not count.
    private var installing = false
    /// When the attached item was made by `itemFactory`; nil for a plain file.
    private var factoryItemSince: Date?
    private var itemObservers: [NSObjectProtocol] = []

    /// A factory item older than this is made again on resume, so its header has not expired.
    private static let streamItemLifetime: TimeInterval = 600
    private static let retryWindow: TimeInterval = 60

    var current: Track? { index.flatMap { queue.indices.contains($0) ? queue[$0] : nil } }

    init() {
        PlatformAudio.configure()
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                guard let self, !self.installing else { return }
                self.position = time.seconds.isFinite ? time.seconds : 0
                if self.duration <= 0, let length = self.player.currentItem?.duration.seconds, length.isFinite, length > 0 {
                    self.duration = length
                }
                self.recorder.tick(songID: self.isPlaying && self.player.rate > 0 ? self.attachedID : nil, position: self.position)
                self.updateNowPlaying()
            }
        }
        setupRemoteCommands()
        NotificationCenter.default.addObserver(forName: .trackThumbnailChanged, object: nil, queue: .main) { [weak self] note in
            let id = note.userInfo?["id"] as? String
            let thumbnail = note.userInfo?["thumbnail"] as? String
            Task { @MainActor in
                guard let self, let id else { return }
                self.thumbnailChanged(id, thumbnail)
            }
        }
        #if os(iOS)
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let opts = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor in
                guard let self, let raw, let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                if type == .began { self.isPlaying = false }
                else if AVAudioSession.InterruptionOptions(rawValue: opts).contains(.shouldResume) { self.resume() }
            }
        }
        #endif
    }

    func play(_ tracks: [Track], startAt start: Int) {
        queue = tracks
        manual = Set(tracks.map(\.id))
        viaTags = [:]
        queueTags = []
        played = []
        history = []
        load(start, remember: false)
    }

    /// Inserts the song after the current one and plays it.
    func playNow(_ track: Track) {
        guard let index, current != nil else { return play([track], startAt: 0) }
        manual.insert(track.id)
        if let at = queue.firstIndex(where: { $0.id == track.id }) {
            queue.remove(at: at)
            let cur = queue.firstIndex { $0.id == current?.id } ?? min(index, queue.count - 1)
            queue.insert(track, at: min(cur + 1, queue.count))
            load(cur + 1)
        } else {
            queue.insert(track, at: min(index + 1, queue.count))
            load(index + 1)
        }
    }

    func playNext(_ track: Track) {
        guard let index else { return play([track], startAt: 0) }
        manual.insert(track.id)
        queue.removeAll { $0.id == track.id && $0.id != current?.id }
        let at = (queue.firstIndex { $0.id == current?.id } ?? index) + 1
        queue.insert(track, at: min(at, queue.count))
    }

    @discardableResult
    func enqueue(_ tracks: [Track]) -> Int {
        manual.formUnion(tracks.map(\.id))
        let fresh = tracks.filter { t in !queue.contains { $0.id == t.id } }
        queue.append(contentsOf: fresh)
        return fresh.count
    }

    /// Appends the songs not yet queued; returns how many were added.
    @discardableResult
    func enqueueAll(_ tracks: [Track]) -> Int { enqueue(tracks) }

    /// Replaces the queue with the songs and starts the first, or a random one when shuffle is on.
    func playAll(_ tracks: [Track]) {
        guard !tracks.isEmpty else { return }
        let start = shuffle ? ShufflePick.firstIndex(tracks.map(\.id), counts: pendingCounts(), using: &rng) : 0
        play(tracks, startAt: start ?? 0)
    }

    /// Server counts plus the plays this phone has not yet sent, so a song heard a minute ago is already one tier up.
    private func pendingCounts() -> [String: Int]? {
        guard let server = shuffleCounts?() else { return nil }
        var plays = PlayQueue.shared.pendingPlays
        if let open = recorder.openRecord { plays.append(open) }
        return ShufflePick.merged(server, ShufflePick.localCounts(plays))
    }

    /// With shuffle on the queue order is not the play order, so dragging rows does not decide what plays next.
    var queueOrderIsRandom: Bool { shuffle }

    /// Reorders queue rows (`onMove` semantics: `to` is an insertion offset in the old order); the current song stays current.
    func moveQueueItem(from: IndexSet, to: Int) {
        let playingID = current?.id
        let rest = QueueEdit.moved(queue, from: from, to: to)
        guard rest.map(\.id) != queue.map(\.id) else { return }
        queue = rest
        if let playingID, let at = queue.firstIndex(where: { $0.id == playingID }) { index = at }
        updateNowPlaying()
    }

    /// Union add by tag picks: every song with any picked tag joins the queue; picks become chips.
    @discardableResult
    func addTagged(_ picks: [String], from tracks: [Track]) -> Int {
        for p in picks where !queueTags.contains(where: { $0.lowercased() == p.lowercased() }) { queueTags.append(p) }
        var added = 0
        for t in tracks {
            let hit = picks.filter { p in (t.tags ?? []).contains { $0.lowercased() == p.lowercased() } }
            guard !hit.isEmpty else { continue }
            viaTags[t.id, default: []].formUnion(hit.map { $0.lowercased() })
            if !queue.contains(where: { $0.id == t.id }) { queue.append(t); added += 1 }
        }
        if index == nil, !queue.isEmpty { index = 0; duration = queue[0].duration ?? 0; refreshArtwork(); cue(queue[0]); updateNowPlaying() }
        return added
    }

    func removeQueueTag(_ tag: String) {
        let key = tag.lowercased()
        queueTags.removeAll { $0.lowercased() == key }
        let drop = QueueEdit.orphans(ids: queue.map(\.id), viaTags: viaTags, key: key, manual: manual, current: current?.id)
        for (id, var tags) in viaTags { tags.remove(key); viaTags[id] = tags.isEmpty ? nil : tags }
        removeFromQueue(at: IndexSet(drop))
    }

    /// Keeps only the current song.
    func clearQueue() {
        let keep = current
        queue = keep.map { [$0] } ?? []
        index = keep == nil ? nil : 0
        queueTags = []
        viaTags = [:]
        manual = keep.map { [$0.id] } ?? []
        played = keep.map { [$0.id] } ?? []
        history = []
    }

    func jump(to i: Int) { load(i) }

    func skip(by seconds: Double) { seek(to: min(max(position + seconds, 0), max(duration, 0))) }

    func removeFromQueue(at offsets: IndexSet) {
        let playingID = current?.id
        let was = index ?? 0
        queue.remove(atOffsets: offsets)
        guard let playingID else { return }
        if let i = queue.firstIndex(where: { $0.id == playingID }) { index = i; return }
        player.pause()
        isPlaying = false
        position = 0
        guard !queue.isEmpty else {
            index = nil
            duration = 0
            detach()
            updateNowPlaying()
            return
        }
        let i = min(was, queue.count - 1)
        index = i
        duration = queue[i].duration ?? 0
        cue(queue[i])
        refreshArtwork()
        updateNowPlaying()
    }

    func toggle() { isPlaying ? pause() : resume() }

    func resume() {
        guard let cur = current else { return }
        let failed = failedTrackID == cur.id
        if needsItem || failed || isStale(cur) {
            guard canPlay(cur) else { return block(cur) }
            if failed { retried = nil }
            return install(cur, play: true, refresh: failed)
        }
        if installing {
            isPlaying = true
            updateNowPlaying()
            return
        }
        PlatformAudio.activate()
        player.play()
        isPlaying = true
        updateNowPlaying()
    }

    func pause() {
        let heard = isPlaying && player.rate > 0 ? player.currentTime().seconds : nil
        player.pause()
        recorder.paused(position: heard)
        isPlaying = false
        updateNowPlaying()
    }

    func next() { advance(manual: true) }

    /// A factory item that is old, or whose song has since arrived as a file.
    private func isStale(_ track: Track) -> Bool {
        guard !installing, let since = factoryItemSince else { return false }
        if !needsFactory(track) { return true }
        return Date().timeIntervalSince(since) > Self.streamItemLifetime && canPlay(track)
    }

    private func block(_ track: Track) {
        failedWhilePlaying = true
        isPlaying = false
        failedTrackID = track.id
        updateNowPlaying()
    }

    /// Stops reading from the server, e.g. on sign-out. A file keeps playing; a stream is cued again at the same place.
    func releaseStream() {
        guard factoryItemSince != nil || installing else { return }
        pause()
        detach()
        needsItem = true
    }

    private var cursor: QueueCursor? {
        index.map {
            QueueCursor(ids: queue.map(\.id), index: $0, played: played, shuffle: shuffle, repeatMode: repeatMode,
                        blocked: Set(queue.filter { !canPlay($0) }.map(\.id)))
        }
    }

    private func advance(manual isManual: Bool) {
        guard let cursor else { return }
        let outcome = QueueAdvance.next(cursor, manual: isManual) { candidates, fresh in
            let rank = ranker.rank(ids: cursor.ids, counts: pendingCounts(), fresh: fresh, last: cursor.currentID, using: &rng)
            return ShufflePick.best(candidates, ids: cursor.ids, rank: rank)
        }
        guard let outcome else { return }
        played = outcome.played
        apply(outcome.step, remember: true)
    }

    func previous() {
        guard let cursor else { return }
        let outcome = QueueAdvance.previous(cursor, position: position, history: history)
        history = outcome.history
        apply(outcome.step, remember: false)
    }

    private func apply(_ step: QueueStep, remember: Bool) {
        switch step {
        case .restart:
            seek(to: 0)
            resume()
        case .rewind: seek(to: 0)
        case .pause: pause()
        case .load(let i): load(i, remember: remember)
        }
    }

    func seek(to seconds: Double) {
        recorder.seeked()
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        position = seconds
        updateNowPlaying()
    }

    private func load(_ i: Int, remember: Bool = true) {
        guard queue.indices.contains(i) else { return }
        if remember, shuffle, let cur = current, i != index { history.append(cur.id) }
        index = i
        refreshArtwork()
        duration = queue[i].duration ?? 0
        position = 0
        retried = nil
        install(queue[i], play: true)
    }

    private func factory(for track: Track) -> ((Track, Bool) async -> AVPlayerItem)? {
        needsFactory(track) ? itemFactory : nil
    }

    private func install(_ track: Track, play: Bool, refresh: Bool = false) {
        itemTask?.cancel()
        needsItem = false
        guard let factory = factory(for: track) else {
            installing = false
            attach(AVPlayerItem(url: track.fileURL))
            if position > 0 { player.seek(to: CMTime(seconds: position, preferredTimescale: 600)) }
            if play { resume() }
            return
        }
        installing = true
        player.pause()
        recorder.songChanged()
        attachedID = nil
        if play {
            PlatformAudio.activate()
            isPlaying = true
            updateNowPlaying()
        }
        let hold = BackgroundHold()
        itemTask = Task { [weak self] in
            defer { hold.end() }
            let item = await factory(track, refresh)
            guard let self, !Task.isCancelled, self.current?.id == track.id else { return }
            self.finishInstall(item)
        }
    }

    private func finishInstall(_ item: AVPlayerItem) {
        installing = false
        attach(item)
        factoryItemSince = Date()
        if position > 0 { player.seek(to: CMTime(seconds: position, preferredTimescale: 600)) }
        if isPlaying { player.play() }
    }

    private func cue(_ track: Track) {
        itemTask?.cancel()
        installing = false
        retried = nil
        guard factory(for: track) != nil else { return attach(AVPlayerItem(url: track.fileURL)) }
        detach()
        needsItem = true
    }

    private func detach() {
        recorder.songChanged()
        attachedID = nil
        itemTask?.cancel()
        needsItem = false
        installing = false
        factoryItemSince = nil
        statusObserver = nil
        removeItemObservers()
        player.replaceCurrentItem(with: nil)
        itemObserver?(nil)
    }

    private func attach(_ item: AVPlayerItem) {
        failedTrackID = nil
        factoryItemSince = nil
        recorder.songChanged()
        attachedID = current.flatMap { $0.localOnly == true ? nil : $0.id }
        player.replaceCurrentItem(with: item)
        itemObserver?(item)
        removeItemObservers()
        let id = current?.id
        observe(.AVPlayerItemDidPlayToEndTime, item) { player in
            player.itemEnded(item)
            player.advance(manual: false)
        }
        observe(.AVPlayerItemFailedToPlayToEndTime, item) { $0.itemFailed(id) }
        observe(.AVPlayerItemPlaybackStalled, item) { player in
            guard player.isPlaying, let track = player.current, track.id == id, player.isStale(track) else { return }
            player.install(track, play: true, refresh: true)
        }
        statusObserver = item.publisher(for: \.status).receive(on: DispatchQueue.main).sink { [weak self] status in
            guard status == .failed else { return }
            MainActor.assumeIsolated { self?.itemFailed(id) }
        }
    }

    private func observe(_ name: Notification.Name, _ item: AVPlayerItem, _ action: @escaping @MainActor (PlayerService) -> Void) {
        itemObservers.append(NotificationCenter.default.addObserver(forName: name, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in
                if let self { action(self) }
            }
        })
    }

    private func removeItemObservers() {
        for observer in itemObservers { NotificationCenter.default.removeObserver(observer) }
        itemObservers = []
    }

    /// One retry with fresh credentials per song and minute for a factory item, then the song counts as failed.
    private func itemFailed(_ id: String?) {
        guard !installing, let track = current, track.id == id, failedTrackID != id else { return }
        let justRetried = retried.map { $0.id == track.id && Date().timeIntervalSince($0.at) < Self.retryWindow } ?? false
        if factory(for: track) != nil, !justRetried, canPlay(track) {
            retried = (track.id, Date())
            install(track, play: isPlaying, refresh: true)
            return
        }
        failedWhilePlaying = isPlaying
        isPlaying = false
        failedTrackID = track.id
        updateNowPlaying()
    }

    private func itemEnded(_ item: AVPlayerItem) {
        let length = item.duration.seconds
        recorder.ended(position: length.isFinite ? length : nil)
    }

    /// Whether Next would go somewhere.
    var hasNext: Bool { cursor.map(QueueAdvance.hasNext) ?? false }

    /// Moves a queue row; the current song stays current by identity.
    func moveInQueue(from i: Int, to j: Int) {
        guard queue.indices.contains(i), queue.indices.contains(j), i != j else { return }
        let playingID = current?.id
        queue.insert(queue.remove(at: i), at: j)
        if let playingID, let at = queue.firstIndex(where: { $0.id == playingID }) { index = at }
    }

    /// Puts a saved queue back with its song cued and paused.
    /// `position` is where the song resumes (see `ResumePosition`); nothing plays until the user presses play.
    func restore(_ tracks: [Track], index start: Int, tags: [String], position resume: Double = 0) {
        guard !tracks.isEmpty, index == nil else { return }
        queue = tracks
        manual = Set(tracks.map(\.id))
        queueTags = tags
        let i = tracks.indices.contains(start) ? start : 0
        index = i
        played = [tracks[i].id]
        duration = tracks[i].duration ?? 0
        position = resume
        cue(tracks[i])
        if resume > 0 { player.seek(to: CMTime(seconds: resume, preferredTimescale: 600)) }
        refreshArtwork()
        updateNowPlaying()
    }

    private func refreshArtwork() {
        artworkTask?.cancel()
        guard let track = current else { artwork = nil; artworkID = nil; return }
        if artworkID != track.id { artwork = nil; artworkID = nil }
        let provider = artworkServer
        let loader = ArtworkLoader { await MainActor.run { provider() } }
        artworkTask = Task { [weak self] in
            do {
                let image = try await loader.image(for: track)
                guard let self, !Task.isCancelled, self.current?.id == track.id, let image else { return }
                self.artwork = ArtworkLoader.mediaArtwork(image)
                self.artworkID = track.id
                self.updateNowPlaying()
            } catch is CancellationError {
                return // cancelled
            } catch {
                NSLog("artwork \(track.id): \(error.localizedDescription)")
            }
        }
    }

    private func thumbnailChanged(_ id: String, _ thumbnail: String?) {
        for i in queue.indices where queue[i].id == id { queue[i].thumbnail = thumbnail }
        ArtworkLoader.removeCached(id)
        guard current?.id == id else { return }
        artwork = nil
        artworkID = nil
        refreshArtwork()
        updateNowPlaying()
    }

    private func updateNowPlaying() {
        guard let track = current else {
            NowPlaying.publish(nil, isPlaying: isPlaying)
            return
        }
        let text: (title: String, artist: String) = nowPlayingText?(track) ?? (track.title, track.artist)
        NowPlaying.publish(
            NowPlayingSnapshot(
                track: track, title: text.title, artist: text.artist, duration: duration, position: position,
                isPlaying: isPlaying, artwork: artworkID == track.id ? artwork : nil
            ),
            isPlaying: isPlaying
        )
    }

    private func setupRemoteCommands() {
        RemoteCommands.install(RemoteHandlers(
            play: { [weak self] in self?.resume() },
            pause: { [weak self] in self?.pause() },
            toggle: { [weak self] in self?.toggle() },
            next: { [weak self] in self?.next() },
            previous: { [weak self] in self?.previous() },
            skip: { [weak self] seconds in self?.skip(by: seconds) },
            seek: { [weak self] seconds in self?.seek(to: seconds) }
        ))
    }
}
