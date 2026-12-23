# Character Roster Expansion for API 6

Adapted from [eftsev’s Character Roster Expansion](https://github.com/eftsev/BuzzQWMods/tree/2bbb82b795f5622ee84fc0000ba779e8ac5186cd/Character%20Roster%20Expansion), MIT, copyright 2026 eftsev. All game data stays local.

1. Prepare Quiz World BCES00647 with its plaintext update. Undo any in-place roster patches. Install CharacterRoster.buzzmod and open its tool in Question Studio.
2. Select a Quiz TV disc (decrypted ISO or extracted PS3_GAME/PARAM.SFO). Leave the legacy recipe and music game fields empty. If both Quiz TV editions are selected the European disc takes priority.
3. Enter comma-separated names such as `Ash,Nerd` or leave the selection empty for all nine. Extend rebuilds existing direct imports from the selected disc in their original slot order and appends new choices. Replace resets the list. Back up your pack before switching between legacy and direct conversion.
4. Save the .buzzresources file, install it in the same runtime, enable the provider and restart the game. Existing profiles resolve added characters by ID on BCES00647. Removing the pack temporarily substitutes a stock character. Selecting another character or changing the profile name can replace that preference.

The Polish Quiz TV disc BCES00305 supplies Stevie, Nerd, Pelvis, ActionGirl, Gina, Ash, Napoleon, Sakura and CaveGirl. Each has four outfits. Imported voices fall back to another source language when needed. Some missing animations, including Over the Edge, use substitute clips. Pie effects and character-specific materials may differ. Other European and US editions need testing.

RobotSuit, Razor, Vampire, Ballerina and General still use the legacy importer. This path requires the original matching local recipe.bmm 1.0 and the relevant source discs, including Ultimate Music Quiz. A recipe selects legacy mode for the entire build. Avoid mixing import methods in Extend. No recipe is distributed.

## CLI

```powershell
$rt = 'D:\Buzz\recompdata\game\runtime'
python sdk/buzzmod.py resources mods/character-roster --runtime $rt --input 'qtv_eu=D:\QuizTV.iso' --out D:\Cast.buzzresources
BuzzQuestionStudio.exe --mods install --runtime $rt --file D:\Cast.buzzresources
BuzzQuestionStudio.exe --mods enable --runtime $rt --id eftsev.character-roster
```

For a full nine-character import run `python sdk/verify_quiztv.py D:\Cast.buzzresources` to check model files and speech references across all five target locales. The two missing mood variants reuse the source reaction for 24127.

Other inputs are qtv_us, umq, selection and mode (Extend or Replace).
