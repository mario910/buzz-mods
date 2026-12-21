# Buzz Mods

Download individual **[.buzzmod files from the latest release](https://github.com/mario910/buzz-mods/releases/latest)** for [Buzz! Quiz World Recomp](https://github.com/mario910/buzz-quizworld-recomp). Use a build with API 3 round libraries and frontend callbacks. Open Mods in the game, BuzzSetup or Question Studio. Choose the official catalog or install a downloaded file, review the source and restart the game. Lua mods can execute scripts. Install only trusted packages.

| Package | What it does |
| --- | --- |
| [Classic Rounds](https://github.com/mario910/buzz-mods/releases/latest/download/ClassicRounds.buzzmod) | Nine rounds with animated intros, music, effects and a synthetic host. Toggle commentary in Mods. |
| [Remember Language](https://github.com/mario910/buzz-mods/releases/latest/download/RememberLanguage.buzzmod) | Remembers the language chosen in the game. Change it in Mods, reset it for one launch or ask on every startup. |
| [Skip Buzzer Instructions](https://github.com/mario910/buzz-mods/releases/latest/download/SkipBuzzerInstructions.buzzmod) | Skip connection instructions and the two-set warning independently, or show them on first use. Disconnected devices retain the normal flow. |

Each package includes 23 interface languages covering 26 regional variants. Older clients may show the original English labels. No disc dumps or extracted game audio are included.

## Building and publishing

Run `python3 build.py v1.0.0` from the repository root with Python 3.10+ to write the three archives, catalog and SHA-256 checksums to `dist/`. The builder checks translations and archive integrity. Use the same version tag as the intended release when building the catalog. Push a new `vMAJOR.MINOR.PATCH` tag on a reviewed commit to publish automatically. Each release contains all packages. Increase individual manifest versions when changing those mods. Keep the embedded Classic Rounds in the game repository in sync when updating it.

The [latest catalog](https://github.com/mario910/buzz-mods/releases/latest/download/catalog.json) identifies immutable versioned download paths by tag and filename. Clients should verify package size, SHA-256, mod ID and version before installation.

## Credits and licensing

Project source is MIT licensed. The Classic Rounds synthetic voice bank is distributed separately under CC BY-NC 4.0 with attribution. See [LICENSE](LICENSE) and [credits and third-party notices](mods/classic-rounds/NOTICE.txt) before redistributing.
