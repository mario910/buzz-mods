# Buzz Mods

This repository ships mods, conversion tools and the author SDK for mario910/buzz-quizworld-recomp. Keep CLAUDE.md as an import of this file.

## Plan for all supported users

- Check the target branch, latest published tag and any hotfixes absent from main in both repositories. Trace the relevant mod API, installer, Studio tooling and game runtime. Preserve unrelated work and local test data.
- Support every locale of each affected surface. Use build.py LOCALES, manifests and the relevant game, speech and UI registries. Interface languages, pack content, game regions and voice banks are separate sets. Cover names, descriptions, settings, errors, prompts, gallery statuses, round titles, intros and commentary where relevant. Preserve placeholders, Unicode, plural forms and line breaks.
- Use localized strings for visible labels and stable IDs for logic. Test language switching independently of pack language, long labels and non-ASCII text. Verify actual translations. English fallback or copied source text does not count as completion.
- Cover EU and US original discs (1.00) and updates (1.02) for every supported title, including Australia. Compare SDK mappings with launcher/game_profiles.py in the recomp. Use the runtime-provided game description when available. Keep source and destination editions independent.
- Design mods and runtime features for Windows, Linux, Steam Deck, macOS and Android. Question Studio is desktop-only. Keep consuming prepared packs and managing mods independent of the editor. Verify host capabilities and document any gaps. Avoid platform-specific paths, case assumptions, external interpreter dependencies and hidden build flags.

## Build reusable mods

- Read docs/authoring.md, docs/resource-packs.md, sdk/README.md and the closest working example. Declare the minimum supported API and dependencies accurately. Keep IDs, settings, state, resource schemas and upgrade behavior compatible. Register hooks and events in Lua for API 4+ and split scripts by responsibility.
- Prefer existing native UI, scoring, timing, input and animation mechanisms. Keep feature-specific code inside the mod. Propose reusable host APIs with matching docs, examples and tests when necessary. Check other mods for the same issue.
- For gameplay, exercise all supported counts, especially solo where applicable, 2, 4, 5 and 8 players. Test ties, timeouts, missing and wrong answers, image/video/audio questions, native feedback and transitions through the next round. Check controllers, buzzers, touch and compact layouts where applicable.
- For conversions, inspect formats and available data. Support compatible regional variants even when their names, paths or IDs differ. Rebuild local scripts and language references from compatible foreign packs when possible. Keep executable and schema checks. Report missing inputs clearly. Test partial sources, combinations, repeated imports and differing target languages.
- Keep generated resources local. Never ship original disc data, extracted assets, private voice samples, secrets or copyrighted recordings without redistribution rights. Preserve author credit and licenses. Audit generated archives as well as tracked files.
- Keep conversion code, including WASM sources, in version control. Build it in CI and ship the required modules. Keep developer tooling separate from player requirements. Make the shipped configuration the best validated one, with safe fallbacks on other architectures.

## Verify the complete path

- Run `python sdk/test_sdk.py`, `python sdk/buzzmod.py validate mods/<folder>` for applicable SDK packages and `python build.py`. Follow .github/workflows/release.yml for pinned dependencies, examples and SDK rebuild checks. Run sdk/verify_quiztv.py and sdk/verify_music.py on applicable complete local roster exports.
- Add a regression test for the reported case and at least one alternate profile that would catch a hardcoded solution. Include malformed data, incompatible schema, interrupted conversion and rollback when relevant. Verify that a failed operation preserves the active installation.
- Test first install, missing resources, activation after resource preparation, user-disabled state, upgrades, conflicts, uninstall, reinstall and saved profiles. Check Studio import/export, the manager and the running game. Verify supported older APIs and offline use. For discovery changes test a release catalog, standalone release assets and files in the repository tree.
- Report which media, builds, devices and player counts were actually tested. Separate automated mapping checks from real conversion, startup and full gameplay. Name missing hardware, untested editions and skipped tests.
- For authorized releases, verify CI at the release commit, coordinate the minimum runtime version and publish the host first. Check catalog metadata, package versions, hashes, translations, SDK rebuild and installation from the public download. Ensure tagged fixes reach main or flag outstanding integration. Update user-facing documentation and migration steps.
