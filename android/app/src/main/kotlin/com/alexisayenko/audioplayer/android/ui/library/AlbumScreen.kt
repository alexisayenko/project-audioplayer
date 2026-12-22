package com.alexisayenko.audioplayer.android.ui.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import com.alexisayenko.audioplayer.android.LocalAppGraph
import com.alexisayenko.audioplayer.android.data.AudioState
import com.alexisayenko.audioplayer.android.data.Transfer
import com.alexisayenko.audioplayer.android.download.HourlyLimit
import com.alexisayenko.audioplayer.android.logic.AlbumDownloadPlan
import com.alexisayenko.audioplayer.android.logic.AlbumLogic
import com.alexisayenko.audioplayer.android.logic.AlbumQuota
import com.alexisayenko.audioplayer.android.logic.formatTime
import com.alexisayenko.audioplayer.android.model.Album
import com.alexisayenko.audioplayer.android.model.AlbumTrack
import com.alexisayenko.audioplayer.android.model.Song
import com.alexisayenko.audioplayer.android.ui.CoverImage
import com.alexisayenko.audioplayer.android.ui.DS
import com.alexisayenko.audioplayer.android.ui.DSButton
import com.alexisayenko.audioplayer.android.ui.DSButtonKind
import com.alexisayenko.audioplayer.android.ui.DSIconButton
import com.alexisayenko.audioplayer.android.ui.DSText
import com.alexisayenko.audioplayer.android.ui.Hairline
import com.alexisayenko.audioplayer.android.ui.colors
import com.alexisayenko.audioplayer.android.ui.dsRounded
import com.alexisayenko.audioplayer.android.ui.dsShadow
import com.alexisayenko.audioplayer.android.ui.dsSlab
import com.alexisayenko.audioplayer.android.ui.icons.Icons
import com.alexisayenko.audioplayer.android.ui.shell.LocalDockHeight

/**
 * How the download of one album stands, read off the per-song transfers (AND-112): nothing is stored for an album, so
 * the card is right after the app was closed and opened again. Null when none of the album's songs is in the queue.
 */
internal data class AlbumProgress(
    /** Linked tracks in the library. */
    val linked: Int,
    val onPhone: Int,
    /** Waiting, fetching or copying. */
    val active: List<String>,
    val failed: Int,
    /** When the hourly limit lifts for the paused tracks (epoch milliseconds), or null. */
    val pausedUntilMs: Long?,
) {
    val title: String get() = if (active.isEmpty()) "$onPhone of $linked on the phone, $failed failed" else "Downloading: $onPhone of $linked on the phone"

    companion object {
        fun of(songs: List<Song>, phoneIds: Set<String>, transfers: Map<String, Transfer>): AlbumProgress? {
            val moving = songs.filter { it.id !in phoneIds }.mapNotNull { song -> transfers[song.id]?.let { song.id to it } }
            if (moving.isEmpty()) return null
            return AlbumProgress(
                linked = songs.size,
                onPhone = songs.count { it.id in phoneIds },
                active = moving.filter { it.second !is Transfer.Failed }.map { it.first },
                failed = moving.count { it.second is Transfer.Failed },
                pausedUntilMs = moving.mapNotNull { (it.second as? Transfer.Paused)?.resumeAtMs }.maxOrNull(),
            )
        }
    }
}

/**
 * One album as a song list (iOS `AlbumDetailView`, AND-111): the cover, "Artist · year", "N tracks, 1 h 04 min", the
 * status, Play, Shuffle and Queue for the tracks on the phone, "Download album" (AND-112) and the tracks in album
 * order. A linked track is a Library row: a tap plays the album from it when it is on the phone and opens Song details
 * otherwise, a long press opens Song details. A track without a song is a muted row with its number, title and length.
 */
@Composable
internal fun AlbumScreen(album: Album, onBack: () -> Unit, onEdit: (Song) -> Unit) {
    val graph = LocalAppGraph.current
    val library = graph.library
    val player = graph.player
    val session by graph.account.session.collectAsState()
    val songs by library.songs.collectAsState()
    val phoneIds by library.phoneIds.collectAsState()
    val transfers by library.transfers.collectAsState()
    val sync by library.status.collectAsState()
    val playing by player.state.collectAsState()
    val signedIn = session != null
    val offline = signedIn && sync.reachable == false
    val toast = remember { ToastState() }
    val actions = rememberSongActions(toast)
    var planning by rememberSaveable { mutableStateOf(false) }
    var detailsId by rememberSaveable { mutableStateOf<String?>(null) }

    val byId = remember(songs) { songs.associateBy { it.id } }
    val linked = remember(album, byId) { AlbumLogic.songs(album, byId) }
    val onPhone = linked.filter { it.id in phoneIds }
    val busy = transfers.filterValues { it !is Transfer.Failed }.keys
    val pending = linked.count { it.id !in phoneIds && it.id !in busy }
    val progress = AlbumProgress.of(linked, phoneIds, transfers)
    val ready = !signedIn || sync.synced || songs.isNotEmpty()
    val current = playing.current
    val skipped = linked.size - onPhone.size
    val skippedText = if (skipped > 0) ", $skipped not on this phone skipped" else ""

    val play: (Song) -> Unit = { song ->
        if (current?.id == song.id) player.toggle() else onPhone.indexOfFirst { it.id == song.id }.takeIf { it >= 0 }?.let { player.play(onPhone, it) }
    }
    val lines = listOf(
        AlbumLogic.byline(album),
        AlbumLogic.summary(album),
        listOf(if (ready && album.tracks.isNotEmpty() && !album.isLocal) AlbumLogic.statusText(album, byId.keys) else "", "${onPhone.size} on phone")
            .filter { it.isNotEmpty() }.joinToString(" · "),
    ).filter { it.isNotEmpty() }

    Box(Modifier.fillMaxSize().background(DS.colors.ground).statusBarsPadding()) {
        Column(Modifier.fillMaxSize()) {
            Row(
                Modifier.fillMaxWidth().padding(horizontal = DS.Space.space2).padding(top = DS.Space.space2),
                horizontalArrangement = Arrangement.spacedBy(DS.Space.space1),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                DSIconButton(Icons.chevronLeft, "Back to albums", onBack)
                DSText(album.title.ifEmpty { "Album" }, Modifier.weight(1f).semantics { heading() }, DS.Type.title, maxLines = 2)
            }
            val dock = LocalDockHeight.current
            val bars = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
            val side = Modifier.padding(horizontal = DS.Space.space4)
            LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(top = DS.Space.space2, bottom = DS.Space.space4 + maxOf(dock, bars))) {
                item(key = "album.head") {
                    Row(side.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.space4), verticalAlignment = Alignment.CenterVertically) {
                        val shape = dsRounded(DS.Radius.radiusSm)
                        CoverImage(
                            AlbumLogic.cover(album, songs.associate { it.id to it.thumbnail }),
                            Modifier.size(DS.Component.coverLg).dsShadow(DS.Shadow.depthSlab, shape).clip(shape).background(DS.colors.surfaceSunken),
                        )
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(DS.Space.space1)) {
                            lines.forEachIndexed { index, line ->
                                DSText(line, style = if (index == 0) DS.Type.subheadStrong else DS.Type.caption, color = if (index == 0) DS.colors.ink else DS.colors.inkMuted)
                            }
                        }
                    }
                }
                item(key = "album.keys") {
                    Row(side.fillMaxWidth().padding(top = DS.Space.space4), horizontalArrangement = Arrangement.spacedBy(DS.Space.space2)) {
                        LibraryPrimaryButton("Play", {
                            player.play(onPhone, 0)
                            toast.show("Playing ${onPhone.size} ${if (onPhone.size == 1) "song" else "songs"}$skippedText")
                        }, Modifier.weight(1f), icon = Icons.play, enabled = onPhone.isNotEmpty(), label = "Play album")
                        DSButton("Shuffle", {
                            player.setShuffle(true)
                            player.playAll(onPhone)
                            toast.show("Shuffling ${onPhone.size} ${if (onPhone.size == 1) "song" else "songs"}$skippedText")
                        }, Modifier.weight(1f), DSButtonKind.Quiet, enabled = onPhone.isNotEmpty())
                        DSButton("Queue", {
                            val added = player.enqueue(onPhone)
                            toast.show((if (added > 0) "Added $added to queue" else "Already in queue") + skippedText)
                        }, Modifier.weight(1f), DSButtonKind.Quiet, enabled = onPhone.isNotEmpty())
                    }
                }
                if (signedIn && !album.isLocal && linked.isNotEmpty()) {
                    item(key = "album.download") {
                        Column(side.fillMaxWidth().padding(top = DS.Space.space3), verticalArrangement = Arrangement.spacedBy(DS.Space.space2)) {
                            if (pending > 0) {
                                DSButton("Download album ($pending)", { planning = true }, Modifier.fillMaxWidth(), enabled = !offline)
                                if (offline) DSText("Offline. Download when the server answers again.", style = DS.Type.caption, color = DS.colors.inkMuted)
                            } else if (progress == null) {
                                DSText("All linked tracks are on this phone.", style = DS.Type.caption, color = DS.colors.inkMuted)
                            }
                            if (progress != null) {
                                AlbumProgressCard(progress, onCancel = { progress.active.forEach(library::cancelDownload) })
                            }
                        }
                    }
                }
                if (album.tracks.isEmpty()) {
                    item(key = "album.empty") { LibraryEmpty("No tracks", Icons.albums, "This album has no tracks.") }
                }
                itemsIndexed(album.tracks, key = { index, track -> "t:$index:${track.no}" }) { index, track ->
                    val song = track.songId?.let(byId::get)
                    val first = index == 0
                    val last = index == album.tracks.lastIndex
                    Column((if (first) side.padding(top = DS.Space.space4) else side).slabPiece(first = first, last = last)) {
                        if (song == null) {
                            MissingTrackRow(track)
                        } else {
                            val isOnPhone = song.id in phoneIds
                            val isCurrent = current?.id == song.id
                            LibrarySongRow(
                                song = song,
                                audio = if (isOnPhone) AudioState.Phone else library.audioState(song),
                                transfer = transfers[song.id],
                                playing = isCurrent,
                                isPlaying = playing.isPlaying,
                                offline = offline,
                                tapLabel = if (isOnPhone) (if (isCurrent && playing.isPlaying) "Pause" else "Play") else "Show details",
                                onTap = { if (isOnPhone) play(song) else detailsId = song.id },
                                onMenu = { detailsId = song.id },
                                onDownload = { actions.download(song) },
                                actions = listOf(CustomAccessibilityAction("Song details") { detailsId = song.id; true }),
                            )
                        }
                        if (!last) Hairline(Modifier.padding(horizontal = DS.Space.space3))
                    }
                }
            }
        }
        ToastHost(toast, Modifier.align(Alignment.TopCenter).padding(top = DS.Space.space2))
    }

    if (planning) {
        AlbumDownloadSheet(
            album = album, songs = byId, phoneIds = phoneIds, busy = busy,
            onStart = { plan ->
                val queued = graph.albums.download(plan)
                toast.show(if (queued > 0) "Downloading $queued ${if (queued == 1) "track" else "tracks"}" else "Nothing to download")
            },
            onDismiss = { planning = false },
        )
    }
    byId[detailsId]?.let { song -> SongDetailsSheet(song, onDismiss = { detailsId = null }, onEdit = onEdit, onPlay = play) }
}

/** An album track with no song yet (iOS `SongListEntry.missing`): muted, with its number, title and length. */
@Composable
private fun MissingTrackRow(track: AlbumTrack) {
    val length = track.durationS?.takeIf { it > 0 }?.let(::formatTime)
    Row(
        Modifier.fillMaxWidth().defaultMinSize(minHeight = DS.Component.rowHeight).alpha(DS.Opacity.dim)
            .clearAndSetSemantics { contentDescription = listOfNotNull("Track ${track.no}", track.title, length, "not in your library").joinToString(", ") }
            .padding(horizontal = DS.Space.space3, vertical = DS.Space.space2),
        horizontalArrangement = Arrangement.spacedBy(DS.Space.space3),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        DSText("${track.no}", Modifier.width(DS.Component.coverRow), DS.Type.time, DS.colors.inkMuted, maxLines = 1, align = TextAlign.Center)
        DSText(track.title, Modifier.weight(1f), DS.Type.subhead, maxLines = 2)
        if (length != null) DSText(length, style = DS.Type.time, color = DS.colors.inkMuted, maxLines = 1)
    }
}

/** The album's download as a card: how far it is, the hourly pause and Cancel; after failures, how to retry. */
@Composable
private fun AlbumProgressCard(progress: AlbumProgress, onCancel: () -> Unit) {
    Column(Modifier.fillMaxWidth().dsSlab().padding(DS.Space.space4), verticalArrangement = Arrangement.spacedBy(DS.Space.space2)) {
        DSText(progress.title, style = DS.Type.subheadStrong)
        progress.pausedUntilMs?.let { until ->
            HourlyLimit.pauseText(System.currentTimeMillis(), until)?.let { DSText(it, style = DS.Type.caption, color = DS.colors.accentInk) }
        }
        if (progress.failed > 0) {
            DSText("Tap Retry on a failed track, or Download album again.", style = DS.Type.caption, color = DS.colors.inkMuted)
        }
        if (progress.active.isNotEmpty()) DSButton("Cancel", onCancel, kind = DSButtonKind.Quiet)
    }
}

/**
 * The plan before the first transfer (iOS `AlbumDownloadSheet`, AND-112): what will be fetched and copied, the size, the
 * fetches left this hour, and the reason when the plan is blocked. Download hands the plan's songs to the download queue.
 */
@Composable
private fun AlbumDownloadSheet(
    album: Album,
    songs: Map<String, Song>,
    phoneIds: Set<String>,
    busy: Set<String>,
    onStart: (AlbumDownloadPlan) -> Unit,
    onDismiss: () -> Unit,
) {
    val store = LocalAppGraph.current.albums
    var usage by remember { mutableStateOf<AlbumQuota?>(null) }
    var loading by remember { mutableStateOf(true) }
    LaunchedEffect(album.id) {
        usage = store.usage()
        loading = false
    }
    val plan = remember(album, songs, phoneIds, busy, usage) {
        AlbumDownloadPlan.make(album.tracks, songs, phoneIds, usage, AlbumDownloadPlan.bytesPerSecond(songs.values, usage), busy)
    }
    val muted = DS.colors.inkMuted
    DSSheet(onDismiss, fill = DS.colors.ground) { close ->
        Column(Modifier.padding(horizontal = DS.Space.space4).padding(bottom = DS.Space.space5), verticalArrangement = Arrangement.spacedBy(DS.Space.space3)) {
            SheetHeader("Download album")
            DSText(album.title, style = DS.Type.headline, color = muted, maxLines = 2)
            Column(Modifier.fillMaxWidth().dsSlab().padding(DS.Space.space4), verticalArrangement = Arrangement.spacedBy(DS.Space.space2)) {
                DSText(plan.costLine, style = DS.Type.body)
                plan.linkedLine?.let { DSText(it, style = DS.Type.subhead, color = muted) }
                when {
                    loading -> DSText("Checking your limits…", style = DS.Type.subhead, color = muted)
                    plan.quotaLine != null -> DSText(plan.quotaLine!!, style = DS.Type.subhead, color = muted)
                    usage == null -> DSText("Couldn't read your limits. The server stops the download if one is reached.", style = DS.Type.subhead, color = muted)
                }
                plan.waitLine?.let { DSText(it, style = DS.Type.subhead, color = DS.colors.accentInk) }
                plan.blocked?.let { DSText(it, style = DS.Type.subhead, color = DS.colors.powerText, weight = FontWeight.W600) }
                if (plan.pending == 0) DSText("Every linked track is on this phone or already downloading.", style = DS.Type.subhead, color = muted)
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(DS.Space.space2)) {
                DSButton("Cancel", close, Modifier.weight(1f))
                LibraryPrimaryButton("Download", { close(); onStart(plan) }, Modifier.weight(1f), enabled = plan.runnable && !loading)
            }
        }
    }
}
