# No Answer = Wrong Answer

[Setup](../../docs/gameplay.md) · [Manifest](manifest.json) · [Lua entry](scripts/init.lua) · [MIT license](LICENSE)

Install `NoAnswer.buzzmod` to change multiplayer Eliminator (Over the Edge). If **nobody** answers before time runs out, every active player with two or more lives loses one. A player with one life left keeps it. Players who left or were already eliminated are skipped. A single answer, even a wrong one, leaves the game's normal judgement in place. Solo play is unchanged.

Test with two controllers. Let the timer expire without pressing a button. Repeat with one player answering. Only the first case should trigger the shared penalty. The Recomp adapter checks eligibility and calls `eliminator.no_answers` before applying any penalties.

Adapted by BuzzRecomp contributors from [No Answer = Wrong Answer by eftsev](https://github.com/eftsev/BuzzQWMods/tree/d68aeff/No%20Answer%20%3D%20Wrong%20Answer).
