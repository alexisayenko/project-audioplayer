import SwiftUI

struct SongRoute: Hashable {
    let id: String
}

/// One row of a song list: a library song, or an album track that has no song yet.
struct SongListEntry: Identifiable, Hashable {
    enum Kind: Hashable {
        case song(Track)
        case missing(number: Int, title: String, duration: Double?)
    }

    let id: String
    let kind: Kind

    static func song(_ track: Track) -> SongListEntry { SongListEntry(id: track.id, kind: .song(track)) }

    static func missing(number: Int, title: String, duration: Double?) -> SongListEntry {
        SongListEntry(id: "missing-\(number)", kind: .missing(number: number, title: title, duration: duration))
    }

    var track: Track? {
        if case .song(let track) = kind { return track }
        return nil
    }
}

/// Extra row actions a list can offer; the shared screen shows the ones that are set.
struct SongListActions {
    var move: ((IndexSet, Int) -> Void)?
    var remove: ((Track) -> Void)?
    var addToPlaylist: ((Track) -> Void)?
}

enum SongListLogic {
    static func playable(_ entries: [SongListEntry], phoneIDs: Set<String>, gate: StreamGate = .signedOut) -> [Track] {
        entries.compactMap(\.track).filter { Playability.canPlay($0, onPhone: phoneIDs.contains($0.id), gate: gate) }
    }
}

/// Transient message over a screen, the same look as the Library toast.
private struct ListToast: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let message {
                Text(message).font(T.caption).foregroundStyle(DS.Color.ink).padding(DS.Space.space3).libraryFloat()
                    .padding(.horizontal, DS.Space.space4)
                    .transition(.opacity.combined(with: .offset(y: dsReduceMotion ? 0 : -DS.Motion.enterOffset)))
                    .task(id: message) {
                        do { try await Task.sleep(for: .seconds(2)) } catch { return }
                        dsWithAnimation { self.message = nil }
                    }
            }
        }
        .onChange(of: message) { _, new in if let new { UIAccessibility.post(notification: .announcement, argument: new) } }
    }
}

extension View {
    func listToast(_ message: Binding<String?>) -> some View { modifier(ListToast(message: message)) }
}

/// The screen of one list of songs: a playlist or an album. Plays from the phone or by streaming, shows what is not on it yet, and takes list-specific controls through `extra` and `menu`.
struct SongListScreen<Extra: View, MenuItems: View>: View {
    let title: String
    var lines: [String] = []
    var coverSource: String?
    let entries: [SongListEntry]
    var actions = SongListActions()
    var isEditing = false
    var onDone: (() -> Void)?
    var emptyText = "No songs here yet."
    var transfer: (String) -> (progress: Double, waiting: Bool)? = { _ in nil }
    var showsMenu = true
    var compactHead = false
    var trackNumbers: [String: Int] = [:]
    var albumArtist: String?
    var transportExtra: AnyView?
    @ViewBuilder var extra: () -> Extra
    @ViewBuilder var menu: () -> MenuItems

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerService
    @EnvironmentObject private var server: ServerLink
    @EnvironmentObject private var settings: Settings
    @EnvironmentObject private var listening: ListeningStore
    @EnvironmentObject private var streaming: StreamingPlayback
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var toast: String?
    @State private var detail: SongRoute?
    @State private var tick = 0

    private var signedIn: Bool { ServerLink.hasCredentials(settings) }
    private var playable: [Track] { SongListLogic.playable(entries, phoneIDs: library.phoneIDs, gate: streaming.gate) }

    var body: some View {
        Group {
            if isEditing, actions.move != nil { editList } else { readList }
        }
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .dsGround().toolbar(.hidden, for: .navigationBar).pushedScreen()
        .listToast($toast)
        .sensoryFeedback(.success, trigger: tick)
        .navigationDestination(item: $detail) { route in
            SongDetailsView(id: route.id, play: { play($0) }, download: { download($0) }, notify: { toast = $0 },
                            deleted: { track in toast = "Deleted \"\(track.title)\"" })
        }
        .onChange(of: server.notice) { _, note in if let note { toast = note; server.notice = nil } }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").dsIcon(DS.Icon.iconNav).foregroundStyle(DS.Color.ink)
                    .frame(width: DS.Space.hit, height: DS.Space.hit)
            }.accessibilityLabel("Back")
            Spacer()
            if isEditing, let onDone {
                Text(title).font(T.headline).foregroundStyle(DS.Color.ink).lineLimit(1).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Done", action: onDone).font(T.subhead.weight(.semibold)).foregroundStyle(DS.Color.accentInk)
                    .frame(minWidth: DS.Space.hit, minHeight: DS.Space.hit)
            } else if showsMenu {
                Menu { menu() } label: {
                    Image(systemName: "ellipsis").dsIcon(DS.Icon.iconNav, weight: DS.Icon.iconWeight)
                        .foregroundStyle(DS.Color.ink).frame(width: DS.Space.hit, height: DS.Space.hit).contentShape(Rectangle())
                }.accessibilityLabel("Actions")
            }
        }.padding(.horizontal, DS.Space.space4).background(DS.Color.ground)
    }

    private var readList: some View {
        ScrollView {
            VStack(spacing: DS.Space.space4) {
                head
                transport
                extra()
                if entries.isEmpty {
                    Text(emptyText).font(T.body).foregroundStyle(DS.Color.inkMuted).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity).padding(.vertical, DS.Space.space6)
                } else {
                    rows
                }
            }.padding(.horizontal, DS.Space.space4).padding(.bottom, DS.Space.space4)
        }
        .dockClearance()
        .refreshable { await refreshLibrary() }
    }

    @ViewBuilder private var head: some View {
        if compactHead { compactHeader } else { regularHeader }
    }

    private var regularHeader: some View {
        VStack(spacing: DS.Space.space3) {
            CoverImage(source: coverSource).frame(width: DS.Component.detailsCover, height: DS.Component.detailsCover)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.radiusCard)).dsShadow(DS.Shadow.depthSlab).accessibilityHidden(true)
            VStack(spacing: DS.Space.space1) {
                Text(title).font(T.title).foregroundStyle(DS.Color.ink).lineLimit(3).accessibilityAddTraits(.isHeader)
                ForEach(lines, id: \.self) { Text($0).font(T.subhead).foregroundStyle(DS.Color.inkMuted) }
            }.multilineTextAlignment(.center)
        }
    }

    private var compactHeader: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Space.space3))
            : AnyLayout(HStackLayout(alignment: .top, spacing: DS.Space.space3))
        return layout {
            CoverImage(source: coverSource).frame(width: DS.Component.coverLg, height: DS.Component.coverLg)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.radiusSm)).dsShadow(DS.Shadow.depthSlab).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? DS.Space.space2 : DS.Space.space1) {
                Text(title).font(T.headline).foregroundStyle(DS.Color.ink).lineLimit(typeSize.isAccessibilitySize ? 2 : 3)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.7 : 1).accessibilityAddTraits(.isHeader)
                ForEach(Array(lines.prefix(typeSize.isAccessibilitySize ? 1 : lines.count).enumerated()), id: \.offset) { index, line in
                    Text(line).font(index == 0 ? T.subhead : T.caption).foregroundStyle(DS.Color.inkMuted)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var transport: some View {
        if compactHead {
            HStack(spacing: DS.Space.space2) {
                albumKey("Play", "play.fill", primary: true, action: { playList(shuffled: false) })
                albumKey("Shuffle", "shuffle", primary: false, action: { playList(shuffled: true) })
                albumKey("Queue", "text.badge.plus", primary: false, action: { addAllToQueue() })
                if let transportExtra { transportExtra }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if typeSize.isAccessibilitySize {
            VStack(spacing: DS.Space.space2) {
                HStack(spacing: DS.Space.space2) { playButton; shuffleButton }
                queueButton
                if let transportExtra { transportExtra }
            }
        } else {
            HStack(spacing: DS.Space.space2) {
                playButton; shuffleButton; queueButton
                if let transportExtra { transportExtra }
            }
        }
    }

    private var playButton: some View {
        Button { playList(shuffled: false) } label: { transportLabel("Play", "play.fill") }
            .buttonStyle(LibraryPrimaryStyle()).disabled(playable.isEmpty)
    }

    private var shuffleButton: some View {
        Button { playList(shuffled: true) } label: { transportLabel("Shuffle", "shuffle") }
            .buttonStyle(DSButtonStyle(kind: .outline)).disabled(playable.isEmpty)
    }

    private var queueButton: some View {
        Button { addAllToQueue() } label: { transportLabel("Queue", "text.badge.plus") }
            .buttonStyle(DSButtonStyle(kind: .outline)).disabled(playable.isEmpty)
    }

    private func albumKey(_ title: String, _ symbol: String, primary: Bool, action: @escaping () -> Void) -> some View {
        let iconOnly = typeSize.isAccessibilitySize
        return Button(action: action) {
            Label(title, systemImage: symbol).labelStyle(AlbumKeyLabelStyle(iconOnly: iconOnly))
                .dynamicTypeSize(iconOnly ? .large : typeSize)
        }
        .buttonStyle(AlbumKeyStyle(primary: primary, iconOnly: iconOnly)).disabled(playable.isEmpty)
        .accessibilityLabel(title)
    }

    private func transportLabel(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).lineLimit(1).minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 0.7)
            .frame(maxWidth: .infinity)
    }

    private var rows: some View {
        let queued = Set(player.queue.map(\.id))
        return LazyVStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                row(entry, queued: queued)
                if index < entries.count - 1 { LibraryHairline().padding(.horizontal, DS.Space.space3) }
            }
        }.clipShape(RoundedRectangle(cornerRadius: DS.Radius.radiusCard)).librarySlab()
    }

    @ViewBuilder private func row(_ entry: SongListEntry, queued: Set<String>) -> some View {
        switch entry.kind {
        case .song(let track): songRow(track, queued: queued.contains(track.id))
        case .missing(let number, let title, let duration): MissingTrackRow(number: number, title: title, duration: duration)
        }
    }

    private func songRow(_ track: Track, queued: Bool) -> some View {
        let onPhone = library.contains(track.id)
        let canPlay = streaming.canPlay(track)
        let current = player.current?.id == track.id
        let extra = transfer(track.id)
        let tracked = server.transfers[track.id] != nil
        return LiveProgress(id: track.id, tracked: tracked, fallback: extra?.progress) { progress in
            LibrarySongRow(track: track, progress: progress, onPhone: onPhone, streamable: canPlay && !onPhone,
                           preparing: server.preparing.contains(track.id), playing: current, isPlaying: player.isPlaying,
                           queued: queued, waiting: server.waiting.contains(track.id) || extra?.waiting == true,
                           offline: signedIn && server.reachable == false, retry: server.failed.contains(track.id),
                           listenedCount: signedIn && listening.loaded ? listening.entries[track.id]?.listened?.all ?? 0 : nil,
                           trackNumber: trackNumbers[track.id], albumArtist: albumArtist,
                           toggleQueue: canPlay && !current ? { toggleQueued(track) } : nil,
                           play: { play(track) }, details: { detail = SongRoute(id: track.id) }, download: { download(track) })
        }
            .contextMenu { menuItems(track, onPhone: onPhone, canPlay: canPlay, current: current, transferring: tracked || extra != nil) }
            .accessibilityActions {
                if canPlay && !current { Button(queued ? "Remove from queue" : "Add to queue") { toggleQueued(track) } }
                if let remove = actions.remove { Button("Remove from list") { remove(track) } }
            }
    }

    @ViewBuilder private func menuItems(_ track: Track, onPhone: Bool, canPlay: Bool, current: Bool, transferring: Bool) -> some View {
        if canPlay && !current {
            Button { player.playNext(track); toast = "Plays next" } label: { Label("Play next", systemImage: "text.insert") }
            Button { toggleQueued(track) } label: { Label("Add to queue", systemImage: "text.badge.plus") }
        }
        if signedIn && !onPhone && !transferring && track.onServer != false {
            Button { download(track) } label: { Label("Download", systemImage: "arrow.down.circle") }
        }
        if let addToPlaylist = actions.addToPlaylist {
            Button { addToPlaylist(track) } label: { Label("Add to playlist", systemImage: "music.note.list") }
        }
        if let remove = actions.remove {
            Button(role: .destructive) { remove(track) } label: { Label("Remove from list", systemImage: "minus.circle") }
        }
    }

    private var editList: some View {
        List {
            Section {
                ForEach(entries) { entry in editRow(entry) }
                    .onMove { actions.move?($0, $1) }
                    .onDelete { offsets in
                        for index in offsets { if let track = entries[index].track { actions.remove?(track) } }
                    }
            } header: { Text("Drag to reorder, swipe to remove").font(T.caption).foregroundStyle(DS.Color.inkMuted) }
        }
        .listStyle(.plain).scrollContentBackground(.hidden).dockClearance()
        .environment(\.editMode, .constant(.active))
    }

    private func editRow(_ entry: SongListEntry) -> some View {
        HStack(spacing: DS.Space.space3) {
            CoverImage(source: entry.track?.thumbnail).frame(width: DS.Component.coverRow, height: DS.Component.coverRow)
                .clipShape(RoundedRectangle(cornerRadius: DS.Radius.radiusSm)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DS.Space.space1) {
                Text(entry.track?.title ?? "").font(T.headline).foregroundStyle(DS.Color.ink).lineLimit(2)
                Text(entry.track?.librarySubtitle ?? "").font(T.subhead).foregroundStyle(DS.Color.inkMuted).lineLimit(1)
            }
        }.listRowBackground(DS.Color.surface)
    }

    private func play(_ track: Track) {
        if player.current?.id == track.id { player.toggle(); return }
        if streaming.canPlay(track) {
            let ready = playable
            if let index = ready.firstIndex(where: { $0.id == track.id }) { player.play(ready, startAt: index) }
            else { player.playNow(track) }
        } else if server.transfers[track.id] != nil || transfer(track.id) != nil {
            toast = server.preparing.contains(track.id) ? "Still fetching" : "Already downloading"
        } else if streaming.gate != .open {
            toast = streaming.gate.message
        } else if Playability.needsFetch(track) {
            server.fetchForStream(track, settings: settings, library: library, player: player)
        } else {
            toast = "Not on this iPhone"
        }
    }

    private func download(_ track: Track) {
        guard signedIn else { return }
        guard server.reachable != false else { toast = "Can't reach the server"; return }
        Task { _ = await server.download(track, settings: settings, into: library) }
    }

    private func playList(shuffled: Bool) {
        let list = playable
        guard !list.isEmpty else { toast = "No songs can play now"; return }
        let wasOn = player.shuffle
        if player.shuffle != shuffled { player.shuffle = shuffled }
        player.playAll(list)
        tick += 1
        let missing = entries.compactMap(\.track).count - list.count
        toast = PlaylistLogic.playNote(count: list.count, unavailable: missing, shuffled: shuffled, shuffleWasOn: wasOn)
    }

    private func addAllToQueue() {
        let list = playable
        guard !list.isEmpty else { toast = "No songs can play now"; return }
        let added = player.enqueue(list)
        if added > 0 { tick += 1 }
        let missing = entries.compactMap(\.track).count - list.count
        toast = PlaylistLogic.queueNote(added: added, already: list.count - added, unavailable: missing)
    }

    private func toggleQueued(_ track: Track) {
        guard player.current?.id != track.id else { return }
        if let index = player.queue.firstIndex(where: { $0.id == track.id }) {
            player.removeFromQueue(at: IndexSet(integer: index))
            toast = "Removed from queue"
        } else {
            let added = player.enqueue([track]) > 0
            if added { tick += 1 }
            toast = added ? "Added to queue" : "Already in queue"
        }
    }

    private func refreshLibrary() async {
        await server.syncCatalog(settings: settings, library: library)
    }
}

private struct AlbumKeyLabelStyle: LabelStyle {
    let iconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        if iconOnly {
            configuration.icon
        } else {
            HStack(spacing: DS.Space.space1) {
                configuration.icon
                configuration.title.lineLimit(1)
            }
        }
    }
}

/// One of the album's transport keys: equal flexible width, one label size; icon-only 44 pt at accessibility sizes.
private struct AlbumKeyStyle: ButtonStyle {
    let primary: Bool
    let iconOnly: Bool
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label.font(T.subhead.weight(.semibold))
            .padding(.horizontal, iconOnly ? 0 : DS.Space.space2)
            .frame(minWidth: DS.Space.hit, maxWidth: iconOnly ? DS.Space.hit : .infinity, minHeight: DS.Space.hit, maxHeight: iconOnly ? DS.Space.hit : nil)
        return Group {
            if primary {
                label.foregroundStyle(enabled ? DS.Color.onAccent : DS.Color.inkMuted)
                    .background {
                        if enabled { Capsule().fill(DS.Color.accent).dsShadow(DS.Shadow.depthGlow) }
                        else { Capsule().fill(DS.Color.accentTint) }
                    }
            } else {
                label.foregroundStyle(DS.Color.accentInk)
                    .overlay(Capsule().strokeBorder(DS.Color.accentInk, lineWidth: DS.Stroke.strokeThin))
                    .opacity(enabled ? 1 : DS.Opacity.dim)
            }
        }
        .contentShape(Capsule())
        .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// An album track with no song yet: muted, with its number, title and length.
struct MissingTrackRow: View {
    let number: Int
    let title: String
    let duration: Double?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: DS.Space.space3) {
            Text(String(number)).font(T.subhead).monospacedDigit().foregroundStyle(DS.Color.inkFaint)
                .frame(width: DS.Component.coverRow, alignment: .center)
            VStack(alignment: .leading, spacing: DS.Space.space1) {
                Text(title).font(T.headline).foregroundStyle(DS.Color.inkMuted).lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
                Text("Not in your library").font(T.caption).foregroundStyle(DS.Color.inkFaint)
            }
            Spacer(minLength: 0)
            if let duration, duration > 0 { Text(formatTime(duration)).font(T.time).foregroundStyle(DS.Color.inkFaint).fixedSize() }
        }
        .padding(.horizontal, DS.Space.space3).padding(.vertical, DS.Space.space3)
        .frame(maxWidth: .infinity, minHeight: DS.Component.coverRow + DS.Space.space3 * 2, alignment: .leading)
        .background(DS.Color.surface)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Track \(number), \(title), not in your library" + (duration.map { ", \(formatTime($0))" } ?? ""))
    }
}
