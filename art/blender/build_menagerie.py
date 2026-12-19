"""Build all 10 Bosses (30 strips + 10 .blend files) and 7 Regular Enemies (7 strips + 7 .blend files)
in Blender 5.3.1 using EL4CTEO/blender-skills (toon_setup + Line Art + bind_mesh + rig_check).

Exact target dimensions verified against existing Godot assets:
  Original 5 Bosses:
    - boss_abom_{walk,cast,death}.png        864x144 (6x144)
    - boss_frost_wyrm_walk.png               672x112 (6x112); cast/death 864x144 (6x144)
    - boss_lich_lord_walk.png                672x112 (6x112); cast/death 864x144 (6x144)
    - goblin_bounty_walk.png                 672x112 (6x112); cast/death 864x144 (6x144)
    - infernal_{walk,roar}.png               672x112 (6x112); death 864x144 (6x144)
  New 5 Bosses (40-Wave Campaign + Special Bosses, all 864x144, 6x144):
    - boss_dreadlord_{walk,cast,death}.png   864x144 (6x144)  [W15 Dreadlord]
    - boss_pit_lord_{walk,cast,death}.png    864x144 (6x144)  [W25 Pit Lord]
    - boss_magma_titan_{walk,cast,death}.png 864x144 (6x144)  [W30 Magma Titan]
    - boss_void_reaper_{walk,cast,death}.png 864x144 (6x144)  [W35 Void Reaper]
    - boss_xp_sage_{walk,cast,death}.png     864x144 (6x144)  [Special Arcane XP Sage]
  Regular Enemies (all 672x112, 6x112):
    - grunt_walk.png, ghoul_walk.png, troll_walk.png, knight_walk.png,
      shade_walk.png, gargoyle_walk.png, abomination_walk.png
"""

import math
import os
import sys
import time

import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "sprites", "enemies")
SCENE_DIR = os.path.join(SCRIPT_DIR, "scenes")
sys.path.insert(0, SCRIPT_DIR)

from blender_kit import (  # noqa: E402
    apply_storybook_npr,
    create_armature,
    hex_srgb,
    join_meshes,
    make_emissive_mat,
    make_gem_glow_mat,
    make_painted_mat,
    mk_blade,
    mk_cape,
    mk_capsule,
    mk_chibi_eyes,
    mk_crystal,
    mk_lathe,
    mk_rounded_box,
    mk_sphere,
    mk_torus,
    mk_tube,
    mk_wing_mesh,
    pack_strip_from_renders,
    render_frame_u8,
    reset_scene,
    save_blend,
    save_rgba_u8,
    setup_game_camera,
    setup_storybook_lights,
    skin_meshes_smooth,
    write_action_poses,
)


def _mats():
    return {
        "gold": make_painted_mat("E_Gold", hex_srgb("#F5BE32"), hex_srgb("#985610"), hex_srgb("#FFF29A"), ao_strength=0.34),
        "steel": make_painted_mat("E_Steel", hex_srgb("#A4B8CE"), hex_srgb("#4A5C72"), hex_srgb("#E4F2FF"), ao_strength=0.34),
        "steel_blue": make_painted_mat("E_SteelBlue", hex_srgb("#6C7AA0"), hex_srgb("#2A324C"), hex_srgb("#A8B8E0"), ao_strength=0.38),
        "dark_iron": make_painted_mat("E_DarkIron", hex_srgb("#3C3848"), hex_srgb("#181522"), hex_srgb("#68627C"), ao_strength=0.40),
        "obsidian": make_painted_mat("E_Obsidian", hex_srgb("#3A3446"), hex_srgb("#181422"), hex_srgb("#625A74"), ao_strength=0.42),
        "stone_grey": make_painted_mat("E_StoneGrey", hex_srgb("#7C7E98"), hex_srgb("#3E3E54"), hex_srgb("#B0B4CE"), ao_strength=0.38),
        "stone_belly": make_painted_mat("E_StoneBelly", hex_srgb("#A2A6C0"), hex_srgb("#585C76"), hex_srgb("#D2D6EE"), ao_strength=0.30),
        "bone": make_painted_mat("E_Bone", hex_srgb("#EDE4C8"), hex_srgb("#968868"), hex_srgb("#FFFBF0"), ao_strength=0.34),
        "wood": make_painted_mat("E_Wood", hex_srgb("#7A4A24"), hex_srgb("#3C200E"), hex_srgb("#AE723E"), ao_strength=0.38),
        "leather": make_painted_mat("E_Leather", hex_srgb("#8C5026"), hex_srgb("#4A240E"), hex_srgb("#C27C46"), ao_strength=0.38),
        "sack": make_painted_mat("E_Sack", hex_srgb("#B87E46"), hex_srgb("#683E1A"), hex_srgb("#E6B072"), ao_strength=0.36),
        "orc_green": make_painted_mat("E_OrcGreen", hex_srgb("#68BE32"), hex_srgb("#326C12"), hex_srgb("#9EE858"), ao_strength=0.35),
        "goblin_green": make_painted_mat("E_GobGreen", hex_srgb("#58CE3C"), hex_srgb("#287416"), hex_srgb("#94F26E"), ao_strength=0.34),
        "abom_green": make_painted_mat("E_AbomGreen", hex_srgb("#82AC5C"), hex_srgb("#44642C"), hex_srgb("#B4DC84"), ao_strength=0.38),
        "ghoul_green": make_painted_mat("E_GhoulGreen", hex_srgb("#7A9E74"), hex_srgb("#3A5238"), hex_srgb("#AACCA0"), ao_strength=0.40),
        "troll_cyan": make_painted_mat("E_TrollCyan", hex_srgb("#2EB8C4"), hex_srgb("#12606C"), hex_srgb("#6AEAF2"), ao_strength=0.35),
        "wyrm_blue": make_painted_mat("E_WyrmBlue", hex_srgb("#2C86EA"), hex_srgb("#12428C"), hex_srgb("#68BEFF"), ao_strength=0.35),
        "wyrm_belly": make_painted_mat("E_WyrmBelly", hex_srgb("#9EEBFF"), hex_srgb("#489CC8"), hex_srgb("#DCFAFF"), ao_strength=0.25),
        "lich_navy": make_painted_mat("E_LichNavy", hex_srgb("#364B7A"), hex_srgb("#162244"), hex_srgb("#6682BC"), ao_strength=0.38),
        "lich_ice": make_painted_mat("E_LichIce", hex_srgb("#B8D2EC"), hex_srgb("#5E789C"), hex_srgb("#E8F6FF"), ao_strength=0.30),
        "crimson": make_painted_mat("E_Crimson", hex_srgb("#D62C2E"), hex_srgb("#721016"), hex_srgb("#FA6258"), ao_strength=0.38),
        "purple": make_painted_mat("E_Purple", hex_srgb("#6C36B2"), hex_srgb("#30145C"), hex_srgb("#A46CE6"), ao_strength=0.38),
        "garg_wing": make_painted_mat("E_GargWing", hex_srgb("#6C5898"), hex_srgb("#342656"), hex_srgb("#9E88CC"), ao_strength=0.34),
        "hood_shadow": make_emissive_mat("E_HoodShadow", hex_srgb("#141828"), 1.0),
        "mouth_dark": make_emissive_mat("E_MouthDark", hex_srgb("#241218"), 1.0),
        "white_eye": make_emissive_mat("E_WhiteEye", hex_srgb("#FFFDF8"), 1.0),
        "pupil": make_emissive_mat("E_Pupil", hex_srgb("#181018"), 1.0),
        "shine": make_emissive_mat("E_Shine", hex_srgb("#FFFFFF"), 1.25),
        "tooth": make_emissive_mat("E_Tooth", hex_srgb("#FFFBF0"), 1.05),
        "glow_yellow": make_gem_glow_mat("E_GlowYellow", hex_srgb("#FFFF80"), hex_srgb("#E6B810"), 1.15),
        "glow_orange": make_gem_glow_mat("E_GlowOrange", hex_srgb("#FFE266"), hex_srgb("#E86814"), 1.15),
        "glow_fel": make_gem_glow_mat("E_GlowFel", hex_srgb("#C6FF64"), hex_srgb("#18E03C"), 1.22),
        "glow_ice": make_gem_glow_mat("E_GlowIce", hex_srgb("#D8FFFF"), hex_srgb("#22C4FF"), 1.22),
        "glow_ruby": make_gem_glow_mat("E_GlowRuby", hex_srgb("#FFD878"), hex_srgb("#E82228"), 1.18),
        "glow_ghost": make_gem_glow_mat("E_GlowGhost", hex_srgb("#C8FFFF"), hex_srgb("#2CE0F0"), 1.20),
        "glow_gold": make_gem_glow_mat("E_GlowGold", hex_srgb("#FFF6A4"), hex_srgb("#F0AC18"), 1.20),
        # New 5 Bosses palette
        "dread_skin": make_painted_mat("E_DreadSkin", hex_srgb("#988CBE"), hex_srgb("#4A406E"), hex_srgb("#CEC6EE"), ao_strength=0.34),
        "dread_armor": make_painted_mat("E_DreadArmor", hex_srgb("#302846"), hex_srgb("#141024"), hex_srgb("#5E5282"), ao_strength=0.40),
        "dread_cloak": make_painted_mat("E_DreadCloak", hex_srgb("#C21E3A"), hex_srgb("#5A0A1A"), hex_srgb("#F4546C"), ao_strength=0.36),
        "dread_wing": make_painted_mat("E_DreadWing", hex_srgb("#78264E"), hex_srgb("#380E24"), hex_srgb("#B44A7A"), ao_strength=0.34),
        "pit_skin": make_painted_mat("E_PitSkin", hex_srgb("#98422C"), hex_srgb("#4A1B10"), hex_srgb("#CE6C4E"), ao_strength=0.38),
        "pit_armor": make_painted_mat("E_PitArmor", hex_srgb("#363240"), hex_srgb("#16141E"), hex_srgb("#686278"), ao_strength=0.42),
        "pit_bronze": make_painted_mat("E_PitBronze", hex_srgb("#CC802E"), hex_srgb("#66380E"), hex_srgb("#F8BC66"), ao_strength=0.34),
        "magma_rock": make_painted_mat("E_MagmaRock", hex_srgb("#302834"), hex_srgb("#14101A"), hex_srgb("#5C5064"), ao_strength=0.42),
        "glow_magma": make_gem_glow_mat("E_GlowMagma", hex_srgb("#FFDA44"), hex_srgb("#FF2E00"), 1.32),
        "glow_amber": make_gem_glow_mat("E_GlowAmber", hex_srgb("#FFE258"), hex_srgb("#F05E08"), 1.25),
        "void_armor": make_painted_mat("E_VoidArmor", hex_srgb("#2C245C"), hex_srgb("#120E30"), hex_srgb("#5C4EAA"), ao_strength=0.38),
        "void_trim": make_painted_mat("E_VoidTrim", hex_srgb("#C8C2F6"), hex_srgb("#665E9E"), hex_srgb("#F6F4FF"), ao_strength=0.30),
        "glow_void": make_gem_glow_mat("E_GlowVoid", hex_srgb("#F2A8FF"), hex_srgb("#8C1EFF"), 1.30),
        "glow_star": make_gem_glow_mat("E_GlowStar", hex_srgb("#D8F2FF"), hex_srgb("#4A74FF"), 1.26),
        "sage_robe": make_painted_mat("E_SageRobe", hex_srgb("#2C5EC4"), hex_srgb("#142C6A"), hex_srgb("#649AF2"), ao_strength=0.35),
        "sage_white": make_painted_mat("E_SageWhite", hex_srgb("#F4F0E6"), hex_srgb("#9AA2BA"), hex_srgb("#FFFFFF"), ao_strength=0.28),
        "glow_arcane": make_gem_glow_mat("E_GlowArcane", hex_srgb("#FFFDE2"), hex_srgb("#34D8FF"), 1.25),
    }


def _biped_bones(scale=1.0, extra=None):
    s = scale
    bones = [
        ("root", (0, 0, 0.0), (0, 0, 0.20 * s), None, False),
        ("pelvis", (0, 0, 0.42 * s), (0, 0, 0.64 * s), "root", False),
        ("spine", (0, 0, 0.64 * s), (0, 0, 0.94 * s), "pelvis", True),
        ("chest", (0, 0, 0.94 * s), (0, 0, 1.18 * s), "spine", True),
        ("head", (0, 0, 1.18 * s), (0, 0, 1.72 * s), "chest", True),
        ("arm_l", (-0.38 * s, 0, 1.04 * s), (-0.64 * s, -0.06 * s, 0.72 * s), "chest", False),
        ("arm_r", (0.38 * s, 0, 1.04 * s), (0.64 * s, -0.06 * s, 0.72 * s), "chest", False),
        ("leg_l", (-0.20 * s, 0, 0.44 * s), (-0.22 * s, 0, 0.08 * s), "pelvis", False),
        ("leg_r", (0.20 * s, 0, 0.44 * s), (0.22 * s, 0, 0.08 * s), "pelvis", False),
    ]
    if extra:
        bones.extend(extra)
    return bones


def _wing_bones(scale=1.0, extra=None):
    s = scale
    bones = [
        ("root", (0, 0, 0.0), (0, 0, 0.20 * s), None, False),
        ("pelvis", (0, 0, 0.50 * s), (0, 0, 0.78 * s), "root", False),
        ("chest", (0, 0, 0.78 * s), (0, 0, 1.15 * s), "pelvis", True),
        ("head", (0, -0.10 * s, 1.15 * s), (0, -0.22 * s, 1.68 * s), "chest", True),
        ("wing_l", (-0.32 * s, 0.14 * s, 1.02 * s), (-1.15 * s, 0.22 * s, 1.38 * s), "chest", False),
        ("wing_r", (0.32 * s, 0.14 * s, 1.02 * s), (1.15 * s, 0.22 * s, 1.38 * s), "chest", False),
        ("tail", (0, 0.30 * s, 0.62 * s), (0, 1.05 * s, 0.38 * s), "pelvis", False),
        ("leg_l", (-0.18 * s, -0.06 * s, 0.50 * s), (-0.20 * s, -0.10 * s, 0.16 * s), "pelvis", False),
        ("leg_r", (0.18 * s, -0.06 * s, 0.50 * s), (0.20 * s, -0.10 * s, 0.16 * s), "pelvis", False),
    ]
    if extra:
        bones.extend(extra)
    return bones


def _std_walk_poses(amp=1.0, bob=0.05, lean=4.0, has_cape=False, has_extra_bone=None):
    """Smooth 6-frame cyclic walk poses (upright chibi readability, crisp leg & arm arcs)."""
    poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        sw = math.sin(ph)
        cw = math.cos(ph)
        up = abs(math.sin(ph)) * bob
        p = {
            "pelvis": {"loc": (cw * 0.022 * amp, 0, up), "rot": (lean, cw * 4.5 * amp, sw * 8.0 * amp)},
            "chest": {"rot": (2.0 + cw * 2.0, -cw * 3.0 * amp, -sw * 6.0 * amp)},
            "head": {"rot": (-2.0, cw * 2.0 * amp, sw * 4.0 * amp)},
            "leg_l": {"rot": (sw * 28.0 * amp + cw * 4.0, 0, 0)},
            "leg_r": {"rot": (-sw * 28.0 * amp - cw * 4.0, 0, 0)},
            "arm_l": {"rot": (-sw * 22.0 * amp + cw * 3.0, 0, -6.0 * amp)},
            "arm_r": {"rot": (sw * 22.0 * amp - cw * 3.0, 0, 6.0 * amp)},
        }
        if has_cape:
            p["cape"] = {"rot": (10.0 + cw * 8.0, 0, -sw * 8.0)}
        if has_extra_bone:
            p[has_extra_bone] = {"rot": (cw * 8.0, 0, sw * 10.0)}
        poses.append((i + 1, p))
    return poses


def _std_cast_poses(vfx_bone=None, raise_arms=True):
    """6-frame dramatic boss cast / roar sequence."""
    poses = [
        (1, {"pelvis": {"loc": (0, 0, -0.02), "rot": (4, 0, 0)}, "chest": {"rot": (4, 0, 0)}, "arm_l": {"rot": (-18, 0, -10)}, "arm_r": {"rot": (-18, 0, 10)}}),
        (2, {"pelvis": {"loc": (0, 0, 0.04), "rot": (-4, 0, 0)}, "chest": {"rot": (-6, 0, 0)}, "head": {"rot": (-4, 0, 0)}, "arm_l": {"rot": (-48 if raise_arms else -24, 14, -18)}, "arm_r": {"rot": (-48 if raise_arms else -24, -14, 18)}}),
        (3, {"pelvis": {"loc": (0, 0, 0.12), "rot": (-6, 0, 0)}, "chest": {"rot": (-8, 0, 0)}, "head": {"rot": (-8, 0, 0)}, "arm_l": {"rot": (-72 if raise_arms else -36, 18, -22)}, "arm_r": {"rot": (-72 if raise_arms else -36, -18, 22)}}),
        (4, {"pelvis": {"loc": (0, 0, 0.06), "rot": (4, 0, 0)}, "chest": {"rot": (4, 0, 0)}, "head": {"rot": (-2, 0, 0)}, "arm_l": {"rot": (-50, -14, 20)}, "arm_r": {"rot": (-50, 14, -20)}}),
        (5, {"pelvis": {"loc": (0, 0, 0.02), "rot": (2, 0, 0)}, "chest": {"rot": (2, 0, 0)}, "arm_l": {"rot": (-32, -8, 12)}, "arm_r": {"rot": (-32, 8, -12)}}),
        (6, {"pelvis": {"loc": (0, 0, 0.00), "rot": (0, 0, 0)}, "arm_l": {"rot": (-10, 0, 0)}, "arm_r": {"rot": (-10, 0, 0)}}),
    ]
    if vfx_bone:
        scales = [0.05, 0.55, 1.05, 1.25, 0.90, 0.30]
        for idx, (_, p) in enumerate(poses):
            s = scales[idx]
            p[vfx_bone] = {"scale": (s, s, s), "rot": (0, idx * 24, 0)}
    return poses


def _std_death_poses():
    """6-frame dramatic collapse / defeat sequence."""
    return [
        (1, {"pelvis": {"loc": (0, 0, 0.04), "rot": (-10, 0, 6)}, "chest": {"rot": (-8, 0, 8)}, "head": {"rot": (-12, 0, -10)}, "arm_l": {"rot": (-32, 0, -24)}, "arm_r": {"rot": (-36, 0, 24)}}),
        (2, {"pelvis": {"loc": (0, 0.08, -0.06), "rot": (-26, 0, 12)}, "chest": {"rot": (-16, 0, 10)}, "head": {"rot": (-18, 0, -14)}, "arm_l": {"rot": (-52, 0, -34)}, "arm_r": {"rot": (-48, 0, 34)}, "leg_l": {"rot": (22, 0, 0)}}),
        (3, {"pelvis": {"loc": (0, 0.18, -0.18), "rot": (-48, 0, 14)}, "chest": {"rot": (-18, 0, 10)}, "arm_l": {"rot": (-62, 0, -40)}, "arm_r": {"rot": (-60, 0, 40)}, "leg_l": {"rot": (38, 0, 0)}, "leg_r": {"rot": (28, 0, 0)}}),
        (4, {"pelvis": {"loc": (0, 0.28, -0.32), "rot": (-72, 0, 12)}, "chest": {"rot": (-12, 0, 6)}, "arm_l": {"rot": (-56, 0, -46)}, "arm_r": {"rot": (-56, 0, 46)}, "leg_l": {"rot": (48, 0, 0)}, "leg_r": {"rot": (42, 0, 0)}}),
        (5, {"pelvis": {"loc": (0, 0.34, -0.38), "rot": (-84, 0, 8)}, "arm_l": {"rot": (-42, 0, -52)}, "arm_r": {"rot": (-42, 0, 52)}, "leg_l": {"rot": (52, 0, 0)}, "leg_r": {"rot": (48, 0, 0)}}),
        (6, {"pelvis": {"loc": (0, 0.36, -0.40), "rot": (-88, 0, 6), "scale": (0.94, 0.94, 0.94)}, "arm_l": {"rot": (-36, 0, -56)}, "arm_r": {"rot": (-36, 0, 56)}, "leg_l": {"rot": (54, 0, 0)}, "leg_r": {"rot": (50, 0, 0)}}),
    ]


def _set_vis(objs, visible):
    for o in objs:
        o.hide_render = not visible
        o.hide_viewport = not visible


def _render_action_strip(arm, action, cell_w, cell_h, out_path, res_px=300, vfx_objs=None, vfx_frames=None, outline_px=2.2, pad_px=4):
    arm.animation_data.action = action
    if action.slots:
        arm.animation_data.action_slot = action.slots[0]
    raw_frames = []
    for f in range(1, 7):
        bpy.context.scene.frame_set(f)
        if vfx_objs:
            show = (vfx_frames is not None and f in vfx_frames)
            _set_vis(vfx_objs, show)
        raw_frames.append(render_frame_u8(res_px=res_px))
    strip = pack_strip_from_renders(raw_frames, cell_w=cell_w, cell_h=cell_h, pad_px=pad_px, outline_px=outline_px, fill_ratio=0.92)
    save_rgba_u8(strip, out_path)


# ===========================================================================
# BOSS 1: BOSS ABOMINATION (瘟疫憎恶)
# ===========================================================================

def build_boss_abom():
    t0 = time.time()
    reset_scene(samples=32, res_x=320, res_y=320)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.95, pitch_deg=15.0, yaw_deg=-22.0, target=(0.0, 0.0, 0.98))
    M = _mats()

    arm = create_armature("BossAbomRig", _biped_bones(scale=1.05, extra=[
        ("vfx_cast", (0.0, -0.3, 1.45), (0.0, -0.3, 1.85), "chest", False),
    ]))

    deform = []
    # Heavy stumpy legs
    for side in (-1, 1):
        deform.append(mk_capsule(f"BA_Leg_{side}", radius=0.17, height=0.22, segs=18, mat=M["dark_iron"], loc=(side * 0.28, 0.0, 0.28)))
        deform.append(mk_lathe(f"BA_Boot_{side}", [(0.0, 0.0), (0.20, 0.0), (0.18, 0.14), (0.0, 0.14)], segs=16, mat=M["dark_iron"], loc=(side * 0.28, -0.05, 0.0), oval_xy=(1.0, 1.25)))
    # Wide rotund hulking stitched belly & chest
    deform.append(mk_lathe(
        "BA_Body",
        [(0.0, 0.34), (0.56, 0.42), (0.64, 0.68), (0.60, 1.00), (0.48, 1.22), (0.0, 1.26)],
        segs=26, mat=M["abom_green"], loc=(0.0, 0.0, 0.0), oval_xy=(1.12, 0.92), subsurf=1,
    ))
    deform.append(mk_torus("BA_Belt", major_r=0.58, minor_r=0.085, mat=M["leather"], loc=(0.0, 0.0, 0.56), scale=(1.10, 0.92, 1.0)))
    # Massive hulking arms
    for side in (-1, 1):
        deform.append(mk_tube(
            f"BA_Arm_{side}",
            [(side * 0.52, 0.0, 1.06, 0.21), (side * 0.72, -0.08, 0.84, 0.18), (side * 0.76, -0.18, 0.64, 0.17)],
            segs=16, mat=M["abom_green"],
        ))
    body_mesh = join_meshes(deform, "BA_BodyMesh")

    # Head with golden crown, glowing green pustule, fierce yellow eyes & jagged fangs
    hc = (0.04, -0.06, 1.48)
    hr = 0.42
    head_parts = [
        mk_sphere("BA_Head", radius=hr, segs=26, rings=18, mat=M["abom_green"], loc=hc, scale=(1.08, 0.96, 0.96)),
        mk_sphere("BA_Mouth", radius=0.18, segs=16, rings=10, mat=M["mouth_dark"], loc=(hc[0], hc[1] - hr * 0.80, hc[2] - 0.18), scale=(1.30, 0.45, 0.58)),
        mk_sphere("BA_Pustule", radius=0.10, segs=14, rings=10, mat=M["glow_fel"], loc=(hc[0] + 0.24, hc[1] - 0.22, hc[2] + 0.22)),
    ]
    for sx in (-0.15, 0.15):
        head_parts.append(mk_tube(f"BA_Fang_{sx}", [(hc[0] + sx, hc[1] - hr * 0.88, hc[2] - 0.23, 0.036), (hc[0] + sx, hc[1] - hr * 0.94, hc[2] - 0.12, 0.01)], segs=8, mat=M["tooth"]))
    # Golden jagged mini-crown on top
    head_parts.append(mk_torus("BA_CrownBase", major_r=0.22, minor_r=0.045, mat=M["gold"], loc=(hc[0], hc[1], hc[2] + 0.38)))
    for i in range(5):
        a = math.tau * i / 5.0
        head_parts.append(mk_tube(f"BA_CrownSp_{i}", [(hc[0] + math.cos(a) * 0.21, hc[1] + math.sin(a) * 0.21, hc[2] + 0.40, 0.055), (hc[0] + math.cos(a) * 0.23, hc[1] + math.sin(a) * 0.23, hc[2] + 0.62, 0.012)], segs=8, mat=M["gold"]))
    # Stitch scar lines on forehead
    head_parts.append(mk_tube("BA_Scar", [(hc[0] - 0.18, hc[1] - hr * 0.90, hc[2] + 0.24, 0.020), (hc[0] + 0.14, hc[1] - hr * 0.92, hc[2] + 0.14, 0.020)], segs=8, mat=M["dark_iron"]))
    head_parts.extend(mk_chibi_eyes(
        "BA", hc, hr, eye_sep=0.155, eye_z_off=0.00, eye_scale=1.08,
        iris_mat=M["glow_yellow"], white_mat=M["glow_yellow"], pupil_mat=M["pupil"],
        shine_mat=M["shine"], brow_mat=M["dark_iron"], brow_angle=0.38,
    ))

    # Back glowing plague vat canister + chest scar + belt fel orb
    chest_parts = [
        mk_sphere("BA_BeltOrb", radius=0.12, segs=16, rings=12, mat=M["glow_fel"], loc=(0.0, -0.58, 0.56)),
        mk_torus("BA_BeltOrbRim", major_r=0.12, minor_r=0.032, mat=M["gold"], loc=(0.0, -0.55, 0.56), rot=(math.radians(90), 0, 0)),
        # Plague tank strapped to back-left!
        mk_lathe("BA_VatGlass", [(0.0, 0.0), (0.26, 0.0), (0.28, 0.64), (0.0, 0.64)], segs=20, mat=M["glow_fel"], loc=(-0.54, 0.22, 1.05), rot=(0.15, -0.22, 0)),
        mk_lathe("BA_VatCap", [(0.0, 0.0), (0.30, 0.0), (0.30, 0.12), (0.0, 0.12)], segs=20, mat=M["leather"], loc=(-0.62, 0.24, 1.66), rot=(0.15, -0.22, 0)),
        mk_torus("BA_VatRim", major_r=0.29, minor_r=0.045, mat=M["dark_iron"], loc=(-0.56, 0.23, 1.15), rot=(0.15, -0.22, 0)),
        mk_tube("BA_ChestScar", [(-0.22, -0.54, 1.06, 0.028), (0.22, -0.54, 0.78, 0.028)], segs=8, mat=M["crimson"]),
    ]

    # Spiked Iron Gauntlet on viewer-left arm (`arm_l`)
    arm_l_parts = [
        mk_sphere("BA_Gauntlet", radius=0.24, segs=18, rings=12, mat=M["dark_iron"], loc=(-0.78, -0.20, 0.62), scale=(1.1, 1.0, 0.95)),
        mk_sphere("BA_GauntOrb", radius=0.10, segs=14, rings=10, mat=M["glow_fel"], loc=(-0.82, -0.40, 0.64)),
        mk_tube("BA_GSpike1", [(-0.92, -0.20, 0.74, 0.055), (-1.16, -0.22, 0.92, 0.01)], segs=8, mat=M["steel"]),
        mk_tube("BA_GSpike2", [(-0.78, -0.22, 0.80, 0.055), (-0.86, -0.26, 1.06, 0.01)], segs=8, mat=M["steel"]),
    ]
    # Twin Steel Claw Hook on viewer-right arm (`arm_r`)
    arm_r_parts = [
        mk_sphere("BA_ClawHub", radius=0.20, segs=16, rings=12, mat=M["leather"], loc=(0.78, -0.20, 0.62)),
        mk_sphere("BA_ClawOrb", radius=0.10, segs=14, rings=10, mat=M["glow_fel"], loc=(0.80, -0.38, 0.64)),
        mk_tube("BA_Hook1", [(0.74, -0.22, 0.56, 0.065), (0.98, -0.32, 0.44, 0.055), (0.94, -0.38, 0.16, 0.014)], segs=10, mat=M["steel"]),
        mk_tube("BA_Hook2", [(0.62, -0.22, 0.56, 0.060), (0.56, -0.36, 0.40, 0.050), (0.68, -0.40, 0.18, 0.014)], segs=10, mat=M["steel"]),
    ]

    # Toxic burst cloud VFX for Cast animation
    vfx_parts = [
        mk_sphere("BA_PlagueBall1", radius=0.32, segs=16, rings=12, mat=M["glow_fel"], loc=(0.0, -0.42, 1.72)),
        mk_sphere("BA_PlagueBall2", radius=0.22, segs=14, rings=10, mat=M["glow_fel"], loc=(-0.38, -0.36, 1.56)),
        mk_sphere("BA_PlagueBall3", radius=0.24, segs=14, rings=10, mat=M["glow_fel"], loc=(0.38, -0.36, 1.62)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "chest": chest_parts, "arm_l": arm_l_parts, "arm_r": arm_r_parts, "vfx_cast": vfx_parts})
    print(f"[BossAbom] skin QA: unweighted={qa['bind']['meshes']['BA_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.56, 0.58, 0.66), rim=0.20, spec=0.0, line_radius=0.0085)

    act_walk = write_action_poses(arm, "BossAbom_Walk", _std_walk_poses(amp=0.85, bob=0.04, lean=3.0), make_active=True)
    act_cast = write_action_poses(arm, "BossAbom_Cast", _std_cast_poses("vfx_cast", raise_arms=True), make_active=False)
    act_death = write_action_poses(arm, "BossAbom_Death", _std_death_poses(), make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_abom.blend"))

    _render_action_strip(arm, act_walk, 144, 144, os.path.join(OUT_DIR, "boss_abom_walk.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_abom_cast.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_abom_death.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4)
    print(f"[BossAbom] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 2: BOSS FROST WYRM (冰霜巨龙)
# ===========================================================================

def build_boss_frost_wyrm():
    t0 = time.time()
    reset_scene(samples=32, res_x=320, res_y=320)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=3.15, pitch_deg=15.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.00))
    M = _mats()

    arm = create_armature("BossFrostWyrmRig", _wing_bones(scale=1.05, extra=[
        ("vfx_breath", (0.18, -0.82, 1.38), (0.35, -1.45, 1.30), "head", False),
    ]))

    deform = []
    # Plump storybook blue dragon torso & icy belly!
    deform.append(mk_sphere("FW_Torso", radius=0.44, segs=26, rings=18, mat=M["wyrm_blue"], loc=(0.0, 0.02, 0.88), scale=(0.98, 1.05, 1.12)))
    deform.append(mk_sphere("FW_Belly", radius=0.34, segs=22, rings=16, mat=M["wyrm_belly"], loc=(0.0, -0.18, 0.80), scale=(0.92, 0.72, 1.02)))
    # Cute clawed dragon legs & arms
    for side in (-1, 1):
        deform.append(mk_capsule(f"FW_Leg_{side}", radius=0.14, height=0.30, segs=16, mat=M["wyrm_blue"], loc=(side * 0.22, -0.06, 0.36)))
        deform.append(mk_sphere(f"FW_Arm_{side}", radius=0.13, segs=16, rings=12, mat=M["wyrm_blue"], loc=(side * 0.34, -0.24, 0.96), scale=(0.95, 1.15, 0.85)))
    # Long sweeping dragon tail
    deform.append(mk_tube(
        "FW_Tail",
        [(0.0, 0.24, 0.62, 0.22), (-0.18, 0.56, 0.44, 0.16), (-0.48, 0.84, 0.30, 0.10), (-0.78, 0.92, 0.34, 0.04)],
        segs=14, mat=M["wyrm_blue"],
    ))
    body_mesh = join_meshes(deform, "FW_BodyMesh")

    # Iconic Dragon Head with snout, fangs, big icy eyes, golden brows & twin golden horns!
    hc = (0.04, -0.12, 1.46)
    hr = 0.40
    head_parts = [
        mk_sphere("FW_Head", radius=hr, segs=26, rings=18, mat=M["wyrm_blue"], loc=hc, scale=(1.04, 1.02, 0.95)),
        # Dragon snout protruding forward-right
        mk_rounded_box("FW_Snout", size=(0.34, 0.36, 0.24), mat=M["wyrm_blue"], loc=(hc[0] + 0.08, hc[1] - 0.36, hc[2] - 0.08), bevel=0.06),
        mk_tube("FW_FangL", [(hc[0] - 0.02, hc[1] - 0.48, hc[2] - 0.18, 0.042), (hc[0] - 0.02, hc[1] - 0.50, hc[2] - 0.32, 0.01)], segs=8, mat=M["tooth"]),
        mk_tube("FW_FangR", [(hc[0] + 0.18, hc[1] - 0.48, hc[2] - 0.18, 0.042), (hc[0] + 0.18, hc[1] - 0.50, hc[2] - 0.32, 0.01)], segs=8, mat=M["tooth"]),
        # Twin sweeping golden horns + central ice crest
        mk_tube("FW_HornL", [(hc[0] - 0.18, hc[1] + 0.02, hc[2] + 0.30, 0.095), (hc[0] - 0.38, hc[1] + 0.14, hc[2] + 0.72, 0.018)], segs=10, mat=M["gold"]),
        mk_tube("FW_HornR", [(hc[0] + 0.18, hc[1] + 0.02, hc[2] + 0.30, 0.095), (hc[0] + 0.36, hc[1] + 0.14, hc[2] + 0.72, 0.018)], segs=10, mat=M["gold"]),
        mk_crystal("FW_Crest", radius=0.085, height=0.34, segs=4, mat=M["glow_ice"], loc=(hc[0], hc[1] + 0.06, hc[2] + 0.46)),
    ]
    head_parts.extend(mk_chibi_eyes(
        "FW", hc, hr, eye_sep=0.145, eye_z_off=0.05, eye_scale=1.12,
        iris_mat=M["glow_ice"], white_mat=M["glow_ice"], pupil_mat=M["pupil"],
        shine_mat=M["shine"], brow_mat=M["gold"], brow_angle=0.30,
    ))

    # Sweeping wide Frost Dragon Wings! (`wing_l`, `wing_r`)
    wing_l_parts = mk_wing_mesh("FW_WingL", side=-1, span=1.32, chord=0.72, mat_bone=M["wyrm_blue"], mat_mem=M["wyrm_belly"], loc=(-0.30, 0.14, 1.04))
    wing_r_parts = mk_wing_mesh("FW_WingR", side=1, span=1.32, chord=0.72, mat_bone=M["wyrm_blue"], mat_mem=M["wyrm_belly"], loc=(0.30, 0.14, 1.04))
    tail_tip = [mk_crystal("FW_TailSpade", radius=0.14, height=0.28, segs=4, mat=M["glow_ice"], loc=(-0.82, 0.94, 0.36), rot=(0, math.radians(65), 0))]

    # Frost breath burst for Cast
    vfx_parts = [
        mk_crystal("FW_Breath1", radius=0.24, height=0.56, segs=6, mat=M["glow_ice"], loc=(0.24, -0.92, 1.32), rot=(math.radians(82), 0, -0.3)),
        mk_sphere("FW_Breath2", radius=0.26, segs=16, rings=12, mat=M["glow_ice"], loc=(0.34, -1.16, 1.28)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {
        "head": head_parts, "wing_l": wing_l_parts, "wing_r": wing_r_parts, "tail": tail_tip, "vfx_breath": vfx_parts,
    })
    print(f"[FrostWyrm] skin QA: unweighted={qa['bind']['meshes']['FW_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.48, 0.56, 0.86), rim=0.24, spec=0.0, line_radius=0.0085)

    # Smooth flying wing-flap cycle!
    walk_poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        fl = math.sin(ph)
        bob = math.cos(ph) * 0.10
        walk_poses.append((i + 1, {
            "pelvis": {"loc": (0, 0, bob), "rot": (4, 0, 0)},
            "head": {"rot": (-4 + fl * 4, 0, 0)},
            "wing_l": {"rot": (fl * 12, fl * 32, -fl * 10)},
            "wing_r": {"rot": (fl * 12, -fl * 32, fl * 10)},
            "tail": {"rot": (-fl * 10, 0, fl * 14)},
            "leg_l": {"rot": (12 + fl * 8, 0, 0)},
            "leg_r": {"rot": (12 - fl * 8, 0, 0)},
        }))
    cast_poses = [
        (1, {"pelvis": {"loc": (0, 0, 0.04)}, "head": {"rot": (-10, 0, 0)}, "wing_l": {"rot": (0, -24, 0)}, "wing_r": {"rot": (0, 24, 0)}, "vfx_breath": {"scale": (0.05, 0.05, 0.05)}}),
        (2, {"pelvis": {"loc": (0, 0, 0.14)}, "head": {"rot": (-18, 0, 0)}, "wing_l": {"rot": (12, -38, 0)}, "wing_r": {"rot": (12, 38, 0)}, "vfx_breath": {"scale": (0.65, 0.65, 0.65)}}),
        (3, {"pelvis": {"loc": (0, 0, 0.10), "rot": (8, 0, 0)}, "head": {"rot": (8, 0, 0)}, "wing_l": {"rot": (-10, 32, 0)}, "wing_r": {"rot": (-10, -32, 0)}, "vfx_breath": {"scale": (1.20, 1.20, 1.20)}}),
        (4, {"pelvis": {"loc": (0, 0, 0.06), "rot": (6, 0, 0)}, "head": {"rot": (6, 0, 0)}, "wing_l": {"rot": (-6, 20, 0)}, "wing_r": {"rot": (-6, -20, 0)}, "vfx_breath": {"scale": (1.35, 1.35, 1.35)}}),
        (5, {"pelvis": {"loc": (0, 0, 0.04)}, "head": {"rot": (2, 0, 0)}, "wing_l": {"rot": (0, -10, 0)}, "wing_r": {"rot": (0, 10, 0)}, "vfx_breath": {"scale": (0.75, 0.75, 0.75)}}),
        (6, {"pelvis": {"loc": (0, 0, 0.00)}, "wing_l": {"rot": (0, 0, 0)}, "wing_r": {"rot": (0, 0, 0)}, "vfx_breath": {"scale": (0.05, 0.05, 0.05)}}),
    ]
    death_poses = [
        (1, {"pelvis": {"loc": (0, 0, 0.06), "rot": (-14, 10, 0)}, "wing_l": {"rot": (18, -32, 0)}, "wing_r": {"rot": (-14, 24, 0)}}),
        (2, {"pelvis": {"loc": (0, 0.06, -0.08), "rot": (-32, 22, 0)}, "wing_l": {"rot": (28, -46, 0)}, "wing_r": {"rot": (24, 42, 0)}}),
        (3, {"pelvis": {"loc": (0, 0.14, -0.22), "rot": (-54, 34, 0)}, "wing_l": {"rot": (38, -56, 0)}, "wing_r": {"rot": (38, 56, 0)}}),
        (4, {"pelvis": {"loc": (0, 0.22, -0.34), "rot": (-74, 42, 0)}, "wing_l": {"rot": (44, -64, 0)}, "wing_r": {"rot": (44, 64, 0)}}),
        (5, {"pelvis": {"loc": (0, 0.26, -0.40), "rot": (-84, 46, 0)}, "wing_l": {"rot": (48, -68, 0)}, "wing_r": {"rot": (48, 68, 0)}}),
        (6, {"pelvis": {"loc": (0, 0.28, -0.42), "rot": (-88, 48, 0), "scale": (0.94, 0.94, 0.94)}, "wing_l": {"rot": (50, -70, 0)}, "wing_r": {"rot": (50, 70, 0)}}),
    ]

    act_walk = write_action_poses(arm, "FrostWyrm_Walk", walk_poses, make_active=True)
    act_cast = write_action_poses(arm, "FrostWyrm_Cast", cast_poses, make_active=False)
    act_death = write_action_poses(arm, "FrostWyrm_Death", death_poses, make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_frost_wyrm.blend"))

    _render_action_strip(arm, act_walk, 112, 112, os.path.join(OUT_DIR, "boss_frost_wyrm_walk.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.2)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_frost_wyrm_cast.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_frost_wyrm_death.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4)
    print(f"[FrostWyrm] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 3: BOSS LICH LORD (巫妖王)
# ===========================================================================

def build_boss_lich_lord():
    t0 = time.time()
    reset_scene(samples=32, res_x=320, res_y=320)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.90, pitch_deg=15.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.05))
    M = _mats()

    arm = create_armature("BossLichLordRig", _biped_bones(scale=1.02, extra=[
        ("cape", (0.0, 0.24, 1.10), (0.0, 0.44, 0.25), "chest", False),
        ("ice_ring", (0.0, 0.0, 0.14), (0.0, 0.0, 0.35), "root", False),
        ("vfx_nova", (0.0, -0.1, 1.85), (0.0, -0.1, 2.35), "chest", False),
    ]))

    deform = []
    # Floating armored lich robe tapering gracefully above ice halo
    deform.append(mk_lathe(
        "LL_Robe",
        [(0.0, 0.32), (0.34, 0.36), (0.36, 0.62), (0.40, 0.90), (0.36, 1.14), (0.0, 1.18)],
        segs=24, mat=M["lich_navy"], loc=(0.0, 0.0, 0.0), oval_xy=(1.06, 0.92), subsurf=1,
    ))
    deform.append(mk_torus("LL_Belt", major_r=0.38, minor_r=0.058, mat=M["lich_ice"], loc=(0.0, 0.0, 0.72), scale=(1.06, 0.92, 1.0)))
    # Armored sleeves + purple grand cape
    for side in (-1, 1):
        deform.append(mk_tube(
            f"LL_Arm_{side}",
            [(side * 0.36, 0.0, 1.06, 0.13), (side * 0.56, -0.08, 0.90, 0.12), (side * 0.68, -0.18, 0.80, 0.11)],
            segs=14, mat=M["lich_navy"],
        ))
        deform.append(mk_sphere(f"LL_Paud_{side}", radius=0.20, segs=18, rings=12, mat=M["lich_ice"], loc=(side * 0.42, 0.0, 1.10), scale=(1.1, 0.95, 0.78)))
        deform.append(mk_sphere(f"LL_Hand_{side}", radius=0.115, segs=14, rings=10, mat=M["lich_ice"], loc=(side * 0.72, -0.22, 0.80)))
    deform.append(mk_cape("LL_Cape", top_w=0.68, bot_w=1.18, height=0.98, depth_curve=0.30, thickness=0.036, mat=M["purple"], loc=(0.0, 0.22, 1.14)))
    body_mesh = join_meshes(deform, "LL_BodyMesh")

    # Hooded Shadow Face + Glowing Cyan Eyes + Tall Jagged Silver Frost Crown!
    hc = (0.0, -0.02, 1.48)
    hr = 0.40
    head_parts = [
        mk_sphere("LL_FaceVoid", radius=hr * 0.95, segs=24, rings=16, mat=M["hood_shadow"], loc=hc, scale=(1.0, 0.94, 1.0)),
        mk_lathe("LL_HelmCheek", [(0.34, -0.24), (0.43, -0.10), (0.44, 0.18), (0.38, 0.32), (0.0, 0.34)], segs=24, mat=M["lich_navy"], loc=(0.0, 0.05, hc[2]), oval_xy=(1.08, 1.04)),
        # Tall jagged ice crown
        mk_torus("LL_CrownBand", major_r=0.41, minor_r=0.065, mat=M["lich_ice"], loc=(0.0, 0.0, hc[2] + 0.24), scale=(1.08, 0.98, 1.0)),
        mk_crystal("LL_CrownGem", radius=0.10, height=0.26, segs=4, mat=M["glow_ice"], loc=(0.0, -0.44, hc[2] + 0.30), rot=(0, 0, math.radians(45))),
    ]
    for i in range(6):
        a = math.tau * i / 6.0 - math.pi * 0.5
        h_sp = 0.42 if i in (0, 1, 5) else 0.32
        head_parts.append(mk_tube(
            f"LL_CrownSp_{i}",
            [(math.cos(a) * 0.40, math.sin(a) * 0.38, hc[2] + 0.26, 0.09), (math.cos(a) * 0.45, math.sin(a) * 0.42, hc[2] + 0.26 + h_sp, 0.014)],
            segs=8, mat=M["lich_ice"],
        ))
    head_parts.extend(mk_chibi_eyes(
        "LL", hc, hr, eye_sep=0.14, eye_z_off=0.00, eye_scale=1.12,
        iris_mat=M["glow_ice"], white_mat=M["glow_ice"], pupil_mat=None,
        shine_mat=M["shine"], brow_mat=M["lich_ice"], brow_angle=0.28, glow_only=True,
    ))

    chest_parts = [mk_sphere("LL_BeltOrb", radius=0.11, segs=16, rings=12, mat=M["glow_ice"], loc=(0.0, -0.38, 0.72))]
    # Frost Star Staff in viewer-left hand (`arm_l`) + Floating Frost Crystal in right hand (`arm_r`)
    arm_l_parts = [
        mk_tube("LL_Staff", [(-0.74, -0.22, 0.24, 0.045), (-0.82, -0.22, 1.66, 0.048)], segs=10, mat=M["lich_ice"]),
        mk_sphere("LL_StaffOrb", radius=0.16, segs=18, rings=12, mat=M["glow_ice"], loc=(-0.83, -0.22, 1.76)),
    ]
    for i in range(6):
        a = math.tau * i / 6.0
        arm_l_parts.append(mk_tube(f"LL_StSp_{i}", [(-0.83, -0.22, 1.76, 0.04), (-0.83 + math.cos(a) * 0.28, -0.22, 1.76 + math.sin(a) * 0.28, 0.01)], segs=6, mat=M["lich_ice"]))
    arm_r_parts = [mk_crystal("LL_FrostHand", radius=0.12, height=0.28, segs=4, mat=M["glow_ice"], loc=(0.76, -0.28, 0.96))]

    # Floating glowing ice disc under lich (`ice_ring`)
    ring_parts = [
        mk_lathe("LL_IceDisc", [(0.0, 0.0), (0.64, 0.0), (0.64, 0.05), (0.0, 0.05)], segs=28, mat=M["glow_ice"], loc=(0.0, 0.0, 0.12), oval_xy=(1.05, 0.85)),
    ]
    for i in range(5):
        a = math.tau * i / 5.0
        ring_parts.append(mk_crystal(f"LL_RingShard_{i}", radius=0.065, height=0.18, segs=4, mat=M["lich_ice"], loc=(math.cos(a) * 0.56, math.sin(a) * 0.45, 0.18)))

    # Frost Nova icicle crown VFX for Cast
    vfx_parts = [
        mk_torus("LL_NovaRing", major_r=0.58, minor_r=0.045, mat=M["glow_ice"], loc=(0.0, -0.10, 2.05), rot=(math.radians(72), 0, 0)),
        mk_crystal("LL_NovaCenter", radius=0.18, height=0.48, segs=6, mat=M["glow_ice"], loc=(0.0, -0.10, 2.15)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {
        "head": head_parts, "chest": chest_parts, "arm_l": arm_l_parts, "arm_r": arm_r_parts,
        "ice_ring": ring_parts, "vfx_nova": vfx_parts,
    })
    print(f"[LichLord] skin QA: unweighted={qa['bind']['meshes']['LL_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.45, 0.50, 0.82), rim=0.24, spec=0.0, line_radius=0.0085)

    # Hovering float cycle
    walk_poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        hv = math.sin(ph) * 0.10
        walk_poses.append((i + 1, {
            "pelvis": {"loc": (0, 0, hv), "rot": (2, 0, math.cos(ph) * 5)},
            "arm_l": {"rot": (-6 + math.sin(ph) * 8, 0, -4)},
            "arm_r": {"rot": (-10 - math.sin(ph) * 8, 0, 6)},
            "cape": {"rot": (12 + math.cos(ph) * 8, 0, 0)},
            "ice_ring": {"rot": (0, i * 60, 0)},
        }))
    act_walk = write_action_poses(arm, "LichLord_Walk", walk_poses, make_active=True)
    act_cast = write_action_poses(arm, "LichLord_Cast", _std_cast_poses("vfx_nova", raise_arms=True), make_active=False)
    act_death = write_action_poses(arm, "LichLord_Death", _std_death_poses(), make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_lich_lord.blend"))

    _render_action_strip(arm, act_walk, 112, 112, os.path.join(OUT_DIR, "boss_lich_lord_walk.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.2)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_lich_lord_cast.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_lich_lord_death.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4)
    print(f"[LichLord] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 4: GOBLIN BOUNTY KING (赏金哥布林首领)
# ===========================================================================

def build_boss_goblin_bounty():
    t0 = time.time()
    reset_scene(samples=32, res_x=320, res_y=320)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.95, pitch_deg=15.0, yaw_deg=-22.0, target=(-0.05, 0.0, 0.98))
    M = _mats()

    arm = create_armature("GoblinBountyRig", _biped_bones(scale=0.98, extra=[
        ("sack", (-0.52, 0.16, 0.92), (-0.76, 0.24, 1.56), "chest", False),
        ("vfx_coins", (0.2, -0.3, 1.7), (0.2, -0.3, 2.1), "chest", False),
    ]))

    deform = []
    for side in (-1, 1):
        deform.append(mk_capsule(f"GB_Leg_{side}", radius=0.11, height=0.22, segs=16, mat=M["purple"], loc=(side * 0.18, 0.0, 0.28)))
        deform.append(mk_lathe(f"GB_Boot_{side}", [(0.0, 0.0), (0.14, 0.0), (0.13, 0.14), (0.0, 0.14)], segs=16, mat=M["crimson"], loc=(side * 0.18, -0.04, 0.0), oval_xy=(0.95, 1.25)))
    deform.append(mk_lathe(
        "GB_Coat",
        [(0.0, 0.34), (0.38, 0.38), (0.36, 0.68), (0.35, 1.02), (0.0, 1.08)],
        segs=22, mat=M["crimson"], loc=(0.0, 0.0, 0.0), oval_xy=(1.08, 0.92), subsurf=1,
    ))
    deform.append(mk_torus("GB_Belt", major_r=0.37, minor_r=0.065, mat=M["gold"], loc=(0.0, 0.0, 0.56), scale=(1.08, 0.92, 1.0)))
    for side in (-1, 1):
        deform.append(mk_tube(f"GB_Arm_{side}", [(side * 0.34, 0.0, 0.96, 0.11), (side * 0.52, -0.08, 0.84, 0.10), (side * 0.60, -0.16, 0.74, 0.10)], segs=14, mat=M["crimson"]))
        deform.append(mk_sphere(f"GB_Hand_{side}", radius=0.115, segs=14, rings=10, mat=M["goblin_green"], loc=(side * 0.64, -0.18, 0.74)))
    body_mesh = join_meshes(deform, "GB_BodyMesh")

    # Mischievous Goblin Head with big grin, pointy nose, huge pointy ears & jeweled golden crown!
    hc = (0.02, -0.02, 1.38)
    hr = 0.40
    head_parts = [
        mk_sphere("GB_Head", radius=hr, segs=26, rings=18, mat=M["goblin_green"], loc=hc, scale=(1.05, 0.96, 0.96)),
        # Pointy goblin nose
        mk_tube("GB_Nose", [(hc[0], hc[1] - hr * 0.88, hc[2] - 0.02, 0.075), (hc[0] + 0.04, hc[1] - hr * 1.32, hc[2] - 0.06, 0.015)], segs=10, mat=M["goblin_green"]),
        # Big toothy grin!
        mk_rounded_box("GB_Grin", size=(0.30, 0.10, 0.12), mat=M["tooth"], loc=(hc[0], hc[1] - hr * 0.88, hc[2] - 0.18), bevel=0.03),
        # Jeweled Golden King Crown!
        mk_torus("GB_CrownBand", major_r=0.38, minor_r=0.068, mat=M["gold"], loc=(hc[0], hc[1], hc[2] + 0.28), scale=(1.05, 0.96, 1.0)),
        mk_sphere("GB_GemRed", radius=0.072, segs=14, rings=10, mat=M["glow_ruby"], loc=(hc[0], hc[1] - 0.40, hc[2] + 0.30)),
        mk_sphere("GB_GemGreen", radius=0.058, segs=12, rings=8, mat=M["glow_fel"], loc=(hc[0] - 0.18, hc[1] - 0.34, hc[2] + 0.30)),
        mk_sphere("GB_GemBlue", radius=0.058, segs=12, rings=8, mat=M["glow_ice"], loc=(hc[0] + 0.18, hc[1] - 0.34, hc[2] + 0.30)),
    ]
    for side in (-1, 1):
        head_parts.append(mk_tube(f"GB_Ear_{side}", [(hc[0] + side * 0.38, hc[1], hc[2] + 0.04, 0.09), (hc[0] + side * 0.68, hc[1] + 0.04, hc[2] + 0.14, 0.014)], segs=10, mat=M["goblin_green"], flatten_y=0.5))
    for i in range(5):
        a = math.tau * i / 5.0 - math.pi * 0.5
        head_parts.append(mk_tube(f"GB_CrownSp_{i}", [(hc[0] + math.cos(a) * 0.36, hc[1] + math.sin(a) * 0.34, hc[2] + 0.30, 0.085), (hc[0] + math.cos(a) * 0.40, hc[1] + math.sin(a) * 0.38, hc[2] + 0.62, 0.016)], segs=8, mat=M["gold"]))
    head_parts.extend(mk_chibi_eyes(
        "GB", hc, hr, eye_sep=0.145, eye_z_off=0.04, eye_scale=1.08,
        iris_mat=M["glow_yellow"], white_mat=M["glow_yellow"], pupil_mat=M["pupil"],
        shine_mat=M["shine"], brow_mat=M["dark_iron"], brow_angle=0.25,
    ))

    # Giant overflowing Treasure Sack on back-left (`sack` bone)!
    sack_parts = [
        mk_sphere("GB_SackBody", radius=0.46, segs=22, rings=16, mat=M["sack"], loc=(-0.56, 0.16, 1.00), scale=(0.95, 0.90, 1.12)),
        mk_torus("GB_SackTie", major_r=0.24, minor_r=0.055, mat=M["crimson"], loc=(-0.60, 0.16, 1.42), rot=(0, -0.25, 0)),
        mk_sphere("GB_LootGold1", radius=0.12, segs=14, rings=10, mat=M["glow_gold"], loc=(-0.58, 0.08, 1.56)),
        mk_sphere("GB_LootGold2", radius=0.11, segs=14, rings=10, mat=M["glow_gold"], loc=(-0.44, 0.12, 1.52)),
        mk_crystal("GB_LootGem1", radius=0.09, height=0.20, segs=4, mat=M["glow_fel"], loc=(-0.74, 0.10, 1.56)),
        mk_crystal("GB_LootGem2", radius=0.09, height=0.20, segs=4, mat=M["glow_ruby"], loc=(-0.64, 0.22, 1.66)),
    ]
    # Royal Ruby Scepter in right hand (`arm_r`)
    scepter_parts = [
        mk_tube("GB_ScepterShaft", [(0.64, -0.18, 0.42, 0.042), (0.76, -0.22, 1.24, 0.046)], segs=10, mat=M["gold"]),
        mk_sphere("GB_ScepterOrb", radius=0.135, segs=16, rings=12, mat=M["glow_ruby"], loc=(0.78, -0.22, 1.34)),
    ]
    # Coin shower VFX for Cast
    vfx_parts = [
        mk_sphere("GB_Coin1", radius=0.12, segs=14, rings=10, mat=M["glow_gold"], loc=(0.0, -0.35, 1.98), scale=(1.0, 0.4, 1.0)),
        mk_sphere("GB_Coin2", radius=0.11, segs=14, rings=10, mat=M["glow_gold"], loc=(0.38, -0.32, 1.88), scale=(1.0, 0.4, 1.0)),
        mk_sphere("GB_Coin3", radius=0.11, segs=14, rings=10, mat=M["glow_gold"], loc=(-0.34, -0.30, 1.86), scale=(1.0, 0.4, 1.0)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "sack": sack_parts, "arm_r": scepter_parts, "vfx_coins": vfx_parts})
    print(f"[GoblinBounty] skin QA: unweighted={qa['bind']['meshes']['GB_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.64, 0.54, 0.68), rim=0.22, spec=0.0, line_radius=0.0085)

    act_walk = write_action_poses(arm, "GoblinBounty_Walk", _std_walk_poses(amp=1.05, bob=0.07, lean=4.0, has_extra_bone="sack"), make_active=True)
    act_cast = write_action_poses(arm, "GoblinBounty_Cast", _std_cast_poses("vfx_coins", raise_arms=True), make_active=False)
    act_death = write_action_poses(arm, "GoblinBounty_Death", _std_death_poses(), make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_goblin_bounty.blend"))

    _render_action_strip(arm, act_walk, 112, 112, os.path.join(OUT_DIR, "goblin_bounty_walk.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.2)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "goblin_bounty_cast.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "goblin_bounty_death.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4)
    print(f"[GoblinBounty] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 5: INFERNAL (炼狱炎魔 — 黑曜石邪能巨兽)
# ===========================================================================

def build_boss_infernal():
    t0 = time.time()
    reset_scene(samples=32, res_x=320, res_y=320)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.95, pitch_deg=15.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.00))
    M = _mats()

    arm = create_armature("InfernalRig", _biped_bones(scale=1.06, extra=[
        ("vfx_roar", (0.0, -0.35, 1.15), (0.0, -0.35, 1.65), "chest", False),
    ]))

    deform = []
    # Massive rocky pillar legs
    for side in (-1, 1):
        deform.append(mk_lathe(f"IF_Leg_{side}", [(0.0, 0.0), (0.24, 0.0), (0.22, 0.44), (0.18, 0.56), (0.0, 0.56)], segs=18, mat=M["obsidian"], loc=(side * 0.28, 0.0, 0.0), oval_xy=(1.0, 1.15)))
    # Hulking rounded obsidian boulder torso
    deform.append(mk_sphere("IF_Torso", radius=0.58, segs=26, rings=18, mat=M["obsidian"], loc=(0.0, 0.0, 0.96), scale=(1.12, 0.92, 1.02)))
    # Giant boulder shoulders & forearms
    for side in (-1, 1):
        deform.append(mk_sphere(f"IF_Shoulder_{side}", radius=0.30, segs=20, rings=14, mat=M["obsidian"], loc=(side * 0.62, 0.0, 1.18)))
        deform.append(mk_capsule(f"IF_Arm_{side}", radius=0.18, height=0.30, segs=16, mat=M["obsidian"], loc=(side * 0.72, -0.10, 0.86), rot=(0.2, side * 0.25, 0)))
        deform.append(mk_sphere(f"IF_Fist_{side}", radius=0.25, segs=18, rings=14, mat=M["obsidian"], loc=(side * 0.78, -0.22, 0.58)))
    body_mesh = join_meshes(deform, "IF_BodyMesh")

    # Armored horned demon boulder head + fel-green glowing eyes & jagged mouth
    hc = (0.0, -0.06, 1.54)
    hr = 0.38
    head_parts = [
        mk_rounded_box("IF_Head", size=(0.68, 0.62, 0.60), mat=M["obsidian"], loc=hc, bevel=0.12),
        mk_tube("IF_HornL", [(-0.22, 0.0, hc[2] + 0.24, 0.11), (-0.48, 0.06, hc[2] + 0.64, 0.018)], segs=10, mat=M["obsidian"]),
        mk_tube("IF_HornR", [(0.22, 0.0, hc[2] + 0.24, 0.11), (0.48, 0.06, hc[2] + 0.64, 0.018)], segs=10, mat=M["obsidian"]),
        # Jagged glowing fel mouth!
        mk_tube("IF_MouthZig", [(-0.18, hc[1] - 0.32, hc[2] - 0.14, 0.032), (-0.06, hc[1] - 0.34, hc[2] - 0.10, 0.032), (0.06, hc[1] - 0.34, hc[2] - 0.15, 0.032), (0.18, hc[1] - 0.32, hc[2] - 0.11, 0.032)], segs=8, mat=M["glow_fel"]),
    ]
    head_parts.extend(mk_chibi_eyes(
        "IF", hc, hr, eye_sep=0.14, eye_z_off=0.04, eye_scale=1.08,
        iris_mat=M["glow_fel"], white_mat=M["glow_fel"], pupil_mat=None,
        shine_mat=M["shine"], brow_mat=M["steel_blue"], brow_angle=0.35, glow_only=True,
    ))

    # Glowing Fel Core Crystal in chest + Shoulder Fel Crystal Spikes + Fist Runes
    chest_parts = [
        mk_crystal("IF_Core", radius=0.22, height=0.44, segs=4, mat=M["glow_fel"], loc=(0.0, -0.52, 1.00), rot=(0, 0, math.radians(45))),
        mk_tube("IF_CrackL", [(-0.14, -0.50, 0.90, 0.032), (-0.34, -0.46, 0.72, 0.022)], segs=8, mat=M["glow_yellow"]),
        mk_tube("IF_CrackR", [(0.14, -0.50, 0.90, 0.032), (0.34, -0.46, 0.72, 0.022)], segs=8, mat=M["glow_yellow"]),
    ]
    arm_l_parts = [
        mk_crystal("IF_SpL", radius=0.11, height=0.46, segs=4, mat=M["glow_fel"], loc=(-0.72, 0.04, 1.50), rot=(0, -0.25, 0)),
        mk_tube("IF_FistCrackL", [(-0.90, -0.34, 0.62, 0.028), (-0.68, -0.44, 0.54, 0.028)], segs=8, mat=M["glow_yellow"]),
    ]
    arm_r_parts = [
        mk_crystal("IF_SpR", radius=0.11, height=0.46, segs=4, mat=M["glow_fel"], loc=(0.72, 0.04, 1.50), rot=(0, 0.25, 0)),
        mk_tube("IF_FistCrackR", [(0.68, -0.44, 0.62, 0.028), (0.90, -0.34, 0.54, 0.028)], segs=8, mat=M["glow_yellow"]),
    ]
    vfx_parts = [
        mk_torus("IF_RoarRing", major_r=0.72, minor_r=0.06, mat=M["glow_fel"], loc=(0.0, -0.45, 1.10), rot=(math.radians(82), 0, 0)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "chest": chest_parts, "arm_l": arm_l_parts, "arm_r": arm_r_parts, "vfx_roar": vfx_parts})
    print(f"[Infernal] skin QA: unweighted={qa['bind']['meshes']['IF_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.45, 0.42, 0.62), rim=0.26, spec=0.0, line_radius=0.009)

    act_walk = write_action_poses(arm, "Infernal_Walk", _std_walk_poses(amp=0.85, bob=0.04, lean=3.0), make_active=True)
    act_roar = write_action_poses(arm, "Infernal_Roar", _std_cast_poses("vfx_roar", raise_arms=True), make_active=False)
    act_death = write_action_poses(arm, "Infernal_Death", _std_death_poses(), make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_infernal.blend"))

    _render_action_strip(arm, act_walk, 112, 112, os.path.join(OUT_DIR, "infernal_walk.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.2)
    _render_action_strip(arm, act_roar, 112, 112, os.path.join(OUT_DIR, "infernal_roar.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.2)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "infernal_death.png"), res_px=300, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4)
    print(f"[Infernal] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 6: DREADLORD (W15 恐惧魔王 · 暗影统帅)
# Huge bat wings, crimson high-collar cloak, obsidian curved horns, fel-green & void-purple claws
# ===========================================================================

def build_boss_dreadlord():
    t0 = time.time()
    reset_scene(samples=32, res_x=340, res_y=340)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=3.65, pitch_deg=15.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.12))
    M = _mats()

    arm = create_armature("BossDreadlordRig", _biped_bones(scale=1.04, extra=[
        ("cape", (0.0, 0.24, 1.12), (0.0, 0.46, 0.24), "chest", False),
        ("wing_l", (-0.30, 0.18, 1.12), (-1.22, 0.28, 1.48), "chest", False),
        ("wing_r", (0.30, 0.18, 1.12), (1.22, 0.28, 1.48), "chest", False),
        ("vfx_swarm", (0.0, -0.35, 2.02), (0.0, 0.05, 2.02), "chest", False),
    ]))

    deform = []
    # Armored demonic greaves & sharp heeled sabatons
    for side in (-1, 1):
        deform.append(mk_capsule(f"DL_Leg_{side}", radius=0.125, height=0.28, segs=16, mat=M["dread_armor"], loc=(side * 0.20, 0.0, 0.30)))
        deform.append(mk_lathe(
            f"DL_Boot_{side}",
            [(0.0, 0.0), (0.16, 0.0), (0.15, 0.15), (0.0, 0.15)],
            segs=16, mat=M["obsidian"], loc=(side * 0.20, -0.05, 0.0), oval_xy=(0.95, 1.32),
        ))
        deform.append(mk_sphere(f"DL_Knee_{side}", radius=0.095, segs=14, rings=10, mat=M["gold"], loc=(side * 0.20, -0.10, 0.36)))
    # Regal broad-shouldered obsidian vampire plate torso
    deform.append(mk_lathe(
        "DL_Torso",
        [(0.0, 0.42), (0.36, 0.46), (0.34, 0.72), (0.44, 1.02), (0.40, 1.20), (0.0, 1.24)],
        segs=24, mat=M["dread_armor"], loc=(0.0, 0.0, 0.0), oval_xy=(1.10, 0.90), subsurf=1,
    ))
    deform.append(mk_torus("DL_Belt", major_r=0.38, minor_r=0.062, mat=M["gold"], loc=(0.0, 0.0, 0.56), scale=(1.08, 0.92, 1.0)))
    deform.append(mk_cape("DL_Tabard", top_w=0.28, bot_w=0.22, height=0.38, depth_curve=-0.04, thickness=0.028, mat=M["dread_cloak"], loc=(0.0, -0.34, 0.56)))
    # Armored vampiric arms + flared demon pauldrons
    for side in (-1, 1):
        deform.append(mk_tube(
            f"DL_Arm_{side}",
            [(side * 0.40, 0.0, 1.08, 0.13), (side * 0.62, -0.10, 0.88, 0.12), (side * 0.72, -0.22, 0.74, 0.115)],
            segs=14, mat=M["dread_armor"],
        ))
        deform.append(mk_sphere(f"DL_Paud_{side}", radius=0.22, segs=18, rings=12, mat=M["dread_armor"], loc=(side * 0.48, 0.0, 1.14), scale=(1.15, 0.95, 0.82)))
        deform.append(mk_torus(f"DL_PaudTrim_{side}", major_r=0.20, minor_r=0.04, mat=M["dread_cloak"], loc=(side * 0.49, 0.0, 1.10), rot=(0, side * 0.35, 0)))
    # Grand flowing scalloped crimson cape
    deform.append(mk_cape("DL_Cape", top_w=0.72, bot_w=1.28, height=1.08, depth_curve=0.34, thickness=0.038, mat=M["dread_cloak"], loc=(0.0, 0.22, 1.18)))
    body_mesh = join_meshes(deform, "DL_BodyMesh")

    # Vampiric Dreadlord Head: pale violet skin, sweeping curved obsidian horns, bat ears, fel eyes & fangs
    hc = (0.0, -0.04, 1.52)
    hr = 0.38
    head_parts = [
        mk_sphere("DL_Head", radius=hr, segs=26, rings=18, mat=M["dread_skin"], loc=hc, scale=(1.02, 0.96, 1.00)),
        # Dark obsidian circlet / brow-crest
        mk_torus("DL_Circlet", major_r=hr * 0.98, minor_r=0.048, mat=M["dread_armor"], loc=(0.0, hc[1], hc[2] + 0.18), scale=(1.04, 0.98, 1.0)),
        mk_crystal("DL_CircletGem", radius=0.075, height=0.20, segs=4, mat=M["glow_fel"], loc=(0.0, hc[1] - 0.38, hc[2] + 0.22)),
        # Sinister fanged smirk
        mk_sphere("DL_Mouth", radius=0.14, segs=14, rings=10, mat=M["mouth_dark"], loc=(0.0, hc[1] - hr * 0.84, hc[2] - 0.17), scale=(1.32, 0.38, 0.42)),
    ]
    for side in (-1, 1):
        # Sweeping curved obsidian demon horns
        head_parts.append(mk_tube(
            f"DL_Horn_{side}",
            [
                (side * 0.20, hc[1] + 0.02, hc[2] + 0.26, 0.105),
                (side * 0.44, hc[1] + 0.12, hc[2] + 0.50, 0.078),
                (side * 0.56, hc[1] + 0.04, hc[2] + 0.78, 0.042),
                (side * 0.46, hc[1] - 0.08, hc[2] + 0.92, 0.014),
            ],
            segs=10, mat=M["obsidian"],
        ))
        # Pointed vampire bat ears
        head_parts.append(mk_tube(
            f"DL_Ear_{side}",
            [(side * 0.35, hc[1] + 0.02, hc[2] + 0.02, 0.08), (side * 0.62, hc[1] + 0.12, hc[2] + 0.16, 0.012)],
            segs=8, mat=M["dread_skin"], flatten_y=0.45,
        ))
        # Twin vampire fangs
        head_parts.append(mk_tube(
            f"DL_Fang_{side}",
            [(side * 0.11, hc[1] - hr * 0.90, hc[2] - 0.14, 0.032), (side * 0.11, hc[1] - hr * 0.94, hc[2] - 0.26, 0.008)],
            segs=8, mat=M["tooth"],
        ))
    head_parts.extend(mk_chibi_eyes(
        "DL", hc, hr, eye_sep=0.135, eye_z_off=0.02, eye_scale=1.08,
        iris_mat=M["glow_fel"], white_mat=M["glow_fel"], pupil_mat=None,
        shine_mat=M["shine"], brow_mat=M["obsidian"], brow_angle=0.42, glow_only=True,
    ))

    # Flared high Dracula collar + chest emerald/gold medallion + pauldron spikes
    chest_parts = [
        mk_lathe(
            "DL_HighCollar",
            [(0.34, 1.12), (0.56, 1.56), (0.64, 1.80), (0.58, 1.82), (0.32, 1.16)],
            segs=16, mat=M["dread_cloak"], loc=(0.0, 0.08, 0.0), rot=(0, 0, math.radians(-10)),
            oval_xy=(1.15, 0.92), arc_rad=math.radians(200.0),
        ),
        mk_crystal("DL_ChestGem", radius=0.12, height=0.26, segs=4, mat=M["glow_void"], loc=(0.0, -0.44, 0.94), rot=(0, 0, math.radians(45))),
        mk_torus("DL_ChestRim", major_r=0.13, minor_r=0.03, mat=M["gold"], loc=(0.0, -0.41, 0.94), rot=(math.radians(90), 0, 0)),
        mk_sphere("DL_BeltGem", radius=0.095, segs=14, rings=10, mat=M["glow_fel"], loc=(0.0, -0.39, 0.56)),
        mk_tube("DL_PaudSpL", [(-0.56, 0.0, 1.24, 0.055), (-0.74, 0.02, 1.50, 0.012)], segs=8, mat=M["gold"]),
        mk_tube("DL_PaudSpR", [(0.56, 0.0, 1.24, 0.055), (0.74, 0.02, 1.50, 0.012)], segs=8, mat=M["gold"]),
    ]

    # Giant Bat Wings (`wing_l`, `wing_r`)
    wing_l_parts = mk_wing_mesh("DL_WingL", side=-1, span=1.34, chord=0.78, mat_bone=M["obsidian"], mat_mem=M["dread_wing"], loc=(-0.28, 0.18, 1.12))
    wing_r_parts = mk_wing_mesh("DL_WingR", side=1, span=1.34, chord=0.78, mat_bone=M["obsidian"], mat_mem=M["dread_wing"], loc=(0.28, 0.18, 1.12))

    # Left Hand: Fel-Green Demon Claws (`arm_l`)
    arm_l_parts = [
        mk_sphere("DL_GauntL", radius=0.17, segs=16, rings=12, mat=M["dread_armor"], loc=(-0.76, -0.24, 0.70)),
        mk_sphere("DL_GemL", radius=0.08, segs=12, rings=8, mat=M["glow_fel"], loc=(-0.82, -0.38, 0.72)),
    ]
    for ci, (ox, oz) in enumerate([(-0.08, 0.06), (0.0, -0.02), (0.09, -0.09)]):
        arm_l_parts.append(mk_tube(
            f"DL_ClawL_{ci}",
            [(-0.78 + ox, -0.32, 0.68 + oz, 0.044), (-0.92 + ox, -0.48, 0.52 + oz, 0.032), (-0.86 + ox, -0.60, 0.34 + oz, 0.008)],
            segs=8, mat=M["glow_fel"],
        ))

    # Right Hand: Void-Purple Demon Claws (`arm_r`)
    arm_r_parts = [
        mk_sphere("DL_GauntR", radius=0.17, segs=16, rings=12, mat=M["dread_armor"], loc=(0.76, -0.24, 0.70)),
        mk_sphere("DL_GemR", radius=0.08, segs=12, rings=8, mat=M["glow_void"], loc=(0.82, -0.38, 0.72)),
    ]
    for ci, (ox, oz) in enumerate([(0.08, 0.06), (0.0, -0.02), (-0.09, -0.09)]):
        arm_r_parts.append(mk_tube(
            f"DL_ClawR_{ci}",
            [(0.78 + ox, -0.32, 0.68 + oz, 0.044), (0.92 + ox, -0.48, 0.52 + oz, 0.032), (0.86 + ox, -0.60, 0.34 + oz, 0.008)],
            segs=8, mat=M["glow_void"],
        ))

    # Carrion Swarm / Shadow Vortex VFX hovering above horns & raised claws for Cast
    vfx_parts = [
        mk_torus("DL_SwarmRing", major_r=0.58, minor_r=0.050, mat=M["glow_void"], loc=(0.0, -0.35, 2.04), rot=(math.radians(82), 0, 0)),
        mk_crystal("DL_Bat1", radius=0.14, height=0.34, segs=4, mat=M["glow_fel"], loc=(-0.54, -0.38, 2.16), rot=(0, -0.5, 0)),
        mk_crystal("DL_Bat2", radius=0.14, height=0.34, segs=4, mat=M["glow_void"], loc=(0.54, -0.38, 2.16), rot=(0, 0.5, 0)),
        mk_crystal("DL_Bat3", radius=0.13, height=0.32, segs=4, mat=M["glow_fel"], loc=(0.0, -0.40, 2.52), rot=(0, 0, 0)),
        mk_sphere("DL_SwarmCore", radius=0.20, segs=16, rings=12, mat=M["glow_fel"], loc=(0.0, -0.38, 2.04)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {
        "head": head_parts, "chest": chest_parts,
        "wing_l": wing_l_parts, "wing_r": wing_r_parts,
        "arm_l": arm_l_parts, "arm_r": arm_r_parts,
        "vfx_swarm": vfx_parts,
    })
    print(f"[Dreadlord] skin QA: unweighted={qa['bind']['meshes']['DL_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.46, 0.36, 0.64), rim=0.25, spec=0.0, line_radius=0.0085)

    # Walk with regal stride + menacing bat-wing beats
    walk_poses = _std_walk_poses(amp=0.92, bob=0.06, lean=3.5, has_cape=True)
    for i, (_, p) in enumerate(walk_poses):
        ph = math.tau * i / 6.0
        fl = math.sin(ph)
        p["wing_l"] = {"rot": (fl * 8.0, fl * 20.0, -6.0 - fl * 8.0)}
        p["wing_r"] = {"rot": (fl * 8.0, -fl * 20.0, 6.0 + fl * 8.0)}

    cast_poses = _std_cast_poses("vfx_swarm", raise_arms=True)
    wing_open = [(-10, -14), (-22, -26), (-32, -36), (14, 18), (6, 10), (0, 0)]
    for i, (_, p) in enumerate(cast_poses):
        wy, wz = wing_open[i]
        p["wing_l"] = {"rot": (8, wy, wz)}
        p["wing_r"] = {"rot": (8, -wy, -wz)}

    death_poses = _std_death_poses()
    for i, (_, p) in enumerate(death_poses):
        t = (i + 1) / 6.0
        p["wing_l"] = {"rot": (24 * t, -42 * t, 28 * t)}
        p["wing_r"] = {"rot": (24 * t, 42 * t, -28 * t)}

    act_walk = write_action_poses(arm, "Dreadlord_Walk", walk_poses, make_active=True)
    act_cast = write_action_poses(arm, "Dreadlord_Cast", cast_poses, make_active=False)
    act_death = write_action_poses(arm, "Dreadlord_Death", death_poses, make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_dreadlord.blend"))

    _render_action_strip(arm, act_walk, 144, 144, os.path.join(OUT_DIR, "boss_dreadlord_walk.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_dreadlord_cast.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_dreadlord_death.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    print(f"[Dreadlord] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 7: PIT LORD (W25 深渊领主 · 毁灭巨兽)
# 4-legged colossal centaur demon, forged black-iron armor, flaming twin-blade halberd, fel-green mane & horns
# ===========================================================================

def build_boss_pit_lord():
    t0 = time.time()
    reset_scene(samples=32, res_x=340, res_y=340)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=3.65, pitch_deg=16.0, yaw_deg=-24.0, target=(-0.06, 0.04, 1.04))
    M = _mats()

    # Custom Quadruped Centaur-Demon Armature
    pl_bones = [
        ("root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.20), None, False),
        ("pelvis", (-0.08, 0.12, 0.62), (0.04, -0.18, 0.78), "root", False),
        ("front_l", (-0.28, -0.26, 0.56), (-0.30, -0.30, 0.08), "pelvis", False),
        ("front_r", (0.34, -0.26, 0.56), (0.36, -0.30, 0.08), "pelvis", False),
        ("hind_l", (-0.48, 0.44, 0.58), (-0.52, 0.48, 0.08), "pelvis", False),
        ("hind_r", (0.14, 0.46, 0.58), (0.16, 0.50, 0.08), "pelvis", False),
        ("tail", (-0.28, 0.68, 0.72), (-0.72, 1.08, 0.96), "pelvis", False),
        ("spine", (0.06, -0.18, 0.80), (0.08, -0.20, 1.14), "pelvis", True),
        ("chest", (0.08, -0.20, 1.14), (0.08, -0.20, 1.42), "spine", True),
        ("head", (0.08, -0.24, 1.42), (0.10, -0.28, 1.94), "chest", True),
        ("arm_l", (-0.38, -0.20, 1.28), (-0.68, -0.34, 0.92), "chest", False),
        ("arm_r", (0.50, -0.20, 1.28), (0.80, -0.36, 0.92), "chest", False),
        ("vfx_cleave", (0.12, -0.20, 0.42), (0.12, -0.20, 0.92), "root", False),
    ]
    arm = create_armature("BossPitLordRig", pl_bones)

    deform = []
    # Colossal muscular 4-legged centaur lower barrel (angled slightly so all 4 legs read in 3/4 view)
    deform.append(mk_tube(
        "PL_LowerBody",
        [(-0.24, 0.52, 0.68, 0.40), (-0.06, 0.14, 0.68, 0.44), (0.06, -0.22, 0.74, 0.42)],
        segs=20, mat=M["pit_skin"],
    ))
    # Heavy forged black-iron flank armor plates & bronze waist girdle
    deform.append(mk_sphere("PL_RumpArmor", radius=0.44, segs=20, rings=14, mat=M["pit_armor"], loc=(-0.22, 0.48, 0.74), scale=(1.05, 1.08, 0.84)))
    deform.append(mk_torus("PL_WaistRing", major_r=0.44, minor_r=0.075, mat=M["pit_bronze"], loc=(0.06, -0.20, 0.86), scale=(1.10, 0.94, 1.0)))

    # 4 heavy pillar legs with iron greaves & cloven obsidian hooves
    leg_coords = [
        ("FL", -0.28, -0.28),
        ("FR", 0.34, -0.28),
        ("HL", -0.50, 0.46),
        ("HR", 0.14, 0.48),
    ]
    for tag, lx, ly in leg_coords:
        deform.append(mk_capsule(f"PL_Leg_{tag}", radius=0.145, height=0.34, segs=16, mat=M["pit_skin"], loc=(lx, ly, 0.38)))
        deform.append(mk_lathe(
            f"PL_Greave_{tag}",
            [(0.0, 0.0), (0.19, 0.0), (0.18, 0.24), (0.15, 0.30), (0.0, 0.30)],
            segs=16, mat=M["pit_armor"], loc=(lx, ly - 0.02, 0.0), oval_xy=(1.02, 1.18),
        ))
        deform.append(mk_torus(f"PL_Ankle_{tag}", major_r=0.165, minor_r=0.032, mat=M["pit_bronze"], loc=(lx, ly - 0.02, 0.24)))

    # Muscular demon upper torso + forged black-iron chestplate
    deform.append(mk_lathe(
        "PL_UpperTorso",
        [(0.0, 0.82), (0.44, 0.88), (0.50, 1.18), (0.46, 1.42), (0.0, 1.46)],
        segs=24, mat=M["pit_skin"], loc=(0.06, -0.20, 0.0), oval_xy=(1.14, 0.92), subsurf=1,
    ))
    deform.append(mk_sphere("PL_Breastplate", radius=0.48, segs=22, rings=14, mat=M["pit_armor"], loc=(0.06, -0.24, 1.24), scale=(1.14, 0.88, 0.72)))
    # Hulking muscular arms + spiked forged-iron pauldrons
    for side, ax0, ax1, ax2 in [(-1, -0.36, -0.62, -0.72), (1, 0.48, 0.74, 0.84)]:
        deform.append(mk_tube(
            f"PL_Arm_{side}",
            [(ax0, -0.20, 1.30, 0.17), (ax1, -0.28, 1.08, 0.155), (ax2, -0.38, 0.90, 0.15)],
            segs=14, mat=M["pit_skin"],
        ))
        deform.append(mk_sphere(f"PL_Paud_{side}", radius=0.27, segs=18, rings=12, mat=M["pit_armor"], loc=(ax0 + side * 0.10, -0.18, 1.38), scale=(1.14, 0.98, 0.88)))
        deform.append(mk_torus(f"PL_PaudRim_{side}", major_r=0.25, minor_r=0.045, mat=M["pit_bronze"], loc=(ax0 + side * 0.10, -0.18, 1.32), rot=(0, side * 0.35, 0)))

    # Sweeping demon tail
    deform.append(mk_tube(
        "PL_Tail",
        [(-0.28, 0.66, 0.72, 0.14), (-0.52, 0.86, 0.82, 0.10), (-0.74, 1.02, 0.96, 0.06)],
        segs=12, mat=M["pit_skin"],
    ))
    body_mesh = join_meshes(deform, "PL_BodyMesh")

    # Iconic Pit Lord Head: wide horned jaw, upward tusks, glowing fel eyes, curved bull horns & blazing green-fire mane!
    hc = (0.08, -0.26, 1.66)
    hr = 0.38
    head_parts = [
        mk_sphere("PL_Head", radius=hr, segs=26, rings=18, mat=M["pit_skin"], loc=hc, scale=(1.10, 0.98, 0.94)),
        mk_rounded_box("PL_Jaw", size=(0.44, 0.34, 0.22), mat=M["pit_skin"], loc=(hc[0], hc[1] - 0.14, hc[2] - 0.18), bevel=0.06),
        mk_sphere("PL_Mouth", radius=0.16, segs=14, rings=10, mat=M["mouth_dark"], loc=(hc[0], hc[1] - 0.34, hc[2] - 0.18), scale=(1.28, 0.42, 0.48)),
    ]
    for side in (-1, 1):
        # Huge curved bull-demon horns with bronze bands
        head_parts.append(mk_tube(
            f"PL_Horn_{side}",
            [
                (hc[0] + side * 0.24, hc[1] + 0.02, hc[2] + 0.22, 0.11),
                (hc[0] + side * 0.56, hc[1] - 0.04, hc[2] + 0.34, 0.085),
                (hc[0] + side * 0.66, hc[1] - 0.22, hc[2] + 0.66, 0.045),
                (hc[0] + side * 0.52, hc[1] - 0.34, hc[2] + 0.84, 0.014),
            ],
            segs=10, mat=M["obsidian"],
        ))
        head_parts.append(mk_torus(f"PL_HornBand_{side}", major_r=0.095, minor_r=0.028, mat=M["pit_bronze"], loc=(hc[0] + side * 0.42, hc[1], hc[2] + 0.28), rot=(0, math.radians(side * 65), 0)))
        # Fierce upward demon tusks
        head_parts.append(mk_tube(
            f"PL_Tusk_{side}",
            [(hc[0] + side * 0.17, hc[1] - 0.32, hc[2] - 0.24, 0.048), (hc[0] + side * 0.22, hc[1] - 0.46, hc[2] - 0.04, 0.01)],
            segs=8, mat=M["tooth"],
        ))
    # Blazing green fel-fire mane spikes sweeping over crown and neck!
    for mi, (mx, my, mz, tx, ty, tz, r0) in enumerate([
        (0.0, 0.06, 0.32, 0.0, 0.22, 0.78, 0.115),
        (-0.14, 0.10, 0.28, -0.26, 0.28, 0.68, 0.095),
        (0.14, 0.10, 0.28, 0.26, 0.28, 0.68, 0.095),
        (0.0, 0.22, 0.12, -0.06, 0.46, 0.52, 0.11),
        (-0.18, 0.24, 0.04, -0.36, 0.46, 0.38, 0.088),
        (0.18, 0.24, 0.04, 0.34, 0.46, 0.38, 0.088),
    ]):
        head_parts.append(mk_tube(
            f"PL_ManeFlame_{mi}",
            [(hc[0] + mx, hc[1] + my, hc[2] + mz, r0), (hc[0] + tx, hc[1] + ty, hc[2] + tz, 0.015)],
            segs=8, mat=M["glow_fel"],
        ))
    head_parts.extend(mk_chibi_eyes(
        "PL", hc, hr, eye_sep=0.145, eye_z_off=0.02, eye_scale=1.08,
        iris_mat=M["glow_fel"], white_mat=M["glow_fel"], pupil_mat=None,
        shine_mat=M["shine"], brow_mat=M["obsidian"], brow_angle=0.40, glow_only=True,
    ))

    # Chest furnace buckle, pauldron spikes & back mane ridge
    chest_parts = [
        mk_sphere("PL_BeltFelOrb", radius=0.12, segs=16, rings=12, mat=M["glow_fel"], loc=(0.06, -0.64, 0.86)),
        mk_torus("PL_BeltOrbRim", major_r=0.13, minor_r=0.032, mat=M["pit_bronze"], loc=(0.06, -0.60, 0.86), rot=(math.radians(90), 0, 0)),
        mk_tube("PL_PaudSpL", [(-0.56, -0.18, 1.54, 0.07), (-0.78, -0.16, 1.88, 0.014)], segs=8, mat=M["steel"]),
        mk_tube("PL_PaudSpR", [(0.68, -0.18, 1.54, 0.07), (0.90, -0.16, 1.88, 0.014)], segs=8, mat=M["steel"]),
        mk_crystal("PL_BackFlame1", radius=0.12, height=0.44, segs=4, mat=M["glow_fel"], loc=(-0.04, 0.24, 1.38), rot=(-0.35, 0, 0)),
        mk_crystal("PL_BackFlame2", radius=0.10, height=0.38, segs=4, mat=M["glow_fel"], loc=(-0.16, 0.44, 1.18), rot=(-0.45, 0, 0)),
    ]

    # Blazing fel-fire tail tuft (`tail`)
    tail_parts = [
        mk_crystal("PL_TailFlame1", radius=0.13, height=0.38, segs=4, mat=M["glow_fel"], loc=(-0.78, 1.06, 1.02), rot=(0.2, -0.5, 0)),
        mk_sphere("PL_TailFlame2", radius=0.11, segs=12, rings=8, mat=M["glow_fel"], loc=(-0.74, 1.02, 0.96)),
    ]

    # Left Hand: Spiked Black-Iron War Gauntlet (`arm_l`)
    arm_l_parts = [
        mk_sphere("PL_GauntL", radius=0.22, segs=16, rings=12, mat=M["pit_armor"], loc=(-0.76, -0.40, 0.86)),
        mk_tube("PL_GauntSp1", [(-0.90, -0.40, 0.96, 0.055), (-1.12, -0.44, 1.12, 0.01)], segs=8, mat=M["pit_bronze"]),
        mk_tube("PL_GauntSp2", [(-0.82, -0.48, 0.82, 0.050), (-1.02, -0.62, 0.80, 0.01)], segs=8, mat=M["pit_bronze"]),
    ]

    # Right Hand: Colossal Flaming Double-Bladed War Halberd / Glaive (`arm_r`)
    arm_r_parts = [
        mk_sphere("PL_GauntR", radius=0.21, segs=16, rings=12, mat=M["pit_armor"], loc=(0.86, -0.40, 0.88)),
        # Thick angled iron polearm haft spanning diagonally across front-right
        mk_tube("PL_GlaiveHaft", [(0.42, -0.34, 0.16, 0.055), (0.86, -0.40, 0.88, 0.058), (1.30, -0.46, 1.66, 0.055)], segs=12, mat=M["pit_armor"]),
        mk_torus("PL_GlaiveRing1", major_r=0.075, minor_r=0.025, mat=M["pit_bronze"], loc=(1.18, -0.44, 1.44), rot=(0, math.radians(30), 0)),
        mk_torus("PL_GlaiveRing2", major_r=0.075, minor_r=0.025, mat=M["pit_bronze"], loc=(0.54, -0.36, 0.38), rot=(0, math.radians(30), 0)),
        # Upper huge flaming crescent halberd blade
        mk_blade("PL_BladeTopA", length=0.78, base_w=0.24, mid_w=0.34, thick=0.07, curve_x=0.22, mat=M["steel"], loc=(1.22, -0.46, 1.48), rot=(0, math.radians(28), 0)),
        mk_blade("PL_BladeTopFlame", length=0.84, base_w=0.14, mid_w=0.22, thick=0.048, curve_x=0.28, mat=M["glow_magma"], loc=(1.30, -0.48, 1.50), rot=(0, math.radians(28), 0)),
        mk_blade("PL_BladeTopBack", length=0.46, base_w=0.16, mid_w=0.20, thick=0.06, curve_x=-0.16, mat=M["glow_orange"], loc=(1.14, -0.44, 1.56), rot=(0, math.radians(-12), 0)),
        # Lower huge flaming twin-end halberd blade
        mk_blade("PL_BladeBotA", length=0.66, base_w=0.22, mid_w=0.30, thick=0.065, curve_x=0.18, mat=M["steel"], loc=(0.50, -0.36, 0.34), rot=(0, math.radians(208), 0)),
        mk_blade("PL_BladeBotFlame", length=0.72, base_w=0.13, mid_w=0.20, thick=0.045, curve_x=0.24, mat=M["glow_magma"], loc=(0.44, -0.38, 0.32), rot=(0, math.radians(208), 0)),
    ]

    # Fiery Fel-Flame Ground Shockwave + Overhead Burst VFX for Cast (never blocks face!)
    vfx_parts = [
        mk_torus("PL_CleaveArc1", major_r=0.98, minor_r=0.068, mat=M["glow_magma"], loc=(0.12, -0.20, 0.28), rot=(0, 0, 0)),
        mk_torus("PL_CleaveArc2", major_r=0.72, minor_r=0.052, mat=M["glow_fel"], loc=(0.12, -0.20, 0.42), rot=(0, 0, 0)),
        mk_crystal("PL_FlameBurst1", radius=0.16, height=0.50, segs=4, mat=M["glow_fel"], loc=(-0.72, -0.45, 0.65), rot=(0, -0.3, 0)),
        mk_crystal("PL_FlameBurst2", radius=0.16, height=0.50, segs=4, mat=M["glow_magma"], loc=(0.94, -0.45, 0.65), rot=(0, 0.3, 0)),
        mk_crystal("PL_FlameBurst3", radius=0.15, height=0.46, segs=4, mat=M["glow_magma"], loc=(0.12, -0.95, 0.55), rot=(0.25, 0, 0)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {
        "head": head_parts, "chest": chest_parts, "tail": tail_parts,
        "arm_l": arm_l_parts, "arm_r": arm_r_parts, "vfx_cleave": vfx_parts,
    })
    print(f"[PitLord] skin QA: unweighted={qa['bind']['meshes']['PL_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.52, 0.38, 0.44), rim=0.24, spec=0.0, line_radius=0.0085)

    # Heavy 4-legged centaur march cycle (diagonal leg pairs)
    walk_poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        sw = math.sin(ph)
        cw = math.cos(ph)
        up = abs(sw) * 0.055
        walk_poses.append((i + 1, {
            "pelvis": {"loc": (cw * 0.02, 0, up), "rot": (2.5 + cw * 2.5, cw * 3.5, sw * 5.0)},
            "chest": {"rot": (3.0 - cw * 2.0, -cw * 3.0, -sw * 6.0)},
            "head": {"rot": (-2.0, cw * 2.0, sw * 4.0)},
            "front_l": {"rot": (sw * 24.0, 0, 0)},
            "hind_r": {"rot": (sw * 22.0, 0, 0)},
            "front_r": {"rot": (-sw * 24.0, 0, 0)},
            "hind_l": {"rot": (-sw * 22.0, 0, 0)},
            "arm_l": {"rot": (-sw * 18.0, 0, -6.0)},
            "arm_r": {"rot": (sw * 18.0, 0, 6.0)},
            "tail": {"rot": (cw * 10.0, 0, sw * 16.0)},
        }))

    # Rearing Centaur Slam / Fel-Flame Cleave Cast
    cast_poses = [
        (1, {"pelvis": {"loc": (0, 0, -0.02), "rot": (4, 0, 0)}, "arm_r": {"rot": (-18, 0, 8)}, "arm_l": {"rot": (-16, 0, -8)}, "vfx_cleave": {"scale": (0.05, 0.05, 0.05)}}),
        (2, {"pelvis": {"loc": (0, 0, 0.12), "rot": (-14, 0, 0)}, "front_l": {"rot": (-34, 0, 0)}, "front_r": {"rot": (-34, 0, 0)}, "arm_r": {"rot": (-56, -10, 14)}, "arm_l": {"rot": (-48, 10, -14)}, "vfx_cleave": {"scale": (0.55, 0.55, 0.55), "rot": (0, 20, 0)}}),
        (3, {"pelvis": {"loc": (0, 0, 0.20), "rot": (-20, 0, 0)}, "front_l": {"rot": (-46, 0, 0)}, "front_r": {"rot": (-46, 0, 0)}, "head": {"rot": (-10, 0, 0)}, "arm_r": {"rot": (-74, -14, 18)}, "arm_l": {"rot": (-64, 14, -18)}, "vfx_cleave": {"scale": (1.10, 1.10, 1.10), "rot": (0, 50, 0)}}),
        (4, {"pelvis": {"loc": (0, 0, 0.02), "rot": (8, 0, 0)}, "front_l": {"rot": (10, 0, 0)}, "front_r": {"rot": (10, 0, 0)}, "chest": {"rot": (10, 0, 0)}, "arm_r": {"rot": (24, 10, -14)}, "arm_l": {"rot": (-28, -10, 12)}, "vfx_cleave": {"scale": (1.28, 1.28, 1.28), "rot": (0, 85, 0)}}),
        (5, {"pelvis": {"loc": (0, 0, 0.0), "rot": (4, 0, 0)}, "arm_r": {"rot": (10, 4, -6)}, "arm_l": {"rot": (-14, 0, 6)}, "vfx_cleave": {"scale": (0.85, 0.85, 0.85), "rot": (0, 115, 0)}}),
        (6, {"pelvis": {"loc": (0, 0, 0.0), "rot": (0, 0, 0)}, "arm_r": {"rot": (0, 0, 0)}, "arm_l": {"rot": (0, 0, 0)}, "vfx_cleave": {"scale": (0.10, 0.10, 0.10)}}),
    ]

    # Colossal Centaur Collapse Death
    death_poses = [
        (1, {"pelvis": {"loc": (0, 0, 0.04), "rot": (-10, 8, 4)}, "chest": {"rot": (-8, 6, 6)}, "arm_l": {"rot": (-28, 0, -22)}, "arm_r": {"rot": (-30, 0, 22)}}),
        (2, {"pelvis": {"loc": (0, 0.06, -0.08), "rot": (-22, 22, 8)}, "front_l": {"rot": (28, 0, 0)}, "front_r": {"rot": (22, 0, 0)}, "arm_l": {"rot": (-44, 0, -32)}, "arm_r": {"rot": (-40, 0, 32)}}),
        (3, {"pelvis": {"loc": (0, 0.14, -0.22), "rot": (-38, 42, 10)}, "front_l": {"rot": (44, 0, 0)}, "hind_l": {"rot": (30, 0, 0)}, "arm_l": {"rot": (-52, 0, -40)}, "arm_r": {"rot": (-48, 0, 42)}}),
        (4, {"pelvis": {"loc": (0, 0.22, -0.36), "rot": (-56, 62, 10)}, "front_l": {"rot": (54, 0, 0)}, "front_r": {"rot": (46, 0, 0)}, "hind_l": {"rot": (44, 0, 0)}, "hind_r": {"rot": (38, 0, 0)}, "arm_l": {"rot": (-44, 0, -46)}, "arm_r": {"rot": (-36, 0, 48)}}),
        (5, {"pelvis": {"loc": (0, 0.28, -0.44), "rot": (-68, 76, 8)}, "front_l": {"rot": (60, 0, 0)}, "front_r": {"rot": (54, 0, 0)}, "hind_l": {"rot": (52, 0, 0)}, "hind_r": {"rot": (46, 0, 0)}, "arm_l": {"rot": (-34, 0, -52)}, "arm_r": {"rot": (-28, 0, 54)}}),
        (6, {"pelvis": {"loc": (0, 0.30, -0.46), "rot": (-72, 82, 6), "scale": (0.94, 0.94, 0.94)}, "front_l": {"rot": (62, 0, 0)}, "front_r": {"rot": (56, 0, 0)}, "hind_l": {"rot": (54, 0, 0)}, "hind_r": {"rot": (48, 0, 0)}, "arm_l": {"rot": (-30, 0, -56)}, "arm_r": {"rot": (-24, 0, 56)}}),
    ]

    act_walk = write_action_poses(arm, "PitLord_Walk", walk_poses, make_active=True)
    act_cast = write_action_poses(arm, "PitLord_Cast", cast_poses, make_active=False)
    act_death = write_action_poses(arm, "PitLord_Death", death_poses, make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_pit_lord.blend"))

    _render_action_strip(arm, act_walk, 144, 144, os.path.join(OUT_DIR, "boss_pit_lord_walk.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_pit_lord_cast.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_pit_lord_death.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    print(f"[PitLord] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 8: MAGMA TITAN (W30 熔核领主 · 炎魔泰坦)
# Obsidian & blazing molten lava-cracked flame giant, erupting back magma spikes, colossal molten warhammer
# ===========================================================================

def build_boss_magma_titan():
    t0 = time.time()
    reset_scene(samples=32, res_x=340, res_y=340)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=3.45, pitch_deg=15.0, yaw_deg=-22.0, target=(0.06, 0.0, 1.04))
    M = _mats()

    arm = create_armature("BossMagmaTitanRig", _biped_bones(scale=1.08, extra=[
        ("vfx_erupt", (0.10, -0.15, 0.25), (0.10, -0.15, 0.75), "root", False),
    ]))

    deform = []
    # Volcanic obsidian pillar legs (glowing ankle lava rings bound separately to keep unlit emission!)
    for side in (-1, 1):
        deform.append(mk_lathe(
            f"MT_Leg_{side}",
            [(0.0, 0.0), (0.25, 0.0), (0.23, 0.44), (0.20, 0.58), (0.0, 0.58)],
            segs=18, mat=M["magma_rock"], loc=(side * 0.28, 0.0, 0.0), oval_xy=(1.02, 1.16),
        ))
    leg_l_lava = [mk_torus("MT_AnkleLava_L", major_r=0.235, minor_r=0.040, mat=M["glow_magma"], loc=(-0.28, 0.0, 0.24), scale=(1.0, 1.12, 1.0))]
    leg_r_lava = [mk_torus("MT_AnkleLava_R", major_r=0.235, minor_r=0.040, mat=M["glow_magma"], loc=(0.28, 0.0, 0.24), scale=(1.0, 1.12, 1.0))]
    # Hulking volcanic obsidian torso with recessed molten furnace belly
    deform.append(mk_lathe(
        "MT_Torso",
        [(0.0, 0.44), (0.48, 0.52), (0.58, 0.86), (0.64, 1.18), (0.52, 1.38), (0.0, 1.42)],
        segs=24, mat=M["magma_rock"], loc=(0.0, 0.0, 0.0), oval_xy=(1.14, 0.94), subsurf=1,
    ))
    deform.append(mk_torus("MT_WaistBand", major_r=0.52, minor_r=0.068, mat=M["pit_bronze"], loc=(0.0, 0.0, 0.62), scale=(1.12, 0.94, 1.0)))
    # Giant volcanic boulder shoulders & forearms
    for side in (-1, 1):
        deform.append(mk_sphere(f"MT_Shoulder_{side}", radius=0.32, segs=20, rings=14, mat=M["magma_rock"], loc=(side * 0.64, 0.0, 1.24), scale=(1.12, 0.96, 1.02)))
        deform.append(mk_capsule(f"MT_Arm_{side}", radius=0.185, height=0.32, segs=16, mat=M["magma_rock"], loc=(side * 0.74, -0.10, 0.90), rot=(0.2, side * 0.22, 0)))
        deform.append(mk_sphere(f"MT_Fist_{side}", radius=0.25, segs=18, rings=14, mat=M["magma_rock"], loc=(side * 0.80, -0.24, 0.62)))
    body_mesh = join_meshes(deform, "MT_BodyMesh")

    # Angular Volcanic Crowned Head: obsidian helm-crag + fiery caldera crown + blazing amber eyes & molten jaw
    hc = (0.0, -0.06, 1.60)
    hr = 0.38
    head_parts = [
        mk_rounded_box("MT_Head", size=(0.68, 0.62, 0.62), mat=M["magma_rock"], loc=hc, bevel=0.11),
        # Blazing molten caldera flame crown
        mk_crystal("MT_CrownC", radius=0.13, height=0.54, segs=5, mat=M["glow_magma"], loc=(0.0, hc[1] + 0.02, hc[2] + 0.48)),
        mk_crystal("MT_CrownL", radius=0.10, height=0.42, segs=5, mat=M["glow_amber"], loc=(-0.22, hc[1] + 0.04, hc[2] + 0.42), rot=(0, -0.28, 0)),
        mk_crystal("MT_CrownR", radius=0.10, height=0.42, segs=5, mat=M["glow_amber"], loc=(0.22, hc[1] + 0.04, hc[2] + 0.42), rot=(0, 0.28, 0)),
        # Curved obsidian volcanic horns flanking the caldera
        mk_tube("MT_HornL", [(-0.28, hc[1], hc[2] + 0.22, 0.10), (-0.54, hc[1] + 0.08, hc[2] + 0.54, 0.02)], segs=10, mat=M["magma_rock"]),
        mk_tube("MT_HornR", [(0.28, hc[1], hc[2] + 0.22, 0.10), (0.54, hc[1] + 0.08, hc[2] + 0.54, 0.02)], segs=10, mat=M["magma_rock"]),
        # Glowing molten furnace mouth grille
        mk_tube("MT_LavaMouth", [(-0.20, hc[1] - 0.32, hc[2] - 0.14, 0.042), (0.0, hc[1] - 0.35, hc[2] - 0.17, 0.046), (0.20, hc[1] - 0.32, hc[2] - 0.14, 0.042)], segs=8, mat=M["glow_magma"]),
        mk_tube("MT_ForeheadCrack", [(0.0, hc[1] - 0.32, hc[2] + 0.28, 0.028), (0.0, hc[1] - 0.33, hc[2] + 0.10, 0.022)], segs=8, mat=M["glow_amber"]),
    ]
    head_parts.extend(mk_chibi_eyes(
        "MT", hc, hr, eye_sep=0.145, eye_z_off=0.03, eye_scale=1.10,
        iris_mat=M["glow_amber"], white_mat=M["glow_amber"], pupil_mat=None,
        shine_mat=M["shine"], brow_mat=M["obsidian"], brow_angle=0.38, glow_only=True,
    ))

    # Molten Chest Furnace Core, Lava Fissure Veins & Erupting Back Magma Spikes (`chest`)
    chest_parts = [
        mk_sphere("MT_FurnaceCore", radius=0.25, segs=18, rings=12, mat=M["glow_magma"], loc=(0.0, -0.52, 1.04), scale=(1.15, 0.52, 1.12)),
        mk_torus("MT_FurnaceRim", major_r=0.26, minor_r=0.055, mat=M["magma_rock"], loc=(0.0, -0.49, 1.04), rot=(math.radians(90), 0, 0)),
        # Glowing lava fissures radiating across chest & belly
        mk_tube("MT_CrackUL", [(-0.18, -0.52, 1.18, 0.036), (-0.42, -0.46, 1.32, 0.024)], segs=8, mat=M["glow_magma"]),
        mk_tube("MT_CrackUR", [(0.18, -0.52, 1.18, 0.036), (0.42, -0.46, 1.32, 0.024)], segs=8, mat=M["glow_magma"]),
        mk_tube("MT_CrackDL", [(-0.16, -0.54, 0.90, 0.036), (-0.38, -0.50, 0.72, 0.024)], segs=8, mat=M["glow_amber"]),
        mk_tube("MT_CrackDR", [(0.16, -0.54, 0.90, 0.036), (0.38, -0.50, 0.72, 0.024)], segs=8, mat=M["glow_amber"]),
        # Giant erupting magma crystal spikes along upper back!
        mk_crystal("MT_BackSp1", radius=0.15, height=0.66, segs=5, mat=M["glow_magma"], loc=(-0.44, 0.28, 1.62), rot=(-0.22, -0.35, 0)),
        mk_crystal("MT_BackSp2", radius=0.16, height=0.74, segs=5, mat=M["glow_amber"], loc=(0.0, 0.34, 1.72), rot=(-0.28, 0.0, 0)),
        mk_crystal("MT_BackSp3", radius=0.15, height=0.66, segs=5, mat=M["glow_magma"], loc=(0.44, 0.28, 1.62), rot=(-0.22, 0.35, 0)),
        mk_crystal("MT_BackSp4", radius=0.12, height=0.48, segs=5, mat=M["glow_magma"], loc=(-0.64, 0.22, 1.46), rot=(-0.15, -0.52, 0)),
        mk_crystal("MT_BackSp5", radius=0.12, height=0.48, segs=5, mat=M["glow_magma"], loc=(0.64, 0.22, 1.46), rot=(-0.15, 0.52, 0)),
    ]

    # Left Arm: Glowing Lava Fist & Shoulder Spike (`arm_l`)
    arm_l_parts = [
        mk_crystal("MT_ShSpL", radius=0.13, height=0.46, segs=5, mat=M["glow_magma"], loc=(-0.78, 0.02, 1.56), rot=(0, -0.32, 0)),
        mk_tube("MT_FistLavaL1", [(-0.96, -0.34, 0.68, 0.036), (-0.70, -0.46, 0.56, 0.036)], segs=8, mat=M["glow_magma"]),
        mk_sphere("MT_FistOrbL", radius=0.11, segs=14, rings=10, mat=M["glow_amber"], loc=(-0.84, -0.44, 0.62)),
    ]

    # Right Arm: Colossal Molten Warhammer (`arm_r`)
    arm_r_parts = [
        mk_crystal("MT_ShSpR", radius=0.13, height=0.46, segs=5, mat=M["glow_magma"], loc=(0.78, 0.02, 1.56), rot=(0, 0.32, 0)),
        # Thick obsidian-iron hammer haft
        mk_tube("MT_HamHaft", [(0.62, -0.22, 0.24, 0.062), (0.86, -0.26, 0.72, 0.066), (1.16, -0.32, 1.48, 0.068)], segs=12, mat=M["dark_iron"]),
        mk_sphere("MT_HamPommel", radius=0.10, segs=12, rings=8, mat=M["glow_magma"], loc=(0.60, -0.22, 0.20)),
        # Gigantic obsidian & molten-banded warhammer head!
        mk_rounded_box("MT_HamHead", size=(0.82, 0.46, 0.52), mat=M["magma_rock"], loc=(1.18, -0.32, 1.56), rot=(0, math.radians(22), 0), bevel=0.06),
        mk_rounded_box("MT_HamLavaCore", size=(0.86, 0.48, 0.14), mat=M["glow_magma"], loc=(1.18, -0.32, 1.56), rot=(0, math.radians(22), 0), bevel=0.02),
        mk_crystal("MT_HamFaceL", radius=0.18, height=0.28, segs=4, mat=M["glow_amber"], loc=(0.76, -0.32, 1.72), rot=(0, math.radians(-68), 0)),
        mk_crystal("MT_HamFaceR", radius=0.18, height=0.28, segs=4, mat=M["glow_amber"], loc=(1.58, -0.32, 1.40), rot=(0, math.radians(112), 0)),
        mk_crystal("MT_HamTopSp", radius=0.14, height=0.38, segs=4, mat=M["glow_magma"], loc=(1.28, -0.32, 1.92), rot=(0, math.radians(22), 0)),
    ]

    # Volcanic Ground Lava Eruption Ring & Magma Geysers VFX for Cast (cleanly framing slam!)
    vfx_parts = [
        mk_torus("MT_EruptRing", major_r=0.98, minor_r=0.072, mat=M["glow_magma"], loc=(0.10, -0.15, 0.24), rot=(0, 0, 0)),
        mk_torus("MT_EruptInner", major_r=0.68, minor_r=0.052, mat=M["glow_amber"], loc=(0.10, -0.15, 0.34), rot=(0, 0, 0)),
        mk_crystal("MT_EruptSp1", radius=0.16, height=0.58, segs=5, mat=M["glow_amber"], loc=(-0.78, -0.35, 0.62), rot=(0, -0.25, 0)),
        mk_crystal("MT_EruptSp2", radius=0.16, height=0.58, segs=5, mat=M["glow_magma"], loc=(0.94, -0.35, 0.62), rot=(0, 0.25, 0)),
        mk_crystal("MT_EruptSp3", radius=0.15, height=0.50, segs=5, mat=M["glow_magma"], loc=(0.10, -0.92, 0.52), rot=(0.25, 0, 0)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {
        "head": head_parts, "chest": chest_parts,
        "leg_l": leg_l_lava, "leg_r": leg_r_lava,
        "arm_l": arm_l_parts, "arm_r": arm_r_parts, "vfx_erupt": vfx_parts,
    })
    print(f"[MagmaTitan] skin QA: unweighted={qa['bind']['meshes']['MT_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.48, 0.34, 0.42), rim=0.26, spec=0.0, line_radius=0.0088)

    # Heavy volcanic stride
    walk_poses = _std_walk_poses(amp=0.82, bob=0.045, lean=4.0)
    # Dramatic overhead hammer slam cast
    cast_poses = [
        (1, {"pelvis": {"loc": (0, 0, -0.02), "rot": (4, 0, 0)}, "arm_r": {"rot": (-22, 0, 10)}, "arm_l": {"rot": (-18, 0, -10)}, "vfx_erupt": {"scale": (0.05, 0.05, 0.05)}}),
        (2, {"pelvis": {"loc": (0, 0, 0.06), "rot": (-6, 0, 0)}, "chest": {"rot": (-8, 0, 0)}, "arm_r": {"rot": (-68, -12, 16)}, "arm_l": {"rot": (-54, 12, -16)}, "vfx_erupt": {"scale": (0.55, 0.55, 0.55), "rot": (0, 20, 0)}}),
        (3, {"pelvis": {"loc": (0, 0, 0.12), "rot": (-10, 0, 0)}, "chest": {"rot": (-10, 0, 0)}, "head": {"rot": (-8, 0, 0)}, "arm_r": {"rot": (-84, -14, 18)}, "arm_l": {"rot": (-68, 14, -18)}, "vfx_erupt": {"scale": (1.05, 1.05, 1.05), "rot": (0, 50, 0)}}),
        (4, {"pelvis": {"loc": (0, 0, -0.04), "rot": (12, 0, 0)}, "chest": {"rot": (14, 0, 0)}, "arm_r": {"rot": (34, 12, -16)}, "arm_l": {"rot": (-22, -10, 12)}, "vfx_erupt": {"scale": (1.30, 1.30, 1.30), "rot": (0, 85, 0)}}),
        (5, {"pelvis": {"loc": (0, 0, -0.02), "rot": (6, 0, 0)}, "chest": {"rot": (6, 0, 0)}, "arm_r": {"rot": (16, 6, -8)}, "arm_l": {"rot": (-12, 0, 6)}, "vfx_erupt": {"scale": (0.88, 0.88, 0.88), "rot": (0, 120, 0)}}),
        (6, {"pelvis": {"loc": (0, 0, 0.0), "rot": (0, 0, 0)}, "arm_r": {"rot": (0, 0, 0)}, "arm_l": {"rot": (0, 0, 0)}, "vfx_erupt": {"scale": (0.12, 0.12, 0.12)}}),
    ]
    death_poses = _std_death_poses()

    act_walk = write_action_poses(arm, "MagmaTitan_Walk", walk_poses, make_active=True)
    act_cast = write_action_poses(arm, "MagmaTitan_Cast", cast_poses, make_active=False)
    act_death = write_action_poses(arm, "MagmaTitan_Death", death_poses, make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_magma_titan.blend"))

    _render_action_strip(arm, act_walk, 144, 144, os.path.join(OUT_DIR, "boss_magma_titan_walk.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_magma_titan_cast.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_magma_titan_death.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    print(f"[MagmaTitan] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 9: VOID REAPER (W35 虚空收割者 · 星界裁决, Flying/Floating)
# Floating dark-violet astral armor, twin rotating star-orbit rings, twin curved void scythes, starlight tail-flame
# ===========================================================================

def build_boss_void_reaper():
    t0 = time.time()
    reset_scene(samples=32, res_x=340, res_y=340)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=3.85, pitch_deg=15.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.18))
    M = _mats()

    vr_bones = [
        ("root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.22), None, False),
        ("pelvis", (0.0, 0.0, 0.62), (0.0, 0.0, 0.88), "root", False),
        ("spine", (0.0, 0.0, 0.88), (0.0, 0.0, 1.14), "pelvis", True),
        ("chest", (0.0, 0.0, 1.14), (0.0, 0.0, 1.40), "spine", True),
        ("head", (0.0, 0.0, 1.40), (0.0, 0.0, 1.92), "chest", True),
        ("arm_l", (-0.42, 0.0, 1.24), (-0.74, -0.14, 0.94), "chest", False),
        ("arm_r", (0.42, 0.0, 1.24), (0.74, -0.14, 0.94), "chest", False),
        ("tail", (0.0, 0.04, 0.62), (-0.24, 0.22, 0.08), "pelvis", False),
        ("orbit_a", (0.0, 0.30, 1.32), (0.0, 0.70, 1.32), "chest", False),
        ("orbit_b", (0.0, 0.30, 1.32), (0.0, 0.70, 1.32), "chest", False),
        ("vfx_eclipse", (0.0, -0.20, 2.22), (0.0, 0.20, 2.22), "chest", False),
    ]
    arm = create_armature("BossVoidReaperRig", vr_bones)

    # Keep glowing starlight tail-flame as separate unlit meshes bound to `tail` so toon_setup preserves vivid violet/blue emission!
    tail_parts = [
        mk_tube(
            "VR_StarTailCore",
            [(0.0, 0.0, 0.72, 0.30), (-0.06, 0.06, 0.44, 0.22), (-0.18, 0.14, 0.22, 0.12), (-0.36, 0.22, 0.08, 0.025)],
            segs=18, mat=M["glow_void"],
        ),
        mk_tube(
            "VR_StarTailWispL",
            [(-0.18, 0.04, 0.64, 0.11), (-0.32, 0.12, 0.36, 0.07), (-0.48, 0.18, 0.18, 0.015)],
            segs=10, mat=M["glow_star"],
        ),
        mk_tube(
            "VR_StarTailWispR",
            [(0.18, 0.04, 0.64, 0.11), (0.14, 0.12, 0.34, 0.07), (0.02, 0.18, 0.14, 0.015)],
            segs=10, mat=M["glow_star"],
        ),
    ]
    deform = []
    # Sleek floating dark-violet astral plate cuirass & armored skirt plates
    deform.append(mk_lathe(
        "VR_ArmorTorso",
        [(0.0, 0.62), (0.32, 0.68), (0.34, 0.92), (0.44, 1.20), (0.38, 1.36), (0.0, 1.40)],
        segs=24, mat=M["void_armor"], loc=(0.0, 0.0, 0.0), oval_xy=(1.10, 0.92), subsurf=1,
    ))
    deform.append(mk_torus("VR_WaistTrim", major_r=0.35, minor_r=0.055, mat=M["void_trim"], loc=(0.0, 0.0, 0.80), scale=(1.08, 0.92, 1.0)))
    # Astral armored arms & flared crescent silver-violet pauldrons
    for side in (-1, 1):
        deform.append(mk_tube(
            f"VR_Arm_{side}",
            [(side * 0.40, 0.0, 1.24, 0.125), (side * 0.62, -0.10, 1.06, 0.115), (side * 0.74, -0.20, 0.92, 0.11)],
            segs=14, mat=M["void_armor"],
        ))
        deform.append(mk_sphere(f"VR_Paud_{side}", radius=0.24, segs=18, rings=12, mat=M["void_armor"], loc=(side * 0.48, 0.0, 1.30), scale=(1.22, 0.94, 0.78)))
        deform.append(mk_torus(f"VR_PaudRim_{side}", major_r=0.23, minor_r=0.038, mat=M["void_trim"], loc=(side * 0.50, 0.0, 1.28), rot=(0, side * 0.42, 0)))
    body_mesh = join_meshes(deform, "VR_BodyMesh")

    # Astral Executioner Helm: shadowy void visage, glowing violet-star eyes, silver crescent crown!
    hc = (0.0, -0.02, 1.66)
    hr = 0.37
    head_parts = [
        mk_sphere("VR_FaceVoid", radius=hr * 0.92, segs=24, rings=16, mat=M["hood_shadow"], loc=hc),
        mk_lathe(
            "VR_HelmShell",
            [(0.32, -0.22), (0.42, -0.06), (0.42, 0.22), (0.34, 0.36), (0.0, 0.40)],
            segs=24, mat=M["void_armor"], loc=(0.0, 0.05, hc[2]), oval_xy=(1.08, 1.04),
        ),
        mk_torus("VR_HelmTrim", major_r=0.40, minor_r=0.048, mat=M["void_trim"], loc=(0.0, 0.0, hc[2] + 0.22), scale=(1.06, 0.98, 1.0)),
        # Twin sweeping astral crescent horns + central star diamond
        mk_tube("VR_CrestL", [(-0.22, 0.0, hc[2] + 0.28, 0.08), (-0.48, 0.06, hc[2] + 0.56, 0.055), (-0.34, 0.02, hc[2] + 0.84, 0.012)], segs=10, mat=M["void_trim"]),
        mk_tube("VR_CrestR", [(0.22, 0.0, hc[2] + 0.28, 0.08), (0.48, 0.06, hc[2] + 0.56, 0.055), (0.34, 0.02, hc[2] + 0.84, 0.012)], segs=10, mat=M["void_trim"]),
        mk_crystal("VR_CrownStar", radius=0.10, height=0.30, segs=4, mat=M["glow_star"], loc=(0.0, -0.36, hc[2] + 0.38)),
    ]
    head_parts.extend(mk_chibi_eyes(
        "VR", hc, hr, eye_sep=0.135, eye_z_off=0.00, eye_scale=1.10,
        iris_mat=M["glow_void"], white_mat=M["glow_void"], pupil_mat=None,
        shine_mat=M["shine"], brow_mat=M["void_trim"], brow_angle=0.34, glow_only=True,
    ))

    # Cosmic singularity crystal in chest (`chest`)
    chest_parts = [
        mk_crystal("VR_ChestCore", radius=0.15, height=0.34, segs=6, mat=M["glow_void"], loc=(0.0, -0.44, 1.12)),
        mk_torus("VR_ChestRing", major_r=0.18, minor_r=0.028, mat=M["glow_star"], loc=(0.0, -0.42, 1.12), rot=(math.radians(90), 0, 0)),
        mk_sphere("VR_BeltStar", radius=0.095, segs=14, rings=10, mat=M["glow_star"], loc=(0.0, -0.36, 0.80)),
    ]

    # Twin Rotating Star-Orbit Rings behind shoulders (`orbit_a`, `orbit_b`, spinning cleanly in-plane without crossing face!)
    orbit_a_parts = [
        mk_torus("VR_OrbitRingA", major_r=0.96, minor_r=0.044, major_s=36, minor_s=12, mat=M["glow_star"], loc=(0.0, 0.30, 1.32), rot=(math.radians(82), math.radians(14), 0)),
    ]
    orbit_b_parts = [
        mk_torus("VR_OrbitRingB", major_r=0.80, minor_r=0.040, major_s=36, minor_s=12, mat=M["glow_void"], loc=(0.0, 0.30, 1.32), rot=(math.radians(82), math.radians(-16), 0)),
    ]
    for k in range(4):
        ang = math.tau * k / 4.0
        orbit_a_parts.append(mk_crystal(
            f"VR_StarGemA_{k}", radius=0.095, height=0.24, segs=4, mat=M["glow_star"],
            loc=(math.cos(ang) * 0.96, 0.30 + math.sin(ang) * 0.10, 1.32 + math.sin(ang) * 0.95),
        ))
        ang_b = ang + math.pi * 0.25
        orbit_b_parts.append(mk_crystal(
            f"VR_StarGemB_{k}", radius=0.090, height=0.24, segs=4, mat=M["glow_void"],
            loc=(math.cos(ang_b) * 0.80, 0.30 + math.sin(ang_b) * 0.08, 1.32 + math.sin(ang_b) * 0.79),
        ))

    # Twin Curved Void Scythes (`arm_l`, `arm_r`)
    arm_l_parts = [
        mk_sphere("VR_HandL", radius=0.13, segs=14, rings=10, mat=M["void_trim"], loc=(-0.76, -0.22, 0.90)),
        mk_tube("VR_ScytheHaftL", [(-0.62, -0.18, 0.34, 0.038), (-0.82, -0.24, 1.38, 0.042)], segs=10, mat=M["void_trim"]),
        # Sweeping double-arc void crescent scythe blade!
        mk_tube(
            "VR_ScytheArcL",
            [
                (-0.82, -0.24, 1.36, 0.068),
                (-1.08, -0.28, 1.56, 0.082),
                (-1.34, -0.30, 1.36, 0.066),
                (-1.38, -0.32, 0.98, 0.036),
                (-1.26, -0.32, 0.76, 0.010),
            ],
            segs=10, mat=M["glow_void"], flatten_y=0.38,
        ),
        mk_tube(
            "VR_ScytheSpineL",
            [(-0.82, -0.24, 1.38, 0.044), (-1.10, -0.27, 1.60, 0.042), (-1.36, -0.30, 1.38, 0.028)],
            segs=8, mat=M["void_trim"], flatten_y=0.5,
        ),
    ]
    arm_r_parts = [
        mk_sphere("VR_HandR", radius=0.13, segs=14, rings=10, mat=M["void_trim"], loc=(0.76, -0.22, 0.90)),
        mk_tube("VR_ScytheHaftR", [(0.62, -0.18, 0.34, 0.038), (0.82, -0.24, 1.38, 0.042)], segs=10, mat=M["void_trim"]),
        mk_tube(
            "VR_ScytheArcR",
            [
                (0.82, -0.24, 1.36, 0.068),
                (1.08, -0.28, 1.56, 0.082),
                (1.34, -0.30, 1.36, 0.066),
                (1.38, -0.32, 0.98, 0.036),
                (1.26, -0.32, 0.76, 0.010),
            ],
            segs=10, mat=M["glow_void"], flatten_y=0.38,
        ),
        mk_tube(
            "VR_ScytheSpineR",
            [(0.82, -0.24, 1.38, 0.044), (1.10, -0.27, 1.60, 0.042), (1.36, -0.30, 1.38, 0.028)],
            segs=8, mat=M["void_trim"], flatten_y=0.5,
        ),
    ]

    # Astral Singularity Eclipse VFX hovering above crown for Cast (cleanly facing camera!)
    vfx_parts = [
        mk_torus("VR_EclipseRing", major_r=0.56, minor_r=0.052, mat=M["glow_void"], loc=(0.0, -0.20, 2.22), rot=(math.radians(82), 0, 0)),
        mk_sphere("VR_EclipseCore", radius=0.22, segs=18, rings=12, mat=M["hood_shadow"], loc=(0.0, -0.22, 2.22)),
        mk_torus("VR_EclipseHalo", major_r=0.28, minor_r=0.044, mat=M["glow_star"], loc=(0.0, -0.22, 2.22), rot=(math.radians(82), 0, 0)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {
        "head": head_parts, "chest": chest_parts, "tail": tail_parts,
        "orbit_a": orbit_a_parts, "orbit_b": orbit_b_parts,
        "arm_l": arm_l_parts, "arm_r": arm_r_parts, "vfx_eclipse": vfx_parts,
    })
    print(f"[VoidReaper] skin QA: unweighted={qa['bind']['meshes']['VR_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.40, 0.34, 0.74), rim=0.28, spec=0.0, line_radius=0.0085)

    # Weightless floating astral glide with counter-rotating star orbits!
    walk_poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        hv = math.sin(ph) * 0.11
        sw = math.cos(ph)
        walk_poses.append((i + 1, {
            "pelvis": {"loc": (0, 0, hv), "rot": (4, sw * 4, sw * 5)},
            "arm_l": {"rot": (-8 + math.sin(ph) * 14, 0, -8)},
            "arm_r": {"rot": (-8 - math.sin(ph) * 14, 0, 8)},
            "tail": {"rot": (sw * 12, 0, math.sin(ph) * 14)},
            "orbit_a": {"rot": (0, i * 60.0, 0)},
            "orbit_b": {"rot": (0, -i * 60.0, 0)},
        }))

    cast_poses = _std_cast_poses("vfx_eclipse", raise_arms=True)
    for i, (_, p) in enumerate(cast_poses):
        p["orbit_a"] = {"rot": (12 * math.sin(i), i * 60.0, 0), "scale": (1.12, 1.12, 1.12)}
        p["orbit_b"] = {"rot": (-12 * math.sin(i), -i * 60.0, 0), "scale": (1.12, 1.12, 1.12)}

    death_poses = [
        (1, {"pelvis": {"loc": (0, 0, 0.08), "rot": (-12, 8, 12)}, "arm_l": {"rot": (-34, 0, -28)}, "arm_r": {"rot": (-34, 0, 28)}, "orbit_a": {"rot": (20, 40, 15)}, "orbit_b": {"rot": (-22, -40, -15)}}),
        (2, {"pelvis": {"loc": (0, 0.06, -0.06), "rot": (-28, 18, 22)}, "arm_l": {"rot": (-52, 0, -38)}, "arm_r": {"rot": (-50, 0, 38)}, "orbit_a": {"rot": (42, 95, 28), "scale": (0.90, 0.90, 0.90)}, "orbit_b": {"rot": (-44, -95, -28), "scale": (0.90, 0.90, 0.90)}}),
        (3, {"pelvis": {"loc": (0, 0.14, -0.22), "rot": (-50, 26, 28)}, "arm_l": {"rot": (-62, 0, -46)}, "arm_r": {"rot": (-62, 0, 46)}, "orbit_a": {"rot": (65, 160, 40), "scale": (0.76, 0.76, 0.76)}, "orbit_b": {"rot": (-65, -160, -40), "scale": (0.76, 0.76, 0.76)}}),
        (4, {"pelvis": {"loc": (0, 0.22, -0.36), "rot": (-72, 32, 24)}, "arm_l": {"rot": (-54, 0, -52)}, "arm_r": {"rot": (-54, 0, 52)}, "orbit_a": {"rot": (82, 220, 48), "scale": (0.62, 0.62, 0.62)}, "orbit_b": {"rot": (-82, -220, -48), "scale": (0.62, 0.62, 0.62)}}),
        (5, {"pelvis": {"loc": (0, 0.28, -0.44), "rot": (-84, 34, 18)}, "arm_l": {"rot": (-40, 0, -56)}, "arm_r": {"rot": (-40, 0, 56)}, "orbit_a": {"rot": (88, 270, 52), "scale": (0.48, 0.48, 0.48)}, "orbit_b": {"rot": (-88, -270, -52), "scale": (0.48, 0.48, 0.48)}}),
        (6, {"pelvis": {"loc": (0, 0.30, -0.46), "rot": (-88, 36, 14), "scale": (0.90, 0.90, 0.90)}, "arm_l": {"rot": (-34, 0, -60)}, "arm_r": {"rot": (-34, 0, 60)}, "orbit_a": {"rot": (90, 310, 55), "scale": (0.38, 0.38, 0.38)}, "orbit_b": {"rot": (-90, -310, -55), "scale": (0.38, 0.38, 0.38)}}),
    ]

    act_walk = write_action_poses(arm, "VoidReaper_Walk", walk_poses, make_active=True)
    act_cast = write_action_poses(arm, "VoidReaper_Cast", cast_poses, make_active=False)
    act_death = write_action_poses(arm, "VoidReaper_Death", death_poses, make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_void_reaper.blend"))

    _render_action_strip(arm, act_walk, 144, 144, os.path.join(OUT_DIR, "boss_void_reaper_walk.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_void_reaper_cast.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_void_reaper_death.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    print(f"[VoidReaper] done in {time.time() - t0:.1f}s")


# ===========================================================================
# BOSS 10: ARCANE XP SAGE (Special Summon: 星辉经验魔灵)
# Floating arcane crystal sage, orbiting gold-blue runic halo, levitating arcane grimoire/tome
# ===========================================================================

def build_boss_xp_sage():
    t0 = time.time()
    reset_scene(samples=32, res_x=340, res_y=340)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=3.70, pitch_deg=15.0, yaw_deg=-22.0, target=(0.04, 0.0, 1.18))
    M = _mats()

    xs_bones = [
        ("root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.20), None, False),
        ("pelvis", (0.0, 0.0, 0.56), (0.0, 0.0, 0.84), "root", False),
        ("spine", (0.0, 0.0, 0.84), (0.0, 0.0, 1.08), "pelvis", True),
        ("chest", (0.0, 0.0, 1.08), (0.0, 0.0, 1.32), "spine", True),
        ("head", (0.0, 0.0, 1.32), (0.0, 0.0, 1.84), "chest", True),
        ("arm_l", (-0.36, 0.0, 1.16), (-0.64, -0.12, 0.88), "chest", False),
        ("arm_r", (0.36, 0.0, 1.16), (0.64, -0.12, 0.88), "chest", False),
        ("halo_ring", (0.0, 0.16, 1.44), (0.0, 0.56, 1.44), "chest", False),
        ("base_ring", (0.0, 0.0, 0.16), (0.0, 0.0, 0.36), "root", False),
        ("tome", (0.76, -0.26, 1.10), (0.76, -0.26, 1.46), "chest", False),
        ("vfx_wisdom", (0.0, -0.20, 2.18), (0.0, 0.20, 2.18), "chest", False),
    ]
    arm = create_armature("BossXpSageRig", xs_bones)

    # Keep glowing arcane hover core separate so toon_setup preserves radiant cyan emission!
    hover_core_parts = [
        mk_crystal("XS_HoverCore", radius=0.22, height=0.46, segs=6, mat=M["glow_arcane"], loc=(0.0, 0.0, 0.36)),
    ]
    deform = []
    # Graceful hovering celestial robe
    deform.append(mk_lathe(
        "XS_Robe",
        [(0.0, 0.38), (0.38, 0.42), (0.35, 0.72), (0.38, 1.02), (0.34, 1.24), (0.0, 1.28)],
        segs=24, mat=M["sage_robe"], loc=(0.0, 0.0, 0.0), oval_xy=(1.06, 0.94), subsurf=1,
    ))
    deform.append(mk_torus("XS_RobeHem", major_r=0.38, minor_r=0.05, mat=M["gold"], loc=(0.0, 0.0, 0.44), scale=(1.06, 0.94, 1.0)))
    # Celestial billowing sleeves & pearl-gold shoulder mantle
    for side in (-1, 1):
        deform.append(mk_tube(
            f"XS_Sleeve_{side}",
            [(side * 0.34, 0.0, 1.16, 0.13), (side * 0.54, -0.10, 0.98, 0.14), (side * 0.64, -0.18, 0.88, 0.13)],
            segs=14, mat=M["sage_robe"],
        ))
        deform.append(mk_sphere(f"XS_Mantle_{side}", radius=0.20, segs=18, rings=12, mat=M["sage_white"], loc=(side * 0.38, 0.0, 1.20), scale=(1.15, 0.98, 0.72)))
        deform.append(mk_sphere(f"XS_Hand_{side}", radius=0.11, segs=14, rings=10, mat=M["glow_arcane"], loc=(side * 0.68, -0.22, 0.88)))
    deform.append(mk_cape("XS_Cape", top_w=0.62, bot_w=1.08, height=0.88, depth_curve=0.28, thickness=0.034, mat=M["sage_white"], loc=(0.0, 0.22, 1.24)))
    body_mesh = join_meshes(deform, "XS_BodyMesh")

    # Iconic Arcane Crystal Sage Head: luminous faceted crystal visage clearly visible inside open celestial hood-crown!
    hc = (0.0, -0.06, 1.54)
    hr = 0.39
    head_parts = [
        mk_sphere("XS_CrystalHead", radius=hr, segs=24, rings=16, mat=M["glow_arcane"], loc=hc, scale=(1.02, 0.96, 1.04)),
        # Open-front royal azure celestial hood & tall pointed mitre framing the crystal head from behind/top!
        mk_lathe(
            "XS_CelestialHoodBack",
            [(0.34, -0.22), (0.45, -0.04), (0.46, 0.22), (0.38, 0.40), (0.0, 0.56)],
            segs=20, mat=M["sage_robe"], loc=(0.0, 0.08, hc[2]), rot=(0, 0, math.radians(-18)),
            oval_xy=(1.08, 1.06), arc_rad=math.radians(216.0),
        ),
        mk_lathe(
            "XS_CelestialCap",
            [(0.42, 0.22), (0.34, 0.42), (0.0, 0.58)],
            segs=24, mat=M["sage_robe"], loc=(0.0, 0.02, hc[2]), oval_xy=(1.04, 1.02),
        ),
        mk_torus("XS_HoodTrim", major_r=0.41, minor_r=0.052, mat=M["gold"], loc=(0.0, -0.02, hc[2] + 0.22), rot=(math.radians(10), 0, 0), scale=(1.06, 0.98, 1.0)),
        # Floating golden-crystal star spire atop crown
        mk_crystal("XS_CrownCrystal", radius=0.11, height=0.34, segs=6, mat=M["glow_gold"], loc=(0.0, -0.06, hc[2] + 0.62)),
        mk_crystal("XS_CrystalBeard", radius=0.11, height=0.28, segs=4, mat=M["sage_white"], loc=(0.0, -0.38, hc[2] - 0.26), rot=(0.2, 0, math.radians(45))),
    ]
    head_parts.extend(mk_chibi_eyes(
        "XS", hc, hr, eye_sep=0.14, eye_z_off=0.00, eye_scale=1.12,
        iris_mat=M["glow_gold"], white_mat=M["glow_gold"], pupil_mat=M["pupil"],
        shine_mat=M["shine"], brow_mat=M["gold"], brow_angle=0.16, glow_only=False,
    ))

    chest_parts = [
        mk_cape("XS_Stole", top_w=0.22, bot_w=0.18, height=0.68, depth_curve=-0.03, thickness=0.03, mat=M["sage_white"], loc=(0.0, -0.37, 1.16)),
        mk_torus("XS_Sash", major_r=0.38, minor_r=0.058, mat=M["gold"], loc=(0.0, 0.0, 0.76), scale=(1.08, 0.96, 1.0)),
        mk_crystal("XS_Brooch", radius=0.11, height=0.24, segs=4, mat=M["glow_gold"], loc=(0.0, -0.40, 1.08)),
        mk_sphere("XS_BeltOrb", radius=0.10, segs=14, rings=10, mat=M["glow_arcane"], loc=(0.0, -0.40, 0.76)),
    ]

    # Orbiting Gold-Blue Runic Halo behind the Sage (`halo_ring`)
    halo_parts = [
        mk_torus("XS_GoldHalo", major_r=0.80, minor_r=0.044, major_s=36, minor_s=12, mat=M["gold"], loc=(0.0, 0.16, 1.44), rot=(math.radians(82), 0, 0)),
        mk_torus("XS_BlueHalo", major_r=0.68, minor_r=0.032, major_s=36, minor_s=10, mat=M["glow_ice"], loc=(0.0, 0.16, 1.44), rot=(math.radians(82), 0, 0)),
    ]
    for i in range(6):
        a = math.tau * i / 6.0
        rmat = M["glow_gold"] if i % 2 == 0 else M["glow_ice"]
        halo_parts.append(mk_crystal(
            f"XS_HaloRune_{i}", radius=0.088, height=0.22, segs=4, mat=rmat,
            loc=(math.cos(a) * 0.80, 0.16 + math.sin(a) * 0.10, 1.44 + math.sin(a) * 0.79),
        ))

    # Rotating ground arcane starlight sigil ring under sage (`base_ring`)
    base_ring_parts = [
        mk_torus("XS_BaseGoldRing", major_r=0.56, minor_r=0.038, major_s=32, minor_s=10, mat=M["gold"], loc=(0.0, 0.0, 0.14), scale=(1.05, 0.88, 1.0)),
        mk_torus("XS_BaseBlueRing", major_r=0.44, minor_r=0.028, major_s=32, minor_s=10, mat=M["glow_arcane"], loc=(0.0, 0.0, 0.15), scale=(1.05, 0.88, 1.0)),
    ]
    for i in range(4):
        a = math.tau * i / 4.0
        base_ring_parts.append(mk_crystal(
            f"XS_BaseGem_{i}", radius=0.062, height=0.16, segs=4, mat=M["glow_gold"],
            loc=(math.cos(a) * 0.54, math.sin(a) * 0.46, 0.18),
        ))

    # Left Hand: Celestial Golden Astrolabe Staff (`arm_l`)
    arm_l_parts = [
        mk_tube("XS_Staff", [(-0.68, -0.22, 0.30, 0.042), (-0.78, -0.22, 1.64, 0.045)], segs=10, mat=M["gold"]),
        mk_torus("XS_StaffRing", major_r=0.20, minor_r=0.036, mat=M["gold"], loc=(-0.80, -0.22, 1.82), rot=(math.radians(85), 0, 0)),
        mk_crystal("XS_StaffGem", radius=0.12, height=0.28, segs=6, mat=M["glow_arcane"], loc=(-0.80, -0.22, 1.82)),
    ]

    # Levitating Open Arcane Grimoire / Tome (`tome`) floating beside right hand!
    tc = (0.82, -0.28, 1.18)
    tome_parts = [
        # Open book covers (angled V-shape facing viewer)
        mk_rounded_box("XS_TomeCoverL", size=(0.30, 0.045, 0.42), mat=M["sage_robe"], loc=(tc[0] - 0.14, tc[1] + 0.04, tc[2]), rot=(0.15, 0, -0.35), bevel=0.015),
        mk_rounded_box("XS_TomeCoverR", size=(0.30, 0.045, 0.42), mat=M["sage_robe"], loc=(tc[0] + 0.14, tc[1] + 0.04, tc[2]), rot=(0.15, 0, 0.35), bevel=0.015),
        mk_tube("XS_TomeSpine", [(tc[0], tc[1] + 0.08, tc[2] - 0.21, 0.045), (tc[0], tc[1] + 0.08, tc[2] + 0.21, 0.045)], segs=10, mat=M["gold"]),
        # Luminous open pages
        mk_rounded_box("XS_TomePageL", size=(0.26, 0.04, 0.37), mat=M["glow_gold"], loc=(tc[0] - 0.12, tc[1], tc[2]), rot=(0.15, 0, -0.32), bevel=0.01),
        mk_rounded_box("XS_TomePageR", size=(0.26, 0.04, 0.37), mat=M["glow_gold"], loc=(tc[0] + 0.12, tc[1], tc[2]), rot=(0.15, 0, 0.32), bevel=0.01),
        # Sparkling arcane wisdom crystal floating above the open book!
        mk_crystal("XS_TomeGem", radius=0.11, height=0.26, segs=6, mat=M["glow_arcane"], loc=(tc[0], tc[1] - 0.10, tc[2] + 0.34)),
    ]

    # Starlight Wisdom Rune Burst VFX hovering above crown (spins in-plane cleanly facing camera!)
    vfx_parts = [
        mk_torus("XS_CastRing", major_r=0.54, minor_r=0.045, mat=M["glow_gold"], loc=(0.0, -0.20, 2.18), rot=(math.radians(82), 0, 0)),
        mk_crystal("XS_CastStar1", radius=0.14, height=0.38, segs=4, mat=M["glow_arcane"], loc=(0.0, -0.22, 2.22)),
        mk_crystal("XS_CastStar2", radius=0.11, height=0.28, segs=4, mat=M["glow_gold"], loc=(-0.48, -0.22, 2.18)),
        mk_crystal("XS_CastStar3", radius=0.11, height=0.28, segs=4, mat=M["glow_gold"], loc=(0.48, -0.22, 2.18)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {
        "pelvis": hover_core_parts, "head": head_parts, "chest": chest_parts,
        "halo_ring": halo_parts, "base_ring": base_ring_parts,
        "arm_l": arm_l_parts, "tome": tome_parts, "vfx_wisdom": vfx_parts,
    })
    print(f"[XpSage] skin QA: unweighted={qa['bind']['meshes']['XS_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.42, 0.48, 0.80), rim=0.26, spec=0.0, line_radius=0.0085)

    # Serene floating hover + rotating runic halo + bobbing open grimoire!
    walk_poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        hv = math.sin(ph) * 0.10
        walk_poses.append((i + 1, {
            "pelvis": {"loc": (0, 0, hv), "rot": (2, 0, math.cos(ph) * 4)},
            "arm_l": {"rot": (-6 + math.sin(ph) * 8, 0, -4)},
            "arm_r": {"rot": (-8 - math.sin(ph) * 8, 0, 6)},
            "halo_ring": {"rot": (0, i * 60.0, 0)},
            "base_ring": {"rot": (0, -i * 60.0, 0)},
            "tome": {"loc": (0, 0, math.cos(ph) * 0.10), "rot": (math.sin(ph) * 8, 0, math.cos(ph) * 8)},
        }))

    cast_poses = _std_cast_poses("vfx_wisdom", raise_arms=True)
    for i, (_, p) in enumerate(cast_poses):
        p["halo_ring"] = {"rot": (0, i * 60.0, 0), "scale": (1.10, 1.10, 1.10)}
        p["base_ring"] = {"rot": (0, -i * 60.0, 0)}
        p["tome"] = {"loc": (-0.12 if i in (2, 3, 4) else 0.0, -0.14 if i in (2, 3, 4) else 0.0, 0.18 if i in (2, 3, 4) else 0.04), "rot": (-14, 0, 0)}

    death_poses = _std_death_poses()
    for i, (_, p) in enumerate(death_poses):
        t = (i + 1) / 6.0
        sc = max(0.35, 1.0 - 0.62 * t)
        p["halo_ring"] = {"rot": (30 * t, i * 50.0, 0), "scale": (sc, sc, sc)}
        p["base_ring"] = {"scale": (sc, sc, sc)}
        p["tome"] = {"loc": (0.12 * t, 0.10 * t, -0.28 * t), "rot": (45 * t, 35 * t, -40 * t)}

    act_walk = write_action_poses(arm, "XpSage_Walk", walk_poses, make_active=True)
    act_cast = write_action_poses(arm, "XpSage_Cast", cast_poses, make_active=False)
    act_death = write_action_poses(arm, "XpSage_Death", death_poses, make_active=False)

    arm.animation_data.action = act_walk
    _set_vis(vfx_parts, False)
    save_blend(os.path.join(SCENE_DIR, "boss_xp_sage.blend"))

    _render_action_strip(arm, act_walk, 144, 144, os.path.join(OUT_DIR, "boss_xp_sage_walk.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_cast, 144, 144, os.path.join(OUT_DIR, "boss_xp_sage_cast.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames={2, 3, 4, 5}, outline_px=2.4, pad_px=5)
    _render_action_strip(arm, act_death, 144, 144, os.path.join(OUT_DIR, "boss_xp_sage_death.png"), res_px=320, vfx_objs=vfx_parts, vfx_frames=set(), outline_px=2.4, pad_px=5)
    print(f"[XpSage] done in {time.time() - t0:.1f}s")


# ===========================================================================
# REGULAR ENEMIES (7 Walk Strips, 672x112 + 7 .blend files)
# ===========================================================================

def build_enemy_grunt():
    t0 = time.time()
    reset_scene(samples=32, res_x=288, res_y=288)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.65, pitch_deg=15.0, yaw_deg=-24.0, target=(0.0, 0.0, 0.92))
    M = _mats()
    arm = create_armature("GruntRig", _biped_bones(scale=0.95))

    deform = []
    for side in (-1, 1):
        deform.append(mk_capsule(f"Gr_Leg_{side}", radius=0.115, height=0.24, segs=16, mat=M["leather"], loc=(side * 0.17, 0.0, 0.28)))
        deform.append(mk_lathe(f"Gr_Boot_{side}", [(0.0, 0.0), (0.14, 0.0), (0.13, 0.14), (0.0, 0.14)], segs=14, mat=M["steel_blue"], loc=(side * 0.17, -0.04, 0.0), oval_xy=(0.95, 1.2)))
    deform.append(mk_lathe("Gr_Torso", [(0.0, 0.42), (0.34, 0.48), (0.36, 0.80), (0.32, 1.04), (0.0, 1.08)], segs=22, mat=M["orc_green"], loc=(0.0, 0.0, 0.0), oval_xy=(1.08, 0.90), subsurf=1))
    deform.append(mk_torus("Gr_Belt", major_r=0.35, minor_r=0.058, mat=M["leather"], loc=(0.0, 0.0, 0.56), scale=(1.08, 0.92, 1.0)))
    for side in (-1, 1):
        deform.append(mk_tube(f"Gr_Arm_{side}", [(side * 0.32, 0.0, 0.96, 0.115), (side * 0.50, -0.08, 0.80, 0.105), (side * 0.58, -0.18, 0.68, 0.105)], segs=14, mat=M["orc_green"]))
        deform.append(mk_sphere(f"Gr_Paud_{side}", radius=0.17, segs=16, rings=12, mat=M["leather"], loc=(side * 0.38, 0.0, 0.98)))
    body_mesh = join_meshes(deform, "Gr_BodyMesh")

    hc = (0.0, -0.02, 1.36)
    hr = 0.39
    head_parts = [
        mk_sphere("Gr_Head", radius=hr, segs=24, rings=16, mat=M["orc_green"], loc=hc, scale=(1.08, 0.96, 0.94)),
        mk_rounded_box("Gr_Mouth", size=(0.26, 0.10, 0.10), mat=M["tooth"], loc=(0.0, -hr * 0.86, hc[2] - 0.16), bevel=0.025),
        mk_sphere("Gr_Helm", radius=hr * 1.08, segs=24, rings=16, mat=M["steel_blue"], loc=(0.0, 0.02, hc[2] + 0.14), scale=(1.08, 1.02, 0.72)),
        mk_torus("Gr_HelmRim", major_r=hr * 1.06, minor_r=0.055, mat=M["steel"], loc=(0.0, 0.0, hc[2] + 0.14), scale=(1.08, 1.00, 1.0)),
        mk_tube("Gr_HornL", [(-0.34, 0.0, hc[2] + 0.28, 0.075), (-0.54, 0.0, hc[2] + 0.54, 0.042)], segs=10, mat=M["bone"]),
        mk_tube("Gr_HornR", [(0.34, 0.0, hc[2] + 0.28, 0.075), (0.54, 0.0, hc[2] + 0.54, 0.042)], segs=10, mat=M["bone"]),
    ]
    head_parts.extend(mk_chibi_eyes("Gr", hc, hr, eye_sep=0.14, eye_z_off=-0.02, eye_scale=1.05, iris_mat=M["glow_orange"], white_mat=M["glow_orange"], pupil_mat=M["pupil"], shine_mat=M["shine"], brow_mat=M["dark_iron"], brow_angle=0.30))
    chest_parts = [mk_sphere("Gr_Buckle", radius=0.085, segs=14, rings=10, mat=M["gold"], loc=(0.0, -0.35, 0.56))]
    axe_parts = [
        mk_tube("Gr_AxeHaft", [(0.40, -0.22, 0.54, 0.042), (0.76, -0.22, 0.96, 0.045)], segs=10, mat=M["wood"]),
        mk_rounded_box("Gr_AxeHead", size=(0.38, 0.07, 0.42), mat=M["steel"], loc=(0.82, -0.24, 1.02), rot=(0, math.radians(38), 0), bevel=0.02),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "chest": chest_parts, "arm_r": axe_parts})
    print(f"[Grunt] skin QA: unweighted={qa['bind']['meshes']['Gr_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.60, 0.54, 0.72), rim=0.22, spec=0.0, line_radius=0.0085)
    act = write_action_poses(arm, "Grunt_Walk", _std_walk_poses(amp=1.0, bob=0.05), make_active=True)
    save_blend(os.path.join(SCENE_DIR, "enemy_grunt.blend"))
    _render_action_strip(arm, act, 112, 112, os.path.join(OUT_DIR, "grunt_walk.png"), res_px=288, outline_px=2.3)
    print(f"[Grunt] done in {time.time() - t0:.1f}s")


def build_enemy_ghoul():
    t0 = time.time()
    reset_scene(samples=32, res_x=288, res_y=288)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.55, pitch_deg=15.0, yaw_deg=-24.0, target=(0.0, 0.0, 0.88))
    M = _mats()
    arm = create_armature("GhoulRig", _biped_bones(scale=0.90))

    deform = []
    for side in (-1, 1):
        deform.append(mk_capsule(f"Gh_Leg_{side}", radius=0.095, height=0.24, segs=14, mat=M["ghoul_green"], loc=(side * 0.16, 0.0, 0.26)))
        deform.append(mk_sphere(f"Gh_Foot_{side}", radius=0.11, segs=14, rings=10, mat=M["ghoul_green"], loc=(side * 0.16, -0.05, 0.08), scale=(0.95, 1.35, 0.72)))
    deform.append(mk_lathe("Gh_Torso", [(0.0, 0.36), (0.30, 0.44), (0.34, 0.76), (0.30, 0.98), (0.0, 1.02)], segs=20, mat=M["ghoul_green"], loc=(0.0, -0.04, 0.0), oval_xy=(1.05, 0.92), subsurf=1))
    deform.append(mk_torus("Gh_Loin", major_r=0.31, minor_r=0.06, mat=M["leather"], loc=(0.0, -0.02, 0.48)))
    for side in (-1, 1):
        deform.append(mk_tube(f"Gh_Arm_{side}", [(side * 0.30, -0.04, 0.88, 0.095), (side * 0.44, -0.22, 0.76, 0.088), (side * 0.50, -0.40, 0.74, 0.085)], segs=12, mat=M["ghoul_green"]))
    body_mesh = join_meshes(deform, "Gh_BodyMesh")

    hc = (0.0, -0.10, 1.28)
    hr = 0.38
    head_parts = [
        mk_sphere("Gh_Head", radius=hr, segs=24, rings=16, mat=M["ghoul_green"], loc=hc, scale=(1.04, 0.98, 0.95)),
        mk_sphere("Gh_Mouth", radius=0.16, segs=14, rings=10, mat=M["mouth_dark"], loc=(0.0, hc[1] - hr * 0.80, hc[2] - 0.16), scale=(1.25, 0.45, 0.55)),
    ]
    for side in (-1, 1):
        head_parts.append(mk_tube(f"Gh_Ear_{side}", [(side * 0.36, hc[1], hc[2] + 0.02, 0.075), (side * 0.58, hc[1] + 0.08, hc[2] + 0.12, 0.014)], segs=8, mat=M["ghoul_green"]))
        head_parts.append(mk_tube(f"Gh_Fang_{side}", [(side * 0.12, hc[1] - hr * 0.88, hc[2] - 0.20, 0.032), (side * 0.13, hc[1] - hr * 0.94, hc[2] - 0.10, 0.01)], segs=8, mat=M["tooth"]))
    head_parts.extend(mk_chibi_eyes("Gh", hc, hr, eye_sep=0.14, eye_z_off=0.02, eye_scale=1.10, iris_mat=M["glow_ruby"], white_mat=M["glow_yellow"], pupil_mat=M["pupil"], shine_mat=M["shine"], brow_mat=M["dark_iron"], brow_angle=0.38))

    chest_parts = [
        mk_tube("Gh_Spine1", [(0.0, 0.24, 0.94, 0.06), (0.0, 0.44, 1.06, 0.014)], segs=8, mat=M["bone"]),
        mk_tube("Gh_Spine2", [(0.0, 0.26, 0.74, 0.055), (0.0, 0.44, 0.82, 0.014)], segs=8, mat=M["bone"]),
    ]
    claw_l = [mk_tube(f"Gh_ClawL_{i}", [(-0.50 + i * 0.06, -0.40, 0.74, 0.028), (-0.52 + i * 0.06, -0.62, 0.68, 0.008)], segs=6, mat=M["bone"]) for i in (-1, 0, 1)]
    claw_r = [mk_tube(f"Gh_ClawR_{i}", [(0.50 + i * 0.06, -0.40, 0.74, 0.028), (0.52 + i * 0.06, -0.62, 0.68, 0.008)], segs=6, mat=M["bone"]) for i in (-1, 0, 1)]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "chest": chest_parts, "arm_l": claw_l, "arm_r": claw_r})
    print(f"[Ghoul] skin QA: unweighted={qa['bind']['meshes']['Gh_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.54, 0.56, 0.68), rim=0.22, spec=0.0, line_radius=0.0085)
    act = write_action_poses(arm, "Ghoul_Walk", _std_walk_poses(amp=1.15, bob=0.06, lean=8.0), make_active=True)
    save_blend(os.path.join(SCENE_DIR, "enemy_ghoul.blend"))
    _render_action_strip(arm, act, 112, 112, os.path.join(OUT_DIR, "ghoul_walk.png"), res_px=288, outline_px=2.3)
    print(f"[Ghoul] done in {time.time() - t0:.1f}s")


def build_enemy_troll():
    t0 = time.time()
    reset_scene(samples=32, res_x=288, res_y=288)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.70, pitch_deg=15.0, yaw_deg=-24.0, target=(0.0, 0.0, 0.94))
    M = _mats()
    arm = create_armature("TrollRig", _biped_bones(scale=0.95))

    deform = []
    for side in (-1, 1):
        deform.append(mk_capsule(f"Tr_Leg_{side}", radius=0.105, height=0.24, segs=16, mat=M["troll_cyan"], loc=(side * 0.16, 0.0, 0.28)))
        deform.append(mk_sphere(f"Tr_Foot_{side}", radius=0.115, segs=14, rings=10, mat=M["troll_cyan"], loc=(side * 0.16, -0.04, 0.08), scale=(0.95, 1.3, 0.72)))
    deform.append(mk_lathe("Tr_Torso", [(0.0, 0.38), (0.31, 0.44), (0.33, 0.78), (0.30, 1.04), (0.0, 1.08)], segs=22, mat=M["troll_cyan"], loc=(0.0, 0.0, 0.0), oval_xy=(1.05, 0.90), subsurf=1))
    deform.append(mk_torus("Tr_Belt", major_r=0.33, minor_r=0.056, mat=M["gold"], loc=(0.0, 0.0, 0.54)))
    deform.append(mk_cape("Tr_Loin", top_w=0.24, bot_w=0.22, height=0.28, depth_curve=-0.04, thickness=0.025, mat=M["crimson"], loc=(0.0, -0.30, 0.54)))
    for side in (-1, 1):
        deform.append(mk_tube(f"Tr_Arm_{side}", [(side * 0.30, 0.0, 0.94, 0.105), (side * 0.48, -0.08, 0.78, 0.095), (side * 0.54, -0.18, 0.68, 0.095)], segs=14, mat=M["troll_cyan"]))
    body_mesh = join_meshes(deform, "Tr_BodyMesh")

    hc = (0.0, -0.02, 1.36)
    hr = 0.38
    head_parts = [
        mk_sphere("Tr_Head", radius=hr, segs=24, rings=16, mat=M["troll_cyan"], loc=hc, scale=(1.04, 0.96, 0.96)),
        # Iconic blazing red 3-spike troll crest!
        mk_tube("Tr_HairL", [(-0.14, 0.0, hc[2] + 0.32, 0.11), (-0.28, 0.02, hc[2] + 0.68, 0.018)], segs=10, mat=M["crimson"]),
        mk_tube("Tr_HairC", [(0.0, 0.0, hc[2] + 0.34, 0.125), (0.0, 0.02, hc[2] + 0.76, 0.018)], segs=10, mat=M["crimson"]),
        mk_tube("Tr_HairR", [(0.14, 0.0, hc[2] + 0.32, 0.11), (0.28, 0.02, hc[2] + 0.68, 0.018)], segs=10, mat=M["crimson"]),
    ]
    for side in (-1, 1):
        head_parts.append(mk_tube(f"Tr_Ear_{side}", [(side * 0.36, 0.0, hc[2] + 0.02, 0.075), (side * 0.58, 0.06, hc[2] + 0.10, 0.014)], segs=8, mat=M["troll_cyan"]))
        head_parts.append(mk_tube(f"Tr_Tusk_{side}", [(side * 0.14, -hr * 0.86, hc[2] - 0.18, 0.042), (side * 0.18, -hr * 0.98, hc[2] - 0.06, 0.01)], segs=8, mat=M["tooth"]))
    head_parts.extend(mk_chibi_eyes("Tr", hc, hr, eye_sep=0.14, eye_z_off=0.02, eye_scale=1.10, iris_mat=M["glow_yellow"], white_mat=M["glow_yellow"], pupil_mat=M["pupil"], shine_mat=M["shine"], brow_mat=M["crimson"], brow_angle=0.32))

    # Back spare spear + held throwing spear
    chest_parts = [
        mk_tube("Tr_BackSpear", [(-0.26, 0.24, 0.56, 0.036), (-0.54, 0.26, 1.56, 0.036)], segs=8, mat=M["wood"]),
        mk_crystal("Tr_BackTip", radius=0.085, height=0.26, segs=4, mat=M["steel"], loc=(-0.58, 0.26, 1.66), rot=(0, -0.25, 0)),
    ]
    spear_parts = [
        mk_tube("Tr_Spear", [(-0.34, -0.26, 0.56, 0.042), (0.86, -0.26, 0.78, 0.042)], segs=10, mat=M["wood"]),
        mk_crystal("Tr_SpearTip", radius=0.095, height=0.32, segs=4, mat=M["steel"], loc=(0.98, -0.26, 0.80), rot=(0, math.radians(80), 0)),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "chest": chest_parts, "arm_r": spear_parts})
    print(f"[Troll] skin QA: unweighted={qa['bind']['meshes']['Tr_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.50, 0.54, 0.76), rim=0.22, spec=0.0, line_radius=0.0085)
    act = write_action_poses(arm, "Troll_Walk", _std_walk_poses(amp=1.05, bob=0.06), make_active=True)
    save_blend(os.path.join(SCENE_DIR, "enemy_troll.blend"))
    _render_action_strip(arm, act, 112, 112, os.path.join(OUT_DIR, "troll_walk.png"), res_px=288, outline_px=2.3)
    print(f"[Troll] done in {time.time() - t0:.1f}s")


def build_enemy_knight():
    t0 = time.time()
    reset_scene(samples=32, res_x=288, res_y=288)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.70, pitch_deg=15.0, yaw_deg=-24.0, target=(0.0, 0.0, 0.94))
    M = _mats()
    arm = create_armature("KnightRig", _biped_bones(scale=0.98, extra=[
        ("cape", (0.0, 0.24, 1.02), (0.0, 0.44, 0.26), "chest", False),
    ]))

    deform = []
    for side in (-1, 1):
        deform.append(mk_capsule(f"Kn_Leg_{side}", radius=0.12, height=0.24, segs=16, mat=M["steel_blue"], loc=(side * 0.18, 0.0, 0.28)))
        deform.append(mk_lathe(f"Kn_Boot_{side}", [(0.0, 0.0), (0.15, 0.0), (0.14, 0.16), (0.0, 0.16)], segs=16, mat=M["steel_blue"], loc=(side * 0.18, -0.04, 0.0), oval_xy=(1.0, 1.25)))
    deform.append(mk_lathe("Kn_Armor", [(0.0, 0.40), (0.36, 0.44), (0.39, 0.80), (0.35, 1.08), (0.0, 1.12)], segs=22, mat=M["steel_blue"], loc=(0.0, 0.0, 0.0), oval_xy=(1.08, 0.94), subsurf=1))
    deform.append(mk_torus("Kn_Belt", major_r=0.38, minor_r=0.06, mat=M["gold"], loc=(0.0, 0.0, 0.58), scale=(1.08, 0.94, 1.0)))
    for side in (-1, 1):
        deform.append(mk_tube(f"Kn_Arm_{side}", [(side * 0.34, 0.0, 0.98, 0.12), (side * 0.52, -0.08, 0.82, 0.11), (side * 0.60, -0.18, 0.70, 0.11)], segs=14, mat=M["steel_blue"]))
        deform.append(mk_sphere(f"Kn_Paud_{side}", radius=0.20, segs=16, rings=12, mat=M["steel_blue"], loc=(side * 0.40, 0.0, 1.02)))
    deform.append(mk_cape("Kn_Cape", top_w=0.58, bot_w=0.96, height=0.84, depth_curve=0.30, thickness=0.032, mat=M["crimson"], loc=(0.0, 0.24, 1.04)))
    body_mesh = join_meshes(deform, "Kn_BodyMesh")

    # Horned Steel Visor Helm with glowing cyan eyes in dark visor slit!
    hc = (0.0, -0.02, 1.40)
    hr = 0.39
    head_parts = [
        mk_rounded_box("Kn_Helm", size=(0.74, 0.68, 0.66), mat=M["steel_blue"], loc=hc, bevel=0.14),
        mk_rounded_box("Kn_VisorSlit", size=(0.48, 0.10, 0.15), mat=M["hood_shadow"], loc=(0.0, -0.34, hc[2] - 0.02), bevel=0.025),
        mk_tube("Kn_HornL", [(-0.30, 0.0, hc[2] + 0.26, 0.075), (-0.50, 0.0, hc[2] + 0.54, 0.045)], segs=10, mat=M["steel"]),
        mk_tube("Kn_HornR", [(0.30, 0.0, hc[2] + 0.26, 0.075), (0.50, 0.0, hc[2] + 0.54, 0.045)], segs=10, mat=M["steel"]),
    ]
    head_parts.extend(mk_chibi_eyes("Kn", hc, hr, eye_sep=0.12, eye_z_off=-0.02, eye_scale=0.85, iris_mat=M["glow_ice"], white_mat=M["glow_ice"], pupil_mat=None, shine_mat=M["shine"], brow_mat=None, glow_only=True))

    # Glowing Frost Runeblade (`arm_r`) + Kite Shield with blue diamond (`arm_l`)
    sword_parts = [
        mk_tube("Kn_Hilt", [(0.42, -0.22, 0.62, 0.042), (0.64, -0.22, 0.72, 0.044)], segs=10, mat=M["gold"]),
        mk_blade("Kn_Blade", length=1.00, base_w=0.16, mid_w=0.18, thick=0.055, curve_x=0.0, mat=M["glow_ice"], loc=(0.66, -0.22, 0.74), rot=(0, math.radians(60), 0)),
    ]
    shield_parts = [
        mk_rounded_box("Kn_Shield", size=(0.40, 0.10, 0.54), mat=M["steel_blue"], loc=(-0.62, -0.24, 0.76), rot=(0, 0, -0.35), bevel=0.04),
        mk_crystal("Kn_ShieldGem", radius=0.095, height=0.22, segs=4, mat=M["glow_ice"], loc=(-0.66, -0.30, 0.78), rot=(0, 0, math.radians(45))),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "arm_r": sword_parts, "arm_l": shield_parts})
    print(f"[Knight] skin QA: unweighted={qa['bind']['meshes']['Kn_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.48, 0.50, 0.74), rim=0.24, spec=0.0, line_radius=0.0085)
    act = write_action_poses(arm, "Knight_Walk", _std_walk_poses(amp=0.90, bob=0.04, has_cape=True), make_active=True)
    save_blend(os.path.join(SCENE_DIR, "enemy_knight.blend"))
    _render_action_strip(arm, act, 112, 112, os.path.join(OUT_DIR, "knight_walk.png"), res_px=288, outline_px=2.3)
    print(f"[Knight] done in {time.time() - t0:.1f}s")


def build_enemy_shade():
    t0 = time.time()
    reset_scene(samples=32, res_x=288, res_y=288)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.55, pitch_deg=14.0, yaw_deg=-24.0, target=(0.0, 0.0, 0.94))
    M = _mats()
    arm = create_armature("ShadeRig", _biped_bones(scale=0.92, extra=[
        ("tail", (0.0, 0.0, 0.56), (-0.30, 0.15, 0.06), "pelvis", False),
    ]))

    deform = []
    # Swooping ghost ethereal cyan lower tail!
    deform.append(mk_tube("Sh_Tail", [(0.0, 0.0, 0.72, 0.28), (-0.08, 0.06, 0.42, 0.22), (-0.28, 0.14, 0.18, 0.12), (-0.48, 0.18, 0.08, 0.03)], segs=16, mat=M["glow_ghost"]))
    # Purple tattered cloak mantle
    deform.append(mk_lathe("Sh_Cloak", [(0.0, 0.56), (0.46, 0.56), (0.42, 0.80), (0.36, 1.06), (0.0, 1.12)], segs=22, mat=M["purple"], loc=(0.0, 0.0, 0.0), oval_xy=(1.08, 0.96), subsurf=1))
    body_mesh = join_meshes(deform, "Sh_BodyMesh")

    # Pointed deep purple hood + shadowy face + twin cyan glowing ghost eyes!
    hc = (0.0, -0.02, 1.36)
    hr = 0.36
    head_parts = [
        mk_sphere("Sh_Void", radius=hr * 0.88, segs=22, rings=16, mat=M["hood_shadow"], loc=(0.0, -0.06, hc[2])),
        mk_tube("Sh_Hood", [(0.0, 0.04, hc[2] - 0.10, 0.44), (-0.06, 0.08, hc[2] + 0.24, 0.38), (-0.24, 0.16, hc[2] + 0.56, 0.05)], segs=20, mat=M["purple"]),
    ]
    head_parts.extend(mk_chibi_eyes("Sh", hc, hr, eye_sep=0.13, eye_z_off=0.00, eye_scale=1.12, iris_mat=M["glow_ghost"], white_mat=M["glow_ghost"], pupil_mat=None, shine_mat=M["shine"], brow_mat=None, glow_only=True))

    # Glowing outstretched ghost claws (`arm_l`, `arm_r`)
    claw_l = [
        mk_sphere("Sh_HandL", radius=0.12, segs=14, rings=10, mat=M["glow_ghost"], loc=(0.34, -0.34, 0.94)),
        mk_tube("Sh_ClL1", [(0.38, -0.34, 0.98, 0.03), (0.58, -0.44, 1.00, 0.01)], segs=6, mat=M["glow_ghost"]),
        mk_tube("Sh_ClL2", [(0.38, -0.34, 0.90, 0.03), (0.58, -0.44, 0.90, 0.01)], segs=6, mat=M["glow_ghost"]),
    ]
    claw_r = [
        mk_sphere("Sh_HandR", radius=0.12, segs=14, rings=10, mat=M["glow_ghost"], loc=(0.44, -0.20, 0.78)),
        mk_tube("Sh_ClR1", [(0.48, -0.20, 0.82, 0.03), (0.68, -0.28, 0.84, 0.01)], segs=6, mat=M["glow_ghost"]),
        mk_tube("Sh_ClR2", [(0.48, -0.20, 0.74, 0.03), (0.68, -0.28, 0.74, 0.01)], segs=6, mat=M["glow_ghost"]),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "arm_l": claw_l, "arm_r": claw_r})
    print(f"[Shade] skin QA: unweighted={qa['bind']['meshes']['Sh_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.42, 0.36, 0.72), rim=0.26, spec=0.0, line_radius=0.0085)

    walk_poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        walk_poses.append((i + 1, {
            "pelvis": {"loc": (0, 0, math.sin(ph) * 0.12), "rot": (6, 0, math.cos(ph) * 6)},
            "arm_l": {"loc": (0, -math.sin(ph) * 0.06, 0)},
            "arm_r": {"loc": (0, math.sin(ph) * 0.06, 0)},
            "tail": {"rot": (math.cos(ph) * 14, 0, math.sin(ph) * 16)},
        }))
    act = write_action_poses(arm, "Shade_Walk", walk_poses, make_active=True)
    save_blend(os.path.join(SCENE_DIR, "enemy_shade.blend"))
    _render_action_strip(arm, act, 112, 112, os.path.join(OUT_DIR, "shade_walk.png"), res_px=288, outline_px=2.3)
    print(f"[Shade] done in {time.time() - t0:.1f}s")


def build_enemy_gargoyle():
    t0 = time.time()
    reset_scene(samples=32, res_x=288, res_y=288)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.95, pitch_deg=15.0, yaw_deg=-22.0, target=(0.0, 0.0, 0.96))
    M = _mats()
    arm = create_armature("GargoyleRig", _wing_bones(scale=0.92))

    deform = []
    deform.append(mk_sphere("Ga_Torso", radius=0.38, segs=24, rings=16, mat=M["stone_grey"], loc=(0.0, 0.0, 0.80), scale=(1.0, 0.96, 1.05)))
    deform.append(mk_sphere("Ga_Belly", radius=0.28, segs=18, rings=12, mat=M["stone_belly"], loc=(0.0, -0.18, 0.74), scale=(0.9, 0.65, 0.95)))
    for side in (-1, 1):
        deform.append(mk_sphere(f"Ga_Arm_{side}", radius=0.13, segs=14, rings=10, mat=M["stone_grey"], loc=(side * 0.28, -0.22, 0.86)))
        deform.append(mk_capsule(f"Ga_Leg_{side}", radius=0.11, height=0.18, segs=14, mat=M["stone_grey"], loc=(side * 0.16, -0.04, 0.42)))
    deform.append(mk_tube("Ga_Tail", [(0.0, 0.22, 0.58, 0.09), (-0.28, 0.46, 0.44, 0.06), (-0.54, 0.54, 0.56, 0.025)], segs=10, mat=M["stone_grey"]))
    body_mesh = join_meshes(deform, "Ga_BodyMesh")

    hc = (0.0, -0.06, 1.32)
    hr = 0.37
    head_parts = [
        mk_sphere("Ga_Head", radius=hr, segs=24, rings=16, mat=M["stone_grey"], loc=hc, scale=(1.04, 0.96, 0.95)),
        mk_tube("Ga_HornL1", [(-0.18, 0.0, hc[2] + 0.28, 0.075), (-0.34, 0.06, hc[2] + 0.66, 0.015)], segs=8, mat=M["stone_grey"]),
        mk_tube("Ga_HornR1", [(0.18, 0.0, hc[2] + 0.28, 0.075), (0.34, 0.06, hc[2] + 0.66, 0.015)], segs=8, mat=M["stone_grey"]),
        mk_tube("Ga_HornL2", [(-0.30, 0.02, hc[2] + 0.18, 0.065), (-0.52, 0.08, hc[2] + 0.44, 0.014)], segs=8, mat=M["stone_grey"]),
        mk_tube("Ga_HornR2", [(0.30, 0.02, hc[2] + 0.18, 0.065), (0.52, 0.08, hc[2] + 0.44, 0.014)], segs=8, mat=M["stone_grey"]),
        mk_tube("Ga_FangL", [(-0.12, -hr * 0.88, hc[2] - 0.14, 0.036), (-0.12, -hr * 0.92, hc[2] - 0.26, 0.01)], segs=8, mat=M["tooth"]),
        mk_tube("Ga_FangR", [(0.12, -hr * 0.88, hc[2] - 0.14, 0.036), (0.12, -hr * 0.92, hc[2] - 0.26, 0.01)], segs=8, mat=M["tooth"]),
    ]
    head_parts.extend(mk_chibi_eyes("Ga", hc, hr, eye_sep=0.135, eye_z_off=0.02, eye_scale=1.12, iris_mat=M["glow_yellow"], white_mat=M["glow_yellow"], pupil_mat=M["pupil"], shine_mat=M["shine"], brow_mat=M["dark_iron"], brow_angle=0.35))

    wing_l = mk_wing_mesh("Ga_WingL", side=-1, span=1.16, chord=0.66, mat_bone=M["stone_grey"], mat_mem=M["garg_wing"], loc=(-0.26, 0.12, 0.94))
    wing_r = mk_wing_mesh("Ga_WingR", side=1, span=1.16, chord=0.66, mat_bone=M["stone_grey"], mat_mem=M["garg_wing"], loc=(0.26, 0.12, 0.94))

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "wing_l": wing_l, "wing_r": wing_r})
    print(f"[Gargoyle] skin QA: unweighted={qa['bind']['meshes']['Ga_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.48, 0.46, 0.68), rim=0.22, spec=0.0, line_radius=0.0085)

    walk_poses = []
    for i in range(6):
        ph = math.tau * i / 6.0
        fl = math.sin(ph)
        walk_poses.append((i + 1, {
            "pelvis": {"loc": (0, 0, math.cos(ph) * 0.10), "rot": (4, 0, 0)},
            "wing_l": {"rot": (fl * 10, fl * 34, -fl * 10)},
            "wing_r": {"rot": (fl * 10, -fl * 34, fl * 10)},
            "tail": {"rot": (-fl * 12, 0, fl * 14)},
        }))
    act = write_action_poses(arm, "Gargoyle_Walk", walk_poses, make_active=True)
    save_blend(os.path.join(SCENE_DIR, "enemy_gargoyle.blend"))
    _render_action_strip(arm, act, 112, 112, os.path.join(OUT_DIR, "gargoyle_walk.png"), res_px=288, outline_px=2.3)
    print(f"[Gargoyle] done in {time.time() - t0:.1f}s")


def build_enemy_abomination():
    t0 = time.time()
    reset_scene(samples=32, res_x=288, res_y=288)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.75, pitch_deg=15.0, yaw_deg=-24.0, target=(0.0, 0.0, 0.94))
    M = _mats()
    arm = create_armature("AbominationRig", _biped_bones(scale=0.98))

    deform = []
    for side in (-1, 1):
        deform.append(mk_capsule(f"Ab_Leg_{side}", radius=0.14, height=0.22, segs=16, mat=M["dark_iron"], loc=(side * 0.24, 0.0, 0.26)))
    deform.append(mk_lathe("Ab_Torso", [(0.0, 0.34), (0.48, 0.42), (0.54, 0.72), (0.50, 1.00), (0.0, 1.14)], segs=24, mat=M["abom_green"], loc=(0.0, 0.0, 0.0), oval_xy=(1.12, 0.92), subsurf=1))
    deform.append(mk_torus("Ab_Belt", major_r=0.50, minor_r=0.075, mat=M["leather"], loc=(0.0, 0.0, 0.54), scale=(1.10, 0.92, 1.0)))
    for side in (-1, 1):
        deform.append(mk_tube(f"Ab_Arm_{side}", [(side * 0.44, 0.0, 0.98, 0.17), (side * 0.62, -0.08, 0.78, 0.15), (side * 0.68, -0.18, 0.60, 0.14)], segs=14, mat=M["abom_green"]))
    body_mesh = join_meshes(deform, "Ab_BodyMesh")

    hc = (0.02, -0.04, 1.38)
    hr = 0.38
    head_parts = [
        mk_sphere("Ab_Head", radius=hr, segs=24, rings=16, mat=M["abom_green"], loc=hc, scale=(1.08, 0.96, 0.95)),
        mk_sphere("Ab_Mouth", radius=0.16, segs=14, rings=10, mat=M["mouth_dark"], loc=(hc[0], hc[1] - hr * 0.80, hc[2] - 0.16), scale=(1.25, 0.45, 0.52)),
        mk_tube("Ab_Scar", [(hc[0] - 0.18, hc[1] - hr * 0.90, hc[2] + 0.22, 0.022), (hc[0] + 0.16, hc[1] - hr * 0.90, hc[2] + 0.12, 0.022)], segs=8, mat=M["dark_iron"]),
    ]
    head_parts.extend(mk_chibi_eyes("Ab", hc, hr, eye_sep=0.145, eye_z_off=0.00, eye_scale=1.05, iris_mat=M["glow_yellow"], white_mat=M["glow_yellow"], pupil_mat=M["pupil"], shine_mat=M["shine"], brow_mat=M["dark_iron"], brow_angle=0.35))
    chest_parts = [
        mk_sphere("Ab_BeltOrb", radius=0.10, segs=14, rings=10, mat=M["glow_fel"], loc=(0.0, -0.50, 0.54)),
        mk_tube("Ab_BellyScar", [(-0.20, -0.48, 0.94, 0.026), (0.20, -0.48, 0.70, 0.026)], segs=8, mat=M["crimson"]),
    ]
    cleaver = [
        mk_tube("Ab_CleavHaft", [(0.62, -0.18, 0.46, 0.04), (0.74, -0.22, 0.78, 0.042)], segs=8, mat=M["wood"]),
        mk_rounded_box("Ab_Cleaver", size=(0.30, 0.06, 0.52), mat=M["steel"], loc=(0.82, -0.24, 0.96), rot=(0, 0.35, 0), bevel=0.018),
    ]
    hook = [
        mk_tube("Ab_Hook", [(-0.68, -0.18, 0.58, 0.055), (-0.86, -0.28, 0.44, 0.048), (-0.76, -0.34, 0.22, 0.014)], segs=10, mat=M["steel"]),
    ]

    qa = skin_meshes_smooth(arm, [body_mesh], {"head": head_parts, "chest": chest_parts, "arm_r": cleaver, "arm_l": hook})
    print(f"[Abomination] skin QA: unweighted={qa['bind']['meshes']['Ab_BodyMesh']['unweighted_verts']}")
    apply_storybook_npr([o for o in bpy.data.objects if o.type == "MESH"], shadow_tint=(0.56, 0.58, 0.66), rim=0.20, spec=0.0, line_radius=0.0085)
    act = write_action_poses(arm, "Abomination_Walk", _std_walk_poses(amp=0.85, bob=0.04), make_active=True)
    save_blend(os.path.join(SCENE_DIR, "enemy_abomination.blend"))
    _render_action_strip(arm, act, 112, 112, os.path.join(OUT_DIR, "abomination_walk.png"), res_px=288, outline_px=2.3)
    print(f"[Abomination] done in {time.time() - t0:.1f}s")


def main():
    t_all = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(SCENE_DIR, exist_ok=True)
    args = set(sys.argv[sys.argv.index("--") + 1:]) if "--" in sys.argv else set()
    bosses = [
        ("boss_abom", build_boss_abom),
        ("boss_frost_wyrm", build_boss_frost_wyrm),
        ("boss_lich_lord", build_boss_lich_lord),
        ("goblin_bounty", build_boss_goblin_bounty),
        ("infernal", build_boss_infernal),
        ("boss_dreadlord", build_boss_dreadlord),
        ("boss_pit_lord", build_boss_pit_lord),
        ("boss_magma_titan", build_boss_magma_titan),
        ("boss_void_reaper", build_boss_void_reaper),
        ("boss_xp_sage", build_boss_xp_sage),
    ]
    new_boss_keys = {"boss_dreadlord", "boss_pit_lord", "boss_magma_titan", "boss_void_reaper", "boss_xp_sage"}
    enemies = [
        ("grunt", build_enemy_grunt),
        ("ghoul", build_enemy_ghoul),
        ("troll", build_enemy_troll),
        ("knight", build_enemy_knight),
        ("shade", build_enemy_shade),
        ("gargoyle", build_enemy_gargoyle),
        ("abomination", build_enemy_abomination),
    ]
    run_bosses = (not args) or ("bosses" in args)
    run_new_bosses = ("new_bosses" in args)
    run_enemies = (not args) or ("enemies" in args)
    for key, fn in bosses:
        if run_bosses or (run_new_bosses and key in new_boss_keys) or key in args:
            fn()
    for key, fn in enemies:
        if run_enemies or key in args:
            fn()
    print(f"MENAGERIE DONE in {time.time() - t_all:.1f}s")


if __name__ == "__main__":
    main()
