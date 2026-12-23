"""Build reproducible, uncompressed .buzzmod files for Question Studio."""
import hashlib
import json
from pathlib import Path
import re
import sys
import zipfile
from sdk.buzzmod import build as sdk_build

LOCALES = set("en pl de fr it es nl pt pt-BR sv da no fi ru cs el hr hu tr uk ja ko zh".split())
PACKAGES = {
    "character-roster": "CharacterRoster.buzzmod",
    "eight-player-rounds": "ExtendedRounds.buzzmod",
    "no-answer": "NoAnswer.buzzmod",
    "pie-scoring": "PieFightScoring.buzzmod",
    "double-points": "DoublePiePoints.buzzmod",
    "classic-rounds": "ClassicRounds.buzzmod",
    "remember-language": "RememberLanguage.buzzmod",
    "skip-buzzer-instructions": "SkipBuzzerInstructions.buzzmod",
}


def build(tag):
    if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", tag):
        raise ValueError("Expected vMAJOR.MINOR.PATCH")
    out = Path("dist")
    out.mkdir(exist_ok=True)
    records, checksums, ids = [], [], set()
    for folder, filename in PACKAGES.items():
        src = Path("mods", folder)
        data = json.loads((src / "manifest.json").read_text(encoding="utf-8"))
        entry = data.get("entry") or data["studio"]["entry"]
        if data["id"] in ids or data["apiVersion"] not in (4, 5, 6) or not (src / entry).is_file():
            raise ValueError(folder)
        if {"event", "events", "hooks"} & data.keys():
            raise ValueError(f"{folder}: declare events and hooks in Lua")
        ids.add(data["id"])
        keys = {"name", "description"}
        for group in ("state", "menu"):
            keys.update(item["id"] for item in data.get(group, []) if item.get("label"))
        if set(data["translations"]) != LOCALES:
            raise ValueError(f"{folder}: missing languages")
        for code, labels in data["translations"].items():
            if (set(labels) != keys if data["apiVersion"] == 4 else not keys.issubset(labels)) or any(not 0 < len(s) <= 120 or not s.isprintable() for s in labels.values()):
                raise ValueError(f"{folder}: invalid translation for {code}")
        dest = out / filename
        if data["apiVersion"] == 6:
            sdk_build(src, dest)
        else:
            with zipfile.ZipFile(dest, "w") as archive:
                for path in sorted(src.rglob("*")):
                    if path.is_symlink() or path.suffix.lower() in (".iso", ".bmm", ".buzzresources", ".pak"):
                        raise ValueError(f"Local data in package: {path}")
                    if path.is_file() and path != src / "README.md":
                        archive.writestr(zipfile.ZipInfo(path.relative_to(src).as_posix()), path.read_bytes())
        with zipfile.ZipFile(dest) as archive:
            if archive.testzip():
                raise ValueError(filename)
        digest = hashlib.sha256(dest.read_bytes()).hexdigest()
        checksums.append(f"{digest}  {filename}")
        records.append({**{k: data[k] for k in ("apiVersion", "id", "version", "name", "description", "translations")},
                        "file": filename, "size": dest.stat().st_size, "sha256": digest})
    sdk = out / "BuzzModSDK.zip"
    with zipfile.ZipFile(sdk, "w", zipfile.ZIP_DEFLATED) as archive:
        for folder in ("sdk","examples/api6-wasm","examples/api5-menu","examples/api5-round","examples/api5-questions","mods/character-roster"):
            for path in sorted(Path(folder).rglob("*")):
                if path.is_file() and not path.is_symlink() and path.suffix in (".lua",".py",".json",".md",".tsv",".txt",".h",".cpp"):
                    archive.writestr(zipfile.ZipInfo(path.as_posix()), path.read_bytes())
        archive.writestr(zipfile.ZipInfo("LICENSE"), Path("LICENSE").read_bytes())
    checksums.append(hashlib.sha256(sdk.read_bytes()).hexdigest() + "  " + sdk.name)
    catalog = out / "catalog.json"
    catalog.write_text(json.dumps({"schema": 1, "tag": tag, "mods": records},
                                  ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    checksums.append(hashlib.sha256(catalog.read_bytes()).hexdigest() + "  catalog.json")
    (out / "SHA256SUMS.txt").write_text("\n".join(checksums) + "\n", encoding="ascii")


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "v0.0.0")
