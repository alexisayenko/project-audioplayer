package com.alexisayenko.audioplayer.android.data

import com.alexisayenko.audioplayer.android.auth.Account
import com.alexisayenko.audioplayer.android.data.api.ApiClient
import com.alexisayenko.audioplayer.android.data.api.ApiError
import com.alexisayenko.audioplayer.android.data.api.ApiJson
import com.alexisayenko.audioplayer.android.logic.AlbumQuota
import com.alexisayenko.audioplayer.android.logic.AlbumDownloadPlan
import com.alexisayenko.audioplayer.android.model.Album
import java.io.File
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString

/** How the server's album list stands (the flags of the iOS `AlbumStore`). */
data class AlbumsStatus(
    /** A list is in hand: read from the server in this run, or the copy kept from an earlier one. */
    val loaded: Boolean = false,
    val loading: Boolean = false,
    /** Why the last read failed, in words for the person; null when it worked. */
    val failure: String? = null,
)

/**
 * The signed-in user's albums (`GET /albums`, API-250) as the screens see them: the iOS `AlbumStore` plus the start of
 * "Download album". Signed out [albums] is empty and nothing reads the server (AND-002); the screens then show the
 * albums derived from the songs on the phone (`AlbumLogic.local`).
 */
interface Albums {
    val albums: StateFlow<List<Album>>
    val status: StateFlow<AlbumsStatus>

    /** Reads the list from the server; no-op when signed out. A failure keeps the last list and sets `status.failure`. */
    suspend fun refresh()

    /** `GET /me/usage` for the download plan; null signed out or when the call fails. */
    suspend fun usage(): AlbumQuota?

    /** Hands the plan's songs to the download queue in album order (the per-song path, AND-050 to AND-055); returns how many. */
    fun download(plan: AlbumDownloadPlan): Int
}

/** The copy of the last list, kept for the account that read it so the Albums list opens offline (iOS `CollectionCache`). */
@Serializable
private data class AlbumCache(val account: String = "", val albums: List<Album> = emptyList())

/**
 * @param cache the file of the last list (`filesDir/albums.json`)
 * @param scope a scope that lives as long as the app
 */
class AlbumRepository(
    private val api: ApiClient,
    private val account: Account,
    private val library: Library,
    private val cache: File,
    scope: CoroutineScope,
    private val io: CoroutineDispatcher = Dispatchers.IO,
) : Albums {
    private val albumsState = MutableStateFlow<List<Album>>(emptyList())
    private val statusState = MutableStateFlow(AlbumsStatus())

    override val albums: StateFlow<List<Album>> get() = albumsState
    override val status: StateFlow<AlbumsStatus> get() = statusState

    init {
        adopt(account.session.value?.email)
        scope.launch {
            account.session.map { it?.email }.distinctUntilChanged().collect { email -> withContext(io) { adopt(email) } }
        }
    }

    private fun key(email: String?): String = email.orEmpty()

    /** Shows the kept list of [email]'s account, or nothing when signed out or the copy is another account's. */
    private fun adopt(email: String?) {
        val kept = if (account.session.value == null) null else read()?.takeIf { it.account == key(email) }
        albumsState.value = kept?.albums ?: emptyList()
        statusState.value = AlbumsStatus(loaded = kept != null)
    }

    private fun read(): AlbumCache? = try {
        if (cache.isFile) ApiJson.decodeFromString<AlbumCache>(cache.readText()) else null
    } catch (_: Exception) {
        null
    }

    private fun write(list: List<Album>, email: String?) {
        try {
            val temp = File(cache.path + ".tmp")
            temp.writeText(ApiJson.encodeToString(AlbumCache(key(email), list)))
            if (!temp.renameTo(cache)) {
                cache.delete()
                temp.renameTo(cache)
            }
        } catch (_: Exception) {
            // The list is still shown; only the offline copy is missing.
        }
    }

    override suspend fun refresh() {
        val session = account.session.value ?: return
        if (statusState.value.loading) return
        statusState.update { it.copy(loading = true) }
        try {
            val list = api.albums()
            // A sign-out or another account while the call ran: the answer is not this person's list any more.
            if (account.session.value?.email != session.email) return
            albumsState.value = list
            statusState.value = AlbumsStatus(loaded = true)
            withContext(io) { write(list, session.email) }
        } catch (e: CancellationException) {
            statusState.update { it.copy(loading = false) }
            throw e
        } catch (e: ApiError) {
            statusState.update { it.copy(loading = false, failure = e.message ?: "Check the connection and try again.") }
        } finally {
            statusState.update { it.copy(loading = false) }
        }
    }

    override suspend fun usage(): AlbumQuota? {
        if (account.session.value == null) return null
        return try {
            api.usage().let { AlbumQuota(bytes = it.bytes, fetchesLeft = it.fetchesLeft, bytesLeft = it.bytesLeft) }
        } catch (e: CancellationException) {
            throw e
        } catch (_: ApiError) {
            null
        }
    }

    override fun download(plan: AlbumDownloadPlan): Int {
        if (account.session.value == null || !plan.runnable) return 0
        val byId = library.songs.value.associateBy { it.id }
        val phone = library.phoneIds.value
        val songs = plan.queue.mapNotNull(byId::get).filter { it.id !in phone }
        songs.forEach(library::download)
        return songs.size
    }
}
