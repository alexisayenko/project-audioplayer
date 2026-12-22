package com.alexisayenko.audioplayer.android.logic

import com.alexisayenko.audioplayer.android.model.Album
import com.alexisayenko.audioplayer.android.model.AlbumTrack
import com.alexisayenko.audioplayer.android.model.Song
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Mirrors the `AlbumLogic` and `AlbumDownloadPlan` cases of `ios/Tests/AlbumTests.swift`; the `AlbumRun` cases have no
 * counterpart because an album download on Android is the per-song queue. [AlbumLogic.local] is Android's own.
 */
class AlbumLogicTest {
    private fun album(
        id: String = "alb",
        title: String = "Tumult",
        artist: String? = "Derango",
        year: Int? = 2003,
        created: String? = null,
        cover: String? = null,
        genres: List<String>? = null,
        tracks: List<AlbumTrack>,
    ) = Album(id = id, title = title, artist = artist, year = year, genres = genres, coverUrl = cover, tracks = tracks, createdAt = created)

    private val three = album(tracks = listOf(AlbumTrack(1, "a", songId = "s1"), AlbumTrack(2, "b", songId = "s2"), AlbumTrack(3, "c")))

    private fun song(id: String, seconds: Double? = 100.0, onServer: Boolean? = true, album: String? = null, artist: String = "Artist", year: Int? = null) =
        Song(id = id, title = id.uppercase(), artist = artist, duration = seconds, onServer = onServer, album = album, year = year)

    @Test
    fun statusIsCompleteOnlyWhenEveryTrackIsLinkedToALibrarySong() {
        assertEquals("In library 2 of 3", AlbumLogic.statusText(three, setOf("s1", "s2")))
        assertEquals("In library 1 of 3", AlbumLogic.statusText(three, setOf("s1")))
        assertFalse(AlbumLogic.isComplete(three, setOf("s1", "s2")))
        val full = album(tracks = three.tracks.take(2))
        assertEquals("In library 2 of 2", AlbumLogic.statusText(full, setOf("s1", "s2")))
        assertTrue(AlbumLogic.isComplete(full, setOf("s1", "s2")))
        assertEquals("No tracks", AlbumLogic.statusText(album(tracks = emptyList()), emptySet()))
        assertEquals("3 tracks", AlbumLogic.statusText(three, emptySet(), ready = false))
        assertFalse(AlbumLogic.isComplete(full, setOf("s1", "s2"), ready = false))
    }

    @Test
    fun phoneTextAndTheOnPhoneFilter() {
        assertEquals("On phone 1 of 3", AlbumLogic.phoneText(three, setOf("s2", "other")))
        assertEquals("2/3 · 1 on phone", AlbumLogic.cardLine(three, setOf("s1", "s2"), setOf("s2")))
        assertEquals("3 tracks", AlbumLogic.cardLine(three, emptySet(), emptySet(), ready = false))
        assertTrue(AlbumLogic.allLinkedOnPhone(three, setOf("s1", "s2"), setOf("s1", "s2")))
        assertFalse(AlbumLogic.allLinkedOnPhone(three, setOf("s1", "s2"), setOf("s1")))
        assertFalse(AlbumLogic.allLinkedOnPhone(album(tracks = emptyList()), emptySet(), emptySet()))
    }

    @Test
    fun lengthTextMarksUnknownTracks() {
        val known = listOf(AlbumTrack(1, "a", 1800.0), AlbumTrack(2, "b", 1800.0))
        assertEquals("1 h 00 min", AlbumLogic.lengthText(known))
        assertEquals("~1 h 00 min", AlbumLogic.lengthText(known + AlbumTrack(3, "c")))
        assertNull(AlbumLogic.lengthText(listOf(AlbumTrack(1, "a"))))
        assertEquals("2 tracks, 1 h 00 min", AlbumLogic.summary(album(tracks = known)))
        assertEquals("1 track", AlbumLogic.summary(album(tracks = listOf(AlbumTrack(1, "a")))))
    }

    @Test
    fun searchFoldsCaseAndAccentsAndLooksInTracks() {
        val a = album(title = "Café del Mar", genres = listOf("Chillout"), tracks = listOf(AlbumTrack(1, "Sunset")))
        for (term in listOf("cafe", "SUNSET", "derango", "chill", "  ")) assertTrue(term, AlbumLogic.matches(a, term))
        assertFalse(AlbumLogic.matches(a, "missing"))
    }

    @Test
    fun sorts() {
        val a = album(id = "a", title = "Beta", artist = "Zed", year = 2001, created = "2026-01-01", tracks = listOf(AlbumTrack(1, "x", 100.0)))
        val b = album(id = "b", title = "alpha", artist = "Abba", year = null, created = "2026-03-01", tracks = listOf(AlbumTrack(1, "x")))
        val c = album(id = "c", title = "Gamma", artist = "abba", year = 2010, created = "2026-02-01", tracks = listOf(AlbumTrack(1, "x", 200.0), AlbumTrack(2, "y", 200.0)))
        val all = listOf(a, b, c)
        fun ids(sort: AlbumSort, reversed: Boolean = false) = AlbumLogic.sorted(all, sort, reversed).map { it.id }
        assertEquals(listOf("b", "a", "c"), ids(AlbumSort.Title))
        assertEquals(listOf("b", "c", "a"), ids(AlbumSort.Added))
        assertEquals(listOf("b", "c", "a"), ids(AlbumSort.Artist))
        assertEquals(listOf("c", "a", "b"), ids(AlbumSort.Year))
        assertEquals("c", ids(AlbumSort.Tracks).first())
        assertEquals(listOf("c", "a", "b"), ids(AlbumSort.Length))
        assertEquals(listOf("c", "a", "b"), ids(AlbumSort.Title, reversed = true))
        assertEquals(AlbumSort.Length, AlbumSort.fromLabel("Length"))
        assertNull(AlbumSort.fromLabel("nope"))
    }

    @Test
    fun bylineAndCover() {
        assertEquals("Derango · 2003", AlbumLogic.byline(album(tracks = emptyList())))
        assertEquals("", AlbumLogic.byline(album(artist = null, year = null, tracks = emptyList())))
        assertEquals("/covers/s2", AlbumLogic.cover(three, mapOf("s1" to null, "s2" to "/covers/s2")))
        assertEquals("/albums/alb/cover?v=1", AlbumLogic.cover(three.copy(coverUrl = "/albums/alb/cover?v=1"), mapOf("s2" to "/covers/s2")))
        assertNull(AlbumLogic.cover(three, emptyMap()))
    }

    @Test
    fun songsOfAnAlbumComeInAlbumOrderAndOnlyFromTheLibrary() {
        val byId = listOf(song("s2"), song("s1")).associateBy { it.id }
        assertEquals(listOf("s1", "s2"), AlbumLogic.songs(three, byId).map { it.id })
        assertEquals(listOf("s2"), AlbumLogic.songs(three, byId - "s1").map { it.id })
    }

    @Test
    fun localAlbumsAreReadOffTheSongsAlone() {
        val songs = listOf(
            song("a", album = "Homework", artist = "Daft Punk", year = 1997),
            song("b", album = null),
            song("c", album = "homework ", artist = "Daft Punk", year = 1997),
            song("d", album = "Mixed", artist = "One", year = 2001),
            song("e", album = "Mixed", artist = "Two", year = 2002),
            song("f", album = "  ").copy(albums = listOf("Fallback")),
        )
        val albums = AlbumLogic.local(songs)
        assertEquals(listOf("Homework", "Mixed", "Fallback"), albums.map { it.title })
        assertTrue(albums.all { it.isLocal })
        val homework = albums[0]
        assertEquals("Daft Punk", homework.artist)
        assertEquals(1997, homework.year)
        assertEquals(listOf("a", "c"), homework.tracks.map { it.songId })
        assertEquals(listOf(1, 2), homework.tracks.map { it.no })
        assertEquals(100.0, homework.tracks[0].durationS)
        assertNull(albums[1].artist)
        assertNull(albums[1].year)
        assertTrue(AlbumLogic.local(listOf(song("x"))).isEmpty())
        assertEquals(albums.map { it.id }, AlbumLogic.local(songs).map { it.id })
    }

    private val tracks = listOf(
        AlbumTrack(1, "on phone", 100.0, "phone"),
        AlbumTrack(2, "on server", 100.0, "server"),
        AlbumTrack(3, "nowhere", 200.0, "none"),
        AlbumTrack(4, "unlinked", 100.0),
    )
    private val library = listOf(song("phone"), song("server"), song("none", onServer = false)).associateBy { it.id }

    @Test
    fun planCountsWhatToFetchAndCopy() {
        val plan = AlbumDownloadPlan.make(tracks, library, setOf("phone"), AlbumQuota(bytes = 0, fetchesLeft = 20, bytesLeft = 1_000_000), 10.0)
        assertEquals(4, plan.total)
        assertEquals(3, plan.linked)
        assertEquals(1, plan.unlinked)
        assertEquals(1, plan.onPhone)
        assertEquals(1, plan.toCopy)
        assertEquals(1, plan.toFetch)
        assertEquals(listOf("server", "none"), plan.queue)
        assertEquals(3000L, plan.estimatedBytes)
        assertEquals(2000L, plan.fetchBytes)
        assertEquals(20, plan.fetchesLeft)
        assertTrue(plan.runnable)
        assertEquals("3 of 4 tracks are linked to songs", plan.linkedLine)
        assertEquals("20 server fetches left this hour", plan.quotaLine)
        assertEquals("3 tracks, 1 on the phone, 1 to fetch, 1 to copy, about 3 KB", plan.costLine)
        assertNull(plan.waitLine)
    }

    @Test
    fun planLeavesOutWhatIsAlreadyInTheDownloadQueue() {
        val plan = AlbumDownloadPlan.make(tracks, library, setOf("phone"), null, 10.0, busy = setOf("server"))
        assertEquals(listOf("none"), plan.queue)
        assertEquals(1, plan.queued)
        assertEquals(0, plan.toCopy)
        assertTrue(plan.costLine.contains("1 already downloading"))
        assertNull(plan.quotaLine)
    }

    @Test
    fun planWaitsForTheHourlyLimit() {
        val many = (1..5).map { AlbumTrack(it, "t$it", 100.0, "n$it") }
        val songs = (1..5).map { song("n$it", onServer = false) }.associateBy { it.id }
        val plan = AlbumDownloadPlan.make(many, songs, emptySet(), AlbumQuota(fetchesLeft = 2), 10.0)
        assertEquals(2, plan.fetchesLeft)
        assertEquals(3, plan.waitingForQuota)
        assertEquals("3 tracks wait for the hourly limit and continue on their own.", plan.waitLine)
        assertEquals("2 server fetches left this hour", plan.quotaLine)
        assertTrue(plan.runnable)
    }

    @Test
    fun planIsBlockedWhenStorageIsFullOrTooSmall() {
        fun plan(quota: AlbumQuota?, phone: Set<String> = setOf("phone")) = AlbumDownloadPlan.make(tracks, library, phone, quota, 10.0)
        val full = plan(AlbumQuota(bytesLeft = 0))
        assertEquals("Your storage is full. Delete some songs to free space.", full.blocked)
        assertFalse(full.runnable)
        assertNotNull(plan(AlbumQuota(bytesLeft = 1000)).blocked)
        assertNull(plan(AlbumQuota()).blocked)
        val copyOnly = AlbumDownloadPlan.make(tracks.take(2), library, setOf("phone"), AlbumQuota(bytesLeft = 0), 10.0)
        assertNull(copyOnly.blocked)
        assertTrue(copyOnly.runnable)
    }

    @Test
    fun planWithNothingToDoIsNotRunnable() {
        val plan = AlbumDownloadPlan.make(tracks, library, setOf("phone", "server", "none"), null, 10.0)
        assertEquals(0, plan.pending)
        assertFalse(plan.runnable)
    }

    @Test
    fun bytesPerSecondUsesUsageOrFallback() {
        val songs = listOf(song("a", 100.0), song("b", 100.0), song("c", 500.0, onServer = false))
        assertEquals(10.0, AlbumDownloadPlan.bytesPerSecond(songs, AlbumQuota(bytes = 2000)), 0.0)
        assertEquals(AlbumDownloadPlan.FALLBACK_BYTES_PER_SECOND, AlbumDownloadPlan.bytesPerSecond(songs, null), 0.0)
        assertEquals(AlbumDownloadPlan.FALLBACK_BYTES_PER_SECOND, AlbumDownloadPlan.bytesPerSecond(emptyList(), AlbumQuota(bytes = 2000)), 0.0)
    }
}
