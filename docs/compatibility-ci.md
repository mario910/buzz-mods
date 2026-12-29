# Release compatibility checks

Run these commands from the repository root with Python and ziglang 0.14.1.

```sh
python sdk/test_sdk.py
python -m unittest discover -s tests -v
python build.py
python sdk/check_release.py --host /path/to/buzz-quizworld-recomp --studio /path/to/BuzzQuestionStudio
```

The build checks registered packages, SDK validation, complete translated label sets, placeholders, voice ranges and the locale inventory. The tests exercise missing labels and clips and the default WASM optimization setting. CI also rebuilds the converter modules from the shipped SDK.

The final check compares SDK language banks with the host profiles, validates catalog records against the built archives and installs all mods in a temporary runtime with the released Studio CLI. Packages are installed in catalog order, so put dependencies first. The check opens Studio forms and uninstalls in reverse order. No game files are required.

When raising the minimum host version, update the host checkout commit, Linux release URL and SHA-256 together in .github/workflows/release.yml. The companion repository tests its current Studio against a pinned SDK. Coordinate both pins when introducing an API or profile. These checks do not test gameplay or measure runtime performance.
