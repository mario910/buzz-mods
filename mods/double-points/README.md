# Double Pie Fight Points

[Setup](../../docs/gameplay.md) · [Manifest](manifest.json) · [Lua entry](scripts/init.lua) · [MIT license](LICENSE)

Install and enable [Pie Fight Scoring](../pie-scoring) 1.1.0 or later first. Then install `DoublePiePoints.buzzmod` and restart. A second-place award of 840 in an eight-player round becomes 1680. Points earned in earlier rounds stay unchanged.

This is a BuzzRecomp contributors example of an API 3 `modifyReturn` hook on `BuzzPie.points`. The base scoring mod, derived from [eftsev's work](https://github.com/eftsev/BuzzQWMods), owns `pie.scoring` and calculates the original award. The hook doubles its numeric result once. Disable only this mod to return to the base placement table.
