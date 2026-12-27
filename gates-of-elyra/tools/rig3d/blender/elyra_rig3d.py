"""
Elyra rig tools for Blender (docs/3d-character-rigs-plan.md, Phase 0).

Run this once per Blender session: open it in the Scripting workspace's text editor and press
Run Script (or Alt+P). An "Elyra" tab appears in the 3D view's sidebar (press N to show the
sidebar) with these buttons:

  Build mannequin  a fresh scene: a blockout person with an armature, colour regions,
                   a "stand" and a "walk" action, a ground plane, a light and a preview camera
  Build fox        the fox (Phase 3), from elyra_fox.py beside this file: "trot", "walk", "run", "idle"
  Build wolf       the wolf, from elyra_wolf.py, with the same poses
  Build cat        the cat, from elyra_cat.py: the same four, in a cat's own way
  Build rabbit     the rabbit, from elyra_rabbit.py: a hop, a run and an idle
  Build bird       the bird, from elyra_bird.py: a hop, a wingbeat and an idle
  Build player     a person, from elyra_player.py: a walk, a run, an idle, sitting, lying and holding
  Check            lists everything that breaks the conventions (below), or says it's fine
  Export .glb      checks, then writes gates-of-elyra/assets/rig3d/<this file's name>.glb
  Preview camera   looks through the preview camera (roughly the game's view)

It also runs without the interface, which is how it's tested:
  blender --background --python elyra_rig3d.py -- build out.blend [person|fox|wolf|cat|rabbit|bird]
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
import numpy as np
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

# Colour regions, with the starter look's colours (data/rig/options.json, "defaults") as their preview.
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


# ------------------------------------------------------------------ the animals (Phase 3)

def _load_beside(name):
    """Imports a file that sits next to this one (elyra_fox.py). Run from Blender's text editor, this script's own
    place is found through the open text."""
    import importlib
    places = [os.path.dirname(os.path.abspath(__file__))] if "__file__" in globals() else []
    places += [os.path.dirname(bpy.path.abspath(t.filepath)) for t in bpy.data.texts if t.filepath]
    for d in places:
        if os.path.exists(os.path.join(d, name + ".py")):
            if d not in sys.path:
                sys.path.insert(0, d)
            return importlib.reload(importlib.import_module(name))
    raise ImportError("Can't find %s.py beside elyra_rig3d.py. Open the script with Text > Open, from the repo's "
                      "tools/rig3d/blender folder." % name)


sculpt = _load_beside("elyra_sculpt")
_load_beside("elyra_quadruped")
fox = _load_beside("elyra_fox").ANIMAL
wolf = _load_beside("elyra_wolf").ANIMAL
cat = _load_beside("elyra_cat").ANIMAL
rabbit = _load_beside("elyra_rabbit").ANIMAL
bird = _load_beside("elyra_bird").ANIMAL
player = _load_beside("elyra_player").ANIMAL


def _animal(a, middle_z, view):
    return {"bones": a.BONES, "non_deform": {"root"}, "sockets": a.SOCKETS, "regions": a.REGIONS,
            "poses": {n: p[:2] for n, p in a.POSES.items()}, "required": ["trot", "run", "idle"], "middle_z": middle_z,
            "view": view, "first": "trot", "animal": a}


# Every kind the tools know. "middle_z" aims the preview camera; "first" is the action it plays when built.
KINDS = {
    "person": {"bones": BONES, "non_deform": NON_DEFORM, "sockets": SOCKETS, "regions": REGIONS,
               "pieces": PIECES, "poses": POSES, "required": ["stand"], "middle_z": 0.45, "view": 1.25,
               "first": "walk"},
    "fox": _animal(fox, 0.25, 1.1),
    "wolf": _animal(wolf, 0.30, 1.35),
    "cat": {**_animal(cat, 0.24, 1.05), "required": ["walk", "trot", "run", "idle"], "first": "walk"},
    "rabbit": {**_animal(rabbit, 0.24, 0.9), "required": ["hop", "run", "idle"], "first": "hop"},
    "bird": {**_animal(bird, 0.22, 1.05), "required": ["hop", "fly", "idle"], "first": "fly"},
    "player": {**_animal(player, 0.42, 1.25), "required": ["walk", "run", "idle", "sit", "lie", "lie_up", "hold"], "first": "walk"},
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


def build_animal(kind):
    """Replaces the scene with an animal: its skin, armature, actions, light and camera."""
    return build(kind)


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

    if "animal" in k:
        _skin_animal(rig, k)
        _make_animal_actions(rig, k)
    else:
        _blockout_body(rig, k)
        _make_actions(rig)
    _make_stage(scene, k)
    rig.animation_data.action = bpy.data.actions[k["first"]]
    scene.frame_start, scene.frame_end = 0, k["poses"][k["first"]][0] - 1
    scene.frame_set(0)
    return rig


def _blockout_body(rig, k):
    """The mannequin's mesh."""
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
    bpy.context.scene.collection.objects.link(body)
    for region in mats:
        mesh.materials.append(_region_material(region, k["regions"]))
    # bm.to_mesh keeps vertex order, so index_of maps each piece's verts onto the mesh.
    for bone, verts in groups.items():
        vg = body.vertex_groups.new(name=bone)
        vg.add([index_of[v] for v in verts], 1.0, "REPLACE")
    body.parent = rig
    mod = body.modifiers.new("rig", "ARMATURE")
    mod.object = rig


def _skin_animal(rig, k):
    """All of an animal, or of a person: their body, and every haircut, pair of ears and piece of clothing as an object of
    its own, for the game to show or not. In Blender only the first of each kind (hair_..., top_...) shows; the eyes in the
    Outliner show the rest."""
    animal, seen = k["animal"], set()
    for what in getattr(animal, "OBJECTS", ["body"]):
        o = _skin(rig, k, what)
        if what != "body":
            o.hide_viewport = o.hide_render = False
            o.hide_set(what.split("_")[0] in seen or what in getattr(animal, "PUT_AWAY", ()))
            seen.add(what.split("_")[0])


def _skin(rig, k, what):
    """One object of an animal's mesh: one continuous skin, its weights from Blender's own automatic weighting ("bone heat": each
    vertex follows the bones nearest to it through the body) or, for an animal that names its parts, from those; then
    the eyes and nose, each carried by one bone."""
    animal = k["animal"]
    regions = list(k["regions"])
    verts, quads = animal.sculpt() if what == "body" else animal.sculpt(what)
    mesh = bpy.data.meshes.new(what)
    mesh.from_pydata(animal.to_blender(verts).tolist(), [], quads.tolist())
    names = animal.regions_of(verts[quads].mean(axis=1))
    extras = animal.extras(what) if hasattr(animal, "extras") else animal.EXTRAS
    if hasattr(animal, "extras"):
        regions = [r for r in regions if r in set(names) | {e[1] for e in extras}]
    for region in regions:
        mesh.materials.append(_region_material(region, k["regions"]))
    mesh.polygons.foreach_set("material_index", [regions.index(n) for n in names])
    mesh.shade_smooth()
    body = bpy.data.objects.new(what, mesh)
    bpy.context.scene.collection.objects.link(body)

    given = animal.weigh(sculpt, verts, quads)
    if given:
        weights, names = given
        body.parent = rig
        body.modifiers.new("rig", "ARMATURE").object = rig
    else:
        weights, names = _automatic_weights(rig, body, animal, verts, quads)
    if hasattr(animal, "soften"):
        weights, names = animal.soften(verts, weights, names)
    body.vertex_groups.clear()
    for i, name in enumerate(names):
        group = body.vertex_groups.new(name=name)
        for v in np.nonzero(weights[:, i])[0]:
            group.add([int(v)], float(weights[v, i]), "REPLACE")

    bm = bmesh.new()
    bm.from_mesh(mesh)
    layer = bm.verts.layers.deform.verify()
    for bone, region, centre, half, *shape in extras:
        group = body.vertex_groups.get(bone) or body.vertex_groups.new(name=bone)
        size = tuple(animal.SCALE * half[i] for i in (1, 0, 2))
        new = _add_piece(bm, *(shape or ["sphere"]), Vector(animal.to_blender(centre)), size)
        for v in new:
            v[layer][group.index] = 1.0
            for f in v.link_faces:
                f.material_index, f.smooth = regions.index(region), True
    bm.to_mesh(mesh)
    bm.free()
    _add_shapes(body, animal, verts)
    return body


def _add_shapes(body, animal, verts):
    """Shape keys: a second place for every vertex, which the game blends toward by any amount (a round belly)."""
    if not hasattr(animal, "shapes"):
        return
    shapes = animal.shapes(verts)
    if shapes:
        body.shape_key_add(name="Basis")
    for name, moved in shapes.items():
        key = body.shape_key_add(name=name)
        for i, co in enumerate(animal.to_blender(moved).tolist()):      # the skin comes first; the eyes and mouth stay put
            key.data[i].co = co
        key.value = 0.0


def _automatic_weights(rig, body, animal, verts, quads):
    """Blender's own weights for the skin (a row per vertex), evened out, and the bones they're for."""
    mesh = body.data
    whole = {bone for bone, *_ in animal.EXTRAS if bone.startswith("eye")} | set(getattr(animal, "SOFT", {}))
    for name in whole:
        rig.data.bones[name].use_deform = False   # the eyes' own bones mustn't pull on the skin (and soft parts take theirs after)
    for o in bpy.data.objects:
        o.select_set(o in (rig, body))
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    for name in whole:
        rig.data.bones[name].use_deform = True
    bpy.context.view_layer.objects.active = body
    rig.select_set(False)
    names = [g.name for g in body.vertex_groups]
    weights = np.zeros((len(verts), len(names)))
    for v in mesh.vertices:
        for g in v.groups:
            weights[v.index, g.group] = g.weight
    if not (weights.sum(axis=1) > 0).all():
        raise RuntimeError("Automatic weights missed part of the skin; the skeleton must sit inside the body.")
    weights = sculpt.even_weights(weights, names, verts[:, 1], quads)
    return weights, names


def _make_animal_actions(rig, k):
    animal = k["animal"]
    rest = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
    for name, (frames, loops, fn) in animal.POSES.items():
        _new_action(rig, name)
        for i in range(frames + (1 if loops else 0)):
            body = fn((i % frames) / frames)
            if body.short > 0.003:
                print("note: %s frame %d: a leg falls %.0f mm short of its paw" % (name, i, body.short * 1000))
            turns, move = animal.keys(body)
            for pb in rig.pose.bones:
                b = rest[pb.name]
                m = b.transposed() @ Matrix(turns[pb.name].tolist()) @ b if pb.name in turns else Matrix.Identity(3)
                pb.rotation_euler = m.to_euler("XYZ", pb.rotation_euler) if i else m.to_euler("XYZ")
                pb.keyframe_insert("rotation_euler", frame=i)
                if pb.name == "hips":
                    pb.location = b.transposed() @ Vector(move)
                    pb.keyframe_insert("location", frame=i)
                if pb.name in animal.SCALED:
                    pb.scale = Vector(body.scale.get(pb.name, (1, 1, 1)))
                    pb.keyframe_insert("scale", frame=i)
        if loops:
            _flow(rig.animation_data.action)


def _flow(action):
    """Makes a loop flow through its keys. Blender's own handles ease to a stop at every key where a bone turns round, so
    played between the keys a leg darts, waits and darts again. The poses AT the keys, which the sheets are baked from,
    stay the same."""
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                for curve in bag.fcurves:
                    curve.modifiers.new("CYCLES")          # so the last key flows into the first
                    for key in curve.keyframe_points:
                        key.handle_left_type = key.handle_right_type = "AUTO"
                    curve.update()


def _key_pose(rig, frame, pose):
    """Sets and keys every bone: pose maps a bone to (rx, ry, rz) in degrees, or 'loc' to the hips' offset. Bones not named go back to rest, so every frame is complete."""
    for pb in rig.pose.bones:
        rot = pose.get(pb.name, (0.0, 0.0, 0.0))
        pb.rotation_euler = Euler([math.radians(a) for a in rot], "XYZ")
        pb.keyframe_insert("rotation_euler", frame=frame)
        if pb.name == "hips":
            pb.location = Vector(pose.get("loc", (0.0, 0.0, 0.0)))
            pb.keyframe_insert("location", frame=frame)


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
        o.hide_set(False)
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
    bl_description = "Replace this scene with the fox (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_animal("fox")
        self.report({"INFO"}, "Fox built. Press Space to play its trot.")
        return {"FINISHED"}


class ELYRA_OT_build_wolf(bpy.types.Operator):
    bl_idname = "elyra.build_wolf"
    bl_label = "Build wolf"
    bl_description = "Replace this scene with the wolf (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_animal("wolf")
        self.report({"INFO"}, "Wolf built. Press Space to play its trot.")
        return {"FINISHED"}


class ELYRA_OT_build_cat(bpy.types.Operator):
    bl_idname = "elyra.build_cat"
    bl_label = "Build cat"
    bl_description = "Replace this scene with the cat (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_animal("cat")
        self.report({"INFO"}, "Cat built. Press Space to play its walk.")
        return {"FINISHED"}


class ELYRA_OT_build_rabbit(bpy.types.Operator):
    bl_idname = "elyra.build_rabbit"
    bl_label = "Build rabbit"
    bl_description = "Replace this scene with the rabbit (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_animal("rabbit")
        self.report({"INFO"}, "Rabbit built. Press Space to play its hop.")
        return {"FINISHED"}


class ELYRA_OT_build_bird(bpy.types.Operator):
    bl_idname = "elyra.build_bird"
    bl_label = "Build bird"
    bl_description = "Replace this scene with the bird (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_animal("bird")
        self.report({"INFO"}, "Bird built. Press Space to watch it fly.")
        return {"FINISHED"}


class ELYRA_OT_build_player(bpy.types.Operator):
    bl_idname = "elyra.build_player"
    bl_label = "Build player"
    bl_description = "Replace this scene with the player (everything in it is removed)"
    bl_options = {"REGISTER", "UNDO"}

    def invoke(self, context, event):
        return context.window_manager.invoke_confirm(self, event)

    def execute(self, context):
        if context.object and context.object.mode != "OBJECT":
            bpy.ops.object.mode_set(mode="OBJECT")
        build_animal("player")
        self.report({"INFO"}, "Player built. Press Space to watch them walk.")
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
            self.report({"WARNING"}, "No camera: build the mannequin or an animal first.")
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
        col.operator(ELYRA_OT_build_wolf.bl_idname, icon="ARMATURE_DATA")
        col.operator(ELYRA_OT_build_cat.bl_idname, icon="ARMATURE_DATA")
        col.operator(ELYRA_OT_build_rabbit.bl_idname, icon="ARMATURE_DATA")
        col.operator(ELYRA_OT_build_bird.bl_idname, icon="ARMATURE_DATA")
        col.operator(ELYRA_OT_build_player.bl_idname, icon="ARMATURE_DATA")
        col.operator(ELYRA_OT_camera.bl_idname, icon="CAMERA_DATA")
        col.separator()
        col.operator(ELYRA_OT_check.bl_idname, icon="CHECKMARK")
        col.operator(ELYRA_OT_export.bl_idname, icon="EXPORT")
        rig = next(iter(_armatures()), None)
        if rig and rig.animation_data:
            self.layout.separator()
            self.layout.label(text="Playing pose:")
            self.layout.prop(rig.animation_data, "action", text="")


CLASSES = (ELYRA_OT_build, ELYRA_OT_build_fox, ELYRA_OT_build_wolf, ELYRA_OT_build_cat, ELYRA_OT_build_rabbit, ELYRA_OT_build_bird, ELYRA_OT_build_player,
           ELYRA_OT_check, ELYRA_OT_export, ELYRA_OT_camera, ELYRA_PT_panel)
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
