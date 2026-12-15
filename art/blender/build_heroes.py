"""Build all 3 Emerald Loop TD Heroes with anatomically connected Blender 3.4.1 Armatures & PBR smart materials.

World coordinate convention:
  - Hero stands on Z = 0.0, facing -Y (toward the forward 3/4 isometric camera).
  - Left = -X, Right = +X, Up = +Z.
  - Every mesh is positioned in exact world space and attached to its bone via exact matrix_parent_inverse,
    so all limbs, armor, hats, and weapons remain tightly connected across every skeletal pose.
"""

import hashlib
import math
import os
import sys
import bpy
from PIL import Image

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "sprites", "heroes")
sys.path.insert(0, SCRIPT_DIR)

from blender_kit import (
    PBR_METALS,
    clear_meshes_and_rigs,
    create_armature,
    make_gem_mat,
    make_smart_pbr,
    mk_box,
    mk_crystal,
    mk_cyl,
    mk_icosphere,
    mk_sphere,
    mk_torus,
    pose_armature,
    render_cell,
    reset_scene,
    setup_isometric_camera,
    setup_studio_lighting,
)


def _mats():
    return {
        "gold": make_smart_pbr("H_Gold", PBR_METALS["gold"], metallic=1.0, roughness=0.22, bump_strength=0.05),
        "brass": make_smart_pbr("H_Brass", PBR_METALS["brass"], metallic=1.0, roughness=0.28, bump_strength=0.06),
        "steel": make_smart_pbr("H_Steel", PBR_METALS["steel"], metallic=1.0, roughness=0.22, bump_strength=0.04),
        "dark_iron": make_smart_pbr("H_Iron", PBR_METALS["dark_iron"], metallic=1.0, roughness=0.38, bump_strength=0.08),
        "oak": make_smart_pbr("H_Oak", (0.28, 0.16, 0.08), metallic=0.0, roughness=0.56, bump_strength=0.10),
        "leather": make_smart_pbr("H_Leather", (0.18, 0.10, 0.06), metallic=0.0, roughness=0.50, bump_strength=0.08),
        "orc_skin": make_smart_pbr("H_OrcSkin", (0.22, 0.46, 0.17), metallic=0.0, roughness=0.52, sheen=0.25, bump_strength=0.05),
        "troll_skin": make_smart_pbr("H_TrollSkin", (0.13, 0.44, 0.50), metallic=0.0, roughness=0.50, sheen=0.25, bump_strength=0.05),
        "human_skin": make_smart_pbr("H_HumanSkin", (0.78, 0.56, 0.44), metallic=0.0, roughness=0.48, sheen=0.25, bump_strength=0.03),
        "crimson": make_smart_pbr("H_Crimson", (0.68, 0.10, 0.10), metallic=0.0, roughness=0.58, sheen=0.55, bump_strength=0.05),
        "royal_blue": make_smart_pbr("H_RoyalBlue", (0.09, 0.24, 0.66), metallic=0.0, roughness=0.55, sheen=0.60, bump_strength=0.05),
        "arcane_indigo": make_smart_pbr("H_Indigo", (0.16, 0.11, 0.42), metallic=0.0, roughness=0.54, sheen=0.55, bump_strength=0.05),
        "voodoo_teal": make_smart_pbr("H_VoodooTeal", (0.07, 0.38, 0.34), metallic=0.0, roughness=0.55, sheen=0.50, bump_strength=0.06),
        "white_beard": make_smart_pbr("H_Beard", (0.88, 0.90, 0.94), metallic=0.0, roughness=0.68, sheen=0.45, bump_strength=0.07),
        "bone": make_smart_pbr("H_Bone", (0.84, 0.80, 0.70), metallic=0.0, roughness=0.46, bump_strength=0.07),
        "hair_black": make_smart_pbr("H_HairBlack", (0.05, 0.05, 0.07), metallic=0.0, roughness=0.42, sheen=0.35),
        "gem_flame": make_gem_mat("H_Flame", (1.0, 0.42, 0.10), emission_strength=3.4),
        "gem_arcane": make_gem_mat("H_Arcane", (0.28, 0.80, 1.0), emission_strength=3.6),
        "gem_emerald": make_gem_mat("H_Emerald", (0.16, 0.96, 0.56), emission_strength=3.4),
        "gem_violet": make_gem_mat("H_Violet", (0.74, 0.28, 1.0), emission_strength=3.2),
    }


def _std_biped_bones(extra=None):
    bones = [
        ("root", (0, 0, 0.0), (0, 0, 0.25), None),
        ("pelvis", (0, 0, 0.62), (0, 0, 0.82), "root"),
        ("spine", (0, 0, 0.82), (0, 0, 1.15), "pelvis"),
        ("chest", (0, 0, 1.15), (0, 0, 1.45), "spine"),
        ("head", (0, 0, 1.45), (0, 0, 1.82), "chest"),
        ("arm_l", (-0.40, 0, 1.36), (-0.72, -0.06, 1.00), "chest"),
        ("arm_r", (0.40, 0, 1.36), (0.72, -0.06, 1.00), "chest"),
        ("weapon", (0.72, -0.06, 1.00), (0.98, -0.18, 1.42), "arm_r"),
        ("leg_l", (-0.20, 0, 0.60), (-0.22, 0, 0.06), "pelvis"),
        ("leg_r", (0.20, 0, 0.60), (0.22, 0, 0.06), "pelvis"),
    ]
    if extra:
        bones.extend(extra)
    return bones


def build_blademaster(M):
    arm = create_armature("BlademasterRig", _std_biped_bones([
        ("banner", (-0.16, 0.26, 1.28), (-0.20, 0.34, 2.18), "chest"),
    ]))

    # Legs & armored boots (Z=0.0..0.62)
    for sx, bn in [(-0.21, "leg_l"), (0.21, "leg_r")]:
        mk_cyl(f"BM_Thigh_{bn}", 0.14, 0.15, 0.36, 12, M["crimson"], (sx, 0, 0.44), parent=arm, bone=bn)
        mk_cyl(f"BM_Shin_{bn}", 0.13, 0.12, 0.32, 12, M["dark_iron"], (sx, 0, 0.18), parent=arm, bone=bn)
        mk_torus(f"BM_Knee_{bn}", 0.135, 0.032, 14, 8, M["gold"], (sx, -0.02, 0.32), parent=arm, bone=bn)
        mk_box(f"BM_Boot_{bn}", (0.22, 0.34, 0.14), M["leather"], (sx, -0.06, 0.07), bevel=0.03, parent=arm, bone=bn)

    # Pelvis, samurai hakama skirt & gold war-belt (Z=0.45..0.85)
    mk_cyl("BM_Skirt", 0.44, 0.33, 0.40, 16, M["crimson"], (0, 0, 0.58), parent=arm, bone="pelvis")
    mk_torus("BM_Belt", 0.34, 0.055, 18, 8, M["gold"], (0, 0, 0.76), parent=arm, bone="pelvis")
    mk_box("BM_Buckle", (0.20, 0.12, 0.18), M["gem_flame"], (0, -0.34, 0.76), bevel=0.02, parent=arm, bone="pelvis")
    # Front tasset flap
    mk_box("BM_Tasset", (0.26, 0.08, 0.34), M["dark_iron"], (0, -0.35, 0.56), rot=(0.12, 0, 0), bevel=0.02, parent=arm, bone="pelvis")

    # Muscular torso & chestplate (Z=0.80..1.45)
    mk_cyl("BM_Waist", 0.31, 0.36, 0.38, 14, M["orc_skin"], (0, 0, 0.98), parent=arm, bone="spine")
    mk_box("BM_Chest", (0.66, 0.40, 0.42), M["orc_skin"], (0, 0, 1.24), bevel=0.06, parent=arm, bone="chest")
    mk_box("BM_ChestArmor", (0.68, 0.44, 0.24), M["dark_iron"], (0, 0, 1.18), bevel=0.04, parent=arm, bone="chest")
    # Iconic prayer beads necklace draping around collar
    for i in range(9):
        a = -math.pi * 0.65 + i * (math.pi * 1.30 / 8.0)
        mk_sphere(f"BM_Bead_{i}", 0.062, mat=M["crimson"] if i % 2 == 0 else M["gold"],
                  loc=(math.sin(a) * 0.33, -math.cos(a) * 0.24, 1.37 - math.cos(a) * 0.06),
                  parent=arm, bone="chest")

    # Wide Samurai Pauldrons, arms, bracers, fists
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        sx = side * 0.44
        mk_box(f"BM_Pauldron_{bn}", (0.32, 0.34, 0.22), M["crimson"], (sx, 0, 1.38), rot=(0, side * 0.32, 0), bevel=0.03, parent=arm, bone=bn)
        mk_box(f"BM_PauldronGold_{bn}", (0.35, 0.36, 0.06), M["gold"], (sx + side * 0.03, 0, 1.30), rot=(0, side * 0.32, 0), bevel=0.015, parent=arm, bone=bn)
        mk_cyl(f"BM_UpperArm_{bn}", 0.11, 0.10, 0.32, 10, M["orc_skin"], (side * 0.56, -0.03, 1.19), rot=(0.12, side * 0.52, 0), parent=arm, bone=bn)
        mk_cyl(f"BM_Bracer_{bn}", 0.12, 0.11, 0.22, 10, M["gold"], (side * 0.68, -0.06, 1.04), rot=(0.15, side * 0.48, 0), parent=arm, bone=bn)
        mk_sphere(f"BM_Hand_{bn}", 0.10, mat=M["orc_skin"], loc=(side * 0.74, -0.08, 0.96), parent=arm, bone=bn)

    # Head, headband, topknot, fiery eyes, tusks (Z=1.45..1.98)
    mk_cyl("BM_Neck", 0.14, 0.13, 0.14, 10, M["orc_skin"], (0, 0, 1.46), parent=arm, bone="head")
    mk_sphere("BM_Head", 0.22, scale=(1.04, 1.0, 1.06), mat=M["orc_skin"], loc=(0, -0.02, 1.64), parent=arm, bone="head")
    mk_torus("BM_Headband", 0.22, 0.042, 18, 8, M["crimson"], (0, -0.02, 1.72), parent=arm, bone="head")
    mk_cyl("BM_Topknot", 0.065, 0.028, 0.26, 8, M["hair_black"], (0, 0.06, 1.94), rot=(-0.35, 0, 0), parent=arm, bone="head")
    for sx in (-0.08, 0.08):
        mk_sphere(f"BM_Eye_{sx}", 0.038, mat=M["gem_flame"], loc=(sx, -0.22, 1.67), parent=arm, bone="head")
        mk_cyl(f"BM_Tusk_{sx}", 0.028, 0.006, 0.11, 6, M["bone"], (sx * 1.15, -0.21, 1.54), rot=(0.35, 0, 0), parent=arm, bone="head")

    # Iconic War Banner rising from back
    mk_cyl("BM_BannerPole", 0.026, 0.022, 1.05, 8, M["oak"], (-0.18, 0.28, 1.74), rot=(-0.10, -0.08, 0), parent=arm, bone="banner")
    mk_box("BM_BannerCross", (0.50, 0.04, 0.04), M["gold"], (-0.21, 0.32, 2.20), bevel=0.008, parent=arm, bone="banner")
    mk_box("BM_BannerCloth", (0.44, 0.03, 0.64), M["crimson"], (-0.21, 0.33, 1.88), bevel=0.008, parent=arm, bone="banner")
    mk_torus("BM_BannerCrest", 0.12, 0.028, 14, 8, M["gold"], (-0.21, 0.30, 1.90), rot=(math.pi / 2, 0, 0), parent=arm, bone="banner")

    # Blazing Odachi Greatsword gripped directly in right hand (0.74, -0.08, 0.96)
    mk_cyl("BM_Hilt", 0.038, 0.038, 0.32, 8, M["leather"], (0.74, -0.08, 0.96), rot=(0.20, 0.42, 0), parent=arm, bone="weapon")
    mk_cyl("BM_Tsuba", 0.12, 0.12, 0.045, 10, M["gold"], (0.81, -0.11, 1.10), rot=(0.20, 0.42, 0), parent=arm, bone="weapon")
    mk_box("BM_Blade", (0.14, 0.045, 1.02), M["steel"], (1.02, -0.20, 1.54), rot=(0.20, 0.42, 0), bevel=0.014, parent=arm, bone="weapon")
    mk_box("BM_BladeGlow", (0.05, 0.052, 0.94), M["gem_flame"], (1.08, -0.22, 1.52), rot=(0.20, 0.42, 0), bevel=0.008, parent=arm, bone="weapon")
    return arm


def build_archmage(M):
    arm = create_armature("ArchmageRig", _std_biped_bones([
        ("hat", (0, 0, 1.74), (0, 0.08, 2.28), "head"),
        ("orb", (-0.74, -0.14, 1.00), (-0.74, -0.14, 1.32), "arm_l"),
    ]))

    # Boots peeking beneath flowing royal robe
    for sx, bn in [(-0.19, "leg_l"), (0.19, "leg_r")]:
        mk_box(f"AM_Boot_{bn}", (0.18, 0.30, 0.14), M["arcane_indigo"], (sx, -0.08, 0.07), bevel=0.025, parent=arm, bone=bn)

    # Full-length flowing royal-blue arcane robe (Z=0.10..0.90)
    mk_cyl("AM_RobeSkirt", 0.52, 0.32, 0.72, 18, M["royal_blue"], (0, 0, 0.46), parent=arm, bone="pelvis")
    mk_torus("AM_RobeHem", 0.52, 0.042, 22, 8, M["gold"], (0, 0, 0.12), parent=arm, bone="pelvis")
    mk_torus("AM_Sash", 0.33, 0.048, 18, 8, M["gold"], (0, 0, 0.80), parent=arm, bone="pelvis")
    mk_box("AM_Tabard", (0.24, 0.06, 0.64), M["gold"], (0, -0.38, 0.48), rot=(-0.22, 0, 0), bevel=0.015, parent=arm, bone="pelvis")

    # Torso, mantle, high golden collar & floating arcane rune-halo
    mk_cyl("AM_Torso", 0.31, 0.36, 0.44, 16, M["royal_blue"], (0, 0, 1.02), parent=arm, bone="spine")
    mk_cyl("AM_Mantle", 0.52, 0.34, 0.28, 16, M["arcane_indigo"], (0, 0, 1.32), parent=arm, bone="chest")
    mk_torus("AM_Collar", 0.32, 0.052, 18, 8, M["gold"], (0, 0, 1.44), parent=arm, bone="chest")
    mk_torus("AM_RuneHalo", 0.48, 0.032, 24, 8, M["gem_arcane"], (0, 0.28, 1.56), rot=(math.pi / 2, 0, 0), parent=arm, bone="chest")

    # Sleeves, golden pauldrons & hands
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_sphere(f"AM_Pauldron_{bn}", 0.19, scale=(1.15, 1.0, 0.90), mat=M["gold"], loc=(side * 0.44, 0, 1.36), parent=arm, bone=bn)
        mk_cyl(f"AM_Sleeve_{bn}", 0.16, 0.12, 0.38, 12, M["royal_blue"], (side * 0.58, -0.04, 1.16), rot=(0.15, side * 0.52, 0), parent=arm, bone=bn)
        mk_torus(f"AM_Cuff_{bn}", 0.15, 0.03, 14, 8, M["gold"], (side * 0.68, -0.07, 1.02), rot=(0.15, side * 0.52, 0), parent=arm, bone=bn)
        mk_sphere(f"AM_Hand_{bn}", 0.09, mat=M["human_skin"], loc=(side * 0.74, -0.10, 0.96), parent=arm, bone=bn)

    # Head, grand white wizard beard & glowing arcane eyes
    mk_sphere("AM_Head", 0.20, mat=M["human_skin"], loc=(0, -0.02, 1.60), parent=arm, bone="head")
    mk_cyl("AM_Beard", 0.05, 0.17, 0.34, 12, M["white_beard"], (0, -0.15, 1.38), rot=(-0.16, 0, 0), parent=arm, bone="head")
    for sx in (-0.07, 0.07):
        mk_sphere(f"AM_Eye_{sx}", 0.034, mat=M["gem_arcane"], loc=(sx, -0.20, 1.63), parent=arm, bone="head")

    # Iconic Wizard Hat resting snugly on head (Z=1.73..2.32)
    mk_cyl("AM_HatBrim", 0.52, 0.48, 0.055, 20, M["royal_blue"], (0, 0.0, 1.74), rot=(-0.08, 0, 0), parent=arm, bone="hat")
    mk_torus("AM_HatBand", 0.25, 0.042, 18, 8, M["gold"], (0, 0.0, 1.79), rot=(-0.08, 0, 0), parent=arm, bone="hat")
    mk_cyl("AM_HatCone", 0.25, 0.025, 0.52, 14, M["royal_blue"], (0, 0.06, 2.04), rot=(-0.26, 0, 0), parent=arm, bone="hat")
    mk_crystal("AM_HatGem", 0.065, 0.16, 6, M["gem_arcane"], (0, -0.25, 1.83), parent=arm, bone="hat")

    # Floating arcane frost orb above left hand
    mk_icosphere("AM_Orb", 0.15, subdiv=2, mat=M["gem_arcane"], loc=(-0.78, -0.16, 1.14), parent=arm, bone="orb")
    mk_torus("AM_OrbRing", 0.22, 0.022, 16, 8, M["gold"], (-0.78, -0.16, 1.14), rot=(0.6, 0.4, 0), parent=arm, bone="orb")

    # Grand Arcane Staff held cleanly in right hand (0.74, -0.10, 0.96)
    mk_cyl("AM_Staff", 0.038, 0.034, 1.72, 10, M["oak"], (0.80, -0.10, 1.04), rot=(0.06, 0.14, 0), parent=arm, bone="weapon")
    mk_torus("AM_StaffCradle", 0.20, 0.036, 16, 8, M["gold"], (0.93, -0.14, 1.94), rot=(math.pi / 2, 0.14, 0), parent=arm, bone="weapon")
    mk_crystal("AM_StaffGem", 0.13, 0.34, 6, M["gem_arcane"], (0.94, -0.14, 1.98), rot=(0.06, 0.14, 0), parent=arm, bone="weapon")
    return arm


def build_shadow_hunter(M):
    arm = create_armature("ShadowHunterRig", _std_biped_bones([
        ("mask", (0, -0.14, 1.56), (0, -0.16, 2.12), "head"),
        ("totem_orb", (-0.74, -0.14, 1.00), (-0.74, -0.14, 1.32), "arm_l"),
    ]))

    # Agile legs & golden feathered greaves
    for sx, bn in [(-0.20, "leg_l"), (0.20, "leg_r")]:
        mk_cyl(f"SH_Thigh_{bn}", 0.13, 0.14, 0.34, 12, M["troll_skin"], (sx, 0, 0.44), parent=arm, bone=bn)
        mk_cyl(f"SH_Greave_{bn}", 0.13, 0.11, 0.28, 12, M["gold"], (sx, 0, 0.18), parent=arm, bone=bn)
        mk_box(f"SH_Foot_{bn}", (0.18, 0.28, 0.12), M["leather"], (sx, -0.05, 0.06), bevel=0.02, parent=arm, bone=bn)

    # Voodoo kilt, gold belt & carved skull buckle
    mk_cyl("SH_Kilt", 0.44, 0.30, 0.42, 14, M["voodoo_teal"], (0, 0, 0.56), parent=arm, bone="pelvis")
    mk_torus("SH_Belt", 0.32, 0.048, 18, 8, M["gold"], (0, 0, 0.76), parent=arm, bone="pelvis")
    mk_sphere("SH_Skull", 0.11, mat=M["bone"], loc=(0, -0.33, 0.76), parent=arm, bone="pelvis")

    # Torso, feathered mantle & vibrant voodoo back-plume
    mk_cyl("SH_Torso", 0.29, 0.34, 0.44, 14, M["troll_skin"], (0, 0, 1.00), parent=arm, bone="spine")
    mk_box("SH_Chest", (0.56, 0.36, 0.34), M["troll_skin"], (0, 0, 1.26), bevel=0.05, parent=arm, bone="chest")
    mk_torus("SH_Collar", 0.36, 0.058, 18, 8, M["voodoo_teal"], (0, 0, 1.40), parent=arm, bone="chest")
    for i, ang in enumerate((-0.75, -0.38, 0.0, 0.38, 0.75)):
        mk_box(f"SH_Feather_{i}", (0.11, 0.035, 0.56), M["gem_emerald"] if i % 2 == 0 else M["gem_violet"],
               (math.sin(ang) * 0.42, 0.26, 1.62 + math.cos(ang) * 0.16),
               rot=(-0.18, ang, 0), bevel=0.01, parent=arm, bone="chest")

    # Bone pauldrons, arms & hands
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_sphere(f"SH_Pauldron_{bn}", 0.19, scale=(1.2, 1.0, 0.85), mat=M["bone"], loc=(side * 0.42, 0, 1.36), parent=arm, bone=bn)
        mk_cyl(f"SH_Arm_{bn}", 0.10, 0.09, 0.38, 10, M["troll_skin"], (side * 0.57, -0.04, 1.16), rot=(0.14, side * 0.50, 0), parent=arm, bone=bn)
        mk_torus(f"SH_Brace_{bn}", 0.115, 0.03, 14, 8, M["gold"], (side * 0.68, -0.07, 1.02), rot=(0.14, side * 0.50, 0), parent=arm, bone=bn)
        mk_sphere(f"SH_Hand_{bn}", 0.09, mat=M["troll_skin"], loc=(side * 0.74, -0.10, 0.96), parent=arm, bone=bn)

    # Head & Tall Carved Voodoo Mask directly over face
    mk_sphere("SH_Head", 0.20, mat=M["troll_skin"], loc=(0, 0.0, 1.60), parent=arm, bone="head")
    mk_box("SH_Mask", (0.34, 0.12, 0.46), M["oak"], (0, -0.18, 1.70), bevel=0.025, parent=arm, bone="mask")
    mk_box("SH_MaskCrest", (0.42, 0.14, 0.10), M["gold"], (0, -0.18, 1.94), bevel=0.015, parent=arm, bone="mask")
    for sx in (-0.085, 0.085):
        mk_sphere(f"SH_MaskEye_{sx}", 0.044, mat=M["gem_emerald"], loc=(sx, -0.25, 1.72), parent=arm, bone="mask")

    # Left hand spirit hex crystal
    mk_crystal("SH_HexCrystal", 0.13, 0.32, 6, M["gem_emerald"], (-0.78, -0.16, 1.14), parent=arm, bone="totem_orb")
    mk_torus("SH_HexRing", 0.21, 0.025, 16, 8, M["gem_violet"], (-0.78, -0.16, 1.14), rot=(0.6, 0.3, 0), parent=arm, bone="totem_orb")

    # Iconic Double-Bladed Curved Glaive gripped in right hand
    mk_cyl("SH_GlaiveCore", 0.042, 0.042, 0.68, 10, M["gold"], (0.82, -0.12, 1.06), rot=(0.15, 0.30, 0), parent=arm, bone="weapon")
    mk_torus("SH_GlaiveRing", 0.34, 0.052, 22, 8, M["steel"], (0.82, -0.12, 1.06), rot=(0.15, math.pi / 2 + 0.30, 0), parent=arm, bone="weapon")
    mk_crystal("SH_GlaiveBladeTop", 0.11, 0.42, 4, M["gem_emerald"], (0.98, -0.18, 1.54), rot=(0.15, 0.30, 0), parent=arm, bone="weapon")
    mk_crystal("SH_GlaiveBladeBot", 0.11, 0.42, 4, M["gem_emerald"], (0.66, -0.06, 0.58), rot=(math.pi + 0.15, 0.30, 0), parent=arm, bone="weapon")
    return arm


BLADEMASTER_POSES = [
    {"pelvis": {"loc": (0, 0, 0.0)}, "chest": {"rot": (3, 0, -5)}, "arm_r": {"rot": (-8, 0, 8)}, "arm_l": {"rot": (6, 0, -6)}, "weapon": {"rot": (8, 0, 0)}, "banner": {"rot": (-3, 0, 3)}},
    {"pelvis": {"loc": (0, 0, 0.04)}, "chest": {"rot": (-3, 0, 5)}, "arm_r": {"rot": (-16, 0, 14)}, "arm_l": {"rot": (10, 0, -10)}, "weapon": {"rot": (16, 0, -6)}, "banner": {"rot": (5, 0, -4)}},
    {"pelvis": {"loc": (0, 0, 0.05)}, "spine": {"rot": (10, 0, 8)}, "leg_l": {"rot": (26, 0, 0)}, "leg_r": {"rot": (-22, 0, 0)}, "arm_l": {"rot": (-22, 0, -10)}, "arm_r": {"rot": (18, 0, 12)}, "weapon": {"rot": (-14, 0, 10)}, "banner": {"rot": (10, 0, -8)}},
    {"pelvis": {"loc": (0, 0, 0.01)}, "spine": {"rot": (10, 0, -8)}, "leg_l": {"rot": (-22, 0, 0)}, "leg_r": {"rot": (26, 0, 0)}, "arm_l": {"rot": (20, 0, -10)}, "arm_r": {"rot": (-20, 0, 14)}, "weapon": {"rot": (14, 0, -8)}, "banner": {"rot": (-8, 0, 10)}},
    {"pelvis": {"loc": (0, 0, 0.03)}, "chest": {"rot": (8, 0, -26)}, "arm_r": {"rot": (-42, 0, 32)}, "arm_l": {"rot": (22, 0, -18)}, "weapon": {"rot": (36, 12, -18)}, "banner": {"rot": (-12, 0, 16)}},
    {"pelvis": {"loc": (0, 0, -0.03)}, "chest": {"rot": (12, 0, 30)}, "arm_r": {"rot": (28, 0, -24)}, "arm_l": {"rot": (-26, 0, -20)}, "weapon": {"rot": (-34, -14, 24)}, "banner": {"rot": (14, 0, -18)}},
]

CASTER_9_POSES = [
    {"pelvis": {"loc": (0, 0, 0.0)}, "chest": {"rot": (2, 0, -4)}, "arm_l": {"rot": (-8, 0, -8)}, "arm_r": {"rot": (-6, 0, 6)}, "weapon": {"rot": (5, 0, 0)}},
    {"pelvis": {"loc": (0, 0, 0.04)}, "chest": {"rot": (-4, 0, 4)}, "arm_l": {"rot": (-18, 0, -14)}, "arm_r": {"rot": (-14, 0, 12)}, "weapon": {"rot": (14, 0, -6)}},
    {"pelvis": {"loc": (0, 0, 0.05)}, "spine": {"rot": (10, 0, 8)}, "leg_l": {"rot": (22, 0, 0)}, "leg_r": {"rot": (-20, 0, 0)}, "arm_l": {"rot": (-20, 0, -14)}, "arm_r": {"rot": (18, 0, 14)}, "weapon": {"rot": (-14, 0, 10)}},
    {"pelvis": {"loc": (0, 0, 0.01)}, "spine": {"rot": (10, 0, -8)}, "leg_l": {"rot": (-20, 0, 0)}, "leg_r": {"rot": (22, 0, 0)}, "arm_l": {"rot": (18, 0, -14)}, "arm_r": {"rot": (-20, 0, 14)}, "weapon": {"rot": (16, 0, -10)}},
    {"pelvis": {"loc": (0, 0, 0.02)}, "chest": {"rot": (6, 0, -22)}, "arm_r": {"rot": (-38, 0, 26)}, "arm_l": {"rot": (14, 0, -16)}, "weapon": {"rot": (30, 10, -14)}},
    {"pelvis": {"loc": (0, 0, -0.02)}, "chest": {"rot": (-8, 0, 22)}, "arm_r": {"rot": (18, 0, -14)}, "arm_l": {"rot": (-28, 0, -22)}, "weapon": {"rot": (-24, -10, 18)}},
    {"pelvis": {"loc": (0, 0, 0.04)}, "chest": {"rot": (-10, 0, -10)}, "arm_l": {"rot": (-34, 0, -24)}, "arm_r": {"rot": (-34, 0, 24)}, "weapon": {"rot": (22, 0, -10)}, "head": {"rot": (-8, 0, 0)}},
    {"pelvis": {"loc": (0, 0, 0.09)}, "chest": {"rot": (-16, 0, 0)}, "arm_l": {"rot": (-52, 0, -32)}, "arm_r": {"rot": (-52, 0, 32)}, "weapon": {"rot": (36, 8, 0)}, "head": {"rot": (-12, 0, 0)}},
    {"pelvis": {"loc": (0, 0, -0.02)}, "chest": {"rot": (14, 0, 12)}, "arm_l": {"rot": (18, 0, -26)}, "arm_r": {"rot": (22, 0, 26)}, "weapon": {"rot": (-30, -12, 20)}, "head": {"rot": (8, 0, 0)}},
]


def _verify_box(img, min_w, min_h, gutter, label):
    bbox = img.getbbox()
    assert bbox is not None, f"{label} is empty!"
    x0, y0, x1, y1 = bbox
    w, h = x1 - x0, y1 - y0
    iw, ih = img.size
    assert w > min_w and h > min_h, f"{label} bbox too small: {w}x{h} (need >{min_w}x>{min_h})"
    assert x0 >= gutter and y0 >= gutter and x1 <= iw - gutter and y1 <= ih - gutter, \
        f"{label} clips gutter {gutter}: bbox={bbox} in {iw}x{ih}"


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    tmp_path = "/tmp/gc_blender_hero_frame.png"

    heroes = [
        ("blademaster", build_blademaster, BLADEMASTER_POSES, 128, 6),
        ("archmage", build_archmage, CASTER_9_POSES, 192, 9),
        ("shadow_hunter", build_shadow_hunter, CASTER_9_POSES, 192, 9),
    ]

    for name, builder, poses, cell_sz, n_frames in heroes:
        sc = reset_scene(samples=24, res_x=640, res_y=640)
        setup_studio_lighting()
        # Wide ortho_scale=3.8 guarantees zero clipping of sword/staff/hat/banner
        setup_isometric_camera(ortho_scale=3.8, pitch_deg=18.0, yaw_deg=-15.0, target=(0.05, 0.0, 1.15))
        M = _mats()
        arm = builder(M)
        pose_armature(arm, poses[0])
        portrait = render_cell(tmp_path, 512, 512, outline_px=3, pad_px=12, anchor_bottom=True, fill_ratio=0.94)
        _verify_box(portrait, 350, 400, 4, f"hero_{name}.png")
        p_out = os.path.join(OUT_DIR, f"hero_{name}.png")
        portrait.save(p_out, "PNG")
        print(f"Saved {p_out} {portrait.size} bbox={portrait.getbbox()}")

        sc.render.resolution_x = cell_sz * 2
        sc.render.resolution_y = cell_sz * 2
        sc.cycles.samples = 18
        for obj in list(bpy.data.objects):
            if obj.type == "CAMERA":
                bpy.data.objects.remove(obj, do_unlink=True)
        setup_isometric_camera(ortho_scale=4.0, pitch_deg=35.0, yaw_deg=-10.0, target=(0.05, 0.0, 1.10))

        strip = Image.new("RGBA", (cell_sz * n_frames, cell_sz), (0, 0, 0, 0))
        hashes = set()
        for fi, pose in enumerate(poses):
            pose_armature(arm, pose)
            frame = render_cell(tmp_path, cell_sz, cell_sz, outline_px=2, pad_px=10, anchor_bottom=True, fill_ratio=0.95)
            if cell_sz == 192:
                _verify_box(frame, 112, 130, 4, f"{name}_anim frame {fi}")
            else:
                _verify_box(frame, 60, 60, 4, f"{name}_anim frame {fi}")
            hashes.add(hashlib.sha256(frame.tobytes()).hexdigest())
            strip.paste(frame, (fi * cell_sz, 0))
        assert len(hashes) == n_frames, f"{name}_anim only {len(hashes)}/{n_frames} distinct frames!"
        s_out = os.path.join(OUT_DIR, f"{name}_anim.png")
        strip.save(s_out, "PNG")
        print(f"Saved {s_out} {strip.size} ({len(hashes)}/{n_frames} distinct frames)")
        clear_meshes_and_rigs()

    if os.path.exists(tmp_path):
        os.remove(tmp_path)


if __name__ == "__main__":
    main()
