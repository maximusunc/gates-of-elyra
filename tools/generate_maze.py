#!/usr/bin/env python3
"""Generate the hedge-maze world seed (server/priv/world_seeds/maze.json).

A gigantic, server-canonical hedge maze. The maze is a PERFECT maze (exactly one
path between any two cells) carved by a recursive-backtracker, so the centre is
always reachable from the south entrance. Walls become tall HEDGE segments; the
generator merges colinear walls into long runs so the world is a few hundred
hedges, not thousands of little ones.

Layout:
  * A square grid of NxN corridor cells, walls (hedges) between and around them.
  * A 3x3 open PLAZA at the dead centre with the portal back to the Vale in the
    middle of it. Reaching it pays 10 coins (server-authoritative; see
    world_channel.ex).
  * A single ENTRANCE gap in the south perimeter; the player spawns just inside it, with
    a portal home standing in the gap behind them. Both portals lead to the Vale's Gateway.

Geometry is data-only: world_controller/solids/world_art read the "hedges" array
(segments with a thickness) the same way the Ruin reads its columns. Re-run this
to retune size/spacing; commit the regenerated maze.json.

  python3 tools/generate_maze.py
"""

import json
import os
import random

# ── Tunables ─────────────────────────────────────────────────────────────────
SEED = 0xC0FFEE          # fixed, so the maze is identical every regenerate
CELLS = 19               # NxN corridor cells (odd → a single centre cell). "Gigantic".
CORRIDOR = 72.0          # walkable width of a corridor (px)
HEDGE = 28.0             # hedge wall thickness (px)
PLAZA_RADIUS = 1         # plaza is (2*PLAZA_RADIUS+1) cells square, centred
PAD = 22.0               # thin margin between the perimeter hedge and the world bounds

WORLD_ID = "maze"
VALE_ID = "11111111-1111-1111-1111-111111111111"
OUT = os.path.join(os.path.dirname(__file__), "..", "server", "priv", "world_seeds", "maze.json")
FIXTURE = os.path.join(os.path.dirname(__file__), "..", "gates-of-elyra", "tests", "world_fixtures", "maze.json")

# Doubled-grid size: corridor cells at odd indices, walls at even indices.
G = 2 * CELLS + 1
CENTER = CELLS // 2


def width(k):
    """World width of grid cell index k (even = hedge, odd = corridor)."""
    return HEDGE if k % 2 == 0 else CORRIDOR


# Cumulative offset to the START of grid cell k, and the total span.
_offsets = [0.0]
for k in range(G):
    _offsets.append(_offsets[-1] + width(k))
SPAN = _offsets[G]
ORIGIN = -SPAN / 2.0


def center_of(k):
    """World coordinate of the CENTRE of grid cell index k along one axis."""
    return ORIGIN + _offsets[k] + width(k) / 2.0


def cell_grid(cx, cy):
    """Grid index of a corridor cell (cx, cy)."""
    return (2 * cx + 1, 2 * cy + 1)


def carve_maze():
    """Recursive-backtracker. Returns the set of open passages between cells."""
    rng = random.Random(SEED)
    visited = [[False] * CELLS for _ in range(CELLS)]
    passages = set()  # frozenset({(cx,cy),(nx,ny)})
    stack = [(CENTER, CENTER)]
    visited[CENTER][CENTER] = True
    while stack:
        cx, cy = stack[-1]
        nbrs = []
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < CELLS and 0 <= ny < CELLS and not visited[nx][ny]:
                nbrs.append((nx, ny))
        if not nbrs:
            stack.pop()
            continue
        nx, ny = rng.choice(nbrs)
        visited[nx][ny] = True
        passages.add(frozenset({(cx, cy), (nx, ny)}))
        stack.append((nx, ny))
    return passages


def build_wall_grid(passages):
    """True = hedge present. Corridor cells open; open passages punch through walls."""
    grid = [[True] * G for _ in range(G)]
    for cx in range(CELLS):
        for cy in range(CELLS):
            gx, gy = cell_grid(cx, cy)
            grid[gx][gy] = False
    for pas in passages:
        (ax, ay), (bx, by) = tuple(pas)
        gx = ax + bx + 1
        gy = ay + by + 1
        grid[gx][gy] = False

    # Centre PLAZA: open the (2r+1) square of cells and every wall between them.
    plaza = range(CENTER - PLAZA_RADIUS, CENTER + PLAZA_RADIUS + 1)
    for cx in plaza:
        for cy in plaza:
            gx, gy = cell_grid(cx, cy)
            grid[gx][gy] = False
            if cx + 1 in plaza:
                grid[gx + 1][gy] = False
            if cy + 1 in plaza:
                grid[gx][gy + 1] = False

    # SOUTH entrance: open the perimeter wall directly below the centre column.
    grid[2 * CENTER + 1][G - 1] = False
    return grid


def emit_hedges(grid):
    """Merge colinear True cells into long hedge runs (segments + thickness)."""
    covered = [[False] * G for _ in range(G)]
    hedges = []

    def add(gx0, gy0, gx1, gy1):
        hedges.append({
            "from": [round(center_of(gx0), 1), round(center_of(gy0), 1)],
            "to": [round(center_of(gx1), 1), round(center_of(gy1), 1)],
            "thickness": HEDGE,
        })

    # Horizontal runs (length >= 2) along even rows.
    for gy in range(0, G, 2):
        gx = 0
        while gx < G:
            if grid[gx][gy]:
                start = gx
                while gx < G and grid[gx][gy]:
                    gx += 1
                end = gx - 1
                if end - start >= 1:
                    add(start, gy, end, gy)
                    for k in range(start, end + 1):
                        covered[k][gy] = True
            else:
                gx += 1

    # Vertical runs (length >= 2) along even columns.
    for gx in range(0, G, 2):
        gy = 0
        while gy < G:
            if grid[gx][gy]:
                start = gy
                while gy < G and grid[gx][gy]:
                    gy += 1
                end = gy - 1
                if end - start >= 1:
                    add(gx, start, gx, end)
                    for k in range(start, end + 1):
                        covered[gx][k] = True
            else:
                gy += 1

    # Any leftover hedge cell (e.g. an isolated junction post) → a unit hedge.
    for gx in range(G):
        for gy in range(G):
            if grid[gx][gy] and not covered[gx][gy]:
                add(gx, gy, gx, gy)
    return hedges


def build_guide(grid):
    """A flow field toward the centre: for every corridor cell, which way the SOLVED PATH
    goes next (1=N, 2=E, 3=S, 4=W; 0 at the centre). BFS from the centre over the open-wall
    adjacency, so the direction is the path direction — not the (usually wall-blocked) straight
    line to the middle. The companion points along this when you've stood still a while.
    """
    from collections import deque

    def open_between(cx, cy, dx, dy):
        # The wall grid cell lying between (cx,cy) and its (dx,dy) neighbour; False = a way through.
        return not grid[2 * cx + 1 + dx][2 * cy + 1 + dy]

    parent = {}
    start = (CENTER, CENTER)
    seen = {start}
    q = deque([start])
    while q:
        cx, cy = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < CELLS and 0 <= ny < CELLS and (nx, ny) not in seen and open_between(cx, cy, dx, dy):
                seen.add((nx, ny))
                parent[(nx, ny)] = (cx, cy)
                q.append((nx, ny))

    code = {(0, -1): 1, (1, 0): 2, (0, 1): 3, (-1, 0): 4}
    dirs = []
    for cy in range(CELLS):
        for cx in range(CELLS):
            p = parent.get((cx, cy))
            if p is None:
                dirs.append(0)  # the centre itself (or an unreachable cell, which can't happen here)
            else:
                dirs.append(code[(p[0] - cx, p[1] - cy)])

    cell0 = center_of(1)  # world centre of cell (0,0), same on both axes
    return {
        "origin": [round(cell0, 1), round(cell0, 1)],
        "pitch": CORRIDOR + HEDGE,
        "cols": CELLS,
        "rows": CELLS,
        "dirs": dirs,
    }


MAZE_SECRET_COMMENT = "This world's one SECRET (docs/home-world-and-secrets-design.md, W-4): a hedge seed resting at the heart beside the portal. Examine it to take it. The SERVER honours the claim only here, and only while you stand within 'radius' of 'position' (world_channel.ex claim_secret). Once found it's left out for you on later visits, and your home grows a little hedge spiral (server/priv/home/home.json)."
MAZE_SECRET = {
    "id": "hedge_seed",
    "position": [
        -52.0,
        -44.0
    ],
    "radius": 120.0,
    "prop": {
        "type": "hedge_seed",
        "color": [
            0.58,
            0.44,
            0.28
        ],
        "label": "a curled seed",
        "tags": [
            "plant",
            "odd"
        ]
    },
    "lore": "Tucked in the moss at the very heart of the maze: a curled seed from the oldest hedge. It's warm, as if something inside it is already listening.",
    "found_line": "A curled seed from the oldest hedge… it wants to be planted somewhere of your own.",
    "home_line": "Something has changed at home.",
    "qualities": [
        "green",
        "quiet"
    ],
    "keepsake": {
        "id": "potted_hedge",
        "type": "potted_hedge",
        "color": [
            0.42,
            0.66,
            0.36
        ],
        "label": "a potted spiral hedge",
        "line": "The seed from the heart of the Hedge Maze, grown into a tiny spiral of hedge. Your companion curls up beside it as if it's guarding it.",
        "temperament": {
            "curiosity": 0.7,
            "energy": 0.3,
            "clinginess": 0.55
        }
    }
}


# ── LIVING IN THE MAZE (docs/worlds/maze.md) ─────────────────────────────────────────────────────────────
# The maze is somewhere to lose each other on purpose and find each other again, and its walls are alive and kept by
# whoever walks them. Read by the world's own director (gates-of-elyra/scripts/presentation/mechanics/worlds/maze.gd)
# and its server hook (server/lib/server/worlds/maze.ex). Nothing here moves a hedge: the route to the heart, the
# secret and the guide are exactly as before.
DIRS4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
TOPIARY_COUNT = 12
SHAPES = ["cat", "fox", "rabbit", "bird", "wolf"]


def cell_center(cx, cy):
    return (center_of(2 * cx + 1), center_of(2 * cy + 1))


def open_dirs(grid, cx, cy):
    out = []
    for dx, dy in DIRS4:
        nx, ny = cx + dx, cy + dy
        if 0 <= nx < CELLS and 0 <= ny < CELLS and not grid[2 * cx + 1 + dx][2 * cy + 1 + dy]:
            out.append((dx, dy))
    return out


def topiary_spots(grid):
    """TOPIARY_COUNT of the maze's dead ends, spread out (farthest-point, seeded): an overgrown block of hedge stands
    against each one's closed end. Never the entrance, never beside the heart."""
    plaza = range(CENTER - PLAZA_RADIUS - 1, CENTER + PLAZA_RADIUS + 2)
    dead = []
    for cx in range(CELLS):
        for cy in range(CELLS):
            if cx in plaza and cy in plaza:
                continue
            if abs(cx - CENTER) + abs(cy - (CELLS - 1)) <= 2:
                continue  # leave the gate's own corridors plain
            od = open_dirs(grid, cx, cy)
            if len(od) == 1:
                dead.append((cx, cy, od[0]))
    rng = random.Random(SEED ^ 0x70B1)
    chosen = [rng.choice(dead)]
    while len(chosen) < min(TOPIARY_COUNT, len(dead)):
        best = max((d for d in dead if d not in chosen),
                   key=lambda d: min(abs(d[0] - c[0]) + abs(d[1] - c[1]) for c in chosen))
        chosen.append(best)
    chosen.sort(key=lambda d: (d[1], d[0]))
    spots = []
    for i, (cx, cy, (dx, dy)) in enumerate(chosen):
        x, y = cell_center(cx, cy)
        # against the closed end: away from the one way in
        px, py = x - dx * 18.0, y - dy * 18.0
        spots.append({"id": "mz_top_%d" % i, "at": [round(px, 1), round(py, 1)], "cell": [cx, cy],
                      "open": [dx, dy]})
    return spots


def living(grid):
    """The `mz_life` block, the props, seats, items and art the living maze needs."""
    gx, gy = cell_center(CENTER, CELLS - 1)          # the gate's corridor (where you arrive)
    hx, hy = cell_center(CENTER, CENTER)             # the heart
    ne = cell_center(CENTER + 1, CENTER - 1)         # the plaza's north-east corner: closed to the maze outside
    se = cell_center(CENTER + 1, CENTER + 1)         # ...and its south-east corner
    assert open_dirs(grid, CENTER + 1, CENTER - 1) == [(-1, 0), (0, 1)], "the Mount's corner must be closed outside"
    assert set(open_dirs(grid, CENTER + 1, CENTER + 1)) == {(-1, 0), (0, -1)}, "the benches' corner must be closed"
    reel = [round(gx - 27, 1), round(gy + 10, 1)]
    board = [round(gx + 27, 1), round(gy + 22, 1)]
    mount = [round(ne[0], 1), round(ne[1] + 22, 1)]              # the mound (a flat prop: its foot line is +8 below)
    top = [mount[0], round(ne[1] + 2, 1)]                          # its summit, where you stand to see over the hedges
    tops = topiary_spots(grid)

    def prop(id, type, pos, label, lore=None, solid=None, radius=None):
        p = {"id": id, "type": type, "position": [round(pos[0], 1), round(pos[1], 1)], "color": [1.0, 1.0, 1.0],
             "label": label}
        if lore:
            p["interactive"] = True
            p["lore"] = lore
        if solid is not None:
            p["solid"] = solid
        if radius is not None:
            p["collision_radius"] = radius
        return p

    props = [
        prop("mz_gate_board", "mz_board", board, "the gardeners' board",
             "The gardeners' board, in chalk: 'Take the twine if you like: whoever comes after can follow it to you. "
             "The hedges at the dead ends are for clipping. From the Mount at the heart you can see who is lost.' "
             "Below, in another hand: 'There is no wrong turn. There are only more hedges.'", solid=True, radius=5),
        # the reel is a director's entry (Take the twine / Let go); this is its post, solid and drawn
        prop("mz_twine_reel", "mz_reel", reel, "a reel of garden twine", solid=True, radius=5),
        prop("mz_mount", "mz_mount", mount, "the Mount",
             "A grassy mound at the heart, with a path winding up it the way the old gardens had them. From the top "
             "you can see over the hedges.", solid=False),
        # benches are seats, not walls (you sit ON them), so they aren't solid
        prop("mz_mount_bench", "mz_bench", [top[0], top[1] - 6], "a bench on the Mount", solid=False),
        # (clear of the south hedge, which is drawn lifted 14 px: any further south and they sit on its top)
        prop("mz_heart_bench_a", "mz_bench", [se[0] - 18, se[1] + 6], "a bench at the heart", solid=False),
        prop("mz_heart_bench_b", "mz_bench", [se[0] + 18, se[1] + 6], "a bench at the heart", solid=False),
    ]
    # the topiary: drawn by the director (WorldArt leaves the type alone: `unseen`), solid here so you can't walk in
    for t in tops:
        props.append(prop(t["id"], "mz_topiary", t["at"], "a block of hedge", solid=True, radius=11))

    seats = [
        {"id": "mz_mount_seat", "at": [top[0], top[1] - 4], "face": [0, 1], "off": [top[0], top[1] + 16]},
        {"id": "mz_heart_seat_a", "at": [se[0] - 18, se[1] + 2], "face": [0, -1], "off": [se[0] - 18, se[1] - 18]},
        {"id": "mz_heart_seat_b", "at": [se[0] + 18, se[1] + 2], "face": [0, -1], "off": [se[0] + 18, se[1] - 18]},
    ]
    for s in seats:
        for k in ("at", "off"):
            s[k] = [round(s[k][0], 1), round(s[k][1], 1)]

    life = {
        "_comment": ("LIVING IN THE MAZE (docs/worlds/maze.md). twine: Ariadne's thread, laid from where the SERVER "
                     "last saw you, for everyone, gathered up after life_s. topiary: the dead ends' blocks of hedge, "
                     "clipped into your companion's shape for everyone, growing back over life_s (re-clippable after "
                     "fresh_s). mount: stand on its top and the view rises over the hedges; Use there sends your "
                     "companion to fetch somebody lost. week: the hedges grow through the UTC week (MzMaze.week_stage)."),
        "heart": {"center": [round(hx, 1), round(hy, 1)], "radius": 150},
        "twine": {
            "reel": reel, "reach": 46, "life_s": 1200, "cap": 240, "step": 24, "send_every": 0.3,
            "colors": [[0.86, 0.72, 0.48], [0.86, 0.34, 0.30], [0.42, 0.58, 0.90], [0.96, 0.94, 0.84],
                       [0.96, 0.80, 0.30], [0.78, 0.58, 0.90]],
            "sniff_every": 40, "sniff_reach": 26,
            "lines": {
                "take": "You take the end of the twine. It pays out behind you as you go, for whoever comes after.",
                "again": "You take a fresh end of twine.",
                "drop": "You let the twine go. It will lie where you laid it a while.",
                "tied": "You tie your twine off at the heart. Anyone who finds the end at the gate can follow it here.",
                "empty": "The reel has run out. Your twine lies where you laid it.",
                "away": "Walk up to the reel to take the twine.",
                "sniff": "Your companion sniffs at %s's twine, and looks the way it goes.",
                "own_sniff": "Your companion noses along your own twine, very pleased you were here before.",
            },
        },
        "topiary": {
            "spots": tops, "reach": 50, "life_s": 72000, "fresh_s": 14400, "coins": 3, "item": "mz_clippings",
            "shapes": SHAPES, "fallback": "cat",
            "names": {"cat": "a cat", "fox": "a fox", "rabbit": "a rabbit", "bird": "a bird", "wolf": "a wolf"},
            "lines": {
                "block": "A dead end, and at the end of it a block of hedge grown shaggy. Anyone may clip it.",
                "clip": "Snip, snip. You clip the hedge into %s, the shape your companion is wearing.",
                "paid": "Snip, snip. You clip the hedge into %s. The gardeners leave %d coins and the clippings.",
                "fresh": "Freshly clipped. Let it grow a while before it's clipped again.",
                "away": "Walk up to it to clip it.",
                "crisp": "%s, clipped out of the hedge by %s. Crisp as anything.",
                "soft": "%s, clipped out of the hedge by %s, going a little soft round the edges.",
                "shaggy": "Something clipped out of the hedge once, by %s. It might have been %s. It's grown shaggy.",
                "itself": "Your companion stops and looks up at the hedge %s, the very shape it's wearing.",
            },
        },
        "mount": {
            "at": mount, "top": top, "radius": 26, "zoom": 0.46, "ease": 1.6,
            "fetch": {"pace": 128, "lead_pace_low": 74, "lead_pace_high": 96, "gap_ms": 8000, "arrive": 140},
            "lines": {
                "up": "From the top of the Mount you can see over the hedges, and somebody still out in the maze.",
                "fetch": "Your companion bounds off the Mount and into the maze, to fetch %s.",
                "found": "Your companion has found %s, and is bringing them to the heart.",
                "brought": "Your companion brought %s to the heart.",
                "lost": "Your companion lost track of them, and comes back to you.",
                "no_way": "Your companion can't find a way to them from here.",
                "called": "Your companion comes back to you.",
                "coming": "%s saw you from the Mount, and sent their companion to bring you to the heart. Follow it.",
                "nobody": "From up here you can see over the hedges. Nobody is lost just now.",
            },
        },
        "week": {
            "salt": 3, "spacing": 22, "sniff_every": 70,
            "lines": {"sniff": "Your companion pushes its nose into the flowering hedge."},
        },
    }

    items = [{"id": 1240, "key": "mz_clippings", "name": "Hedge Clippings", "category": "material",
              "color": [0.42, 0.62, 0.34], "sell": 1}]
    # the maze is an embroidered tapestry (docs/world-mediums-design.md); baked by gates-of-elyra/tools/gen_maze_thread.py
    thread = "res://assets/sprites/thread/"
    art = {
        "palette": {"ground_top": [0.12, 0.25, 0.27], "ground_bottom": [0.12, 0.25, 0.27], "shadow": [0.05, 0.06, 0.09],
                    "rim": [1.0, 0.95, 0.82]},
        "light": {"shadow_alpha": 0.0, "rim_strength": 0.0},
        "actor_look": {"thread": {}},
        "daycycle": {"enabled": False},
        "entities": {
            "ground": {"render": "thread", "weave": thread + "weave.png", "linen": thread + "linen.png",
                       "top": thread + "hedge_top@3x.png", "face": thread + "hedge_face@3x.png",
                       "plants": thread + "plants@3x.png", "heart": "heart"},
            "portal": {"render": "sprite", "frame": thread + "portal_frame@3x.png", "swirl": thread + "portal_swirl@3x.png",
                       "runes": thread + "portal_ring@3x.png", "anchor_y": 71, "fps": 5.0, "motes": 0, "halo": False},
            "props": {"prefix": thread + "prop_",
                      "extra_types": ["mz_board", "mz_reel", "mz_mount", "mz_bench", "hedge_seed"], "unseen": ["mz_topiary"]},
            "understory": {"density": 0.0},
            "ambient_life": {"clouds": {"count": 0}, "leaves": {"rate": 0}, "fireflies": {"count": 0},
                             "butterflies": {"count": 5, "picture": thread + "butterfly@3x.png",
                                             "colors": [[0.98, 0.90, 0.72], [0.96, 0.78, 0.36], [0.92, 0.56, 0.50],
                                                        [0.74, 0.62, 0.86]]}},
        },
    }
    # keep the understory's bushes off the Mount, the benches, the reel and the topiary
    clear = [[mount[0], mount[1] - 18, 46], [se[0], se[1] + 14, 34], [reel[0], reel[1], 26], [board[0], board[1], 22]]
    clear += [[t["at"][0], t["at"][1], 30] for t in tops]
    return life, props, seats, items, art, clear


def main():
    passages = carve_maze()
    grid = build_wall_grid(passages)
    hedges = emit_hedges(grid)
    guide = build_guide(grid)
    life, life_props, seats, items, art, clear = living(grid)

    cx_world = center_of(2 * CENTER + 1)
    cy_world = center_of(2 * CENTER + 1)
    # Spawn just inside the south entrance, in the entrance corridor cell.
    spawn_gy = 2 * (CELLS - 1) + 1
    gate_x = center_of(2 * CENTER + 1)
    # You arrive a little EAST of the gap, along the entrance corridor, so the way home is in view (down and to
    # the left, clear of the Use button) but a couple of seconds' walk off: a step the wrong way never sends a
    # newcomer straight back to the Vale.
    assert not any(grid[spawn_gy][2 * CENTER + 1 + k] for k in (1, 2, 3)), "the entrance corridor must run east"
    spawn_x = gate_x + 160.0
    spawn_y = center_of(spawn_gy)
    # The way home stands IN the entrance gap of the south perimeter, below the gate's corridor cell.
    entry_y = center_of(spawn_gy + 1) + 6

    half = SPAN / 2.0 + PAD
    plaza_half = (PLAZA_RADIUS + 0.5) * (CORRIDOR + HEDGE)

    spec = {
        "_comment": (
            "THE HEDGE MAZE — a gigantic perfect maze of tall hedges. Generated by "
            "tools/generate_maze.py (recursive-backtracker; re-run to retune). The portal "
            "home sits in the centre plaza; reaching the centre pays 10 coins "
            "(server-authoritative, see world_channel.ex). A Return-to-the-Vale button is "
            "always offered in case you get lost. 'hedges' are wall SEGMENTS with a "
            "thickness — solids.gd collides against them, world_art.gd draws them."
        ),
        "world_id": WORLD_ID,
        "regions": [
            {"id": "hedge_maze", "min": [round(-half, 1), round(-half, 1)],
             "max": [round(half, 1), round(half, 1)], "tint": [0.42, 0.58, 0.40]},
            {"id": "heart", "min": [round(cx_world - plaza_half, 1), round(cy_world - plaza_half, 1)],
             "max": [round(cx_world + plaza_half, 1), round(cy_world + plaza_half, 1)],
             "tint": [0.96, 0.86, 0.52]},
        ],
        "bounds": {"min": [round(-half, 1), round(-half, 1)], "max": [round(half, 1), round(half, 1)]},
        "music": {"track": "res://assets/music/maze.ogg", "volume_db": -22},  # tools/music/scores/maze.score
        "collision": {"body_radius": 6, "margin": 2},
        "ground_color": [0.12, 0.25, 0.27],
        "atmosphere": {
            "day_tint": [1.0, 1.0, 1.0],
            "region_tint_alpha": 0.0,
            "vignette": {"strength": 0.22, "color": [0.08, 0.05, 0.07]},
            "wind": {"strength": 1.8, "speed": 1.0},
            "pollen": {"amount": 0},
            "glow": {"pulse_speed": 1.3},
        },
        "player_spawn": [round(spawn_x, 1), round(spawn_y, 1)],
        "companion_spawn": [round(spawn_x - 26, 1), round(spawn_y - 18, 1)],
        "hedges": hedges,
        "props": life_props,
        "items": items,
        "seats": seats,
        "sit_lines": [
            "You sit a while. Somewhere in the maze someone takes a wrong turn, and laughs.",
            "You sit down. The hedges keep the wind off.",
            "You sit and listen to the hedges growing, which is very quiet.",
        ],
        "hangout": {"gestures": ["wave"]},
        "art": art,
        "understory_clear": [[round(v, 1) for v in c] for c in clear],
        "mz_life": life,
        "_goal_comment": (
            "reach_center: detected client-side (within 'radius' of 'center'); the reward "
            "is decided + minted SERVER-side, gated on this goal type (world_channel.ex)."
        ),
        "goal": {
            "type": "reach_center",
            "center": [round(cx_world, 1), round(cy_world, 1)],
            "radius": 70.0,
            "reward": 10,
            "label": "Find the heart of the maze",
        },
        # This world's one SECRET (docs/home-world-and-secrets-design.md, W-4): kept here so a regen
        # never drops it. Placed by hand at the heart, beside the portal.
        "_secret_comment": MAZE_SECRET_COMMENT,
        "secret": MAZE_SECRET,
        "_maze_guide_comment": (
            "A flow field toward the centre (per corridor cell: 1=N 2=E 3=S 4=W, 0=centre), used "
            "ONLY to let the companion subtly point the way along the solved path after you've stood "
            "still a while. Presentation hint — it never moves you. Map a world pos to a cell with "
            "round((p-origin)/pitch); dirs is row-major (cy*cols + cx)."
        ),
        "maze_guide": guide,
        "_return_comment": "Where the always-available 'Return to the Vale' button sends you.",
        "return": {"world": VALE_ID, "portal": "vale_gateway", "label": "Return to the Vale"},
        "_portals_comment": (
            "Both lead home to the Vale's Gateway: maze_entry stands in the gap of the outer hedge, "
            "just behind where you arrive; maze_heart waits at the centre for whoever finds it."
        ),
        "portals": [
            {"id": "maze_entry", "type": "portal", "position": [round(gate_x, 1), round(entry_y, 1)],
             "color": [0.46, 0.66, 0.42], "label": "the way back to the Vale",
             "target_world": VALE_ID, "target_portal": "vale_gateway"},
            {"id": "maze_heart", "type": "portal", "position": [round(cx_world, 1), round(cy_world, 1)],
             "color": [0.74, 0.66, 0.96], "label": "a shimmering portal",
             "target_world": VALE_ID, "target_portal": "vale_gateway"},
        ],
    }

    # the client's smoke-test fixture is an exact copy of the seed
    for path in (OUT, FIXTURE):
        with open(path, "w") as f:
            json.dump(spec, f, indent="\t")
            f.write("\n")
    print(f"Wrote {os.path.relpath(OUT)}: {CELLS}x{CELLS} maze, {len(hedges)} hedges, "
           f"span {SPAN:.0f}px, centre ({cx_world:.0f},{cy_world:.0f}).")


if __name__ == "__main__":
    main()
