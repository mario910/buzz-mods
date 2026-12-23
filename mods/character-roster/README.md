# Character Roster Expansion for API 6

Adapted from [eftsev’s Character Roster Expansion](https://github.com/eftsev/BuzzQWMods/tree/2bbb82b795f5622ee84fc0000ba779e8ac5186cd/Character%20Roster%20Expansion), MIT, copyright 2026 eftsev. All game data stays local.

1. Prepare Quiz World BCES00647 with its plaintext update. Undo any in-place roster patches. Install CharacterRoster.buzzmod and open its tool in Question Studio.
2. Select Quiz TV, The Ultimate Music Quiz or both. Use a readable ISO or the extracted PS3_GAME/PARAM.SFO with USRDIR/GAME beside it. When both Quiz TV inputs are set, the first takes priority.
3. Enter comma-separated names such as `RobotSuit,General`, or leave the selection empty for all available characters. Extend keeps the installed order and copies unselected characters from your current resource pack. To add the other game later you only need that game's disc. Replace rebuilds the list from scratch. Back up your pack before replacing it.
4. Save the .buzzresources file, install it in the same runtime, enable the provider and restart the game. Existing profiles resolve added characters by ID on BCES00647. Removing the pack temporarily substitutes a stock character. Selecting another character or changing the profile name can replace that preference.

| Tested source | Characters | Outfits |
|---|---|---|
| Quiz TV BCES00305 | Stevie, Nerd, Pelvis, ActionGirl, Gina, Ash, Napoleon, Sakura, CaveGirl | 4 each |
| The Ultimate Music Quiz BCES00828 | RobotSuit, Razor, Vampire, Ballerina, General | 3 each |

Studio reads GLOBAL.PAK and the required CHRSND archives directly. Source eligibility depends on the files and their formats, so compatible releases with different region codes can work. Internal paths may differ in case. Editions with different skeletons, archive layouts or missing members still need testing. The target is Quiz World BCES00647 with its update.

Quiz World supplies definitions and voices for Razor, Vampire, Ballerina and General. RobotSuit uses CHRSND46.PAK from Music Quiz. For each target language, the converter prefers matching recordings, then Polish, US or English variants (including INE), then the first available language in alphabetical order. This can produce foreign-language audio. The converter does not synthesize voices.

The mod builds seven Pass the Bomb body animations and six matching prop tracks per outfit from the local Quiz World disc. It uses Gran for Ballerina, Razor and Vampire, Quizman for General and Wrestler for RobotSuit. The converter adapts the arm reach to each character, keeps the transfer frames fixed and starts the catch prop 17 frames into the body movement. Regenerate existing resource packs to get the new animations. Some taunts also use another take. Quiz TV uses substitutes for some Over the Edge clips. Effects and character materials can differ from the original games.

## CLI

```powershell
$rt = 'D:\Buzz\recompdata\game\runtime'
python sdk/buzzmod.py resources mods/character-roster --runtime $rt --input 'umq=D:\MusicQuiz.iso' --out D:\Cast.buzzresources
BuzzQuestionStudio.exe --mods install --runtime $rt --file D:\Cast.buzzresources
BuzzQuestionStudio.exe --mods enable --runtime $rt --id eftsev.character-roster
```

For a full nine-character import run `python sdk/verify_quiztv.py D:\Cast.buzzresources` to check model files and speech references across all five target locales. The two missing mood variants reuse the source reaction for 24127.

For all five Music Quiz imports run `python sdk/verify_music.py D:\Cast.buzzresources`. This checks all 15 outfits, including clip counts, joint counts, material and camera references, roster scripts and RobotSuit speech. Other inputs are qtv_eu, qtv_us, selection and mode (Extend or Replace).
