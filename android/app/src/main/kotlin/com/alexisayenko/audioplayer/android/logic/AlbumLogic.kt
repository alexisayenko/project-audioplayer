package com.alexisayenko.audioplayer.android.logic

import com.alexisayenko.audioplayer.android.model.Album
import com.alexisayenko.audioplayer.android.model.AlbumTrack
import com.alexisayenko.audioplayer.android.model.Song

/** The orders of the Albums list (iOS `AlbumSort`). */
enum class AlbumSort(val label: String) {
    Added("Recently added"),
    Title("Title"),
    Artist("Artist"),
    Year("Year"),
    Tracks("Tracks"),
    Length("Length"),
    ;

    companion object {
        fun fromLabel(label: String): AlbumSort? = entries.firstOrNull { it.label == label }
    }
}

/**
 * Derived album facts: nothing here is stored on the server or the song. Ports `AlbumLogic` and `AlbumCover` of
 * `ios/Sources/AlbumModels.swift` and `AlbumsView.swift`; [local] is Android's own (the Albums list of a signed-out phone).
 */
object AlbumLogic {
    private fun count(n: Int, one: String, many: String): String = "$n ${if (n == 1) one else many}"

    /** Tracks linked to a song that is still in the library. */
    fun linkedCount(album: Album, libraryIds: Set<String>): Int = album.tracks.count { it.songId != null && it.songId in libraryIds }

    /** "In library N of M"; "N tracks" until the library is [ready]. */
    fun statusText(album: Album, libraryIds: Set<String>, ready: Boolean = true): String {
        val total = album.tracks.size
        if (total == 0) return "No tracks"
        if (!ready) return count(total, "track", "tracks")
        return "In library ${linkedCount(album, libraryIds)} of $total"
    }

    fun isComplete(album: Album, libraryIds: Set<String>, ready: Boolean = true): Boolean =
        ready && album.tracks.isNotEmpty() && linkedCount(album, libraryIds) == album.tracks.size

    /** Linked tracks whose audio is on the phone. */
    fun phoneCount(album: Album, phoneIds: Set<String>): Int = album.tracks.count { it.songId != null && it.songId in phoneIds }

    fun phoneText(album: Album, phoneIds: Set<String>): String = "On phone ${phoneCount(album, phoneIds)} of ${album.tracks.size}"

    /** The line under a card's title: "9/12 · 3 on phone". */
    fun cardLine(album: Album, libraryIds: Set<String>, phoneIds: Set<String>, ready: Boolean = true): String {
        val total = album.tracks.size
        if (total == 0) return "No tracks"
        if (!ready) return count(total, "track", "tracks")
        return "${linkedCount(album, libraryIds)}/$total · ${phoneCount(album, phoneIds)} on phone"
    }

    /** Everything linked is on the phone (the "On phone" filter). */
    fun allLinkedOnPhone(album: Album, libraryIds: Set<String>, phoneIds: Set<String>): Boolean {
        val linked = album.tracks.mapNotNull { it.songId }.filter { it in libraryIds }
        return linked.isNotEmpty() && linked.all { it in phoneIds }
    }

    private fun seconds(tracks: List<AlbumTrack>): List<Double> = tracks.mapNotNull { it.durationS }.filter { it.isFinite() && it >= 0 }

    /** The album's total length; "~" when some tracks have no length; null when none has. */
    fun lengthText(tracks: List<AlbumTrack>): String? {
        val known = seconds(tracks)
        val sum = known.sum()
        if (sum <= 0) return null
        return (if (known.size < tracks.size) "~" else "") + formatTotalLength(sum)
    }

    /** "12 tracks, 1 h 04 min". */
    fun summary(album: Album): String {
        val tracks = count(album.tracks.size, "track", "tracks")
        return lengthText(album.tracks)?.let { "$tracks, $it" } ?: tracks
    }

    /** "Artist · year"; either part is left out when missing. */
    fun byline(album: Album): String =
        listOf(album.artist.orEmpty(), album.year?.toString().orEmpty()).filter { it.isNotEmpty() }.joinToString(SongDisplay.DOT)

    private fun fold(text: String): String = foldText(text).trimSpaces()

    /** Search over title, artist, genres and track titles. */
    fun matches(album: Album, query: String): Boolean {
        val q = fold(query)
        if (q.isEmpty()) return true
        val hay = listOf(album.title, album.artist.orEmpty()) + album.genres.orEmpty() + album.tracks.map { it.title }
        return hay.any { q in fold(it) }
    }

    fun sorted(albums: List<Album>, by: AlbumSort, reversed: Boolean): List<Album> {
        val out = albums.sortedWith(order(by))
        return if (reversed) out.reversed() else out
    }

    private fun total(album: Album): Double? = seconds(album.tracks).sum().takeIf { it > 0 }

    /** Larger first, an album without the value last. */
    private fun <T : Comparable<T>> missingLast(value: (Album) -> T?): Comparator<Album> = Comparator { a, b ->
        val x = value(a)
        val y = value(b)
        when {
            x != null && y != null -> y.compareTo(x)
            x != null -> -1
            y != null -> 1
            else -> 0
        }
    }

    private fun order(sort: AlbumSort): Comparator<Album> = when (sort) {
        AlbumSort.Added -> compareByDescending { it.createdAt.orEmpty() }
        AlbumSort.Title -> compareBy { fold(it.title) }
        AlbumSort.Artist -> compareBy<Album> { fold(it.artist.orEmpty()) }.thenBy { fold(it.title) }
        AlbumSort.Year -> missingLast { it.year }
        AlbumSort.Tracks -> compareByDescending { it.tracks.size }
        AlbumSort.Length -> missingLast(::total)
    }

    /** The album's own cover, else the cover of its first linked song that has one. */
    fun cover(album: Album, thumbnails: Map<String, String?>): String? {
        album.coverUrl?.takeIf { it.isNotEmpty() }?.let { return it }
        return album.tracks.firstNotNullOfOrNull { track -> track.songId?.let { thumbnails[it] }?.takeIf { it.isNotEmpty() } }
    }

    /** The name a song files under: its `album`, else the first of its `albums`. */
    private fun albumName(song: Song): String? =
        (song.album?.trimSpaces()?.takeIf { it.isNotEmpty() } ?: song.albums?.firstOrNull { it.trimSpaces().isNotEmpty() }?.trimSpaces())

    /**
     * The albums that can be read off [songs] alone, for a phone that is signed out and may not ask the server
     * (AND-002): songs that name the same album (case and accents ignored) form one, in the order of [songs]; a song
     * without an album name is in none. Artist and year are set only when every song of the album agrees.
     */
    fun local(songs: List<Song>): List<Album> {
        val groups = LinkedHashMap<String, MutableList<Song>>()
        val names = HashMap<String, String>()
        for (song in songs) {
            val name = albumName(song) ?: continue
            val key = fold(name)
            names.putIfAbsent(key, name)
            groups.getOrPut(key) { ArrayList() } += song
        }
        return groups.map { (key, members) ->
            val artists = members.map { it.libraryArtist }.distinctBy(::fold)
            val years = members.map { it.libraryYear }.distinct()
            Album(
                id = Album.LOCAL_PREFIX + key,
                title = names.getValue(key),
                artist = artists.singleOrNull()?.takeIf { it.isNotEmpty() },
                year = years.singleOrNull(),
                tracks = members.mapIndexed { i, song -> AlbumTrack(no = i + 1, title = song.title, durationS = song.duration, songId = song.id) },
            )
        }
    }

    /** The linked tracks' songs in album order, each once. */
    fun songs(album: Album, byId: Map<String, Song>): List<Song> = album.tracks.mapNotNull { it.songId?.let(byId::get) }.distinctBy { it.id }
}

/**
 * What "Download album" will do, worked out before the first transfer (iOS `AlbumDownloadPlan`, IOS-100). The run itself
 * is the normal per-song download queue; [queue] is what is handed to it, in album order.
 */
data class AlbumDownloadPlan(
    val total: Int = 0,
    val linked: Int = 0,
    val onPhone: Int = 0,
    /** Linked tracks that are already in the download queue. */
    val queued: Int = 0,
    val toCopy: Int = 0,
    val toFetch: Int = 0,
    val estimatedBytes: Long = 0,
    val fetchBytes: Long = 0,
    val fetchesLeft: Int? = null,
    val blocked: String? = null,
    val queue: List<String> = emptyList(),
) {
    val unlinked: Int get() = total - linked
    val pending: Int get() = toCopy + toFetch
    val runnable: Boolean get() = pending > 0 && blocked == null

    /** Tracks that must wait for the hourly limit to reset. */
    val waitingForQuota: Int get() = fetchesLeft?.let { maxOf(0, toFetch - it) } ?: 0

    /** "12 tracks, 3 on the phone, 9 to fetch, about 85 MB". */
    val costLine: String
        get() = buildList {
            add("$linked ${if (linked == 1) "track" else "tracks"}")
            add("$onPhone on the phone")
            if (queued > 0) add("$queued already downloading")
            if (toFetch > 0) add("$toFetch to fetch")
            if (toCopy > 0) add("$toCopy to copy")
            if (estimatedBytes > 0) add("about ${formatBytes(estimatedBytes)}")
        }.joinToString(", ")

    val linkedLine: String? get() = if (unlinked > 0) "$linked of $total tracks are linked to songs" else null

    val quotaLine: String? get() = fetchesLeft?.let { "$it server ${if (it == 1) "fetch" else "fetches"} left this hour" }

    val waitLine: String?
        get() {
            val wait = waitingForQuota
            return if (wait > 0) "$wait ${if (wait == 1) "track waits" else "tracks wait"} for the hourly limit and continue on their own." else null
        }

    companion object {
        const val FALLBACK_BYTES_PER_SECOND = 16_000.0

        /** Average audio bytes per second over the songs that have audio, from the account's usage. */
        fun bytesPerSecond(songs: Collection<Song>, usage: AlbumQuota?): Double {
            val seconds = songs.filter { it.onServer != false }.mapNotNull { it.duration }.filter { it > 0 }.sum()
            if (usage == null || usage.bytes <= 0 || seconds <= 0) return FALLBACK_BYTES_PER_SECOND
            return usage.bytes / seconds
        }

        /**
         * @param songs the library by id
         * @param busy ids already waiting or running in the download queue; they are not queued again
         */
        fun make(
            tracks: List<AlbumTrack>,
            songs: Map<String, Song>,
            phoneIds: Set<String>,
            usage: AlbumQuota?,
            bytesPerSecond: Double,
            busy: Set<String> = emptySet(),
        ): AlbumDownloadPlan {
            var linked = 0
            var onPhone = 0
            var queued = 0
            var toCopy = 0
            var toFetch = 0
            var estimated = 0L
            var fetchBytes = 0L
            val queue = ArrayList<String>()
            for (track in tracks) {
                val id = track.songId ?: continue
                val song = songs[id] ?: continue
                linked += 1
                if (id in phoneIds) { onPhone += 1; continue }
                if (id in queue) continue
                if (id in busy) { queued += 1; continue }
                val bytes = (maxOf(0.0, track.durationS ?: song.duration ?: 0.0) * bytesPerSecond).toLong()
                estimated += bytes
                queue += id
                if (song.onServer == false) {
                    toFetch += 1
                    fetchBytes += bytes
                } else {
                    toCopy += 1
                }
            }
            val plan = AlbumDownloadPlan(
                total = tracks.size, linked = linked, onPhone = onPhone, queued = queued, toCopy = toCopy, toFetch = toFetch,
                estimatedBytes = estimated, fetchBytes = fetchBytes, fetchesLeft = usage?.fetchesLeft, queue = queue,
            )
            return plan.copy(blocked = blockReason(plan, usage))
        }

        private fun blockReason(plan: AlbumDownloadPlan, usage: AlbumQuota?): String? {
            val left = usage?.bytesLeft ?: return null
            if (plan.toFetch == 0) return null
            if (left == 0L) return "Your storage is full. Delete some songs to free space."
            if (plan.fetchBytes > left) {
                return "Not enough storage on the server: about ${formatBytes(plan.fetchBytes)} needed, ${formatBytes(left)} left."
            }
            return null
        }
    }
}

/**
 * What the account may still use, from `GET /me/usage` (API-046): [bytes] of audio stored, the server fetches left
 * this hour and the storage left. A null limit means none (the owner).
 */
data class AlbumQuota(val bytes: Long = 0, val fetchesLeft: Int? = null, val bytesLeft: Long? = null)
