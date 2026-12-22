import AVFoundation
import XCTest
@testable import AudioPlayer

final class StreamingTests: XCTestCase {
    private func track(_ id: String, onServer: Bool? = true, localOnly: Bool? = nil) -> Track {
        Track(id: id, title: id, artist: "A", onServer: onServer, localOnly: localOnly)
    }

    private func gate(signedIn: Bool = true, expired: Bool = false, online: Bool = true, reachable: Bool? = true,
                      metered: Bool = false, useMobileData: Bool = false) -> StreamGate {
        StreamGate.evaluate(signedIn: signedIn, expired: expired, online: online, reachable: reachable,
                            metered: metered, useMobileData: useMobileData)
    }

    func testGate() {
        XCTAssertEqual(gate(), .open)
        XCTAssertEqual(gate(reachable: nil), .open)
        XCTAssertEqual(gate(signedIn: false), .signedOut)
        XCTAssertEqual(gate(expired: true), .expired)
        XCTAssertEqual(gate(online: false), .offline)
        XCTAssertEqual(gate(reachable: false), .offline)
        XCTAssertEqual(gate(metered: true), .mobileDataOff)
        XCTAssertEqual(gate(metered: true, useMobileData: true), .open)
    }

    func testPhoneSongsPlayThroughAnyGate() {
        for closed in [StreamGate.signedOut, .expired, .offline, .mobileDataOff] {
            XCTAssertTrue(Playability.canPlay(track("a"), onPhone: true, gate: closed))
            XCTAssertFalse(Playability.canPlay(track("a"), onPhone: false, gate: closed))
        }
    }

    func testOnlyServerAudioStreams() {
        XCTAssertTrue(Playability.canPlay(track("a"), onPhone: false, gate: .open))
        XCTAssertTrue(Playability.canPlay(track("a", onServer: nil), onPhone: false, gate: .open))
        XCTAssertFalse(Playability.canPlay(track("a", onServer: false), onPhone: false, gate: .open))
        XCTAssertFalse(Playability.canPlay(track("a", localOnly: true), onPhone: false, gate: .open))
        XCTAssertTrue(Playability.needsFetch(track("a", onServer: false)))
        XCTAssertFalse(Playability.needsFetch(track("a", onServer: false, localOnly: true)))
    }

    func testListPlaysStreamableSongsOnlyWithAnOpenGate() {
        let entries = [track("a"), track("b"), track("c", onServer: false)].map(SongListEntry.song)
        XCTAssertEqual(SongListLogic.playable(entries, phoneIDs: ["b"], gate: .open).map(\.id), ["a", "b"])
        XCTAssertEqual(SongListLogic.playable(entries, phoneIDs: ["b"], gate: .offline).map(\.id), ["b"])
    }

    private func cursor(_ index: Int, blocked: Set<String>, shuffle: Bool = false, repeatMode: PlaybackRepeat = .off) -> QueueCursor {
        QueueCursor(ids: ["a", "b", "c", "d"], index: index, played: [], shuffle: shuffle, repeatMode: repeatMode, blocked: blocked)
    }

    func testNextPassesOverBlockedSongs() {
        let next = { (c: QueueCursor) in QueueAdvance.next(c, manual: true) { candidates, _ in candidates.first }?.step }
        XCTAssertEqual(next(cursor(0, blocked: ["b", "c"])), .load(3))
        XCTAssertEqual(next(cursor(0, blocked: ["b", "c", "d"])), .pause)
        XCTAssertEqual(next(cursor(3, blocked: ["a"], repeatMode: .all)), .load(1))
        XCTAssertEqual(next(cursor(0, blocked: ["b"], shuffle: true)), .load(2))
        XCTAssertFalse(QueueAdvance.hasNext(cursor(0, blocked: ["b", "c", "d"])))
        XCTAssertTrue(QueueAdvance.hasNext(cursor(0, blocked: ["b"])))
    }

    func testPreviousPassesOverBlockedSongs() {
        XCTAssertEqual(QueueAdvance.previous(cursor(3, blocked: ["b", "c"]), position: 0, history: []).step, .load(0))
        XCTAssertEqual(QueueAdvance.previous(cursor(1, blocked: ["a"]), position: 0, history: []).step, .rewind)
        XCTAssertEqual(QueueAdvance.previous(cursor(3, blocked: ["b"], shuffle: true), position: 0, history: ["a", "b"]).step, .load(0))
    }

    @MainActor
    func testResumingASongThatCannotStreamFailsWithoutPlaying() {
        let player = PlayerService()
        player.canPlay = { _ in false }
        player.itemFactory = { track, _ in AVPlayerItem(url: track.fileURL) }
        player.restore([track("a")], index: 0, tags: [])
        player.resume()
        XCTAssertEqual(player.failedTrackID, "a")
        XCTAssertTrue(player.failedWhilePlaying)
        XCTAssertFalse(player.isPlaying)
    }

    @MainActor
    func testNextInThePlayerSkipsWhatCannotPlay() {
        let player = PlayerService()
        player.canPlay = { $0.id != "b" }
        player.itemFactory = { track, _ in AVPlayerItem(url: track.fileURL) }
        player.shuffle = false
        player.repeatMode = .off
        player.restore([track("a"), track("b"), track("c")], index: 0, tags: [])
        player.next()
        XCTAssertEqual(player.current?.id, "c")
    }
}
