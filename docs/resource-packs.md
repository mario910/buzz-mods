# Resource packs

[Home](../README.md) · [First mod](authoring.md) · [Inside Classic Rounds](../mods/classic-rounds/README.md)

For API 5 local conversions, see the [SDK](../sdk/README.md) and [Character Roster](../mods/character-roster). Distribute the converter as a .buzzmod and let players generate a separate .buzzresources with Studio. The sections below cover resources bundled directly with a mod.

Choose the consumer before preparing the files. A `.buzzmod` is a container. Its manifest and the code requesting its data determine what the runtime can use.

| Goal | Format | Activation |
| --- | --- | --- |
| A reusable scene, sprites or sound effects for your own round | API 4 `roundLibrary` | Load the library from the round and call its functions |
| A local replacement for a supported disc archive | API 2 `assets` | Enable and restart the desktop game |
| Optional Quiz TV or classic round media tied to an EDAT | Studio-generated API 1 media mod | Install with the matching pack and language |
| Extra Globetrotter travel music and speech | Dedicated `buzz.globetrotter.audio` package | Import locally with Studio and restart |
| New intro discs or the default announcer | A build of the default Classic Rounds library | See the [atlas and voice index](../mods/classic-rounds/README.md#disc-atlas-and-voice-slots) |

## 1. A resource library you can build now

The [marker example](../examples/marker) has a Lua function, a three-rectangle sprite and a manifest. Run this from the repository root with Python 3.10+.

```sh
python examples/make_marker.py
python -m zipfile -l local/Marker.buzzmod
```

The [example builder](../examples/make_marker.py) stages the source in a temporary directory, synthesizes an 880 Hz chime, builds `effects.bin` and packages the four files. The source folder alone is intentionally missing the generated bank. Move the previous output before rerunning. Install the result from Mods or with `BuzzQuestionStudio --mods install --runtime runtime --file local/Marker.buzzmod`.

The library does not add a menu item to the game's round selector. To use it from an existing **round launcher**, declare `"requires": ["example.marker"]` in the consuming mod and load it once in the round's Lua environment.

```lua
IncludeScript("@buzz-port/rounds", "example.marker")
if type(ExampleMarker) == "function" then
    ExampleMarker("sound")     -- once when entering
    ExampleMarker("draw")      -- refresh inside the round's update loop
    -- On exit, including a skipped intro or cancelled round:
    ExampleMarker("hide")
end
```

Move the three calls to the appropriate points in your own lifecycle. Calling them consecutively hides the sprite immediately. For a new mode, follow [round registration](authoring.md#rounds-and-registration). For a different mod ID change the manifest, dependency and the local `id` in [marker.lua](../examples/marker/scripts/marker.lua).

## Scene records

Declare `"resources": ["scene.txt"]` and put the file at the archive root. The following self-contained example draws a flag-like symbol with two colored stripes when sprite 1 is requested.

```text
r 1 -12 -8 24 8 ffffff
r 1 -12 0 24 8 dc143c
```

Use UTF-8 without a BOM, one record per line, decimal coordinates with a dot, hexadecimal RGB without a leading hash. Keep comments outside the file. The loader rejects unknown records. Limits are 8 MiB and 250,000 records. Each XYZ vector must have length at most four.

| Line | Interpretation | Constraints |
| --- | --- | --- |
| `v x y z` | Append a vertex | Up to 65,536. First index is zero. |
| `f i j k group RRGGBB` | Colored triangle in a tint group | Reference existing vertex indices. Up to 16,000 faces. |
| `l x1 y1 z1 x2 y2 z2 RRGGBB alpha` | 3D segment | Alpha 0–255. Up to 4,096 segments. |
| `p id x y z key` | Named anchor and travel audio key | Unique ID 1–65,535. Key is one token up to 31 bytes. |
| `a id localized name` | Exact lookup alias, including spaces | Declare the anchor first. Up to 512 bytes. Last duplicate wins. |
| `r group x y width height RRGGBB` | Rectangle in a 2D sprite | Integer positions −4096…4096. Dimensions 1…4096. Up to 2,048 rectangles per group. |

For a globe, keep country IDs consistent between faces, anchors and sprite groups. An anchor key alone does not populate the alias table. For example, `p 1 0 0 1 PL` followed by `a 1 Polska` and `a 1 Poland` lets both names resolve to the same point. Add `a 1 PL` if callers also pass the code.

### Drawing a frame

Call `IncludeScript("@buzz-port/scene", libraryId, operation, ...)`. A screen-space frame uses a 1280 × 720 reference canvas, origin at its center, positive Y down. Use numeric RGB literals like `0x47e4ca` in Lua. The text file uses bare hex digits.

| Operation | Arguments in order |
| --- | --- |
| `anchor` | Exact name. Returns ID, x, y, z. ID zero means missing. |
| `begin` | No arguments. Skip drawing if this returns false. |
| `circle` | x, y, radius, RGB, alpha, stroke width. Zero fills. |
| `line` | x1, y1, x2, y2, RGB, alpha, width |
| `triangle` | x1, y1, x2, y2, x3, y3, RGB, alpha |
| `shade` | y, fade height, RGB, alpha |
| `sprite` | group, x, y, scale |
| `tint` | face group, RGB. Issue before the mesh. |
| `mesh` | x, y, scale, four XYZ triples for right, up, front and light, then light intensity |
| `show` | Publish the current frame. Up to 512 drawing commands. |
| `hide` | Clear this owner's pending and displayed frame. |

Refresh before the two-second expiry. A scene has one published frame, so coordinate writers and group your operations between `begin` and `show`. Keep game logic independent of overlay availability. The [scene reader](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/port/mod_scene.h) caches meshes for the session.

## Effects bank

Put your own `bell.wav` and other cues in a clean folder. Use uncompressed PCM16 WAV, one or two channels, 8,000–48,000 Hz. The tool takes the stem as the key. It accepts 1–31 ASCII letters, digits, underscores or hyphens. It rewrites the WAV header without metadata and preserves the sample data.

```sh
python modkit.py effects my-wavs my-library/effects.bin
python modkit.py pack my-library local/MyLibrary.buzzmod
```

Declare `effects.bin` in `resources`. Play once per event with `IncludeScript("@buzz-port/audio", "author.library", "effect", "bell")`. Use your actual library ID. The effect channel has a single pending clip, so avoid retriggering it on every frame.

### BGT1 byte layout

| Relative offset | Bytes | Value |
| --- | ---: | --- |
| File start | 4 | ASCII `BGT1` |
| Entry +0 | 32 | Nonempty cue key, NUL-padded. Byte 31 must be zero. |
| Entry +32 | 4 | Unsigned little-endian size of the complete WAV including header |
| Entry +36 | size | Canonical 44-byte WAV header followed by interleaved little-endian signed PCM16 |

Repeat entries until EOF without alignment bytes or a count field. Each WAV must be larger than 44 bytes and at most 4 MiB. Maximum 1,024 unique keys and 64 MiB total including the header. The [mixer](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/port/mod_audio.h) rejects the whole bank on malformed records. It expects `RIFF`, `WAVEfmt ` with a 16-byte PCM format block and `data` at byte 36. A metadata chunk inserted before the samples can silence every effect.

## 2. Local archive overlays

Use this layout for an API 2 desktop overlay. Keep it outside the official `mods/` catalog.

```text
local/roster/
  manifest.json
  assets/
    GLOBAL.PAK
```

```json
{
  "apiVersion": 2,
  "id": "example.roster",
  "type": "assets",
  "name": "Local roster",
  "language": "all",
  "version": "1.0.0"
}
```

1. Prepare a complete replacement PAK locally against the installed game's revision. This repository does not include retail PAKs or a PAK editor.
2. Place one or more complete archives directly under `assets/`. Supported names are `GLOBAL.PAK`, `GLOBALSCRIPTS.PAK` and `CHRSND00.PAK` through `CHRSND99.PAK`. Keep each below 512 MiB and their sum within 1 GiB. Keep unrelated files out of the package.
3. Run `python modkit.py pack local/roster local/Roster.buzzmod`. Inspect the member list with `python -m zipfile -l local/Roster.buzzmod`. The packer wraps files, it does not validate game archive contents.
4. Install from a local file, enable, restart and test with other overlays disabled. Re-enable them individually. Keep complete game archives local.

The desktop host mounts replacements read-only. Competing snapshots use the original disc archive as the common base. Identical changes and disjoint edits can merge. Conflicting binary changes or overlapping text edits can block the providers and their dependents. Consult [overlay conflict rules](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/docs/mods.md#combining-multiple-replacements). Loose PNGs, a folder of WAVs or a recipe alone cannot replace a game archive.

## 3. Optional resources for a question pack

Use Question Studio for this route. Start with a project containing the corresponding round questions, a matching Quiz World template and your own local media source. Enable original round media and separate optional audio/video mods in the build dialog. The CLI equivalents are `--split-mods` with `--quiztv-round-media --quiztv PATH` or `--classic-round-media --classic-source PATH`.

For an older, unsplit Studio EDAT with a mixed game plan, use a fresh output folder and the original game filename.

```sh
BuzzQuestionStudio --mods split --file POLPACK0150.edat --language pl --out local/export
```

Studio writes an EDAT under `PACK0150/` and any extracted packages under `mods/`. Inspect `BUZZ/dependencies.json` inside the split EDAT. It records `language`, `optional` and `requires`. The recognized media providers are `buzz.quiz-tv.media` and `buzz.classic-rounds.media`. Their `media/local/` entries map to the language slot and `media/Global/` entries to shared assets. Use the original unsplit file or project for another conversion. Reinstall the pack with the matching optional media and compare with the fallback presentation.

For Globetrotter, use the separate **Import audio** action or `BuzzQuestionStudio --mods globe-audio --runtime runtime --file MyMegaQuiz.iso` with your local supported disc. The dedicated provider installs `travel.bin`. Music uses the destination key, speech selects from keys under `locale/event/`. The `speaking` query checks the speech channel and `stop` stops the channels. Keep this bank out of public releases.

Desktop extension scripts require Recomp. For standard Quiz World questions in a console export, use **PKG · Convert without mods** in Studio. See the [Studio export guide](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/docs/question-studio.md#ps3-package-exchange).
