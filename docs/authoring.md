# Write and test a Buzz mod

[Home](../README.md) · [Resource packs](resource-packs.md) · [Classic Rounds internals](../mods/classic-rounds/README.md) · [Po polsku](pl.md)

Use Python 3.10+ and a recent matching pair of Recomp and Question Studio with API 3 support. Run commands from this repository's root. The Python tools use only the standard library. Replace `BuzzQuestionStudio` with the path to your executable if necessary.

## Start with one switch

Copy [examples/hello](../examples/hello) into `local/my-hello` if you want to edit it. The source has two files. [manifest.json](../examples/hello/manifest.json) defines the identity, the switch and its Polish translation. [scripts/init.lua](../examples/hello/scripts/init.lua) consumes it. Here is the English-only equivalent.

```json
{
  "apiVersion": 3,
  "id": "example.hello",
  "name": "Hello Buzz",
  "version": "1.0.0",
  "description": "Log one line when the frontend starts.",
  "language": "all",
  "type": "frontend",
  "entry": "scripts/init.lua",
  "menu": [{"id": "greeting", "label": "Log greeting", "default": true}]
}
```

```lua
Buzz.on("frontend.boot", function()
    if Buzz.setting("greeting") then
        Buzz.log("hello")
    end
end)
```

Build the supplied example first. On Windows, use PowerShell for the sandbox command.

```powershell
python modkit.py pack examples/hello local/Hello.buzzmod
New-Item -ItemType Directory -Force local/sandbox/dev_hdd0
BuzzQuestionStudio --mods install --runtime local/sandbox --file local/Hello.buzzmod
BuzzQuestionStudio --mods list --runtime local/sandbox
BuzzQuestionStudio --show-mods --mod-runtime local/sandbox
```

On Linux use `mkdir -p local/sandbox/dev_hdd0`. The empty sandbox is enough to check installation and the switch. Expect `example.hello` in the list. For actual gameplay, install into your real runtime in Mods, enable the switch and launch the game from a terminal with `BUZZ_TRACE_ROUNDS=1` (PowerShell `$env:BUZZ_TRACE_ROUNDS='1'`). Check the new game log for `hello`. Turn the switch off, restart and compare the new log. A boot callback runs once per Lua environment, so one process may print multiple greetings.

```sh
BuzzQuestionStudio --mods disable --runtime local/sandbox --id example.hello
BuzzQuestionStudio --mods enable --runtime local/sandbox --id example.hello
BuzzQuestionStudio --mods uninstall --runtime local/sandbox --id example.hello
```

Preferences can survive uninstall. Use a fresh sandbox for default-value tests. Set `BUZZ_NO_MODS=1` for a diagnostic launch without frontend mods and unset it afterwards.

## Choose a package

| Goal | Start here | Activation |
| --- | --- | --- |
| Menu options or a round using existing question records | [API 1 menu extension](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/docs/mods.md#create-a-menu-extension-api-1) | Optional `menu.lua` and pack build |
| Replace a local game asset | [API 2 overlays](resource-packs.md#2-local-archive-overlays) | Desktop archive lookup |
| React to gameplay | [Gameplay API 3](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/docs/mods.md#gameplay-api-3) | Gameplay callbacks |
| Modify an existing script at a known literal | [Source patches](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/docs/mods.md#literal-source-patches) | Check the target script on each game edition |
| Change startup, language selection or menus | API 3 `frontend` | Frontend events below |
| Share Lua, sprites or sound across rounds | API 3 `roundLibrary`, [working example](resource-packs.md#1-a-resource-library-you-can-build-now) | A caller loads the installed library |

## Manifest checklist

- Use UTF-8 JSON. Give your mod a stable ID such as `myteam.fastquiz`. Start with a lowercase ASCII letter, use lowercase letters, digits, underscores, hyphens and single dots between components. Limit it to 60 characters. Avoid the reserved ID `packs`. Changing IDs breaks dependencies and settings.
- Give `version` three numeric components. Increase it when shipping changes. The catalog release tag versions the whole collection separately.
- Use `language` equal to `all` for frontend packages. For language-specific content the installer prefers an exact match over `all`. Menu translations do not change the question language.
- Keep an API 3 frontend `entry` under `scripts/`, at most 256 KiB. Match filename case exactly. Use Lua 5.1 syntax.
- Use `requires` for mandatory dependencies. A list of IDs works for simple dependencies. API 3 also supports a minimum version. `loadAfter` only orders packages already present. Among ready packages lower `priority` values load first (−10000 to 10000). Avoid cycles and check the manager for disabled dependencies and conflicts.

Example fields to merge into the **consumer's** manifest if it needs the marker library and should follow the language mod when installed.

```json
{
  "requires": [{"id": "example.marker", "minVersion": "1.0.0"}],
  "loadAfter": ["buzz.front.language"],
  "priority": 10
}
```

## Frontend events and state

Register synchronous callbacks with `Buzz.on`. If a game operation yields, install a wrapper and let the game invoke it later. Repeated notifications should never wrap a function twice.

| Event | When to use it |
| --- | --- |
| `frontend.boot` | Before the first frontend callback in this environment |
| `frontend.locale` | After network initialization when the flag picker is available |
| `frontend.buzzers` | Receives the connection instructions table when available |
| `frontend.menu` and `frontend.settings` | Receive `Menu` after `Menu_Callbacks` |
| `frontend.save` | Receives the mod's own key and value in a table after a successful script save |

A `menu` switch supplies a boolean via `Buzz.setting(id)`. For a persistent choice add `"state": [{"id":"locale","label":"Game language"}]`. Register available tokens with `Buzz.choice("locale", code)`, compare with `Buzz.matches("locale", code)` and persist the selected token with `Buzz.save("locale", code)`. Use 1–60 ASCII letters, digits, dots, underscores or hyphens. A label exposes the selector in desktop Mods. Avoid saving again unconditionally inside a save callback.

Compare [Remember Language](../mods/remember-language/scripts/init.lua) for a stored choice and [Skip Buzzer Instructions](../mods/skip-buzzer-instructions/scripts/init.lua) for separate switches. Test with disconnected controllers and with editions that lack the callback you use.

## Localize the menu

```json
{
  "translations": {
    "pl": {
      "name": "Witaj, Buzz!",
      "description": "Zapisz komunikat w dzienniku przy starcie menu.",
      "greeting": "Zapisuj powitanie"
    }
  }
}
```

Keys match `name`, `description` and the IDs of labeled `menu` and `state` items. Keep IDs distinct. Fallback uses the base manifest labels. Reinstall after editing translations and use `BUZZ_MOD_LANGUAGE=pl` on direct launch to check them. English regional editions share `en`. Keep `pt` and `pt-BR` separate.

Official packages require exactly these 23 sets. Each value must be 1–120 printable characters on one line.

```text
en pl de fr it es nl pt pt-BR sv da no fi ru cs el hr hu tr uk ja ko zh
```

## Rounds and registration

A playable round needs a registered type, questions in a layout the builder understands, a start script and a game plan that selects it. A library's `provides` list alone does not perform those steps.

For an API 1 add-on using ordinary multiplayer questions, start with the [host registration example](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/docs/mods.md#create-a-menu-extension-api-1). Add `"rounds": ["Bonus"]` to its menu manifest and lay out these files.

```text
manifest.json
rounds/Bonus/register.lua
rounds/Bonus/local/SCRIPTS/buzzmod_bonus.clu
common/Global/                         optional shared assets
```

1. Register a unique type and unused numeric ID from 29 to 255 with `AddRoundType`. Check other installed rounds first. Match the launch name `BuzzMod_Bonus` to the start script.
2. Implement the start script against the existing question format. Studio maps `local/` to the language slot and `Global/` to the archive's Global tree. Use `@PACK@` in textual registration and launch scripts for the pack name.
3. For shared behavior call `IncludeScript('@buzz-port/rounds', 'example.marker')` from the round, then check whether `ExampleMarker` exists. See the [complete resource calls](resource-packs.md). Keep pack-specific tables with the questions.
4. Install the add-on. Select it in Studio's advanced build options or pass `--runtime runtime --addons example.menu` to the pack build. Rebuild and install the pack. Check that the added round runs before FinalCountdown and hands control back correctly.
5. For a new binary question format, extend the importer and builder too. Test the smallest and largest supported player counts, timeouts, missing media, repeat play and the final scoreboard. For PS3 or RPCS3 export, use compatible native question formats. Desktop mod callbacks require Recomp.

## Packaging and debugging

`python modkit.py pack local/my-hello local/MyHello.buzzmod` creates a new, unencrypted ZIP using **Store**. Keep the output outside the source. Pick a fresh filename for each build. Place `manifest.json` at archive root. Exclude secrets, caches and working files. The tool skips the top-level README, rejects dotfiles, symlinks and nested mods, and checks paths and entry presence. Studio performs the actual package validation.

| Symptom | Check |
| --- | --- |
| Studio rejects the ZIP | Run `python -m zipfile -l local/Hello.buzzmod`. Look for an extra enclosing folder. Repack with Store. |
| Installed but no callback | Check the runtime path, enabled state, API support, dependencies, game log and restart. |
| New option still has old text | Reinstall with matching Studio and check the language and translation key. |
| Round missing or media silent | Check the built pack's plan, library ID, caller and cue index. Inspect [Classic Rounds](../mods/classic-rounds/README.md) for a complete example. |

For a public release follow the [catalog instructions](../README.md#build-and-publish-the-catalog).
