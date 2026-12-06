#!/usr/bin/env python3
"""Render Thimblewick's own small sounds (docs/worlds/thimblewick.md, "Sounds for the garden") to short .ogg files in
assets/audio/. You are beetle-sized in a garden that belongs to a house, and every sound is the garden's or the house's,
heard from down in the grass:

  tw_spoon_<i>.ogg    the teaspoon knocking on the china as it's walked round the cup (a stir)
  tw_drop_<i>.ogg     one great drop of the watering landing near you (a plink)
  tw_leaf_<i>.ogg     a drop drumming on the clover leaf you're sheltering under (a soft, low tup)
  tw_seeds_<i>.ogg    a dandelion clock let go: a breath, and the seeds lifting off in a little shimmer
  tw_rustle_<i>.ogg   the long grass behind the fence as your companion squeezes through
  tw_bee_<i>.ogg      a bee going over, there and gone
  tw_clink_<i>.ogg    two doll's teacups touched together at the picnic
  tw_house_<i>.ogg    the house's everyday life, far off and muffled: a door shutting, the clock striking, crockery
                      being put away, somebody whistling

Every pitched sound is from F major pentatonic (F G A C D), the key of Thimblewick's waltz
(tools/music/scores/thimblewick.score), so any of them over the music, or over each other, agree. Each is short and
plays once (nothing loops). The synth is numpy only, like gen_chimes.py (whose writer this reuses: peak about -3 dBFS,
the game sets the level); ffmpeg with libvorbis makes the .ogg. The .ogg files are committed, so the game never needs
Python. Run `godot --headless --path gates-of-elyra --import` after regenerating.

Run from anywhere:  python3 gates-of-elyra/tools/gen_thimblewick_sounds.py [--wav]
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import gen_chimes as gc  # noqa: E402

SR = gc.SR
hz = gc.hz

# F major pentatonic, by MIDI number
F4, G4, A4, C5, D5, F5, G5, A5, C6, D6, F6, G6, A6, C7 = 65, 67, 69, 72, 74, 77, 79, 81, 84, 86, 89, 91, 93, 96


def _t(seconds):
    return np.arange(int(SR * seconds)) / SR


def _lowpass(y, cutoff, passes=2):
    """A gentle one-pole lowpass, run `passes` times (softer, more muffled)."""
    a = np.exp(-2 * np.pi * cutoff / SR)
    for _ in range(passes):
        out = np.empty_like(y)
        acc = 0.0
        for i, v in enumerate(y):
            acc = (1 - a) * v + a * acc
            out[i] = acc
        y = out
    return y


def _highpass(y, cutoff):
    return y - _lowpass(y, cutoff, 1)


def _room(y, seconds=0.9, wet=0.35, seed=0):
    """A small, soft room: a few combs of decaying noise-free echoes (far-off things come with their room)."""
    out = np.concatenate([y, np.zeros(int(SR * seconds))])
    rng = np.random.default_rng(seed)
    for d, g in [(0.031, 0.5), (0.047, 0.42), (0.071, 0.36), (0.113, 0.28), (0.173, 0.2), (0.241, 0.14)]:
        k = int(SR * d * rng.uniform(0.9, 1.1))
        for rep in range(1, 6):
            s = k * rep
            if s >= len(out):
                break
            out[s:s + len(y)] += wet * (g ** rep) * y[:len(out) - s]
    return out


def _fade_out(y, seconds=0.08):
    n = min(len(y), int(SR * seconds))
    y[-n:] *= np.linspace(1.0, 0.0, n)
    return y


def china(f, seconds=1.1, bright=1.0):
    """A china cup touched with something hard: a few inharmonic partials that die fast, the highest fastest."""
    t = _t(seconds)
    y = np.zeros_like(t)
    for ratio, amp, decay in [(1.0, 1.0, 0.42), (2.32, 0.5 * bright, 0.22), (4.13, 0.28 * bright, 0.11), (6.79, 0.12 * bright, 0.05)]:
        y += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / decay)
    y += 0.07 * np.sin(2 * np.pi * f * 1.004 * t) * np.exp(-t / 0.42)   # a little beating
    return _fade_out(y * np.clip(t / 0.0015, 0.0, 1.0))


def spoon(f, seed):
    """The teaspoon against the cup: a bright china knock, with the spoon's own dull metal tick on top."""
    rng = np.random.default_rng(seed)
    y = china(f, 1.2)
    t = _t(1.2)
    y += 0.25 * rng.standard_normal(len(t)) * np.exp(-t / 0.004)
    y += 0.18 * np.sin(2 * np.pi * f * 0.37 * t) * np.exp(-t / 0.03)
    return y


def drop(f, seed):
    """A great drop landing: a tiny thump of impact, then the plink, a pitch that rises fast to `f` and fades."""
    rng = np.random.default_rng(seed)
    t = _t(0.42)
    glide = f * (0.55 + 0.45 * (1 - np.exp(-t / 0.012)))
    ph = 2 * np.pi * np.cumsum(glide) / SR
    y = np.sin(ph) * np.exp(-t / 0.07) * np.clip((t - 0.004) / 0.002, 0.0, 1.0)
    thump = _lowpass(rng.standard_normal(len(t)), 900, 2) * np.exp(-t / 0.012)
    y += 1.6 * thump
    return _fade_out(y)


def leaf(f, seed):
    """A drop on a taut clover leaf over your head: a short, low, round tup (the leaf's own body), with a damp tick."""
    rng = np.random.default_rng(seed)
    t = _t(0.32)
    body = np.sin(2 * np.pi * f * t * (1 + 0.15 * np.exp(-t / 0.02))) * np.exp(-t / 0.05)
    tick = _lowpass(rng.standard_normal(len(t)), 1800, 2) * np.exp(-t / 0.006)
    return _fade_out(body + 0.9 * tick)


def seeds(notes, seed):
    """Blowing a dandelion clock: a soft breath (filtered noise, swelling and falling away), and the seeds lifting off as
    a little rising scatter of very quiet high notes."""
    rng = np.random.default_rng(seed)
    secs = 2.4
    t = _t(secs)
    breath = _highpass(_lowpass(rng.standard_normal(len(t)), 2400, 2), 300)
    breath *= np.clip(t / 0.12, 0.0, 1.0) * np.exp(-np.clip(t - 0.12, 0.0, None) / 0.22)
    y = 2.2 * breath
    for k in range(9):
        m = notes[k % len(notes)] + (12 if k >= len(notes) else 0)
        at = 0.18 + k * 0.17 + rng.uniform(-0.04, 0.04)
        tt = np.clip(t - at, 0.0, None)
        on = (t >= at).astype(float)
        y += on * 0.16 * (0.85 ** k) * np.sin(2 * np.pi * hz(m) * tt) * np.exp(-tt / 0.35) * np.clip(tt / 0.01, 0.0, 1.0)
    return _fade_out(y, 0.3)


def rustle(seed):
    """Long grass pushed aside: noise in the grass's band, broken into many small crackles that come and go."""
    rng = np.random.default_rng(seed)
    secs = 1.0
    t = _t(secs)
    n = _highpass(_lowpass(rng.standard_normal(len(t)), 3200, 2), 700)
    grains = np.zeros_like(t)
    for _ in range(46):
        at = rng.uniform(0.0, secs - 0.05)
        w = rng.uniform(0.008, 0.03)
        grains += rng.uniform(0.4, 1.0) * np.exp(-((t - at) / w) ** 2)
    env = np.sin(np.pi * np.clip(t / secs, 0.0, 1.0)) ** 0.7
    return _fade_out(n * grains * env)


def bee(f, seed):
    """A bee going over: a soft buzz (a rich wingbeat tone, rounded off), swelling as it comes near and falling away,
    its pitch dropping a little as it passes (the way a passing thing's does)."""
    rng = np.random.default_rng(seed)
    secs = 3.4
    t = _t(secs)
    u = t / secs
    pitch = f * (1.03 - 0.06 * (1 / (1 + np.exp(-(u - 0.5) * 9))))
    wob = 1 + 0.012 * np.sin(2 * np.pi * 7.3 * t + rng.uniform(0, 6)) + 0.006 * np.sin(2 * np.pi * 13.1 * t)
    ph = 2 * np.pi * np.cumsum(pitch * wob) / SR
    y = np.zeros_like(t)
    for h in range(1, 9):
        y += np.sin(h * ph) / h ** 1.1
    y = _lowpass(y, 1400, 2)
    env = np.exp(-((u - 0.5) / 0.22) ** 2)
    return y * env


def house_door(seed):
    """A door somewhere in the house being shut: a muffled low thud, then the latch, then the room."""
    rng = np.random.default_rng(seed)
    t = _t(0.6)
    thud = np.sin(2 * np.pi * 62 * t) * np.exp(-t / 0.09) + 0.6 * _lowpass(rng.standard_normal(len(t)), 260, 2) * np.exp(-t / 0.04)
    latch_at = int(SR * 0.11)
    latch = np.zeros_like(t)
    lt = t[: len(t) - latch_at]
    latch[latch_at:] = 0.35 * np.sin(2 * np.pi * 1900 * lt) * np.exp(-lt / 0.012) + 0.2 * rng.standard_normal(len(lt)) * np.exp(-lt / 0.003)
    return _fade_out(_lowpass(_room(thud + latch, 0.8, 0.4, seed), 1500, 2))


def house_clock(seed):
    """The clock in the hall striking, three times, heard through a wall: soft bell strokes on F, rounded off."""
    secs = 5.0
    t = _t(secs)
    y = np.zeros_like(t)
    f = hz(F4)
    for k in range(3):
        at = k * 1.35
        tt = np.clip(t - at, 0.0, None)
        on = (t >= at).astype(float)
        for ratio, amp, decay in [(1.0, 1.0, 1.4), (2.0, 0.4, 0.8), (2.4, 0.25, 0.6), (3.0, 0.15, 0.4)]:
            y += on * amp * np.sin(2 * np.pi * f * ratio * tt) * np.exp(-tt / decay) * np.clip(tt / 0.004, 0.0, 1.0)
    return _fade_out(_lowpass(_room(y, 0.6, 0.3, seed), 1300, 2), 0.5)


def house_crockery(seed):
    """Somebody putting the cups away: two or three china knocks, unhurried, muffled by the house."""
    y = np.zeros(int(SR * 1.6))
    for at, f in [(0.0, hz(A6)), (0.28, hz(C7)), (0.75, hz(F6))]:
        c = china(f, 0.8, 0.7)
        s = int(SR * at)
        y[s:s + len(c)] += c[: len(y) - s]
    return _fade_out(_lowpass(_room(y, 0.6, 0.35, seed), 1800, 2))


def house_whistle(seed):
    """Somebody in the house whistling a bit of the garden's own tune, absent-mindedly, a long way off."""
    rng = np.random.default_rng(seed)
    phrase = [(A5, 0.42), (C6, 0.28), (A5, 0.28), (F5, 0.55), (G5, 0.32), (A5, 0.7)]
    secs = sum(d for _, d in phrase) + 0.2
    n = int(SR * secs)
    freq = np.zeros(n)
    amp = np.zeros(n)
    pos = 0
    for m, d in phrase:
        k = int(SR * d)
        freq[pos:pos + k] = hz(m)
        e = np.ones(k)
        a = int(SR * 0.04)
        e[:a] = np.linspace(0, 1, a)
        e[-a:] = np.linspace(1, 0.3, a)
        amp[pos:pos + k] = e
        pos += k
    freq[pos:] = freq[pos - 1] if pos > 0 else hz(A5)
    # notes glide into each other a little, as whistling does
    freq = _lowpass(freq, 18, 1)
    t = np.arange(n) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.2) / 0.3, 0.0, 1.0)
    ph = 2 * np.pi * np.cumsum(freq * vib) / SR
    y = np.sin(ph) * _lowpass(amp, 30, 1)
    y += 0.05 * _highpass(rng.standard_normal(n), 2000) * _lowpass(amp, 30, 1)   # breath
    return _fade_out(_lowpass(_room(y, 0.7, 0.3, seed), 2200, 2), 0.4)


def clink(fa, fb, seed):
    """Two doll's teacups touched together: two china knocks almost at once."""
    a = china(hz(fa), 1.3, 1.0)
    b = china(hz(fb), 1.3, 0.8)
    off = int(SR * (0.012 + 0.004 * seed))
    y = a.copy()
    y[off:] += 0.8 * b[: len(y) - off]
    return y


def main(argv):
    keep = "--wav" in argv
    os.makedirs(gc.OUT, exist_ok=True)
    for i, m in enumerate([A6, C7, F6]):
        gc.write("tw_spoon_%d" % i, spoon(hz(m), i + 1), keep)
    for i, m in enumerate([C6, D6, F6, G6]):
        gc.write("tw_drop_%d" % i, drop(hz(m), i + 11), keep)
    for i, m in enumerate([53, 57, 60]):   # F3, A3, C4
        gc.write("tw_leaf_%d" % i, leaf(hz(m), i + 21), keep)
    for i, notes in enumerate([[F6, G6, A6, C7, D6], [C6, D6, F6, A6, G6]]):
        gc.write("tw_seeds_%d" % i, seeds(notes, i + 31), keep)
    for i in range(2):
        gc.write("tw_rustle_%d" % i, rustle(i + 41), keep)
    for i, m in enumerate([57, 55]):       # A3, G3
        gc.write("tw_bee_%d" % i, bee(hz(m), i + 51), keep)
    for i, (a, b) in enumerate([(A6, C7), (F6, A6)]):
        gc.write("tw_clink_%d" % i, clink(a, b, i), keep)
    for i, fn in enumerate([house_door, house_clock, house_crockery, house_whistle]):
        gc.write("tw_house_%d" % i, fn(i + 61), keep)


if __name__ == "__main__":
    main(sys.argv[1:])
