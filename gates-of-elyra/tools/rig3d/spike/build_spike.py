"""
Phase 1 spike (docs/3d-character-rigs-plan.md): the two blockouts it renders, built and exported.

  - spike_person.glb: the Phase 0 mannequin, plus a "sit" action and a FACE SHELL: a thin cap over the
    front of the head carrying a painted face (face.png), as a separate object ("face_card"), and the
    modelled eyes moved into their own object ("eyes_modelled"), so Godot can show either face.
  - spike_fox.glb: a blockout fox at today's fox size (about 26 px long, 16 px tall at 32 px a unit),
    with "stand", an 8-frame "trot" (diagonal legs together) and a 16-frame "idle" (a breath, a tail
    swish, an ear flick). Colour regions coat, dark, cream, eyes, nose.

Throwaway: the real fox is made by hand in Phase 3. Run with Blender (or the bpy module):
  blender --background --python build_spike.py
Writes next to this file (a folder Godot ignores: .gdignore).
"""

import importlib.util
import math
import os

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location(
    "elyra_rig3d", os.path.join(HERE, "..", "blender", "elyra_rig3d.py"))
er = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(er)


def _gltf(path, objects):
    for o in bpy.data.objects:
        o.hide_select = False
        o.select_set(o in objects)
    bpy.ops.export_scene.gltf(**er._gltf_kwargs(
        filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
        export_skins=True, export_morph=True, export_animations=True,
        export_animation_mode="ACTIONS", export_force_sampling=True, export_def_bones=False,
        export_cameras=False, export_lights=False))
    print("exported", path)


def _object(name, bm, rig, groups, materials):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in materials:
        mesh.materials.append(m)
    for bone, idx in groups.items():
        obj.vertex_groups.new(name=bone).add(idx, 1.0, "REPLACE")
    obj.parent = rig
    obj.modifiers.new("rig", "ARMATURE").object = rig
    return obj


# ------------------------------------------------------------------ the person

HEAD_C = Vector((0, 0, 0.79))
HEAD_R = Vector((0.17, 0.155, 0.16))
FACE_BOX = (-0.17, 0.17, 0.63, 0.95)   # x0, x1, z0, z1: the front projection the face image covers


def _face_card(rig):
    """A cap over the front of the head (the head's ellipsoid grown 2%), UV'd by a straight front
    projection, so the painted face lands where the modelled eyes are."""
    bm = bmesh.new()
    m = Matrix.Translation(HEAD_C) @ Matrix.Diagonal((*(HEAD_R * 1.02), 1.0))
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=1.0, matrix=m)
    for f in [f for f in bm.faces if f.calc_center_median().y > -0.06]:
        bm.faces.remove(f)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    uv = bm.loops.layers.uv.new("UVMap")
    x0, x1, z0, z1 = FACE_BOX
    for f in bm.faces:
        f.smooth = True
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = ((co.x - x0) / (x1 - x0), (co.z - z0) / (z1 - z0))
    mat = bpy.data.materials.new("region.face")
    mat.diffuse_color = (1, 1, 1, 1)
    obj = _object("face_card", bm, rig, {"head": list(range(len(bm.verts)))}, [mat])
    bm.free()
    return obj


def _split_modelled_eyes(rig):
    """Moves the body's eye faces (region.eyes) into their own object, so the face can be swapped."""
    body = bpy.data.objects["body"]
    eyes_index = [m.name for m in body.data.materials].index("region.eyes")
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != eyes_index], context="FACES")
    for f in bm.faces:
        f.material_index = 0
    eyes = _object("eyes_modelled", bm, rig, {"head": list(range(len(bm.verts)))},
                   [bpy.data.materials["region.eyes"]])
    bm.free()
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == eyes_index], context="FACES")
    bm.to_mesh(body.data)
    bm.free()
    return eyes


def _pixel_eyes(rig):
    """Eyes for the pixel look: bigger, and set further round the head than the modelled ones, so one shows in
    profile as a single dark pixel (pixel art cheats the same way)."""
    bm = bmesh.new()
    for side in (-1, 1):
        er._add_piece(bm, "sphere", Vector((side * 0.074, -0.11, 0.785)), (0.03, 0.03, 0.042))
    for f in bm.faces:
        f.smooth = True
    obj = _object("eyes_pixel", bm, rig, {"head": list(range(len(bm.verts)))},
                  [bpy.data.materials["region.eyes"]])
    bm.free()
    return obj


def _sit_pose():
    """On a seat at knee height: thighs forward to level, shins straight down, hips lowered by the
    shin's drop so the knees stay where they were."""
    return {
        "thigh.L": (-88, 0, 0), "thigh.R": (-88, 0, 0),
        "shin.L": (88, 0, 0), "shin.R": (88, 0, 0),
        "foot.L": (0, 0, 0), "foot.R": (0, 0, 0),
        "upper_arm.L": (-18, 0, 6), "upper_arm.R": (-18, 0, -6),
        "forearm.L": (-30, 0, 0), "forearm.R": (-30, 0, 0),
        "loc": (0, 0, -0.15),
    }


def build_person():
    rig = er.build_mannequin()
    er._new_action(rig, "sit")
    er._key_pose(rig, 0, _sit_pose())
    _split_modelled_eyes(rig)
    _face_card(rig)
    _pixel_eyes(rig)
    rig.animation_data.action = bpy.data.actions["walk"]
    objs = [rig] + [o for o in bpy.data.objects if o.type == "MESH" and o.parent == rig]
    _gltf(os.path.join(HERE, "spike_person.glb"), objs)
    _paint_face(os.path.join(HERE, "face.png"))


def _paint_face(path, size=128):
    """The painted face: two dark eyes with a highlight, blush and a small smile, in the 2D rig's
    colours, where the modelled eyes sit (front projection over FACE_BOX)."""
    img = bpy.data.images.new("face", size, size, alpha=True)
    px = [0.0] * (size * size * 4)
    x0, x1, z0, z1 = FACE_BOX

    def to_px(x, z):
        return (x - x0) / (x1 - x0) * size, (z - z0) / (z1 - z0) * size

    def put(u, v, col):
        if 0 <= u < size and 0 <= v < size:
            i = (int(v) * size + int(u)) * 4
            a = col[3]
            for k in range(3):
                px[i + k] = px[i + k] * (1 - a) + col[k] * a
            px[i + 3] = max(px[i + 3], a)

    def ellipse(cx, cz, rx, rz, col):
        cu, cv = to_px(cx, cz)
        ru, rv = rx / (x1 - x0) * size, rz / (z1 - z0) * size
        for v in range(int(cv - rv) - 1, int(cv + rv) + 2):
            for u in range(int(cu - ru) - 1, int(cu + ru) + 2):
                d = ((u + 0.5 - cu) / ru) ** 2 + ((v + 0.5 - cv) / rv) ** 2
                if d <= 1.0:
                    put(u, v, col)

    def lin(h):   # a new image's pixels are stored as they're shown (sRGB), so no conversion
        return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]

    iris, white, blush, mouth = lin("#2a2030"), lin("#ffffff"), lin("#e88a8a"), lin("#7a3a3a")
    for side in (-1, 1):
        ellipse(side * 0.085, 0.735, 0.03, 0.017, (*blush, 0.55))
        ellipse(side * 0.055, 0.785, 0.024, 0.033, (*iris, 1.0))
        ellipse(side * 0.055 - 0.008, 0.797, 0.008, 0.009, (*white, 1.0))
    for i in range(-6, 7):   # the smile: a shallow arc
        x = i * 0.0045
        ellipse(x, 0.718 + (x * x) * 6.0, 0.006, 0.006, (*mouth, 1.0))
    img.pixels[:] = px
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    print("painted", path)


# ------------------------------------------------------------------ the fox

FOX_REGIONS = {"coat": "#d86a2a", "dark": "#7a3416", "cream": "#f6e3c4", "eyes": "#2a1a14", "nose": "#2a1a14"}

FOX_BONES = [
    ("root", None, (0, 0, 0), (0, 0.1, 0)),
    ("hips", "root", (0, 0.13, 0.2), (0, 0.03, 0.21)),
    ("chest", "hips", (0, 0.03, 0.21), (0, -0.13, 0.22)),
    ("neck", "chest", (0, -0.13, 0.22), (0, -0.17, 0.29)),
    ("head", "neck", (0, -0.17, 0.29), (0, -0.27, 0.3)),
    ("ear.L", "head", (0.045, -0.17, 0.36), (0.055, -0.17, 0.44)),
    ("ear.R", "head", (-0.045, -0.17, 0.36), (-0.055, -0.17, 0.44)),
    ("tail.1", "hips", (0, 0.15, 0.22), (0, 0.24, 0.24)),
    ("tail.2", "tail.1", (0, 0.24, 0.24), (0, 0.33, 0.22)),
    ("tail.3", "tail.2", (0, 0.33, 0.22), (0, 0.41, 0.18)),
]
for side, sx in ((".L", 0.045), (".R", -0.045)):
    for leg, y in (("front", -0.1), ("hind", 0.11)):
        FOX_BONES += [
            ("%s_leg%s" % (leg, side), "chest" if leg == "front" else "hips", (sx, y, 0.17), (sx, y, 0.085)),
            ("%s_shin%s" % (leg, side), "%s_leg%s" % (leg, side), (sx, y, 0.085), (sx, y, 0.01)),
        ]

# (shape, bone, region, centre, half-size)
FOX_PIECES = [
    ("sphere", "chest", "coat", (0, -0.07, 0.215), (0.07, 0.11, 0.065)),
    ("sphere", "hips", "coat", (0, 0.07, 0.215), (0.065, 0.1, 0.06)),
    ("sphere", "chest", "cream", (0, -0.13, 0.19), (0.05, 0.05, 0.05)),
    ("sphere", "head", "coat", (0, -0.2, 0.31), (0.075, 0.065, 0.06)),
    ("sphere", "head", "cream", (0, -0.235, 0.29), (0.06, 0.045, 0.04)),
    ("cone", "head", "cream", (0, -0.29, 0.29), (0.03, 0.055, 0.026)),
    ("sphere", "head", "nose", (0, -0.343, 0.295), (0.012, 0.01, 0.01)),
    ("sphere", "head", "eyes", (0.032, -0.255, 0.33), (0.011, 0.007, 0.012)),
    ("sphere", "head", "eyes", (-0.032, -0.255, 0.33), (0.011, 0.007, 0.012)),
    ("pyramid", "ear.L", "coat", (0.05, -0.17, 0.4), (0.025, 0.012, 0.045)),
    ("pyramid", "ear.R", "coat", (-0.05, -0.17, 0.4), (0.025, 0.012, 0.045)),
    ("sphere", "tail.1", "coat", (0, 0.22, 0.235), (0.035, 0.06, 0.035)),
    ("sphere", "tail.2", "coat", (0, 0.31, 0.225), (0.045, 0.06, 0.042)),
    ("sphere", "tail.3", "cream", (0, 0.39, 0.195), (0.033, 0.045, 0.033)),
]
for side, sx in ((".L", 0.045), (".R", -0.045)):
    for leg, y in (("front", -0.1), ("hind", 0.11)):
        FOX_PIECES += [
            ("cylinder", "%s_leg%s" % (leg, side), "coat", (sx, y, 0.13), (0.022, 0.022, 0.05)),
            ("cylinder", "%s_shin%s" % (leg, side), "dark", (sx, y, 0.045), (0.017, 0.017, 0.045)),
        ]


def _fox_piece(bm, shape, centre, size):
    if shape in ("cone", "pyramid"):
        before = set(bm.verts)
        segs = 12 if shape == "cone" else 4
        if shape == "cone":   # a snout pointing forward (-Y)
            rot = Matrix.Rotation(math.radians(90), 4, "X")
            m = Matrix.Translation(centre) @ rot @ Matrix.Diagonal((size[0], size[2], size[1], 1.0))
        else:                 # an ear pointing up
            m = Matrix.Translation(centre) @ Matrix.Diagonal((*size, 1.0))
        bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=1.0, radius2=0.0, depth=2.0, matrix=m)
        return [v for v in bm.verts if v not in before]
    return er._add_piece(bm, shape, centre, size)


def _fox_trot(i):
    """Frame i of 8 of a trot: the diagonal pairs (front left with hind right) move together."""
    t = i / 8.0 * 2.0 * math.pi
    a = 28.0 * math.sin(t)
    lift_a = 35.0 * max(0.0, math.cos(t))      # the pair swinging forward lifts its feet
    lift_b = 35.0 * max(0.0, -math.cos(t))
    bob = 0.008 * abs(math.sin(t)) - 0.008
    return {
        "front_leg.L": (-a, 0, 0), "hind_leg.R": (-a, 0, 0),
        "front_leg.R": (a, 0, 0), "hind_leg.L": (a, 0, 0),
        "front_shin.L": (-lift_a, 0, 0), "hind_shin.R": (lift_a, 0, 0),
        "front_shin.R": (-lift_b, 0, 0), "hind_shin.L": (lift_b, 0, 0),
        "tail.1": (6 * math.sin(2 * t), 0, 8 * math.sin(t)), "tail.2": (0, 0, 10 * math.sin(t - 0.6)),
        "tail.3": (0, 0, 12 * math.sin(t - 1.2)),
        "head": (3 * math.sin(2 * t), 0, 0),
        "loc": (0, 0, bob),
    }


def _fox_idle(i):
    """Frame i of 16 of resting: a slow breath, the tail swishing, an ear flick near the end."""
    t = i / 16.0 * 2.0 * math.pi
    flick = 25.0 if i in (12, 13) else 0.0
    return {
        "chest": (2.0 * math.sin(t), 0, 0),
        "tail.1": (0, 0, 10 * math.sin(t)), "tail.2": (0, 0, 14 * math.sin(t - 0.7)),
        "tail.3": (0, 0, 16 * math.sin(t - 1.4)),
        "ear.L": (0, -flick, 0), "head": (0, 0, 4 * math.sin(t * 0.5)),
    }


def _key(rig, frame, pose):
    for pb in rig.pose.bones:
        pb.rotation_euler = Euler([math.radians(a) for a in pose.get(pb.name, (0, 0, 0))], "XYZ")
        pb.keyframe_insert("rotation_euler", frame=frame)
        if pb.name == "hips":
            pb.location = Vector(pose.get("loc", (0, 0, 0)))
            pb.keyframe_insert("location", frame=frame)


LEG_BONES = {n for n, *_ in FOX_BONES if "_leg" in n or "_shin" in n}
HEAD_BONES = {"head", "ear.L", "ear.R"}
LEG_K = 0.21 / 0.17       # today's fox stands on longer legs than the first guess
LIFT = 0.04               # so the body rises by the legs' extra length
FOX_HEAD_C = Vector((0, -0.2, 0.31))
HEAD_K = 1.35             # and has a big head and tall ears (it's about 20 px tall in its 32 px cell)


WIDE = 1.75               # today's fox is chunky: about 13 px across from the front, not 5
LEG_SPREAD = 1.4


def _fox_point(bone, p, is_size=False):
    """Today's chunky proportions, applied over the blockout's numbers. The root stays on the origin."""
    p = Vector(p)
    if bone == "root":
        return p
    if bone in LEG_BONES:
        return p * Vector((1.45, 1.3, LEG_K)) if is_size else p * Vector((LEG_SPREAD, 1, LEG_K))
    if bone in HEAD_BONES:
        if is_size:
            return p * HEAD_K * Vector((1.3, 1.1, 1.1))
        q = FOX_HEAD_C + (p - FOX_HEAD_C) * HEAD_K * Vector((1.3, 1.1, 1.1))
        return q + Vector((0, 0, LIFT + 0.03))
    if is_size:
        return p * Vector((WIDE, 1.05, 1.25))
    return p + Vector((0, 0, LIFT))


def build_fox():
    global FOX_BONES, FOX_PIECES
    FOX_BONES = [(n, par, tuple(_fox_point(n if n not in ("neck",) else "chest", h)),
                  tuple(_fox_point(n if n != "neck" else "head", t))) for n, par, h, t in FOX_BONES]
    FOX_PIECES = [(sh, b, r, tuple(_fox_point(b, c)), tuple(_fox_point(b, sz, True)))
                  for sh, b, r, c, sz in FOX_PIECES]
    er._clear_scene()
    arm = bpy.data.armatures.new("fox")
    rig = bpy.data.objects.new("fox", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in FOX_BONES:
        b = arm.edit_bones.new(name)
        b.head, b.tail, b.roll = Vector(head), Vector(tail), 0.0
        b.use_deform = name != "root"
        if parent:
            b.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"

    regions = list(FOX_REGIONS)
    mats = []
    for r in regions:
        m = bpy.data.materials.new("region." + r)
        m.diffuse_color = er._hex(FOX_REGIONS[r])
        mats.append(m)
    bm = bmesh.new()
    groups = {}
    for shape, bone, region, centre, size in FOX_PIECES:
        verts = _fox_piece(bm, shape, Vector(centre), size)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = regions.index(region)
            f.smooth = True
        groups.setdefault(bone, []).extend(verts)
    bm.verts.index_update()
    idx = {b: [v.index for v in vs] for b, vs in groups.items()}
    _object("fox_body", bm, rig, idx, mats)
    bm.free()

    for name, frames, fn, loops in (("stand", 1, lambda i: {}, False), ("trot", 8, _fox_trot, True),
                                    ("idle", 16, _fox_idle, True)):
        er._new_action(rig, name)
        for i in range(frames):
            _key(rig, i, fn(i))
        if loops:
            _key(rig, frames, fn(0))
    rig.animation_data.action = bpy.data.actions["trot"]
    _gltf(os.path.join(HERE, "spike_fox.glb"), [rig, bpy.data.objects["fox_body"]])


if __name__ == "__main__":
    build_person()
    build_fox()
