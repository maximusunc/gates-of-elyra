#!/usr/bin/env python3
"""Render the background-music scores in tools/music/scores/ to looping .ogg files in assets/music/.

    python3 tools/gen_music.py            # every score
    python3 tools/gen_music.py vale       # just one
    python3 tools/gen_music.py vale --wav # also keep a .wav next to the .ogg (for auditioning)
    python3 tools/gen_music.py vale --png /tmp/vale.png   # also draw it (see tools/music/listen.py)

Each render prints what listen.py makes of it. Needs numpy and ffmpeg (with libvorbis). Like the pixel art, the .ogg files are committed; edit a
score and re-run. See tools/music/README.md for the score format.
"""

import json
import re
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "music"))

import numpy as np  # noqa: E402

import fx  # noqa: E402
import listen  # noqa: E402
from render import render  # noqa: E402
from synth import SR  # noqa: E402

SCORES = ROOT / "tools" / "music" / "scores"
OUT = ROOT / "assets" / "music"
QUALITY = "3"  # Vorbis quality (~112 kbps stereo): soft synth music hides compression well

# Every track file is brought to the same LOUDNESS, not just the same peak, so worlds match and a spec's
# volume_db means the same thing everywhere. LUFS is perceived loudness over the whole track (ITU-R
# BS.1770, measured here by ffmpeg's ebur128 filter). -16 LUFS is a healthy file level, the mobile
# reference; the game turns it well down (volume_db), since music is background, not the whole mix.
TARGET_LUFS = -16.0
PEAK_CEILING = 0.89  # -1 dBFS


def measure_lufs(wav):
    """Integrated loudness of a .wav, in LUFS (ffmpeg's ebur128 summary)."""
    res = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(wav), "-af", "ebur128",
                          "-f", "null", "-"], capture_output=True, text=True, check=True)
    m = re.findall(r"I:\s+(-?[\d.]+) LUFS", res.stderr)
    return float(m[-1])


def write_wav(path, out):
    pcm = (np.clip(out.T, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main(argv):
    keep_wav = "--wav" in argv
    png = argv[argv.index("--png") + 1] if "--png" in argv else None
    names = [a for a in argv if not a.startswith("--") and a != png] or sorted(p.stem for p in SCORES.glob("*.score"))
    OUT.mkdir(parents=True, exist_ok=True)
    for name in names:
        sc, out, facts = render((SCORES / f"{name}.score").read_text(), name)
        ogg = OUT / f"{name}.ogg"
        with tempfile.TemporaryDirectory() as tmp:
            wav = Path(tmp) / f"{name}.wav"
            write_wav(wav, out)
            out = fx.limit(out * 10 ** ((TARGET_LUFS - measure_lufs(wav)) / 20), PEAK_CEILING)
            write_wav(wav, out)
            # (holding the peaks down takes a little loudness with it: put it back once)
            out = fx.limit(out * 10 ** ((TARGET_LUFS - measure_lufs(wav)) / 20), PEAK_CEILING)
            write_wav(wav, out)
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(wav), "-c:a", "libvorbis",
                            "-q:a", QUALITY, "-map_metadata", "-1", "-fflags", "+bitexact",
                            "-flags:a", "+bitexact", str(ogg)], check=True)
            if keep_wav:
                write_wav(OUT / f"{name}.wav", out)
        if png:
            listen.picture(name, sc, out, facts, png)
        lufs = measure_lufs(ogg)
        print(listen.report(name, sc, out, facts))
        print(f"  file           {ogg.stat().st_size / 1024:.0f} KB, {lufs:.1f} LUFS"
              + ("" if abs(lufs - TARGET_LUFS) < 1.0 else "   <-- not near -16: its peaks are too far above the rest of it"))


if __name__ == "__main__":
    main(sys.argv[1:])
