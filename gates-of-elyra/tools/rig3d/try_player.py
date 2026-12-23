#!/usr/bin/env python3
"""Packs the live-drawn player into a small web page to try on a real phone (docs/player-3d-look-plan.md, step 3).

    python3 gates-of-elyra/tools/rig3d/try_player.py --out DIR [--godot PATH]

It isn't the game: a separate little Godot project, put together here from the few files the live player needs (USES) and
tests/try_player.gd, exported for the web, with try_player.html as its page. DIR gets index.html, index.js, index.pck and
index.wasm.gz (the engine, compressed: about 10 MB). To look at it here: python3 -m http.server -d DIR. Needs Godot 4.6
with its Web export templates.
"""

import argparse
import glob
import gzip
import json
import os
import re
import shutil
import subprocess
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
USES = ["scripts/presentation/rig3d/player_*.gd", "scripts/presentation/rig/rig_parts.gd", "scripts/presentation/rig/rig_path.gd",
        "scripts/world/player_look.gd", "scripts/world/world_data.gd", "data/rig/*.json", "data/rig3d/player.json",
        "assets/rig3d/player.glb", "assets/rig3d/player_faces.png", "assets/rig3d_person_*", "assets/rig3d_clean.gdshaderinc",
        "tests/try_player.*"]
PROJECT = """config_version=5
[application]
config/name="Players from the 3D model"
run/main_scene="res://tests/try_player.tscn"
config/features=PackedStringArray("4.6", "GL Compatibility")
boot_splash/show_image=false
boot_splash/bg_color=Color(0.063, 0.188, 0.247, 1)
[audio]
driver/driver="Dummy"
[display]
window/dpi/allow_hidpi=true
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
"""
PRESET = """[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="*.json"
exclude_filter=""
export_path="build/index.html"
[preset.0.options]
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
"""


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--out", required=True)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    a = ap.parse_args()
    with tempfile.TemporaryDirectory(prefix="try_player_") as work:
        for use in USES:
            found = glob.glob(os.path.join(GAME, use))
            if not found:
                raise SystemExit("nothing matches " + use)
            for path in found:
                to = os.path.join(work, os.path.relpath(path, GAME))
                os.makedirs(os.path.dirname(to), exist_ok=True)
                shutil.copy(path, to)
        for name, text in (("project.godot", PROJECT), ("export_presets.cfg", PRESET)):
            open(os.path.join(work, name), "w").write(text)
        build = os.path.join(work, "build")
        os.makedirs(build)
        open(os.path.join(build, ".gdignore"), "w").close()
        for step in (["--import"], ["--export-release", "Web", os.path.join(build, "index.html")]):
            done = subprocess.run([a.godot, "--headless", "--path", work] + step, capture_output=True, text=True)
            said = done.stdout + done.stderr
            if done.returncode != 0 or "SCRIPT ERROR" in said or "SHADER ERROR" in said:
                raise SystemExit(said + "\nGodot failed at " + step[0])
        os.makedirs(a.out, exist_ok=True)
        for name in ("index.js", "index.pck"):
            shutil.copy(os.path.join(build, name), a.out)
        packed = gzip.compress(open(os.path.join(build, "index.wasm"), "rb").read(), 9, mtime=0)
        open(os.path.join(a.out, "index.wasm.gz"), "wb").write(packed)
        config = json.loads(re.search(r"const GODOT_CONFIG = (\{.*?\});", open(os.path.join(build, "index.html")).read()).group(1))
        config["ensureCrossOriginIsolationHeaders"] = False
        page = open(os.path.join(HERE, "try_player.html")).read()
        page = page.replace("/*CONFIG*/{}", json.dumps(config)).replace("/*WASM_BYTES*/0", str(len(packed)))
        open(os.path.join(a.out, "index.html"), "w").write(page)
    for name in sorted(os.listdir(a.out)):
        print("  %-14s %8.2f MB" % (name, os.path.getsize(os.path.join(a.out, name)) / 1e6))


if __name__ == "__main__":
    main()
