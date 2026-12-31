# Library audit (owner uid 78cff78f37ebb763)

Read-only audit of `audioplayer/users/78cff78f37ebb763/` (712 songs, 18 albums) from a fresh shallow clone of data-storage. Nothing was modified.

Auto-apply = high confidence and safe to apply mechanically via the API; patch file: `library-audit-patch.json`.

## Summary

| Category | high | medium | low |
|---|---|---|---|
| Artist spelling | 23 | 6 | 2 |
| Title junk | 9 | 1 | 0 |
| Version in title | 0 | 7 | 0 |
| Duplicates | 0 | 19 | 0 |
| Genre case | 1 | 0 | 0 |
| Genres: empty song | 13 | 0 | 0 |
| Genres: song vs album | 11 | 4 | 0 |
| Genres: album empty | 0 | 1 | 0 |
| Album name mismatch | 13 | 10 | 0 |
| Missing field | 1 | 7 | 17 |
| Links | 0 | 0 | 19 |
| Tags | 0 | 0 | 22 |

## Clean results (no action)

- All 167 distinct song genres and all album genres exist in the vocabulary (genres_v2 curated + legacy rows, extras, genre_levels). No unknown names, no synonym spellings (e.g. `goa`, `darkpsy`), no retired genre (`electronic`) in use.
- Only one case problem: album `alb_144f2dac` stores `Goa Trance`.
- 24 distinct genres are curated rows; the other 143 are legacy-cluster names. Legacy names are stored by v1 name, so no migration is needed in the data.
- Album `Underwater` (Static Movement) and its 10 songs are already only `progressive psytrance`.
- All song links are well-formed: YouTube ids, SoundCloud refs, MusicBrainz/Discogs/Spotify/Wikipedia URLs all https with no tracking parameters. All album links (Discogs, YouTube, RYM) are well-formed https. 4 songs use wikidata.org in a `wikipedia_*` field (allowed by DATA-008).
- No album duplicates, no album with a track whose songId is missing (except 3 deliberate null tracks: silence / continuous mix). Album years match the track years.

## Informational, not itemised

- 612 parent+child genre pairs on 296 songs (e.g. `pop` + `synthpop`, `house` + `progressive house`, `psytrance` + `goa trance`). Looks like the intended multi-level tagging; remove parents only if Alex wants children-only tagging.
- 52 songs have `releaseYear` null. 245 songs have no album. 129 songs are album-track copies (id starts with `_`) that share the album video as source.
- Album `source.type` is mixed (`video`, `youtube`, `discogs`); cosmetic.
- 17 of 18 albums have empty `labels` (only ACID TRACKS has one); needs a Discogs lookup, no value proposed.
- Stylised artist names left alone on purpose: deadmau5, ODESZA, MOGUAI, RUFUS DU SOL, dreem, she, ALLISON, KORINE, W O L F C L U B, LXST CXNTURY, ALIX 2084, NECRO ORCHESTRA 1993, ZOMBIENICK, DOOMROAR.

## Artist spelling

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `0QLHkL_Mr0I` | A-ha - Minor Earth, Major Sky (2019 Remaster) | mainArtists | ["A-ha"] | ["a-ha"] | high | yes |
| `23RAOvE8TIU` | ГЛАД ВАЛАКАС - А Я ОПЯТЬ ЗАКУРЮ | mainArtists | ["ГЛАД ВАЛАКАС"] | ["Глад Валакас"] | high | yes |
| `4YR_Mft7yIM` | PLACEBO - Every You Every Me | mainArtists | ["PLACEBO"] | ["Placebo"] | high | yes |
| `7n2J6_RWksk` | Ricchi E Poveri - Voulez Vous Danser | mainArtists | ["Ricchi E Poveri"] | ["Ricchi e Poveri"] | high | yes |
| `BE9lrJDkRgg` | Lian July feat. Eli - Surrender | mainArtists | ["Lian July feat. Eli"] | ["Lian July"] | high | yes ("feat." inside main artist) |
| `BE9lrJDkRgg` | Lian July feat. Eli - Surrender | featuredArtists | [] | ["Eli"] | high | yes ("feat." moved to featuredArtists) |
| `DnGdoEa1tPg` | System Of A Down - Lonely Day | mainArtists | ["System Of A Down"] | ["System of a Down"] | high | yes |
| `EP_Y6bOCTsA` | Mc Valera Boy, Mc Боров, глад валакас - бас Донбасс 1488 (кл | mainArtists | ["Mc Valera Boy, Mc Боров", "глад валакас"] | ["Mc Valera Boy, Mc Боров", "Глад Валакас"] | high | yes |
| `QAR8cq5Bl94` | MARSHALL JEFFERSON - MOVE YOUR BODY [The House Music Anthem] | mainArtists | ["MARSHALL JEFFERSON"] | ["Marshall Jefferson"] | high | yes |
| `Ry-yQKwpc38` | A-Europa Official channel - A-EUROPA - БЕЛЫЕ НЕБЕСА | mainArtists | ["A-Europa Official channel"] | ["A-Europa"] | high | yes |
| `Z-Ib3-V5rqM` | Александр СЕРОВ - А может ночь не торопить | mainArtists | ["Александр СЕРОВ"] | ["Александр Серов"] | high | yes |
| `ZaHUK5GnDgE` | STEVE "SILK" HURLEY - Jack Your Body | mainArtists | ["STEVE \"SILK\" HURLEY"] | ["Steve \"Silk\" Hurley"] | high | yes |
| `ZlYDqL_mudI` | rdsmusiclabel - Ice MC - It's a Rainy Day | mainArtists | ["rdsmusiclabel"] | ["Ice MC"] | high | yes (label channel used as artist) |
| `evPhEkujDxw` | Paul Van Dyk - For An Angel (1998) | mainArtists | ["Paul Van Dyk"] | ["Paul van Dyk"] | high | yes |
| `gQ6mzDxuO8Q` | Vortex Involute feat. Yana Kay - Vetrom | mainArtists | ["Vortex Involute feat. Yana Kay"] | ["Vortex Involute"] | high | yes ("feat." inside main artist) |
| `gQ6mzDxuO8Q` | Vortex Involute feat. Yana Kay - Vetrom | featuredArtists | [] | ["Yana Kay"] | high | yes ("feat." moved to featuredArtists) |
| `iywaBOMvYLI` | system of a down - toxicity | mainArtists | ["system of a down"] | ["System of a Down"] | high | yes |
| `soundcloud-193950580` | marshmello - WaVeZ | mainArtists | ["marshmello"] | ["Marshmello"] | high | yes |
| `soundcloud-210000829` | Stadiumx feat Angelika Vee - Wonderland | mainArtists | ["Stadiumx feat Angelika Vee"] | ["Stadiumx"] | high | yes ("feat." inside main artist) |
| `soundcloud-210000829` | Stadiumx feat Angelika Vee - Wonderland | featuredArtists | [] | ["Angelika Vee"] | high | yes ("feat." moved to featuredArtists) |
| `szLTDSw11kw` | Kato Feat. Jon - Turn The Lights Off | mainArtists | ["Kato Feat. Jon"] | ["Kato"] | high | yes ("feat." inside main artist) |
| `szLTDSw11kw` | Kato Feat. Jon - Turn The Lights Off | featuredArtists | [] | ["Jon"] | high | yes ("feat." moved to featuredArtists) |
| `waS3top6nzs` | CREMATORY - Ist es wahr | mainArtists | ["CREMATORY"] | ["Crematory"] | high | yes |
| `B-quoRs7CE4` | Mason Vs. Princess Superstar - Perfect (Exceeder) (Vocal Clu | mainArtists | ["Mason Vs. Princess Superstar"] | ["Mason vs. Princess Superstar"] | medium | no |
| `EP_Y6bOCTsA` | Mc Valera Boy, Mc Боров, глад валакас - бас Донбасс 1488 (кл | mainArtists | ["Mc Valera Boy, Mc Боров", "глад валакас"] | ["Mc Valera Boy", "Mc Боров"] | medium | no (comma list in one artist pill) |
| `JeyLI3xgQok` | Mason vs Princess Superstar - Perfect (Exceeder) | mainArtists | ["Mason vs Princess Superstar"] | ["Mason vs. Princess Superstar"] | medium | no |
| `Mo4cmTaEDIk` | Robin Schulz, Jasmine Thompson - Sun Goes Down | mainArtists | ["Robin Schulz, Jasmine Thompson"] | ["Robin Schulz", "Jasmine Thompson"] | medium | no (comma list in one artist pill) |
| `krHqVGz_o18` | Armin van Buuren, Sharon den Adel - In And Out Of Love | mainArtists | ["Armin van Buuren, Sharon den Adel"] | ["Armin van Buuren", "Sharon den Adel"] | medium | no (comma list in one artist pill) |
| `q53P21aTQj0` | Гио Пика - Листопадом | mainArtists | ["Гио Пика"] | ["Гио ПиКа"] | medium | no |
| `Y_uyfMU78mI` | GLAD VALAKAS - ПОЖИЛОЙ ПАУК | mainArtists | ["GLAD VALAKAS"] | ["Глад Валакас"] | low | no |
| `xmSEiUjcKJI` | DOHM - LONELY DOGS FROM SIOLIM | mainArtists | ["DOHM"] | ["Dohm"] | low | no |

## Title junk

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `Ry-yQKwpc38` | A-Europa Official channel - A-EUROPA - БЕЛЫЕ НЕБЕСА | title | "A-EUROPA - БЕЛЫЕ НЕБЕСА" | "БЕЛЫЕ НЕБЕСА" | high | yes ("Artist - Title" prefix or trailing junk in title) |
| `XEjLoHdbVeE` | ABBA - ABBA - Gimme! Gimme! Gimme! (A Man After Midnight) | title | "ABBA - Gimme! Gimme! Gimme! (A Man After Midnight)" | "Gimme! Gimme! Gimme! (A Man After Midnight)" | high | yes ("Artist - Title" prefix or trailing junk in title) |
| `ZlYDqL_mudI` | rdsmusiclabel - Ice MC - It's a Rainy Day | title | "Ice MC - It's a Rainy Day" | "It's a Rainy Day" | high | yes ("Artist - Title" prefix or trailing junk in title) |
| `a7SouU3ECpU` | Alesso - Heroes (we could be) feat. Tove Lo | title | "Heroes (we could be) feat. Tove Lo" | "Heroes (we could be)" | high | yes ("feat." in title) |
| `a7SouU3ECpU` | Alesso - Heroes (we could be) feat. Tove Lo | featuredArtists | [] | ["Tove Lo"] | high | yes ("feat." moved out of title) |
| `o61zJ7_uVdA` | Lana Del Rey - Young and Beautiful (Jazz Foxtrot Version) - | title | "Young and Beautiful (Jazz Foxtrot Version) -" | "Young and Beautiful (Jazz Foxtrot Version)" | high | yes ("Artist - Title" prefix or trailing junk in title) |
| `o_1aF54DO60` | Lana Del Rey - Lana Del Rey - Young and Beautiful | title | "Lana Del Rey - Young and Beautiful" | "Young and Beautiful" | high | yes ("Artist - Title" prefix or trailing junk in title) |
| `soundcloud-209517864` | SNBRN - Raindrops Feat. Kerli | title | "Raindrops Feat. Kerli" | "Raindrops" | high | yes ("feat." in title) |
| `soundcloud-209517864` | SNBRN - Raindrops Feat. Kerli | featuredArtists | [] | ["Kerli"] | high | yes ("feat." moved out of title) |
| `soundcloud-187003696` | SNBRN - Raindrops | featuredArtists | [] | ["Kerli"] | medium | no (title already clean; SoundCloud permalink says feat. Kerli) |

## Version in title

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `0QLHkL_Mr0I` | A-ha - Minor Earth, Major Sky (2019 Remaster) | title+version | {"title": "Minor Earth, Major Sky (2019 Remaster)", "version": null} | {"title": "Minor Earth, Major Sky", "version": {"type": "remaster", "name": "201 | medium | no (version text sits in the base title) |
| `AXZI4SzknYs` | Гио ПиКа - Ад Колыма (mudekhar remix) | title+version | {"title": "Ад Колыма (mudekhar remix)", "version": null} | {"title": "Ад Колыма", "version": {"type": "remix", "name": "mudekhar remix"}} | medium | no (version text sits in the base title) |
| `B-quoRs7CE4` | Mason Vs. Princess Superstar - Perfect (Exceeder) (Vocal Clu | title+version | {"title": "Perfect (Exceeder) (Vocal Club Mix)", "version": null} | {"title": "Perfect (Exceeder)", "version": {"type": "remix", "name": "Vocal Club | medium | no (version text sits in the base title) |
| `IbxPoaTdrz0` | Dua Lipa, Elton John - Cold Heart (Live from the Royal Alber | title+version | {"title": "Cold Heart (Live from the Royal Albert Hall)", "version": null} | {"title": "Cold Heart", "version": {"type": "live", "name": "Live from the Royal | medium | no (version text sits in the base title) |
| `dchVmzol_9g` | Astrix - Sapana (Album Version) | title+version | {"title": "Sapana (Album Version)", "version": null} | {"title": "Sapana", "version": {"type": "other", "name": "Album Version"}} | medium | no (version text sits in the base title) |
| `o61zJ7_uVdA` | Lana Del Rey - Young and Beautiful (Jazz Foxtrot Version) - | version |  | {"type": "other", "name": "Jazz Foxtrot Version"} | medium | no (version text in title) |
| `soundcloud-226068169` | Sam Smith - Writings On The Wall | version.type | "remix" | "cover" | medium | no (name "Sofia Karlberg Cover" but type is remix) |

## Duplicates

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `3SwwljI-8JY,AqI3fCYshBQ` | Orbital - Halcyon | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `9VpW8Atlj7k,_RfixlemO5W` | Antinomy - State of Mind | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `GXsBF4HnWMY,_iiCMTESHw8` | Emil Rottmayer - Mega (Bonus Track) | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `Tf2bdHM1oTg,hnydXxqKx9I` | Hallucinogen - Dark Magus | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `TvZskcqdYcE,_q7OUIIg_xg` | FM-84 - Running In The Night | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `Z1oB2EDu5XA,_uu-ovAtUZF` | Robert Parker - '85 Again | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `ZavwtJxmqJI,hoeIRWWVdDg` | Space - Magic Fly | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `bIVSwq6X7JE,kRCAlKQ4Gd8` | Astral Projection - Kabalah | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `m5uAYo37ILo,_zPOc3o0393` | Robert Parker - Sweet Nothings | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `oH6o2iat4oY,5Sgycq_f1VM` | Александр Серов - Мадонна | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `onquKz5SYRs,_Y5YavBDH53` | Astral Projection - Mahadeva | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `rsqVWIdUp08,EQroAon6qbQ` | Guru Groove Foundation - Golden Love | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `soundcloud-1188120031,2KjfDLgLOI0` | R-Tem - Voiceless | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `soundcloud-298536248,4qFyRjeveaQ` | Xtract - Audiotool Day 2016 | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `soundcloud-318053613,7FXaU4EouLQ` | Pierce Fulton - Kuaga | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `soundcloud-42327170,XQEBzauVIlA` | The Prodigy - Voodoo People | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `soundcloud-55384550,XfoLqZ-gtwU` | Electric Youth - The Best Thing | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `wDuoOapZ9Z0,_ovdm2yX4MA` | Avicii - Levels | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |
| `zTDeEJyCmNA,j4D1zHPBBQY,tWK8kLIYxF0` | Supermode - Tell Me Why | - |  |  | medium | no (same title+artist+version; ids starting "_" are album-track copies (by design?)) |

## Genre case

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `alb_144f2dac` | Hallucinogen - Twisted | genres | ["Goa Trance"] | ["goa trance"] | high | yes (stored names are lowercase v1 names) |

## Genres: empty song

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `4R3lAiTMpJU` | Derango - Deranged | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |
| `BVAdk9aHL8M` | Astrix - FeeL.S.D | genres | [] | ["full-on psytrance"] | high | yes (album "Eye To Eye" has genres) |
| `HiT3MIh03MU` | Hallucinogen - Alpha Centauri | genres | [] | ["goa trance"] | high | yes (album "Twisted" has genres) |
| `SmByuni4d-E` | Hallucinogen - Shamanix | genres | [] | ["goa trance"] | high | yes (album "Twisted" has genres) |
| `ZViwNRd74mw` | Derango - Lost Theory | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |
| `bAZQ85Yz-No` | Derango - We’re all mad here (RMX) | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |
| `c3DVvRyZCOM` | Derango - All channels open | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |
| `dNvZ_lh4fEQ` | Derango - Masterdamnit | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |
| `e4q2EQAgZAA` | Derango - Made out of Vapour | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |
| `fdT5qkyUNH8` | Derango - Fnatt | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |
| `gWtCg_iXvEg` | Hallucinogen - Solstice | genres | [] | ["goa trance"] | high | yes (album "Twisted" has genres) |
| `ivixgwK0YB4` | Hallucinogen - Angelic Particles RMX | genres | [] | ["goa trance"] | high | yes (album "Twisted" has genres) |
| `xPzzFXhhWEo` | Derango - Confusion is next | genres | [] | ["dark psytrance", "forest psytrance"] | high | yes (album "Tumult" has genres) |

## Genres: song vs album

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `5MpyRhB83OE` | Astrix - Life System | genres | ["psytrance"] | ["full-on psytrance"] | high | yes (album "Eye To Eye" ['full-on psytrance']: parent genre replaced by the album child genre) |
| `Tf2bdHM1oTg` | Hallucinogen - Dark Magus | genres | ["goa trance", "psytrance"] | ["goa trance"] | high | yes (album "Twisted" ['goa trance']: parent genre replaced by the album child genre) |
| `_8zwgFNYjo_` | Antinomy - The Edge | genres | ["psytrance"] | ["progressive psytrance"] | high | yes (album "State of Mind" ['progressive psytrance']: parent genre replaced by the album child genre) |
| `_JT3wI951rO` | Antinomy - Twisted | genres | ["psytrance"] | ["progressive psytrance"] | high | yes (album "State of Mind" ['progressive psytrance']: parent genre replaced by the album child genre) |
| `_RfixlemO5W` | Antinomy - State Of Mind | genres | ["psytrance"] | ["progressive psytrance"] | high | yes (album "State of Mind" ['progressive psytrance']: parent genre replaced by the album child genre) |
| `_S-vwxR35ey` | Antinomy - Signs Of Light | genres | ["psytrance"] | ["progressive psytrance"] | high | yes (album "State of Mind" ['progressive psytrance']: parent genre replaced by the album child genre) |
| `_d-basFfQEi` | Antinomy - Closer | genres | ["psytrance"] | ["progressive psytrance"] | high | yes (album "State of Mind" ['progressive psytrance']: parent genre replaced by the album child genre) |
| `_gntP0EEBfI` | Antinomy - Awake | genres | ["psytrance"] | ["progressive psytrance"] | high | yes (album "State of Mind" ['progressive psytrance']: parent genre replaced by the album child genre) |
| `_o8aZSAFoXo` | Antinomy - Something Different | genres | ["psytrance"] | ["progressive psytrance"] | high | yes (album "State of Mind" ['progressive psytrance']: parent genre replaced by the album child genre) |
| `c0YSdLEy2Mw` | Astrix - Freestyle Cafe | genres | ["psytrance"] | ["full-on psytrance"] | high | yes (album "Eye To Eye" ['full-on psytrance']: parent genre replaced by the album child genre) |
| `n7cewNC40aE` | Astrix - Eye to Eye | genres | ["psytrance", "downtempo"] | ["full-on psytrance", "downtempo"] | high | yes (album "Eye To Eye" ['full-on psytrance']: parent genre replaced by the album child genre) |
| `M3v3R_PlrhI` | Astrix - He.art | genres | ["progressive trance", "full-on psytrance"] | ["progressive psytrance", "full-on psytrance"] | medium | no (album "He.Art" is progressive psytrance) |
| `PgjmrA0_MOc` | Astrix - Shamanic Tales | genres | ["progressive trance", "full-on psytrance"] | ["progressive psytrance", "full-on psytrance"] | medium | no (album "He.Art" is progressive psytrance) |
| `_A5Uc85iHeQ` | Astrix - Alien Turned Human | genres | ["progressive trance", "full-on psytrance"] | ["progressive psytrance", "full-on psytrance"] | medium | no (album "He.Art" is progressive psytrance) |
| `lIuEuJvKos4` | Astrix - Deep Jungle Walk | genres | ["progressive trance", "full-on psytrance"] | ["progressive psytrance", "full-on psytrance"] | medium | no (album "He.Art" is progressive psytrance) |

## Genres: album empty

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `alb_574fb66f` | Various Artists - Retrowave Classics Vol. 1 | genres | [] | ["synthwave"] | medium | no (most common track genres [('synthwave', 12), ('synthpop', 4), ('outrun', 2)]) |

## Album name mismatch

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `_9FRnBZq8c2` | Emil Rottmayer - F.A.D.E | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_A-58krR9eA` | Emil Rottmayer - K.E.Y.S | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_DThMTEvLVK` | Emil Rottmayer - Limit (bonus track) | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_GZQSS3AgfM` | Emil Rottmayer - T.I.M.E (Part 2) | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_Q6_m_CHXN2` | Emil Rottmayer - T.I.M.E (bonus track) | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_WxxiMnpZjs` | Emil Rottmayer - L.I.F.T | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_ZOPSNrLRLT` | Emil Rottmayer - Endura (bonus track) | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_abcmAc11x6` | Emil Rottmayer - W.A.V.E (bonus track) | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_iiCMTESHw8` | Emil Rottmayer - MEGA (bonus track) | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_tfdBrIpYd6` | Emil Rottmayer - AUDIA | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_w_5bteY0Zw` | Emil Rottmayer - S.O.L.O | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_xm-k1U9OBI` | Emil Rottmayer - Distraction | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `_yAACvTZ6Ig` | Emil Rottmayer - Descend | albums | ["Descend - full album"] | ["Descend"] | high | yes (album title plus suffix) |
| `9YuXl-iNe_s` | Astrix & Atomic Pulse - Valirus | albums | ["Eye to Eye"] | ["Eye To Eye"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `M3v3R_PlrhI` | Astrix - He.art | albums | ["He.art"] | ["He.Art"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `Pu-sLqjnn-Y` | Astrix & Atomic Pulse - Side Effect | albums | ["Eye to Eye"] | ["Eye To Eye"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `ZEE8dQw_0Do` | Infected Mushroom - Wider | albums | ["Eye to Eye"] | ["Eye To Eye"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `_A5Uc85iHeQ` | Astrix - Alien Turned Human | albums | ["He.art"] | ["He.Art"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `c0YSdLEy2Mw` | Astrix - Freestyle Cafe | albums | ["Eye to Eye"] | ["Eye To Eye"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `dchVmzol_9g` | Astrix - Sapana (Album Version) | albums | ["He.art"] | ["He.Art"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `lIuEuJvKos4` | Astrix - Deep Jungle Walk | albums | ["He.art"] | ["He.Art"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `n7cewNC40aE` | Astrix - Eye to Eye | albums | ["Eye to Eye"] | ["Eye To Eye"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |
| `zAm1OJ8Lvgw` | Astrix & Tristan - Awake the snake | albums | ["He.art"] | ["He.Art"] | medium | no (case differs from album title (alternatively rename the album); direction is a taste call) |

## Missing field

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `L1z5zf9xLU4` | ? - Прекрасное Далёко | mainArtists | [] | ["4CUS"] | high | yes (rawTitle is "4CUS - Прекрасное Далёко Russian Drum and Bass") |
| `BVAdk9aHL8M` | Astrix - FeeL.S.D | releaseYear |  | 2002 | medium | no (album "Eye To Eye" year) |
| `P6F-KErk7uE` | Astrix, Ace Ventura - Valley of Stevie | releaseYear |  | 2016 | medium | no (album "He.Art" year) |
| `alb_144f2dac` | Hallucinogen - Twisted | type |  | "album" | medium | no (no type; PATCH /albums does not accept type (needs a file edit)) |
| `alb_37c45ebe` | Astrix - Eye To Eye | type |  | "album" | medium | no (no type; PATCH /albums does not accept type (needs a file edit)) |
| `alb_bcfc0db2` | Astrix - He.Art | type |  | "album" | medium | no (no type; PATCH /albums does not accept type (needs a file edit)) |
| `alb_f6860630` | Derango - Tumult | type |  | "album" | medium | no (no type; PATCH /albums does not accept type (needs a file edit)) |
| `ivixgwK0YB4` | Hallucinogen - Angelic Particles RMX | releaseYear |  | 1995 | medium | no (album "Twisted" year) |
| `alb_033bc5a6` | Emil Rottmayer - Descend | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_144f2dac` | Hallucinogen - Twisted | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_262b32da` | Static Movement - Underwater | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_2cd0d2ea` | Static Movement - SiMiN | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_37c45ebe` | Astrix - Eye To Eye | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_574fb66f` | Various Artists - Retrowave Classics Vol. 1 | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_617adbcf` | FM-84 - Atlas | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_680c0d65` | Astral Projection - For All Mankind | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_6f6be204` | Static Movement - Sian | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_8020c8a7` | Immanu-El & Nioka - Into The Woods | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_bcfc0db2` | Astrix - He.Art | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_bd9628ec` | Astral Projection - Trust In Trance 2 | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_c4b0d857` | Robert Parker - Crystal City | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_cdfa5a11` | Antinomy - State of Mind | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_d0f639ad` | Total Eclipse - Delta Aquarids | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_f2b15087` | Astral Projection - Trust in Trance | labels | [] |  | low | no (empty; needs a Discogs lookup) |
| `alb_f6860630` | Derango - Tumult | labels | [] |  | low | no (empty; needs a Discogs lookup) |

## Links

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `-Z0UGGvb4sQ` | Jacques Brel - Amsterdam (Live officiel Les Adieux à l’Olymp | wikipedia_song | "https://www.wikidata.org/wiki/Q64980512" | "https://www.wikidata.org/wiki/Q64980512" | low | no (wikidata link in a wikipedia field: valid per DATA-008, informational) |
| `5R4Zu1nrAYY` | LXST CXNTURY - ODIUM | wikipedia_artist | "https://www.wikidata.org/wiki/Q112967296" | "https://www.wikidata.org/wiki/Q112967296" | low | no (wikidata link in a wikipedia field: valid per DATA-008, informational) |
| `JAET8svJ4yc` | Derango - The poisonous square | wikipedia_artist | "https://www.wikidata.org/wiki/Q5261349" | "https://www.wikidata.org/wiki/Q5261349" | low | no (wikidata link in a wikipedia field: valid per DATA-008, informational) |
| `alb_033bc5a6` | Emil Rottmayer - Descend | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_144f2dac` | Hallucinogen - Twisted | links.youtube |  |  | low | no (no YouTube link) |
| `alb_262b32da` | Static Movement - Underwater | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_2cd0d2ea` | Static Movement - SiMiN | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_4107ae02` | PHUTURE & Various Artists - ACID TRACKS | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_574fb66f` | Various Artists - Retrowave Classics Vol. 1 | links.discogs |  |  | low | no (no Discogs link) |
| `alb_574fb66f` | Various Artists - Retrowave Classics Vol. 1 | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_617adbcf` | FM-84 - Atlas | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_680c0d65` | Astral Projection - For All Mankind | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_6f6be204` | Static Movement - Sian | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_8020c8a7` | Immanu-El & Nioka - Into The Woods | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_bd9628ec` | Astral Projection - Trust In Trance 2 | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_c4b0d857` | Robert Parker - Crystal City | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_cdfa5a11` | Antinomy - State of Mind | links.rateyourmusic |  |  | low | no (no RYM link) |
| `alb_d0f639ad` | Total Eclipse - Delta Aquarids | links.rateyourmusic |  |  | low | no (no RYM link) |
| `cb61AVsxD34` | Motorcycle - As the Rush Comes | wikipedia_artist | "https://www.wikidata.org/wiki/Q62020590" | "https://www.wikidata.org/wiki/Q62020590" | low | no (wikidata link in a wikipedia field: valid per DATA-008, informational) |

## Tags

| id | song/album | field | current | proposed | conf | auto |
|---|---|---|---|---|---|---|
| `23RAOvE8TIU` | ГЛАД ВАЛАКАС - А Я ОПЯТЬ ЗАКУРЮ | tags | "приколы" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `23RAOvE8TIU` | ГЛАД ВАЛАКАС - А Я ОПЯТЬ ЗАКУРЮ | tags | "прикол" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `7RH0RVt6Rm0` | Andain - Beautiful Things | tags | "The Golden Era Anthems (1999–2004)" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `8M8rtF-P5_M` | Sasha - Xpander | tags | "The Golden Era Anthems (1999–2004)" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `EP_Y6bOCTsA` | Mc Valera Boy, Mc Боров, глад валакас - бас Донбасс 1488 (кл | tags | "приколы" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `FcVOsoBIGq0` | BANKS - Change | tags | "deep & sexy podcast" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `H4UkF_l_HY4` | Bedrock - Heaven Scent | tags | "favorite" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `HdR7uf2l7Ac` | Глад Валакас - Лидия | tags | "приколы" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `Jm7h0KjH5-Y` | Chicane - Original Mix (1999) | tags | "The Golden Era Anthems (1999–2004)" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `NvziQdZUqao` | Holden & Thompson - Nothing | tags | "The Golden Era Anthems (1999–2004)" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `QJGyd5IVgEM` | Artenvielfalt Presents Paulina Adler - Stop Breathing | tags | "deep & sexy podcast" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `SU88c0f5-h0` | Nadia Ali, Starkillers, Alex Kenji - Pressure | tags | "favorite" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `TjWBm-rCWWY` | Liquid Soul - Devotion | tags | "nice" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `XzvTvhO2bBs` | Kala - Wrong Button | tags | "nice" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `Y_uyfMU78mI` | GLAD VALAKAS - ПОЖИЛОЙ ПАУК | tags | "приколы" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `_kiTWnmrXPQ` | Delerium - Silence | tags | "The Golden Era Anthems (1999–2004)" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `evPhEkujDxw` | Paul Van Dyk - For An Angel (1998) | tags | "The Golden Era Anthems (1999–2004)" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `fg6ds6sRHU8` | NECRO ORCHESTRA 1993 - Все в очках и все наваленные | tags | "приколы" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `lIuEuJvKos4` | Astrix - Deep Jungle Walk | tags | "favorite" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `soundcloud-134381882` | Steffen Linck - Sticks & Stones | tags | "deep & sexy podcast" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `soundcloud-145343982` | Izzy Bizu - White Tiger | tags | "deep & sexy podcast" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |
| `wE3svJxtND0` | Enjoykin - Не унывайте, пацаны | tags | "приколы" |  | low | no (free tag (genre-like or personal); keep unless Alex wants cleanup) |

## How to apply (API)

- Songs: `PATCH /songs/{id}` (X-API-Token, owner) with `title`, `mainArtists`, `featuredArtists`, `genres` (bare lowercase names), `albums` (list of titles), `releaseYear`, `version` (`{type,name,artists,releaseYear}`). Patch entries with field `title+version` carry both keys.
- Albums: `PATCH /albums/{id}` accepts only `title, artist, year, genres, labels, rymUrl, links`. `type` is NOT patchable (needs a data-file edit).
- `POST /albums/{id}/genres-to-songs` with `{overwrite:false}` copies album genres to songs (alternative for the empty-genre items).
