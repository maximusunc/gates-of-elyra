"""Build the page the lit Ruin can be tried on (demo.gd): the game exported for the web with only what the Ruin needs in it.

    python make_demo.py <work dir> [--godot <path>]        the page is in <work dir>/pub, its files side by side (the rooms' pictures in packs of their own)

Works on a copy of the project: the real one's settings are never touched. Needs Godot 4.6 with its web export templates."""
import argparse, gzip, json, os, re, shutil, sys
from pathlib import Path
HERE=Path(__file__).resolve().parent; GAME=HERE.parents[2]; sys.path.insert(0,str(GAME/'tools/packs')); import build_packs as bp
a=argparse.ArgumentParser(); a.add_argument('work'); a.add_argument('--godot',default='godot'); a=a.parse_args(); W=Path(a.work).resolve(); P=W/'game'; PUB=W/'pub'
shutil.rmtree(P,ignore_errors=True); shutil.copytree(GAME,P,ignore=shutil.ignore_patterns('__pycache__')); PUB.mkdir(parents=True,exist_ok=True)
gd=bp.Godot(a.godot); gd.run(['--path',P,'--import'],cwd=P,check=False)
seen=bp.audit(gd,P,{'the-ruin':(P/'tests/world_fixtures/ruin.json','audit-the-ruin')})['the-ruin']
keep=lambda f:f in seen or any(f.startswith('res://assets/'+q) for q in ('ruin_light/','pals/','fonts/','loading/','sprites/items/','sprites/portal_','shaders')) or f.endswith(('.gdshader','.gdshaderinc'))
drop=[]
for f in sorted((P/'assets').rglob('*')):
    r='res://'+str(f.relative_to(P))
    if f.is_file() and f.suffix not in ('.import','.uid') and not keep(r): drop.append(str(f.relative_to(P)))
print('left out',len(drop),'pictures of other places')
for f in drop: (P/f).unlink(); Path(str(P/f)+'.import').unlink(missing_ok=True)          # (this is the copy)
t=(P/'project.godot').read_text().replace('run/main_scene="res://scenes/world.tscn"','run/main_scene="res://tools/ruin3d/demo/demo.tscn"'); (P/'project.godot').write_text(t)
e=(P/'export_presets.cfg').read_text().replace(',assets/ruin_light/*','').replace('assets/ruin_light/*',''); e=re.sub(r'include_filter=""','include_filter="tests/world_fixtures/ruin.json"',e)
e=re.sub(r'exclude_filter="(.*)"',lambda m:'exclude_filter="'+(m[1]+',' if m[1] else '')+'tests/*.gd,art-src/*"',e); (P/'export_presets.cfg').write_text(e)
pics=sorted('assets/ruin_light/'+f.name for f in (P/'assets/ruin_light').iterdir() if f.suffix=='.webp' and not f.name.startswith('figure_'))
for k in (1,2):                 # (two packs: a page's file may not pass 32 MB)
    (W/f'rooms{k}.txt').write_text('\n'.join('res://'+f for f in pics[k-1::2])); print(gd.run(['--path',P,'--script','res://tools/packs/make_pack.gd','--',PUB/f'rooms{k}.pck',W/f'rooms{k}.txt'],cwd=P,check=False)[-90:])
for f in pics: (P/f).unlink(); (P/(f+'.import')).unlink()                       # (this is the copy)
out=W/'out'; shutil.rmtree(out,ignore_errors=True); out.mkdir(); print(gd.run(['--path',P,'--export-release','Web',out/'index.html'],cwd=P,check=False)[-600:])
for f in out.glob('index*'):
    if f.suffix in ('.js','.pck'): shutil.copy(f,PUB/f.name)
if not (PUB/'index.wasm.gz').exists(): (PUB/'index.wasm.gz').write_bytes(gzip.compress((out/'index.wasm').read_bytes(),9))
shutil.copy(HERE/'play.html',PUB/'index.html'); print({f.name:f.stat().st_size//1024 for f in sorted(PUB.iterdir())})
