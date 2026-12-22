import SwiftUI

struct SongDetailsView: View {
    let id: String
    let play: (Track) -> Void
    let download: (Track) -> Void
    let notify: (String) -> Void
    let deleted: (Track) -> Void
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerService
    @EnvironmentObject private var server: ServerLink
    @EnvironmentObject private var anon: AnonDownloader
    @EnvironmentObject private var settings: Settings
    @EnvironmentObject private var listening: ListeningStore
    @EnvironmentObject private var streaming: StreamingPlayback
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing: ServerSong?
    @State private var share = false
    @State private var addingToPlaylist = false
    @State private var confirmDelete = false
    @State private var confirmRemove = false
    @ScaledMetric(relativeTo: .title) private var valueHeight: CGFloat = DS.Space.space8
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = DS.Component.navIconFrame
    @State private var deleting = false
    @State private var didDelete = false
    @State private var tick = 0
    private var track: Track? { library.songs.first { $0.id == id } }
    private var signedIn: Bool { ServerLink.hasCredentials(settings) }
    private var current: Bool { player.current?.id == id }
    private var coverSide: CGFloat { typeSize.isAccessibilitySize ? DS.Component.detailsCover * 0.6 : DS.Component.detailsCover }
    private var transferring: Bool { server.transfers[id] != nil || anon.transfers[id] != nil }
    private var preparing: Bool { server.preparing.contains(id) }

    /// The big button plays (from the phone or the server) instead of downloading.
    private func listens(_ track: Track) -> Bool {
        if library.contains(id) { return true }
        return streaming.gate == .open && track.localOnly != true && (!transferring || preparing)
    }

    var body: some View {
        Group {
            if let track {
                ScrollView {
                    VStack(spacing: typeSize.isAccessibilitySize ? DS.Space.space2 : DS.Space.space4) {
                        CoverImage(source: track.thumbnail).frame(width: coverSide, height: coverSide)
                            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.radiusCard)).dsShadow(DS.Shadow.depthSlab).accessibilityHidden(true)
                        VStack(spacing: DS.Space.space1) {
                            Text(track.title).font(T.title).foregroundStyle(DS.Color.ink).lineLimit(3)
                            Text(artistYearLine(track)).font(T.body).foregroundStyle(DS.Color.inkMuted)
                                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).truncationMode(.tail)
                            if !versionLine(track).isEmpty {
                                Text(versionLine(track)).font(T.subhead).foregroundStyle(DS.Color.inkMuted)
                            }
                        }.multilineTextAlignment(.center)
                        primary(track)
                        facts(track)
                        if signedIn && listening.loaded { statistics }
                        actions(track)
                        Button { confirmDelete = true } label: {
                            Label("Delete from library", systemImage: "trash").font(T.body).foregroundStyle(DS.Color.powerText)
                                .frame(minHeight: DS.Component.rowHeight)
                        }.buttonStyle(LibraryPressStyle()).disabled(deleting).padding(.top, DS.Space.space8)
                    }
                    .padding(.horizontal, DS.Space.space4).padding(.vertical, DS.Space.space4)
                }
                .dockClearance()
                .safeAreaInset(edge: .top, spacing: 0) { header(track) }
                .confirmationDialog("Delete \"\(track.title)\" from the library?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete from library", role: .destructive) { Task { await delete(track) } }
                } message: {
                    Text(signedIn && track.localOnly != true ? "Removes the song from your library, on the server and on this iPhone." : "Removes the song and its audio from this iPhone.")
                }
                .confirmationDialog("Remove \"\(track.title)\" from this iPhone?", isPresented: $confirmRemove, titleVisibility: .visible) {
                    Button("Remove from iPhone", role: .destructive) { library.removeAudio(id); notify("Removed from this iPhone") }
                } message: { Text("The song stays in your library. Tap Download to get it back.") }
                .sheet(isPresented: $addingToPlaylist) { PlaylistPickerSheet(songIDs: [id]) { notify($0) } }
                .sheet(isPresented: $share) {
                    ShareSheet(track: track, position: current ? player.position : 0, duration: track.duration ?? 0)
                }
            } else { Color.clear }
        }
        .dsGround().toolbar(.hidden, for: .navigationBar).pushedScreen()
        .sheet(item: $editing) { SongEditView(song: $0) }
        .sensoryFeedback(.success, trigger: tick)
        .onChange(of: library.songs) { _, _ in
            if track == nil && !deleting && !didDelete { dismiss(); notify("This song is no longer in your library") }
        }
    }

    private func header(_ track: Track) -> some View {
        let title = Text("Song Details").font(T.headline).foregroundStyle(DS.Color.ink).accessibilityAddTraits(.isHeader)
        let bar = HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").dsIcon(DS.Icon.iconNav).foregroundStyle(DS.Color.ink)
                    .frame(width: DS.Space.hit, height: DS.Space.hit)
            }.accessibilityLabel("Back")
            Spacer()
            if signedIn {
                Button("Edit") { editing = ServerSong(track) }.font(T.subhead.weight(.semibold)).foregroundStyle(DS.Color.accentInk)
                    .frame(minWidth: DS.Space.hit, minHeight: DS.Space.hit)
            }
        }
        return Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Space.space2) {
                    bar
                    title.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                ZStack { title; bar }
            }
        }.padding(.horizontal, DS.Space.space4).background(DS.Color.ground)
    }
    private func versionLine(_ track: Track) -> String {
        track.version?.name ?? track.version?.type?.capitalized ?? ""
    }
    private func artistYearLine(_ track: Track) -> String {
        [track.libraryArtist, typeSize.isAccessibilitySize ? "" : track.libraryYear.map(String.init) ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
    private func primary(_ track: Track) -> some View {
        LiveProgress(id: id, tracked: server.transfers[id] != nil, fallback: anon.transfers[id]?.progress) { progress in
            primaryButton(track, progress: progress)
        }
    }
    private func primaryButton(_ track: Track, progress: Double?) -> some View {
        let listen = listens(track)
        let noAudio = !listen && track.onServer == false && progress == nil
        let pausing = current && player.isPlaying
        let idleTitle: String
        let symbol: String
        if listen {
            idleTitle = pausing ? "Pause" : "Play"
            symbol = pausing ? "pause.fill" : "play.fill"
        } else {
            if noAudio {
                idleTitle = "No audio yet"
            } else {
                idleTitle = typeSize.isAccessibilitySize ? "Download" : "Download to iPhone"
            }
            symbol = "arrow.down.circle"
        }
        let title = progress.map { "\(preparing ? "Fetching" : "Downloading") \(Int(min(1, max(0, $0)) * 100))%" } ?? idleTitle
        return Button { if listen { play(track) } else { download(track) } } label: {
            if typeSize.isAccessibilitySize {
                HStack(spacing: DS.Space.space2) {
                    Image(systemName: symbol)
                    Text(title).lineLimit(1).minimumScaleFactor(0.6)
                }.frame(maxWidth: .infinity, minHeight: DS.Component.iconButton).padding(.horizontal, DS.Space.space3)
            } else {
                Label(title, systemImage: symbol).frame(minWidth: DS.Component.detailsCover)
            }
        }
        .buttonStyle(LibraryPrimaryStyle()).disabled(noAudio || progress != nil || (!listen && !signedIn))
        .accessibilityLabel(!listen && !noAudio && progress == nil ? "Download to iPhone" : title)
    }
    private func facts(_ track: Track) -> some View {
        var rows: [AnyView] = []
        var compact: [(String, String)] = []
        if let duration = track.duration, duration > 0 { compact.append(("Duration", formatTime(duration))) }
        if let bpm = track.bpm { compact.append(("BPM", "\(Int(bpm.rounded())) BPM")) }
        if !compact.isEmpty { rows.append(AnyView(compactFacts(compact))) }
        let genres = LibraryFacet.genres.keys(track).filter { $0 != LibraryFacet.genres.unknown }.sorted().map { LibraryFacet.genres.label($0) }
        if !genres.isEmpty { rows.append(AnyView(pills("Genres", genres))) }
        let tags = LibraryFacet.tags.keys(track).sorted().map { LibraryFacet.tags.label($0) }
        if !tags.isEmpty { rows.append(AnyView(pills("Tags", tags))) }
        let countries = LibraryFacet.countries.keys(track).filter { $0 != LibraryFacet.countries.unknown }.sorted().map { LibraryFacet.countries.label($0) }
        if !countries.isEmpty { rows.append(AnyView(fact("Country", countries.joined(separator: ", ")))) }
        if library.contains(id) {
            rows.append(AnyView(fact("File name", track.fileURL.lastPathComponent).contextMenu {
                Button("Copy file name") { UIPasteboard.general.string = track.fileURL.lastPathComponent; notify("File name copied") }
            }))
        }
        if let url = source(track) {
            rows.append(AnyView(Button { openURL(url) } label: {
                HStack { Text("Source").foregroundStyle(DS.Color.inkMuted); Spacer(); Text(url.host?.contains("soundcloud") == true ? "SoundCloud" : "YouTube"); Image(systemName: "chevron.right") }
                    .font(T.subhead).foregroundStyle(DS.Color.ink).frame(minHeight: DS.Component.rowHeight).contentShape(Rectangle())
            }.buttonStyle(LibraryPressStyle())))
        }
        return slab(rows)
    }
    private func slab(_ rows: [AnyView]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                if index > 0 { LibraryHairline() }
                rows[index]
            }
        }.padding(.horizontal, DS.Space.space4).librarySlab()
    }
    private func compactFacts(_ items: [(String, String)]) -> some View {
        let cells = ForEach(items.indices, id: \.self) { index in
            VStack(alignment: .leading, spacing: DS.Space.space1) {
                Text(items[index].0).font(T.caption).foregroundStyle(DS.Color.inkMuted)
                Text(items[index].1).font(T.subhead).foregroundStyle(DS.Color.ink).lineLimit(typeSize >= .accessibility2 ? nil : 1).minimumScaleFactor(typeSize >= .accessibility2 ? 1 : 0.7)
            }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
        }
        return Group {
            if typeSize >= .accessibility2 {
                VStack(alignment: .leading, spacing: DS.Space.space2) { cells }
            } else {
                HStack(spacing: DS.Space.space3) { cells }.frame(minHeight: DS.Component.rowHeight)
            }
        }.padding(.vertical, DS.Space.space3)
    }
    private func fact(_ label: String, _ value: String) -> some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Space.space1) {
                    Text(label).foregroundStyle(DS.Color.inkMuted); Text(value).foregroundStyle(DS.Color.ink)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, DS.Space.space2)
            } else {
                HStack(spacing: DS.Space.space3) {
                    Text(label).foregroundStyle(DS.Color.inkMuted).fixedSize()
                    Spacer(minLength: 0)
                    Text(value).foregroundStyle(DS.Color.ink).multilineTextAlignment(.trailing)
                        .lineLimit(label == "File name" ? 1 : nil).truncationMode(.middle)
                }.frame(minHeight: DS.Component.rowHeight)
            }
        }.font(T.subhead).accessibilityElement(children: .combine)
    }
    private func pills(_ title: String, _ values: [String]) -> some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: DS.Space.space2) {
                    Text(title).font(T.subhead).foregroundStyle(DS.Color.inkMuted)
                    pillFlow(values)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, DS.Space.space2)
            } else {
                HStack(spacing: DS.Space.space3) {
                    Text(title).font(T.subhead).foregroundStyle(DS.Color.inkMuted).fixedSize()
                    Spacer(minLength: 0)
                    pillFlow(values)
                }.frame(minHeight: DS.Component.rowHeight)
            }
        }
    }
    private func pillFlow(_ values: [String]) -> some View {
        FlowLayout {
            ForEach(values, id: \.self) { value in
                let chip = Text(value).font(T.subhead.weight(.medium)).foregroundStyle(DS.Color.ink)
                    .lineLimit(2).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, DS.Space.space3).frame(minHeight: DS.Component.iconButton)
                    .background(RoundedRectangle(cornerRadius: DS.Component.iconButton / 2).fill(DS.Color.accentTint))
                if typeSize.isAccessibilitySize { chip.flowFill(minWidth: DS.Component.detailsCover) } else { chip }
            }
        }
    }
    private var statistics: some View {
        let entry = listening.entries[id]
        let date = entry?.lastListened.flatMap { ISO8601DateFormatter().date(from: $0 + "T00:00:00Z") }
        return VStack(alignment: .leading, spacing: DS.Space.space2) {
            SectionLabel("Playback statistics")
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: DS.Space.space3) { statisticCells(entry, date: date) }
                VStack(spacing: DS.Space.space3) { statisticCells(entry, date: date) }
            }.padding(DS.Space.space4).frame(maxWidth: .infinity).librarySlab()
        }
    }
    @ViewBuilder private func statisticCells(_ entry: LibraryListeningEntry?, date: Date?) -> some View {
        stat("Plays", String(entry?.listened?.all ?? 0))
        stat("Last played", date.map { $0.formatted(.relative(presentation: .named)) } ?? "Never", voice: date?.formatted(date: .complete, time: .omitted))
        let minutes = Int(max(0, entry?.totalListenedS ?? 0)) / 60
        stat("Total listened", minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min")
    }
    private func stat(_ label: String, _ value: String, voice: String? = nil) -> some View {
        VStack(spacing: DS.Space.space1) {
            Text(value).font(T.title).foregroundStyle(DS.Color.ink).lineLimit(1).minimumScaleFactor(0.5)
                .frame(height: valueHeight, alignment: .bottom)
            Text(label).font(T.caption).foregroundStyle(DS.Color.inkMuted)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).accessibilityElement(children: .ignore).accessibilityLabel("\(label), \(voice ?? value)")
    }
    private func actions(_ track: Track) -> some View {
        var rows: [AnyView] = []
        if streaming.canPlay(track) && !current {
            rows.append(AnyView(action("Play next", "text.insert") { player.playNext(track); tick += 1; notify("Plays next") }))
            rows.append(AnyView(action("Add to queue", "text.badge.plus") {
                let added = player.enqueue([track]) > 0
                if added { tick += 1 }; notify(added ? "Added to queue" : "Already in queue")
            }))
        }
        if listens(track) && !library.contains(id) && track.onServer != false && !transferring {
            rows.append(AnyView(action("Download to iPhone", "arrow.down.circle") { download(track) }))
        }
        if signedIn && track.localOnly != true { rows.append(AnyView(action("Add to playlist", "music.note.list") { addingToPlaylist = true })) }
        rows.append(AnyView(action("Share link", "square.and.arrow.up") { share = true }))
        if library.contains(id) && track.localOnly != true && !current && signedIn {
            rows.append(AnyView(action("Remove from iPhone", "iphone.slash") { confirmRemove = true }))
        }
        return slab(rows)
    }
    private func action(_ title: String, _ icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label { Text(title) } icon: { Image(systemName: icon).frame(width: iconWidth) }
                .font(T.body).foregroundStyle(DS.Color.ink)
                .frame(maxWidth: .infinity, minHeight: DS.Component.rowHeight, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(LibraryPressStyle())
    }
    private func source(_ track: Track) -> URL? {
        ([track.sourceURL] + (track.sources ?? []).map(\.url)).compactMap { $0 }.compactMap(URL.init(string:))
            .first { ["https", "http"].contains($0.scheme?.lowercased() ?? "") }
    }
    private func delete(_ track: Track) async {
        guard !deleting else { return }
        deleting = true
        defer { deleting = false }
        if signedIn && track.localOnly != true {
            do { try await APIClient(baseURL: settings.serverURL, token: settings.token).delete(id) }
            catch APIError.http(404, _) { /* Already removed remotely; finish local deletion. */ }
            catch { notify("Couldn't delete. Check the server and try again."); return }
        }
        let offsets = IndexSet(player.queue.indices.filter { player.queue[$0].id == id })
        let continuePlayback = current && player.isPlaying
        if !offsets.isEmpty { player.removeFromQueue(at: offsets) }
        didDelete = true
        library.delete(id)
        if continuePlayback && player.current != nil { player.resume() }
        deleted(track)
    }
}

/// Retain the native edge-swipe gesture with the artboard's custom navigation bar.
struct LibraryBackSwipe: UIViewControllerRepresentable {
    func makeUIViewController(context _: Context) -> Controller { Controller() }
    func updateUIViewController(_: Controller, context _: Context) {
        // The controller holds all the state it needs.
    }

    final class Controller: UIViewController {
        private weak var previousDelegate: UIGestureRecognizerDelegate?
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let navigationController, navigationController.viewControllers.count > 1,
                  let gesture = navigationController.interactivePopGestureRecognizer else { return }
            previousDelegate = gesture.delegate
            gesture.delegate = nil
            gesture.isEnabled = true
        }
        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            navigationController?.interactivePopGestureRecognizer?.delegate = previousDelegate
        }
    }
}
