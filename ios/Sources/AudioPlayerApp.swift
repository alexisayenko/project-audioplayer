import SwiftUI

@main
struct AudioPlayerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var library = LibraryStore()
    @StateObject private var player = PlayerService()
    @StateObject private var settings = Settings()
    @StateObject private var server = ServerLink()
    @StateObject private var anon = AnonDownloader()
    @StateObject private var libraryQuery = LibraryQuery()
    @StateObject private var listening = ListeningStore()
    @StateObject private var streaming = StreamingPlayback()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(player.clock)
                .environmentObject(settings)
                .environmentObject(server)
                .environmentObject(server.board)
                .environmentObject(anon)
                .environmentObject(libraryQuery)
                .environmentObject(listening)
                .environmentObject(streaming)
                .task {
                    player.artworkServer = { [settings] in ArtworkServer(base: settings.serverURL, token: settings.token) }
                    player.shuffleCounts = { [listening] in listening.recentCounts }
                    streaming.install(player: player, settings: settings, library: library, server: server)
                    // Reachability is not known yet at launch, so every song that could stream is kept.
                    PlaybackPersistence.shared.install(player: player, library: library) { [library, settings] in
                        library.contains($0.id) || (ServerLink.hasCredentials(settings) && Playability.canStream($0))
                    }
                }
        }
    }
}
