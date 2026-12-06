#!/usr/bin/env python3
"""Render Dozewood's chime and hum notes (issue #185) to short .ogg files in assets/audio/.

  dz_chime_<i>.ogg   the hanging chimes by the Hollow Fire: a soft struck bell, one per tube
  dz_hum_<i>.ogg     the "hum" gesture: a closed-mouth hum, a breath long

Every note is from Ab major pentatonic (Ab Bb C Eb F), the key of Dozewood's lullaby
(tools/music/scores/dozewood.score), so any notes played together, by anyone, at any time, sound
right with each other and with the music. The synth is numpy only, like gen_music.py; ffmpeg (with
libvorbis) makes the .ogg. The .ogg files are committed, so the game never needs Python.

Run from anywhere:  python3 gates-of-elyra/tools/gen_chimes.py [--wav]

Another world's chimes (docs/world-kit.md, "Chimes"): pick notes from that world's own music's key and give
the files its own prefix, e.g. for Ebbmere in D major pentatonic:

  python3 gates-of-elyra/tools/gen_chimes.py --prefix eb --notes 62,64,66,69,71,74 --hums 50,54,57

  --prefix P    files are P_chime_<i>.ogg and P_hum_<i>.ogg (default dz)
  --notes A,B   the chimes' MIDI notes, low to high (default Dozewood's)
  --hums A,B    the hums' MIDI notes (default Dozewood's); --hums none for no hums
  --bell S      a chime's ring, in seconds (default 3.2)
"""
import os
import subprocess
import sys
import wave

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "assets", "audio"))
SR = 44100

# MIDI note numbers: Ab4 Bb4 C5 Eb5 F5 Ab5 (low to high, left to right on the rope)
CHIMES = [68, 70, 72, 75, 77, 80]
# a hum sits low and warm: Ab3, C4, Eb4
HUMS = [56, 60, 63]


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def chime(midi, seconds=3.2):
    """A small tubular bell: a few inharmonic partials, each dying away at its own rate, with a soft
    mallet attack (a few ms) and a gentle shimmer between the two lowest partials."""
    f = hz(midi)
    t = np.arange(int(SR * seconds)) / SR
    partials = [(1.0, 1.0, 1.6), (2.0, 0.32, 1.1), (2.76, 0.42, 0.9), (5.40, 0.16, 0.45), (8.93, 0.06, 0.25)]
    y = np.zeros_like(t)
    for ratio, amp, decay in partials:
        y += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / decay)
    y += 0.12 * np.sin(2 * np.pi * f * 1.003 * t) * np.exp(-t / 1.6)   # the shimmer
    attack = np.clip(t / 0.004, 0.0, 1.0)
    return y * attack


def hum(midi, seconds=1.7):
    """A closed-mouth hum: a sine with a little second and third harmonic, a slow swell and fade, and a
    touch of vibrato that comes in as the note settles."""
    f = hz(midi)
    t = np.arange(int(SR * seconds)) / SR
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.0 * t) * np.clip((t - 0.3) / 0.4, 0.0, 1.0)
    phase = 2 * np.pi * f * np.cumsum(vib) / SR
    y = np.sin(phase) + 0.25 * np.sin(2 * phase) + 0.08 * np.sin(3 * phase)
    env = np.clip(t / 0.25, 0.0, 1.0) * np.clip((seconds - t) / 0.6, 0.0, 1.0)
    return y * env


def write(name, y, keep_wav):
    y = y / np.max(np.abs(y)) * 0.7   # about -3 dBFS peak; the game sets the level
    pcm = (y * 32767).astype(np.int16)
    wav = os.path.join(OUT, name + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg],
                   check=True)
    if not keep_wav:
        os.remove(wav)
    print("wrote", os.path.relpath(ogg, os.path.join(HERE, "..")))


def _opt(argv, name, default):
    if name in argv:
        i = argv.index(name)
        if i + 1 < len(argv):
            return argv[i + 1]
    return default


def _notes(text, default):
    if text is None:
        return default
    if text == "none":
        return []
    return [int(n) for n in text.split(",") if n.strip() != ""]


def main(argv):
    keep_wav = "--wav" in argv
    prefix = _opt(argv, "--prefix", "dz")
    chimes = _notes(_opt(argv, "--notes", None), CHIMES)
    hums = _notes(_opt(argv, "--hums", None), HUMS)
    bell = float(_opt(argv, "--bell", "3.2"))
    os.makedirs(OUT, exist_ok=True)
    for i, m in enumerate(chimes):
        write("%s_chime_%d" % (prefix, i), chime(m, bell), keep_wav)
    for i, m in enumerate(hums):
        write("%s_hum_%d" % (prefix, i), hum(m), keep_wav)


if __name__ == "__main__":
    main(sys.argv[1:])
