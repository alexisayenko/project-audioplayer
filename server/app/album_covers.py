"""Album covers (task-0120, API-260..API-263, DATA-206), mirroring the song covers of task-0054: one JPEG per album at `users/<uid>/covers/albums/<albumId>.jpg`, re-encoded by `coverimg.normalize` (5 MB, JPEG/PNG/WebP, at most 1024 px), fetched only through the SSRF-checked `coverimg.fetch` / `discogs_cover.fetch`. Sources: Discogs release images (DISCOGS_TOKEN), the Wikipedia page image of `links.wikipedia`, the YouTube thumbnail of `links.youtube`."""

from __future__ import annotations

import logging
import urllib.parse
from typing import Any

from fastapi import HTTPException

from . import albums, coverimg, deps, discogs_cover, discogs_lookup, library, urlclean, wiki_lookup
from .jsonio import write_bytes_atomic

log = logging.getLogger(__name__)

SOURCES = ("discogs", "wikipedia", "youtube", "url")
STORED_SOURCES = (*SOURCES, "upload")
HTTPS = "https://"
MAX_DISCOGS_IMAGES = 4
MAX_WIKIPEDIA_IMAGES = 2


def path_of(uid: str, album_id: str):
    return deps.covers_dir(uid) / "albums" / f"{album_id}.jpg"


def _own(album: dict[str, Any]) -> dict[str, Any]:
    cover = album.get("cover") if isinstance(album.get("cover"), dict) else {}
    source = cover.get("source")
    return {
        "source": source if source in STORED_SOURCES else None,
        "url": cover.get("url") if isinstance(cover.get("url"), str) else None,
        "v": cover.get("v") if isinstance(cover.get("v"), str) else None,
    }


def present(uid: str, album: dict[str, Any], songs: list[dict[str, Any]] | None = None) -> dict[str, Any]:
    """The album with `cover {source, url}` (its own cover), `coverUrl` and `coverFrom`: the album's own cover, else the cover of the first linked song that has one (`/covers/<songId>`), else null."""
    own = _own(album)
    has_file = own["source"] is not None and path_of(uid, album["id"]).is_file()
    cover = {"source": own["source"] if has_file else None, "url": own["url"] if has_file else None}
    if has_file:
        return {**album, "cover": cover, "coverUrl": f"/albums/{album['id']}/cover?v={own['v'] or ''}", "coverFrom": "album"}
    song = _first_song_with_cover(album, songs)
    if song:
        version = song.get("cover_v")
        return {**album, "cover": cover, "coverUrl": f"/covers/{song['id']}" + (f"?v={version}" if version else ""), "coverFrom": "song"}
    return {**album, "cover": cover, "coverUrl": None, "coverFrom": None}


def _first_song_with_cover(album: dict[str, Any], songs: list[dict[str, Any]] | None) -> dict[str, Any] | None:
    by_id = {s.get("id"): s for s in songs or []}
    for track in album.get("tracks") or []:
        song = by_id.get(track.get("songId")) if isinstance(track, dict) else None
        if song and song.get("cover"):
            return song
    return None


# --- candidates ----------------------------------------------------------------------------------

def _discogs_images(kind: str, ident: int) -> list[dict[str, Any]]:
    doc = discogs_cover._api(f"{kind}s/{ident}")
    if doc is None:
        return []
    items = [i for i in doc.get("images") or [] if isinstance(i, dict)]
    items.sort(key=lambda i: i.get("type") != "primary")
    out = []
    for item in items:
        url = next((item[k] for k in ("uri", "resource_url") if isinstance(item.get(k), str) and item[k].startswith(HTTPS)
                    and discogs_cover.is_discogs_host(urllib.parse.urlsplit(item[k]).hostname)), None)
        if url:
            thumb = item.get("uri150") if isinstance(item.get("uri150"), str) and item["uri150"].startswith(HTTPS) else url
            out.append({"source": "discogs", "url": url, "thumb": thumb, "width": _int(item.get("width")), "height": _int(item.get("height")), "label": "Discogs"})
    main = doc.get("main_release")
    if not out and kind == "master" and isinstance(main, int) and not isinstance(main, bool):
        return _discogs_images("release", main)
    return out[:MAX_DISCOGS_IMAGES]


def _int(value: Any) -> int | None:
    return value if isinstance(value, int) and not isinstance(value, bool) and value > 0 else None


def _video_id(album: dict[str, Any], link: str | None) -> str | None:
    if link:
        vid = urlclean.parse_video_id(link)
        if vid:
            return vid
    for track in album.get("tracks") or []:
        sid = track.get("songId") if isinstance(track, dict) else None
        if isinstance(sid, str) and urlclean.VIDEO_ID_RE.fullmatch(sid):
            return sid
    return None


def discogs_candidates(album: dict[str, Any], link: str | None) -> list[dict[str, Any]]:
    page = discogs_cover.parse_page(link or "")
    found: list[dict[str, Any]] = []
    if page and discogs_lookup._token():
        try:
            found = _discogs_images(*page)
        except Exception as exc:
            log.warning("album cover: discogs images failed: %s", type(exc).__name__)
    thumb = album.get("discogsThumb")
    if not found and isinstance(thumb, str) and thumb.startswith(HTTPS):
        found = [{"source": "discogs", "url": thumb, "thumb": thumb, "width": None, "height": None, "label": "Discogs search thumbnail"}]
    return found


def wikipedia_candidates(link: str | None) -> list[dict[str, Any]]:
    if not link:
        return []
    try:
        return [
            {"source": "wikipedia", "url": c["url"], "thumb": c.get("thumb") or c["url"], "width": c.get("width"), "height": c.get("height"), "label": "Wikipedia"}
            for c in wiki_lookup.cover_candidates([link])[:MAX_WIKIPEDIA_IMAGES]
        ]
    except Exception as exc:
        log.warning("album cover: wikipedia failed: %s", type(exc).__name__)
        return []


def youtube_candidates(album: dict[str, Any], link: str | None) -> list[dict[str, Any]]:
    vid = _video_id(album, link)
    if not vid:
        return []
    url = f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg"
    return [{"source": "youtube", "url": url, "thumb": url, "width": 480, "height": 360, "label": "YouTube thumbnail"}]


def candidates(album: dict[str, Any]) -> list[dict[str, Any]]:
    """What is available now, in priority order (Discogs, Wikipedia, YouTube); nothing is written."""
    links = albums.full_links(album)
    return [*discogs_candidates(album, links["discogs"]), *wikipedia_candidates(links["wikipedia"]), *youtube_candidates(album, links["youtube"])]


# --- storing -------------------------------------------------------------------------------------

def fetch_jpeg(url: str) -> bytes:
    return coverimg.normalize(discogs_cover.fetch(url))


def store(uid: str, album_id: str, jpeg: bytes, source: str, url: str | None) -> dict[str, Any] | None:
    with deps.tx(uid, f"album cover {album_id}"):
        items = albums.load(deps.albums_path(uid))
        album = next((a for a in items if a["id"] == album_id), None)
        if album is None:
            return None
        dest = path_of(uid, album_id)
        dest.parent.mkdir(parents=True, exist_ok=True)
        write_bytes_atomic(dest, jpeg)
        album["cover"] = {"source": source, "url": url, "v": coverimg.version_of(jpeg)}
        albums.save(deps.albums_path(uid), items)
        return album


def clear(uid: str, album_id: str) -> dict[str, Any] | None:
    with deps.tx(uid, f"album cover off {album_id}"):
        items = albums.load(deps.albums_path(uid))
        album = next((a for a in items if a["id"] == album_id), None)
        if album is None:
            return None
        path_of(uid, album_id).unlink(missing_ok=True)
        album["cover"] = {"source": None, "url": None, "v": None}
        albums.save(deps.albums_path(uid), items)
        return album


def remove_file(uid: str, album_id: str) -> None:
    path_of(uid, album_id).unlink(missing_ok=True)


def auto(uid: str, album: dict[str, Any]) -> dict[str, Any]:
    """The first cover that downloads, by priority Discogs, Wikipedia, YouTube; every failure is swallowed (a new album never fails for its cover). Returns the album as stored afterwards."""
    try:
        for candidate in candidates(album):
            try:
                jpeg = fetch_jpeg(candidate["url"])
            except Exception as exc:
                log.warning("album cover: %s image failed: %s", candidate["source"], type(exc).__name__)
                continue
            stored = store(uid, album["id"], jpeg, candidate["source"], candidate["url"])
            return stored or album
    except Exception as exc:
        log.warning("album cover: automatic cover failed: %s", type(exc).__name__)
    return album


def apply_to_new_songs(uid: str, album_id: str, song_ids: Any) -> None:
    """The album cover onto the songs a create request just made (`coverToSongs`); every failure, an album without a cover included, is swallowed (a new album never fails for its cover)."""
    try:
        only = {s for s in song_ids if isinstance(s, str)}
        if only:
            apply_to_songs(uid, album_id, only=only)
    except Exception as exc:
        log.warning("album cover to new songs: %s", type(exc).__name__)


def _file_is(path, jpeg: bytes) -> bool:
    try:
        return path.is_file() and path.read_bytes() == jpeg
    except OSError:
        return False


def apply_to_songs(uid: str, album_id: str, overwrite: bool = False, only: set[str] | None = None) -> dict[str, Any] | None:
    """Copy the album's own cover to every linked song that exists in the library (task-0120, API-305), in one library write; `only` limits it to those song ids. A song whose cover the user chose (`custom`, or the pinned placeholder `default`) is kept unless `overwrite`; an automatic or missing cover is replaced; a song counts as already having this art only when its record says so AND the stored image file really is the album image (a record that says so over a different file is rewritten and counted as applied). Returns `{linked, applied, unchanged, skipped, failed}`, None for an unknown album; raises `no_cover` when the album has no cover of its own."""
    with deps.tx(uid, f"album cover to songs {album_id}"):
        album = next((a for a in albums.load(deps.albums_path(uid)) if a["id"] == album_id), None)
        if album is None:
            return None
        own = _own(album)
        src = path_of(uid, album_id)
        if own["source"] is None or not src.is_file():
            raise HTTPException(status_code=409, detail="no_cover")
        jpeg = src.read_bytes()
        version = coverimg.version_of(jpeg)
        songs = library.load(deps.library_path(uid))
        by_id = {s.get("id"): s for s in songs}
        ids = list(dict.fromkeys(t["songId"] for t in album.get("tracks") or [] if isinstance(t, dict) and t.get("songId") in by_id and (only is None or t.get("songId") in only)))
        result = {"linked": len(ids), "applied": 0, "unchanged": 0, "skipped": 0, "failed": 0}
        for sid in ids:
            result[_apply_to_song(uid, by_id[sid], sid, jpeg, version, overwrite)] += 1
        if result["applied"]:
            deps.save_songs(uid, songs)
        return result


def _apply_to_song(uid: str, song: dict[str, Any], sid: str, jpeg: bytes, version: Any, overwrite: bool) -> str:
    """Give one song the album image; the result counter it belongs to."""
    chosen = song.get("cover_source") in ("custom", "default")
    this_art = bool(song.get("cover")) and song.get("cover_source") == "custom" and song.get("cover_v") == version
    if this_art and _file_is(deps.covers_dir(uid) / f"{sid}.jpg", jpeg):
        return "unchanged"
    if chosen and not overwrite and not this_art:
        return "skipped"
    try:
        dest = deps.covers_dir(uid) / f"{sid}.jpg"
        dest.parent.mkdir(parents=True, exist_ok=True)
        write_bytes_atomic(dest, jpeg)
    except OSError as exc:
        log.warning("album cover to songs: %s", type(exc).__name__)
        return "failed"
    song.update(cover=f"covers/{sid}.jpg", cover_v=version, cover_off=None, cover_source="custom", updated_at=library.now_utc())
    return "applied"


def present_one(uid: str, album: dict[str, Any]) -> dict[str, Any]:
    return present(uid, album, library.load(deps.library_path(uid)) if any(isinstance(t, dict) and t.get("songId") for t in album.get("tracks") or []) else [])
