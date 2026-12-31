# Background music

Each world can have one looping track. Like the pixel art, the music is **written by hand as text
and rendered by a script**. The synth is numpy only, with no samples, so there is nothing to
license. The rendered `.ogg` files are committed.

```
python3 tools/gen_music.py            # render every score in scores/ to assets/music/<name>.ogg
python3 tools/gen_music.py vale       # just one
python3 tools/gen_music.py vale --wav # also write assets/music/vale.wav to audition (don't commit it)
python3 tools/gen_music.py vale --png /tmp/vale.png   # also draw it: the notes, the spectrum, the loudness
```

Needs `numpy` and `ffmpeg` with libvorbis (and Pillow for `--png`). A two-minute track renders in under a minute. Each render
prints a report (`listen.py`): the balance from low to high, how loud each voice is, how it breathes, which notes it uses, and
anything that looks wrong.

## Files

- `scores/<world>.score`: the music, one text file per world.
- `kits/<world>.py`: what belongs to that world alone (instruments, a background bed, effects, notes a grid can't say). Optional.
- `score.py`: reads a score into note events.
- `synth.py`: the first, soft instruments. `palette.py`: the wider set, and the building blocks for making more.
- `fx.py`: rooms, filters, echo, chorus, tape, beds of noise, loudness.
- `render.py`: plays each voice into a loop of its own, sets its level, sends it to the room. Everything wraps round the loop's
  end, so there is no seam.
- `listen.py`: looks at a track, compares all of them (`--compare`), or tries one instrument (`--instrument nylon`).

## The score format

```
title The Vale
tempo 72          # beats per minute
beats 4           # beats per bar
steps 2           # grid steps per beat (2 = eighth notes, so 8 tokens a bar; 3 = triplets or 6/8, 4 = sixteenths)
seed  7           # the small random timing and loudness wobble, so a render is repeatable
swing 0.62        # where the off-beat falls (0.5 straight, 0.66 a full swing); needs steps 2 or 4
human 0.010       # how loosely it is played, in seconds (default 0.007; 0 is a machine)
room  parlour rt=0.9            # one room for everybody (below); any of its settings can be changed
master bed=-36 tape=0.4 lp=9000 width=0.8    # the kit's bed level, tape wobble, a darker top, narrower (0 is mono)

voice gtr   kind=nylon   octave=3  level=-20 pan=-0.25 reverb=0.35 bright=0.5
voice lead  kind=clarinet          level=-18 pan=0.2   echo=3 echo_fb=0.3

[a1]                                   # a section; it is as long as its chords line
chords | Fmaj7 | Am7/E | Bbmaj7 | Csus4 C |   # two chords in a bar split it in half
gtr    | 1 . 3 . 2 . 4 3 |             # 1 bar (or 2, or 4) goes round for the whole section
lead   | A4 - - C5 - - F5 - | % | G4>A4 - - - - - . . | D5! - C5? - A4+C5 - - - |
level  | lead=-3                       # in this section, that voice is 3 dB softer

play intro a1 a2 b c a1 a2             # the order; the end loops back to the start
```

Tokens, one per grid step:

| token | meaning |
|---|---|
| `A4`, `C#5`, `Bb3` | a note (`E4v`, `F4^`: a quarter tone flat, sharp) |
| `1` `2` `3` `4` ... | a tone of the bar's chord, counting up from its root in the voice's octave (`5` on a four-note chord is the root an octave up). Add `'` for an octave up, `,` for an octave down. |
| `0` | the chord's bass note: its root, or what follows the slash in `C/E` |
| `*` | the whole chord (pads). Each chord is voiced close to the one before it. |
| `x` | a hit, for drums; the voice's `note=` tunes it (60 is as designed) |
| `A4+C5+E5` | several notes at once |
| `G4>A4` | starts on G4 and slides up to A4 (instruments with a `bend`) |
| `A4!` `A4?` | played harder, softer |
| `-` | hold the previous note |
| `.` | rest |
| `%` | (a whole bar) the bar before it again |

Chords: a root (`C`, `F#`, `Bb`) plus one of: nothing (major), `m`, `5`, `6`, `m6`, `69`, `7`, `9`, `13`, `7b9`, `7#5`, `7sus4`, `maj7`,
`maj9`, `maj7#11`, `m7`, `m9`, `m11`, `mmaj7`, `m7b5`, `dim`, `dim7`, `aug`, `add4`, `add9`, `madd9`, `sus2`, `sus4`; then `/G` for another note in the bass.

**Voice options.** `kind`, `octave` (for chord tones, `*` and `0`), `level` (how loud it SOUNDS while it plays, in dB; see below), `pan`
(-1 to 1), `spread` (random pan per note), `reverb` (how much goes to the room), `delay` (every note this many steps late: an echo, a
reflection), `lead=0/1` (whether chords are voiced close to the last one; on for pads), `human`. Effects: `hp` / `lp` (Hz), `echo` (steps) with `echo_fb`
`echo_mix` `echo_tone`, `chorus` (0-1), `trem` (Hz) with `trem_depth`, `autopan` (Hz), `drive` (0-1), `crush` (bits), `width`, `duck=<voice>` with
`duck_depth` (dips each time that voice plays). **Anything else is passed to the instrument** (`bright=`, `vowel=`, `felt=`...: its own arguments).

**Levels.** `level` measures the voice after its effects and sets how loud it seems, only while it's playing, so a mix is written down rather than
guessed: about -18 for what you follow, -20 for a bass, -24 to -28 for what accompanies, -28 to -34 for drums and shimmer. The finished file is brought to
the same loudness as every other, so only the differences matter.

A `#` starts a comment only at the start of a line or after a space, so `C#5` and `F#` are notes.

## Rooms

One per track, and it does a lot to set a world apart: `dry`, `parlour`, `club`, `hall`, `cathedral`, `cave`, `outdoors`, `canyon` (late, separate answers off
far walls), `plate`, `void`, and `soft` (the one every track used to share). Settings: `rt` (seconds to die away), `pre` (seconds before it answers), `tone` (Hz),
`early` (how strong the first reflections are), `wet`.

## Instruments (`kind`)

From `palette.py` (read each one's line there, and its options):

- **plucked:** `nylon` `steel` `twang` `lute` `oud` `silk` `banjo` `ukulele` `dulcimer` `pizz` `upright` `harpsichord`
- **keys and mallets:** `piano` (`felt=`) `rhodes` `vibes` `glock` `xylo` `mbira` `handpan` `steelpan` `gong`
- **bowed:** `cello` `viola` `fiddle` `section`
- **blown and reeds:** `whistle` `recorder` `panpipe` `ocarina` `bamboo` `lips` (somebody whistling) `clarinet` `bassoon` `oboe` `horn` `muted` `concertina` `harmonium` `pipes`
- **voices:** `choir` (`vowel=` 0 oo, 1 ah, 2 oh, 3 humming; `singers=`)
- **electronic:** `fmbell` `saws` `arp` `chip` `sub` `ribbon`
- **drums:** `kick` `snare` `rim` `brush` `hat` `ride` `shaker` `tambourine` `clap` `snapf` `block` `tomtom` `taiko` `doum` `tek` `zill` `triangle` `bubble` `click`

From `synth.py`, all soft and rounded: `pad` `bass` `kalimba` `musicbox` `chime` `flute` `reed` `strings` `glass` `marimba` `toypiano` `koto` `harp` `bowl` `drone` `drum` `pulse`
`synthbass` `synthlead` `epiano` `haze` `prism`.

## A kit: what one world has to itself

`kits/<world>.py` is picked up by its name. Everything in it is optional:

```python
import numpy as np
import fx
from palette import curve, env, harmonics, hiss, modes, secs, string, hz

def reedling(midi, dur, vel, rng, bend=0.0):          # an instrument: one mono note
    t = secs(dur + 0.2)
    return vel * harmonics(curve(midi, t, rng, bend), [1, 0.3], 8000, hz(midi)) * env(t, dur)

VOICES = {"reedling": reedling}                        # then: voice x kind=reedling

FX = {"x": lambda bus, sc: fx.tremolo(bus, 3)}         # more done to one voice

def bed(n, sc, rng):                                   # wind, water, a murmur: (2, n); its level is `master bed=-36`
    return fx.noise_loop(n, 200, 1200, rng, slope=-3) * fx.swell(n, 5, rng)

def events(sc, rng):                                   # notes a grid can't say
    return [{"voice": "x", "start": 3.2, "dur": 0.5, "midi": [72], "vel": 0.8}]

def when(sc, t):                                       # a tempo that leans: the grid's time -> when it's played (both in s)
    return t + 0.02 * math.sin(t)

def master(x, sc, rng):                                # the last word on the mix
    return x
```

Everything is done to the finished loop, so use the `fx` functions (they wrap round) and keep any slow wobble to a whole number of
cycles (`fx.cycles`), or you'll make a seam.

## The worlds' tracks

All written afresh on 2026-12-30, one at a time, each from its own world: what the place is made of, what happens there, how it
moves. Each score says at the top what it's for, and what happens in it as it goes. They loop after about two minutes. (`home.score`
is every player's home.) A new one should sound like none of these: `python3 tools/music/listen.py --compare` lists each track's
nearest neighbour, and under 0.5 is too near.

| World | Key, tempo | What you hear |
|---|---|---|
| The Vale | F major, 4/4, 88, light lilt | Fingerpicked nylon guitar, clarinet, cello, upright bass, a hand patting the guitar's wood, no pad: friends round the hearth passing the tune along, while a bird across the brook learns it and gets it right at the end |
| Home | C major, 3/4, 68, rubato | One felted upright piano (hammer knock, worn tuning, dampers, pedal) and a low fire. The Vale's tune half-remembered, found, reharmonised, picked out alone, then in the left hand |
| Riverbank | G major with a flat seventh, 6/8, dotted quarter 61 | A hammered dulcimer that is the river (waves, eddies in fours and fives, sudden stills), a tin whistle with cuts, slides and rolls, plucked upright bass; boots on the bridge's planks, two sticks racing 4 against 3; a stream of thousands of small bubbles; a still pool with one held note |
| The Bazaar | D hijaz, turning to G minor and a bright D; 4/4, 106 | Oud and clarinet each playing the tune their own way, concertina, goblet drum with hand-written fills, skin bass lute, claps, a far seller's call, market murmur, a free oud solo when the drum stops |
| The Ruin | E phrygian to E major and back, unmeasured (4/4 grid), 50 | A plainchant for low voices, answered from far off, then in parallel fifths over a held note; a great soft bell, lamp tones, low strings once, in a six-second stone room |
| The Maze | G mixolydian (F# at cadences, G dorian in the middle), 3/4, 114 | Lute, three sizes of recorder, viol, tabor, tiny bell in a small hall. Two recorders in strict canon, two bars apart; a dead end that knocks, stops and is played backwards; everyone in step at the heart |
| Nocthollow | D lydian on the overtone series, no beat: cycles of 7.15, 11 and 13 s that meet only at the loop | A vast sleeper's breath, blooms opening late and stretched, a creature's gliding call answered across the dark, its young, falling stars, spores |
| Bobbledown | Bb major, 12/8, 112 | A steel pan has the tune over a wobbling bubble bass that slides into its notes; jelly people answer "boo-bah"; mouth pops for drums. Twice the Old Burbler breathes: the band goes under water, a huge bubble rises and pops |
| Clickton | C major (trio in F), 4/4, 126, light swing | A brick drum kit up front, a too-small stride piano, and a plastic band: melodica, rubber-band bass, chopped ukulele, clanking toy piano, a toy car's beeper; built from one click and one note, then taken apart |
| Drifthallow | D pentatonic (D E G A B) with one F#, free 4/4, 56 | A bamboo flute played a whole breath at a time, a few low zither strings pressed up after the pluck, a wood clack answered by the pines, ice settling, wind mostly in the silences. The first call returns with notes missing, like prints filling in |
| Dozewood | Ab major, 3/4, 56, slowing at every phrase end | A tired music box with a broken Db tooth, three people humming, quilted felt piano, yarn-wound string, on worn tape over sleeping breath and a cat's purr. They nod off, the box runs down before its last note, and that note falls as the loop comes round and the key is turned |
| Steamhollow | D minor pentatonic (a little Bb, E), 4/4, 72 | A low two-stringed fiddle slurred in whole phrases, a wet-bent zither, two roof leaks dripping out of step, bamboo knocks with dotted echo, a far barrel drum on beat 3, a deer-scarer that fills, tips and knocks; phrase ends dissolve into mist |
| Hollowsong | E minor pentatonic (F#, C, C# as colour), 6/8, 63 | Low tremolo guitar, a whistler, a far-off harmonica, brushed sand, one skin drum. The canyon plays too: every note returns a bar later off the far wall, and the tune is a round with it |
| Underroot | C# minor (natural), 12/8, 76 | Buzzing thumb piano in a gourd (thumb in twos, fingers in threes), felt heart-drum, sparse plucked bass, drops at four depths each with its own echo, nib scratches; a higher thumb piano leads and you follow; your light goes out, and the small folk's acorn-cup jig nears and stops one note short |
| Lanternfold | D minor to D major, swung 3/4, 120 | A poor cabaret pit band for tonight's play: a storyteller humming through comb and paper, a wheezing reed fairground organ, tuba (oom-pah, then the villain), brushes, a bowed saw, thumbs along the comb's teeth; close, dark, nearly mono |
| Stillglass | E major with a lydian A# that comes from the lake, 6/4, 64 | A glass harp on the left; its underwater twin on the right plays the exact inversion. Wet-rim glasses hum only E, G#, B. A skipping stone whose reflection skips on alone |
| Ebbmere | A major with a mixolydian G, 6/8, 50 | Concertina sea-song, steel guitar, strummed ukulele, answering fiddle, three rough voices humming the refrain, a boot on planks. Fourteen separate waves break where the tune breathes; the band ebbs to one concertina note |
| Loftreach | G lydian, 7/8 (2+2+3), 206 eighths a minute | Capoed bouzouki, two panpipes calling across, swelling violins, a pennant; no bass until halfway, then skin drum and upright; wind crosses left to right, hums in the kite lines and pushes the strings right |
| Thimblewick | F major (picnic in Bb), 3/4, 152 | Scurrying pizzicato, glockenspiel, grass-straw whistle and chattering clarinet; a giant (bassoon, bass, boot tread) hums their tune four times slower; a bee flies left to right; oboe picnic; a dead stop, then on |
| Farmeadow | D major / D mixolydian, cut time, 102 to the boot | A string band on a porch: slurring, biting fiddle with open-string drones, clawhammer banjo, boom-chick guitar, upright bass, boots on boards. The band changes as you walk: all; banjo and boot; fiddle alone under a skylark; guitar on its low strings; everyone, with a second fiddle and a dancer |
| Ohmstead | A minor, 4/4, 112 | A `neon` lead (you) and a rounder `amber` one (your companion), a sixteenth-note sequencer whose filter opens over whole sections, off-beat synth bass, ducked saws, soft kick, runners in threes. One lamp blinks, lines light up, the power fails to a hum and the lamp, then sweeps back |
| Glintwold | A lydian, 15/8, eighths at 132 | Marimbas and vibraphone in cells of 3, 5 and 7 that land together only when the light changes colour: gold A, sea-green F# dorian, rose E, violet B mixolydian, gold. One marimba slides ahead until it comes home and the stone joins. A cut-crystal lead, breathing low clarinets |
| Lingerlong | D major, 4/4 swung, 88 | A late house trio (stirred brushes, double bass, electric piano) with vibes and muted trumpet sharing a 32-bar AABA tune, a written-out piano solo, bass alone with finger snaps, a murmuring room |
| Glyphfall | E dorian, 4/4, 84 (swung sixteenths) | A typewriter types the paths' sentences (one character a sixteenth, each letter its own key), over prepared piano, upright bass, soft beat and a hum. A phrase is struck out and corrected. The last "and" is one key: the only G# |

Some worlds have things that sound in tune with their music (Dozewood's chimes, Bobbledown's bubbles, Hollowsong's harps, Glintwold's
spires, Steamhollow's bells, Stillglass's and Underroot's hums, Thimblewick's whistle), so their keys are fixed: keep them.

Keep a file under about 1.7 MB (the Vale and home under 1.1 MB: those two are in the first download, every other is fetched with its
world). Length is what costs; don't cut the treble to save bytes, or it goes dull. A render takes about 1 GB of memory, so don't run
many at once.

## Hooking a track to a world

Put a `music` block in the world's seed spec (`server/priv/world_seeds/<world>.json`). Most seeds are
written by a generator (`tools/gen_<world>_world.py`, `tools/gen_bazaar_world.py`, `tools/generate_maze.py`),
so add it there too. A home's comes from the `base` of `server/priv/home/home.json`.

```json
"music": { "track": "res://assets/music/vale.ogg", "volume_db": -22 }
```

`volume_db` is the listening level in the game. `gen_music.py` brings every file to the same
loudness, **-16 LUFS** (perceived loudness, measured with ffmpeg's `ebur128`), so `volume_db` means the
same thing in every world: **-22** plays a track at about **-44 LUFS**, quiet background. (6 dB of that is
`TRIM_DB` in `music_player.gd`: at -38 the owner found the music too loud. Change that one number to turn every
track up or down together; the sounds stay where they are.) For scale,
console games aim their *whole* sound (dialogue, effects and music together) at about -24 LUFS, and
handhelds at about -18. Start new worlds at -22 and nudge from there.

The `Music` autoload (`scripts/presentation/music_player.gd`) crossfades between worlds, and a world
with no `music` block fades to quiet. The gear menu's **Sound** sheet has a volume slider. Its middle
(the default) is the level the world asks for, the right end is 12 dB louder and the left end is off.
The choice is saved in `user://settings.json`.

For a world other than the Vale, check after a pack build that its track went into that world's pack
(`tools/packs`), not the base.
