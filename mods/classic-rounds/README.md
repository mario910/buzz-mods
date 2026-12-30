# Classic Rounds · file format and maintenance

[Install a release](https://github.com/mario910/buzz-mods/releases/latest/download/ClassicRounds.buzzmod) · [Build a mod](../../docs/authoring.md) · [Create resources](../../docs/resource-packs.md) · [Po polsku](../../docs/pl.md)

This directory is the source of one API 4 `roundLibrary`, `buzz.classic-expansion`. The numbers below describe mod 1.4.0. From the repository root run `python modkit.py inspect-classic` to print the actual atlas offsets, cue numbers, scene counts and audio durations in your checkout.

## What loads what

| File | Consumer and role |
| --- | --- |
| [manifest.json](manifest.json) | Question Studio validates the package and writes an installed index called `info`. Lists of discs and reactions assign numeric slots. |
| [rounds.lua](rounds.lua) | The pack's launcher loads this entry into its Lua environment. It lists the [Lua files](scripts) in execution order. See [how includes work](../../docs/api4.md#how-includes-work). |
| [scene.txt](scene.txt) | The scene reader builds the Globetrotter globe, routes, country lookups and flag sprites. |
| [effects.bin](effects.bin) | The audio mixer plays named PCM cues from this BGT1 bank. |
| [discs.bc1](discs.bc1) | Thirteen raw texture faces for the game's animated disc. |
| [clips.tsv](clips.tsv) | Headerless UTF-8 table. Each row points into the adjacent voice bank. |
| [rounds.adpcm](rounds.adpcm) | Concatenated speech for the round intros and reactions, with no container header. |
| [NOTICE.txt](NOTICE.txt) | Licensing and attribution for code, speech, map data, destination names and flags. Keep with redistributions. |

Both builders exclude this README from the archive. There are no playable quiz questions in this directory. Studio builds the EDAT with question tables, launcher scripts, translated round titles, pack-specific data and registration. The installed library supplies the runtime behavior. Installing it alone does not retrofit a new game plan into an existing vanilla pack.

## From manifest to a running round

1. Studio checks the ID, version, API, global language and Lua entry. It installs the archive plus the runtime files under `runtime/mods/buzz.classic-expansion/`. Edit the source and reinstall. The runtime index is generated.
2. `provides` names the thirteen supported types. The reserved Classic Rounds ID requires a matching set of types and disc faces, a scene, effects and either both voice files or neither. `presentation.legacyDefault` is reserved for this provider. Give independent libraries new IDs and omit this switch.
3. `packFiles` contains 50 lowercase basenames used to route pack-specific .clu, .rsf and .sdi reads. They are lookup keys, so do not add empty files with these names. `resources` declares the scene, effects and atlas. Studio also publishes the two optional voice files by their recognized names when present.
4. A pack guard tests availability with `IncludeScript('@buzz-port/mod','buzz.classic-expansion')`. A launcher calls `IncludeScript('@buzz-port/rounds','buzz.classic-expansion')` and uses the functions it defines. Search the Lua entry for `startScript`, `RunIteration` and `restoreStage`. The library include runs for each call and has no success return value.
5. The game freezes mod activation at startup. Restart between installations. For script traces set `BUZZ_TRACE_ROUNDS=1`. For speech selection set `BUZZ_ROUND_TRACE=1`. These are different switches.

| Editing goal | Find under [scripts/](scripts) | Also check |
| --- | --- | --- |
| Intro, theme or title | `playBumper` | Disc slot and localized title from the pack |
| Picture answers and stealing | `pictureQuiz`, `stealPoints` | Answer sheet and player count |
| Globe and flight | `drawWorld`, `globe`, `travel` | Scene anchors, flags and optional travel audio |
| Globetrotter or Rollover question | `loadDeck`, `startCardMedia`, `choiceTurn` | Pack-local image, movie and music IDs |
| Virus or Picture Perfect | `chooseVirusTarget`, `virusTurn`, `tileTurn` | Reveal frames from the question pack |

## Disc atlas and voice slots

**Use the order in `presentation.discs`, not the order in `provides` or the physical order of TSV rows.** Each 512 × 512 BC1 face is 128 × 128 blocks of eight bytes each. The file has no DDS header, mip chain or padding between faces. Traverse blocks left to right, then top to bottom. Each block contains two little-endian RGB565 endpoints and four bytes of two-bit pixel selectors. The generator writes the white endpoint first. The game owns lighting, bevel and motion. The localized title is separate from the icon.

| Intro ID | Disc key | First byte |
| ---: | --- | ---: |
| 1 | TopRank | 0 |
| 2 | FactOrFiction | 131072 |
| 3 | HigherLower | 262144 |
| 4 | AllThatApply | 393216 |
| 5 | PointStealer | 524288 |
| 6 | Globetrotter | 655360 |
| 7 | Rollover | 786432 |
| 8 | Virus | 917504 |
| 9 | PicturePerfect | 1048576 |
| 10 | TuneWarp | 1179648 |
| 11 | WatchIt | 1310720 |
| 12 | NameThatTune | 1441792 |
| 13 | NameThatArtist | 1572864 |

Total size is 1,703,936 bytes. An intro ID `i` uses byte range `[(i-1)*131072, i*131072)`. To replace just one face, export a single raw BC1 surface of exactly that size and replace that range in a working copy. A PNG or an entire DDS file will not work there.

Reaction ID is `13 + one-based position in presentation.reactions`. The caller supplies an event key. The bridge can play a matching effect and a spoken cue for the same event.

| ID | Key | ID | Key |
| ---: | --- | ---: | --- |
| 14 | good | 22 | grow |
| 15 | perfect | 23 | pot |
| 16 | miss | 24 | virus |
| 17 | close | 25 | cured |
| 18 | steal | 26 | tiles |
| 19 | rival | 27 | solved |
| 20 | where | 28 | last |
| 21 | next | 29 | order |
| 30 | right | 33 | everyone |
| 31 | correct | 34 | noPoints |
| 32 | points | | |

In the four music rounds and Globetrotter, the host cycles through four
positive reactions and two each for unanimous correct answers and misses.
Every third consecutive result of the same kind gets a silent beat.
The starting position depends on the round, so selecting a line leaves the
question shuffle untouched. Other rounds keep outcome-specific cues.
For example, a perfect sequence by one player in Top Rank does not mean
everyone got it right.

## Voice index and raw audio

`clips.tsv` uses five columns separated by literal tabs, with no header or quoting.

```text
cs	1	0	43200	Žebříček
cs	2	43200	37440	Pravda, nebo lež
```

| Column | Meaning |
| --- | --- |
| 1 | Content locale, including region where needed, e.g. `pt-BR`. This is independent of the Mods menu language. |
| 2 | Positive integer slot from the tables above. The generic reader accepts 1–255. |
| 3 | Absolute byte offset in `rounds.adpcm`, starting at zero. |
| 4 | Encoded byte length from 1 through 72,000. |
| 5 | Title for older launchers. Reactions can have an empty title. Preserve the final tab even then. |

The current index has 338 intros and 546 reactions, totaling 884 entries for 26 locales. The bank contains 26,503,253 bytes. The mixer reads raw mono 24 kHz IMA ADPCM, **high nibble first**, two samples per byte. Reset predictor and step index to zero for each clip. Duration in seconds is `bytes / 12000`, so the first entry lasts 3.6 seconds. A WAV file containing block-based IMA ADPCM is incompatible.

To replace audio, encode your own permitted recording with that layout. Keep the existing locale, slot and title. Append each encoded clip to a fresh bank in TSV order, writing the current output length as its offset and the clip size as its length. Replace the pair together. Any gap, overlap, truncated entry or leftover audio invalidates the bank. Limits are 4,096 rows and 64 MiB. Keep each locale/slot pair unique. To omit speech entirely, remove **both** files from a staging copy.

Exact locale wins over the base language. Older launchers without a locale can match a unique title. A reaction can be suppressed during another line or within its 24-second per-cue cooldown. Check the `voice` switch, restart after changing it and check whether an intro movie already supplies audio.

## Question history

Studio assigns a string field named `history` to a card. It matches the
native speech ID, including on alternate routes such as generated Tune Warp
cards. Keep it as a decimal string to preserve all ten digits. The recomp
tracks play counts for the current local game across Lua environments.
`loadDeck` shuffles the least played eligible cards, and `takeCard` records
the actual selection. A native cache placeholder is never a player choice.
Older packs and hosts without shared history still use the local shuffle.
Rebuild the EDAT in matching Question Studio to enable shared history.

## Music rounds in 1.4.0

[Music gameplay](scripts/rounds/music.lua) uses the four-button answer cards and
score panels shared with the other rounds. A correct answer earns 200 points.
Question Studio exports the warped audio for Tune Warp separately from the clean
recording used by Name That Tune and Name That Artist. Watch It selects questions
with the same movie stem from the current subject, plays that movie once and
keeps it off the answer screen. Supply six questions per movie for a full round.

Use a matching Question Studio build to import a local Ultimate Music Quiz PS3
disc or attach your own clips. No songs, videos or disc questions ship in the mod.

## Globetrotter and sound effects

There are 10,654 vertices, 9,791 faces, 1,380 grid segments, 178 anchors, 7,458 alias records and 36,875 sprite rectangles in this version. Anchor IDs tie the mesh groups to destination names and flag sprites. The textual format, command parameters and constraints are in [Resource packs](../../docs/resource-packs.md#scene-records).

The seven effect keys are `takeoff`, `arrival`, `penalty`, `steal`, `pot`, `tile` and `solved`. They use 48 kHz mono PCM16. Flight music and destination speech can come from the separate local `buzz.globetrotter.audio` provider. A missing optional bank does not mean `effects.bin` is corrupt.

## Regenerating resources

The generators below are in the [Recomp repository at the integration commit](https://github.com/mario910/buzz-quizworld-recomp/tree/ae9e94ade5ecd4590d5739243ac08dcf7e38a644/tools/questions). Work in a disposable checkout of **that repository**, from its root. They overwrite files under its `mods/classic-rounds/`. Copy only reviewed outputs back here.

```sh
python tools/questions/build_round_sounds.py
c++ -std=c++17 tools/questions/build_round_discs.cpp -o build_round_discs
./build_round_discs
python tools/questions/build_globe.py path/to/ne_110m_admin_0_countries.zip path/to/flag-icons/flags/4x3
```

The sound generator uses Python's standard library. The atlas generator needs a C++17 compiler. The scene generator expects Natural Earth Admin 0 at 1:110m, flag-icons 7.3.2 and Python packages pyshp 2.3, mapbox-earcut, numpy, Babel, resvg-py and Pillow. Use the actual SVG directory. Missing flags produce missing sprites. See [NOTICE.txt](NOTICE.txt) for upstream credits. These commands do not synthesize the spoken lines. The finished voice bank ships here.

After changing resources, run `python modkit.py inspect-classic`, then `python modkit.py pack mods/classic-rounds local/ClassicTest.buzzmod`. Inspect the package in an isolated runtime. It shares the official ID and can replace your installed library. Retest a full round and return to the menu. A modified bank must retain its own license and credits.

## Reference readers

[Studio validation and publication](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/studio/src/mods.cpp) · [Disc and reaction routing](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/port/frontend_policy.cpp) · [Voice decoder](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/port/round_voice.cpp) · [Round pack builder](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/studio/src/pack_builder.cpp)
