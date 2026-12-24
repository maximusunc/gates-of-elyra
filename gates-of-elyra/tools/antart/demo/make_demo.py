"""Build the page Thimblewick's ant's eye view can be tried on (demo.gd): the game exported for the web with only what that garden needs in it.

    python make_demo.py <work dir> [--godot <path>]        the page is in <work dir>/pub, its files side by side

Works on a copy of the project: the real one's settings are never touched. Needs Godot 4.6 with its web export templates."""
import argparse, gzip, json, os, re, shutil, sys
from pathlib import Path
HERE=Path(__file__).resolve().parent; GAME=HERE.parents[2]; sys.path.insert(0,str(GAME/'tools/packs')); import build_packs as bp
a=argparse.ArgumentParser(); a.add_argument('work'); a.add_argument('--godot',default='godot'); a=a.parse_args(); W=Path(a.work).resolve(); P=W/'game'; PUB=W/'pub'
shutil.rmtree(P,ignore_errors=True); shutil.copytree(GAME,P,ignore=shutil.ignore_patterns('__pycache__')); PUB.mkdir(parents=True,exist_ok=True)
gd=bp.Godot(a.godot); gd.run(['--path',P,'--import'],cwd=P,check=False)
seen=bp.audit(gd,P,{'thimblewick':(P/'tests/world_fixtures/thimblewick.json','audit-thimblewick')})['thimblewick']
keep=lambda f:f in seen or any(f.startswith('res://assets/'+q) for q in ('sprites/ant/','rig3d/player','pals/','fonts/','loading/','sprites/items/','sprites/portal_','shaders')) or f.endswith(('.gdshader','.gdshaderinc'))
drop=[]
for f in sorted((P/'assets').rglob('*')):
    r='res://'+str(f.relative_to(P))
    if f.is_file() and f.suffix not in ('.import','.uid') and not keep(r): drop.append(str(f.relative_to(P)))
print('left out',len(drop),'pictures of other places')
for f in drop: (P/f).unlink(); Path(str(P/f)+'.import').unlink(missing_ok=True)          # (this is the copy)
t=(P/'project.godot').read_text().replace('run/main_scene="res://scenes/world.tscn"','run/main_scene="res://tools/antart/demo/demo.tscn"'); (P/'project.godot').write_text(t)
e=(P/'export_presets.cfg').read_text().replace(',assets/sprites/ant/*',''); e=re.sub(r'include_filter=""','include_filter="tests/world_fixtures/thimblewick.json"',e)
e=re.sub(r'exclude_filter="(.*)"',lambda m:'exclude_filter="'+(m[1]+',' if m[1] else '')+'tests/*.gd,art-src/*"',e); (P/'export_presets.cfg').write_text(e)
out=W/'out'; shutil.rmtree(out,ignore_errors=True); out.mkdir(); print(gd.run(['--path',P,'--export-release','Web',out/'index.html'],cwd=P,check=False)[-600:])
for f in out.glob('index*'):
    if f.suffix in ('.js','.pck'): shutil.copy(f,PUB/f.name)
if not (PUB/'index.wasm.gz').exists(): (PUB/'index.wasm.gz').write_bytes(gzip.compress((out/'index.wasm').read_bytes(),9))
shutil.copy(HERE/'play.html',PUB/'index.html'); print({f.name:f.stat().st_size//1024 for f in sorted(PUB.iterdir())})
