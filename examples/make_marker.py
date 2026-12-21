"""Stage a resource library with a synthesized bell. Run from the repo root."""
from pathlib import Path
import math
import shutil
import struct
import subprocess
import sys
import tempfile
import wave

with tempfile.TemporaryDirectory() as work:
    src = Path(work) / "marker"
    shutil.copytree("examples/marker", src)
    with wave.open(str(Path(work) / "bell.wav"), "wb") as stream:
        stream.setparams((1, 2, 24000, 0, "NONE", ""))
        for i in range(12000):
            t = i / 24000
            sample = 8000 * math.sin(2 * math.pi * 880 * t) * math.exp(-12 * t)
            stream.writeframesraw(struct.pack("<h", round(sample)))
    subprocess.run([sys.executable, "modkit.py", "effects", work, src / "effects.bin"], check=True)
    subprocess.run([sys.executable, "modkit.py", "pack", src, "local/Marker.buzzmod"], check=True)
