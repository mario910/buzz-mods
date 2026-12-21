# Gameplay mods

[Home](../README.md) · [Polski](pl.md) · [Author guide](authoring.md)

These packages use the desktop Recomp gameplay API 3. They work independently of Classic Rounds. A custom round plan goes into the question pack. The Lua scripts run on each PC that plays it. A native PS3 or RPCS3 pack export cannot carry these desktop hooks.

| Package | Install when you want to… | Dependency |
| --- | --- | --- |
| [ExtendedRounds.buzzmod](../mods/eight-player-rounds) | Play four additional rounds in a 5–8 player plan | Use a runtime with 768 KiB SPU buffers for eight-player Pie Fight |
| [PieFightScoring.buzzmod](../mods/pie-scoring) | Award points by placement for 2–8 players | Independent of the layout mod |
| [DoublePiePoints.buzzmod](../mods/double-points) | Double just those placement awards | Install Pie Fight Scoring 1.1.0 or later first |
| [NoAnswer.buzzmod](../mods/no-answer) | Penalize a group timeout in multiplayer Eliminator | Independent |

## Try a game

1. Check [Releases](https://github.com/mario910/buzz-mods/releases) for the filenames above. To build from this branch run `python build.py` and use the files in `dist/`. The source ZIP is not an installable archive.
2. Open Mods in BuzzSetup, Question Studio or the game. Install and enable your choices in the same runtime. If you have the old example packages, install over them. Their `buzz.examples.*` IDs are unchanged. Restart after changing settings.
3. For an extended plan, configure eight input slots, select the 8-player tab in Studio, choose a starred round, add ordinary questions and build the pack. In the game select the pack and **5–8 players**. Verify that everyone can join before starting. Try a short plan with Pie Fight followed by Final Countdown.
4. To check the base awards leave Double Pie Fight Points disabled. For eight distinct positions the top three earn 1000, 840 and 720. Enable the multiplier, restart and expect 2000, 1680 and 1440 for the same positions.
5. For a clean comparison disable the optional rules in Mods, restart and use a standard game plan. If a provider is missing, check its version, enabled state and conflicts. The first active provider owns each gameplay event.

## Credits and compatibility

[eftsev](https://github.com/eftsev) created [BuzzQWMods](https://github.com/eftsev/BuzzQWMods). The first-party API 3 adaptations preserve the MIT notice inside each of the three derived archives. Double Pie Fight Points is a separate example by BuzzRecomp contributors. The source versions and package release numbers are independent.

Do not install an executable patch made for another runtime. The 8P Pie Fight fix belongs in Recomp. On builds without the larger buffers, choose a different extended round or keep Pie Fight to four players.
