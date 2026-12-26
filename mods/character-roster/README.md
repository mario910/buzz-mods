# Character Roster Expansion for API 6

Adapted from [eftsev’s Character Roster Expansion](https://github.com/eftsev/BuzzQWMods/tree/2bbb82b795f5622ee84fc0000ba779e8ac5186cd/Character%20Roster%20Expansion), MIT, copyright 2026 eftsev. All game data stays local.

1. Prepare Quiz World from your own disc. Use the original game (1.00) or a complete prepared 1.02 update for that disc. Undo any in-place roster patches. Install CharacterRoster.buzzmod and open its tool in Question Studio.
2. Choose **Add ISO**. One disc is enough. Select one or more Quiz TV or Ultimate Music Quiz ISOs, or an extracted `PS3_GAME/PARAM.SFO` with `USRDIR/GAME` beside it. Studio identifies the disc from its metadata. When both Quiz TV regions are supplied the EU input takes priority.
3. Click the portraits to select characters. Missing discs are optional. **Extend** keeps the installed order and copies unchanged characters from the current pack. **Replace** keeps only the selection. Older API 6 builds and the CLI accept comma-separated names such as `RobotSuit,General`, with an empty selection meaning all.
4. Choose **Install** to build and install locally, or **Save as** to export a portable `.buzzresources` file. Studio enables the mod on first resource installation. Subsequent imports preserve your on/off setting. Restart the game. The progress percentage counts conversion steps including costumes, speech and packaging. Existing profiles resolve added characters by ID. Removing the pack temporarily substitutes a stock character. Selecting another character or changing the profile name can replace that preference.

| Tested source | Characters | Outfits |
|---|---|---|
| Quiz TV BCES00305 | Stevie, Nerd, Pelvis, ActionGirl, Gina, Ash, Napoleon, Sakura, CaveGirl | 4 each |
| The Ultimate Music Quiz BCES00828 | RobotSuit, Razor, Vampire, Ballerina, General | 3 each |

Studio reads GLOBAL.PAK and the required CHRSND archives directly. Source eligibility depends on the files and their formats, so compatible releases with different region codes can work. Internal paths may differ in case. Editions with different skeletons, archive layouts or missing members still need testing. Studio detects the Quiz World target separately from the source discs. Supported targets are BCES00647, BCES00644, BCES00645, BCES00440, BCES00646 and BCUS98209. Use Character Roster Expansion 3.2 with a Studio and desktop game build supporting the `quizworld` resource target (after BuzzSetup v0.3.32). To move characters between regions or between versions 1.00 and 1.02, install the saved `.buzzresources` file in the destination Studio. The installed mod reads the characters and costumes from the pack, rebuilds scripts against the local game and maps the available voices to its languages. This replaces the roster with the imported selection. Use Undo to restore the previous compatible generation. No donor discs are required for this conversion. Existing 1.02 BCES00647 resources remain compatible. When the source lacks a voice bank in the target language, the converter uses another available bank.

Local conversion and installation have been checked with both versions of BCES00647, BCES00644, BCES00440 and BCUS98209. BCES00645 and BCES00646 have automated mapping tests only.

Quiz World supplies definitions and voices for Razor, Vampire, Ballerina and General. RobotSuit uses CHRSND46.PAK from Music Quiz. For each target language, the converter prefers matching recordings, then Polish, US or English variants (including INE), then the first available language in alphabetical order. This can produce foreign-language audio. The converter does not synthesize voices.

The mod builds seven Pass the Bomb body animations and six matching prop tracks per outfit from the local Quiz World disc. It uses Gran for Ballerina, Razor and Vampire, Quizman for General and Wrestler for RobotSuit. The converter adapts the arm reach to each character, keeps the transfer frames fixed and starts the catch prop 17 frames into the body movement. Regenerate existing resource packs to get the new animations. Some taunts also use another take. Quiz TV uses substitutes for some Over the Edge clips. Effects and character materials can differ from the original games.

## Using a released package

Question Studio runs the bundled Lua and WebAssembly converter locally. You can install the released mod, preview characters and build resources without Python, Zig or a voice toolkit. The Python commands below are optional SDK tools for developers.

## Developer CLI

```powershell
$rt = 'D:\Buzz\recompdata\game\runtime'
python sdk/buzzmod.py resources mods/character-roster --runtime $rt --input 'umq=D:\MusicQuiz.iso' --out D:\Cast.buzzresources
BuzzQuestionStudio.exe --mods install --runtime $rt --file D:\Cast.buzzresources
```

For a full nine-character import run `python sdk/verify_quiztv.py D:\Cast.buzzresources` to check model files and speech references across all target locales. The two missing mood variants reuse the source reaction for 24127.

For all five Music Quiz imports run `python sdk/verify_music.py D:\Cast.buzzresources`. This checks all 15 outfits, including clip counts, joint counts, material and camera references, roster scripts and RobotSuit speech. Other inputs are qtv_eu, qtv_us, selection and mode (Extend or Replace).
