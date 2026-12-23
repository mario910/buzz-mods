# Buzz Mods

Official mods and author tools for [Buzz! Quiz World Recomp](https://github.com/mario910/buzz-quizworld-recomp).

**[Download mods](https://github.com/mario910/buzz-mods/releases/latest)** · [Instrukcja po polsku](docs/pl.md) · [Write a mod](docs/authoring.md) · [Make a resource pack](docs/resource-packs.md) · [Inside Classic Rounds](mods/classic-rounds/README.md)

**[API 6 SDK](sdk/README.md)** · [Character Roster Expansion](mods/character-roster/README.md) · [Native menu example](examples/api5-menu) · [Studio TSV tool](examples/api5-questions)

Seven legacy packages still use [API 4](docs/api4.md). Character Roster Expansion and the WASM example require a desktop API 6 build. Use the same version of Question Studio and the game.

## Install and play

1. Use matching API 6 desktop builds of the game and Question Studio for the entire catalogue. Open **Mods** in the game, BuzzSetup or Question Studio. Check that they point at the same runtime.
2. Use the official catalog or download an individual `.buzzmod` below and install it as a file. Leave the archive intact. The GitHub source ZIP contains the whole project and cannot be installed as one mod.
3. Review the source and dependencies. Lua mods execute scripts, so install only trusted packages. Enable the package, set its options and restart the game.
4. For Classic Rounds, play a question pack built for those rounds. To add them to your own project, select the appropriate round types in Studio and rebuild the pack. The library provides logic and media. The question pack supplies questions and the game plan.

| Download | What it does | Source |
| --- | --- | --- |
| CharacterRoster.buzzmod | Import Quiz TV characters directly from disc. Legacy Music Quiz support needs a local recipe. Requires API 6 and a local resource pack. | [Converter and instructions](mods/character-roster) |
| [Classic Rounds](https://github.com/mario910/buzz-mods/releases/latest/download/ClassicRounds.buzzmod) | Nine rounds with animated intros, music, effects and a synthetic host. Toggle commentary in Mods. | [File formats and scripts](mods/classic-rounds/README.md) |
| [Remember Language](https://github.com/mario910/buzz-mods/releases/latest/download/RememberLanguage.buzzmod) | Remember the selected language, change it in Mods, reset it for one launch or ask at every startup. | [Saved state example](mods/remember-language) |
| [Skip Buzzer Instructions](https://github.com/mario910/buzz-mods/releases/latest/download/SkipBuzzerInstructions.buzzmod) | Skip the connection guide and two-set warning independently or show them on first use. Disconnected devices retain the normal flow. | [Frontend hooks](mods/skip-buzzer-instructions) |

### Gameplay mods

See the [installation and compatibility guide](docs/gameplay.md) before playing with eight players. For eight-player Pie Fight, use a Recomp build with the SPU buffer fix.

- [Extended Rounds](mods/eight-player-rounds) adds 5–8 player support to four familiar rounds.
- [Pie Fight Scoring](mods/pie-scoring) awards points by finishing position.
- [Double Pie Fight Points](mods/double-points) doubles those awards and requires Pie Fight Scoring.
- [No Answer = Wrong Answer](mods/no-answer) changes the multiplayer Eliminator rule when nobody answers.

All seven packages ship 23 interface languages covering 26 regional variants. Older clients may show the original English labels. The menu language, spoken commentary and question language are separate settings or content choices.

## Build your first mod

Clone the repository and run these commands from its root with Python 3.10+ (use `python3` where appropriate). No additional Python packages are needed for these steps.

```sh
python modkit.py pack examples/hello local/Hello.buzzmod
python examples/make_marker.py
python modkit.py inspect-classic
```

| Result | What to try next |
| --- | --- |
| `local/Hello.buzzmod` | [Add a switch, translate it and test it in an isolated Studio runtime](docs/authoring.md#start-with-one-switch). |
| `local/Marker.buzzmod` | [Call a sprite and a synthesized sound from a round](docs/resource-packs.md). Installing the library alone produces no visible effect. |
| Classic Rounds report in your terminal | [Read the scene records, disc atlas, effects and host indexes](mods/classic-rounds/README.md). |

The example builders protect existing output files. Move an old build aside or use a new name. Keep experiments in `local/`, which Git ignores.

## Author reference

- [Choose an API and package type](docs/authoring.md#choose-a-package), [declare dependencies](docs/authoring.md#manifest-checklist) and [translate menus](docs/authoring.md#localize-the-menu).
- [Register a round](docs/authoring.md#rounds-and-registration) and connect it to the question pack builder.
- [Write a scene](docs/resource-packs.md#scene-records), [build a sound bank from WAV files](docs/resource-packs.md#effects-bank) or [replace a local archive](docs/resource-packs.md#2-local-archive-overlays).
- [Trace the runtime and Studio implementation](https://github.com/mario910/buzz-quizworld-recomp/blob/20467849cd7ef324669347cbd51a017cf4929207/docs/mods.md) for the host revision used in these guides.

## Build and publish the catalog

Run `python build.py v1.3.0` for a local preview using that release tag. Omit the argument for a local `v0.0.0` build. This command writes to `dist/` and never publishes. Use [modkit.py](modkit.py) instead for individual mods outside the official catalog.

1. For a new official package, add its source under `mods/` and map its folder to a unique filename in `PACKAGES` in [build.py](build.py). Use letters, digits, hyphens or underscores followed by `.buzzmod`. Keep downloads within the client's 256 MiB limit.
2. Increase the manifest version of each changed package. Check API 4 entry paths, unique IDs and [all translation keys](docs/authoring.md#localize-the-menu). Keep the bundled Classic Rounds in the game repository in sync when changing it.
3. Build from a clean checkout with the intended tag. Every regular source file except the package's root `README.md` goes into an uncompressed ZIP with sorted paths and fixed timestamps. Keep raw production files outside package folders. Test installation, upgrades and gameplay before tagging.
4. Review `dist/catalog.json` (schema 1, release tag and mod records) and `dist/SHA256SUMS.txt` (archives and catalog). The [latest catalog](https://github.com/mario910/buzz-mods/releases/latest/download/catalog.json) supplies filenames for versioned release downloads. Verify size, SHA-256, mod ID and version before installation.
5. The [GitHub Actions workflow](.github/workflows/release.yml) checks builds on pull requests and main. Maintainers publish all eight packages together by pushing a new `vMAJOR.MINOR.PATCH` tag on a reviewed commit. A documentation commit on main leaves the latest release unchanged.

## Credits and licensing

Three gameplay ports adapt [BuzzQWMods by eftsev](https://github.com/eftsev/BuzzQWMods). Their archives include eftsev’s MIT copyright notice. Double Pie Fight Points is an extension by BuzzRecomp contributors.

Project source is [MIT licensed](LICENSE). The Classic Rounds synthetic voice bank is distributed separately under **CC BY-NC 4.0** with attribution. See [credits and third-party notices](mods/classic-rounds/NOTICE.txt) before redistributing any resources. No disc dumps or extracted game audio are included. Keep locally imported game assets private.
