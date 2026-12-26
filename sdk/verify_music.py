"""Verify a complete direct Music Quiz import, alone or with Quiz TV."""
import re
import struct
import sys
import zlib
from io import BytesIO
from buzzmod import roster_archives
from zipfile import ZipFile


def word(data, p):
    return struct.unpack_from(">I", data, p)[0]


def short(data, p):
    return struct.unpack_from(">H", data, p)[0]


def check_bomb(motion, actor):
    """Check all paired EA03 streams, their timing and frame transfer sizes."""
    offsets = {word(motion, p+4): p + word(motion, p+20)
               for p in range(24, 24 + 48*short(motion, 4), 48)}

    def inspect(name):
        p = offsets[~zlib.crc32(name.encode()) & 0xffffffff]
        frames, sets = short(motion, p+16), short(motion, p+18)
        dma = p+52 + word(motion, p+52)
        info = p+56 + word(motion, p+56)
        header = short(motion, p+12)
        assert info + 4*sets <= p+header and header <= 960
        frame = 0
        for i in range(sets):
            assert short(motion, info+4*i) == frame
            frame += short(motion, info+4*i+2)+1
            size = word(motion, dma+8*i)
            pos = p + word(motion, dma+8*i+4)
            assert pos % 16 == 0 and pos >= p+header
            assert (0 < size <= 7680 if i+1 < sets else size == 0)
            assert pos+size <= len(motion)
        assert frame == frames and frames > 1
        return frames, short(motion, p+14), word(motion, p+8)

    ch = actor.upper()
    for phase in ("CATCH", "HOLD", "HOLD_ALTER", "THROW", "INTRO", "OUTRO", "EXPLODE"):
        body, joints, rate = inspect(f"BZ9_{ch}_BOMB_{phase}.ANIM")
        assert joints > 1
        if phase == "EXPLODE":
            continue
        prop, joints, speed = inspect(f"MO.BOMBPARENT.{ch}BOMB{phase.replace('_', '')}.ANIM")
        assert joints == 1 and speed == rate
        if phase == "CATCH":
            assert body - prop == 17
        elif phase == "THROW":
            assert prop <= body
        else:
            assert body == prop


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
    check_bomb(motion, actor)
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
        scripts_list, speech = roster_archives(pack)
        for scripts in scripts_list:
            with archive(scripts) as z:
                assert b"MODEL_ROBOTSUIT" in z.read("Global/SCRIPTS/character_46.clu")
                roster = z.read("Global/SCRIPTS/characterlist.clu")
                for uid in (34, 36, 39, 44, 46):
                    assert f"Character_{uid}".encode() in roster
        with archive("CHRSND46.PAK") as bank:
            for lang, comments, speech_file in speech:
                with archive(comments) as z:
                    text = z.read(lang + "/COMMENTARY/comments.dat")
                with archive(speech_file) as z:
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
