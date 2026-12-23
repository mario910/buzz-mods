# Character Roster Expansion for API 5

Based on [eftsev’s Character Roster Expansion 1.0](https://github.com/eftsev/BuzzQWMods), MIT, copyright 2026 eftsev. The port contains a Studio Lua converter. No disc files or recipe are bundled.

1. Prepare Quiz World BCES00647, including the plaintext update, and install CharacterRoster.buzzmod in Mods. Undo legacy in-place changes before importing. Keep the mod disabled until you have a compatible resource set.
2. Select the Studio action on the installed mod. Choose [recipe.bmm](https://media.githubusercontent.com/media/eftsev/BuzzQWMods/a7e0238b9459b8acd22524dcd4856d5e6b469c6c/Legacy%20Mods%20(version%200.3.29)/Character%20Roster%20Expansion/recipe.bmm) from eftsev’s legacy release. The pinned file is 214,087,219 bytes. An LFS pointer will fail validation.
3. Pick one or more decrypted ISOs or extracted PS3_GAME/PARAM.SFO files. The converter reads each matching source independently. There is no requirement to own all three discs. The result lists only complete characters. Leave selection blank for all or enter names such as Stevie,Nerd.
4. Save the .buzzresources file and accept installation, or install it later via Mods. Enable the provider and restart. Keep exported data local. The original source games are not needed to play.
5. Extend preserves the order of the installed API 5 roster and appends newly available characters. Replace starts over. If the installed resources are damaged, Extend stops. Restore the previous installation in Studio or select Replace to rebuild from the source discs. Desktop Quiz World profiles store the character ID and its position. The game resolves added slots by ID at load. When a character disappears, a stock stand-in is shown and the original choice survives autosaves. Reinstall the character to restore it. Choosing a different character or changing the profile name while using a stand-in replaces that preference. This applies to the supported BCES00647 profile layout.

| Input | Candidates |
|---|---|
| Quiz TV Europe BCES00303 or Poland BCES00305 | Stevie, Nerd, ActionGirl, Gina, Ash, Napoleon and CaveGirl verified from the Polish disc |
| Quiz TV USA BCUS98145 | Tries shared Quiz TV files and US components of Pelvis and Sakura. Some missing ranges may still need the EU edition |
| Ultimate Music Quiz BCES00831 | RobotSuit and unlocked Quiz World characters Razor, Ballerina and General. Vampire needs assets from both families |

US and Ultimate Music Quiz need real-disc testing. The pinned delta recipe can reference the other editions even for a single model. Target hashes determine eligibility. If the combined portrait texture needs Quiz TV data which is absent, the converter uses a matching independent compressed page from stock Quiz World. On single-language sources other locales use fallback voices. Archive keys target the five BCES00647 languages.

Extending uses already exported characters, not partial chunks of excluded characters. Supply the original discs together when a single character needs data from more than one disc.

## CLI

```powershell
$rt = 'D:\Buzz\recompdata\game\runtime'
python sdk/buzzmod.py resources mods/character-roster --runtime $rt --input 'recipe=D:\recipe.bmm' --input 'qtv_eu=D:\QuizTV.iso' --out D:\Cast.buzzresources
BuzzQuestionStudio.exe --mods install --runtime $rt --file D:\Cast.buzzresources
BuzzQuestionStudio.exe --mods enable --runtime $rt --id eftsev.character-roster
```

Other inputs are qtv_us, umq, selection and mode (Extend or Replace).
