package com.alexisayenko.audioplayer.android.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** One track of a stored album (API-250): a title and a length from the source, linked by hand to a library song. The iOS `AlbumTrack`. */
@Serializable
data class AlbumTrack(
    val no: Int = 0,
    val title: String = "",
    val durationS: Double? = null,
    val songId: String? = null,
    val disc: Int? = null,
)

/**
 * An album of the signed-in user (`GET /albums`), the iOS `Album`. Signed out, the same shape holds an album derived
 * from the songs on the phone (`AlbumLogic.local`); such an album has an id that starts with [LOCAL_PREFIX].
 */
@Serializable
data class Album(
    val id: String,
    val title: String = "",
    val artist: String? = null,
    val year: Int? = null,
    val genres: List<String>? = null,
    val type: String? = null,
    /** The server path of the cover (`/albums/<id>/cover`, or `/covers/<song id>`), or null. */
    val coverUrl: String? = null,
    val tracks: List<AlbumTrack> = emptyList(),
    @SerialName("created_at") val createdAt: String? = null,
) {
    val isLocal: Boolean get() = id.startsWith(LOCAL_PREFIX)

    companion object {
        const val LOCAL_PREFIX = "local:"
    }
}
