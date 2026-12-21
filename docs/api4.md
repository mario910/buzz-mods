# API 4 · Lua registration and file layout

[Author guide](authoring.md) · [Gameplay packages](gameplay.md) · [Resources](resource-packs.md) · [Polski](pl.md)

Use a matching API 4 game build and Question Studio. The game still loads API 1–3 packages. Older installers cannot process API 4. Keep an older release available for players using those installers.

## A complete gameplay mod

Copy [No Answer](../mods/no-answer) to experiment, or create the three files below. This example doubles the award calculated by [Pie Fight Scoring](../mods/pie-scoring) and logs round initialization. Disable Extended Rounds and Double Pie Fight Points before testing. The former also owns `round.support` and the latter would multiply the award again.

**manifest.json**

```json
{
  "apiVersion": 4,
  "id": "example.training",
  "version": "1.0.0",
  "name": "Training",
  "type": "gameplay",
  "language": "all",
  "requires": [{"id":"buzz.examples.pie-scoring","minVersion":"1.3.0"}],
  "entry": "scripts/init.lua"
}
```

**scripts/init.lua**

```lua
Buzz.include("scripts/score/award.lua")
Buzz.on("round.support", function(context)
    Buzz.log("loaded/" .. context.round)
end)
```

**scripts/score/award.lua**

```lua
Buzz.hook.modifyReturn("BuzzPie.points", function(context)
    local award = context.results[1]
    if type(award) == "number" then return {award * 2} end
end)
```

With those files under `local/training`, build and install them after the dependency.

```sh
python modkit.py pack local/training local/Training.buzzmod
BuzzQuestionStudio --mods install --runtime runtime --file local/Training.buzzmod
BuzzQuestionStudio --mods list --runtime runtime
```

Restart the game. Check the load order in Mods. Look for `round.support` and `modifyReturn:BuzzPie.points`. Disable the training package before restoring Extended Rounds.

## How includes work

`Buzz.include("scripts/path.lua")` is a source directive. Studio inserts that file at this exact point while building the installed Lua chunk. The archive retains the original files. No directory search, operating system Lua loader or network access is involved.

- Write one include per line. Use a quoted path from the archive root, including the `.lua` suffix. Match case. Only ASCII letters, digits, underscores and hyphens are allowed in path components. Separate directories with `/`.
- Includes can nest. Each path may occur once per entry. A cycle, missing file or repeated file fails installation. Limits are 128 source files including the entry, 32 nested includes and 256 KiB for the combined code including the generated wrapper.
- Files share their enclosing Lua scope. Define local helpers before their consumers. For private variables use `do ... end`. Put shared helpers in one file and include it once before both users. A top-level `return` returns from the enclosing chunk or function.
- Keep the entry readable as an ordered index. [Classic Rounds](../mods/classic-rounds/rounds.lua) includes the bumper at file scope, then includes the round functions inside `BuzzStartRound`. [Extended Rounds](../mods/eight-player-rounds/scripts/init.lua) groups camera, input, and scoring logic. [Pie Fight Scoring](../mods/pie-scoring/scripts/init.lua) keeps its numeric tables separate.
- Reinstall after edits. The runtime reads the assembled files in the installed mod directory. Changes to the source directory do not hot-reload.

## Lua declarations

Use direct calls with single- or double-quoted literal names. Keep the calls unconditional. Pass either an anonymous function or a local function. Choose behavior inside your callback according to `Buzz.setting`. Aliases, loops over event names, computed paths and dynamic registration are unsupported. Studio ignores comments and strings when indexing registrations. It does not execute Lua or validate all Lua syntax.

| Package type | Registration | Behavior |
| --- | --- | --- |
| `gameplay` | `Buzz.on("round.support", fn)` | Install support when a relevant round script loads. Avoid wrapping a function twice. |
| `gameplay` | `Buzz.on("pie.scoring", fn)` | Return a whole number from 0 to 100000 using `players`, `contestant`, `place` and `original`. |
| `gameplay` | `Buzz.on("eliminator.no_answers", fn)` | Return a boolean for an eligible multiplayer timeout. The last life is protected. |
| `gameplay` | `Buzz.hook.kind("Table.functionName", fn)` | Use `before`, `modifyArgs`, `around`, `replace`, `modifyReturn` or `after`. Up to 128 distinct declarations per package. |
| `frontend` | `Buzz.on("frontend.boot", fn)` and [other frontend events](authoring.md#frontend-events-and-state) | Multiple packages can listen. Each event can be registered once per API 4 package. |
| `roundLibrary` | `Buzz.include` and the existing round launcher | Expose the functions the launcher calls. No gameplay or frontend subscriptions are needed. |

A gameplay package can register several different events and hooks in one entry. A single registration failure discards its staged callbacks. Arbitrary Lua side effects cannot be undone. Only install trusted code.

## Conflicts and migration

1. Preserve the mod ID, increment the package version and set `apiVersion` to 4. Keep dependencies, settings, state, translations and resources in the manifest. Remove `event`, `events` and `hooks` entirely.
2. Replace a returned gameplay provider with `Buzz.on("event.name", fn)` using one of the supported names above. Keep existing literal `Buzz.hook` calls. Frontend listeners already use `Buzz.on`. Keep API 2 for asset overlays and API 3 for literal script patches.
3. Studio derives the installed event and hook index from the included source. Use `--mods list` to see the generated fields. Do not copy those fields back into the manifest.
4. An exclusive gameplay event claimed by two API 4 packages disables both. An older provider takes precedence over an API 4 claimant. Older providers retain their first-successful-registration behavior. Multiple `replace` hooks for the same target conflict even through `_G.` aliases. Other hook kinds compose in load order. Dependencies on inactive packages block their dependents.
5. Test each package alone, with dependencies and with a deliberate conflict. Disable one claimant, restart and verify recovery. Inspect the game log for Lua errors if the installed metadata looks correct.
