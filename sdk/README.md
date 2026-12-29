# Buzz Mod SDK — API 6

## Studio WebAssembly in API 6

Set `apiVersion` to 6 and declare `studio.entry` as in API 5. During the build callback Lua can call `local bytes = Studio.wasm("studio/convert.wasm", input)`. Keep disc access, UI, archive selection and output validation in Lua. The game loads the resulting resource pack and never executes the converter.

Studio runs a fresh WAMR interpreter instance per call. Export only memory and `buzz_run(i32 size) -> i64`. Input begins at byte 1048576. Reserve all space below that for static data and stack. Return the nonzero output offset in the high 32 bits and the byte count in the low 32 bits. Studio copies the result before discarding the instance. Use the SDK helpers `buzz::input()`, `BUZZ_RUN` and `buzz::result(pointer, length)`.

Use freestanding wasm32 without imports, start section, WASI, bulk memory, threads or SIMD. Declare maximum memory up to 64 MiB. Modules are limited to 4 MiB, inputs to 24 MiB and outputs to 32 MiB. Budget for 200 million instructions per invocation and 512 calls per build. The 120 second build deadline is checked between calls and in Lua. This is an in-process interpreter. Install tools from trusted authors.

`Studio.inflateRaw(block)` and `Studio.deflateRaw(block)` operate on a single raw DEFLATE stream during an API 6 build. Use blocks up to 65536 bytes. Store incompressible data verbatim if the compressed representation exceeds the input limit.

### Build from a checkout or unpacked SDK

```sh
python -m pip install ziglang==0.14.1
python sdk/buzzmod.py build examples/api6-wasm --out Upper.buzzmod
python sdk/buzzmod.py build mods/character-roster --out CharacterRoster.buzzmod
```

Alternatively set BUZZ_ZIG to a Zig 0.14.1 executable. Place each independent C++17 translation unit in wasm/name.cpp. Include buzz.h and use local headers for shared code. The SDK builds studio/name.wasm when packaging. Source files stay in Git and the SDK zip. The release workflow compiles both the example and the roster on each PR and release. End users need only Studio and the built mod.

In Character Roster Expansion, studio/disc.lua orchestrates conversion, studio/textures.lua rebuilds texture pages using studio/materials.lua, wasm/convert.cpp converts geometry and motion, and studio/patch.lua updates both game script archives. For Ultimate Music Quiz, wasm/music.h converts the ES02 skeleton, mesh, materials and portrait camera. studio/music.lua maps animations, props and shared textures. wasm/bomb.cpp samples EA03 motion, retargets the skeleton and solves the hand positions for Pass the Bomb. studio/speech.lua registers voice variations. Use verify_music.py with a locally generated five-character resource pack.

Use Python 3.10+ and a matching desktop Question Studio. Set BUZZ_STUDIO to the full executable path, or pass --studio. A packaged SDK contains the examples beside this folder. Set the Lua Language Server workspace.library option to the absolute path of sdk/library. Keep guest scripts compatible with Lua 5.1 and Studio tools compatible with Lua 5.4.

```powershell
$env:BUZZ_STUDIO = 'D:\Buzz\BuzzQuestionStudio.exe'
python sdk/buzzmod.py init local/my.party --type frontend
python sdk/buzzmod.py validate local/my.party
python sdk/buzzmod.py build local/my.party --out local/Party.buzzmod
python sdk/buzzmod.py test local/my.party
python sdk/buzzmod.py install local/my.party --runtime D:\Buzz\recompdata\game\runtime
python sdk/buzzmod.py watch local/my.party --runtime D:\Buzz\recompdata\game\runtime
```

The other starter types are gameplay and assets. Validate checks paths, IDs and entry points. Test installs into an isolated temporary runtime and asks Studio to discover a tool if present. It does not execute guest code or play the game. Install and watch update the selected runtime. Watch reinstalls changed source files, with activation at the next game launch. Stop watch with Ctrl+C. Build replaces its output file. Keep generated files outside the source directory.

## Studio tools

See examples/api5-questions for a complete importer. A Studio-only manifest has type studio, studio.entry and studio.output set to questions or text. Studio tools stay available without an enabled game component. For an asset provider set type assets and declare resources with an id, positive schema number, optional target title ID and required archive names. The optional target requires the corresponding prepared update. Gameplay, frontend and roundLibrary packages can also declare resources and studio.entry. API 5 round libraries use bundledResources for the list of built-in presentation files. API 4 libraries retain the original resources array.

```powershell
python sdk/buzzmod.py resources examples/api5-questions --runtime D:\Buzz\recompdata\game\runtime --input "input=D:\example.tsv" --out D:\sample.buzz.json
```

Resources installs the tool and exports its output. Install exported .buzzresources separately in Mods. Question tools produce projects, text tools produce .txt files. Scripts return Studio.tools.register with a sources array and build callback. Each field has an id, label and kind. Provide localized captions under translations[locale][id]. Options use a pipe-separated list, and localized display labels use lowercase option IDs. Text, check and choice return strings, with check values 1 or 0. File and disc inputs return opaque handles. Inputs without a value or default are nil. A choice defaults to its first option and a checkbox to 0. Discovery runs only on explicit request. Only the build callback has access to selected data.

| Function | Contract |
|---|---|
| Studio.include(path) | Load a text module inside studio/ from this package |
| Studio.file(handle[, digest]) | Read up to 512 MiB, optionally requiring SHA-256 |
| Studio.read(handle, archive, member) | Read one entry from a selected game ISO or extracted PARAM.SFO, returning nil on failure |
| Studio.members(handle, archive) | List member names |
| Studio.write(archive, member, bytes) | Add or replace one member of a supported overlay |
| Studio.question(text, answers, index, language, topic) | Append four text answers, correct index 1 through 4, one language per project |
| Studio.print(text) | Append text to a text tool output |
| Studio.json, Studio.sha1, Studio.inflate | Read a JSON document, compute a hex digest, inflate a Qt length-prefixed zlib block |

Use game for the installed game and previous for the current installed generation. During a build, Studio.hasPrevious indicates that an installation record exists. Reading previous fails on a damaged or incompatible generation, so a tool can offer an explicit clean rebuild without reading it. CLI fields use the same choice and checkbox defaults as the form. Supply strings for all inputs and 0 or 1 for checkboxes. File and disc inputs require explicit selection. The game archive allowlist is GLOBAL.PAK, GLOBALSCRIPTS.PAK, CHRSNDnn.PAK and the regional keys listed by EDITIONS in buzzmod.py. Set resources.target to `quizworld` to bind a pack to the detected game. API 6 exposes `Studio.game.title`, `Studio.game.updated` and `Studio.game.languages` when the game is recognized. For 1.00 use LANG.PAK and LANGSCRIPTS.PAK. For 1.02 use TITLE_LANG.EDAT and TITLE_LANGSCRIPTS.SDAT. Requiring GLOBALSCRIPTS.PAK also requires TITLE_GLOBALSCRIPTS.SDAT on 1.02. Studio stages sparse ZIPs with a resource contract, inventory and digests. The desktop game merges them against its own disc and update. Missing members in sparse patches mean unchanged. Complete legacy replacements retain their stricter checks.

Build scripts run with a restricted set of Lua libraries, allocation and instruction budgets, and a separate process when launched by the GUI. There is no shell, arbitrary file API, network API or native module loading. Treat installed code and prepared resources as trusted inputs. In particular, guest Lua and replacement game scripts are executable content. Do not distribute proprietary game data.

## Game extensions

API 4 declaration and hook rules still apply. Use frontend.home for a loaded home-menu table. See examples/api5-menu for a tested shortcut. Register an id and label inside this handler and supply either onSelect or a pair of existing 4P and 8P game plans via Buzz.playlists.plan. Registering the same id again updates the existing item. The menu will call your callback outside the registration handler.

* Buzz.players.list returns active one-based seats. Buzz.input.pressed and Buzz.input.edges use a seat and a native button index from 0 through 4. Retain the function returned by edges for each input loop.
* Buzz.scoring.total and award use the game's own score functions. Buzz.timers.start, update and stop use the native timer. Advance time from the round loop.
* Buzz.questions.current returns text and answers. Buzz.questions.filter accepts a list and a predicate. Buzz.ui.question, withdraw and result operate on native answer bars and contestant faces.
* Buzz.settings.get reads a declared menu toggle. Buzz.settings.choice registers options for a declared state key. Buzz.storage.get, set, is and reset persist declared state tokens of up to 60 ASCII letters, digits, dot, underscore or hyphen.
* Buzz.rounds.start invokes a registered round library. Buzz.scene.draw, Buzz.audio.play, Buzz.animation.play, Buzz.animation.duration and Buzz.host.reaction forward to existing guest services. Their underlying assets, scene resources and retail scripts must be loaded first.

## Simulate and debug trusted local scripts

Install the optional Lua 5.1 runtime with `python -m pip install lupa==2.9`. The simulator executes code with local process access. Only use it with your own trusted code. It stages the mod through Studio in a temporary runtime, runs the generated guest wrapper and supplies fixtures for buttons, seats, timers, scores, menus and calls to guest services. Unknown game functions require more fixtures. Rendered frames, real timing and audio still need a game run.

```powershell
python sdk/buzzmod.py simulate examples/api5-menu --event frontend.home --players 8
python sdk/buzzmod.py debug examples/api5-menu --list
python sdk/buzzmod.py watch examples/api5-menu --event frontend.home
```

The example in examples/api5-round isolates a scoring rule from the full round loop. With PowerShell 7.3+ run the following command to test two contestants with different buttons.

```powershell
python sdk/buzzmod.py simulate examples/api5-round --players 2 --event BuzzStartRound --context '{"args":[100,2],"buttons":[2,1]}' --expect '{"value":1}'
```

Use --event with the registered event, a hook such as modifyReturn:BuzzPie.points or BuzzStartRound. Supply a JSON object with --context including args, results, buttons, question or answers. Use --expect with a JSON object to check output keys. Lua tables become JSON objects with one-based numeric keys represented as strings. Debug traces generated lines by default. Use --line N to break at a generated line, inspect locals and step with Enter. Press c to continue or q to stop. Watch with --event repeats the simulation on edits in isolation.

For live round iteration, set the game process environment variable BUZZ_DEV_ROUND to the exact installed round library ID before launching. Run watch with --runtime and without --event. Each explicit library request in the game reads the updated rounds.lua into a reusable buffer. Start a new round to pick up the change. The active Lua call, registration metadata, assets, frontend hooks and compiled plans are not replaced in place. Restart after changing those. Remove BUZZ_DEV_ROUND after development.

## Question editor

`python sdk/buzzmod.py edit examples/api5-questions --out timed.buzz.json` opens a Tk editor for the source directory's question.json schema. Select an existing row or create one. Save updates the selected project, including its primary-language translation. If Studio changes the project while the SDK editor is open, the editor refuses to overwrite the changed file. Reopen the project before saving more edits. The example uses integer, text and choice fields. It can also edit rows generated by the TSV tool. Multiple-answer rows belong in Studio.

Studio.question accepts a sixth options table with type, fields (a JSON object encoded as a string) and an optional answer mask using bits 1, 2, 4 and 8. The project keeps the custom data under mod_question. The four standard answers and correct index are the portable projection. Custom metadata stays in the project and needs a matching converter for bespoke game semantics. A schema alone does not define a new playable round.

### Optional API 6 disc gallery

An asset tool can provide a Lua `preview(inputs)` callback alongside `build(inputs)`. Declare one text source with `gallery="1"`, disc sources with pipe-separated `titles` (PS3 title IDs) and optional `match` (a title fragment), and optionally one choice source. Studio checks exact IDs first, then compares normalized titles. The importer must still validate archive content. Older clients display the ordinary source form.

```lua
sources = {
    {id="disc", kind="disc", label="Disc", titles="BCES00001|BCES00002", match="Example"},
    {id="selection", kind="text", label="Names", gallery="1"}
},
preview = function(inputs)
    Studio.item("Example", inputs.disc ~= nil, false, nil, "Example")
end
```

Preview runs in a separate worker on open and when sources change. It receives opaque handles like build. Use `Studio.item(id, available, installed, rgba, sourceLabel)` up to 128 times. IDs are unique ASCII letters, digits, underscores or hyphens, 1–48 characters. Optional pixels are 64×64 RGBA8 in row order, generated locally. A missing thumbnail can be nil. Resource writes are disabled. The selection reaches build as comma-separated IDs. The UI requires a nonempty selection.

Provide translations for hint, addiso, clear, all, none, selected, installed, needdisc and unsupported. Choice options use lowercase option keys and optional keys suffixed with _help. See the character-roster manifest.

During build, guard `if Studio.progress then Studio.progress(label, done, total) end` for older clients. Report completed work in 0..total with a positive total up to 100000. The worker accepts up to 4096 events on stderr. JSON results stay on stdout. Studio installs from temporary storage or exports the file on request.

### Cross-edition resource import

For a `quizworld` resource target, set `studio.retarget` to true to opt in. When another edition's pack matches the installed provider and schema, Studio verifies it and runs the installed build callback with default inputs and `Studio.retarget` set to true. Read the incoming files via `previous`, rebuild against `Studio.game` and fail if required data is missing. The converted pack must pass the destination checks before activation. Only use this option if the tool can rebuild without additional input files.
