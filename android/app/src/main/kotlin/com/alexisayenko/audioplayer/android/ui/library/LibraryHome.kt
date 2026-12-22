@file:OptIn(ExperimentalFoundationApi::class, ExperimentalMaterial3Api::class)

package com.alexisayenko.audioplayer.android.ui.library

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.PullToRefreshDefaults
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import com.alexisayenko.audioplayer.android.LocalAppGraph
import com.alexisayenko.audioplayer.android.logic.AlbumLogic
import com.alexisayenko.audioplayer.android.logic.AlbumSort
import com.alexisayenko.audioplayer.android.model.Album
import com.alexisayenko.audioplayer.android.model.Song
import com.alexisayenko.audioplayer.android.ui.CoverImage
import com.alexisayenko.audioplayer.android.ui.DS
import com.alexisayenko.audioplayer.android.ui.DSButton
import com.alexisayenko.audioplayer.android.ui.DSText
import com.alexisayenko.audioplayer.android.ui.Hairline
import com.alexisayenko.audioplayer.android.ui.LitCircleButton
import com.alexisayenko.audioplayer.android.ui.colors
import com.alexisayenko.audioplayer.android.ui.dsClickable
import com.alexisayenko.audioplayer.android.ui.dsRounded
import com.alexisayenko.audioplayer.android.ui.dsShadow
import com.alexisayenko.audioplayer.android.ui.icons.DSIcon
import com.alexisayenko.audioplayer.android.ui.icons.Icons
import com.alexisayenko.audioplayer.android.ui.shell.AppTab
import com.alexisayenko.audioplayer.android.ui.shell.LocalDockHeight
import com.alexisayenko.audioplayer.android.ui.shell.LocalSelectTab
import com.alexisayenko.audioplayer.android.ui.shell.ScreenHeader
import kotlinx.coroutines.launch

/** The two lists of the Library (iOS `LibraryMode`). */
enum class LibraryMode(val title: String) { Songs("Songs"), Albums("Albums") }

/** "Songs | Albums" under the Library header (iOS `LibraryModeSwitch`, IOS-098). */
@Composable
internal fun LibraryModeSwitch(mode: LibraryMode, onMode: (LibraryMode) -> Unit, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth().padding(horizontal = DS.Space.space4), horizontalArrangement = Arrangement.spacedBy(DS.Space.space2)) {
        for (item in LibraryMode.entries) {
            LibraryFilterChip(
                item.title, if (item == LibraryMode.Songs) Icons.music else Icons.albums, selected = mode == item,
                onClick = { onMode(item) }, hint = "Shows ${item.title.lowercase()}",
            )
        }
    }
}

/**
 * The Library with its two modes (iOS `LibraryHome`, AND-110): the Songs list and the Albums list, each keeping its
 * search, filters and sort while the other shows, and the screen of one album above them. Signed in the albums are the
 * server's; signed out they are read off the songs on the phone, and the switch shows only when those name an album.
 * Back closes an open album.
 */
@Composable
fun LibraryHome(onAdd: () -> Unit, onEdit: (Song) -> Unit) {
    val graph = LocalAppGraph.current
    val session by graph.account.session.collectAsState()
    val songs by graph.library.songs.collectAsState()
    val server by graph.albums.albums.collectAsState()
    val signedIn = session != null
    val account = session?.email.orEmpty()
    var mode by rememberSaveable { mutableStateOf(LibraryMode.Songs) }
    var openId by rememberSaveable { mutableStateOf<String?>(null) }
    var seenAccount by rememberSaveable { mutableStateOf(account) }
    val holder = rememberSaveableStateHolder()

    val albums = remember(signedIn, server, songs) { if (signedIn) server else AlbumLogic.local(songs) }
    val showsSwitch = signedIn || albums.isNotEmpty()
    val open = albums.firstOrNull { it.id == openId }

    LaunchedEffect(account, signedIn) {
        if (seenAccount != account) {
            seenAccount = account
            openId = null
            if (!signedIn) mode = LibraryMode.Songs
        }
        if (signedIn) graph.albums.refresh()
    }
    LaunchedEffect(showsSwitch) { if (!showsSwitch) mode = LibraryMode.Songs }
    BackHandler(enabled = open != null) { openId = null }

    val switch: @Composable () -> Unit = { if (showsSwitch) LibraryModeSwitch(mode, { mode = it }) }
    when {
        open != null -> AlbumScreen(open, onBack = { openId = null }, onEdit = onEdit)
        mode == LibraryMode.Albums && showsSwitch -> holder.SaveableStateProvider(LibraryMode.Albums) {
            AlbumsScreen(albums, onAdd = onAdd, onOpen = { openId = it.id }, modeSwitch = switch)
        }
        else -> holder.SaveableStateProvider(LibraryMode.Songs) { LibraryScreen(onAdd, onEdit, modeSwitch = switch) }
    }
}

/**
 * The Albums mode of the Library (iOS `AlbumsView`, AND-110): covers in two columns (one at large text) with the
 * title and "N/M · K on phone", search over title, artist, genres and track titles, Sort by with its direction, and
 * the "On phone" filter. Pulling down reads the list again. [albums] is what [LibraryHome] chose to show.
 */
@Composable
internal fun AlbumsScreen(albums: List<Album>, onAdd: () -> Unit, onOpen: (Album) -> Unit, modeSwitch: @Composable () -> Unit) {
    val graph = LocalAppGraph.current
    val store = graph.albums
    val selectTab = LocalSelectTab.current
    val focus = LocalFocusManager.current
    val scope = rememberCoroutineScope()
    val session by graph.account.session.collectAsState()
    val songs by graph.library.songs.collectAsState()
    val phoneIds by graph.library.phoneIds.collectAsState()
    val sync by graph.library.status.collectAsState()
    val status by store.status.collectAsState()
    val signedIn = session != null

    var search by rememberSaveable { mutableStateOf("") }
    var sortLabel by rememberSaveable { mutableStateOf(AlbumSort.Added.label) }
    var reversed by rememberSaveable { mutableStateOf(false) }
    var onPhoneOnly by rememberSaveable { mutableStateOf(false) }
    var showSort by rememberSaveable { mutableStateOf(false) }
    var refreshing by remember { mutableStateOf(false) }
    val sort = AlbumSort.fromLabel(sortLabel) ?: AlbumSort.Added
    val list = rememberLazyListState()
    val pull = rememberPullToRefreshState()

    val libraryIds = remember(songs) { songs.mapTo(HashSet()) { it.id } }
    val thumbnails = remember(songs) { songs.associate { it.id to it.thumbnail } }
    val ready = !signedIn || sync.synced || songs.isNotEmpty()
    val shown = remember(albums, search, onPhoneOnly, sort, reversed, libraryIds, phoneIds) {
        val found = albums.filter { AlbumLogic.matches(it, search) }
            .filter { !onPhoneOnly || AlbumLogic.allLinkedOnPhone(it, libraryIds, phoneIds) }
        AlbumLogic.sorted(found, sort, reversed)
    }
    val loaded = !signedIn || status.loaded
    val refresh: () -> Unit = {
        scope.launch {
            refreshing = true
            store.refresh()
            refreshing = false
        }
    }
    val columns = if (LocalDensity.current.fontScale >= STACK_FONT_SCALE) 1 else 2

    Box(Modifier.fillMaxSize().background(DS.colors.ground).statusBarsPadding()) {
        Column(Modifier.fillMaxSize()) {
            ScreenHeader("Library", Modifier.padding(horizontal = DS.Space.space4).padding(top = DS.Space.space2)) {
                LitCircleButton(Icons.plus, if (signedIn) "Add a song" else "Sign in to add a song", {
                    focus.clearFocus()
                    if (signedIn) onAdd() else selectTab(AppTab.Settings)
                })
            }
            modeSwitch()
            PullToRefreshBox(
                isRefreshing = refreshing,
                onRefresh = refresh,
                modifier = Modifier.fillMaxSize(),
                state = pull,
                indicator = {
                    PullToRefreshDefaults.Indicator(
                        state = pull, isRefreshing = refreshing, modifier = Modifier.align(Alignment.TopCenter),
                        containerColor = DS.colors.surface, color = DS.colors.accentInk,
                    )
                },
            ) {
                val dock = LocalDockHeight.current
                val bars = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
                val pinned by remember { derivedStateOf { list.firstVisibleItemIndex > 0 } }
                val side = Modifier.padding(horizontal = DS.Space.space4)
                LazyColumn(Modifier.fillMaxSize(), state = list, contentPadding = PaddingValues(bottom = DS.Space.space4 + maxOf(dock, bars))) {
                    if (albums.isNotEmpty()) {
                        item(key = "albums.search") {
                            LibrarySearchField(
                                search, { search = it }, side.padding(top = DS.Space.space2),
                                placeholder = "Search albums, artists, tracks", label = "Search albums, artists and tracks",
                            )
                        }
                        stickyHeader(key = "albums.controls") {
                            Column(Modifier.background(DS.colors.ground)) {
                                Row(side.fillMaxWidth().defaultMinSize(minHeight = DS.Space.hit), verticalAlignment = Alignment.CenterVertically) {
                                    CircleIconButton(Icons.sortCriteria, "Sort by, ${sort.label}", { focus.clearFocus(); showSort = true }, selected = sort != AlbumSort.Added)
                                    CircleIconButton(
                                        if (reversed) Icons.sortAsc else Icons.sortDesc, "Reverse order, ${if (reversed) "on" else "off"}",
                                        { reversed = !reversed }, selected = reversed,
                                    )
                                    if (signedIn) {
                                        LibraryFilterChip(
                                            "On phone", Icons.phone, selected = onPhoneOnly, onClick = { onPhoneOnly = !onPhoneOnly },
                                            modifier = Modifier.padding(start = DS.Space.space1), hint = "Shows only albums with every linked track on this phone",
                                        )
                                    }
                                    DSText(
                                        "${shown.size} of ${albums.size}",
                                        Modifier.weight(1f).padding(start = DS.Space.space2).clearAndSetSemantics { contentDescription = "${shown.size} of ${albums.size} albums" },
                                        style = DS.Type.caption.copy(fontFeatureSettings = "tnum"),
                                        color = if (search.isNotEmpty() || onPhoneOnly) DS.colors.selectInk else DS.colors.inkMuted,
                                        maxLines = 1,
                                        align = TextAlign.End,
                                    )
                                }
                                Hairline(Modifier.alpha(if (pinned) 1f else 0f))
                            }
                        }
                    }
                    when {
                        !loaded && status.failure == null -> item(key = "albums.loading") { LibrarySkeleton(side.padding(top = DS.Space.space2)) }
                        !loaded -> item(key = "albums.failed") {
                            LibraryEmpty("Can't load albums", Icons.wifiOff, status.failure ?: "Check the connection and try again.") {
                                LibraryPrimaryButton("Retry", refresh)
                            }
                        }
                        albums.isEmpty() -> item(key = "albums.empty") {
                            LibraryEmpty(
                                "No albums yet", Icons.albums,
                                if (signedIn) {
                                    "Add an album on the web (Library, Albums, Add album). It appears here, ready to play and download."
                                } else {
                                    "The songs on this phone name no album."
                                },
                            )
                        }
                        shown.isEmpty() -> item(key = "albums.nomatch") {
                            LibraryEmpty("No albums found", Icons.search, "Try a different search or clear the filter.") {
                                DSButton("Clear filters", { focus.clearFocus(); search = ""; onPhoneOnly = false })
                            }
                        }
                        else -> {
                            if (signedIn && status.failure != null) {
                                item(key = "albums.offline") {
                                    LibraryBanner(
                                        Icons.wifiOff, "Offline. Showing the last albums. Downloaded songs still play.", "Retry", refresh,
                                        side.padding(top = DS.Space.space2), enabled = !status.loading,
                                    )
                                }
                            }
                            items(shown.chunked(columns), key = { row -> row.joinToString("|") { it.id } }) { row ->
                                Row(side.padding(top = DS.Space.space4), horizontalArrangement = Arrangement.spacedBy(DS.Space.space3)) {
                                    for (album in row) {
                                        AlbumCard(
                                            album = album,
                                            cover = AlbumLogic.cover(album, thumbnails),
                                            libraryIds = libraryIds,
                                            phoneIds = phoneIds,
                                            ready = ready,
                                            onOpen = { focus.clearFocus(); onOpen(album) },
                                            modifier = Modifier.weight(1f),
                                        )
                                    }
                                    repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showSort) {
        DSSheet({ showSort = false }) { close ->
            Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = DS.Space.space4).padding(bottom = DS.Space.space4)) {
                SheetHeader("Sort by")
                AlbumSort.entries.forEachIndexed { index, criterion ->
                    val current = sort == criterion
                    if (index > 0) Hairline()
                    Row(
                        Modifier.fillMaxWidth().defaultMinSize(minHeight = DS.Component.rowHeight)
                            .dsClickable(pressedAlpha = PRESSED) { sortLabel = criterion.label; close() }
                            .semantics(mergeDescendants = true) { selected = current },
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        DSText(criterion.label, Modifier.weight(1f), DS.Type.body, weight = if (current) FontWeight.W600 else null)
                        if (current) DSIcon(Icons.check, size = DS.Icon.iconNav, tint = DS.colors.accentInk)
                    }
                }
            }
        }
    }
}

/** One album of the grid (iOS `AlbumCard`): the square cover, the title and "N/M · K on phone". One TalkBack element. */
@Composable
internal fun AlbumCard(
    album: Album,
    cover: String?,
    libraryIds: Set<String>,
    phoneIds: Set<String>,
    ready: Boolean,
    onOpen: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val shape = dsRounded(DS.Radius.radiusSm)
    val spoken = listOf(album.title, AlbumLogic.byline(album), AlbumLogic.statusText(album, libraryIds, ready), AlbumLogic.phoneText(album, phoneIds))
        .filter { it.isNotEmpty() }.joinToString(", ")
    Column(
        modifier.dsClickable(pressedAlpha = PRESSED, label = "Open album", onClick = onOpen).clearAndSetSemantics { contentDescription = spoken },
        verticalArrangement = Arrangement.spacedBy(DS.Space.space2),
    ) {
        CoverImage(cover, Modifier.fillMaxWidth().aspectRatio(1f).dsShadow(DS.Shadow.depthSlab, shape).clip(shape).background(DS.colors.surfaceSunken))
        DSText(album.title, style = DS.Type.subhead, maxLines = 2, weight = FontWeight.W600)
        DSText(AlbumLogic.cardLine(album, libraryIds, phoneIds, ready), style = DS.Type.caption, color = DS.colors.inkMuted, maxLines = 2)
    }
}
