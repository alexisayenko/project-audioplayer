package com.alexisayenko.audioplayer.android.data

import com.alexisayenko.audioplayer.android.FakeAccount
import com.alexisayenko.audioplayer.android.apiFor
import com.alexisayenko.audioplayer.android.auth.Session
import com.alexisayenko.audioplayer.android.jsonResponse
import com.alexisayenko.audioplayer.android.logic.AlbumDownloadPlan
import com.alexisayenko.audioplayer.android.model.Song
import com.alexisayenko.audioplayer.android.preview.FakeLibrary
import com.alexisayenko.audioplayer.android.tempDir
import java.io.File
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.runBlocking
import mockwebserver3.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/** The album list of `GET /albums`, its offline copy and the start of "Download album" (the rules of the iOS `AlbumStore`). */
class AlbumRepositoryTest {
    private lateinit var dir: File
    private lateinit var server: MockWebServer
    private lateinit var scope: CoroutineScope
    private val account = FakeAccount()
    private val songs = listOf(Song("s1", "One", onServer = true), Song("s2", "Two", onServer = true), Song("s3", "Three", onServer = false))
    private val library = FakeLibrary(songs = songs, phone = setOf("s1"), transfers = emptyMap())

    private val body = """
        [
          {"id":"alb_a1b2c3d4","title":"Tumult","artist":"Derango","year":2003,"genres":["Psytrance"],"coverUrl":"/albums/alb_a1b2c3d4/cover?v=9",
           "trackCount":2,"labels":[],"tracks":[{"no":1,"title":"One","durationS":301,"songId":"s1"},{"no":2,"title":"Two","durationS":null,"songId":null}],
           "created_at":"2026-11-01T10:00:00Z"},
          {"id":"alb_bare"},
          {"title":"no id"},
          {"id":"alb_odd","tracks":"none"}
        ]
    """.trimIndent()

    @Before
    fun setUp() {
        dir = tempDir("albums")
        server = MockWebServer()
        server.start()
        scope = CoroutineScope(Dispatchers.Unconfined + SupervisorJob())
    }

    @After
    fun tearDown() {
        scope.cancel()
        server.close()
        dir.deleteRecursively()
    }

    private fun repository() = AlbumRepository(apiFor(server), account, library, File(dir, "albums.json"), scope, io = Dispatchers.Unconfined)

    @Test
    fun readsTheListAndLeavesOutWhatCannotBeRead() = runBlocking {
        server.enqueue(jsonResponse(200, body))
        val repo = repository()
        assertFalse(repo.status.value.loaded)
        repo.refresh()
        assertEquals("/albums", server.takeRequest().url.encodedPath)
        val albums = repo.albums.value
        assertEquals(listOf("alb_a1b2c3d4", "alb_bare"), albums.map { it.id })
        assertEquals(listOf("s1", null), albums[0].tracks.map { it.songId })
        assertEquals(301.0, albums[0].tracks[0].durationS)
        assertNull(albums[0].tracks[1].durationS)
        assertEquals("/albums/alb_a1b2c3d4/cover?v=9", albums[0].coverUrl)
        assertEquals("2026-11-01T10:00:00Z", albums[0].createdAt)
        assertTrue(albums[1].tracks.isEmpty())
        assertEquals(AlbumsStatus(loaded = true), repo.status.value)
    }

    @Test
    fun aFailedReadKeepsTheLastListAndTheCopyOpensOffline() = runBlocking {
        server.enqueue(jsonResponse(200, body))
        repository().refresh()
        val again = repository()
        assertEquals(2, again.albums.value.size)
        assertTrue(again.status.value.loaded)
        server.enqueue(jsonResponse(500, """{"detail":"boom"}"""))
        again.refresh()
        assertEquals(2, again.albums.value.size)
        assertTrue(again.status.value.loaded)
        assertNotNull(again.status.value.failure)
        assertFalse(again.status.value.loading)
        server.enqueue(jsonResponse(200, "[]"))
        again.refresh()
        assertTrue(again.albums.value.isEmpty())
        assertNull(again.status.value.failure)
    }

    @Test
    fun aFirstReadThatFailsLeavesNothingLoaded() = runBlocking {
        server.enqueue(jsonResponse(503, """{"detail":"down"}"""))
        val repo = repository()
        repo.refresh()
        assertFalse(repo.status.value.loaded)
        assertNotNull(repo.status.value.failure)
        assertTrue(repo.albums.value.isEmpty())
    }

    @Test
    fun signedOutNothingIsReadAndTheListIsEmpty() = runBlocking {
        server.enqueue(jsonResponse(200, body))
        val repo = repository()
        repo.refresh()
        account.signOut()
        assertTrue(repo.albums.value.isEmpty())
        assertFalse(repo.status.value.loaded)
        repo.refresh()
        assertNull(repo.usage())
        assertEquals(1, server.requestCount)
        assertEquals(0, repo.download(AlbumDownloadPlan(toCopy = 1, queue = listOf("s2"))))
    }

    @Test
    fun theCopyOfAnotherAccountIsNotShown() = runBlocking {
        server.enqueue(jsonResponse(200, body))
        repository().refresh()
        account.session.value = Session("other@b.c", Long.MAX_VALUE)
        val repo = repository()
        assertTrue(repo.albums.value.isEmpty())
        assertFalse(repo.status.value.loaded)
    }

    @Test
    fun usageBecomesTheQuotaOfThePlan() = runBlocking {
        server.enqueue(jsonResponse(200, """{"songs":3,"max_songs":500,"bytes":6000,"max_bytes":10000,"adds_last_hour":6,"max_adds":20}"""))
        val quota = repository().usage()!!
        assertEquals(6000L, quota.bytes)
        assertEquals(14, quota.fetchesLeft)
        assertEquals(4000L, quota.bytesLeft)
        server.enqueue(jsonResponse(500, "{}"))
        assertNull(repository().usage())
    }

    @Test
    fun downloadHandsThePlanToThePerSongQueueInOrder() {
        val repo = repository()
        val plan = AlbumDownloadPlan(toCopy = 1, toFetch = 1, queue = listOf("s3", "s1", "gone", "s2"))
        assertEquals(2, repo.download(plan))
        assertEquals(listOf("s3", "s2"), library.transfers.value.keys.toList())
        assertEquals(0, repo.download(AlbumDownloadPlan(toFetch = 1, queue = listOf("s3"), blocked = "Your storage is full.")))
        assertEquals(0, repo.download(AlbumDownloadPlan()))
    }
}
