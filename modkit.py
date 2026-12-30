"""Local author tools. No GitHub access or catalog registration."""
import argparse
from collections import Counter
import hashlib
import io
import json
from pathlib import Path
import re
import struct
import wave
import zipfile


def require(condition, message):
    if not condition:
        raise ValueError(message)


def pack(src, out):
    src, out = src.resolve(), out.resolve()
    require(out.suffix == ".buzzmod" and not out.is_relative_to(src),
            "choose a new .buzzmod file outside the source tree")
    manifest = json.loads((src / "manifest.json").read_text(encoding="utf-8"))
    require(all(manifest.get(k) for k in ("id", "name", "apiVersion", "version")), "missing manifest fields")
    if manifest["apiVersion"] in (4, 5):
        require(not {"event", "events", "hooks"} & manifest.keys(), "declare events and hooks in Lua")
    paths, seen = [], set()
    for path in sorted(src.rglob("*")):
        name = path.relative_to(src).as_posix()
        require(not path.is_symlink() and not any(p.startswith(".") for p in path.relative_to(src).parts),
                f"remove hidden files or links: {name}")
        if path.is_dir() or name == "README.md":
            continue
        require(path.is_file() and not any(c in name for c in ("..", ":", "\\")) and name.lower() not in seen,
                f"invalid or ambiguous path: {name}")
        require(path.suffix.lower() not in (".buzzmod", ".buzzresources", ".iso", ".bmm"), f"nested mod: {name}")
        seen.add(name.lower())
        paths.append((path, name))
    if "studio" in manifest:
        require(manifest["studio"]["entry"] in {name for _, name in paths}, "missing Studio entry")
    if "entry" in manifest:
        require(manifest["entry"] in {name for _, name in paths}, "missing entry")
    out.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(out, "x", compression=zipfile.ZIP_STORED) as archive:
        for path, name in paths:
            archive.write(path, name)
    print(f"{out}: {len(paths)} files. Test installation with Question Studio.")


def effects(src, out):
    require(not out.exists(), "choose a new bank filename")
    data = bytearray(b"BGT1")
    files = sorted(src.glob("*.wav"))
    require(1 <= len(files) <= 1024, "expected 1..1024 WAV files")
    for path in files:
        require(re.fullmatch(r"[a-zA-Z0-9_-]{1,31}", path.stem), f"invalid cue name: {path}")
        with wave.open(str(path), "rb") as source:
            channels, width, rate, count = source.getparams()[:4]
            require(width == 2 and channels in (1, 2) and 8000 <= rate <= 48000, f"invalid PCM format: {path}")
            size = channels * width * count
            require(0 < size <= 4194304 - 44, f"invalid clip size: {path}")
            pcm = source.readframes(count)
            require(len(pcm) == size, f"truncated WAV: {path}")
        # Keep PCM unchanged. Strip metadata chunks by writing a canonical header.
        buf = io.BytesIO()
        with wave.open(buf, "wb") as target:
            target.setparams((channels, width, rate, count, "NONE", ""))
            target.writeframes(pcm)
        wav = buf.getvalue()
        data += struct.pack("<32sI", path.stem.encode("ascii"), len(wav)) + wav
        require(len(data) <= 67108864, "bank exceeds 64 MiB")
    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("xb") as file:
        file.write(data)
    print(f"{out}: {len(files)} effects, {len(data)} bytes")


def inspect_classic(src):
    manifest = json.loads((src / "manifest.json").read_text(encoding="utf-8"))
    presentation = manifest["presentation"]
    discs = presentation["discs"]
    slots = discs + presentation["reactions"]
    require(discs and len(discs) == len(set(discs)) and sorted(discs) == sorted(manifest["provides"]), "disc list mismatch")
    require((src / "discs.bc1").stat().st_size == 131072 * len(discs), "invalid disc atlas size")
    for i, slot in enumerate(slots, 1):
        offset = f"  BC1 offset {(i-1)*131072}" if i <= len(discs) else ""
        print(f"{i:2}  {slot}{offset}")
    lines = (src / "scene.txt").read_text(encoding="utf-8").splitlines()
    counts = Counter(line.split()[0] for line in lines if line.strip())
    require(counts and set(counts) <= set("vflpar"), "unknown scene record")
    print("Scene records", dict(counts))
    bank = (src / "effects.bin").read_bytes()
    require(len(bank) <= 67108864 and bank.startswith(b"BGT1"), "invalid effects bank")
    pos, keys = 4, set()
    while pos < len(bank):
        name, size = struct.unpack_from("<32sI", bank, pos)
        key = name.split(b"\0")[0].decode("ascii")
        pos += 36
        wav = bank[pos:pos+size]
        require(key and name[-1] == 0 and key not in keys and len(keys) < 1024, f"invalid cue: {key}")
        require(44 < size <= 4194304 and len(wav) == size, f"bad length: {key}")
        require(wav[:4] == b"RIFF" and wav[8:16] == b"WAVEfmt " and wav[36:40] == b"data"
                and struct.unpack_from("<I", wav, 4)[0] == size-8
                and struct.unpack_from("<IH", wav, 16) == (16, 1)
                and struct.unpack_from("<I", wav, 40)[0] == size-44, f"bad header: {key}")
        with wave.open(io.BytesIO(wav), "rb") as clip:
            channels, width, rate, count = clip.getparams()[:4]
            require(8000 <= rate <= 48000 and channels in (1, 2) and width == 2
                    and count * channels * width == size - 44, f"bad PCM: {key}")
            print(f"{key}: {count/rate:.3f}s at {rate} Hz")
        keys.add(key)
        pos += size
    index, audio = src / "clips.tsv", src / "rounds.adpcm"
    if not index.exists() and not audio.exists():
        print("Voice bank omitted")
        return
    seen, end = set(), 0
    for line in index.read_text(encoding="utf-8").splitlines():
        lang, mode, offset, length, title = line.split("\t")
        mode, offset, length = int(mode), int(offset), int(length)
        require(1 <= mode <= len(slots) and (lang, mode) not in seen, f"bad cue {lang}/{mode}")
        require(offset == end and 0 < length <= 72000, f"bad span at {lang}/{mode}")
        require(mode > len(discs) or title.strip(), f"missing title {lang}/{mode}")
        seen.add((lang, mode))
        end += length
    require(len(seen) <= 4096 and 0 < end == audio.stat().st_size <= 67108864, "voice size mismatch")
    languages = set(manifest["translations"]) | {"en-AU", "en-IE", "en-US"}
    require(seen == {(lang, mode) for lang in languages for mode in range(1, len(slots) + 1)},
            "incomplete voice bank")
    print(f"{len(seen)} clips, {len(set(lang for lang, _ in seen))} locales, {end/12000:.2f} seconds")
    print("Voice SHA-256", hashlib.sha256(audio.read_bytes()).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    for name in ("pack", "effects"):
        task = commands.add_parser(name)
        task.add_argument("source", type=Path)
        task.add_argument("output", type=Path)
    task = commands.add_parser("inspect-classic")
    task.add_argument("source", type=Path, nargs="?", default=Path("mods/classic-rounds"))
    args = parser.parse_args()
    try:
        if args.command == "inspect-classic":
            inspect_classic(args.source)
        elif args.command == "effects":
            effects(args.source, args.output)
        else:
            pack(args.source, args.output)
    except (OSError, ValueError, KeyError, wave.Error, EOFError, struct.error, zipfile.LargeZipFile) as error:
        parser.error(str(error))
