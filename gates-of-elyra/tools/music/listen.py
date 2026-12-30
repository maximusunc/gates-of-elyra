#!/usr/bin/env python3
"""Look at music when you can't hear it: what a track is made of, what might be wrong with it, and which others it is like.

    python3 tools/music/listen.py vale --png out.png   # a picture: the notes by voice, the spectrum over time, the loudness
    python3 tools/music/listen.py --compare            # every track in assets/music against every other, nearest first
    python3 tools/music/listen.py --compare DIR        # ... the .ogg files in another folder
    python3 tools/music/listen.py --instrument nylon   # does it play in tune, how fast does it speak, how long does it ring?
    python3 tools/music/listen.py --instrument mine --kit vale

gen_music.py prints the same report after every render. It finds wrong-looking things (notes a semitone apart held together,
mud, a harsh top, a seam); it can't say whether a tune is any good.
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

import fx  # noqa: E402

SR = 44100
ROOT = Path(__file__).resolve().parent.parent.parent
NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
BANDS = [("sub", 20, 60), ("bass", 60, 200), ("low-mid", 200, 500), ("mid", 500, 2000), ("high", 2000, 6000), ("air", 6000, 16000)]
UNPITCHED = {"kick", "snare", "rim", "brush", "hat", "ride", "shaker", "tambourine", "clap", "snapf", "block", "tomtom", "taiko", "doum",
             "tek", "zill", "triangle", "click", "drum", "bubble"}


def name_of(m):
    return NAMES[int(round(m)) % 12] + str(int(round(m)) // 12 - 1)


def frames(x, size=4096, hop=2048):
    mono = x.mean(axis=0)
    k = (len(mono) - size) // hop
    idx = np.arange(size) + hop * np.arange(k)[:, None]
    return np.abs(np.fft.rfft(mono[idx] * np.hanning(size), axis=1))


def features(x):
    s = frames(x)
    f = np.fft.rfftfreq(4096, 1 / SR)
    p = (s ** 2).mean(axis=0)
    tot = p[(f > 20) & (f < 16000)].sum()
    bands = {n: float(p[(f >= a) & (f < b)].sum() / tot) for n, a, b in BANDS}
    # how loud each band sounds, not how much energy it has: a gentle tilt, so the top counts
    q = p * np.maximum(f, 20) ** 0.9
    centroid = float(2 ** (np.sum(np.log2(np.maximum(f, 20)) * q) / q.sum()))
    logs = np.log1p(200 * s / (s.max() + 1e-9))
    flux = np.maximum(np.diff(logs, axis=0), 0).sum(axis=1)
    local = np.convolve(flux, np.ones(15) / 15, "same")
    on = (flux[1:-1] > flux[:-2]) & (flux[1:-1] >= flux[2:]) & (flux[1:-1] > 1.35 * local[1:-1])
    secs = x.shape[1] / SR
    mid, side = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2
    short = [fx.loudness(x[:, i:i + 3 * SR], gate=False) for i in range(0, x.shape[1] - 3 * SR + 1, 3 * SR)]
    rms = np.sqrt(np.mean(x ** 2))
    return {"seconds": secs, "bands": bands, "centroid": centroid, "attacks": float(on.sum() / secs), "punch": float(np.std(flux) / (np.mean(flux) + 1e-9)),
            "width": float(20 * np.log10(np.sqrt(np.mean(side ** 2)) / (np.sqrt(np.mean(mid ** 2)) + 1e-9) + 1e-6)),
            "range": float(np.percentile(short, 95) - np.percentile(short, 10)), "peak_over_rms": float(20 * np.log10(np.max(np.abs(x)) / rms)),
            "short": short}


def rubs(events, pitched):
    """Pairs of notes a semitone (or a semitone and octaves) apart that are HELD together for a third of a second or more."""
    notes = sorted(((e["start"], e["start"] + e["dur"], m, e["voice"], e.get("section", "")) for e in events if e["voice"] in pitched for m in e["midi"]))
    out = {}
    live = []
    for a in notes:
        live = [b for b in live if b[1] > a[0] + 0.33]
        for b in live:
            over = min(a[1], b[1]) - a[0]
            gap = abs(a[2] - b[2])
            if over > 0.33 and gap % 12 in (1, 11) and gap < 26 and not (gap % 12 == 11 and gap > 10):
                key = (name_of(min(a[2], b[2])), name_of(max(a[2], b[2])), *sorted((a[3], b[3])))
                n, longest, first = out.get(key, (0, 0, a[0]))
                out[key] = (n + 1, max(longest, over), first)
        live.append(a)
    return sorted(out.items(), key=lambda kv: -kv[1][0] * kv[1][1])


def report(name, sc, x, facts):
    f = features(x)
    ev = facts["events"]
    pitched = {v for v, i in facts["voices"].items() if i["kind"] not in UNPITCHED}
    out = [f"{name}: {sc.title}", f"  length         {f['seconds']:.1f} s, {sc.length_bars()} bars of {sc.beats} at {sc.tempo:g} bpm, room {sc.room['name']}"]
    out.append("  voices         " + ", ".join(f"{v} ({i['kind']}) {i['lufs']:.0f} dB x{i['notes']}" for v, i in facts["voices"].items()))
    out.append("  balance        " + "  ".join(f"{b} {100 * p:.0f}%" for b, p in f["bands"].items()) + f"   (centre {f['centroid']:.0f} Hz)")
    out.append(f"  movement       {f['attacks']:.1f} attacks a second, loudness range {f['range']:.1f} dB, peaks {f['peak_over_rms']:.0f} dB over the average, "
               f"sides {f['width']:.0f} dB under the middle")
    out.append("  loudness       " + " ".join(f"{b - max(f['short']):.0f}" for b in f["short"]) + "  (every 3 s, dB under its loudest)")
    pcs = np.zeros(12)
    for e in ev:
        if e["voice"] in pitched:
            for m in e["midi"]:
                pcs[int(round(m)) % 12] += min(e["dur"], 4)
    pcs = pcs / (pcs.sum() + 1e-9)
    out.append("  notes used     " + " ".join(f"{NAMES[i]} {100 * pcs[i]:.0f}%" for i in np.argsort(-pcs) if pcs[i] > 0.001))
    warn = []
    r = rubs(ev, pitched)
    if r:
        warn.append("a semitone apart, held together (fine if you meant it): " + "; ".join(
            f"{k[0]}/{k[1]} {k[2]}+{k[3]} x{v[0]} up to {v[1]:.1f} s, first at {v[2]:.0f} s" for k, v in r[:6]))
    low = {}
    for e in ev:
        if e["voice"] in pitched:
            for m in e["midi"]:
                if m < 48:
                    low.setdefault(round(e["start"], 1), []).append(m)
    mud = sum(1 for ms in low.values() if len(ms) > 1 and 0 < min(np.diff(sorted(set(ms))), default=0) < 5)
    if mud > 3:
        warn.append(f"mud: {mud} places with two notes under C3 closer than a fourth")
    if f["bands"]["sub"] > 0.25:
        warn.append("a lot of its energy is under 60 Hz, which a phone can't play at all: is the bass still heard without it?")
    if f["bands"]["high"] + f["bands"]["air"] > 0.12:
        warn.append("a bright, possibly tiring top (over 12% above 2 kHz): this plays under a cosy game for a long time")
    if f["range"] < 2.0:
        warn.append("the same loudness from end to end: nowhere does it breathe")
    step = np.abs(np.diff(x, axis=1)).max(axis=0)
    seam = float(np.max(np.abs(x[:, 0] - x[:, -1])))
    if seam > np.percentile(step, 99.9) * 1.5:
        warn.append(f"a click where it loops ({seam:.3f})")
    out += ["  look at        " + w for w in warn] or ["  look at        nothing stands out"]
    return "\n".join(out)


# --------------------------------------------------------------------------------------- picture

def picture(name, sc, x, facts, path):
    from PIL import Image, ImageDraw
    W, H1, H2, H3 = 1500, 420, 330, 90
    im = Image.new("RGB", (W + 70, H1 + H2 + H3 + 80), (16, 20, 30))
    d = ImageDraw.Draw(im)
    secs = x.shape[1] / SR
    cols = [(255, 170, 90), (110, 200, 255), (160, 235, 140), (255, 120, 160), (200, 160, 255), (255, 235, 120), (120, 240, 220), (230, 230, 230), (190, 150, 110), (140, 150, 255)]
    colour = {v: cols[i % len(cols)] for i, v in enumerate(facts["voices"])}
    ms = [m for e in facts["events"] for m in e["midi"]] or [60]
    lo, hi = min(ms) - 2, max(ms) + 2
    for m in range(int(lo), int(hi) + 1):
        y = 30 + H1 * (1 - (m - lo) / (hi - lo))
        if m % 12 == 0:
            d.line([(60, y), (60 + W, y)], fill=(45, 52, 70))
            d.text((4, y - 6), name_of(m), fill=(150, 160, 180))
    for b in range(sc.length_bars() + 1):
        px = 60 + W * b / sc.length_bars()
        d.line([(px, 30), (px, 30 + H1)], fill=(45, 52, 70) if b % 4 else (80, 90, 115))
    for e in facts["events"]:
        a = 60 + W * (e["start"] % secs) / secs
        b = a + max(2, W * e["dur"] / secs - 1)
        for m in e["midi"]:
            y = 30 + H1 * (1 - (m - lo) / (hi - lo))
            d.rectangle([a, y - 2, min(b, 60 + W), y + 2], fill=colour[e["voice"]])
    tx = 60
    for v, c in colour.items():
        d.text((tx, 10), v, fill=c)
        tx += 9 * len(v) + 16
    s = frames(x)
    f = np.fft.rfftfreq(4096, 1 / SR)
    rows = np.geomspace(16000, 40, H2)
    col = np.linspace(0, len(s) - 1, W).astype(int)
    db = 20 * np.log10(s[np.ix_(col, np.clip(np.round(rows / f[1]).astype(int), 1, len(f) - 1))].T + 1e-6)
    db = np.clip((db - db.max() + 75) / 75, 0, 1)
    rgb = np.stack([np.clip(db * 2.2 - 0.7, 0, 1), np.clip(db * 1.6 - 0.45, 0, 1) ** 1.3, np.clip(0.12 + 1.5 * db * (1.3 - db), 0, 1)], axis=2)
    im.paste(Image.fromarray((rgb * 255).astype(np.uint8)), (60, 40 + H1))
    for hz in (100, 300, 1000, 3000, 10000):
        y = 40 + H1 + H2 * np.log(16000 / hz) / np.log(16000 / 40)
        d.text((4, y - 6), f"{hz} Hz", fill=(150, 160, 180))
    k = x.shape[1] // W
    env = np.abs(x[:, :k * W]).max(axis=0).reshape(W, k).max(axis=1)
    y0 = 50 + H1 + H2 + H3
    for i, e in enumerate(env):
        d.line([(60 + i, y0), (60 + i, y0 - H3 * e)], fill=(110, 150, 190))
    im.save(path)
    print("wrote", path)


# ------------------------------------------------------------------------------- one against another

def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype="<f4").reshape(-1, 2).T.astype(float)


def _heard(path):
    return features(load(path))


def compare(folder):
    from concurrent.futures import ProcessPoolExecutor
    names, rows = [], []
    paths = sorted(Path(folder).glob("*.ogg"))
    with ProcessPoolExecutor() as pool:
        found = list(pool.map(_heard, paths))
    for p, f in zip(paths, found):
        names.append(p.stem)
        # what sets one sound apart from another at a distance, each on a scale where 1 is a plain difference
        rows.append([np.log2(f["centroid"]) / 0.5, np.log2(f["attacks"] + 0.4) / 0.5, f["punch"] / 0.2, f["range"] / 3.0, f["width"] / 5.0, f["peak_over_rms"] / 3.0]
                    + [10 * np.log10(f["bands"][b] + 1e-3) / 6.0 for b, _, _ in BANDS])
    m = np.array(rows)
    dist = np.sqrt(((m[:, None] - m[None]) ** 2).mean(axis=2))
    np.fill_diagonal(dist, np.inf)
    order = np.argsort(dist.min(axis=1))
    print("world          nearest other     how far   (under 0.5: hard to tell apart by sound alone; tunes aren't compared)")
    for i in order:
        near = np.argsort(dist[i])[:2]
        print(f"{names[i]:14s} {names[near[0]]:16s} {dist[i][near[0]]:.2f}      then {names[near[1]]} {dist[i][near[1]]:.2f}")
    up = dist[np.triu_indices(len(names), 1)]
    print(f"average distance between any two: {up.mean():.2f}; average to the nearest: {dist.min(axis=1).mean():.2f}")


def instrument(kind, kit_name=None):
    from palette import PALETTE
    from render import load_kit
    from synth import VOICES
    kit = load_kit(kit_name)
    fn = {**VOICES, **PALETTE, **(getattr(kit, "VOICES", {}) if kit else {})}[kind]
    print(f"{kind}: {(fn.__doc__ or '').strip().splitlines()[0] if fn.__doc__ else ''}")
    for m in (36, 48, 60, 72, 84):
        y = fn(m, 1.0, 1.0, np.random.default_rng(1))
        want = 440 * 2 ** ((m - 69) / 12)
        seg = y[int(0.25 * SR):int(0.9 * SR)]
        line = f"  {name_of(m):4s} {len(y) / SR:4.1f} s, peak {np.max(np.abs(y)):.2f}"
        e = np.abs(y)
        e = np.convolve(e, np.ones(220) / 220, "same")
        line += f", speaks in {1000 * np.argmax(e > 0.7 * e.max()) / SR:.0f} ms, half gone at {np.max(np.nonzero(e > 0.5 * e.max())) / SR:.2f} s"
        if kind not in UNPITCHED and len(seg) > 2000:
            size = 1 << 19
            sp = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), size))
            fr = np.fft.rfftfreq(size, 1 / SR)
            near = [(np.max(sp[(fr > want * k * 0.94) & (fr < want * k * 1.06)]), k) for k in (1, 2, 3)]
            k = max(near)[1]
            band = (fr > want * k * 0.94) & (fr < want * k * 1.06)
            got = fr[band][np.argmax(sp[band])] / k
            line += f", {1200 * np.log2(got / want):+.0f} cents"
        print(line)


def main(argv):
    if "--compare" in argv:
        rest = [a for a in argv if not a.startswith("--")]
        compare(rest[0] if rest else ROOT / "assets" / "music")
    elif "--instrument" in argv:
        instrument(argv[argv.index("--instrument") + 1], argv[argv.index("--kit") + 1] if "--kit" in argv else None)
    else:
        from render import render
        name = argv[0]
        sc, x, facts = render((ROOT / "tools" / "music" / "scores" / f"{name}.score").read_text(), name)
        print(report(name, sc, x, facts))
        if "--png" in argv:
            picture(name, sc, x, facts, argv[argv.index("--png") + 1])


if __name__ == "__main__":
    main(sys.argv[1:])
