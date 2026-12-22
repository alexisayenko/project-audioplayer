package com.alexisayenko.audioplayer.android.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import com.alexisayenko.audioplayer.android.AppGraph
import com.alexisayenko.audioplayer.android.LocalAppGraph
import com.alexisayenko.audioplayer.android.data.AlbumsStatus
import com.alexisayenko.audioplayer.android.data.Transfer
import com.alexisayenko.audioplayer.android.model.Song
import com.alexisayenko.audioplayer.android.playback.PlayerController
import com.alexisayenko.audioplayer.android.playback.PlayerState
import com.alexisayenko.audioplayer.android.preview.FakeAccount
import com.alexisayenko.audioplayer.android.preview.FakeAlbums
import com.alexisayenko.audioplayer.android.preview.FakeGraph
import com.alexisayenko.audioplayer.android.preview.FakeLibrary
import com.alexisayenko.audioplayer.android.preview.SampleSongs
import com.alexisayenko.audioplayer.android.ui.library.AlbumProgress
import com.alexisayenko.audioplayer.android.ui.library.LibraryHome
import com.github.takahirom.roborazzi.captureScreenRoboImage
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/** The Albums mode of the Library, one album and "Download album" on the in-memory fakes (AND-110 to AND-112). */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = PHONE)
class AlbumsScreenshotTest {
    @get:Rule val compose = createComposeRule()

    private fun graph(
        library: FakeLibrary = FakeLibrary(),
        albums: FakeAlbums = FakeAlbums(),
        signedIn: Boolean = true,
        player: PlayerController = StillPlayer(PlayerState()),
    ) = FakeGraph(library = library, player = player, account = if (signedIn) FakeAccount() else FakeAccount(session = null), albums = albums)

    private fun show(graph: AppGraph, dark: Boolean = false, content: @Composable () -> Unit = { LibraryHome(onAdd = {}, onEdit = {}) }) {
        RuntimeEnvironment.setQualifiers(if (dark) "+night" else "+notnight")
        compose.setContent {
            ElectrophoneTheme(dark = dark) { CompositionLocalProvider(LocalAppGraph provides graph, content = content) }
        }
        compose.waitForIdle()
    }

    private fun capture(name: String, dark: Boolean = false) {
        compose.waitForIdle()
        compose.mainClock.advanceTimeBy(1_000)
        captureScreenRoboImage("build/outputs/roborazzi/$name${if (dark) "-dark" else ""}.png")
    }

    private fun openAlbums() = compose.onNodeWithContentDescription("Albums").performClick()

    private fun card(title: String) = compose.onNode(hasContentDescription(title, substring = true))

    @Test fun theSwitchSitsUnderTheLibraryHeader() {
        show(graph())
        compose.onNodeWithContentDescription("Songs").assertIsDisplayed()
        compose.onNodeWithContentDescription("Albums").assertIsDisplayed()
        capture("library-mode-switch")
    }

    @Test fun albums() {
        show(graph())
        openAlbums()
        card("Trance Nation, Various Artists · 1999, In library 5 of 5, On phone 1 of 5").assertIsDisplayed()
        card("Homework, Daft Punk · 1997, In library 1 of 3, On phone 1 of 3").assertIsDisplayed()
        capture("albums")
    }

    @Test fun albumsDark() {
        show(graph(), dark = true)
        openAlbums()
        capture("albums", dark = true)
    }

    @Test fun searchAndTheOnPhoneFilter() {
        show(graph())
        openAlbums()
        compose.onNodeWithContentDescription("Search albums, artists and tracks").performTextInput("sandstorm")
        compose.onNodeWithContentDescription("1 of 3 albums").assertIsDisplayed()
        compose.onNodeWithContentDescription("On phone").performClick()
        compose.onNode(hasText("No albums found")).assertIsDisplayed()
        capture("albums-none-found")
    }

    @Test fun sortSheet() {
        show(graph())
        openAlbums()
        compose.onNodeWithContentDescription("Sort by, Recently added").performClick()
        capture("albums-sort")
        compose.onNode(hasText("Title")).performClick()
        compose.onNodeWithContentDescription("Sort by, Title").assertIsDisplayed()
    }

    @Test fun noAlbumsYet() {
        show(graph(albums = FakeAlbums(albums = emptyList())))
        openAlbums()
        compose.onNode(hasText("No albums yet")).assertIsDisplayed()
        capture("albums-empty")
    }

    @Test fun cannotLoad() {
        show(graph(albums = FakeAlbums(albums = emptyList(), status = AlbumsStatus(failure = "Can't reach the server."))))
        openAlbums()
        compose.onNode(hasText("Can't load albums")).assertIsDisplayed()
        capture("albums-failed")
    }

    @Test fun offlineShowsTheLastList() {
        show(graph(albums = FakeAlbums(status = AlbumsStatus(loaded = true, failure = "Can't reach the server."))))
        openAlbums()
        compose.onNode(hasText("Offline. Showing the last albums. Downloaded songs still play.")).assertIsDisplayed()
        capture("albums-offline")
    }

    @Test fun signedOutTheAlbumsComeFromTheSongsOnThePhone() {
        val library = FakeLibrary(songs = SampleSongs.all.filter { it.id in SampleSongs.onPhone }, transfers = emptyMap())
        show(graph(library = library, signedIn = false))
        openAlbums()
        card("Homework, Daft Punk · 1997").assertIsDisplayed()
        card("Twisted").assertIsDisplayed()
        compose.onNodeWithContentDescription("3 of 3 albums").assertIsDisplayed()
        capture("albums-signed-out")
        card("Homework").performClick()
        compose.onNodeWithContentDescription("Play album").assertIsDisplayed()
        assertEquals(0, compose.onAllNodes(hasText("Download album", substring = true)).fetchSemanticsNodes().size)
        capture("album-signed-out")
    }

    @Test fun signedOutWithoutAlbumNamesThereIsNoSwitch() {
        val library = FakeLibrary(songs = SampleSongs.all.filter { it.id == "s3" }, phone = setOf("s3"), transfers = emptyMap())
        show(graph(library = library, signedIn = false))
        assertEquals(0, compose.onAllNodes(hasContentDescription("Albums")).fetchSemanticsNodes().size)
    }

    private fun openTranceNation(graph: AppGraph = graph(), dark: Boolean = false) {
        show(graph, dark)
        openAlbums()
        card("Trance Nation").performClick()
    }

    @Test fun album() {
        openTranceNation()
        compose.onNode(hasText("Various Artists · 1999")).assertIsDisplayed()
        compose.onNode(hasText("5 tracks, 31 min")).assertIsDisplayed()
        compose.onNode(hasText("In library 5 of 5 · 1 on phone")).assertIsDisplayed()
        capture("album")
    }

    @Test fun albumDark() {
        openTranceNation(dark = true)
        capture("album", dark = true)
    }

    @Test fun albumWithUnlinkedTracks() {
        show(graph())
        openAlbums()
        card("Homework").performClick()
        compose.onNodeWithContentDescription("Track 1, Daftendirekt, 2:44, not in your library").assertIsDisplayed()
        capture("album-unlinked")
        compose.onNodeWithContentDescription("Back to albums").performClick()
        card("Homework").assertIsDisplayed()
    }

    @Test fun playStartsThePhoneSongsInAlbumOrder() {
        var played: List<String>? = null
        val player = object : PlayerController by StillPlayer(PlayerState()) {
            override fun play(songs: List<Song>, startIndex: Int) {
                played = songs.map { it.id } + "at$startIndex"
            }
        }
        openTranceNation(graph(player = player))
        compose.onNodeWithContentDescription("Play album").performClick()
        assertEquals(listOf("s2", "at0"), played)
    }

    @Test fun downloadAlbumShowsThePlanAndQueuesWhatIsLeft() {
        val albums = FakeAlbums()
        openTranceNation(graph(library = FakeLibrary(transfers = mapOf("s6" to Transfer.Fetching(null))), albums = albums))
        compose.onNode(hasText("Download album (3)")).performClick()
        compose.onNode(hasText("5 tracks, 1 on the phone, 1 already downloading, 1 to fetch, 2 to copy", substring = true)).assertIsDisplayed()
        compose.onNode(hasText("20 server fetches left this hour")).assertIsDisplayed()
        capture("album-download-plan")
        compose.onNodeWithContentDescription("Download").performClick()
        compose.waitForIdle()
        assertEquals(listOf("s5", "s8", "s10"), albums.downloaded)
    }

    @Test fun aRunningDownloadShowsItsCard() {
        val transfers = mapOf("s5" to Transfer.Copying(0.42f), "s6" to Transfer.Paused(System.currentTimeMillis() + 23 * 60_000L))
        openTranceNation(graph(library = FakeLibrary(transfers = transfers)))
        compose.onNode(hasText("Downloading: 1 of 5 on the phone")).assertIsDisplayed()
        compose.onNode(hasText("Paused: hourly limit", substring = true)).assertExists()
        capture("album-downloading")
    }

    @Test fun progressIsReadOffTheTransfers() {
        val songs = SampleSongs.all.filter { it.id in setOf("s2", "s5", "s6", "s9") }
        assertNull(AlbumProgress.of(songs, setOf("s2"), emptyMap()))
        val progress = AlbumProgress.of(songs, setOf("s2"), mapOf("s5" to Transfer.Copying(0.4f), "s6" to Transfer.Paused(9_000L), "s9" to Transfer.Failed("x"), "s2" to Transfer.Waiting))!!
        assertEquals(4, progress.linked)
        assertEquals(1, progress.onPhone)
        assertEquals(listOf("s5", "s6"), progress.active)
        assertEquals(1, progress.failed)
        assertEquals(9_000L, progress.pausedUntilMs)
        assertEquals("Downloading: 1 of 4 on the phone", progress.title)
        assertEquals("1 of 4 on the phone, 1 failed", AlbumProgress.of(songs, setOf("s2"), mapOf("s9" to Transfer.Failed("x")))!!.title)
    }
}
