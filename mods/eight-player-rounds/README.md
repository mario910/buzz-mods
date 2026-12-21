# Extended rounds for 5–8 players

[Setup and troubleshooting](../../docs/gameplay.md) · [Manifest](manifest.json) · [Lua entry](scripts/init.lua) · [MIT license](LICENSE)

Install `ExtendedRounds.buzzmod` and enable it before starting a 5–8 player pack. In Question Studio use the 8-player plan and select a starred round. Rebuild and install the pack. For eight-player Pie Fight use a runtime with the enlarged SPU push buffers. Earlier runtimes can freeze partway through.

| Round | What the extension handles |
| --- | --- |
| Pass the Bomb | Follows the bomb holder with a seat camera and avoids competing character animations. |
| Pie Fight | Maps throw targets to the available host positions and uses the victim's camera. |
| Point Stealer | Lets a player target a rival across the larger roster, with seat lights and a two-player score sequence. |
| Eliminator | Positions the host and cameras for the larger stage. |

The `round.support` handler installs wrappers each time the game loads the relevant support tables. The `Model.SetPosition` argument hook remaps Pie Fight seats. With only 2–4 contestants in a 5–8 player plan, question tabs and Point Stealer score panels keep the small layout. Cameras and risers still follow the plan.

Scoring and timeout rules are independent. See [Pie Fight Scoring](../pie-scoring) and [No Answer](../no-answer).

Based on [eftsev's 8-Player Rounds 0.17](https://github.com/eftsev/BuzzQWMods/tree/d68aeff/8-Player%20Rounds), adapted by BuzzRecomp contributors for API 3. Retain the included copyright and license when redistributing.
