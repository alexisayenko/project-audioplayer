# iOS app: manual acceptance test plan

Manual acceptance cases for the Electrophone iPhone app (`ios/`, scheme `AudioPlayer`, iOS 17+, iPhone, portrait only). Each case traces to a rule in [`../specs/ios.md`](../specs/ios.md) (and the playback, library, storage-and-sync, playlists, add-song, tags, share and stats specs), to [`../product/ux-preferences.md`](../product/ux-preferences.md), or to the unit tests in `ios/Tests/`. The key principle decides priority: songs I pick are on my phone and play reliably, offline, with the screen locked. Sections 2 to 6 and 8 are the core; run them on every TestFlight candidate.

## How to use

1. Install the build: TestFlight (internal group "Alex", build number is the commit time, shown in Settings as "Electrophone <version> (<build> · <hash>) · TestFlight"), or the simulator for cases whose Device-only column says no (`xcodebuild -scheme AudioPlayer`, see [architecture](../tech/architecture.md)). Debug builds show "· Debug".
2. Start from the fixtures below, then work through a section top to bottom. Record each case as pass, fail or blocked in a copy of the table (or in the task file) with the build number and device.
3. Auto? names the unit test that already covers the pure logic of a case (`AudioPlayerTests`, run `xcodebuild test -scheme AudioPlayer`); a unit test never replaces the manual check of the screen, it only means the logic cannot regress silently. "Manual" means no automated cover.
4. Device-only = yes: needs a real iPhone (lock screen, cellular, Bluetooth, haptics, microphone, interruptions, Sign in with Apple, real Files app). No: runs in the simulator (airplane mode is Features > Network Link Conditioner or Mac Wi-Fi off; for a dead server use the `-serverURL http://127.0.0.1:1` launch argument).
5. Recent column marks cases for work changed since build 20261037: **STR** streaming (ADR-0052, task-0128, IOS-140..144, built in source, not yet run on a device), **UX** UI/UX loop (task-0125, IOS-124..130), **HIG** HIG audit (IOS-120..123, 125..129), **L** audit L4/L7 (IOS-117, 118), **OFF** offline check (IOS-119). Run these first; they have the least real-world mileage.
6. Where a spec line is stale against newer behaviour, the case states the intended behaviour and the Notes section lists the drift.

### Accounts and states

| Name | What | Used for |
| --- | --- | --- |
| Owner | Alex's Google or Apple account (exempt from quotas) with the real library | everything signed in |
| User B | a second verified Google account with an empty library, within quotas (hourly add and fetch limit applies) | quotas, per-user storage, account switch |
| Refused | an account the server answers 403 for (sign-up closed or not allowed) | 403 texts |
| Signed out | no session, no legacy token | local library, anonymous add |

### Fixtures

| Id | Content |
| --- | --- |
| F1 | Owner library of at least 30 songs: 10 on the phone, 15 on the server only, 5 with no audio anywhere (catalog only); at least one with genres, one with a remix, one with year before 1970 |
| F2 | One album whose tracks are all linked, one half linked, one with an unlinked track; one playlist of 6 songs mixing the three audio states |
| F3 | Signed out: 3 songs on the phone (added by link) |
| F4 | A song longer than 12 minutes; a song under 5 seconds of listening; a SoundCloud track link; a YouTube link already in the library |
| F5 | Network switches: Wi-Fi, cellular with "Use mobile data" off and on, airplane mode, Low Data Mode, server stopped |

## 1. Sign-in and signed-out local library

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-001 | IOS-012 | Settings > Account > Sign in with Google (Owner) | Email and provider shown with Sign out; Library fills from the catalog; dot goes green only after the first authenticated request, grey before | Manual | no | |
| TP-IOS-002 | IOS-012 | Sign in with Apple (Owner) | Token exchanged at `POST /auth/session`; session kept; Library fills | Manual | yes | |
| TP-IOS-003 | IOS-012 | Make the server reject the Apple token (mock server, 401 on `/auth/session`) | App signs out again; Settings shows "Sign in failed: the server did not accept the Apple token"; offline or other errors keep the session | Manual | no | |
| TP-IOS-004 | IOS-013 | Apple sign-in older than its token life with no live server session, open Settings | "Expired, sign in again"; phone songs still play; non-phone songs refuse with "Sign-in expired. Sign in again in Settings" | `StreamingTests.testGate` | yes | STR |
| TP-IOS-005 | IOS-012 | Google session, leave the app 2 hours, reopen, pull to refresh | Silent refresh via the Keychain refresh token; no sign-in prompt | Manual | yes | |
| TP-IOS-297 | IOS-018 | Sign in with Apple, wait more than a day, reopen; download a song with the app in the background, stream another | No sign-in prompt; catalog, download, covers and stream work | `ServerSessionTests` | yes | |
| TP-IOS-006 | IOS-010, IOS-035 | Sign in with Refused | Account line "Not allowed on this server", red dot; Library, Add, search and downloads say "This account isn't allowed on this server. Sign out and use another account."; cached catalog and downloaded songs untouched | Manual | no | |
| TP-IOS-007 | IOS-010, IOS-125 | Settings > Sign out | Confirmation dialog first; after confirm: songs on the phone stay and play, server-only songs vanish, drawer account row says "Sign in", Albums switch hidden, Playlists shows "Playlists need an account" | Manual | no | HIG |
| TP-IOS-008 | IOS-142 | Stream a non-phone song, then Sign out | Stream stops at once; phone songs still playable | `StreamingTests.testOnlyServerAudioStreams` | no | STR |
| TP-IOS-009 | IOS-016a, IOS-016b | Signed out, open Library | Only phone songs; no scope switch, banner or server catalog; server access log shows no catalog, stats or playlist request | Manual | no | |
| TP-IOS-010 | IOS-016d | Signed out with an empty local library | Title "No songs yet", the explanatory text, an Add button (opens Add sheet) and a Sign in button (opens Settings) | Manual | no | |
| TP-IOS-011 | IOS-016a | Signed out: search, filters, sort, Show playing, Play all, queue, Share link on the 3 phone songs | All work; Search (YouTube), Edit, Download, Get audio ask for sign-in | `LibraryQueryTests.testSelectionsUseOrWithinFacetAndAndAcrossFacets` | no | |
| TP-IOS-012 | IOS-014 | Signed out, airplane mode, play a phone song with the screen locked | Plays; never asks for sign-in | Manual | yes | |
| TP-IOS-013 | IOS-086 | Add songs signed out, sign in with Owner | Songs stay as local-only until the catalog lists the same id; they never stream and have no Remove from iPhone if they are the only audio | `StreamingTests.testOnlyServerAudioStreams` | no | |
| TP-IOS-014 | IOS-110 | Sign in as Owner, view Playlists and Albums, sign out, sign in as User B | Owner's cached playlists and albums are gone; User B sees only their own | Manual | no | |
| TP-IOS-015 | IOS-010, IOS-011 | Default build, open Settings Downloads card | No server or token field; no "Custom server" row | Manual | no | |
| TP-IOS-016 | IOS-010, IOS-011 | Launch with `-serverURL https://example.test`, open Settings | Row "Custom server: example.test · Reset"; Reset asks for confirmation, restores the default URL, clears the token, row disappears | Manual | no | |
| TP-IOS-017 | IOS-126 | Settings account card online, then server stopped | Text says "Server online" then "Server unavailable"; the dot is not the only signal | Manual | no | UX |

## 2. Library: Songs

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-018 | IOS-030 | Open Library on F1 | Rows show cover, title, "Artist · year", audio state, in-queue marker; no source mark, BPM badge or ellipsis button | Manual | no | UX |
| TP-IOS-019 | IOS-030 | Tap the cover of a phone song; tap it again | Plays; current cover shows scrim and Pause glyph; second tap pauses and shows Play glyph | Manual | no | |
| TP-IOS-020 | IOS-030 | Tap title, artist, state of a row | Song Details pushes; cover does not play | Manual | no | |
| TP-IOS-021 | IOS-117 | Look at a phone song row at rest, press the cover | Small play badge on the cover (readable in dark mode); pressed state scales and dims; the current song shows the Pause glyph instead | Manual | no | L |
| TP-IOS-022 | IOS-117, IOS-140 | Look at server-only, downloading and no-audio rows | Streamable server-only row shows the play glyph and queue mark like a phone song and keeps its Download pill; downloading and no-audio rows show their state text; no-audio row is dim but tappable | Manual | no | L, STR |
| TP-IOS-023 | IOS-030 | Song with play count above zero, then zero | Headphones glyph with count only above zero; VoiceOver reads "Listened N times" | Manual | no | |
| TP-IOS-024 | IOS-030, IOS-119 | Server unreachable | Download pill replaced by muted "Offline"; offline banner above the list with Retry; Retry after the server returns clears it | `ReachabilityTests.testANetworkFailureMarksTheServerUnreachableAndAnAnswerMarksItReachable` | no | OFF |
| TP-IOS-025 | IOS-124 | Cold launch signed in, throttle the server | Count shows blank (not "0 of 0") until the first sync; after 20 s "Taking too long" with Retry; screen fills when the sync ends | Manual | no | UX |
| TP-IOS-026 | IOS-031 | Read the controls line | "N of M songs" keeps the word "songs"; Sort by and direction on the left | Manual | no | UX |
| TP-IOS-027 | IOS-032 | Search "beyonce", then an accented name, a remixer, a genre, a country name, an album | Case and diacritic insensitive over title, credits, albums, remixer, version, genres, tags, country names | `LibraryQueryTests.testSearchFindsAccentsStructuredCreditsVersionsAndCountryNames` | no | |
| TP-IOS-028 | IOS-032 | Open Tags, Genres, Decade, Countries sheets | Chips: Tags, Genres, Decade (formerly Era), Countries; Never listened (signed in with listening data), Downloaded (signed in); counts library-wide | Manual | no | |
| TP-IOS-029 | IOS-032 | Select two genres and one country | OR within a category, AND across categories and with search; match count updates live; Done closes; there is no Clear or bottom apply button | `LibraryQueryTests.testSelectionsUseOrWithinFacetAndAndAcrossFacets` | no | |
| TP-IOS-030 | IOS-032 | Open Decade sheet | Decades oldest first under 19xx and 20xx headings, labels like "the 60s", Unknown last; derived from the displayed year | `LibraryQueryTests.testEraComesFromDisplayedYearAndUnknownCombinesAsAnAlternative` | no | |
| TP-IOS-031 | IOS-032 | Sheet detents | Tags large, Genres and Countries medium, Decade fits content; AX sizes large | Manual | no | |
| TP-IOS-032 | IOS-118 | Scroll the list down and up; pull down; tap the status bar; change sort; type in search | Search and chips scroll with the list (title, switch, controls line stay pinned); they return at top, pull down, status bar tap, sort change and typing; keyboard dismisses on scroll; pinned header about 160 pt on an iPhone SE | Manual | no | L |
| TP-IOS-033 | IOS-031 | Open Sort by: all seven criteria, flip direction, change criterion | Recently added, Title, Artist, Year, BPM, Length, Last listened (disabled without listening data); criterion change resets direction; missing values last in both directions; ties title then id | `LibraryQueryTests.testMissingSortValuesStayLastInBothDirectionsWithStableTies`, `testTitleArtistAndDirectionDefaults` | no | |
| TP-IOS-034 | IOS-031 | Set sort, kill and relaunch | Sort and direction persist; filters and search do not | `LibraryQueryTests.testClearKeepsSortAndRelaunchRestoresOnlySort` | no | |
| TP-IOS-035 | IOS-031 | Filter, open Song Details, Settings, come back | Query state, scroll and focus survive navigation | Manual | no | |
| TP-IOS-036 | IOS-031, IOS-140 | Count ellipsis > Play all matched (signed in, gate open) | Replaces the queue with the matching songs that can play now (phone and streamable); no-audio songs skipped with a toast that counts them; no fetch starts; disabled when empty, loading or failed | `StreamingTests.testListPlaysStreamableSongsOnlyWithAnOpenGate` | no | STR |
| TP-IOS-037 | IOS-031 | Ellipsis > Show currently playing song | Scrolls to the current song; when filters hide it, a Show confirmation clears filters first; disabled with no current library song | Manual | no | |
| TP-IOS-038 | IOS-031 | Ellipsis > Clear all filters | Resets search and filters, keeps sort, scrolls to top, VoiceOver focus returns to the count; disabled when nothing narrows | `LibraryQueryTests.testClearKeepsSortAndRelaunchRestoresOnlySort` | no | |
| TP-IOS-039 | IOS-033 | Long-press a phone song | Menu: Play next, Add to queue, Edit, Add to playlist (signed in), Remove from iPhone; no Delete | Manual | no | |
| TP-IOS-040 | IOS-033, IOS-140 | Long-press a server-only song | Play next, Add to queue, Edit, Download; no Remove from iPhone | Manual | no | STR |
| TP-IOS-041 | IOS-033 | Long-press a no-audio song, a local-only song, the current song | No-audio offers Get audio; local-only has no Remove for its only audio; current song has no queue or remove actions | Manual | no | |
| TP-IOS-042 | IOS-033, IOS-125 | Long-press > Remove from iPhone | Confirmation first; confirm deletes the phone file only; song stays in the catalog with a Download pill | Manual | no | HIG |
| TP-IOS-043 | IOS-033 | VoiceOver actions on a row | Same actions as the long-press menu | Manual | yes | |
| TP-IOS-044 | IOS-035 | Add a song on the web, pull to refresh in the app | New song appears; a second pull with no change is a 304 and changes nothing | Manual | no | |
| TP-IOS-045 | IOS-035 | Pull to refresh with the server stopped | Quiet failure: cached catalog stays, server LED off, no error alert | `ReachabilityTests.testHttpErrorsMeanTheServerAnswered` | no | |
| TP-IOS-046 | IOS-112 | Scroll to the last row while a song is loaded | Last rows reachable above the dock in Library, Albums, Playlists, Song Details, album and playlist pages | Manual | no | |
| TP-IOS-047 | IOS-130 | iPhone SE and Pro Max, row with long title and a play count | Title and "Artist · year" stay readable; trailing group (duration, play count, Download) shares width and does not push the year or title out | Manual | no | UX |
| TP-IOS-048 | IOS-113 | Text size accessibility2 | Row stacks: cover and title on top, length, full-width Download pill, queue marker, play count below; no title breaks mid-word | Manual | no | |
| TP-IOS-049 | IOS-116 | Two downloads running, scroll the Library | Scrolling stays smooth; only the rows showing progress redraw; no stalls every 5 s while playing | `ProgressGateTests.testAFastDownloadReachesTheScreenAtTheIntervalNotPerChunk`, `LibraryQueryTests.testMemoizedResultsRunTheFilterOnceWhileNothingChanges` | yes | |

## 3. Albums and Download album

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-050 | IOS-098 | Signed in, Library header | Songs / Albums switch under the title; signed out the switch is hidden; each mode keeps its own search, filters and scroll | Manual | no | |
| TP-IOS-051 | IOS-098 | Open Albums | Two-column cover grid (one column at AX sizes), title, "Artist · year", "In library N of M" (teal when N equals M), "On phone N of M" | `AlbumTests.testPhoneText`, `testStatusIsCompleteOnlyWhenEveryTrackIsLinkedToALibrarySong` | no | |
| TP-IOS-052 | IOS-124 | Open Albums before the library has synced | Counter reads "N tracks", not "In library 0 of N" | `AlbumTests.testPhoneText` | no | UX |
| TP-IOS-053 | IOS-098 | Search an album by artist, genre and track title; sort by each of the six criteria and reverse; chip "On phone" | Results follow; reverse is kept; "On phone" lists albums with every linked track on the phone | `AlbumTests.testSearchFoldsCaseAndDiacriticsAndLooksInTracks`, `testSorts` | no | |
| TP-IOS-054 | IOS-098, IOS-110 | Open Albums, then go offline and relaunch | Last list opens from the per-account cache with an "Offline" note | Manual | no | OFF |
| TP-IOS-055 | IOS-099 | Open an album screen | Cover, title, "Artist · year", "N tracks, 1 h 04 min" ("~" when lengths are missing), status with "On phone N of M", tracks in album order; linked track is a Library row, unlinked is a muted row with number, title, length | `AlbumTests.testLengthTextMarksUnknownTracks`, `testByline`, `testCoverFallsBackToFirstLinkedSong` | no | UX |
| TP-IOS-056 | IOS-130 | Album track rows at AX sizes and default | 44 pt thumbnail, up to two title lines, duration and play count stacked in one trailing column, Songs / Albums switch is icons at AX sizes | Manual | no | UX |
| TP-IOS-057 | IOS-099, IOS-109, IOS-140 | Album screen: Play, Shuffle, Queue | Play turns Shuffle off, Shuffle turns it on (toast says so), Queue appends songs not yet queued; songs that can play now are included, no-audio and unlinked tracks skipped, toast counts them; no fetch starts | `PlaylistTests.testPlayableKeepsOnlyPhoneSongsInOrder`, `StreamingTests.testListPlaysStreamableSongsOnlyWithAnOpenGate` | no | STR |
| TP-IOS-058 | IOS-100 | Tap Download album (N) | Plan sheet: "12 tracks, 3 on the phone, 9 to fetch, about 85 MB", unlinked-track note, "N server fetches left this hour", tracks waiting for the limit | `AlbumTests.testPlanCountsWhatToFetchAndCopy`, `testBytesPerSecondUsesUsageOrFallback` | no | |
| TP-IOS-059 | IOS-100 | Plan with storage nearly full or fetches beyond the bytes left | Plan blocked with the reason; Download disabled | `AlbumTests.testPlanIsBlockedWhenStorageIsFullOrTooSmall` | no | |
| TP-IOS-060 | IOS-100 | Plan for a fully downloaded album | Not runnable | `AlbumTests.testPlanWithNothingToDoIsNotRunnable` | no | |
| TP-IOS-061 | IOS-100 | Run Download album on 5 tracks | Tracks start in album order, two at a time; rows show "Waiting" then "Downloading N%"; card shows "Downloading 2 of 5" and a progress bar; end reads "N of M on the phone, K failed" and Done | `AlbumTests.testStartsTracksInAlbumOrder`, `testSummaryAndProgress` | no | |
| TP-IOS-062 | IOS-100 | Cancel during a run | Stops after the running transfers; downloaded tracks stay | Manual | no | |
| TP-IOS-063 | IOS-100 | User B hits the hourly fetch limit during a run | Track returns to the head, run pauses "Paused: hourly limit, resumes in N min", resumes by itself while the app is open; Download album again skips what is on the phone | `AlbumTests.testHourlyLimitPausesAndResumesWithFakedClock`, `testLimitWaitsAtLeastOneMinute` | no | |
| TP-IOS-064 | IOS-100 | Make three tracks fail in a row; make one fail between successes | Three in a row stop the run with the reason; one failure then a success resets the streak; storage-full stops at once | `AlbumTests.testRepeatedFailuresStopTheRun`, `testASuccessResetsTheFailureStreak`, `testFatalFailureStopsAtOnce` | no | |
| TP-IOS-065 | IOS-100 | Sign out during a run | The run stops | Manual | no | |
| TP-IOS-066 | IOS-119 | Open an album with the server unreachable | Rows show "Offline" instead of Download; Download album disabled; note "Offline. Downloads need the server." with Retry; Retry reloads and clears the note when the server is back | `ReachabilityTests.testTheAlbumsAndPlaylistsCallsReportToo` | no | OFF |

## 4. Add song

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-067 | IOS-020 | Library header + (signed in), paste a YouTube link, Fetch | Edit form opens under the song card; link field, Fetch and search link hidden; Cancel closes; two Add buttons pinned at the bottom; Return on the link field dismisses the keyboard and fetches | Manual | no | |
| TP-IOS-068 | IOS-020 | Fill the form, close the sheet by Cancel, swipe down and save in three runs; reopen | Form fully cleared each time, running lookups cancelled; the next + shows the initial screen | Manual | no | |
| TP-IOS-069 | IOS-061, IOS-062 | Paste links with tracking parameters, a `youtu.be` link, a bare 11-character id, a SoundCloud link, `on.soundcloud.com` short link | Cleaned to the canonical form; bare id becomes the watch URL | `SharedCasesTests.testCleanUrlMatchesTheSharedCases`, `testCleanPastedMatchesTheSharedCases`, `testClassifySoundcloudMatchesTheSharedCases` | no | |
| TP-IOS-070 | IOS-062, ADD-068 | Paste a link of F4's song already in the library | "Already in your library: title · artist" with Play; Fetch disabled until the link changes | `SharedCasesTests.testLibraryMatchFindsASongByAPastedLink` | no | |
| TP-IOS-071 | IOS-020 | Fetch a link the server reports as `in_library` | "This song is already in your library" with Play now or Download to iPhone; both Add buttons disabled | Manual | no | |
| TP-IOS-072 | IOS-061 | Paste an unsupported link, a private track, a missing track, a preview-only track | One-line red message under a red-ringed field, Add disabled; preview_only shows the "Preview only" notice above the form | Manual | no | |
| TP-IOS-073 | IOS-065 | Edit Title, Artist, Remix in the form | Pills with pencil and xmark; pencil menu: Edit text, Move to the other two fields, Remove; typing a spaced dash, slash or pipe commits pills; comma, `&`, `;` or unspaced `/` never splits; trailing separator dropped on blur | `TokenOperationTests.testSplitsOnlyOnASpacedDash`, `testCommasSemicolonsAmpersandsAndUnspacedSeparatorsNeverSplit`, `testCommitTypedNeedsTheExactSeparator` | no | |
| TP-IOS-074 | IOS-066 | Drag a pill onto a pill, onto free space, across Title, Artist, Remix, and to the same position | Insert before the target (insertion line), append on free area (accent border), same position is a no-op; pencil "Move to" is the VoiceOver path | `TokenOperationTests.testInsertTokenAndMoveTokenTo`, `testMoveTokenBetweenFields` | yes | |
| TP-IOS-075 | IOS-067 | Type one character after the last separator in Genres | Up to 6 suggestion chips (prefix, then word start, then anywhere; chosen excluded; accents ignored); tap adds the genre and keeps focus | Manual | no | |
| TP-IOS-076 | IOS-021 | Type `rock/pop, jazz` in Genres and Countries, then tap Add without Return | Split into chips; text after the last separator kept as remainder and committed on Add; nothing lost | `SharedCasesTests.testSplitTagInputMatchesTheSharedCases` | no | |
| TP-IOS-077 | IOS-021 | Get metadata after Title and Artist | Spinner, then fills only empty Album and Year, adds genre and country tags within caps; "Wikipedia says: artist / title" hint applied only on tap; notes "Couldn't load metadata", "Already up to date", "Nothing found" never block Add | Manual | no | |
| TP-IOS-078 | IOS-021, IOS-034 | Watch the six service icons during and after Get metadata | Grey and inert by default; YouTube, SoundCloud, Wikipedia pulse together while the call runs (static with Reduce Motion); found services turn brand-coloured and open their URL; Spotify and Discogs stay grey | Manual | no | |
| TP-IOS-079 | IOS-069 | Look at the BPM row in Add | Muted line "BPM is detected after saving"; no BPM input; no `bpm` sent | Manual | no | |
| TP-IOS-080 | IOS-022, IOS-017 | Auto-download ON (Settings), Add to library | Song saved, Library row shows "Downloading NN%", download outlives the sheet; ends on the phone as "Artist - Title.m4a" | Manual | no | STR |
| TP-IOS-081 | IOS-022, IOS-017 | Auto-download OFF, Add to library | Toast "Saved. Not downloaded to this iPhone"; song listed at once; it plays by streaming when tapped (section 6) | Manual | no | STR |
| TP-IOS-082 | IOS-022 | Add and download to iPhone (text button) with Auto-download OFF | Always downloads | Manual | no | |
| TP-IOS-083 | IOS-023 | Add > Search YouTube by title: type, pause 0.6 s, submit, clear with the X | Spinner then results; "No results" for an empty list (opening prompt only before first search); X only with text; no Cancel button; back "<" top left | Manual | no | |
| TP-IOS-084 | IOS-023 | Search with 401, 403 (Refused), server stopped, 500 | 401 "Not signed in. Sign in in Settings"; 403 "This account isn't allowed on this server. Sign out and use another account." without Retry; unreachable "Can't reach the server" with Retry; other the server detail or "Server error N" with Retry | Manual | no | |
| TP-IOS-085 | IOS-002 | Raise the keyboard in Add or Library search | Mini-player hides while the keyboard is up | Manual | no | |
| TP-IOS-086 | IOS-080 | Signed out, + in Library | Add sheet shows link field and Add; no preview form; "Sign in to search" with a Sign in button (closes the sheet, opens Settings) | Manual | no | |
| TP-IOS-087 | IOS-082, IOS-086 | Signed out, paste a link, Add | Title and artist appear while the copy runs; progress bar and status line; sheet closes by itself when stored; the song never starts playing by itself | Manual | no | |
| TP-IOS-088 | IOS-086 | Signed out, Add, then Close the sheet during the transfer | Transfer continues as a "Downloading NN%" row in Library | Manual | no | |
| TP-IOS-089 | IOS-084 | Signed out, start an anonymous add, kill the app, relaunch | Job resumes (Range from the partial file) while the server's expiry has not passed; interruption keeps job and partial file and shows a toast | Manual | no | |
| TP-IOS-090 | IOS-085 | Trigger limit_hour, limit_ip, too_long, too_big, unsupported_url, bare 429, bare 503 | Exact texts of IOS-085; refusals at job creation show under the link field, later ones in the sheet and as a toast | Manual | no | |
| TP-IOS-091 | IOS-082 | Corrupt the transfer (mock server wrong sha256) | One fresh re-download, then "The file arrived damaged"; partial file deleted | Manual | no | |
| TP-IOS-092 | IOS-087 | Signed out, play an anonymously added song for over 5 s, sign in | No play is recorded for it (local-only); not backfilled | `PlayRecorderTests.testTheSharedPlayRecorderCasesMatchTheWebRecorder` | no | |

## 5. Download and offline

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-093 | IOS-106, IOS-075a | Tap Download pill on a server-only song on Wi-Fi | "Downloading NN%" then on the phone; file in Files > On My iPhone > Electrophone > audio named "Artist - Title.m4a"; only `audio` visible in the folder | `LibraryIndexTests.testTheFileMapSurvivesIntoPlaybackPathsAfterARecovery` | yes | |
| TP-IOS-094 | key principle | Airplane mode, force-quit, relaunch, play each phone song | Library lists the phone songs from the cache; all play; nothing waits for the network | `LibraryIndexTests.testAMissingCatalogIsRebuiltFromThePhoneIndex` | yes | |
| TP-IOS-095 | key principle | Airplane mode, lock screen, play queue of 10 phone songs end to end | Gapless advance each song, lock screen controls work, no stall | `QueueAdvanceTests.testPlainOrderWalksTheQueueAndStopsAtTheEnd` | yes | |
| TP-IOS-096 | IOS-119 | Airplane mode, tap Download on a server-only song | Nothing starts (no transfer, no 0%); toast "Can't reach the server. Check the connection and try again."; row offers Retry once the server is back | `ReachabilityTests.testADownloadIsNotStartedWhileTheServerIsUnreachable` | no | OFF |
| TP-IOS-097 | IOS-119 | Same, for a quiet download (catalog auto-download) with the server down | Fails without a toast | `ReachabilityTests.testAQuietDownloadFailsWithoutANotice` | no | OFF |
| TP-IOS-098 | IOS-106 | Start 4 downloads, press Home, lock for 5 minutes | Transfers continue while suspended; files land in `Documents/audio` | `BackgroundDownloaderTests.testSongsThatArrivedWhileTheAppWasGoneAreHandedOverOnce` | yes | |
| TP-IOS-099 | IOS-106 | Start downloads, force-quit the app, wait, relaunch | The finished songs are on the phone and listed at the next catalog sync; none lost or duplicated | `BackgroundDownloaderTests.testMissingStateFileMeansNothingArrived` | yes | |
| TP-IOS-100 | IOS-017 | Cellular only, Use mobile data OFF, tap Download | Fails at once with "Mobile data is off for downloads. Turn on Use mobile data in Settings."; API calls (sync, search) still work | Manual | yes | |
| TP-IOS-101 | IOS-017 | Turn Use mobile data ON, download on cellular | Download runs | Manual | yes | |
| TP-IOS-102 | IOS-035, IOS-017 | Auto-download ON: add a song with server audio from the web, pull to refresh (first sync after install only sets baseline) | Song downloads by itself (Wi-Fi, or cellular with Use mobile data on); a first sync downloads nothing | Manual | no | |
| TP-IOS-103 | IOS-035 | Auto-download OFF, same web add | Song only listed, not downloaded | Manual | no | |
| TP-IOS-104 | IOS-010a | Settings > Storage > Download all to iPhone (signed in) | Progress bar with Cancel and a summary; row absent signed out | Manual | no | |
| TP-IOS-105 | IOS-034, IOS-125 | Song Details or sheet > Remove from iPhone | Confirmation; phone copy deleted, catalog entry stays; if streamable it still plays by streaming | Manual | no | STR |
| TP-IOS-106 | IOS-010 | Settings > Remove all downloads | Confirmation; all phone copies removed; catalog and playlists intact; storage size reads 0 | Manual | no | HIG |
| TP-IOS-107 | IOS-075 | In Files delete or rename one audio file, relaunch and also reactivate the app | That song shows as not on the phone (Download pill returns), no crash; the renamed stray file is left alone | `LibraryIndexTests.testASongWithALegacyFileOrAnEntryIsLeftAlone` | yes | |
| TP-IOS-108 | IOS-075a | Two songs with the same artist and title; edit a title with `/ : ?` | Second file gets " (2)"; illegal characters removed; renaming on edit updates the file and the map | `LibraryIndexTests.testFilesNamedForTheirSongAreTiedBackToTheirIds` | no | |
| TP-IOS-109 | IOS-107 | Corrupt `library.json` in `Application Support` (simulator container), relaunch offline | Phone songs and file names still load from `phone-index.json`; copy `library.json.corrupt-<stamp>` kept; last good copy used | `LibraryIndexTests.testACorruptCatalogFallsBackToTheLastGoodCopy`, `testACorruptCatalogWithoutAGoodCopyStillKeepsTheSongsOnThePhone` | no | |
| TP-IOS-110 | IOS-107 | Corrupt `phone-index.json`; corrupt both | Catalog and file map come from `library.json`; both corrupt starts empty and keeps both copies | `LibraryIndexTests.testACorruptPhoneIndexKeepsTheCatalogAndItsFileMap`, `testBothFilesCorruptLoadsEmptyAndKeepsBothCopies` | no | |
| TP-IOS-111 | IOS-043 | Offline, open Library and Now playing for downloaded songs | Covers still show from the on-phone cover cache | `ArtworkLoaderTests.testACachedCoverIsServedWithoutAskingForTheServer` | no | |
| TP-IOS-112 | ADD-081 | Download F4's long song (over 12 minutes) | Asks "This song is ... long. Download anyway?" before downloading (SHOULD; record if not built on iOS) | Manual | no | |

## 6. Streaming (ADR-0052, IOS-140 to IOS-144)

Intended behaviour, stated precisely (from `StreamingPlayback.swift`, `Playability.swift`, `ServerStream.swift`, `StreamingTests`):

- A song that is on the phone always plays from its file in `Documents/audio`; the stream path is never used for it.
- A song that is not on the phone, has server audio (not local-only, `onServer` is not false) and the stream gate is open plays at once by streaming `GET /files/{id}` with the Bearer (or legacy `X-API-Token`) header. Streaming writes nothing to the phone, keeps no cache and never changes the song's "on phone" state. The Download pill stays; Download is a separate action.
- The gate is evaluated in this order: not signed in, then expired Apple session, then offline or server unreachable, then metered (expensive or Low Data Mode) with Use mobile data off, else open. Messages: "Sign in to play songs that are not on this iPhone"; "Sign-in expired. Sign in again in Settings"; "Can't reach the server. Only songs on this iPhone play"; "Mobile data is off. Turn on Use mobile data in Settings."
- With the gate closed only phone songs play: play actions, Next, Previous and end-of-song advance pass over every other song.
- A song with no audio anywhere (`onServer` false) is fetched when the person taps it (`POST /songs/{id}/audio`, then the status poll, "Fetching NN%" or "Waiting…"), then streams, unless another song was started meanwhile. Play all, Shuffle, Queue, Next and Previous never start a fetch.
- Each streamed item is built with a token valid for the song length plus 15 minutes; an item older than 10 minutes, or whose song has been downloaded since, is rebuilt at the same position on resume. A failed item is rebuilt once per minute with a fresh token; if that also fails a notice shows and a song that was playing is skipped, at most 3 in a row (the skip counter resets once a song plays past 0.5 s).
- "Download new songs automatically" decides only whether Add to library and later catalog syncs copy songs to the phone. It never decides whether tapping a non-phone song streams, and streaming never triggers a download. No prefetch: a song change on a locked screen needs the network at that moment.

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-113 | IOS-140 | Signed in on Wi-Fi, tap the cover of a server-only song (F1) | Plays within a few seconds without tapping Download; row becomes the current song; Download pill still shown; no "Downloading" state | `StreamingTests.testOnlyServerAudioStreams` | no | STR |
| TP-IOS-114 | IOS-140, IOS-016c | During and after a streamed full play-through, check Files and Settings > Storage | No new file in `Documents/audio`; song count and downloaded size unchanged; row still a server-only row | Manual | yes | STR |
| TP-IOS-115 | IOS-140 | Stream a song via Play next, Add to queue, then dock Play | Queued streamable song plays when reached; queue marker shown on the row | `StreamingTests.testListPlaysStreamableSongsOnlyWithAnOpenGate` | no | STR |
| TP-IOS-116 | IOS-140 | Stream from Shuffle, Repeat all, Repeat one, tag pick (add by tag), Play all matched, album Play, playlist Play | Streamable songs play wherever phone songs play; Repeat one restarts the stream | `QueueAdvanceTests.testRepeatOneRestartsOnlyWhenTheSongEndsOnItsOwn` | no | STR |
| TP-IOS-117 | IOS-140 | Open Song Details of a server-only song | Play available; "Download to iPhone" listed in the actions (once, IOS-128) | Manual | no | STR |
| TP-IOS-118 | IOS-140, IOS-040 | Drag the seek bar and tap left and right of the playhead on a streamed song | Seek works (Range answers); a tap seeks 5 s each way, clamped; position and remaining time stay correct; no restart from 0 | `PlaybackSeekTests.testTapSkipsFiveSecondsTowardTappedSide` | no | STR |
| TP-IOS-119 | IOS-140 | Seek on the lock screen scrubber during a stream | Same as in-app seek | Manual | yes | STR |
| TP-IOS-120 | IOS-140 | Play a full 5+ minute streamed song to the end | No stall at capped Range boundaries (API-318); advances to the next song at the end | Manual | no | STR |
| TP-IOS-121 | IOS-140, IOS-115 | Alternate phone song, streamed song, phone song with Next and Previous | Each change releases the previous item; no overlap of audio, no crash; Previous after 3 s rewinds | `QueueAdvanceTests.testPreviousRewindsPastThreeSeconds` | no | STR |
| TP-IOS-122 | IOS-140 | Stream a song, tap Download on it, wait for the file, pause, then resume | After the download completes the song is rebuilt from the file at the same position (no seam audible) | Manual | yes | STR |
| TP-IOS-123 | IOS-140, IOS-040 | Stream with the screen locked; check lock screen and Control Center | Title, artist, artwork, elapsed time; play, pause, next, previous work; audio continues in the background | `NowPlayingTests.testInfoCarriesTheShownTextAndTiming` | yes | STR |
| TP-IOS-124 | IOS-140 | Lock the screen while a streamed song nears its end and the next is also streamed | Next song starts on the network (no prefetch); on a dead network it is skipped to the next phone song | Manual | yes | STR |
| TP-IOS-125 | IOS-140, IOS-087 | Stream a song for more than 5 seconds, then check Statistics > Listening | The play is logged and the count rises after upload (not for under 5 s) | `PlayRecorderTests.testTheSharedPlayRecorderCasesMatchTheWebRecorder` | no | STR |
| TP-IOS-126 | IOS-140 | Server log while streaming | `GET /files/{id}` with Authorization Bearer (or `X-API-Token` for a legacy token); 200 or 206 | Manual | no | STR |
| TP-IOS-127 | IOS-142 | Airplane mode from the start, tap the cover of a server-only song | Does not play; notice "Can't reach the server. Only songs on this iPhone play"; phone songs unaffected | `StreamingTests.testGate` | no | STR |
| TP-IOS-128 | IOS-142 | Airplane mode: Play all matched, Next, Previous, end-of-song advance across a mixed queue | Every action passes over non-phone songs; only phone songs play in order | `StreamingTests.testNextPassesOverBlockedSongs`, `testPreviousPassesOverBlockedSongs`, `testNextInThePlayerSkipsWhatCannotPlay` | no | STR |
| TP-IOS-129 | IOS-142, IOS-144 | Streaming, then airplane mode on | Buffered audio plays out; when the item fails the notice shows with "Skipped "<title>"" and the next playable (phone) song starts; at most 3 skips in a row, then it stops with the notice | Manual | yes | STR |
| TP-IOS-130 | IOS-144 | Streaming with the next 4 songs all failing (server returns 500 for `/files`) | After 3 consecutive skips playback stops with the notice; counter resets after any song plays past 0.5 s | Manual | no | STR |
| TP-IOS-131 | IOS-104, IOS-142 | Streaming a song, force-quit, relaunch offline, tap Play on the restored song | Restored cued and paused (no autoplay); Play fails with the notice, no crash, no stuck spinner | `StreamingTests.testResumingASongThatCannotStreamFailsWithoutPlaying` | no | STR |
| TP-IOS-132 | IOS-104, IOS-140 | Streaming a song at 1:30, force-quit, relaunch online | Queue and current song restored paused at about 1:30 (a position above 3 s and 5 s from the end); Play streams from there. Stale line IOS-104 says only phone songs are restored; verify and fix the spec | `PlaybackResumeTests.testPositionAboveThreeSecondsResumes` | no | STR |
| TP-IOS-133 | IOS-144 | Pause a streamed song for over 10 minutes, resume | Item rebuilt at the same position with a fresh token; no error | Manual | no | STR |
| TP-IOS-134 | IOS-144 | Google account: stream one 20-minute song to the end | Token valid for song plus 15 minutes; no 401 mid-song | Manual | yes | STR |
| TP-IOS-135 | IOS-144 | Revoke the token on the server mid-stream (or stop the server for 1 minute) | Failed item rebuilt once per minute with a refreshed token; plays again when the server returns; a failure of the rebuild shows the notice | Manual | no | STR |
| TP-IOS-136 | IOS-013, IOS-142 | Apple session expired, tap a server-only song | Refused with "Sign-in expired. Sign in again in Settings"; phone songs still play | `StreamingTests.testGate` | yes | STR |
| TP-IOS-137 | IOS-143, IOS-017 | Cellular, Use mobile data OFF, tap a server-only song | Refused with "Mobile data is off. Turn on Use mobile data in Settings."; phone songs play; no data used for audio | `StreamingTests.testGate` | yes | STR |
| TP-IOS-138 | IOS-143 | Wi-Fi with Low Data Mode on (Settings > Wi-Fi > i), Use mobile data OFF | Treated as metered: streaming refused with the same message; turning Low Data Mode off allows it without a relaunch | `StreamingTests.testGate` | yes | STR |
| TP-IOS-139 | IOS-017 | Toggle Use mobile data ON on cellular while a refused row is visible | Streaming now allowed; the row state updates live without a relaunch | Manual | yes | STR |
| TP-IOS-140 | IOS-017 | Settings > Downloads row label | Reads "Use mobile data" (was "Download over mobile data"); it covers downloads and streaming; default off | Manual | no | STR |
| TP-IOS-141 | IOS-022, IOS-017 | Auto-download ON: Add to library from a link, wait | Song downloads and plays from its file; a tap while "Downloading" does not stream a second copy | Manual | no | STR |
| TP-IOS-142 | IOS-022, IOS-017 | Auto-download OFF: Add to library, then tap the cover | Streams from the server once the server has the audio; nothing downloads; Download pill remains | Manual | no | STR |
| TP-IOS-143 | IOS-017, IOS-140 | Switch Auto-download ON and OFF, then tap a server-only song each time | Streaming works identically in both states; tapping or streaming never starts a download | Manual | no | STR |
| TP-IOS-144 | IOS-035, IOS-140 | Auto-download ON: web-add a song, sync, tap it while it downloads | Streams or waits per state without a crash; after the file lands it plays from the file | Manual | no | STR |
| TP-IOS-145 | IOS-141 | Tap the cover of a no-audio song (F1) | Row and Song Details show "Waiting…" or "Fetching NN%" (not "Downloading"), then it streams by itself | Manual | no | STR |
| TP-IOS-146 | IOS-141 | Tap a no-audio song, then start another song before the fetch ends | The fetched song does not take over; the person's choice keeps playing | Manual | no | STR |
| TP-IOS-147 | IOS-141 | Tap a no-audio song as User B over the hourly limit | The usual notice shows; nothing plays | Manual | no | STR |
| TP-IOS-148 | IOS-141 | Play all matched, Shuffle, Queue, Next, Previous across a queue containing no-audio songs; check the server log | No `POST /songs/{id}/audio` is sent; those songs skipped with a toast count | `StreamingTests.testListPlaysStreamableSongsOnlyWithAnOpenGate` | no | STR |
| TP-IOS-149 | IOS-140, IOS-072 | Signed in, a local-only song and a song with `onServer` false | Local-only never streams or fetches; it plays only if on the phone | `StreamingTests.testOnlyServerAudioStreams` | no | STR |
| TP-IOS-150 | IOS-142, IOS-016b | Signed out | No non-phone song is listed or reachable; restored queue holds phone songs only | `StreamingTests.testPhoneSongsPlayThroughAnyGate` | no | STR |
| TP-IOS-151 | IOS-035 | Refused account, tap a server-only song | Refusal text, no stream; no change to cached catalog | Manual | no | STR |
| TP-IOS-152 | IOS-142 | Phone songs under every closed gate (signed out, expired, offline, metered) | Always play from the file | `StreamingTests.testPhoneSongsPlayThroughAnyGate` | no | STR |
| TP-IOS-153 | IOS-140 | Network flaps (airplane on and off four times) while streaming and while downloading | No crash or frozen UI; gate and row states settle correctly; the stream continues or the notice shows once | Manual | yes | STR |
| TP-IOS-154 | IOS-140, IOS-002 | Dock and Now playing while a stream buffers | Song, cover and controls show at once; progress starts when audio flows; no frozen UI | Manual | no | STR |

## 7. Playback

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-155 | IOS-040 | Play a song, lock the phone | Audio continues; lock screen shows title, artist, album when set, artwork, elapsed time, play and pause state | `NowPlayingTests.testInfoCarriesTheShownTextAndTiming`, `testPausedRateIsZero`, `testAlbumAppearsOnlyWhenNotEmpty` | yes | |
| TP-IOS-156 | IOS-040 | Lock screen: play, pause, next, previous, scrubber, headphone clicker | Each command acts; next and previous follow the queue | Manual | yes | |
| TP-IOS-157 | IOS-040 | Press Home, use another app 10 minutes, return | Audio never stops; UI shows the correct position | Manual | yes | |
| TP-IOS-158 | IOS-041 | Play next, Add to queue on a song; open Now playing > Queue | Queue (N) count correct; queue shows jump, remove, clear; in-queue marker on Library rows | `QueueAdvanceTests.testMoveFollowsOnMoveSemantics` | no | |
| TP-IOS-159 | IOS-041, IOS-115 | Queue of 5, Repeat off: let it play through | Plays in order and stops at the end | `QueueAdvanceTests.testPlainOrderWalksTheQueueAndStopsAtTheEnd` | no | |
| TP-IOS-160 | IOS-041 | Repeat all, then Repeat one | All wraps to the first song; one restarts only when the song ends on its own, Next still advances | `QueueAdvanceTests.testRepeatAllWrapsToTheFirstSong`, `testRepeatOneRestartsOnlyWhenTheSongEndsOnItsOwn` | no | |
| TP-IOS-161 | IOS-041 | Previous after 3 s into a song, before 3 s, at the first song | Over 3 s rewinds; under 3 s steps back; at the start rewinds | `QueueAdvanceTests.testPreviousRewindsPastThreeSeconds`, `testPreviousStepsBackInPlainOrderAndRewindsAtTheStart` | no | |
| TP-IOS-162 | IOS-105 | Shuffle on a 10-song queue, Next ten times | Each song once per round, less-played first; the song just played is not first again; with no listening data it is uniform | `ShufflePickTests.testOrderIsAPermutation`, `testLessPlayedSongsComeFirst`, `testTheSongJustPlayedIsNotFirstAgain` | no | |
| TP-IOS-163 | IOS-105 | Shuffle, Previous a few times | Previous follows history and skips stale entries | `QueueAdvanceTests.testPreviousUnderShuffleFollowsHistoryAndSkipsStaleEntries` | no | |
| TP-IOS-164 | IOS-105 | Shuffle end of round without repeat; with Repeat all | Pauses at round end keeping played songs; Repeat all starts a fresh round away from the current song | `QueueAdvanceTests.testShuffleRoundEndPausesWithoutRepeatAndKeepsPlayed`, `testShuffleRoundEndWithRepeatAllStartsAFreshRoundAwayFromTheCurrentSong` | no | |
| TP-IOS-165 | IOS-041 | Drag the seek bar; tap left and right of the playhead; tap on the playhead; tap near the start and end | Drag is precise; a side tap seeks 5 s that way, clamped to 0 and the length; tap on the playhead does nothing; same on the dock progress line | `PlaybackSeekTests.testTapSkipsFiveSecondsTowardTappedSide`, `testTapSkipClampsAtSongBounds`, `testInvalidDurationOrPositionDoesNotSeek` | no | |
| TP-IOS-166 | IOS-041 | Now playing > ... > back 5 s and forward 5 s | Seeks 5 s each way | `PlaybackSeekTests.testTapSkipClampsAtSongBounds` | no | |
| TP-IOS-167 | IOS-104 | Play to 2:10, force-quit, relaunch | Queue and current song restored, paused (no autoplay), at about 2:10; restore seek is not counted as a play | `PlaybackResumeTests.testPositionAboveThreeSecondsResumes`, `testPersistenceReadsWhatWasWritten` | no | |
| TP-IOS-168 | IOS-104 | Quit at 2 s into a song; at 5 s before the end | Restores at 0 in both cases | `PlaybackResumeTests.testPositionAtOrBelowThreeSecondsStartsAtZero`, `testPositionWithinFiveSecondsOfTheEndStartsAtZero` | no | |
| TP-IOS-169 | IOS-104 | Remove the current song's file in Files, relaunch | Resets to the first remaining playable song at 0 | `PlaybackResumeTests.testMissingOrInvalidPositionStartsAtZero` | yes | |
| TP-IOS-170 | IOS-104 | Pause at once and kill; seek and kill; background and kill | Position saved on pause, seek and background; during play at most every 5 s | `PlaybackResumeTests.testCheckpointWritesAtMostEveryFiveSecondsWhilePlaying`, `testCheckpointWritesAtOnceWhenNotPlaying` | no | |
| TP-IOS-171 | IOS-040 | Incoming phone call, FaceTime, Siri or an alarm during playback | Playback pauses; after the interruption ends it resumes only when the system says so; position preserved. Spec gap: not written in ios.md, confirm intended behaviour | Manual | yes | |
| TP-IOS-172 | IOS-040 | Unplug wired headphones; switch off Bluetooth headphones mid-song | Pauses (standard route-change behaviour), does not blast the speaker; spec gap as above | Manual | yes | |
| TP-IOS-173 | IOS-040 | Connect Bluetooth headphones or car audio, play, use their next, previous, play keys | Audio routes there; media keys drive the queue; track info shows on the head unit | Manual | yes | |
| TP-IOS-174 | IOS-040 | Start music in another app while ours plays; then ours again | Standard audio-session behaviour: ours pauses when the other app takes focus; no crash | Manual | yes | |
| TP-IOS-175 | IOS-087 | Play 3 s, then 30 s; pause 1 minute and resume; seek back and replay | Under 5 s dropped; pause then resume is one play; paused time and seeks add nothing; a replayed part counts again; repeat of the same song is a separate play | `PlayRecorderTests.testTheSharedPlayRecorderCasesMatchTheWebRecorder` | no | |
| TP-IOS-176 | IOS-088, IOS-089 | Play 20 s offline, force-quit, relaunch online | Open play recovered at launch; finished plays queued on disk and uploaded after reconnect; the next play of the same song within 10 minutes is a continuation | `PlayRecorderTests.testAPlayContinuesTheSameSongAfterARelaunchWithinTenMinutes`, `testAnOpenPlayLeftOnDiskIsQueuedOnTheNextStart` | no | |
| TP-IOS-177 | IOS-090 | Play offline, reconnect | Plays upload on active, on connectivity returning, on pause, on sign-in; Library play counts and the open Statistics Listening tab reload with no polling; failures never show UI | `PlayRecorderTests.testTheOpenPlayCountsBeforeItIsFlushed` | no | |
| TP-IOS-178 | IOS-115 | Play a phone song for 5 minutes in the simulator and on a device | No stalls every 5 s (checkpoint), no UI hitch from the queue write | `LibraryQueryTests.testMemoizedResultsSkipReadingTheSongsWhenCached` | yes | |
| TP-IOS-179 | PLY-190 | Library cover Play versus dock (ADR-0043 audition is not implemented) | Today a cover tap replaces the queue and plays; Play all matched replaces the queue; do not test audition semantics until task-0085 lands | Manual | no | |

## 8. Now playing and the dock player

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-180 | IOS-002 | Play a song and visit every destination | Mini-player shows on all except Playback; tap its song row opens Playback | Manual | no | |
| TP-IOS-181 | IOS-002 | Tap the grabber, then drag the sheet down | Bottom sheet with the Now Playing panel; drag down returns to the collapsed dock | Manual | no | |
| TP-IOS-182 | IOS-130 | Dock at default size | Shorter than before; title on one line; progress line strong fill on a sunken track | Manual | no | UX |
| TP-IOS-183 | IOS-002, IOS-113 | Text size AX5 | Dock shrinks to title (two lines), cover and the two buttons; "Expand player" is an accessibility action instead of the grabber | Manual | no | |
| TP-IOS-184 | IOS-041 | Open Playback with a song | Cover leads with title and artist on it; horizontally scrollable read-only genre chips only when the song has genres; seek bar with paper thumb; transport tray (shuffle, previous, play, next, repeat off, all, one); position; Up next card; no volume row, no status line | Manual | no | |
| TP-IOS-185 | IOS-129 | Open Playback with no song loaded | Transport keys disabled and dimmed; header "..." on the same line as the menu button | Manual | no | UX |
| TP-IOS-186 | IOS-041 | Open the ... menu | Song details (opens the sheet), Add to playlist and Save queue as playlist (signed in), Share link, back and forward 5 s, Clear queue | Manual | no | |
| TP-IOS-187 | IOS-125 | ... > Clear queue | Confirmation dialog first; confirm empties the queue | Manual | no | HIG |
| TP-IOS-188 | SHARE-019 | ... > Share link | Sheet with title, artist and `<server URL>/#/play/<id>?v=1`; switch "Start at current time" off by default; mm:ss field starts at the current position; invalid text shows "Use mm:ss, for example 1:23" and disables Share and Copy link; Copy link copies; item disabled for an id outside `[A-Za-z0-9._-]{1,80}` | Manual | no | |
| TP-IOS-189 | IOS-041 | Save queue as playlist; Add to playlist from the menu | Playlist sheet (IOS-111) with the whole queue or the current song; toast names what was added | Manual | no | |
| TP-IOS-190 | IOS-127 | Swipe a queue row; edit tags in the song form with Reduce Motion on | No animation under Reduce Motion | Manual | no | HIG |
| TP-IOS-191 | IOS-115 | Artwork on the lock screen for a song with an embedded cover, a server cover and none | Embedded first, then cached, then server; none shows no image, no crash | `ArtworkLoaderTests.testASongWithoutAnyCoverGivesNoImage`, `testTheCacheFileIsNamedAfterTheSongId` | yes | |

## 9. Song Details and the song sheet

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-192 | IOS-033, IOS-130 | Open Song Details | Pushed read-only screen: cover, "Artist · year" on one line, Download above the facts, facts, listening statistics when available | Manual | no | UX |
| TP-IOS-193 | IOS-128 | Look at the actions of a server-only song | Download listed once (the primary button); action rows share one icon width so labels align | Manual | no | HIG |
| TP-IOS-194 | IOS-033 | Play, queue, Add to playlist, Share actions | Same behaviour as the row menu; Add to playlist signed in only | Manual | no | |
| TP-IOS-195 | IOS-033, IOS-125 | Delete from library, confirm | Confirmation; remote delete first (404 counts as done), then queue entry and local song removed; on a server failure the song stays | Manual | no | HIG |
| TP-IOS-196 | IOS-033 | Signed out, delete a local song | Deleted locally with confirmation | Manual | no | |
| TP-IOS-197 | IOS-120 | Swipe from the left edge on Song Details | Goes back; does not open the drawer | `PushedScreensTests.testOnePushedScreenHidesTheEdgeSwipe` | no | HIG |
| TP-IOS-198 | IOS-034 | Edit a song (row menu > Edit) | Content-height sheet: Cancel, "Song", Save; cover, duration, BPM; no file size, format or date added; shared form identical to Add | Manual | no | |
| TP-IOS-199 | IOS-073 | Change only the album, Save | `PATCH /songs/{id}` carries only changed keys; version, featured artists and albums survive | Manual | no | |
| TP-IOS-200 | IOS-069 | BPM row in the sheet; Detect BPM | Read-only "128 BPM" or "Not detected yet"; updates after Detect BPM; `bpm` never in PATCH | Manual | no | |
| TP-IOS-201 | IOS-068 | Wikipedia song and band fields | Show the article name; paste a full link or type a title and leave the field; stored value is the full URL; other links shown unchanged | Manual | no | |
| TP-IOS-202 | IOS-034, IOS-021 | Get metadata in the song sheet; MusicBrainz icon | Fills only empty fields; MusicBrainz lit and opens the matched recording; unfinished Genres, Countries and tags committed on Save | Manual | no | |
| TP-IOS-203 | IOS-073 | Clear the Remix of a remix song | Removes the version; a cover or live version is read-only and its Remix text is not sent | Manual | no | |
| TP-IOS-204 | IOS-141 | Song Details of a no-audio song after tapping it | Shows "Fetching NN%" or "Waiting…" then Play | Manual | no | STR |

## 10. Playlists

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-205 | PLS-102 | Signed out, open Playlists | "Playlists need an account" with a Sign in button | Manual | no | |
| TP-IOS-206 | PLS-102 | Signed in, open Playlists | List A to Z ignoring case; row: first song's cover, name, "N songs"; pull to refresh | `PlaylistTests.testSortedIgnoresCase` | no | |
| TP-IOS-207 | PLS-102 | + > New playlist with an empty name, 121 characters, a duplicate name, a good name | 1 to 120 characters else a toast; duplicate shows the server's 409 text; good name creates it | `PlaylistTests.testCleanNameTrimsAndLimits` | no | |
| TP-IOS-208 | PLS-102 | Context menu Rename, Delete | Rename via alert; Delete asks confirmation and the songs stay in the library | Manual | no | |
| TP-IOS-209 | PLS-102 | Open a playlist | Header "N songs, about H:MM total"; Play, Shuffle, Queue; "Download N missing songs" | `PlaylistTests.testTotalText` | no | |
| TP-IOS-210 | IOS-109 | Play, then Shuffle, then Play | Play turns Shuffle off, Shuffle turns it on, toast says so; Queue appends only songs not yet queued | `PlaylistTests.testNotes`, `testPlayableKeepsOnlyPhoneSongsInOrder` | no | |
| TP-IOS-211 | IOS-140, PLS-102 | Playlist with phone, server-only and no-audio songs: Play | Phone and streamable songs play in list order; no-audio songs skipped with a toast count and no fetch. PLS-102 text still says server-only songs are skipped; verify and fix the spec | `StreamingTests.testListPlaysStreamableSongsOnlyWithAnOpenGate` | no | STR |
| TP-IOS-212 | PLS-102 | Download N missing songs | Songs on the server and not on the phone download one after another; offline the button is disabled with "Offline. Downloads need the server." and Retry | `ReachabilityTests.testTheAlbumsAndPlaylistsCallsReportToo` | no | OFF |
| TP-IOS-213 | PLS-102 | Menu > Add songs | Searchable picker of library songs not yet in the playlist | Manual | no | |
| TP-IOS-214 | PLS-102 | Edit order and songs: drag a song, swipe to remove, Done | Full order sent once (`PUT /playlists/{id}/order`); applied at once; undone when the server refuses; ids the phone does not show keep their places | `PlaylistTests.testMovedFollowsOnMoveSemantics`, `testMergedKeepsHiddenIDsInPlace` | no | |
| TP-IOS-215 | IOS-110 | Open Playlists, go offline, relaunch | Lists load from the per-account cache with an "Offline" note; phone songs play; nothing waits for the server | `PlaylistTests.testDecodesListRow` | no | OFF |
| TP-IOS-216 | IOS-111 | Library row long-press > Add to playlist | Sheet lists playlists with counts and "New playlist..."; toast says what was added | Manual | no | |
| TP-IOS-217 | PLS-114 | A playlist containing an id no longer in the library | That id is not listed | `PlaylistTests.testDecodesDetailAndToleratesMissingFields` | no | |

## 11. Statistics

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-218 | STT-100 | Signed in, open Statistics | Tabs Songs, Genres and Listening | Manual | no | |
| TP-IOS-219 | STT-100 | Signed out, open Statistics; check the server log | Tabs Songs and Genres only, over the phone songs; `GET /stats/listening` is never requested | Manual | no | |
| TP-IOS-220 | STT-100 | Library with no year, no BPM, no genres; and while loading | Songs and Genres show an empty state | Manual | no | |
| TP-IOS-221 | STT-100 | Listening tab | Most listened and most skipped with listen counts | `ShufflePickTests.testServerCountsReadTheThirtyDayWindow` | no | |
| TP-IOS-222 | STT-100 | Keep Statistics open and visible 90 s; background the app | Polls every 30 s while visible and active; last display kept while a refresh runs; polling pauses in the background | Manual | no | |
| TP-IOS-223 | IOS-090 | Listen to a song 10 s, return to Statistics > Listening | Reloads after the plays upload without waiting for the poll | Manual | no | |
| TP-IOS-224 | IOS-122 | Statistics at AX5 | Readable, no clipped text (spec says only reasoned from code, so check on screen) | Manual | no | HIG |

## 12. Tools: Live BPM and Metronome

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-225 | IOS-091 | Drawer > Tools | Root screen "Tools" with cards Live BPM (microphone) then Metronome | Manual | no | |
| TP-IOS-226 | IOS-095 | First Start on Live BPM | System permission prompt shows "Electrophone listens through the microphone only while you use Tools such as Live BPM."; no mic prompt anywhere else in the app | Manual | yes | |
| TP-IOS-227 | IOS-095 | Deny the permission, tap Start again | Card says microphone access is denied and offers "Open Settings", which opens iOS Settings for the app | Manual | yes | |
| TP-IOS-228 | IOS-092 | Allow, Start in a quiet room | Start becomes an outline Stop; badge "- - -"; level meter; state line "listening" then "silent"; the line "Hears the phone speaker through the microphone. Not headphones." | Manual | yes | |
| TP-IOS-229 | IOS-092, IOS-093 | Play a 120 BPM click track from another device | Badge settles near 120; one decimal up to and including 200 BPM, integer above; octave-related short and long windows agree | `LiveBPMTests.testACleanKickTrackIsDetectedWithinTheSharedTolerance`, `testTwoTempiAgreeWhenTheyDifferByWholeOctaves`, `testTheBPMLabelMatchesTheSharedCases` | yes | |
| TP-IOS-230 | IOS-093 | Stop the sound for 1.5 s | Badge returns to "- - -" | `LiveBPMTests.testSilenceShowsNoValueAndClearsTheDetector` | yes | |
| TP-IOS-231 | IOS-094 | Start Live BPM while another app plays music | Music keeps playing (mixWithOthers); mic hears the phone speaker | Manual | yes | |
| TP-IOS-232 | IOS-094 | Start Live BPM, then leave Tools, background the app, receive a call, change route, wait 10 minutes | Stops in each case (a route change within 1.5 s of Start is ignored); session restored | Manual | yes | |
| TP-IOS-233 | IOS-094 | Own song playing, Start then Stop Live BPM | Song continues; session kept active while a song plays, otherwise deactivated so other apps resume | Manual | yes | |
| TP-IOS-234 | IOS-096 | Metronome defaults | Tempo 100, 4 beats, Haptic tick off; first beat higher; row of beat dots lights per beat | Manual | no | |
| TP-IOS-235 | IOS-096 | Plus, minus, slider, tap the number and type 10, 999, text | Range 30 to 300; typed values clamp; text rejected | `MetronomeTests.testParseClampsAndRejectsText` | no | |
| TP-IOS-236 | IOS-096 | Tap tempo 6 times at about 90 BPM; stop 3 s; tap again; tap very fast and very slow | Averages recent intervals; restarts after a pause; clamps to the range | `MetronomeTests.testTapTempoAveragesIntervals`, `testTapTempoRestartsAfterAPause`, `testTapTempoClampsToTheRange` | no | |
| TP-IOS-237 | IOS-096 | Beats per bar 2 to 7; Start | Click accent on the first beat; timing steady against an external metronome | `MetronomeTests.testSamplesPerBeatAndBar`, `testRenderPlacesClicksOnExactSamples` | yes | |
| TP-IOS-238 | IOS-096 | Haptic tick ON, Start | Tick felt each beat | Manual | yes | |
| TP-IOS-239 | IOS-096 | Change tempo, beats, haptic; kill; relaunch | Values persist | Manual | no | |
| TP-IOS-240 | IOS-097 | Metronome with another app playing music; with our own song playing | Other music keeps playing; our own player's session is left as it is | Manual | yes | |
| TP-IOS-241 | IOS-097 | Start Live BPM while the metronome runs, and the reverse | Starting one stops the other | Manual | yes | |
| TP-IOS-242 | IOS-097 | Metronome: leave Tools, background, take a call | Stops each time; session handed back | Manual | yes | |

## 13. Drawer and navigation

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-243 | IOS-001 | Open the drawer | Items in order Library, Now playing, Playlists, Statistics, Tools, Settings with SF Symbols; no bottom tab bar; Add is the + in the Library header, not a destination | Manual | no | |
| TP-IOS-244 | IOS-001 | Open by the menu button and by a left-edge swipe on a root screen | Both open; drawer 75% wide (max 320 pt) over a dimming scrim | Manual | no | |
| TP-IOS-245 | IOS-001 | Close by scrim tap, swipe left, choosing an item, Escape (hardware keyboard) | All close; choosing an item gives a selection haptic and the active item has the select-tint capsule | Manual | yes | |
| TP-IOS-246 | IOS-001 | Account row | Shows the signed-in email or "Sign in" when signed out; opens Settings | Manual | no | |
| TP-IOS-247 | IOS-121 | Start a close swipe on the Settings row; then tap it | The swipe closes the drawer and stays on Library; the tap opens Settings; rows activate on release inside and dim while pressed | Manual | no | HIG |
| TP-IOS-248 | IOS-120 | Back swipe on Song Details, album, playlist and list screens | Pops the screen; the drawer does not open; a cancelled back swipe stays | `PushedScreensTests.testOnePushedScreenHidesTheEdgeSwipe`, `testStackedScreensKeepItHiddenUntilAllAreGone` | no | HIG |
| TP-IOS-249 | IOS-120 | Leave Song Details open under Library, go to Now playing, swipe from the left edge | Drawer opens (the hidden pushed screen does not disable it) | `PushedScreensTests.testNoPushedScreenByDefault`, `testRepeatedReportsDoNotPublishAgain` | no | HIG |
| TP-IOS-250 | IOS-120 | On a pushed screen tap the back chevron; try the drawer | Back works; the drawer is opened only from a root screen's menu or edge swipe | Manual | no | HIG |
| TP-IOS-251 | IOS-001 | Reduce Motion on, open the drawer | Appears without sliding | Manual | no | |
| TP-IOS-252 | IOS-001 | VoiceOver on, open the drawer | Focus moves in; "Close menu" action; the active item is selected; items at least 44 pt | Manual | yes | |
| TP-IOS-253 | IOS-003 | Rotate the device; run on iPad | Stays portrait; iPhone only | Manual | yes | |

## 14. Settings

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-254 | IOS-010, IOS-145 | Open Settings signed in | Cards in order Account, Downloads, Storage, then the What's New row, then the version line in small muted type | Manual | no | |
| TP-IOS-255 | IOS-010 | Downloads card | Read-only "Audio format" row "AAC · best available" without chevron; "Download new songs automatically" default on; "Use mobile data" default off | Manual | no | STR |
| TP-IOS-256 | IOS-010 | Storage card | "<size> · Downloaded audio", song count, a bar of songs plus free space, "<size> free on this iPhone" (warning colours under 1 GB), "Remove all downloads" as a quiet red text row, one caption "AAC audio · quality depends on the source" with the full sentence as its VoiceOver hint | Manual | no | |
| TP-IOS-257 | IOS-010a | Tap Open in Files | Files opens at the app's Documents folder; when it cannot, "Open Files > On My iPhone > Electrophone" appears under the row; row shown signed in or out | Manual | yes | |
| TP-IOS-258 | IOS-010, IOS-060 | Version line | Reads "Electrophone <version> (<build> · <hash>)"; "· TestFlight" on TestFlight builds, "· Debug" in debug | Manual | no | |
| TP-IOS-259 | IOS-060 | Compare the Settings build number and hash with `git log` for the built commit | Commit time in UTC (yyyyMMddHHmm) and its short hash without "+"; higher than the last uploaded build | Manual | no | |
| TP-IOS-293 | IOS-145 | Offline, Settings > What's New; scroll; tap Done; reopen and swipe down | Sheet lists releases newest first, recorded ones headed "<build> · <date>", each with short notes; both ways close it | `WhatsNewTests.testBundledListDecodesNewestBuildFirst` | no | |
| TP-IOS-294 | IOS-145 | Simulator or Debug build with work after the last recorded upload: open What's New | The first release is headed "Coming · not in a released build" | `WhatsNewTests.testTitles` | no | |
| TP-IOS-295 | IOS-145, IOS-060 | TestFlight build with work after the last recorded upload: open What's New | The first release is headed "<build> · This build", with the same build number as the version line | `WhatsNewTests.testTitles` | yes | |
| TP-IOS-296 | IOS-060 | Change a tracked file without committing, build, read the version line; commit and rebuild | The hash ends in "+"; after the commit it is the new hash without "+" and the build number is higher | Manual | no | |
| TP-IOS-260 | IOS-125 | Tap Sign out | Confirmation dialog before signing out | Manual | no | HIG |
| TP-IOS-261 | spec gap | Look for a Delete account control | Not in the app and not in the spec; record the result (Apple requires in-app account deletion for apps that create accounts when submitting to the App Store, which is not planned: TestFlight only) | Manual | no | |
| TP-IOS-262 | IOS-122 | Settings at AX5 | Rows stack the label over the value; Apple sign-in button grows | Manual | no | HIG |

## 15. Accessibility and appearance

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-263 | IOS-122 | Text size AX5: Library, Now playing, drawer, Settings, Tools, Tags sheet, Statistics, Playlists, Add sheet, Song Details, album screen | Every screen follows the size; no truncation to unreadable widths; symbols scale (max 1.8 times), transport keys grow in height; drawer 92% wide with single-line rows that shrink to 60%; Songs / Albums switch stacks; Live BPM card stacks the badge over Start. Statistics, Playlists and Add were only reasoned from code | Manual | no | HIG |
| TP-IOS-264 | IOS-126 | AX5: outlined and danger buttons, Library count | Labels stay inside the capsule (up to 3 lines); drawer rows one line; count keeps "songs"; chip titles never break mid-word | Manual | no | HIG, UX |
| TP-IOS-265 | IOS-123 | Increase Contrast ON (light and dark): Tools, Settings, Library, Now playing | Cards, fields, pills, circle buttons, progress tracks and the off switch get a 1 pt outline; progress and level fills use the stronger accent ink; nothing changes with it off | Manual | no | HIG |
| TP-IOS-266 | IOS-127 | Reduce Motion ON | Drawer without sliding, queue-row swipe and tag editor without animation, Library animation off, service icons static while loading | Manual | no | HIG |
| TP-IOS-267 | IOS-050 | VoiceOver walk: Library row, Now playing, dock, Add sheet, Settings | Every control labelled; rows expose actions; "Listened N times"; "Clear <field>"; "Edit <text>", "Remove <text>", "Move to Artist"; "Open downloaded songs in Files"; focus order sensible | Manual | yes | |
| TP-IOS-268 | IOS-050 | Dark mode on every screen (follow system) | Tokens only; no unreadable text; play badge readable at night; drawer wordmark uses the dark variant | Manual | no | L |
| TP-IOS-269 | IOS-114 | Placeholders and disabled primary buttons | Placeholder in ink-muted (not system grey), disabled primary label ink-muted; sunken fields readable | Manual | no | |
| TP-IOS-270 | IOS-114 | Cold launch in light and dark | Launch screen is the ground colour in both, no white flash | Manual | yes | |
| TP-IOS-271 | UX prefs | Hit targets and consistency | Interactive elements at least 44 pt; the same component and format everywhere (Library row style reference); icon buttons carry an accessibility label | Manual | no | |

## 16. First launch and upgrade

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-272 | IOS-016d, IOS-095 | Fresh install, launch | Ground-colour launch screen; Library "No songs yet" empty state; no permission prompt at launch (microphone only on first Live BPM Start) | Manual | yes | |
| TP-IOS-273 | IOS-035 | Fresh install, sign in as Owner | First sync sets the baseline and downloads nothing by itself; catalog fills | Manual | yes | |
| TP-IOS-274 | IOS-075, IOS-107 | Upgrade over the previous TestFlight build with downloaded songs | All songs still on the phone and playing; `library.json` moved from Documents to Application Support (hidden in Files); `phone-index.json` created | `LibraryIndexTests.testAnOldPlainSongArrayStillLoads`, `testAnOlderSchemaDropsTheEtagOnly` | yes | |
| TP-IOS-275 | IOS-075a | Same upgrade with files still named `<id>.m4a` | Renamed once to "Artist - Title.m4a" at launch off the main thread; idempotent; no audio deleted; a song without metadata keeps its id name | `LibraryIndexTests.testFilesNamedForTheirSongAreTiedBackToTheirIds` | yes | |
| TP-IOS-276 | IOS-104 | Upgrade with a saved queue and position | Queue and position restored; an older saved value without `position` still loads | `PlaybackResumeTests.testSavedQueueWithoutPositionStillDecodes` | yes | |
| TP-IOS-277 | IOS-106 | Upgrade while a background download was pending | Pending transfers reconnect at launch and finish | `BackgroundDownloaderTests.testSongsThatArrivedWhileTheAppWasGoneAreHandedOverOnce` | yes | |
| TP-IOS-278 | IOS-017 | Upgrade from a build with "Download over mobile data" | Setting value kept, now labelled "Use mobile data" and covering streaming | Manual | yes | STR |
| TP-IOS-279 | IOS-042 | After upgrade check for stored secrets | No token in the stored URL, library file or cover paths; scrubbed on load | Manual | no | |

## 17. Error states

| ID | Spec rule | Steps | Expected | Auto? | Device-only | Recent |
| --- | --- | --- | --- | --- | --- | --- |
| TP-IOS-280 | IOS-119, IOS-035 | Stop the server, open Library, Albums, Playlists | Cached lists shown; server LED off quietly; "Offline" on Download pills; offline banner with Retry; no alert storm; phone playback unaffected | `ReachabilityTests.testATimeoutCountsAsUnreachable` | no | OFF |
| TP-IOS-281 | IOS-119 | Restart the server, tap Retry | Banner clears; Download pills return; lists refresh | `ReachabilityTests.testOnlyARealChangePublishes` | no | OFF |
| TP-IOS-282 | IOS-119 | Cause a cancelled request and a "mobile data off" refusal | Neither marks the server unreachable | `ReachabilityTests.testACancelledOrPolicyBlockedRequestChangesNothing` | no | OFF |
| TP-IOS-283 | IOS-023 | 401 on search; Apple token rejected at sign-in | "Not signed in. Sign in in Settings"; Apple sign-in signs out with the message of IOS-012 | Manual | no | |
| TP-IOS-284 | IOS-035 | 403 for the account | One message everywhere: "This account isn't allowed on this server. Sign out and use another account."; cleared by the next success or Sign out; cached catalog and downloads untouched | Manual | no | |
| TP-IOS-285 | IOS-100, IOS-141 | 429 hourly limit on a fetch | Usual notice with the wait; album run pauses; nothing else breaks | `AlbumTests.testRetryMinutesReadsTheRefusalText` | no | |
| TP-IOS-286 | IOS-023 | Server answers 500 on search | "Server error 500" with Retry | Manual | no | |
| TP-IOS-287 | key principle | Fill the phone to under 1 GB free, then download a song | Free-space line shows warning colours; the download fails with a clear message, partial file removed, nothing else corrupted | Manual | yes | |
| TP-IOS-288 | IOS-084 | Anonymous add with no space left | Final failure deletes the partial file and the job and shows the message | Manual | yes | |
| TP-IOS-289 | IOS-100 | Album plan with storage full | Blocked with the reason | `AlbumTests.testPlanIsBlockedWhenStorageIsFullOrTooSmall` | no | |
| TP-IOS-290 | IOS-072 | Catalog with one undecodable song record | That song is logged and skipped; the rest of the catalog loads | `LibraryIndexTests.testOneUnreadableSongRecordIsDroppedNotTheWholeCatalog` | no | |
| TP-IOS-291 | IOS-035 | An id vanishes from the server catalog: one with phone audio, one without | Without phone audio it is dropped; with phone audio it stays local-only (plays, no re-download, no Remove from iPhone) | Manual | no | |
| TP-IOS-292 | IOS-142, IOS-144 | Server returns 403 or 404 for `/files/{id}` of a streamed song | Item fails, notice shows with the gate or generic message, song skipped when it was playing (max 3 in a row), phone songs unaffected | Manual | no | STR |

## Notes

- Spec drift found while writing this plan (not yet fixed in `ios.md`): IOS-010 still calls the setting "Download over mobile data" (code and IOS-017 say "Use mobile data"); IOS-104 says only phone songs are restored after a relaunch while IOS-140 says streamable songs are too; PLS-102 and IOS-031 say Play and Play all matched take phone songs only while IOS-140 includes streamable songs; IOS-117 says server-only rows show no play badge while IOS-140 gives them the play glyph of a phone song.
- The ADR-0043 audition model (PLY-190 onward, task-0085) is accepted and not implemented; cover Play still replaces the queue. Add cases when it lands.
- Cases marked "Device-only: yes" that are streaming or lock-screen related have never been run on a device; record any first-run surprises as tasks.
