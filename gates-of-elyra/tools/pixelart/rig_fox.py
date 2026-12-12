"""The fox: an artist's model (tools/pixelart/models/fox.glb; see models/CREDITS.md), with
its own walk and its own looking-about for the idle. Sit, sniff, stretch and lie are ours:
bone rotations laid over a quiet moment of its standing animation."""

import os

from model_rig import ModelAnimal

_HERE = os.path.dirname(os.path.abspath(__file__))


class Fox(ModelAnimal):
    def columns(self):
        m = self.model
        walk, look = m.duration("Walk"), m.duration("Survey")
        return [("move", [{"anim": "Walk", "t": walk * i / 8} for i in range(8)]),
                ("idle", [{"anim": "Survey", "t": (_LEVEL + look * i / 16) % look, "blink": i == 11} for i in range(16)]),
                ("sit", sit_frames()), ("sniff", sniff_frames()), ("stretch", stretch_frames()), ("lie", lie_frames())]


ANIMAL = Fox(os.path.join(_HERE, "models", "fox.glb"), {
    "scale": 0.168, "wide": 1.3, "grow": {"b_Head_05": 1.22}, "shift": 1.5,
    "axes": (("z", 1), ("y", 1), ("x", -1)),
    "head": "b_Head_05", "eye": (15.0, 7.5, 6.6), "eye_r": 3.0,
})

_LEVEL = 2.28          # a moment of its looking-about when it stands square, head straight ahead
STAND = {"anim": "Survey", "t": _LEVEL}

# Short names for the bones a pose swings (a leg name means both legs).
_B = {"hip": ["b_Hip_01"], "spine1": ["b_Spine01_02"], "spine2": ["b_Spine02_03"], "neck": ["b_Neck_04"], "head": ["b_Head_05"],
      "arm": ["b_RightUpperArm_06", "b_LeftUpperArm_09"], "forearm": ["b_RightForeArm_07", "b_LeftForeArm_010"],
      "hand": ["b_RightHand_08", "b_LeftHand_011"],
      "thigh": ["b_RightLeg01_019", "b_LeftLeg01_015"], "shank": ["b_RightLeg02_020", "b_LeftLeg02_016"],
      "foot": ["b_RightFoot01_021", "b_LeftFoot01_017"], "toes": ["b_RightFoot02_022", "b_LeftFoot02_018"],
      "tail1": ["b_Tail01_012"], "tail2": ["b_Tail02_013"], "tail3": ["b_Tail03_014"]}


def _pose(blink=False, yaw=None, **turn):
    """The standing fox with bones swung in the side-on plane (see ModelAnimal._turn):
    degrees from where each points when it stands, nose-up positive."""
    t = {}
    for k, v in turn.items():
        for b in _B[k]:
            t[b] = v
    return {"anim": "Survey", "t": _LEVEL, "turn": t, "blink": blink, "yaw": dict(yaw or {})}


def _mix(a, b, k):
    keys = set(a["turn"]) | set(b["turn"])
    return dict(a, turn={n: a["turn"].get(n, 0.0) * (1 - k) + b["turn"].get(n, 0.0) * k for n in keys})


SIT = dict(hip=38, spine1=42, spine2=46, neck=4, head=-26, arm=4, forearm=-8, hand=0,
           thigh=97, shank=0, foot=62, toes=0, tail1=-47, tail2=-40, tail3=-40)
SNIFF = dict(hip=-4, spine2=-14, neck=-50, head=-48, arm=-22, forearm=24, hand=0, thigh=0, tail1=-14)
BOW = dict(hip=-30, spine2=-24, neck=0, head=6, arm=55, forearm=66, hand=66, thigh=-4, shank=0, foot=0, toes=0,
           tail1=-55, tail2=-70, tail3=-80)
LIE = dict(hip=0, neck=6, head=-10, arm=-22, forearm=68, hand=68, thigh=97, shank=0, foot=66, toes=0,
           tail1=-40, tail2=-40, tail3=-40)


# Sitting and lying, the brush comes round beside the body instead of trailing out behind.
_WRAP = {"b_Tail01_012": 75, "b_Tail02_013": 135, "b_Tail03_014": 172}


def sit_frames():
    return [_pose(yaw=_WRAP, **SIT), _pose(yaw=_WRAP, **dict(SIT, tail3=-30)), _pose(yaw=_WRAP, **dict(SIT, head=-18)),
            _pose(blink=True, yaw=_WRAP, **SIT)]


def sniff_frames():
    return [_pose(**SNIFF), _pose(**dict(SNIFF, head=-42)), _pose(**SNIFF), _pose(**dict(SNIFF, neck=-44))]


def stretch_frames():
    stand, bow = _pose(), _pose(**BOW)
    return [_mix(stand, bow, 0.55), bow, _pose(**dict(BOW, tail2=-80, tail3=-95)), _mix(stand, bow, 0.5)]


def lie_frames():
    return [_pose(yaw=_WRAP, **LIE), _pose(yaw=_WRAP, **LIE), _pose(yaw=_WRAP, **dict(LIE, tail3=-30)),
            _pose(blink=True, yaw=_WRAP, **LIE)]
