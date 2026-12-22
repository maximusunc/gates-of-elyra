"""
Elyra rig tools for Blender (docs/3d-character-rigs-plan.md, Phase 0).

Run this once per Blender session: open it in the Scripting workspace's text editor and press
Run Script (or Alt+P). An "Elyra" tab appears in the 3D view's sidebar (press N to show the
sidebar) with these buttons:

  Build mannequin  a fresh scene: a blockout person with an armature, colour regions,
                   a "stand" and a "walk" action, a ground plane, a light and a preview camera
  Build fox        the same for the fox (Phase 3): a "trot" and an "idle" action
  Check            lists everything that breaks the conventions (below), or says it's fine
  Export .glb      checks, then writes gates-of-elyra/assets/rig3d/<this file's name>.glb
  Preview camera   looks through the preview camera (roughly the game's view)

It also runs without the interface, which is how it's tested:
  blender --background --python elyra_rig3d.py -- build out.blend [person|fox]
  blender --background file.blend --python elyra_rig3d.py -- check
  blender --background file.blend --python elyra_rig3d.py -- export [out.glb]

THE CONVENTIONS (written up in docs/rig3d-conventions.md):
  - 1 Blender unit = PX_PER_UNIT game pixels at the game's world size (how SHARP a sprite is,
    its texels per game pixel, is chosen when Godot renders it, not here).
  - The character's FEET stand on the origin, and it is centred on it.
  - It faces -Y (Blender's Front view, numpad 1, looks at its face). Z is up; the glTF exporter
    turns that into Godot's Y-up, so never rotate the model to "fix" it.
  - Objects carry no transform of their own (location 0, rotation 0, scale 1): shape the mesh
    and pose the bones instead.
  - Bone names follow BONES (".L"/".R" so Blender's mirror tools work). SOCKET bones don't bend
    the mesh; they mark places for the game (CharacterAnchors: hand, shoulder, top, middle).
  - Colour regions are material slots named "region.<name>". The game fills each with the
    look's colour, so the colour in Blender is only a preview.
  - An action per pose, named as in the kind's poses; frame N is sheet column N of that pose. A
    looping pose repeats its first frame one past its end, so the loop is smooth.
  - Each kind (person, fox, ...) has its own bones, regions and poses (KINDS, below). The armature
    says which kind it is in its custom property "elyra_kind" (Object properties > Custom
    Properties); without one it's a person.

Tested on Blender 5.3; written to work on 4.2 and later.
"""

import math
import os
import sys

import bpy  # first: outside Blender (the bpy module), bmesh exists only once bpy is loaded
import bmesh
from mathutils import Euler, Matrix, Vector

PX_PER_UNIT = 32.0

# Deform bones (they bend the mesh), as (name, parent, head, tail). Heads and tails in Blender
# units, for the mannequin; a real model moves them but keeps the names and the parents.
BONES = [
    ("root", None, (0, 0, 0), (0, 0.12, 0)),
    ("hips", "root", (0, 0, 0.34), (0, 0, 0.42)),
    ("spine", "hips", (0, 0, 0.42), (0, 0, 0.52)),
    ("chest", "spine", (0, 0, 0.52), (0, 0, 0.6)),
    ("neck", "chest", (0, 0, 0.6), (0, 0, 0.64)),
    ("head", "neck", (0, 0, 0.64), (0, 0, 0.96)),
    ("upper_arm.L", "chest", (0.14, 0, 0.58), (0.17, 0, 0.47)),
    ("forearm.L", "upper_arm.L", (0.17, 0, 0.47), (0.18, 0, 0.37)),
    ("hand.L", "forearm.L", (0.18, 0, 0.37), (0.18, 0, 0.33)),
    ("upper_arm.R", "chest", (-0.14, 0, 0.58), (-0.17, 0, 0.47)),
    ("forearm.R", "upper_arm.R", (-0.17, 0, 0.47), (-0.18, 0, 0.37)),
    ("hand.R", "forearm.R", (-0.18, 0, 0.37), (-0.18, 0, 0.33)),
    ("thigh.L", "hips", (0.065, 0, 0.34), (0.065, 0, 0.19)),
    ("shin.L", "thigh.L", (0.065, 0, 0.19), (0.065, 0, 0.04)),
    ("foot.L", "shin.L", (0.065, 0, 0.04), (0.065, -0.07, 0.02)),
    ("thigh.R", "hips", (-0.065, 0, 0.34), (-0.065, 0, 0.19)),
    ("shin.R", "thigh.R", (-0.065, 0, 0.19), (-0.065, 0, 0.04)),
    ("foot.R", "shin.R", (-0.065, 0, 0.04), (-0.065, -0.07, 0.02)),
]
NON_DEFORM = {"root"}
# Socket bones: (name, parent, head). They mark places, never bend anything.
SOCKETS = [
    ("socket.hand", "hand.R", (-0.18, -0.01, 0.34)),
    ("socket.shoulder", "chest", (-0.1, 0.04, 0.6)),
    ("socket.top", "head", (0, 0, 0.96)),
    ("socket.middle", "spine", (0, 0, 0.48)),
]
SOCKET_LEN = 0.04

# Colour regions, with the starter look's colours (RigPerson.DEFAULTS) as their preview.
REGIONS = {
    "skin": "#eec3a1",
    "hair": "#7a4a2e",
    "top": "#c9603d",
    "bottom": "#4f6a8a",
    "shoes": "#6b4630",
    "accent": "#f4e6cc",
    "eyes": "#2a2030",
}

# The poses a person may have: name -> (frames, loops). Frame N becomes sheet column N.
POSES = {
    "stand": (1, False),
    "walk": (8, True),
    "sit": (1, False),
    "lie": (1, False),
    "hold": (1, False),
}

FEET_TOLERANCE = 0.005  # units (a sixth of a game pixel)
CENTRE_TOLERANCE = 0.05


# ------------------------------------------------------------------ building the mannequin

def _hex(c):
    c = c.lstrip("#")
    srgb = [int(c[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    # Blender's colours are linear; turn sRGB into linear so the preview matches the hex.
    lin = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in srgb]
    return (*lin, 1.0)


def _region_material(name, regions=None):
    colour = (regions or REGIONS)[name]
    mat_name = "region." + name
    mat = bpy.data.materials.get(mat_name) or bpy.data.materials.new(mat_name)
    mat.diffuse_color = _hex(colour)
    try:
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is not None:
            bsdf.inputs["Base Color"].default_value = _hex(colour)
            bsdf.inputs["Roughness"].default_value = 0.8
    except (AttributeError, KeyError):
        pass
    return mat


# Blockout pieces: (shape, bone, region, centre, size). Each piece follows ONE bone rigidly,
# which is all a blockout needs; real weights come with a real mesh.
PIECES = [
    ("sphere", "head", "skin", (0, 0, 0.79), (0.17, 0.155, 0.16)),
    ("sphere", "head", "hair", (0, 0.025, 0.83), (0.18, 0.16, 0.15)),
    ("sphere", "head", "eyes", (0.055, -0.145, 0.78), (0.022, 0.012, 0.03)),
    ("sphere", "head", "eyes", (-0.055, -0.145, 0.78), (0.022, 0.012, 0.03)),
    ("cylinder", "neck", "skin", (0, 0, 0.62), (0.04, 0.04, 0.04)),
    ("sphere", "chest", "top", (0, 0, 0.55), (0.13, 0.09, 0.08)),
    ("sphere", "spine", "top", (0, 0, 0.46), (0.12, 0.085, 0.08)),
    ("sphere", "hips", "bottom", (0, 0, 0.37), (0.12, 0.085, 0.06)),
    ("cylinder", "upper_arm.L", "top", (0.155, 0, 0.525), (0.035, 0.035, 0.06)),
    ("cylinder", "forearm.L", "skin", (0.175, 0, 0.42), (0.03, 0.03, 0.055)),
    ("sphere", "hand.L", "skin", (0.18, 0, 0.345), (0.035, 0.03, 0.035)),
    ("cylinder", "upper_arm.R", "top", (-0.155, 0, 0.525), (0.035, 0.035, 0.06)),
    ("cylinder", "forearm.R", "skin", (-0.175, 0, 0.42), (0.03, 0.03, 0.055)),
    ("sphere", "hand.R", "skin", (-0.18, 0, 0.345), (0.035, 0.03, 0.035)),
    ("cylinder", "thigh.L", "bottom", (0.065, 0, 0.265), (0.045, 0.045, 0.08)),
    ("cylinder", "shin.L", "bottom", (0.065, 0, 0.115), (0.04, 0.04, 0.08)),
    ("box", "foot.L", "shoes", (0.065, -0.025, 0.02), (0.04, 0.065, 0.02)),
    ("cylinder", "thigh.R", "bottom", (-0.065, 0, 0.265), (0.045, 0.045, 0.08)),
    ("cylinder", "shin.R", "bottom", (-0.065, 0, 0.115), (0.04, 0.04, 0.08)),
    ("box", "foot.R", "shoes", (-0.065, -0.025, 0.02), (0.04, 0.065, 0.02)),
]


# ------------------------------------------------------------------ the fox (Phase 3)

# Its bones. It faces -Y like the person, its feet on the origin. "ribs" holds only the chest's own shapes, so the
# breath (a slight swell of the ribs) leaves the legs planted; "eye.L"/"eye.R" hold only the eyes, so a blink is the
# eye bones scaled to nothing.
FOX_BONES = [
    ("root", None, (0, 0, 0), (0, 0.1, 0)),
    ("hips", "root", (0, 0.15, 0.23), (0, 0.02, 0.24)),
    ("chest", "hips", (0, 0.02, 0.24), (0, -0.12, 0.25)),
    ("ribs", "chest", (0, 0.02, 0.24), (0, -0.1, 0.24)),
    ("neck", "chest", (0, -0.12, 0.25), (0, -0.13, 0.36)),
    ("head", "neck", (0, -0.13, 0.36), (0, -0.3, 0.4)),
    ("eye.L", "head", (0.105, -0.25, 0.44), (0.105, -0.29, 0.44)),
    ("eye.R", "head", (-0.105, -0.25, 0.44), (-0.105, -0.29, 0.44)),
    ("ear.L", "head", (0.13, -0.12, 0.5), (0.13, -0.12, 0.62)),
    ("ear.R", "head", (-0.13, -0.12, 0.5), (-0.13, -0.12, 0.62)),
    ("tail.1", "hips", (0, 0.2, 0.27), (0, 0.29, 0.32)),
    ("tail.2", "tail.1", (0, 0.29, 0.32), (0, 0.37, 0.3)),
    ("tail.3", "tail.2", (0, 0.37, 0.3), (0, 0.42, 0.23)),
]
for _side, _x in ((".L", 0.095), (".R", -0.095)):
    for _leg, _y, _parent in (("front", -0.11, "chest"), ("hind", 0.15, "hips")):
        FOX_BONES += [
            ("%s_leg%s" % (_leg, _side), _parent, (_x, _y, 0.17), (_x, _y, 0.09)),
            ("%s_shin%s" % (_leg, _side), "%s_leg%s" % (_leg, _side), (_x, _y, 0.09), (_x, _y, 0.005)),
        ]
FOX_SOCKETS = [
    ("socket.top", "head", (0, -0.13, 0.62)),       # between the ear tips
    ("socket.middle", "chest", (0, 0, 0.24)),
    ("socket.mouth", "head", (0, -0.37, 0.36)),     # where it would carry something
]

# Its regions, as today's red fox (tools/pixelart/animals.py). Every coat is a colour set baked from the same
# model, so these are only the preview: "coat" is a ramp's base, "leg" the base with a dark side, "dark" its dark
# (inner ears), "cream" its light (face, bib, flanks, belly, tail tip).
FOX_REGIONS = {
    "coat": "#c85f23",
    "leg": "#c85f23",
    "dark": "#8c3c14",
    "cream": "#f5e1c8",
    "nose": "#191419",
    "eyes": "#191419",
}

# (shape, bone, region, centre, half-size). Sized from today's sheets: about 25 px nose to tail, a 12 px wide
# head and body, a 6 px deep body on 4 px legs, a big round head and a high round brush (1 px = 1/32 unit).
FOX_PIECES = [
    ("sphere", "ribs", "coat", (0, -0.08, 0.25), (0.165, 0.13, 0.08)),        # shoulders
    ("sphere", "hips", "coat", (0, 0.09, 0.25), (0.145, 0.12, 0.08)),
    ("sphere", "ribs", "cream", (0, 0.03, 0.235), (0.175, 0.2, 0.075)),       # flanks: the back stays coat
    ("sphere", "ribs", "cream", (0, 0.0, 0.19), (0.12, 0.2, 0.05)),           # belly
    ("sphere", "ribs", "cream", (0, -0.19, 0.25), (0.11, 0.05, 0.07)),        # bib
    ("sphere", "head", "coat", (0, -0.14, 0.42), (0.19, 0.125, 0.1)),
    ("sphere", "head", "cream", (0, -0.18, 0.4), (0.195, 0.12, 0.08)),        # the face: the crown stays coat
    ("cone", "head", "cream", (0, -0.325, 0.385), (0.055, 0.06, 0.04)),       # the muzzle
    ("sphere", "head", "nose", (0, -0.382, 0.39), (0.02, 0.014, 0.016)),
    ("sphere", "eye.L", "eyes", (0.105, -0.28, 0.44), (0.022, 0.014, 0.026)),
    ("sphere", "eye.R", "eyes", (-0.105, -0.28, 0.44), (0.022, 0.014, 0.026)),
    ("pyramid", "ear.L", "coat", (0.13, -0.12, 0.56), (0.05, 0.022, 0.06)),
    ("pyramid", "ear.R", "coat", (-0.13, -0.12, 0.56), (0.05, 0.022, 0.06)),
    ("pyramid", "ear.L", "dark", (0.13, -0.143, 0.55), (0.024, 0.006, 0.035)),   # the ear's dark inside
    ("pyramid", "ear.R", "dark", (-0.13, -0.143, 0.55), (0.024, 0.006, 0.035)),
    ("sphere", "tail.1", "coat", (0, 0.26, 0.3), (0.06, 0.06, 0.06)),
    ("sphere", "tail.2", "coat", (0, 0.35, 0.31), (0.085, 0.075, 0.09)),
    ("sphere", "tail.3", "cream", (0, 0.39, 0.235), (0.065, 0.055, 0.06)),
]
for _side, _x in ((".L", 0.095), (".R", -0.095)):
    for _leg, _y in (("front", -0.11), ("hind", 0.15)):
        FOX_PIECES += [
            ("cylinder", "%s_leg%s" % (_leg, _side), "leg", (_x, _y, 0.13), (0.055, 0.05, 0.045)),
            ("cylinder", "%s_shin%s" % (_leg, _side), "leg", (_x, _y, 0.0475), (0.05, 0.046, 0.0475)),
        ]

FOX_POSES = {
    "trot": (8, True),
    "idle": (16, True),
}


def _fox_trot(i):
    """Frame i of 8 of a trot: the diagonal pairs (front left with hind right) swing together, the pair coming
    forward lifts its feet, the body bobs and the brush sways. Negative X swings a leg forward (see _walk_pose)."""
    t = i / 8.0 * 2.0 * math.pi
    a = 28.0 * math.sin(t)
    lift_a = 35.0 * max(0.0, math.cos(t))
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


# Today's idle loop (tools/pixelart/gait.py, _idle): the brush swishes one way over frames 3-5 and back over 11-13,
# it blinks on frame 11 and breathes over frames 5-7.
_SWISH = [0, 0.4, 0.8, 1, 1, 1, 0.6, 0.2, 0, 0, -0.4, -0.8, -1, -1, -0.6, -0.2]


def _fox_idle(i):
    s = _SWISH[i]
    breath = {5: 0.6, 6: 1.0, 7: 0.6}.get(i, 0.0)
    pose = {
        "tail.1": (0, 0, 9 * s), "tail.2": (0, 0, 13 * s), "tail.3": (0, 0, 16 * s),
        "scale:ribs": (1 + 0.05 * breath, 1, 1 + 0.06 * breath),
    }
    if i == 11:
        pose["scale:eye.L"] = pose["scale:eye.R"] = (0.01, 0.01, 0.01)
    return pose


def _make_fox_actions(rig):
    for name, (frames, loops) in FOX_POSES.items():
        fn = _fox_trot if name == "trot" else _fox_idle
        _new_action(rig, name)
        for i in range(frames):
            _key_pose(rig, i, fn(i))
        if loops:
            _key_pose(rig, frames, fn(0))


# Every kind the tools know. "middle_z" aims the preview camera; "first" is the action it plays when built.
KINDS = {
    "person": {"bones": BONES, "non_deform": NON_DEFORM, "sockets": SOCKETS, "regions": REGIONS,
               "pieces": PIECES, "poses": POSES, "required": ["stand"], "middle_z": 0.45, "view": 1.25,
               "first": "walk"},
    "fox": {"bones": FOX_BONES, "non_deform": {"root"}, "sockets": FOX_SOCKETS, "regions": FOX_REGIONS,
            "pieces": FOX_PIECES, "poses": FOX_POSES, "required": ["trot", "idle"], "middle_z": 0.28,
            "view": 1.0, "first": "trot"},
}


def kind_of(rig):
    return rig.get("elyra_kind", "person") if rig is not None else "person"


def _add_piece(bm, shape, centre, size):
    """Adds one shape to bm, sized by its half-extents, and returns its new vertices."""
    before = set(bm.verts)
    scale = Matrix.Diagonal((*size, 1.0))
    m = Matrix.Translation(centre) @ scale
    if shape == "sphere":
        bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0, matrix=m)
    elif shape == "cone":        # a snout: pointing forward (-Y), its size given as (across, along, up)
        rot = Matrix.Rotation(math.radians(90), 4, "X")
        m = Matrix.Translation(centre) @ rot @ Matrix.Diagonal((size[0], size[2], size[1], 1.0))
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=1.0, radius2=0.0, depth=2.0, matrix=m)
    elif shape == "pyramid":     # an ear: four-sided, pointing up
        bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=1.0, radius2=0.0, depth=2.0, matrix=m)
    elif shape == "cylinder":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=1.0, radius2=1.0,
                              depth=2.0, matrix=m)
    else:
        bmesh.ops.create_cube(bm, size=2.0, matrix=m)
    return [v for v in bm.verts if v not in before]


def _clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions, bpy.data.cameras,
                 bpy.data.lights, bpy.data.materials):
        for block in list(coll):
            coll.remove(block)


def build_mannequin():
    """Replaces the scene with the blockout mannequin, its armature, actions, light and camera."""
    return build("person")


def build_fox():
    """Replaces the scene with the blockout fox, its armature, actions, light and camera."""
    return build("fox")


def build(kind):
    """Replaces the scene with a kind's blockout: its armature, mesh, actions, light and camera."""
    k = KINDS[kind]
    _clear_scene()
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    collection = scene.collection

    # The armature: bones are made in Edit mode, so it's the one place we need a mode switch.
    arm_data = bpy.data.armatures.new("rig")
    arm_data.display_type = "STICK"
    rig = bpy.data.objects.new("rig", arm_data)
    rig["elyra_kind"] = kind
    rig.show_in_front = True
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    edit = arm_data.edit_bones
    for name, parent, head, tail in k["bones"]:
        b = edit.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        b.roll = 0.0
        b.use_deform = name not in k["non_deform"]
        if parent:
            b.parent = edit[parent]
            b.use_connect = (Vector(head) - edit[parent].tail).length < 1e-6 and name != "hips"
    for name, parent, head in k["sockets"]:
        b = edit.new(name)
        b.head = Vector(head)
        b.tail = Vector(head) + Vector((0, 0, SOCKET_LEN))
        b.use_deform = False
        b.parent = edit[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"   # angles you can read, instead of quaternions
    for name, _, _ in k["sockets"]:
        rig.data.bones[name].hide = False

    # The body: every piece in one mesh, each bound fully to its bone.
    bm = bmesh.new()
    mats = list(k["regions"].keys())
    groups = {}
    for shape, bone, region, centre, size in k["pieces"]:
        verts = _add_piece(bm, shape, Vector(centre), size)
        groups.setdefault(bone, []).extend(verts)
        faces = {f for v in verts for f in v.link_faces}
        for f in faces:
            f.material_index = mats.index(region)
            f.smooth = True
    mesh = bpy.data.meshes.new("body")
    bm.to_mesh(mesh)
    index_of = {}
    for i, v in enumerate(bm.verts):
        index_of[v] = i
    bm.free()
    body = bpy.data.objects.new("body", mesh)
    collection.objects.link(body)
    for region in mats:
        mesh.materials.append(_region_material(region, k["regions"]))
    # bm.to_mesh keeps vertex order, so index_of maps each piece's verts onto the mesh.
    for bone, verts in groups.items():
        vg = body.vertex_groups.new(name=bone)
        vg.add([index_of[v] for v in verts], 1.0, "REPLACE")
    body.parent = rig
    mod = body.modifiers.new("rig", "ARMATURE")
    mod.object = rig

    if kind == "fox":
        _make_fox_actions(rig)
    else:
        _make_actions(rig)
    _make_stage(scene, k)
    rig.animation_data.action = bpy.data.actions[k["first"]]
    scene.frame_start, scene.frame_end = 0, k["poses"][k["first"]][0] - 1
    scene.frame_set(0)
    return rig


def _key_pose(rig, frame, pose):
    """Sets and keys every bone: pose maps a bone to (rx, ry, rz) in degrees, "scale:<bone>" to its
    scale, or 'loc' to the hips' offset. Bones not named go back to rest, so every frame is complete.
    Scale is keyed only for bones some pose of this kind scales (_SCALED)."""
    for pb in rig.pose.bones:
        rot = pose.get(pb.name, (0.0, 0.0, 0.0))
        pb.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
        pb.keyframe_insert("rotation_euler", frame=frame)
        if pb.name in _SCALED.get(kind_of(rig), ()):
            pb.scale = Vector(pose.get("scale:" + pb.name, (1.0, 1.0, 1.0)))
            pb.keyframe_insert("scale", frame=frame)
        if pb.name == "hips":
            pb.location = Vector(pose.get("loc", (0.0, 0.0, 0.0)))
            pb.keyframe_insert("location", frame=frame)


_SCALED = {"fox": ("ribs", "eye.L", "eye.R")}


def _new_action(rig, name):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True   # keep it in the file even while no object is playing it
    if rig.animation_data is None:
        rig.animation_data_create()
    rig.animation_data.action = act
    return act


def _walk_pose(i):
    """Frame i of 8 of a plain walk. The limb bones hang down the -Z axis with no roll, so a
    NEGATIVE X rotation swings a leg or arm FORWARD (toward -Y, where it faces) and a positive one
    swings it back: a knee bends with a positive X, an elbow with a negative one."""
    t = i / 8.0 * 2.0 * math.pi
    swing = 24.0 * math.sin(t)
    # The knee bends most while a leg passes under the body and swings through.
    knee_l = 30.0 * max(0.0, math.sin(t + 0.5 * math.pi) * -1.0 + 0.2) / 1.2
    knee_r = 30.0 * max(0.0, math.sin(t - 0.5 * math.pi) * -1.0 + 0.2) / 1.2
    bob = 0.012 * abs(math.cos(t))   # highest as the legs pass, lowest at full stride
    return {
        "thigh.L": (-swing, 0, 0), "thigh.R": (swing, 0, 0),
        "shin.L": (knee_l, 0, 0), "shin.R": (knee_r, 0, 0),
        "upper_arm.L": (0.8 * swing, 0, 0), "upper_arm.R": (-0.8 * swing, 0, 0),
        "forearm.L": (-8, 0, 0), "forearm.R": (-8, 0, 0),
        "chest": (0, 0, 4.0 * math.sin(t)),
        "loc": (0, 0, bob - 0.012),
    }


def _make_actions(rig):
    _new_action(rig, "stand")
    _key_pose(rig, 0, {})
    _new_action(rig, "walk")
    for i in range(8):
        _key_pose(rig, i, _walk_pose(i))
    _key_pose(rig, 8, _walk_pose(0))   # one past the end repeats the first frame: a smooth loop


def _make_stage(scene, k):
    ground_mesh = bpy.data.meshes.new("ground")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1.0)
    bm.to_mesh(ground_mesh)
    bm.free()
    ground = bpy.data.objects.new("ground (not exported)", ground_mesh)
    ground.hide_select = True
    gmat = bpy.data.materials.new("preview.ground")
    gmat.diffuse_color = _hex("#6f8f5a")
    ground_mesh.materials.append(gmat)
    scene.collection.objects.link(ground)

    sun = bpy.data.objects.new("light (not exported)", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = Euler((math.radians(50), 0, math.radians(-35)), "XYZ")
    scene.collection.objects.link(sun)

    cam_data = bpy.data.cameras.new("preview")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = k["view"]
    cam = bpy.data.objects.new("preview camera (not exported)", cam_data)
    elev = math.radians(20)   # how far the game's camera looks down; chosen in Phase 1
    dist = 5.0
    cam.location = (0, -dist * math.cos(elev), k["middle_z"] + dist * math.sin(elev))
    cam.rotation_euler = Euler((math.radians(90) - elev, 0, 0), "XYZ")
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x = scene.render.resolution_y = 256
    scene.render.film_transparent = True


# ------------------------------------------------------------------ checking

def _armatures():
    return [o for o in bpy.data.objects if o.type == "ARMATURE"]


def _exported_meshes():
    return [o for o in bpy.data.objects if o.type == "MESH" and "(not exported)" not in o.name]


def _rest_extent(meshes):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for v in o.data.vertices:
            p = o.matrix_world @ v.co
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
    return lo, hi


def _untransformed(o):
    return (o.location.length < 1e-6 and Vector(o.rotation_euler).length < 1e-6
            and (o.scale - Vector((1, 1, 1))).length < 1e-6)


def check():
    """Returns a list of problems in plain words; an empty list means it's fine to export."""
    problems = []
    arms = _armatures()
    if len(arms) != 1:
        return ["There should be exactly one armature; found %d." % len(arms)]
    rig = arms[0]
    kind = kind_of(rig)
    if kind not in KINDS:
        return ["The armature says it's a '%s' (its elyra_kind property); the tools know %s."
                % (kind, ", ".join(KINDS))]
    k = KINDS[kind]
    regions, poses = k["regions"], k["poses"]
    if not _untransformed(rig):
        problems.append("The armature '%s' has been moved, turned or scaled as an object. In Object "
                        "mode, select it and use Object > Apply > All Transforms." % rig.name)
    bones = rig.data.bones
    for name, _, _, _ in k["bones"]:
        if name not in bones:
            problems.append("Missing bone '%s'." % name)
        elif bones[name].use_deform != (name not in k["non_deform"]):
            problems.append("Bone '%s' should %sbend the mesh (Bone properties > Deform)."
                            % (name, "not " if name in k["non_deform"] else ""))
    for name, _, _ in k["sockets"]:
        if name not in bones:
            problems.append("Missing socket bone '%s'." % name)
        elif bones[name].use_deform:
            problems.append("Socket '%s' must not bend the mesh: untick Deform in its Bone properties."
                            % name)

    meshes = _exported_meshes()
    if not meshes:
        problems.append("There's no mesh to export.")
    deform = {b.name for b in bones if b.use_deform}
    for o in meshes:
        if o.parent != rig:
            problems.append("Mesh '%s' isn't parented to the armature." % o.name)
        if not _untransformed(o):
            problems.append("Mesh '%s' has been moved, turned or scaled as an object. Apply its "
                            "transforms (Object > Apply > All Transforms)." % o.name)
        if not any(m.type == "ARMATURE" and m.object == rig for m in o.modifiers):
            problems.append("Mesh '%s' has no Armature modifier pointing at '%s'." % (o.name, rig.name))
        for slot in o.material_slots:
            m = slot.material
            if m is None or not m.name.startswith("region.") or m.name[7:] not in regions:
                problems.append("Mesh '%s' uses material '%s'. Every material should be a colour "
                                "region: %s." % (o.name, m.name if m else "(empty)",
                                                 ", ".join("region." + r for r in regions)))
        index_to_group = {g.index: g.name for g in o.vertex_groups}
        loose = 0
        for v in o.data.vertices:
            if not any(g.weight > 0 and index_to_group.get(g.group) in deform for g in v.groups):
                loose += 1
        if loose:
            problems.append("Mesh '%s' has %d vertices no bone moves (they'd stay behind when it "
                            "walks). Weight paint them." % (o.name, loose))

    if meshes:
        lo, hi = _rest_extent(meshes)
        if abs(lo.z) > FEET_TOLERANCE:
            problems.append("The feet should stand on the origin: the lowest point is at z = %.3f. "
                            "Move the mesh (in Edit mode), not the object." % lo.z)
        cx, cy = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2
        if abs(cx) > CENTRE_TOLERANCE or abs(cy) > CENTRE_TOLERANCE:
            problems.append("The character should be centred on the origin; its middle is at "
                            "x = %.3f, y = %.3f." % (cx, cy))

    for act in bpy.data.actions:
        if act.name not in poses:
            problems.append("Action '%s' isn't a known pose for a %s (%s). Rename it, or ask for a new "
                            "pose to be added to the list." % (act.name, kind, ", ".join(poses)))
            continue
        frames, loops = poses[act.name]
        lo_f, hi_f = act.frame_range
        want = frames if loops else frames - 1
        if loops and (int(round(lo_f)) != 0 or int(round(hi_f)) != frames):
            problems.append("Action '%s' should key frames 0 to %d (frame %d repeats frame 0, so it "
                            "loops); it runs %d to %d." % (act.name, frames, frames, lo_f, hi_f))
        elif not loops and (int(round(lo_f)) != 0 or int(round(hi_f)) > want):
            problems.append("Action '%s' should key frame 0 only%s; it runs %d to %d."
                            % (act.name, "" if want == 0 else " to %d" % want, lo_f, hi_f))
        if not act.use_fake_user:
            problems.append("Action '%s' has no fake user, so Blender may drop it on save. Click the "
                            "shield icon next to its name." % act.name)
    for name in k["required"]:
        if name not in bpy.data.actions:
            problems.append("There's no '%s' action." % name)
    return problems


# ------------------------------------------------------------------ exporting

def _repo_assets_dir(blend_path):
    d = os.path.dirname(os.path.abspath(blend_path))
    while True:
        if os.path.exists(os.path.join(d, "gates-of-elyra", "project.godot")):
            return os.path.join(d, "gates-of-elyra", "assets", "rig3d")
        parent = os.path.dirname(d)
        if parent == d:
            return None
        d = parent


def _gltf_kwargs(**wanted):
    """Only the options this Blender's glTF exporter knows (their names change between versions)."""
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    return {k: v for k, v in wanted.items() if k in props}


def export(path=None):
    """Checks, then writes the .glb. Returns (path or None, problems)."""
    problems = check()
    if problems:
        return None, problems
    if path is None:
        blend = bpy.data.filepath
        if not blend:
            return None, ["Save the .blend first (into art-src/rig3d/ in the repo), so the export "
                          "knows its name and where the game is."]
        out_dir = _repo_assets_dir(blend)
        if out_dir is None:
            return None, ["Couldn't find the game (gates-of-elyra/project.godot) above this .blend. "
                          "Save it inside the repo, in art-src/rig3d/."]
        os.makedirs(out_dir, exist_ok=True)
        path = os.path.join(out_dir, os.path.splitext(os.path.basename(blend))[0] + ".glb")

    rig = _armatures()[0]
    was = rig.animation_data.action if rig.animation_data else None
    # Export only the rig and its meshes: deselect everything else (ground, light, camera).
    for o in bpy.data.objects:
        o.hide_select = False
        o.select_set(o == rig or o in _exported_meshes())
    bpy.ops.export_scene.gltf(**_gltf_kwargs(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,            # keep the armature live: the game poses it
        export_skins=True,
        export_morph=True,             # shape keys (the body sliders, from Phase 4)
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_def_bones=False,        # keep the socket bones: the game reads them
        export_cameras=False,
        export_lights=False,
    ))
    if rig.animation_data:
        rig.animation_data.action = was
    return path, []


# ------------------------------------------------------------------ the sidebar panel

class ELYRA_OT_build(bpy.types.Operator):
    bl_idname = "elyra.build_mannequin"
    bl_label = "Build mannequin"
    bl_description = "Replace this scene with the blockout mannequin (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_mannequin()
        self.report({"INFO"}, "Mannequin built. Press Space to play its walk.")
        return {"FINISHED"}


class ELYRA_OT_build_fox(bpy.types.Operator):
    bl_idname = "elyra.build_fox"
    bl_label = "Build fox"
    bl_description = "Replace this scene with the blockout fox (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_fox()
        self.report({"INFO"}, "Fox built. Press Space to play its trot.")
        return {"FINISHED"}


class ELYRA_OT_check(bpy.types.Operator):
    bl_idname = "elyra.check"
    bl_label = "Check"
    bl_description = "List anything that breaks the game's conventions"

    def execute(self, context):
        problems = check()
        _show(context, problems, "All good: ready to export.")
        return {"FINISHED"}


class ELYRA_OT_export(bpy.types.Operator):
    bl_idname = "elyra.export"
    bl_label = "Export .glb"
    bl_description = "Check, then write gates-of-elyra/assets/rig3d/<this file's name>.glb"

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        path, problems = export()
        _show(context, problems, "Exported %s" % path)
        return {"FINISHED"}


class ELYRA_OT_camera(bpy.types.Operator):
    bl_idname = "elyra.preview_camera"
    bl_label = "Preview camera"
    bl_description = "Look through the preview camera (roughly how the game will see it)"

    def execute(self, context):
        if context.scene.camera is None:
            self.report({"WARNING"}, "No camera: build the mannequin or the fox first.")
            return {"CANCELLED"}
        for area in context.screen.areas:
            if area.type == "VIEW_3D":
                area.spaces[0].region_3d.view_perspective = "CAMERA"
        return {"FINISHED"}


def _show(context, problems, ok_text):
    lines = problems or [ok_text]
    for line in lines:
        print(("PROBLEM: " if problems else "") + line)

    def draw(menu, _context):
        for line in lines:
            menu.layout.label(text=line, icon="ERROR" if problems else "CHECKMARK")

    title = "%d to fix" % len(problems) if problems else "Elyra"
    context.window_manager.popup_menu(draw, title=title)


class ELYRA_PT_panel(bpy.types.Panel):
    bl_label = "Elyra rig"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Elyra"

    def draw(self, context):
        col = self.layout.column(align=True)
        col.operator(ELYRA_OT_build.bl_idname, icon="ARMATURE_DATA")
        col.operator(ELYRA_OT_build_fox.bl_idname, icon="ARMATURE_DATA")
        col.operator(ELYRA_OT_camera.bl_idname, icon="CAMERA_DATA")
        col.separator()
        col.operator(ELYRA_OT_check.bl_idname, icon="CHECKMARK")
        col.operator(ELYRA_OT_export.bl_idname, icon="EXPORT")
        rig = next(iter(_armatures()), None)
        if rig and rig.animation_data:
            self.layout.separator()
            self.layout.label(text="Playing pose:")
            self.layout.prop(rig.animation_data, "action", text="")


CLASSES = (ELYRA_OT_build, ELYRA_OT_build_fox, ELYRA_OT_check, ELYRA_OT_export, ELYRA_OT_camera, ELYRA_PT_panel)
# The classes an earlier run of this script registered (kept in Blender, which outlives each run).
_registered = bpy.app.driver_namespace.get("elyra_rig3d_classes", [])


def register():
    """Registers the panel and its buttons; running the script again replaces the earlier ones."""
    global _registered
    for c in reversed(_registered):
        try:
            bpy.utils.unregister_class(c)
        except RuntimeError:
            pass
    for c in CLASSES:
        old = getattr(bpy.types, c.__name__, None)
        if old is not None:
            try:
                bpy.utils.unregister_class(old)
            except RuntimeError:
                pass
        bpy.utils.register_class(c)
    _registered = list(CLASSES)
    bpy.app.driver_namespace["elyra_rig3d_classes"] = _registered


# ------------------------------------------------------------------ from the command line

def _cli(args):
    if not args:
        print(__doc__)
        return 0
    cmd = args[0]
    if cmd == "build":
        build(args[2] if len(args) > 2 else "person")
        if len(args) > 1:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args[1]))
            print("saved", args[1])
        return 0
    if cmd == "check":
        problems = check()
        for p in problems:
            print("PROBLEM:", p)
        print("ok" if not problems else "%d problem(s)" % len(problems))
        return 1 if problems else 0
    if cmd == "export":
        path, problems = export(os.path.abspath(args[1]) if len(args) > 1 else None)
        for p in problems:
            print("PROBLEM:", p)
        if path:
            print("exported", path)
        return 0 if path else 1
    print("unknown command:", cmd)
    return 2


if __name__ == "__main__":
    if bpy.app.background:
        argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
        sys.exit(_cli(argv))
    register()
    print("Elyra rig tools ready: the 'Elyra' tab is in the 3D view's sidebar (press N).")
