"""Render a parsed Score to a seamlessly looping stereo track.

Each voice is played into a loop of its own (what rings past the end comes round to the start), gets its own effects, is set
to its level, and is sent to the room. Every step wraps round the loop's end, so there is no seam to hide.

A world's kit, kits/<name>.py, is loaded if it's there. All of these are optional:
    VOICES = {"name": fn}            instruments of its own (see palette.py for the building blocks)
    FX = {"voice": fn(bus, sc)}      something more done to one voice (its bus is a (2, n) loop)
    def events(sc, rng)              more notes than the grid can say: [{voice, start, dur, midi: [..], vel}]
    def when(sc, t)                  a tempo that leans: the grid's time t -> when it's really played (seconds, both)
    def bed(n, sc, rng)              (2, n): wind, water, a room's murmur. Set `bed=-34` on the score's `master` line for its level
    def master(x, sc, rng)           the last word on the whole mix
"""

import importlib.util
import inspect
from pathlib import Path

import numpy as np

import fx
from palette import PALETTE
from score import Score
from synth import SR, VOICES

KITS = Path(__file__).resolve().parent / "kits"
SOFT_PADS = ("pad", "saws", "section", "haze", "strings", "harmonium", "choir")
# Voice options render.py deals with; anything else on a voice line is for the instrument.
MIX = {"name", "kind", "octave", "gain", "level", "pan", "spread", "reverb", "delay", "note", "lead", "lp", "hp", "echo", "echo_fb",
       "echo_mix", "echo_tone", "chorus", "trem", "trem_depth", "autopan", "drive", "crush", "duck", "duck_depth", "width", "human"}


def load_kit(name):
    path = KITS / f"{name}.py"
    if not name or not path.exists():
        return None
    spec = importlib.util.spec_from_file_location(f"kit_{path.stem.replace('-', '_')}", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _revoice(events):
    """Voice-lead a pad: place each chord's tones nearest the previous chord's, so the harmony glides instead of jumping
    between root positions."""
    prev_center = None
    for e in events:
        notes = e["midi"]
        if len(notes) < 2:
            continue
        home = float(np.mean(notes))
        center = home if prev_center is None else 0.7 * prev_center + 0.3 * home
        e["midi"] = sorted({min((m % 12 + 12 * o for o in range(2, 8)), key=lambda c: abs(c - center)) for m in notes})
        prev_center = float(np.mean(e["midi"]))


def _effects(bus, v, sc, starts):
    if "hp" in v:
        bus = fx.highpass(bus, v["hp"])
    if "drive" in v:
        bus = fx.drive(bus, v["drive"])
    if "crush" in v:
        bus = fx.crush(bus, v["crush"])
    if "lp" in v:
        bus = fx.lowpass(bus, v["lp"])
    if "chorus" in v:
        bus = fx.chorus(bus, 3.0, 0.6, v["chorus"])
    if "trem" in v:
        bus = fx.tremolo(bus, v["trem"], v.get("trem_depth", 0.5))
    if "autopan" in v:
        bus = fx.tremolo(bus, v["autopan"], 0.8, 1.0)
    if "echo" in v:
        bus = fx.echo(bus, v["echo"] * sc.step_seconds, v.get("echo_fb", 0.4), v.get("echo_mix", 0.35), True, v.get("echo_tone", 3500.0))
    if "duck" in v:
        bus = fx.duck(bus, starts.get(v["duck"], []), v.get("duck_depth", 0.5))
    if "width" in v:
        bus = fx.width(bus, v["width"])
    return bus


def render(text, name=""):
    """(Score, the loop as (2, n), facts about it)."""
    sc = Score(text)
    kit = load_kit(name)
    rng = np.random.default_rng(sc.seed)
    n = int(round(sc.length_bars() * sc.steps_per_bar * sc.step_seconds * SR))
    fit = 1.0
    if n % 4410:                            # a length the FFT likes: the whole track is stretched by under 0.05%
        fit = (round(n / 4410) * 4410) / n
        n = round(n / 4410) * 4410
    events = sc.events()
    if kit and hasattr(kit, "when"):
        for e in events:
            a, b = kit.when(sc, e["start"]), kit.when(sc, e["start"] + e["dur"])
            e["start"], e["dur"] = a, b - a
    if kit and hasattr(kit, "events"):
        for e in kit.events(sc, rng):
            events.append({"vel": 1.0, "bend": 0.0, "accent": True, "beat": -1, "section": "", **e})
    instruments = {**VOICES, **PALETTE, **(getattr(kit, "VOICES", {}) if kit else {})}

    starts = {}
    for e in events:
        e["start"] *= fit
        e["dur"] *= fit
        starts.setdefault(e["voice"], []).append(e["start"])

    dry = np.zeros((2, n))
    send = np.zeros((2, n))
    facts = {"voices": {}, "events": events, "fit": fit}
    for vname, v in sc.voices.items():
        mine = sorted((e for e in events if e["voice"] == vname), key=lambda e: e["start"])
        if not mine:
            continue
        kind = v["kind"]
        if kind not in instruments:
            raise ValueError(f"voice {vname}: no instrument called {kind!r}")
        fn = instruments[kind]
        takes = inspect.signature(fn).parameters
        opts = {k: x for k, x in v.items() if k not in MIX}
        for k in opts:
            if k not in takes:
                raise ValueError(f"voice {vname}: {kind} has no option {k!r} (it has {[p for p in takes][4:]})")
        if v.get("lead", 1.0 if kind in SOFT_PADS else 0.0):
            _revoice(mine)
        human = v.get("human", 0.0 if kind in SOFT_PADS else sc.human)
        bus = np.zeros((2, n))
        takes_of = {}                       # notes already played: each is kept as up to 4 different takes, used in turn

        def play(m, dur, vel, more):
            touch = max(1, round(vel * 5)) / 5      # (some instruments change with how hard they're played)
            key = (m, round(dur, 2), touch, tuple(sorted(more.items())))
            count, takes = takes_of.setdefault(key, [0, []])
            takes_of[key][0] += 1
            if len(takes) < 4:
                takes.append(fn(m, dur, touch, rng, **more))
            return takes[count % 4] * (vel / touch)

        for e in mine:
            vel = e["vel"] * (1.0 if e["accent"] else 0.82) * rng.uniform(0.88, 1.0) * (1.06 if e["beat"] == 0 and e["accent"] else 1.0)
            if "level" not in v:
                vel *= v.get("gain", 0.5)
            pan = float(np.clip(v.get("pan", 0.0) + v.get("spread", 0.0) * rng.uniform(-1, 1), -1, 1))
            more = dict(opts, bend=e["bend"]) if e["bend"] and "bend" in takes else opts
            start = e["start"] + rng.normal(0.0, human)
            for m in e["midi"]:
                fx.place(bus, play(m, e["dur"], vel / np.sqrt(len(e["midi"])), more), start, 1.0, pan)
        bus = _effects(bus, v, sc, starts)
        if kit and vname in getattr(kit, "FX", {}):
            bus = kit.FX[vname](bus, sc)
        if "level" in v:
            bus = bus * 10 ** ((v["level"] - fx.loudness(bus)) / 20)
        facts["voices"][vname] = {"kind": kind, "notes": len(mine), "lufs": round(fx.loudness(bus), 1)}
        dry += bus
        send += v.get("reverb", 0.35) * bus

    if sc.room["name"] not in fx.ROOMS:
        raise ValueError(f"no room called {sc.room['name']!r}: {sorted(fx.ROOMS)}")
    room = {**fx.ROOMS[sc.room["name"]], **{k: x for k, x in sc.room.items() if k != "name"}}
    out = dry + room["wet"] * fx.reverb(send, fx.room_ir(**room))

    if kit and hasattr(kit, "bed"):
        bed = kit.bed(n, sc, rng)
        bed = bed * 10 ** ((sc.master.get("bed", -34.0) - fx.loudness(bed)) / 20)
        facts["voices"]["(bed)"] = {"kind": "bed", "notes": 0, "lufs": round(fx.loudness(bed), 1)}
        out = out + bed
    if "tape" in sc.master:
        out = fx.tape(out, sc.master["tape"], sc.master.get("flutter", 0.4 * sc.master["tape"]))
    if "lp" in sc.master:
        out = fx.lowpass(out, sc.master["lp"])
    if "width" in sc.master:
        out = fx.width(out, sc.master["width"])
    if kit and hasattr(kit, "master"):
        out = kit.master(out, sc, rng)
    out = fx.highpass(out, 28, 1)           # nothing useful down there, only headroom lost
    out = out * 0.89 / np.max(np.abs(out))  # -1 dBFS for now; gen_music.py then sets its loudness (TARGET_LUFS)
    return sc, out, facts
