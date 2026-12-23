"""Verify a complete direct Music Quiz import, alone or with Quiz TV."""
import re
import struct
import sys
import zlib
from io import BytesIO
from zipfile import ZipFile


def word(data, p):
    return struct.unpack_from(">I", data, p)[0]


def short(data, p):
    return struct.unpack_from(">H", data, p)[0]


def check_costume(models, actor, costume):
    prefix = f"Global/GRAPHICS/BZ3_CONTESTANTS/BZ3_{actor.upper()}/{actor}{costume}."
    mesh, motion, materials, texture, shader, camera = (
        models.read(prefix + ext) for ext in ("emo", "ean", "ema", "ete", "esh", "esc")
    )
    assert word(mesh, 0) == 0x10102 and word(mesh, 48) == 64
    node = word(mesh, 52)
    assert mesh[node+84:node+88] == camera[36:40] and node + 512 < len(mesh)
    skeleton = 152 + word(mesh, 168)
    assert mesh[skeleton:skeleton+4] == b"ES01"
    joints = short(mesh, skeleton+12)
    assert 0 < joints < 256 and 152 + word(mesh, 172) + 48*joints <= node
    assert word(materials, 0) == 0x20100
    ids = {word(materials, word(materials, 24+4*i)+4) for i in range(short(materials, 4))}
    assert all(word(mesh, 212+8*i) in ids for i in range(word(mesh, 72) & 0xffffff))
    assert texture.startswith(b"segs") and len(texture) == word(texture, 12) and shader
    assert word(motion, 0) == 0x10200 and short(motion, 4) == 51
    keys = set()
    for i in range(51):
        p = 24 + i*48
        keys.add(word(motion, p+4))
        start = p + word(motion, p+20)
        assert motion[start:start+4] == b"EA03" and start % 128 == 0
        if i < 40:
            assert short(motion, start+14) == joints, (prefix, i)
    assert len(keys) == 51
    for name in ("IDLE_NEUTRAL", "HIT_BUZZER", "PIE_HIT_FACE", "BOMB_THROW"):
        key = f"BZ9_{actor.upper()}_{name}.ANIM".encode()
        assert ~zlib.crc32(key) & 0xffffffff in keys


def verify(path):
    with ZipFile(path) as pack:
        def archive(name):
            return ZipFile(BytesIO(pack.read("assets/" + name)))

        with archive("GLOBAL.PAK") as models:
            for actor in ("RobotSuit", "Razor", "Vampire", "Ballerina", "General"):
                for i in range(1, 4):
                    check_costume(models, actor, i)
                print(actor, "3 costumes")
        for scripts in ("GLOBALSCRIPTS.PAK", "BCES00647_GLOBALSCRIPTS.SDAT"):
            with archive(scripts) as z:
                assert b"MODEL_ROBOTSUIT" in z.read("Global/SCRIPTS/character_46.clu")
                roster = z.read("Global/SCRIPTS/characterlist.clu")
                for uid in (34, 36, 39, 44, 46):
                    assert f"Character_{uid}".encode() in roster
        with archive("CHRSND46.PAK") as bank:
            for lang in ("POL", "CZE", "CRO", "GRC", "RUS"):
                with archive(f"BCES00647_{lang}.EDAT") as z:
                    text = z.read(lang + "/COMMENTARY/comments.dat")
                with archive(f"BCES00647_{lang}SCRIPTS.SDAT") as z:
                    code = z.read(lang + "/SCRIPTS/speechinfo.clu")
                entries = re.findall(rb"\n80(\d{5}26),46,\[", text)
                assert {b"2408026", b"2412726", b"2492526", b"2492626"} <= set(entries)
                for key in entries:
                    assert b"90" + key + b"\0" in code
                    # Music Quiz block 24633 has takes 02..10 and 12 only.
                    prefix = lang + "/Audio/Commentary/PreLoaded/90" + key.decode()
                    takes = [n for n in bank.namelist() if n.startswith(prefix) and n.endswith(".rsf")]
                    assert takes and all(bank.read(n) for n in takes)
                print(lang, len(entries), "speech entries")


if __name__ == "__main__":
    verify(sys.argv[1])
