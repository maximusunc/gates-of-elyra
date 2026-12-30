"""Lingerlong's own: a pair of wire brushes going round on a snare, and the room the trio is playing to."""

import numpy as np

import fx
from palette import SR, TAU, harmonics, hiss, modes, secs


def stir(midi, dur, vel, rng):
    """One turn of the brush round the snare's head: it leans into the beat, and gets brighter as it speeds up. Each turn
    overlaps the next, so it never quite stops."""
    d = max(dur, 0.1)
    t = secs(d + 0.16)
    turn = np.sin(np.pi * np.clip(t / (d + 0.16), 0, 1))
    push = np.exp(-((t - 0.10) / 0.09) ** 2)
    low = hiss(len(t), 450, 1900, rng)
    top = hiss(len(t), 1900, 5200, rng)
    return 0.4 * vel * turn ** 0.7 * (low * (0.55 + 0.3 * push) + top * (0.16 + 0.5 * push))


def tap(midi, dur, vel, rng):
    """The other brush, patted flat on the skin: a soft slap, a little drum under it, the wires after."""
    t = secs(0.32)
    slap = hiss(len(t), 500, 4200, rng) * np.exp(-t / 0.028)
    wires = hiss(len(t), 1800, 5200, rng) * np.exp(-t / 0.085)
    skin = np.sin(TAU * (178 * t - 0.6 * np.exp(-t / 0.02))) * np.exp(-t / 0.055)
    return 0.7 * vel * (slap + 0.3 * wires + 0.4 * skin) * np.clip(t / 0.005, 0, 1)


def thin_ride(midi, dur, vel, rng):
    """A thin old ride cymbal touched with a brush: so many overtones that none of them whistles."""
    t = secs(1.3)
    y = np.zeros_like(t)
    for f in np.geomspace(1500, 7600, 34) * np.random.default_rng(5).uniform(0.96, 1.04, 34):      # (always the same cymbal)
        y += np.sin(TAU * f * t + rng.uniform(0, 6.28)) * np.exp(-t / (0.42 * (2500 / f) ** 0.6))
    wash = hiss(len(t), 3500, 8000, rng) * (np.exp(-t / 0.012) + 0.25 * np.exp(-t / 0.25))
    return 0.25 * vel * (0.12 * y + wash) * np.clip(t / 0.002, 0, 1)


VOICES = {"stir": stir, "tap": tap, "thin_ride": thin_ride}


K = 10      # the murmur has nothing over 1 kHz in it, so it's made at a tenth of the rate (and every Hz below is ten times too big)


def _slow(m, lo, hi, rng):
    return fx.noise_loop(m, lo * K, hi * K, rng, stereo=False)


def _talkers(m, rng):
    out = np.zeros((2, m))
    for pitch, pan in ((104, -0.7), (122, 0.55), (138, -0.25), (187, 0.8), (205, -0.5), (228, 0.2)):
        ph = np.cumsum(pitch * 2 ** (0.12 * _slow(m, 0.3, 2.2, rng))) * K / SR
        ph *= round(ph[-1]) / ph[-1]                                    # whole turns, so it meets itself at the seam
        said = harmonics(TAU * ph, [1 / k ** 0.8 for k in range(1, 13)], 2000, pitch)
        oh = fx.resonate(said, [(430 * K, 10, 2.0), (820 * K, 5, 2.0)])
        ah = fx.resonate(said, [(640 * K, 10, 2.0), (1150 * K, 6, 2.0)])
        mouth = 0.5 + 0.5 * np.tanh(1.5 * _slow(m, 1.0, 4.5, rng))
        syllable = np.clip(_slow(m, 1.8, 5.0, rng) + 0.35, 0, None) ** 1.3
        talking = 0.5 + 0.5 * np.tanh(3 * (_slow(m, 0.05, 0.3, rng) - 0.2))      # they stop and listen too
        side = np.array([[np.cos((pan + 1) * np.pi / 4)], [np.sin((pan + 1) * np.pi / 4)]])
        out += side * (oh * (1 - mouth) + ah * mouth) * syllable * talking
    out = fx.lowpass(fx.highpass(out, 160 * K), 900 * K, 1)             # through the room: no consonants, so no words
    return out / np.sqrt(np.mean(out ** 2)) + 0.25 * fx.noise_loop(m, 150 * K, 700 * K, rng, slope=-3)


def bed(n, sc, rng):
    """People at the other tables, too far off to make out a word, and a glass set down now and then."""
    out = np.fft.irfft(np.fft.rfft(_talkers(n // K, rng)), n) * K
    for i in range(11):
        at = (i + rng.uniform(0.15, 0.85)) * n / SR / 11
        f, pan = rng.uniform(1900, 3000), rng.uniform(-0.9, 0.9)
        glass = modes(f, [(1, 1, 0.16), (2.32, 0.4, 0.07), (4.1, 0.12, 0.03)], 0.9, 0.002)
        fx.place(out, glass, at, rng.uniform(0.5, 1.1), pan)
        if rng.uniform() < 0.4:                                         # two glasses touched together
            fx.place(out, glass, at + rng.uniform(0.09, 0.16), 0.4, pan)
    return out


def master(x, sc, rng):
    """An old club recording: a soft top, with the brushes' and the ride's highest hiss in the middle. The trio still sits
    left to right."""
    mid = fx.lowpass((x[0] + x[1]) / 2, 8000, 6)
    side = fx.lowpass((x[0] - x[1]) / 2, 3000, 4)
    return np.stack([mid + side, mid - side])
