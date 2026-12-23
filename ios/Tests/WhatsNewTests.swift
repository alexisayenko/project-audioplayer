import XCTest
@testable import AudioPlayer

final class WhatsNewTests: XCTestCase {
    func testBundledListDecodesNewestBuildFirst() {
        let releases = WhatsNew.load(from: Bundle(for: PlayerService.self)).releases
        XCTAssertFalse(releases.isEmpty)
        XCTAssertFalse(releases.contains { $0.notes.isEmpty })
        let builds = releases.compactMap(\.build)
        XCTAssertEqual(builds, builds.sorted(by: >))
        XCTAssertTrue(releases.dropFirst().allSatisfy { $0.build != nil })
    }

    func testTitles() {
        let released = WhatsNew.Release(build: "20261038", date: "2026-10-28", notes: [])
        XCTAssertEqual(released.title(running: "1", onTestFlight: true), "20261038 \u{00B7} 2026-10-28")
        let next = WhatsNew.Release(build: nil, date: nil, notes: [])
        XCTAssertEqual(next.title(running: "202612231900", onTestFlight: true), "202612231900 \u{00B7} This build")
        XCTAssertEqual(next.title(running: "202612231900", onTestFlight: false), "Coming \u{00B7} not in a released build")
    }
}
