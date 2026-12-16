"""Build all 3 Emerald Loop TD Heroes in Blender 5.3.1 using EL4CTEO/blender-skills:
  1. Blademaster  -> hero_blademaster.png (512x512) + blademaster_anim.png (768x128, 6x128)
  2. Archmage     -> hero_archmage.png    (512x512) + archmage_anim.png    (1728x192, 9x192)
  3. ShadowHunter -> hero_shadow_hunter.png (512x512) + shadow_hunter_anim.png (1728x192, 9x192)

Also saves clean, rigged, animated Blender 5.3 .blend source files into art/blender/scenes/.
"""

import math
import os
import sys
import time

import bpy
import numpy as np

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "sprites", "heroes")
SCENE_DIR = os.path.join(SCRIPT_DIR, "scenes")
sys.path.insert(0, SCRIPT_DIR)

from blender_kit import (  # noqa: E402
    add_storybook_outline_np,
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
    pack_strip_from_renders,
    render_frame_u8,
    reset_scene,
    save_blend,
    save_rgba_u8,
    set_pose_immediate,
    setup_game_camera,
    setup_storybook_lights,
    skin_meshes_smooth,
    write_action_poses,
    _resize_rgba_area,
)


def _shared_mats():
    return {
        # Metals & accents
        "gold": make_painted_mat("M_Gold", hex_srgb("#F5BE38"), hex_srgb("#9C5B12"), hex_srgb("#FFF2A0"), ao_strength=0.35, metallic=0.35, roughness=0.25),
        "gold_trim": make_painted_mat("M_GoldTrim", hex_srgb("#E8A428"), hex_srgb("#884610"), hex_srgb("#FFE88A"), ao_strength=0.32),
        "steel": make_painted_mat("M_Steel", hex_srgb("#B8D4EE"), hex_srgb("#506884"), hex_srgb("#F4FBFF"), ao_strength=0.30, metallic=0.25, roughness=0.22),
        "dark_iron": make_painted_mat("M_DarkIron", hex_srgb("#3C3848"), hex_srgb("#181522"), hex_srgb("#6C667E"), ao_strength=0.40),
        "leather": make_painted_mat("M_Leather", hex_srgb("#683C24"), hex_srgb("#341B0E"), hex_srgb("#9A603B"), ao_strength=0.38),
        "boot_dark": make_painted_mat("M_BootDark", hex_srgb("#2E2A38"), hex_srgb("#14121C"), hex_srgb("#544E68"), ao_strength=0.35),
        "boot_sole": make_painted_mat("M_BootSole", hex_srgb("#C46A28"), hex_srgb("#6C3210"), hex_srgb("#F0984E"), ao_strength=0.30),
        # Skins & Hair
        "orc_skin": make_painted_mat("M_OrcSkin", hex_srgb("#6CB82E"), hex_srgb("#356E14"), hex_srgb("#A2E652"), ao_strength=0.35),
        "human_skin": make_painted_mat("M_HumanSkin", hex_srgb("#F4A476"), hex_srgb("#B65E3C"), hex_srgb("#FFD0AE"), ao_strength=0.32),
        "nose_warm": make_painted_mat("M_NoseWarm", hex_srgb("#EA7E54"), hex_srgb("#A64428"), hex_srgb("#FFB896"), ao_strength=0.25),
        "troll_teal": make_painted_mat("M_TrollTeal", hex_srgb("#2CB4B0"), hex_srgb("#126468"), hex_srgb("#6AEAE2"), ao_strength=0.35),
        "mask_ochre": make_painted_mat("M_MaskOchre", hex_srgb("#D67638"), hex_srgb("#7A3614"), hex_srgb("#F8AE66"), ao_strength=0.35),
        "hair_black": make_painted_mat("M_HairBlack", hex_srgb("#322C42"), hex_srgb("#161222"), hex_srgb("#5A5074"), ao_strength=0.36),
        "beard_white": make_painted_mat("M_BeardWhite", hex_srgb("#F0F4FA"), hex_srgb("#9AB0CC"), hex_srgb("#FFFFFF"), ao_strength=0.30),
        "flame_red": make_painted_mat("M_FlameRed", hex_srgb("#E83C26"), hex_srgb("#8C1414"), hex_srgb("#FF8A44"), ao_strength=0.30),
        "flame_orange": make_painted_mat("M_FlameOrange", hex_srgb("#FF9E24"), hex_srgb("#B84610"), hex_srgb("#FFE268"), ao_strength=0.25),
        # Fabrics
        "crimson": make_painted_mat("M_Crimson", hex_srgb("#CE2828"), hex_srgb("#6E1016"), hex_srgb("#F65C4E"), ao_strength=0.38),
        "crimson_dark": make_painted_mat("M_CrimsonDark", hex_srgb("#9E1C24"), hex_srgb("#4A0A12"), hex_srgb("#D44042"), ao_strength=0.40),
        "royal_blue": make_painted_mat("M_RoyalBlue", hex_srgb("#225CD8"), hex_srgb("#102874"), hex_srgb("#58A2FF"), ao_strength=0.36),
        "hat_cyan": make_painted_mat("M_HatCyan", hex_srgb("#2C9AF4"), hex_srgb("#16449E"), hex_srgb("#78D8FF"), ao_strength=0.32),
        "robe_ice": make_painted_mat("M_RobeIce", hex_srgb("#C4D4EE"), hex_srgb("#6A80A6"), hex_srgb("#EEF6FF"), ao_strength=0.32),
        "cape_navy": make_painted_mat("M_CapeNavy", hex_srgb("#1D2D78"), hex_srgb("#0C123E"), hex_srgb("#3A52B4"), ao_strength=0.40),
        "voodoo_purple": make_painted_mat("M_VoodooPurple", hex_srgb("#7A34C8"), hex_srgb("#38126C"), hex_srgb("#B870FF"), ao_strength=0.38),
        "voodoo_dark": make_painted_mat("M_VoodooDark", hex_srgb("#3A2064"), hex_srgb("#180C32"), hex_srgb("#6640A4"), ao_strength=0.40),
        "band_teal": make_painted_mat("M_BandTeal", hex_srgb("#249CA2"), hex_srgb("#0E505A"), hex_srgb("#5CE0E0"), ao_strength=0.32),
        # Unlit / Eyes / Gems / VFX
        "white_eye": make_emissive_mat("M_EyeWhite", hex_srgb("#FFFDF8"), 1.0),
        "pupil": make_emissive_mat("M_Pupil", hex_srgb("#1C1018"), 1.0),
        "shine": make_emissive_mat("M_Shine", hex_srgb("#FFFFFF"), 1.25),
        "mouth_dark": make_emissive_mat("M_MouthDark", hex_srgb("#241216"), 1.0),
        "tooth": make_emissive_mat("M_Tooth", hex_srgb("#FFFBF0"), 1.05),
        "iris_red": make_gem_glow_mat("M_IrisRed", hex_srgb("#FFB638"), hex_srgb("#D82C1E"), 1.05),
        "iris_cyan": make_gem_glow_mat("M_IrisCyan", hex_srgb("#88F8FF"), hex_srgb("#1478E8"), 1.12),
        "iris_yellow": make_gem_glow_mat("M_IrisYellow", hex_srgb("#FFFF70"), hex_srgb("#E0B814"), 1.12),
        "gem_ruby": make_gem_glow_mat("M_GemRuby", hex_srgb("#FFE278"), hex_srgb("#E82820"), 1.18),
        "gem_arcane": make_gem_glow_mat("M_GemArcane", hex_srgb("#C0FFFF"), hex_srgb("#18A8FF"), 1.22),
        "gem_emerald": make_gem_glow_mat("M_GemEmerald", hex_srgb("#C6FF70"), hex_srgb("#18C448"), 1.20),
        "gem_violet": make_gem_glow_mat("M_GemViolet", hex_srgb("#F4B8FF"), hex_srgb("#9A2CE8"), 1.20),
        "vfx_slash": make_gem_glow_mat("M_VfxSlash", hex_srgb("#FFF49A"), hex_srgb("#FF8818"), 1.25),
        "vfx_star": make_gem_glow_mat("M_VfxStar", hex_srgb("#E8FFFF"), hex_srgb("#38CCFF"), 1.30),
        "vfx_serpent": make_gem_glow_mat("M_VfxSerpent", hex_srgb("#D4FF88"), hex_srgb("#18D658"), 1.25),
        "paint_white": make_emissive_mat("M_PaintWhite", hex_srgb("#FFF6E0"), 1.05),
        # Portrait backdrops
        "bg_red": make_painted_mat("M_BgRed", hex_srgb("#D8484A"), hex_srgb("#94202C"), hex_srgb("#F27868"), ao_strength=0.12),
        "bg_blue": make_painted_mat("M_BgBlue", hex_srgb("#4A6EC2"), hex_srgb("#22387A"), hex_srgb("#78A4F2"), ao_strength=0.12),
        "bg_purple": make_painted_mat("M_BgPurple", hex_srgb("#9260C8"), hex_srgb("#4C2680"), hex_srgb("#C08CF2"), ao_strength=0.12),
    }


def _hero_biped_bones(extra=None):
    """Q-chibi 2-head-tall hero armature with articulated limbs, big head & secondary bones."""
    bones = [
        ("root", (0, 0, 0.0), (0, 0, 0.20), None, False),
        ("pelvis", (0, 0, 0.42), (0, 0, 0.62), "root", False),
        ("spine", (0, 0, 0.62), (0, 0, 0.90), "pelvis", True),
        ("chest", (0, 0, 0.90), (0, 0, 1.12), "spine", True),
        ("head", (0, 0, 1.12), (0, 0, 1.72), "chest", True),
        ("arm_l", (-0.34, 0, 1.00), (-0.58, -0.08, 0.72), "chest", False),
        ("hand_l", (-0.58, -0.08, 0.72), (-0.72, -0.18, 0.64), "arm_l", True),
        ("arm_r", (0.34, 0, 1.00), (0.58, -0.08, 0.72), "chest", False),
        ("hand_r", (0.58, -0.08, 0.72), (0.76, -0.18, 0.74), "arm_r", True),
        ("leg_l", (-0.18, 0, 0.44), (-0.20, 0, 0.08), "pelvis", False),
        ("leg_r", (0.18, 0, 0.44), (0.20, 0, 0.08), "pelvis", False),
    ]
    if extra:
        bones.extend(extra)
    return bones


def _build_portrait_stage(prefix, bg_mat, rim_mat, glow_mat):
    """Build storybook circular halo medallion + glowing base pedestal (visible only in 512x512 portrait)."""
    col = bpy.data.collections.new(f"{prefix}_PortraitStage")
    bpy.context.scene.collection.children.link(col)
    objs = []
    # Glowing elliptical pedestal under feet
    ped = mk_lathe(
        f"{prefix}_Pedestal",
        [(0.0, 0.0), (0.98, 0.0), (1.02, 0.04), (0.94, 0.09), (0.0, 0.09)],
        segs=36, mat=rim_mat, loc=(0.0, 0.02, -0.06), oval_xy=(1.0, 0.85),
    )
    ped_in = mk_lathe(
        f"{prefix}_PedestalGlow",
        [(0.0, 0.0), (0.82, 0.0), (0.82, 0.04), (0.0, 0.04)],
        segs=36, mat=glow_mat, loc=(0.0, 0.02, 0.005), oval_xy=(1.0, 0.85),
    )
    # Circular storybook halo disc behind hero
    disc = mk_lathe(
        f"{prefix}_HaloDisc",
        [(0.0, -0.02), (1.06, -0.02), (1.06, 0.02), (0.0, 0.02)],
        segs=40, mat=bg_mat, loc=(0.0, 0.68, 1.05), rot=(math.radians(90.0), 0.0, 0.0),
    )
    ring = mk_torus(
        f"{prefix}_HaloRing", major_r=1.08, minor_r=0.042, major_s=40, minor_s=12,
        mat=rim_mat, loc=(0.0, 0.64, 1.05), rot=(math.radians(90.0), 0.0, 0.0),
    )
    for o in (ped, ped_in, disc, ring):
        bpy.context.scene.collection.objects.unlink(o)
        col.objects.link(o)
        objs.append(o)
    return col, objs


def _set_stage_visible(col, visible):
    for o in col.objects:
        o.hide_render = not visible
        o.hide_viewport = not visible


def _set_objs_visible(objs, visible):
    for o in objs:
        o.hide_render = not visible
        o.hide_viewport = not visible


def _render_portrait_512(out_path):
    raw = render_frame_u8(res_px=768)
    ys, xs = np.where(raw[:, :, 3] > 8)
    if len(xs) == 0:
        return
    x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
    crop = raw[y0:y1, x0:x1]
    ch, cw = crop.shape[:2]
    max_s = 468
    sc_f = min(max_s / float(cw), max_s / float(ch))
    nw, nh = max(1, int(round(cw * sc_f))), max(1, int(round(ch * sc_f)))
    res = _resize_rgba_area(crop, nw, nh)
    canvas = np.zeros((512, 512, 4), dtype=np.uint8)
    ox = (512 - nw) // 2
    oy = (512 - nh) // 2 + 4
    oy = max(12, min(512 - 12 - nh, oy))
    canvas[oy:oy + nh, ox:ox + nw] = res
    canvas = add_storybook_outline_np(canvas, radius_px=4.2)
    save_rgba_u8(canvas, out_path)


# ===========================================================================
# HERO 1: BLADEMASTER (剑圣)
# ===========================================================================

def build_and_render_blademaster():
    t0 = time.time()
    reset_scene(samples=36, res_x=384, res_y=384)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.75, pitch_deg=14.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.00))
    M = _shared_mats()

    arm = create_armature("BlademasterRig", _hero_biped_bones([
        ("ponytail", (-0.18, 0.24, 1.66), (-0.54, 0.42, 1.98), "head", False),
        ("banner", (-0.28, 0.30, 1.05), (-0.52, 0.36, 2.05), "chest", False),
        ("vfx_arc", (0.0, 0.0, 0.65), (0.0, -0.5, 0.65), "root", False),
    ]))

    deform_parts = []
    # Smooth organic Q-chibi boots & legs
    for side in (-1, 1):
        sx = side * 0.19
        deform_parts.append(mk_capsule(f"BM_Leg_{side}", radius=0.11, height=0.22, segs=18, mat=M["crimson"], loc=(sx, 0.0, 0.30)))
        deform_parts.append(mk_lathe(
            f"BM_Boot_{side}",
            [(0.0, 0.0), (0.14, 0.0), (0.15, 0.06), (0.13, 0.14), (0.11, 0.18), (0.0, 0.18)],
            segs=18, mat=M["boot_dark"], loc=(sx, -0.04, 0.01), oval_xy=(0.95, 1.25),
        ))
        deform_parts.append(mk_torus(f"BM_BootTrim_{side}", major_r=0.125, minor_r=0.025, mat=M["boot_sole"], loc=(sx, -0.04, 0.04), scale=(0.95, 1.25, 1.0)))

    # Flowing samurai hakama skirt (lathe with sculpted hem!)
    deform_parts.append(mk_lathe(
        "BM_Skirt",
        [(0.0, 0.20), (0.44, 0.20), (0.41, 0.34), (0.36, 0.52), (0.31, 0.66), (0.0, 0.66)],
        segs=24, mat=M["crimson"], loc=(0.0, 0.0, 0.04), oval_xy=(1.08, 0.92), subsurf=1,
    ))
    # Front tasset flap with gold border
    deform_parts.append(mk_cape("BM_Tasset", top_w=0.24, bot_w=0.28, height=0.38, depth_curve=-0.06, thickness=0.03, mat=M["crimson_dark"], loc=(0.0, -0.32, 0.62)))
    # Organic rounded torso & muscular shoulders
    deform_parts.append(mk_lathe(
        "BM_Torso",
        [(0.0, 0.58), (0.31, 0.60), (0.36, 0.80), (0.39, 0.98), (0.32, 1.12), (0.0, 1.15)],
        segs=24, mat=M["orc_skin"], loc=(0.0, 0.0, 0.0), oval_xy=(1.10, 0.88), subsurf=1,
    ))
    # Gold belt + dark chest wrap
    deform_parts.append(mk_torus("BM_Belt", major_r=0.34, minor_r=0.055, mat=M["gold"], loc=(0.0, 0.0, 0.64), scale=(1.08, 0.90, 1.0)))
    # Smooth organic arms & hands
    for side in (-1, 1):
        deform_parts.append(mk_tube(
            f"BM_Arm_{side}",
            [(side * 0.32, 0.0, 0.98, 0.115), (side * 0.48, -0.05, 0.82, 0.105), (side * 0.62, -0.14, 0.68, 0.105)],
            segs=16, mat=M["orc_skin"],
        ))
        deform_parts.append(mk_sphere(f"BM_Fist_{side}", radius=0.125, segs=18, rings=12, mat=M["orc_skin"], loc=(side * 0.66, -0.17, 0.65)))
        deform_parts.append(mk_torus(f"BM_Bracer_{side}", major_r=0.118, minor_r=0.036, mat=M["gold"], loc=(side * 0.56, -0.10, 0.74), rot=(0.3, side * 0.6, 0)))

    body_mesh = join_meshes(deform_parts, "BM_Body")

    # Sculpted Head & Expressive Q-Chibi Face (rigidly bound to `head` bone)
    head_parts = []
    hc = (0.0, 0.0, 1.46)
    hr = 0.44
    # Rounded chibi orc head (slightly wider cheeks)
    head_parts.append(mk_sphere("BM_Head", radius=hr, segs=28, rings=20, mat=M["orc_skin"], loc=hc, scale=(1.08, 0.96, 0.96)))
    # Cute green nose bump
    head_parts.append(mk_sphere("BM_Nose", radius=0.075, segs=14, rings=10, mat=M["orc_skin"], loc=(0.0, -hr * 0.92, hc[2] - 0.06), scale=(1.1, 0.7, 0.8)))
    # Expressive open fierce mouth + lower tusks + goatee beard!
    head_parts.append(mk_sphere("BM_Mouth", radius=0.17, segs=18, rings=12, mat=M["mouth_dark"], loc=(0.0, -hr * 0.78, hc[2] - 0.21), scale=(1.25, 0.50, 0.58)))
    for side in (-1, 1):
        head_parts.append(mk_tube(
            f"BM_Tusk_{side}",
            [(side * 0.145, -hr * 0.86, hc[2] - 0.24, 0.042), (side * 0.165, -hr * 0.96, hc[2] - 0.13, 0.012)],
            segs=10, mat=M["tooth"],
        ))
        # Pointed orc ears + gold hoop earrings
        head_parts.append(mk_tube(
            f"BM_Ear_{side}",
            [(side * 0.42, 0.0, hc[2] - 0.02, 0.095), (side * 0.60, 0.04, hc[2] + 0.09, 0.045), (side * 0.69, 0.06, hc[2] + 0.14, 0.014)],
            segs=10, mat=M["orc_skin"], flatten_y=0.55,
        ))
        head_parts.append(mk_torus(f"BM_Earring_{side}", major_r=0.062, minor_r=0.022, mat=M["gold"], loc=(side * 0.49, -0.02, hc[2] - 0.11), rot=(0.0, math.radians(75 * side), 0.0)))
    # Chin goatee
    head_parts.append(mk_tube(
        "BM_Goatee",
        [(0.0, -hr * 0.74, hc[2] - 0.30, 0.14), (0.0, -hr * 0.72, hc[2] - 0.40, 0.10), (0.0, -hr * 0.65, hc[2] - 0.46, 0.03)],
        segs=12, mat=M["hair_black"], flatten_y=0.55,
    ))
    # War paint cheek stripes
    for side in (-1, 1):
        head_parts.append(mk_tube(
            f"BM_Stripe_{side}",
            [(side * 0.22, -hr * 0.88, hc[2] - 0.13, 0.022), (side * 0.36, -hr * 0.76, hc[2] - 0.10, 0.016)],
            segs=8, mat=M["crimson"],
        ))
    # Expressive eyes + fierce brows!
    head_parts.extend(mk_chibi_eyes(
        "BM", hc, hr, eye_sep=0.165, eye_z_off=0.01, eye_scale=1.12,
        iris_mat=M["iris_red"], white_mat=M["white_eye"], pupil_mat=M["pupil"],
        shine_mat=M["shine"], brow_mat=M["hair_black"], brow_angle=0.35,
    ))
    # Sweeping black hair dome + bangs + red headband + ruby forehead gem
    head_parts.append(mk_sphere("BM_HairCap", radius=hr * 1.06, segs=28, rings=20, mat=M["hair_black"], loc=(0.0, 0.04, hc[2] + 0.11), scale=(1.08, 1.02, 0.86)))
    # Swept side bangs tucked cleanly below headband
    head_parts.append(mk_tube(
        "BM_BangL",
        [(-0.08, -hr * 0.72, hc[2] + 0.22, 0.10), (-0.26, -hr * 0.80, hc[2] + 0.16, 0.095), (-0.42, -hr * 0.56, hc[2] + 0.02, 0.035)],
        segs=10, mat=M["hair_black"], flatten_y=0.55,
    ))
    head_parts.append(mk_tube(
        "BM_BangR",
        [(0.08, -hr * 0.72, hc[2] + 0.22, 0.10), (0.28, -hr * 0.76, hc[2] + 0.16, 0.09), (0.43, -hr * 0.52, hc[2] + 0.04, 0.032)],
        segs=10, mat=M["hair_black"], flatten_y=0.55,
    ))
    head_parts.append(mk_torus("BM_Headband", major_r=hr * 1.03, minor_r=0.056, mat=M["crimson"], loc=(0.0, 0.00, hc[2] + 0.25), rot=(0.12, 0, 0), scale=(1.07, 0.98, 1.0)))
    head_parts.append(mk_crystal("BM_HeadGem", radius=0.085, height=0.19, segs=4, mat=M["gem_ruby"], loc=(0.0, -hr * 1.07, hc[2] + 0.25), rot=(0.12, 0, math.radians(45))))
    head_parts.append(mk_torus("BM_HeadGemRim", major_r=0.086, minor_r=0.022, mat=M["gold"], loc=(0.0, -hr * 1.03, hc[2] + 0.25), rot=(math.radians(90), 0, 0)))

    # Flowing black topknot ponytail (attached to `ponytail` secondary bone!)
    pony_parts = [
        mk_torus("BM_HairTie", major_r=0.11, minor_r=0.042, mat=M["crimson"], loc=(-0.16, 0.20, hc[2] + 0.36), rot=(0.4, 0.4, 0)),
        mk_tube("BM_Pony1", [(-0.18, 0.22, hc[2] + 0.38, 0.14), (-0.38, 0.34, hc[2] + 0.54, 0.19), (-0.64, 0.42, hc[2] + 0.58, 0.13), (-0.82, 0.44, hc[2] + 0.48, 0.02)], segs=12, mat=M["hair_black"]),
        mk_tube("BM_Pony2", [(-0.20, 0.24, hc[2] + 0.36, 0.11), (-0.42, 0.30, hc[2] + 0.42, 0.14), (-0.70, 0.34, hc[2] + 0.34, 0.02)], segs=10, mat=M["hair_black"]),
        mk_tube("BM_Pony3", [(-0.16, 0.24, hc[2] + 0.40, 0.10), (-0.30, 0.42, hc[2] + 0.62, 0.13), (-0.52, 0.48, hc[2] + 0.72, 0.02)], segs=10, mat=M["hair_black"]),
    ]

    # Prayer beads + ornate samurai right pauldron (on `chest` / `arm_l`)
    chest_parts = [
        mk_crystal("BM_BeltGem", radius=0.075, height=0.16, segs=4, mat=M["gem_ruby"], loc=(0.0, -0.35, 0.64), rot=(0, 0, math.radians(45))),
    ]
    for i in range(7):
        a = -math.pi * 0.58 + i * (math.pi * 1.16 / 6.0)
        chest_parts.append(mk_sphere(
            f"BM_Bead_{i}", radius=0.068, segs=14, rings=10,
            mat=M["gold"] if i % 2 == 0 else M["crimson"],
            loc=(math.sin(a) * 0.34, -math.cos(a) * 0.28, 1.04 - math.cos(a) * 0.08),
        ))

    # Huge ornate gold-spiked Samurai Pauldron on viewer-left shoulder (`arm_l`)
    pauldron_parts = [
        mk_sphere("BM_Pauldron", radius=0.25, segs=20, rings=14, mat=M["crimson"], loc=(-0.38, -0.02, 1.05), scale=(1.15, 0.95, 0.78)),
        mk_torus("BM_PauldronRim", major_r=0.25, minor_r=0.042, mat=M["gold"], loc=(-0.39, -0.02, 0.99), rot=(0.1, -0.35, 0), scale=(1.12, 0.95, 1.0)),
        mk_crystal("BM_PauldronGem", radius=0.08, height=0.16, segs=4, mat=M["gem_ruby"], loc=(-0.44, -0.22, 1.04), rot=(0.2, -0.3, math.radians(45))),
        mk_tube("BM_Spike1", [(-0.42, 0.0, 1.16, 0.055), (-0.56, 0.02, 1.38, 0.01)], segs=8, mat=M["gold"]),
        mk_tube("BM_Spike2", [(-0.30, 0.02, 1.20, 0.052), (-0.36, 0.04, 1.42, 0.01)], segs=8, mat=M["gold"]),
    ]

    # Iconic War Banner on back (`banner` bone)
    banner_parts = [
        mk_tube("BM_Pole", [(-0.28, 0.28, 0.75, 0.036), (-0.34, 0.34, 2.22, 0.032)], segs=10, mat=M["gold_trim"]),
        mk_crystal("BM_PoleTip", radius=0.075, height=0.20, segs=4, mat=M["gold"], loc=(-0.34, 0.34, 2.30)),
        mk_tube("BM_Crossbar", [(-0.34, 0.34, 2.08, 0.030), (-0.98, 0.36, 2.06, 0.026)], segs=8, mat=M["gold_trim"]),
        mk_cape("BM_FlagCloth", top_w=0.62, bot_w=0.58, height=0.82, depth_curve=0.06, thickness=0.028, sway_x=-0.04, mat=M["crimson"], loc=(-0.66, 0.36, 2.06)),
        mk_torus("BM_FlagSun", major_r=0.12, minor_r=0.036, mat=M["gold"], loc=(-0.66, 0.32, 1.72), rot=(math.radians(90), 0, 0)),
        mk_sphere("BM_FlagSunCore", radius=0.095, segs=16, rings=12, mat=M["gem_ruby"], loc=(-0.66, 0.31, 1.72), scale=(1.0, 0.5, 1.0)),
    ]

    # Heroic Katana Blade in right hand (`hand_r` bone)
    sword_parts = [
        mk_tube("BM_Hilt", [(0.42, -0.22, 0.52, 0.044), (0.68, -0.20, 0.68, 0.048)], segs=10, mat=M["dark_iron"]),
        mk_sphere("BM_Pommel", radius=0.068, segs=14, rings=10, mat=M["gold"], loc=(0.40, -0.23, 0.50)),
        mk_rounded_box("BM_Guard", size=(0.14, 0.24, 0.24), mat=M["gold"], loc=(0.72, -0.20, 0.72), rot=(0, math.radians(52), 0), bevel=0.025),
        mk_crystal("BM_GuardGem", radius=0.062, height=0.13, segs=4, mat=M["gem_ruby"], loc=(0.72, -0.32, 0.72)),
        mk_blade("BM_Blade", length=1.18, base_w=0.16, mid_w=0.19, thick=0.055, curve_x=0.10, mat=M["steel"], loc=(0.74, -0.20, 0.74), rot=(0.0, math.radians(52), -0.10)),
    ]

    # Bladestorm golden-orange energy slash arc (shown only on frames 2-5!)
    vfx_parts = [
        mk_lathe(
            "BM_StormArc",
            [(0.62, -0.02), (1.18, -0.05), (1.28, 0.0), (1.18, 0.05), (0.62, 0.02)],
            segs=24, mat=M["vfx_slash"], loc=(0.0, 0.0, 0.62), arc_rad=math.pi * 1.45, rot=(0.18, 0.0, -0.4),
        ),
    ]

    # Smooth skin continuous body via EL4CTEO bind_mesh + bind rigid accessories + run rig_check!
    qa = skin_meshes_smooth(
        arm,
        deform_meshes=[body_mesh],
        rigid_map={
            "head": head_parts,
            "ponytail": pony_parts,
            "chest": chest_parts,
            "arm_l": pauldron_parts,
            "banner": banner_parts,
            "hand_r": sword_parts,
            "vfx_arc": vfx_parts,
        },
    )
    print(f"[Blademaster] skin QA: unweighted={qa['bind']['meshes']['BM_Body']['unweighted_verts']}")

    # Portrait stage (visible only during 512x512 portrait render)
    stage_col, stage_objs = _build_portrait_stage("BM", M["bg_red"], M["gold"], M["crimson"])

    # Apply EL4CTEO/blender-skills NPR Toon + Line Art!
    all_meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    apply_storybook_npr(all_meshes, shadow_tint=(0.66, 0.54, 0.70), rim=0.22, spec=0.0, line_radius=0.008)

    # 6 combat frames matching blademaster_anim.png (768x128) — upright heroic silhouette!
    combat_poses = [
        # 0: Battle stride ready
        (1, {"pelvis": {"loc": (0, 0, 0.02), "rot": (2, 0, 6)}, "chest": {"rot": (2, 0, -4)}, "leg_l": {"rot": (22, 0, 0)}, "leg_r": {"rot": (-20, 0, 0)}, "arm_r": {"rot": (-8, 0, 12)}, "arm_l": {"rot": (14, 0, -8)}, "banner": {"rot": (4, 6, 0)}, "ponytail": {"rot": (4, 0, 6)}}),
        # 1: Leap / raise blade skyward!
        (2, {"pelvis": {"loc": (0, 0, 0.14), "rot": (-4, 0, -8)}, "chest": {"rot": (-4, 0, -6)}, "head": {"rot": (4, 0, 10)}, "leg_l": {"rot": (-16, 0, 0)}, "leg_r": {"rot": (24, 0, 0)}, "arm_r": {"rot": (34, -22, 32)}, "hand_r": {"rot": (18, 0, 18)}, "arm_l": {"rot": (-18, 0, -16)}, "banner": {"rot": (-8, -8, 0)}, "ponytail": {"rot": (-10, 0, -8)}}),
        # 2: Forward cleave + storm arc start
        (3, {"pelvis": {"loc": (0, 0, 0.00), "rot": (4, 0, 18)}, "chest": {"rot": (4, 0, 14)}, "head": {"rot": (-4, 0, -18)}, "leg_l": {"rot": (-24, 0, 0)}, "leg_r": {"rot": (26, 0, 0)}, "arm_r": {"rot": (-18, 22, -28)}, "hand_r": {"rot": (-8, 12, -20)}, "arm_l": {"rot": (16, 0, 16)}, "banner": {"rot": (8, 14, 0)}, "vfx_arc": {"rot": (0, 0, -25)}}),
        # 3: Bladestorm spin mid-1 (upright fierce gaze!)
        (4, {"pelvis": {"loc": (0, 0, 0.05), "rot": (2, 0, 26)}, "chest": {"rot": (2, 0, 16)}, "head": {"rot": (-2, 0, -32)}, "leg_l": {"rot": (18, 0, 0)}, "leg_r": {"rot": (-16, 0, 0)}, "arm_r": {"rot": (-12, 24, -40)}, "hand_r": {"rot": (-6, 16, -24)}, "arm_l": {"rot": (-14, 0, 22)}, "banner": {"rot": (10, -18, 16)}, "ponytail": {"rot": (6, 0, -20)}, "vfx_arc": {"rot": (0, 0, 60)}}),
        # 4: Bladestorm spin reverse
        (5, {"pelvis": {"loc": (0, 0, 0.05), "rot": (2, 0, -24)}, "chest": {"rot": (2, 0, -16)}, "head": {"rot": (-2, 0, 30)}, "leg_l": {"rot": (-20, 0, 0)}, "leg_r": {"rot": (22, 0, 0)}, "arm_r": {"rot": (12, -26, 38)}, "hand_r": {"rot": (8, -18, 24)}, "arm_l": {"rot": (22, 0, -18)}, "banner": {"rot": (-8, 18, -16)}, "ponytail": {"rot": (-6, 0, 22)}, "vfx_arc": {"rot": (0, 0, 175)}}),
        # 5: Follow-through recovery
        (6, {"pelvis": {"loc": (0, 0, 0.00), "rot": (2, 0, 10)}, "chest": {"rot": (2, 0, 6)}, "head": {"rot": (-2, 0, -10)}, "leg_l": {"rot": (12, 0, 0)}, "leg_r": {"rot": (-12, 0, 0)}, "arm_r": {"rot": (-4, 8, -10)}, "arm_l": {"rot": (10, 0, -6)}, "banner": {"rot": (6, 8, 0)}, "vfx_arc": {"rot": (0, 0, 270)}}),
    ]
    write_action_poses(arm, "Blademaster_Combat", combat_poses, make_active=True)

    # Save editable .blend source file!
    _set_stage_visible(stage_col, False)
    _set_objs_visible(vfx_parts, True)
    save_blend(os.path.join(SCENE_DIR, "hero_blademaster.blend"))

    # Render 6-frame combat strip (768x128)
    raw_frames = []
    for idx, (fnum, _) in enumerate(combat_poses):
        bpy.context.scene.frame_set(fnum)
        _set_objs_visible(vfx_parts, idx >= 2)
        raw_frames.append(render_frame_u8(res_px=320))
    strip = pack_strip_from_renders(raw_frames, cell_w=128, cell_h=128, pad_px=4, outline_px=2.3, fill_ratio=0.92)
    save_rgba_u8(strip, os.path.join(OUT_DIR, "blademaster_anim.png"))

    # Render 512x512 Portrait with storybook halo & pedestal!
    _set_stage_visible(stage_col, True)
    _set_objs_visible(vfx_parts, False)
    setup_game_camera(ortho_scale=2.65, pitch_deg=10.0, yaw_deg=-14.0, target=(0.0, 0.0, 1.08))
    set_pose_immediate(arm, {
        "pelvis": {"rot": (2, 0, 6)},
        "chest": {"rot": (2, 0, -4)},
        "head": {"rot": (2, 0, -4)},
        "arm_r": {"rot": (-18, 8, -14)},
        "hand_r": {"rot": (-10, 0, -8)},
        "arm_l": {"rot": (20, 0, 18)},
        "banner": {"rot": (4, 6, 0)},
        "ponytail": {"rot": (6, 0, 8)},
    })
    _render_portrait_512(os.path.join(OUT_DIR, "hero_blademaster.png"))
    print(f"[Blademaster] done in {time.time() - t0:.1f}s")


# ===========================================================================
# HERO 2: ARCHMAGE (大法师)
# ===========================================================================

def build_and_render_archmage():
    t0 = time.time()
    reset_scene(samples=36, res_x=384, res_y=384)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.95, pitch_deg=14.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.08))
    M = _shared_mats()

    arm = create_armature("ArchmageRig", _hero_biped_bones([
        ("hat", (0.0, 0.0, 1.72), (0.0, 0.10, 2.38), "head", False),
        ("beard", (0.0, -0.34, 1.24), (0.0, -0.44, 0.80), "head", False),
        ("cape", (0.0, 0.24, 1.04), (0.0, 0.46, 0.26), "chest", False),
        ("orb", (-0.64, -0.26, 1.08), (-0.64, -0.26, 1.38), "hand_l", False),
        ("star_wheel", (0.0, -0.05, 2.32), (0.0, -0.05, 2.68), "root", False),
    ]))

    deform_parts = []
    # Cute sturdy mage boots
    for side in (-1, 1):
        sx = side * 0.18
        deform_parts.append(mk_lathe(
            f"AM_Boot_{side}",
            [(0.0, 0.0), (0.14, 0.0), (0.15, 0.06), (0.13, 0.16), (0.0, 0.16)],
            segs=18, mat=M["boot_dark"], loc=(sx, -0.04, 0.01), oval_xy=(1.0, 1.25),
        ))
        deform_parts.append(mk_torus(f"AM_Sole_{side}", major_r=0.13, minor_r=0.025, mat=M["boot_sole"], loc=(sx, -0.04, 0.04), scale=(1.0, 1.25, 1.0)))
        deform_parts.append(mk_capsule(f"AM_Leg_{side}", radius=0.10, height=0.20, segs=14, mat=M["cape_navy"], loc=(sx, 0.0, 0.28)))

    # Flowing layered royal mage robe
    deform_parts.append(mk_lathe(
        "AM_RobeBase",
        [(0.0, 0.18), (0.44, 0.18), (0.41, 0.36), (0.37, 0.56), (0.35, 0.82), (0.34, 1.06), (0.0, 1.12)],
        segs=24, mat=M["robe_ice"], loc=(0.0, 0.0, 0.02), oval_xy=(1.06, 0.92), subsurf=1,
    ))
    deform_parts.append(mk_lathe(
        "AM_Tunic",
        [(0.0, 0.62), (0.38, 0.64), (0.39, 0.86), (0.36, 1.06), (0.0, 1.10)],
        segs=24, mat=M["dark_iron"], loc=(0.0, 0.0, 0.0), oval_xy=(1.08, 0.94),
    ))
    deform_parts.append(mk_torus("AM_Belt", major_r=0.36, minor_r=0.052, mat=M["gold"], loc=(0.0, 0.0, 0.66), scale=(1.08, 0.92, 1.0)))
    # Wide wizard sleeves & warm plump hands
    for side in (-1, 1):
        deform_parts.append(mk_tube(
            f"AM_Sleeve_{side}",
            [(side * 0.30, 0.0, 0.98, 0.125), (side * 0.48, -0.06, 0.84, 0.145), (side * 0.60, -0.14, 0.72, 0.165)],
            segs=16, mat=M["royal_blue"],
        ))
        deform_parts.append(mk_torus(f"AM_Cuff_{side}", major_r=0.145, minor_r=0.036, mat=M["gold"], loc=(side * 0.58, -0.13, 0.73), rot=(0.2, side * 0.65, 0)))
        deform_parts.append(mk_sphere(f"AM_Hand_{side}", radius=0.12, segs=16, rings=12, mat=M["human_skin"], loc=(side * 0.66, -0.18, 0.69)))

    # Flowing deep-blue wizard cape (included in smooth skinning!)
    deform_parts.append(mk_cape("AM_Cape", top_w=0.64, bot_w=1.08, height=0.88, depth_curve=0.34, thickness=0.036, mat=M["cape_navy"], loc=(0.0, 0.22, 1.04)))
    body_mesh = join_meshes(deform_parts, "AM_Body")

    # Head & expressive glowing arcane blue eyes + warm round nose
    hc = (0.0, 0.0, 1.40)
    hr = 0.42
    head_parts = [
        mk_sphere("AM_Head", radius=hr, segs=26, rings=18, mat=M["human_skin"], loc=hc, scale=(1.06, 0.96, 0.95)),
        mk_sphere("AM_Nose", radius=0.095, segs=16, rings=12, mat=M["nose_warm"], loc=(0.0, -hr * 0.98, hc[2] - 0.04), scale=(1.15, 0.85, 0.85)),
        mk_sphere("AM_SideHairL", radius=0.16, segs=14, rings=10, mat=M["beard_white"], loc=(-0.36, 0.04, hc[2] - 0.04)),
        mk_sphere("AM_SideHairR", radius=0.16, segs=14, rings=10, mat=M["beard_white"], loc=(0.36, 0.04, hc[2] - 0.04)),
    ]
    head_parts.extend(mk_chibi_eyes(
        "AM", hc, hr, eye_sep=0.165, eye_z_off=0.02, eye_scale=1.22,
        iris_mat=M["iris_cyan"], white_mat=M["white_eye"], pupil_mat=M["pupil"],
        shine_mat=M["shine"], brow_mat=M["beard_white"], brow_angle=0.16, glow_only=False,
    ))

    # Luxurious billowing white wizard beard & sculpted mustache (`beard` bone)
    beard_parts = [
        # Sweeping handlebar mustache
        mk_tube("AM_MustL", [(-0.04, -hr * 0.96, hc[2] - 0.13, 0.085), (-0.24, -hr * 0.90, hc[2] - 0.16, 0.095), (-0.42, -hr * 0.68, hc[2] - 0.10, 0.025)], segs=12, mat=M["beard_white"]),
        mk_tube("AM_MustR", [(0.04, -hr * 0.96, hc[2] - 0.13, 0.085), (0.24, -hr * 0.90, hc[2] - 0.16, 0.095), (0.42, -hr * 0.68, hc[2] - 0.10, 0.025)], segs=12, mat=M["beard_white"]),
        # Lush layered flowing beard tufts
        mk_tube("AM_BeardCenter", [(0.0, -hr * 0.78, hc[2] - 0.18, 0.24), (-0.04, -hr * 0.86, hc[2] - 0.42, 0.21), (-0.12, -hr * 0.82, hc[2] - 0.64, 0.04)], segs=14, mat=M["beard_white"], flatten_y=0.62),
        mk_tube("AM_BeardL", [(-0.18, -hr * 0.70, hc[2] - 0.18, 0.17), (-0.28, -hr * 0.72, hc[2] - 0.40, 0.14), (-0.34, -hr * 0.62, hc[2] - 0.54, 0.03)], segs=12, mat=M["beard_white"], flatten_y=0.65),
        mk_tube("AM_BeardR", [(0.18, -hr * 0.70, hc[2] - 0.18, 0.17), (0.24, -hr * 0.72, hc[2] - 0.38, 0.13), (0.20, -hr * 0.66, hc[2] - 0.52, 0.03)], segs=12, mat=M["beard_white"], flatten_y=0.65),
    ]

    # Iconic oversized curved wizard hat with wide upturned brim, gold band, crescent & arcane gem (`hat` bone)
    hat_parts = [
        mk_lathe(
            "AM_HatBrim",
            [(0.34, 0.0), (0.58, 0.02), (0.78, 0.08), (0.86, 0.14), (0.78, 0.17), (0.52, 0.10), (0.34, 0.08)],
            segs=32, mat=M["royal_blue"], loc=(0.0, 0.02, hc[2] + 0.22), rot=(0.10, -0.06, 0.0), oval_xy=(1.12, 0.96), subsurf=1,
        ),
        mk_tube(
            "AM_HatCone",
            [(0.0, 0.02, hc[2] + 0.28, 0.46), (-0.04, 0.05, hc[2] + 0.56, 0.38), (-0.12, 0.10, hc[2] + 0.80, 0.22), (-0.26, 0.16, hc[2] + 0.98, 0.04)],
            segs=24, mat=M["hat_cyan"],
        ),
        mk_torus("AM_HatBand", major_r=0.47, minor_r=0.068, mat=M["gold"], loc=(0.0, 0.02, hc[2] + 0.33), rot=(0.10, -0.06, 0.0), scale=(1.08, 0.96, 1.0)),
        mk_crystal("AM_HatGem", radius=0.11, height=0.25, segs=4, mat=M["gem_arcane"], loc=(0.0, -0.49, hc[2] + 0.35), rot=(0.12, 0, math.radians(45))),
        mk_torus("AM_HatGemRim", major_r=0.105, minor_r=0.026, mat=M["gold"], loc=(0.0, -0.46, hc[2] + 0.35), rot=(math.radians(90), 0, 0)),
        mk_torus("AM_HatMoon", major_r=0.09, minor_r=0.026, mat=M["gold"], loc=(0.24, -0.34, hc[2] + 0.56), rot=(math.radians(82), 0, -0.35)),
    ]

    # Belt buckle gem on chest
    chest_parts = [
        mk_crystal("AM_BeltGem", radius=0.085, height=0.17, segs=4, mat=M["gem_arcane"], loc=(0.0, -0.36, 0.66), rot=(0, 0, math.radians(45))),
    ]

    # Golden Crescent Arcane Staff in right hand (`hand_r` bone)
    staff_parts = [
        mk_tube("AM_StaffShaft", [(0.74, -0.18, 0.10, 0.045), (0.76, -0.18, 1.62, 0.048)], segs=12, mat=M["gold"]),
        mk_torus("AM_StaffRing", major_r=0.19, minor_r=0.044, mat=M["gold"], loc=(0.76, -0.18, 1.80), rot=(math.radians(90), 0, 0)),
        mk_crystal("AM_StaffGem", radius=0.15, height=0.34, segs=4, mat=M["gem_arcane"], loc=(0.76, -0.18, 1.82), rot=(0, 0, math.radians(45))),
        mk_tube("AM_StaffTassel", [(0.62, -0.18, 1.60, 0.032), (0.58, -0.18, 1.38, 0.068)], segs=10, mat=M["crimson"]),
    ]

    # Floating Arcane Star Orb (`orb` bone)
    orb_parts = [
        mk_sphere("AM_Orb", radius=0.17, segs=22, rings=16, mat=M["gem_arcane"], loc=(-0.66, -0.26, 1.06)),
        mk_sphere("AM_OrbCore", radius=0.085, segs=14, rings=10, mat=M["shine"], loc=(-0.68, -0.36, 1.10)),
    ]

    # Ultimate Star-Wheel halo (shown only on frames 6-8!)
    ult_parts = [
        mk_torus("AM_StarRing", major_r=0.46, minor_r=0.042, mat=M["vfx_star"], loc=(0.0, -0.05, 2.38), rot=(math.radians(78), 0, 0)),
        mk_crystal("AM_StarCore", radius=0.18, height=0.38, segs=4, mat=M["vfx_star"], loc=(0.0, -0.05, 2.38)),
    ]
    for i in range(6):
        a = math.tau * i / 6.0
        ult_parts.append(mk_crystal(
            f"AM_StarRay_{i}", radius=0.065, height=0.22, segs=4, mat=M["vfx_star"],
            loc=(math.cos(a) * 0.48, -0.05, 2.38 + math.sin(a) * 0.44),
            rot=(0.0, a + math.pi * 0.5, 0.0),
        ))

    qa = skin_meshes_smooth(
        arm,
        deform_meshes=[body_mesh],
        rigid_map={
            "head": head_parts,
            "beard": beard_parts,
            "hat": hat_parts,
            "chest": chest_parts,
            "hand_r": staff_parts,
            "orb": orb_parts,
            "star_wheel": ult_parts,
        },
    )
    print(f"[Archmage] skin QA: unweighted={qa['bind']['meshes']['AM_Body']['unweighted_verts']}")

    stage_col, _ = _build_portrait_stage("AM", M["bg_blue"], M["gold"], M["hat_cyan"])
    all_meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    apply_storybook_npr(all_meshes, shadow_tint=(0.56, 0.58, 0.84), rim=0.22, spec=0.0, line_radius=0.008)

    # 9 frames matching HEROES.md: 0-1 idle, 2-3 move, 4-5 attack, 6-8 ult (star wheel)
    combat_poses = [
        # 0: Idle A
        (1, {"pelvis": {"loc": (0, 0, 0.00)}, "chest": {"rot": (1, 0, 0)}, "beard": {"rot": (2, 0, 0)}, "orb": {"loc": (0, 0, 0.00)}}),
        # 1: Idle B (gentle breath)
        (2, {"pelvis": {"loc": (0, 0, 0.04)}, "chest": {"rot": (-2, 0, 3)}, "head": {"rot": (0, 0, 2)}, "hat": {"rot": (-3, 0, 3)}, "beard": {"rot": (-3, 0, 2)}, "orb": {"loc": (0, 0, 0.08)}, "cape": {"rot": (5, 0, 0)}}),
        # 2: Move stride A
        (3, {"pelvis": {"loc": (0, 0, 0.05), "rot": (3, 0, 8)}, "head": {"rot": (-2, 0, -6)}, "leg_l": {"rot": (24, 0, 0)}, "leg_r": {"rot": (-22, 0, 0)}, "arm_r": {"rot": (-12, 0, 8)}, "arm_l": {"rot": (16, 0, -10)}, "cape": {"rot": (14, 0, 6)}, "hat": {"rot": (4, 0, -4)}}),
        # 3: Move stride B
        (4, {"pelvis": {"loc": (0, 0, 0.02), "rot": (3, 0, -8)}, "head": {"rot": (-2, 0, 6)}, "leg_l": {"rot": (-22, 0, 0)}, "leg_r": {"rot": (24, 0, 0)}, "arm_r": {"rot": (12, 0, -8)}, "arm_l": {"rot": (-14, 0, 10)}, "cape": {"rot": (18, 0, -8)}, "hat": {"rot": (3, 0, 5)}}),
        # 4: Basic attack cast forward (upright eyes locked on target!)
        (5, {"pelvis": {"loc": (0, 0, 0.03), "rot": (3, 0, 12)}, "chest": {"rot": (2, 0, 10)}, "head": {"rot": (-4, 0, -16)}, "arm_r": {"rot": (-36, 12, -20)}, "hand_r": {"rot": (-14, 0, -10)}, "arm_l": {"rot": (-32, -10, 16)}, "orb": {"loc": (-0.10, -0.18, 0.14), "scale": (1.24, 1.24, 1.24)}, "beard": {"rot": (-6, 0, 4)}}),
        # 5: Basic attack recovery
        (6, {"pelvis": {"loc": (0, 0, 0.00), "rot": (1, 0, 4)}, "chest": {"rot": (1, 0, 3)}, "arm_r": {"rot": (-14, 4, -8)}, "arm_l": {"rot": (-12, 0, 8)}, "orb": {"loc": (-0.04, -0.06, 0.05)}}),
        # 6: Ult wind-up (summon star wheel)
        (7, {"pelvis": {"loc": (0, 0, 0.04), "rot": (-4, 0, 0)}, "chest": {"rot": (-6, 0, 0)}, "head": {"rot": (2, 0, 0)}, "arm_r": {"rot": (-40, -10, 14)}, "arm_l": {"rot": (-40, 10, -14)}, "orb": {"loc": (0.10, -0.10, 0.24)}, "cape": {"rot": (16, 0, 0)}, "star_wheel": {"scale": (0.76, 0.76, 0.76), "rot": (0, 0, 0)}}),
        # 7: Ult apex (both hands raised high!)
        (8, {"pelvis": {"loc": (0, 0, 0.10), "rot": (-6, 0, 0)}, "chest": {"rot": (-8, 0, 0)}, "head": {"rot": (4, 0, 0)}, "hat": {"rot": (-5, 0, 0)}, "arm_r": {"rot": (-68, -14, 16)}, "arm_l": {"rot": (-68, 14, -16)}, "orb": {"loc": (0.16, -0.08, 0.34), "scale": (1.28, 1.28, 1.28)}, "cape": {"rot": (24, 0, 0)}, "star_wheel": {"scale": (1.12, 1.12, 1.12), "rot": (0, 28, 0)}}),
        # 8: Ult release pulse!
        (9, {"pelvis": {"loc": (0, 0, 0.05), "rot": (4, 0, 0)}, "chest": {"rot": (4, 0, 0)}, "head": {"rot": (-4, 0, 0)}, "arm_r": {"rot": (-46, 16, -22)}, "arm_l": {"rot": (-46, -16, 22)}, "orb": {"loc": (-0.12, -0.22, 0.20), "scale": (1.35, 1.35, 1.35)}, "cape": {"rot": (22, 0, 0)}, "star_wheel": {"loc": (0, -0.14, 0.10), "scale": (1.25, 1.25, 1.25), "rot": (0, 60, 0)}}),
    ]
    write_action_poses(arm, "Archmage_Combat", combat_poses, make_active=True)

    _set_stage_visible(stage_col, False)
    _set_objs_visible(ult_parts, True)
    save_blend(os.path.join(SCENE_DIR, "hero_archmage.blend"))

    raw_frames = []
    for idx, (fnum, _) in enumerate(combat_poses):
        bpy.context.scene.frame_set(fnum)
        _set_objs_visible(ult_parts, idx >= 6)
        raw_frames.append(render_frame_u8(res_px=384))
    strip = pack_strip_from_renders(raw_frames, cell_w=192, cell_h=192, pad_px=6, outline_px=2.6, fill_ratio=0.92)
    save_rgba_u8(strip, os.path.join(OUT_DIR, "archmage_anim.png"))

    # Render 512x512 portrait
    _set_stage_visible(stage_col, True)
    _set_objs_visible(ult_parts, False)
    setup_game_camera(ortho_scale=2.78, pitch_deg=10.0, yaw_deg=-12.0, target=(0.0, 0.0, 1.12))
    set_pose_immediate(arm, {
        "chest": {"rot": (2, 0, 4)},
        "head": {"rot": (2, 0, -4)},
        "arm_r": {"rot": (-12, 0, 4)},
        "arm_l": {"rot": (-18, 0, -8)},
        "orb": {"loc": (0.02, -0.08, 0.10), "scale": (1.15, 1.15, 1.15)},
        "cape": {"rot": (6, 0, 0)},
    })
    _render_portrait_512(os.path.join(OUT_DIR, "hero_archmage.png"))
    print(f"[Archmage] done in {time.time() - t0:.1f}s")


# ===========================================================================
# HERO 3: SHADOW HUNTER (暗影猎手)
# ===========================================================================

def build_and_render_shadow_hunter():
    t0 = time.time()
    reset_scene(samples=36, res_x=384, res_y=384)
    setup_storybook_lights()
    setup_game_camera(ortho_scale=2.85, pitch_deg=14.0, yaw_deg=-22.0, target=(0.0, 0.0, 1.04))
    M = _shared_mats()

    arm = create_armature("ShadowHunterRig", _hero_biped_bones([
        ("mohawk", (0.0, 0.0, 1.78), (0.0, 0.08, 2.30), "head", False),
        ("cape", (-0.18, 0.24, 1.02), (-0.70, 0.42, 0.34), "chest", False),
        ("serpent", (0.0, -0.18, 1.15), (0.55, -0.50, 2.00), "root", False),
    ]))

    deform_parts = []
    for side in (-1, 1):
        sx = side * 0.18
        deform_parts.append(mk_capsule(f"SH_Leg_{side}", radius=0.105, height=0.22, segs=16, mat=M["voodoo_dark"], loc=(sx, 0.0, 0.30)))
        deform_parts.append(mk_lathe(
            f"SH_Boot_{side}",
            [(0.0, 0.0), (0.14, 0.0), (0.15, 0.06), (0.13, 0.15), (0.0, 0.15)],
            segs=18, mat=M["boot_dark"], loc=(sx, -0.04, 0.01), oval_xy=(1.0, 1.25),
        ))
        deform_parts.append(mk_torus(f"SH_Sole_{side}", major_r=0.13, minor_r=0.025, mat=M["voodoo_purple"], loc=(sx, -0.04, 0.04), scale=(1.0, 1.25, 1.0)))

    # Waist wrap & muscular teal troll torso
    deform_parts.append(mk_lathe(
        "SH_Skirt",
        [(0.0, 0.22), (0.40, 0.22), (0.37, 0.42), (0.32, 0.64), (0.0, 0.64)],
        segs=22, mat=M["voodoo_dark"], loc=(0.0, 0.0, 0.02), oval_xy=(1.06, 0.90), subsurf=1,
    ))
    deform_parts.append(mk_lathe(
        "SH_Torso",
        [(0.0, 0.56), (0.30, 0.58), (0.35, 0.80), (0.38, 1.00), (0.31, 1.12), (0.0, 1.14)],
        segs=24, mat=M["troll_teal"], loc=(0.0, 0.0, 0.0), oval_xy=(1.08, 0.88), subsurf=1,
    ))
    deform_parts.append(mk_torus("SH_Belt", major_r=0.33, minor_r=0.056, mat=M["gold"], loc=(0.0, 0.0, 0.64), scale=(1.08, 0.90, 1.0)))
    # Smooth teal troll arms
    for side in (-1, 1):
        deform_parts.append(mk_tube(
            f"SH_Arm_{side}",
            [(side * 0.32, 0.0, 0.98, 0.11), (side * 0.48, -0.05, 0.82, 0.10), (side * 0.62, -0.14, 0.68, 0.10)],
            segs=16, mat=M["troll_teal"],
        ))
        deform_parts.append(mk_sphere(f"SH_Hand_{side}", radius=0.115, segs=16, rings=12, mat=M["troll_teal"], loc=(side * 0.66, -0.18, 0.66)))
        deform_parts.append(mk_torus(f"SH_Bracer_{side}", major_r=0.115, minor_r=0.036, mat=M["gold"], loc=(side * 0.56, -0.10, 0.74), rot=(0.25, side * 0.6, 0)))

    # Sweeping dramatic purple voodoo cape (in smooth deform mesh!)
    deform_parts.append(mk_cape("SH_Cape", top_w=0.58, bot_w=1.08, height=0.86, depth_curve=0.30, thickness=0.036, sway_x=-0.22, mat=M["voodoo_purple"], loc=(-0.08, 0.22, 1.04)))
    body_mesh = join_meshes(deform_parts, "SH_Body")

    # Head with iconic ochre mask-face, war paint, big yellow hunter eyes, fangs & huge swept teal ears
    hc = (0.0, 0.0, 1.44)
    hr = 0.43
    head_parts = [
        mk_sphere("SH_Head", radius=hr, segs=26, rings=18, mat=M["mask_ochre"], loc=hc, scale=(1.08, 0.94, 0.96)),
        mk_sphere("SH_Mouth", radius=0.15, segs=16, rings=10, mat=M["mouth_dark"], loc=(0.0, -hr * 0.80, hc[2] - 0.20), scale=(1.25, 0.45, 0.48)),
    ]
    for side in (-1, 1):
        # Swept long teal troll ears + dangling gold earrings
        head_parts.append(mk_tube(
            f"SH_Ear_{side}",
            [(side * 0.40, 0.0, hc[2] + 0.02, 0.10), (side * 0.62, 0.04, hc[2] + 0.14, 0.055), (side * 0.82, 0.08, hc[2] + 0.26, 0.014)],
            segs=10, mat=M["troll_teal"], flatten_y=0.50,
        ))
        head_parts.append(mk_sphere(f"SH_Earring_{side}", radius=0.056, segs=14, rings=10, mat=M["gold"], loc=(side * 0.45, -0.02, hc[2] - 0.06)))
        # Upward troll tusks
        head_parts.append(mk_tube(
            f"SH_Tusk_{side}",
            [(side * 0.155, -hr * 0.86, hc[2] - 0.23, 0.038), (side * 0.185, -hr * 0.96, hc[2] - 0.11, 0.011)],
            segs=10, mat=M["tooth"],
        ))
        # White tribal cheek stripes
        head_parts.append(mk_tube(
            f"SH_Tribe_{side}",
            [(side * 0.24, -hr * 0.86, hc[2] - 0.10, 0.020), (side * 0.37, -hr * 0.72, hc[2] - 0.07, 0.014)],
            segs=8, mat=M["paint_white"],
        ))
    head_parts.extend(mk_chibi_eyes(
        "SH", hc, hr, eye_sep=0.165, eye_z_off=-0.01, eye_scale=1.18,
        iris_mat=M["iris_yellow"], white_mat=M["iris_yellow"], pupil_mat=M["pupil"],
        shine_mat=M["shine"], brow_mat=M["voodoo_dark"], brow_angle=0.30, glow_only=False,
    ))
    # Teal headband with central ruby gem & side violet gems
    head_parts.append(mk_torus("SH_Band", major_r=hr * 1.03, minor_r=0.068, mat=M["band_teal"], loc=(0.0, -0.01, hc[2] + 0.23), rot=(0.08, 0, 0), scale=(1.08, 0.95, 1.0)))
    head_parts.append(mk_crystal("SH_BandGemC", radius=0.092, height=0.22, segs=4, mat=M["gem_ruby"], loc=(0.0, -hr * 1.04, hc[2] + 0.24), rot=(0.1, 0, math.radians(45))))
    for side in (-1, 1):
        head_parts.append(mk_sphere(f"SH_BandGem_{side}", radius=0.055, segs=12, rings=10, mat=M["gem_violet"], loc=(side * 0.22, -hr * 0.96, hc[2] + 0.24)))

    # Iconic blazing red-orange full spiky flame hair crown (`mohawk` bone) — lush coverage above headband!
    mohawk_parts = [
        mk_sphere("SH_HairBase", radius=hr * 0.96, segs=24, rings=16, mat=M["flame_orange"], loc=(0.0, 0.02, hc[2] + 0.24), scale=(1.04, 0.92, 0.65)),
    ]
    spikes = [
        (-0.36, -0.04, 1.72, -0.66, 0.00, 2.08, 0.135, M["flame_red"]),
        (-0.24, -0.10, 1.78, -0.44, -0.06, 2.26, 0.155, M["flame_orange"]),
        (-0.08, -0.12, 1.82, -0.14, -0.08, 2.38, 0.165, M["flame_orange"]),
        (0.10, -0.12, 1.82, 0.18, -0.08, 2.36, 0.165, M["flame_red"]),
        (0.26, -0.08, 1.76, 0.48, -0.04, 2.20, 0.150, M["flame_orange"]),
        (0.38, -0.02, 1.70, 0.64, 0.02, 2.02, 0.125, M["flame_red"]),
        # Back second tier flame plumes for full 3D volume
        (-0.22, 0.16, 1.76, -0.42, 0.26, 2.20, 0.140, M["flame_red"]),
        (0.02, 0.18, 1.80, 0.04, 0.28, 2.32, 0.150, M["flame_orange"]),
        (0.24, 0.16, 1.76, 0.44, 0.26, 2.16, 0.135, M["flame_red"]),
    ]
    for i, (x0, y0, z0, x1, y1, z1, r0, mat) in enumerate(spikes):
        xm, ym, zm = (x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.04, (z0 + z1) * 0.5 + 0.08
        mohawk_parts.append(mk_tube(f"SH_Spike_{i}", [(x0, y0, z0, r0), (xm, ym, zm, r0 * 0.72), (x1, y1, z1, 0.016)], segs=10, mat=mat, flatten_y=0.58))

    # Shoulder armor + belt emerald gem
    chest_parts = [
        mk_crystal("SH_BeltGem", radius=0.085, height=0.18, segs=4, mat=M["gem_emerald"], loc=(0.0, -0.34, 0.64), rot=(0, 0, math.radians(45))),
        mk_tube("SH_Tassel", [(0.16, -0.34, 0.56, 0.032), (0.20, -0.36, 0.34, 0.062)], segs=10, mat=M["crimson"]),
    ]
    pauldron_parts = [
        mk_sphere("SH_Pauldron", radius=0.22, segs=18, rings=12, mat=M["voodoo_purple"], loc=(-0.36, -0.02, 1.04), scale=(1.15, 0.95, 0.78)),
        mk_torus("SH_PauldronRim", major_r=0.21, minor_r=0.038, mat=M["gold"], loc=(-0.37, -0.02, 0.99), rot=(0.1, -0.32, 0)),
        mk_sphere("SH_PauldronGem", radius=0.085, segs=14, rings=10, mat=M["gem_emerald"], loc=(-0.40, -0.18, 1.05)),
    ]

    # Glowing Emerald Voodoo Glaive / Warblade (`hand_r` bone)
    glaive_parts = [
        mk_tube("SH_Hilt", [(0.38, -0.22, 0.54, 0.046), (0.68, -0.20, 0.68, 0.050)], segs=10, mat=M["dark_iron"]),
        mk_rounded_box("SH_Guard", size=(0.18, 0.24, 0.24), mat=M["gold"], loc=(0.72, -0.20, 0.72), rot=(0, math.radians(56), 0), bevel=0.025),
        mk_crystal("SH_GuardGem", radius=0.072, height=0.15, segs=4, mat=M["gem_violet"], loc=(0.72, -0.32, 0.72)),
        mk_blade("SH_EmeraldBlade", length=0.98, base_w=0.24, mid_w=0.30, thick=0.075, curve_x=0.06, mat=M["gem_emerald"], loc=(0.76, -0.20, 0.74), rot=(0.0, math.radians(58), -0.12)),
    ]
    # Violet Voodoo Spirit Orb in left hand (`hand_l` bone)
    orb_parts = [
        mk_sphere("SH_SpiritOrb", radius=0.135, segs=18, rings=12, mat=M["gem_violet"], loc=(-0.68, -0.24, 0.76)),
    ]

    # Ultimate Coiling Voodoo Emerald Serpent Spirit (S-curve coil + sculpted cobra hood & head!)
    serp_parts = [
        mk_tube(
            "SH_SerpentBody",
            [
                (-0.55, 0.10, 0.85, 0.035),
                (-0.40, -0.35, 1.15, 0.095),
                (0.15, -0.45, 1.48, 0.115),
                (0.58, -0.25, 1.78, 0.125),
                (0.42, -0.35, 2.08, 0.140),
                (0.76, -0.48, 2.14, 0.135),
                (0.98, -0.54, 2.06, 0.075),
            ],
            segs=14, mat=M["vfx_serpent"],
        ),
        mk_sphere("SH_SerpHood", radius=0.22, segs=18, rings=12, mat=M["vfx_serpent"], loc=(0.56, -0.38, 2.06), scale=(1.25, 0.45, 1.05)),
        mk_sphere("SH_SerpEyeL", radius=0.052, segs=10, rings=8, mat=M["iris_yellow"], loc=(0.76, -0.58, 2.18)),
        mk_sphere("SH_SerpEyeR", radius=0.052, segs=10, rings=8, mat=M["iris_yellow"], loc=(0.90, -0.52, 2.18)),
        mk_torus("SH_SerpHalo", major_r=0.34, minor_r=0.032, mat=M["gem_violet"], loc=(0.64, -0.42, 2.04), rot=(math.radians(72), 0.25, 0)),
    ]

    qa = skin_meshes_smooth(
        arm,
        deform_meshes=[body_mesh],
        rigid_map={
            "head": head_parts,
            "mohawk": mohawk_parts,
            "chest": chest_parts,
            "arm_l": pauldron_parts,
            "hand_r": glaive_parts,
            "hand_l": orb_parts,
            "serpent": serp_parts,
        },
    )
    print(f"[ShadowHunter] skin QA: unweighted={qa['bind']['meshes']['SH_Body']['unweighted_verts']}")

    stage_col, _ = _build_portrait_stage("SH", M["bg_purple"], M["gold"], M["gem_emerald"])
    all_meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    apply_storybook_npr(all_meshes, shadow_tint=(0.60, 0.50, 0.80), rim=0.22, spec=0.0, line_radius=0.008)

    # 9 frames matching HEROES.md: 0-1 idle, 2-3 move, 4-5 attack, 6-8 ult (voodoo serpent)
    combat_poses = [
        (1, {"pelvis": {"loc": (0, 0, 0.00)}, "chest": {"rot": (2, 0, 4)}, "cape": {"rot": (4, 0, -4)}}),
        (2, {"pelvis": {"loc": (0, 0, 0.04)}, "chest": {"rot": (-2, 0, 2)}, "mohawk": {"rot": (-3, 0, 3)}, "cape": {"rot": (10, 0, -10)}}),
        (3, {"pelvis": {"loc": (0, 0, 0.06), "rot": (4, 0, 10)}, "head": {"rot": (-2, 0, -8)}, "leg_l": {"rot": (26, 0, 0)}, "leg_r": {"rot": (-24, 0, 0)}, "arm_r": {"rot": (-14, 0, 10)}, "arm_l": {"rot": (18, 0, -12)}, "cape": {"rot": (20, 0, -16)}}),
        (4, {"pelvis": {"loc": (0, 0, 0.02), "rot": (4, 0, -10)}, "head": {"rot": (-2, 0, 8)}, "leg_l": {"rot": (-24, 0, 0)}, "leg_r": {"rot": (26, 0, 0)}, "arm_r": {"rot": (14, 0, -10)}, "arm_l": {"rot": (-16, 0, 12)}, "cape": {"rot": (16, 0, 10)}}),
        (5, {"pelvis": {"loc": (0, 0, 0.03), "rot": (4, 0, 16)}, "chest": {"rot": (3, 0, 12)}, "head": {"rot": (-4, 0, -22)}, "arm_r": {"rot": (-26, 18, -28)}, "hand_r": {"rot": (-12, 0, -12)}, "arm_l": {"rot": (-22, -10, 18)}, "cape": {"rot": (22, 0, -16)}}),
        (6, {"pelvis": {"loc": (0, 0, 0.00), "rot": (2, 0, 6)}, "head": {"rot": (0, 0, -6)}, "arm_r": {"rot": (-8, 4, -8)}, "arm_l": {"rot": (-8, 0, 8)}}),
        # 6-8: Voodoo Serpent Ult
        (7, {"pelvis": {"loc": (0, 0, 0.04), "rot": (-4, 0, -8)}, "chest": {"rot": (-6, 0, -8)}, "head": {"rot": (2, 0, 8)}, "arm_r": {"rot": (-36, -12, 16)}, "arm_l": {"rot": (-30, 10, -14)}, "serpent": {"scale": (0.76, 0.76, 0.76), "rot": (0, 0, -12)}}),
        (8, {"pelvis": {"loc": (0, 0, 0.10), "rot": (-6, 0, 0)}, "chest": {"rot": (-8, 0, 4)}, "head": {"rot": (4, 0, -2)}, "arm_r": {"rot": (-64, -12, 14)}, "arm_l": {"rot": (-56, 14, -16)}, "cape": {"rot": (24, 0, -16)}, "serpent": {"scale": (1.08, 1.08, 1.08), "rot": (0, 10, 4)}}),
        (9, {"pelvis": {"loc": (0, 0, 0.04), "rot": (4, 0, 14)}, "chest": {"rot": (4, 0, 10)}, "head": {"rot": (-4, 0, -16)}, "arm_r": {"rot": (-22, 18, -26)}, "arm_l": {"rot": (-28, -12, 20)}, "cape": {"rot": (24, 0, -20)}, "serpent": {"loc": (0.14, -0.16, 0.04), "scale": (1.18, 1.18, 1.18), "rot": (8, 14, 14)}}),
    ]
    write_action_poses(arm, "ShadowHunter_Combat", combat_poses, make_active=True)

    _set_stage_visible(stage_col, False)
    _set_objs_visible(serp_parts, True)
    save_blend(os.path.join(SCENE_DIR, "hero_shadow_hunter.blend"))

    raw_frames = []
    for idx, (fnum, _) in enumerate(combat_poses):
        bpy.context.scene.frame_set(fnum)
        _set_objs_visible(serp_parts, idx >= 6)
        raw_frames.append(render_frame_u8(res_px=384))
    strip = pack_strip_from_renders(raw_frames, cell_w=192, cell_h=192, pad_px=6, outline_px=2.6, fill_ratio=0.92)
    save_rgba_u8(strip, os.path.join(OUT_DIR, "shadow_hunter_anim.png"))

    _set_stage_visible(stage_col, True)
    _set_objs_visible(serp_parts, False)
    setup_game_camera(ortho_scale=2.72, pitch_deg=10.0, yaw_deg=-12.0, target=(0.0, 0.0, 1.12))
    set_pose_immediate(arm, {
        "pelvis": {"rot": (0, 0, 4)},
        "chest": {"rot": (0, 0, -2)},
        "head": {"rot": (0, 0, -2)},
        "arm_r": {"rot": (-10, 6, -10)},
        "arm_l": {"rot": (-12, 0, -8)},
        "cape": {"rot": (10, 0, -10)},
    })
    _render_portrait_512(os.path.join(OUT_DIR, "hero_shadow_hunter.png"))
    print(f"[ShadowHunter] done in {time.time() - t0:.1f}s")


def main():
    t_all = time.time()
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(SCENE_DIR, exist_ok=True)
    only = set(sys.argv[sys.argv.index("--") + 1:]) if "--" in sys.argv else set()
    if not only or "blademaster" in only:
        build_and_render_blademaster()
    if not only or "archmage" in only:
        build_and_render_archmage()
    if not only or "shadow_hunter" in only:
        build_and_render_shadow_hunter()
    print(f"ALL HEROES DONE in {time.time() - t_all:.1f}s")


if __name__ == "__main__":
    main()
