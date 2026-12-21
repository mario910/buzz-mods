# Pie Fight Scoring

[Setup](../../docs/gameplay.md) · [Manifest](manifest.json) · [Award table](scripts/awards.lua) · [MIT license](LICENSE)

Install `PieFightScoring.buzzmod` to use placement awards in multiplayer Pie Fight. For 5–8 players also install [Extended Rounds](../eight-player-rounds) and use a runtime with the SPU buffer fix.

| Players | Points from first to last |
| --- | --- |
| 2 | 1000, 0 |
| 3 | 1000, 500, 0 |
| 4 | 1000, 500, 250, 0 |
| 5 | 1000, 750, 500, 250, 0 |
| 6 | 1000, 800, 600, 400, 200, 0 |
| 7 | 1000, 830, 660, 490, 330, 160, 0 |
| 8 | 1000, 840, 720, 580, 440, 300, 160, 0 |

The host ranks survivors by remaining lives and eliminated players by reverse elimination order. Tied players share a place. The `pie.scoring` provider returns the award for each place. The host checks all awards before updating the native score panels. Only one provider may own the event. [Double Pie Fight Points](../double-points) extends the provider through a hook.

The table follows Over the Edge awards as used by [eftsev's 8-Player Rounds](https://github.com/eftsev/BuzzQWMods/tree/d68aeff/8-Player%20Rounds) since 0.16. Ported by BuzzRecomp contributors.
