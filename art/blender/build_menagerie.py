"""Build all 5 Bosses (15 strips) & 7 Regular Enemies (7 strips) = 22 strips (132 frames)
with anatomically connected Blender 3.4.1 Armatures & PBR smart materials.

Exact target dimensions:
  - 672x112 (6x112): grunt_walk, ghoul_walk, troll_walk, knight_walk, shade_walk, gargoyle_walk,
    abomination_walk, boss_lich_lord_walk, infernal_walk, boss_frost_wyrm_walk, goblin_bounty_walk
  - 864x144 (6x144): boss_abom_walk, boss_abom_cast, boss_abom_death, boss_lich_lord_cast,
    boss_lich_lord_death, infernal_roar, infernal_death, boss_frost_wyrm_cast,
    boss_frost_wyrm_death, goblin_bounty_cast, goblin_bounty_death
"""

import hashlib
import math
import os
import sys
import bpy
from PIL import Image

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "sprites", "enemies")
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
        "gold": make_smart_pbr("E_Gold", PBR_METALS["gold"], metallic=1.0, roughness=0.22, bump_strength=0.05),
        "steel": make_smart_pbr("E_Steel", PBR_METALS["steel"], metallic=1.0, roughness=0.26, bump_strength=0.05),
        "dark_iron": make_smart_pbr("E_Iron", PBR_METALS["dark_iron"], metallic=1.0, roughness=0.40, bump_strength=0.08),
        "obsidian": make_smart_pbr("E_Obsidian", (0.10, 0.09, 0.12), metallic=0.15, roughness=0.35, coat=0.4, bump_strength=0.10),
        "stone": make_smart_pbr("E_Stone", (0.34, 0.36, 0.40), metallic=0.0, roughness=0.72, bump_strength=0.12),
        "bone": make_smart_pbr("E_Bone", (0.82, 0.78, 0.68), metallic=0.0, roughness=0.48, bump_strength=0.08),
        "oak": make_smart_pbr("E_Oak", (0.28, 0.16, 0.08), metallic=0.0, roughness=0.58, bump_strength=0.10),
        "leather": make_smart_pbr("E_Leather", (0.20, 0.12, 0.07), metallic=0.0, roughness=0.54, bump_strength=0.08),
        "orc_green": make_smart_pbr("E_OrcGreen", (0.22, 0.44, 0.16), metallic=0.0, roughness=0.55, bump_strength=0.06),
        "goblin_green": make_smart_pbr("E_GobGreen", (0.32, 0.56, 0.18), metallic=0.0, roughness=0.52, bump_strength=0.05),
        "ghoul_pale": make_smart_pbr("E_GhoulPale", (0.48, 0.54, 0.46), metallic=0.0, roughness=0.62, bump_strength=0.08),
        "troll_teal": make_smart_pbr("E_TrollTeal", (0.14, 0.44, 0.48), metallic=0.0, roughness=0.54, bump_strength=0.06),
        "flesh_rotten": make_smart_pbr("E_FleshRot", (0.42, 0.48, 0.34), metallic=0.0, roughness=0.60, bump_strength=0.10),
        "crimson": make_smart_pbr("E_Crimson", (0.64, 0.10, 0.10), metallic=0.0, roughness=0.58, sheen=0.5),
        "lich_cloak": make_smart_pbr("E_LichCloak", (0.10, 0.16, 0.34), metallic=0.0, roughness=0.56, sheen=0.6),
        "shade_cloak": make_smart_pbr("E_ShadeCloak", (0.16, 0.08, 0.28), metallic=0.0, roughness=0.52, sheen=0.7),
        "glow_ice": make_gem_mat("E_GlowIce", (0.35, 0.85, 1.0), emission_strength=3.6),
        "glow_fel": make_gem_mat("E_GlowFel", (0.28, 0.96, 0.30), emission_strength=3.6),
        "glow_magma": make_gem_mat("E_GlowMagma", (1.0, 0.36, 0.06), emission_strength=4.2),
        "glow_void": make_gem_mat("E_GlowVoid", (0.72, 0.24, 1.0), emission_strength=3.6),
        "glow_gold": make_gem_mat("E_GlowGold", (1.0, 0.82, 0.22), emission_strength=2.8),
        "glow_red": make_gem_mat("E_GlowRed", (1.0, 0.18, 0.12), emission_strength=3.4),
    }


def _biped_rig(name, scale=1.0):
    s = scale
    return create_armature(name, [
        ("root", (0, 0, 0), (0, 0, 0.25 * s), None),
        ("pelvis", (0, 0, 0.58 * s), (0, 0, 0.78 * s), "root"),
        ("spine", (0, 0, 0.78 * s), (0, 0, 1.15 * s), "pelvis"),
        ("chest", (0, 0, 1.15 * s), (0, 0, 1.45 * s), "spine"),
        ("head", (0, 0, 1.45 * s), (0, 0, 1.80 * s), "chest"),
        ("arm_l", (-0.42 * s, 0, 1.34 * s), (-0.74 * s, -0.06 * s, 0.96 * s), "chest"),
        ("arm_r", (0.42 * s, 0, 1.34 * s), (0.74 * s, -0.06 * s, 0.96 * s), "chest"),
        ("leg_l", (-0.20 * s, 0, 0.56 * s), (-0.22 * s, 0, 0.06 * s), "pelvis"),
        ("leg_r", (0.20 * s, 0, 0.56 * s), (0.22 * s, 0, 0.06 * s), "pelvis"),
    ])


def _wing_rig(name):
    return create_armature(name, [
        ("root", (0, 0, 0), (0, 0, 0.25), None),
        ("pelvis", (0, 0, 0.65), (0, 0, 0.95), "root"),
        ("chest", (0, 0, 0.95), (0, 0, 1.35), "pelvis"),
        ("head", (0, -0.20, 1.35), (0, -0.65, 1.62), "chest"),
        ("wing_l", (-0.30, 0.10, 1.25), (-1.25, 0.22, 1.55), "chest"),
        ("wing_r", (0.30, 0.10, 1.25), (1.25, 0.22, 1.55), "chest"),
        ("tail", (0, 0.30, 0.80), (0, 1.10, 0.55), "pelvis"),
    ])


# --- Regular Enemies ---

def build_grunt(M):
    arm = _biped_rig("GruntRig")
    for sx, bn in [(-0.20, "leg_l"), (0.20, "leg_r")]:
        mk_cyl(f"Gr_Leg_{bn}", 0.13, 0.12, 0.44, 10, M["orc_green"], (sx, 0, 0.30), parent=arm, bone=bn)
        mk_box(f"Gr_Boot_{bn}", (0.20, 0.28, 0.14), M["leather"], (sx, -0.04, 0.07), parent=arm, bone=bn)
    mk_cyl("Gr_Loin", 0.36, 0.30, 0.32, 12, M["leather"], (0, 0, 0.62), parent=arm, bone="pelvis")
    mk_box("Gr_Torso", (0.62, 0.40, 0.54), M["orc_green"], (0, 0, 1.08), bevel=0.05, parent=arm, bone="chest")
    mk_box("Gr_Strap", (0.14, 0.44, 0.56), M["leather"], (0, 0, 1.10), rot=(0, 0.45, 0), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_sphere(f"Gr_Sh_{bn}", 0.19, mat=M["dark_iron"], loc=(side * 0.44, 0, 1.32), parent=arm, bone=bn)
        mk_cyl(f"Gr_Arm_{bn}", 0.11, 0.10, 0.42, 10, M["orc_green"], (side * 0.58, -0.04, 1.08), rot=(0.1, side * 0.45, 0), parent=arm, bone=bn)
    mk_sphere("Gr_Head", 0.22, mat=M["orc_green"], loc=(0, -0.04, 1.56), parent=arm, bone="head")
    mk_cyl("Gr_Helm", 0.24, 0.18, 0.18, 12, M["dark_iron"], (0, -0.04, 1.68), parent=arm, bone="head")
    for sx in (-0.22, 0.22):
        mk_cyl(f"Gr_Horn_{sx}", 0.045, 0.01, 0.24, 8, M["bone"], (sx, -0.04, 1.76), rot=(0, -sx * 2.4, 0), parent=arm, bone="head")
    for sx in (-0.08, 0.08):
        mk_sphere(f"Gr_Eye_{sx}", 0.036, mat=M["glow_red"], loc=(sx, -0.24, 1.56), parent=arm, bone="head")
    # Heavy Battle Axe in right hand
    mk_cyl("Gr_AxeHaft", 0.04, 0.04, 1.15, 8, M["oak"], (0.76, -0.08, 1.10), rot=(0.15, 0.30, 0), parent=arm, bone="arm_r")
    mk_box("Gr_AxeBlade", (0.36, 0.06, 0.42), M["steel"], (0.94, -0.14, 1.56), rot=(0.15, 0.30, 0), bevel=0.015, parent=arm, bone="arm_r")
    return arm


def build_ghoul(M):
    arm = _biped_rig("GhoulRig", scale=0.92)
    for sx, bn in [(-0.18, "leg_l"), (0.18, "leg_r")]:
        mk_cyl(f"Gh_Leg_{bn}", 0.10, 0.08, 0.44, 10, M["ghoul_pale"], (sx, 0, 0.28), parent=arm, bone=bn)
    mk_sphere("Gh_Pelvis", 0.24, scale=(1.1, 0.9, 0.9), mat=M["ghoul_pale"], loc=(0, 0, 0.56), parent=arm, bone="pelvis")
    mk_sphere("Gh_Torso", 0.32, scale=(1.1, 0.85, 1.15), mat=M["ghoul_pale"], loc=(0, -0.06, 0.96), parent=arm, bone="chest")
    for z in (0.86, 0.98, 1.10):
        mk_torus(f"Gh_Rib_{z}", 0.26, 0.028, 14, 6, M["bone"], (0, -0.08, z), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_cyl(f"Gh_Arm_{bn}", 0.09, 0.07, 0.56, 10, M["ghoul_pale"], (side * 0.44, -0.16, 0.96), rot=(0.55, side * 0.35, 0), parent=arm, bone=bn)
        for ci in (-0.06, 0.0, 0.06):
            mk_cyl(f"Gh_Claw_{bn}_{ci}", 0.025, 0.005, 0.26, 6, M["bone"], (side * 0.56 + ci, -0.36, 0.66), rot=(0.8, 0, 0), parent=arm, bone=bn)
    mk_sphere("Gh_Head", 0.21, scale=(0.95, 1.1, 0.95), mat=M["ghoul_pale"], loc=(0, -0.18, 1.36), parent=arm, bone="head")
    for sx in (-0.07, 0.07):
        mk_sphere(f"Gh_Eye_{sx}", 0.042, mat=M["glow_fel"], loc=(sx, -0.36, 1.38), parent=arm, bone="head")
    return arm


def build_troll(M):
    arm = _biped_rig("TrollRig")
    for sx, bn in [(-0.20, "leg_l"), (0.20, "leg_r")]:
        mk_cyl(f"Tr_Leg_{bn}", 0.11, 0.09, 0.52, 10, M["troll_teal"], (sx, 0, 0.28), parent=arm, bone=bn)
    mk_cyl("Tr_Kilt", 0.34, 0.26, 0.34, 12, M["leather"], (0, 0, 0.60), parent=arm, bone="pelvis")
    mk_cyl("Tr_Torso", 0.26, 0.34, 0.58, 12, M["troll_teal"], (0, 0, 1.06), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_sphere(f"Tr_Sh_{bn}", 0.16, mat=M["bone"], loc=(side * 0.40, 0, 1.32), parent=arm, bone=bn)
        mk_cyl(f"Tr_Arm_{bn}", 0.09, 0.08, 0.46, 10, M["troll_teal"], (side * 0.54, -0.06, 1.08), rot=(0.2, side * 0.45, 0), parent=arm, bone=bn)
    mk_sphere("Tr_Head", 0.20, mat=M["troll_teal"], loc=(0, -0.04, 1.56), parent=arm, bone="head")
    mk_box("Tr_Mohawk", (0.09, 0.34, 0.26), M["crimson"], (0, 0.02, 1.78), bevel=0.02, parent=arm, bone="head")
    for sx in (-0.07, 0.07):
        mk_sphere(f"Tr_Eye_{sx}", 0.036, mat=M["glow_gold"], loc=(sx, -0.22, 1.58), parent=arm, bone="head")
    # Throwing Spear
    mk_cyl("Tr_Spear", 0.032, 0.032, 1.55, 8, M["oak"], (0.72, -0.10, 1.15), rot=(0.25, 0.22, 0), parent=arm, bone="arm_r")
    mk_crystal("Tr_Tip", 0.09, 0.36, 4, M["steel"], (0.86, -0.26, 1.92), rot=(0.25, 0.22, 0), parent=arm, bone="arm_r")
    return arm


def build_knight(M):
    arm = _biped_rig("KnightRig", scale=1.05)
    for sx, bn in [(-0.22, "leg_l"), (0.22, "leg_r")]:
        mk_cyl(f"Kn_Leg_{bn}", 0.15, 0.13, 0.52, 12, M["steel"], (sx, 0, 0.30), parent=arm, bone=bn)
        mk_box(f"Kn_Boot_{bn}", (0.22, 0.32, 0.16), M["dark_iron"], (sx, -0.06, 0.08), parent=arm, bone=bn)
    mk_cyl("Kn_Skirt", 0.42, 0.34, 0.38, 12, M["crimson"], (0, 0, 0.64), parent=arm, bone="pelvis")
    mk_box("Kn_Chest", (0.68, 0.46, 0.56), M["steel"], (0, 0, 1.14), bevel=0.05, parent=arm, bone="chest")
    mk_torus("Kn_Trim", 0.36, 0.045, 16, 8, M["gold"], (0, 0, 1.40), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_sphere(f"Kn_Pauld_{bn}", 0.24, mat=M["steel"], loc=(side * 0.48, 0, 1.38), parent=arm, bone=bn)
        mk_cyl(f"Kn_Arm_{bn}", 0.12, 0.11, 0.42, 10, M["dark_iron"], (side * 0.60, -0.06, 1.10), rot=(0.15, side * 0.40, 0), parent=arm, bone=bn)
    # Greathelm + plume
    mk_cyl("Kn_Helm", 0.23, 0.22, 0.36, 14, M["steel"], (0, -0.02, 1.66), parent=arm, bone="head")
    mk_box("Kn_Visor", (0.26, 0.08, 0.07), M["glow_ice"], (0, -0.22, 1.66), parent=arm, bone="head")
    mk_box("Kn_Plume", (0.10, 0.42, 0.28), M["crimson"], (0, 0.08, 1.94), bevel=0.02, parent=arm, bone="head")
    # Tower Shield (left) + Broadsword (right)
    mk_box("Kn_Shield", (0.12, 0.54, 0.86), M["steel"], (-0.72, -0.20, 1.02), rot=(0, 0, 0.35), bevel=0.025, parent=arm, bone="arm_l")
    mk_box("Kn_ShieldGold", (0.14, 0.30, 0.56), M["gold"], (-0.74, -0.22, 1.02), rot=(0, 0, 0.35), bevel=0.015, parent=arm, bone="arm_l")
    mk_box("Kn_Sword", (0.12, 0.05, 1.05), M["steel"], (0.82, -0.18, 1.48), rot=(0.20, 0.28, 0), bevel=0.012, parent=arm, bone="arm_r")
    mk_box("Kn_Guard", (0.34, 0.08, 0.08), M["gold"], (0.72, -0.12, 1.00), rot=(0.20, 0.28, 0), parent=arm, bone="arm_r")
    return arm


def build_shade(M):
    arm = _biped_rig("ShadeRig")
    # Floating spectral cloak (no legs)
    mk_cyl("Sh_CloakBot", 0.48, 0.26, 0.78, 16, M["shade_cloak"], (0, 0, 0.62), parent=arm, bone="pelvis")
    mk_cyl("Sh_CloakTop", 0.44, 0.30, 0.52, 16, M["shade_cloak"], (0, 0, 1.18), parent=arm, bone="chest")
    mk_icosphere("Sh_Core", 0.22, subdiv=2, mat=M["glow_void"], loc=(0, -0.18, 1.10), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_cyl(f"Sh_Sleeve_{bn}", 0.16, 0.10, 0.44, 12, M["shade_cloak"], (side * 0.50, -0.06, 1.18), rot=(0.2, side * 0.55, 0), parent=arm, bone=bn)
        mk_crystal(f"Sh_Scythe_{bn}", 0.11, 0.64, 4, M["glow_void"], (side * 0.78, -0.18, 1.02), rot=(0.3, side * 0.75, 0), parent=arm, bone=bn)
    mk_cyl("Sh_Hood", 0.28, 0.08, 0.46, 14, M["shade_cloak"], (0, 0.02, 1.66), rot=(-0.18, 0, 0), parent=arm, bone="head")
    for sx in (-0.08, 0.08):
        mk_sphere(f"Sh_Eye_{sx}", 0.044, mat=M["glow_void"], loc=(sx, -0.22, 1.56), parent=arm, bone="head")
    return arm


def build_gargoyle(M):
    arm = _wing_rig("GargoyleRig")
    mk_sphere("Ga_Torso", 0.34, scale=(1.05, 0.90, 1.15), mat=M["stone"], loc=(0, 0, 1.05), parent=arm, bone="chest")
    mk_sphere("Ga_Pelvis", 0.24, mat=M["obsidian"], loc=(0, 0.06, 0.66), parent=arm, bone="pelvis")
    mk_sphere("Ga_Head", 0.22, mat=M["stone"], loc=(0, -0.22, 1.46), parent=arm, bone="head")
    for sx in (-0.18, 0.18):
        mk_cyl(f"Ga_Horn_{sx}", 0.045, 0.008, 0.32, 8, M["obsidian"], (sx, -0.18, 1.68), rot=(-0.3, -sx * 2.2, 0), parent=arm, bone="head")
    for sx in (-0.08, 0.08):
        mk_sphere(f"Ga_Eye_{sx}", 0.042, mat=M["glow_magma"], loc=(sx, -0.40, 1.48), parent=arm, bone="head")
    for side, bn in [(-1, "wing_l"), (1, "wing_r")]:
        mk_box(f"Ga_WingArm_{bn}", (0.86, 0.08, 0.12), M["obsidian"], (side * 0.72, 0.14, 1.38), rot=(0, side * -0.25, side * -0.18), parent=arm, bone=bn)
        mk_box(f"Ga_WingMem_{bn}", (0.92, 0.04, 0.56), M["stone"], (side * 0.76, 0.18, 1.14), rot=(0, side * -0.25, side * -0.18), bevel=0.015, parent=arm, bone=bn)
    mk_cyl("Ga_Tail", 0.09, 0.03, 0.70, 8, M["obsidian"], (0, 0.52, 0.62), rot=(1.15, 0, 0), parent=arm, bone="tail")
    return arm


def build_abomination(M, boss=False):
    sc = 1.25 if boss else 1.0
    arm = _biped_rig("BossAbomRig" if boss else "AbomRig", scale=sc)
    for sx, bn in [(-0.28 * sc, "leg_l"), (0.28 * sc, "leg_r")]:
        mk_cyl(f"Ab_Leg_{bn}", 0.19 * sc, 0.17 * sc, 0.48 * sc, 12, M["flesh_rotten"], (sx, 0, 0.28 * sc), parent=arm, bone=bn)
    # Huge rotund stitched belly with glowing plague core
    mk_sphere("Ab_Belly", 0.52 * sc, scale=(1.15, 0.96, 1.0), mat=M["flesh_rotten"], loc=(0, 0, 0.88 * sc), parent=arm, bone="pelvis")
    mk_sphere("Ab_PlagueGut", 0.30 * sc, mat=M["glow_fel"], loc=(0, -0.34 * sc, 0.86 * sc), parent=arm, bone="pelvis")
    mk_box("Ab_Chest", (0.86 * sc, 0.56 * sc, 0.48 * sc), M["flesh_rotten"], (0, 0, 1.30 * sc), bevel=0.08 * sc, parent=arm, bone="chest")
    if boss:
        # Toxic plague vats on Boss Abomination's back
        for sx in (-0.34 * sc, 0.34 * sc):
            mk_cyl(f"Ab_Vat_{sx}", 0.16 * sc, 0.16 * sc, 0.52 * sc, 12, M["dark_iron"], (sx, 0.28 * sc, 1.56 * sc), parent=arm, bone="chest")
            mk_sphere(f"Ab_VatGlow_{sx}", 0.14 * sc, mat=M["glow_fel"], loc=(sx, 0.28 * sc, 1.84 * sc), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_sphere(f"Ab_Sh_{bn}", 0.24 * sc, mat=M["dark_iron"] if boss else M["flesh_rotten"], loc=(side * 0.56 * sc, 0, 1.36 * sc), parent=arm, bone=bn)
        mk_cyl(f"Ab_Arm_{bn}", 0.15 * sc, 0.13 * sc, 0.52 * sc, 10, M["flesh_rotten"], (side * 0.72 * sc, -0.06 * sc, 1.04 * sc), rot=(0.18, side * 0.42, 0), parent=arm, bone=bn)
    # Giant Meat Cleaver (right) & Iron Hook (left)
    mk_box("Ab_Cleaver", (0.28 * sc, 0.06 * sc, 0.76 * sc), M["steel"], (0.94 * sc, -0.18 * sc, 0.92 * sc), rot=(0.3, 0.35, 0), bevel=0.015, parent=arm, bone="arm_r")
    mk_torus("Ab_Hook", 0.22 * sc, 0.055 * sc, 16, 8, M["dark_iron"], (-0.86 * sc, -0.18 * sc, 0.78 * sc), rot=(0, math.pi / 2, 0), parent=arm, bone="arm_l")
    mk_sphere("Ab_Head", 0.24 * sc, mat=M["flesh_rotten"], loc=(0, -0.12 * sc, 1.62 * sc), parent=arm, bone="head")
    for sx in (-0.08 * sc, 0.08 * sc):
        mk_sphere(f"Ab_Eye_{sx}", 0.045 * sc, mat=M["glow_fel"], loc=(sx, -0.34 * sc, 1.64 * sc), parent=arm, bone="head")
    return arm


# --- 4 Other Bosses ---

def build_boss_lich(M):
    arm = _biped_rig("LichLordRig", scale=1.18)
    # Floating tattered frost robe
    mk_cyl("Li_Robe", 0.56, 0.30, 0.92, 16, M["lich_cloak"], (0, 0, 0.66), parent=arm, bone="pelvis")
    mk_torus("Li_RobeTrim", 0.56, 0.045, 20, 8, M["glow_ice"], (0, 0, 0.22), parent=arm, bone="pelvis")
    mk_box("Li_Chest", (0.64, 0.42, 0.54), M["dark_iron"], (0, 0, 1.30), bevel=0.04, parent=arm, bone="chest")
    mk_crystal("Li_Phylactery", 0.16, 0.38, 6, M["glow_ice"], (0, -0.28, 1.28), parent=arm, bone="chest")
    mk_torus("Li_Halo", 0.58, 0.04, 24, 8, M["glow_ice"], (0, 0.26, 1.72), rot=(math.pi / 2, 0, 0), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_crystal(f"Li_Pauld_{bn}", 0.18, 0.46, 5, M["glow_ice"], (side * 0.54, 0, 1.56), rot=(0, side * 0.45, 0), parent=arm, bone=bn)
        mk_cyl(f"Li_Arm_{bn}", 0.12, 0.09, 0.48, 10, M["lich_cloak"], (side * 0.66, -0.08, 1.24), rot=(0.2, side * 0.48, 0), parent=arm, bone=bn)
    # Skull + Tall Horned Frost Crown
    mk_sphere("Li_Skull", 0.24, mat=M["bone"], loc=(0, -0.04, 1.78), parent=arm, bone="head")
    mk_torus("Li_CrownBase", 0.25, 0.045, 16, 8, M["dark_iron"], (0, -0.04, 1.94), parent=arm, bone="head")
    for sx in (-0.18, 0.0, 0.18):
        mk_crystal(f"Li_Spike_{sx}", 0.07, 0.40 if sx == 0 else 0.32, 4, M["glow_ice"], (sx, -0.04, 2.12), rot=(0, -sx * 1.4, 0), parent=arm, bone="head")
    for sx in (-0.08, 0.08):
        mk_sphere(f"Li_Eye_{sx}", 0.048, mat=M["glow_ice"], loc=(sx, -0.26, 1.80), parent=arm, bone="head")
    # Frost Staff
    mk_cyl("Li_Staff", 0.045, 0.04, 1.90, 10, M["dark_iron"], (0.86, -0.14, 1.24), rot=(0.08, 0.15, 0), parent=arm, bone="arm_r")
    mk_crystal("Li_StaffGem", 0.18, 0.50, 6, M["glow_ice"], (1.00, -0.20, 2.22), parent=arm, bone="arm_r")
    return arm


def build_boss_infernal(M):
    arm = _biped_rig("InfernalRig", scale=1.22)
    for sx, bn in [(-0.28, "leg_l"), (0.28, "leg_r")]:
        mk_box(f"In_Leg_{bn}", (0.30, 0.32, 0.58), M["obsidian"], (sx, 0, 0.32), bevel=0.05, parent=arm, bone=bn)
    mk_icosphere("In_Core", 0.44, subdiv=2, mat=M["glow_magma"], loc=(0, 0, 1.18), parent=arm, bone="chest")
    mk_box("In_ChestL", (0.44, 0.52, 0.56), M["obsidian"], (-0.30, 0, 1.26), rot=(0, 0.15, 0), bevel=0.06, parent=arm, bone="chest")
    mk_box("In_ChestR", (0.44, 0.52, 0.56), M["obsidian"], (0.30, 0, 1.26), rot=(0, -0.15, 0), bevel=0.06, parent=arm, bone="chest")
    mk_box("In_Waist", (0.56, 0.44, 0.36), M["obsidian"], (0, 0, 0.74), bevel=0.05, parent=arm, bone="pelvis")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_icosphere(f"In_Sh_{bn}", 0.32, subdiv=1, mat=M["obsidian"], loc=(side * 0.66, 0, 1.54), parent=arm, bone=bn)
        mk_icosphere(f"In_ShGlow_{bn}", 0.18, subdiv=1, mat=M["glow_magma"], loc=(side * 0.66, -0.14, 1.54), parent=arm, bone=bn)
        mk_box(f"In_Fist_{bn}", (0.34, 0.36, 0.56), M["obsidian"], (side * 0.84, -0.12, 0.96), rot=(0.2, side * 0.25, 0), bevel=0.05, parent=arm, bone=bn)
        mk_icosphere(f"In_FistGlow_{bn}", 0.16, subdiv=1, mat=M["glow_magma"], loc=(side * 0.88, -0.26, 0.76), parent=arm, bone=bn)
    mk_icosphere("In_Head", 0.26, subdiv=1, mat=M["obsidian"], loc=(0, -0.06, 1.76), parent=arm, bone="head")
    for sx in (-0.09, 0.09):
        mk_sphere(f"In_Eye_{sx}", 0.055, mat=M["glow_magma"], loc=(sx, -0.28, 1.78), parent=arm, bone="head")
    return arm


def build_boss_frost_wyrm(M):
    arm = _wing_rig("FrostWyrmRig")
    # Ribcage body + glowing frost heart
    mk_sphere("Wy_Core", 0.34, scale=(1.1, 1.4, 0.9), mat=M["glow_ice"], loc=(0, 0, 1.05), parent=arm, bone="chest")
    for y in (-0.22, 0.0, 0.22):
        mk_torus(f"Wy_Rib_{y}", 0.36, 0.05, 16, 8, M["bone"], (0, y, 1.05), rot=(math.pi / 2, 0, 0), parent=arm, bone="chest")
    # Dragon skull + swept horns
    mk_box("Wy_Skull", (0.36, 0.58, 0.28), M["bone"], (0, -0.58, 1.50), rot=(0.20, 0, 0), bevel=0.04, parent=arm, bone="head")
    for sx in (-0.18, 0.18):
        mk_crystal(f"Wy_Horn_{sx}", 0.07, 0.44, 5, M["glow_ice"], (sx, -0.34, 1.74), rot=(-0.65, -sx * 1.2, 0), parent=arm, bone="head")
    for sx in (-0.11, 0.11):
        mk_sphere(f"Wy_Eye_{sx}", 0.052, mat=M["glow_ice"], loc=(sx, -0.78, 1.56), parent=arm, bone="head")
    # Wide Skeletal Crystal Wings
    for side, bn in [(-1, "wing_l"), (1, "wing_r")]:
        mk_cyl(f"Wy_WingBone_{bn}", 0.06, 0.04, 1.28, 8, M["bone"], (side * 0.86, 0.14, 1.46), rot=(0, math.pi / 2 - side * 0.28, 0), parent=arm, bone=bn)
        for wi, xoff in enumerate((0.54, 0.88, 1.22)):
            mk_crystal(f"Wy_WingShard_{bn}_{wi}", 0.14, 0.72 - wi * 0.08, 4, M["glow_ice"],
                       (side * xoff, 0.20, 1.12 + wi * 0.10), rot=(0.15, side * 0.22, 0), parent=arm, bone=bn)
    # Skeletal Frost Tail
    for ti in range(3):
        mk_cyl(f"Wy_Tail_{ti}", 0.12 - ti * 0.025, 0.09 - ti * 0.02, 0.34, 8, M["bone"],
               (0, 0.48 + ti * 0.28, 0.86 - ti * 0.12), rot=(1.2, 0, 0), parent=arm, bone="tail")
    return arm


def build_boss_goblin_bounty(M):
    arm = _biped_rig("GoblinBountyRig", scale=1.08)
    for sx, bn in [(-0.20, "leg_l"), (0.20, "leg_r")]:
        mk_cyl(f"Gb_Leg_{bn}", 0.13, 0.11, 0.44, 10, M["goblin_green"], (sx, 0, 0.28), parent=arm, bone=bn)
        mk_box(f"Gb_Boot_{bn}", (0.20, 0.30, 0.14), M["gold"], (sx, -0.05, 0.07), parent=arm, bone=bn)
    mk_cyl("Gb_Coat", 0.46, 0.34, 0.46, 14, M["crimson"], (0, 0, 0.66), parent=arm, bone="pelvis")
    mk_torus("Gb_Belt", 0.36, 0.05, 16, 8, M["gold"], (0, 0, 0.84), parent=arm, bone="pelvis")
    mk_box("Gb_Torso", (0.62, 0.44, 0.48), M["crimson"], (0, 0, 1.14), bevel=0.05, parent=arm, bone="chest")
    # Overflowing Golden Treasure Chest on back!
    mk_box("Gb_ChestBox", (0.68, 0.42, 0.46), M["oak"], (0, 0.36, 1.32), bevel=0.03, parent=arm, bone="chest")
    mk_box("Gb_ChestGold", (0.72, 0.46, 0.10), M["gold"], (0, 0.36, 1.50), bevel=0.015, parent=arm, bone="chest")
    for ci, cx in enumerate((-0.20, 0.0, 0.20)):
        mk_sphere(f"Gb_Coin_{ci}", 0.13, mat=M["glow_gold"], loc=(cx, 0.34, 1.62 + (0.06 if ci == 1 else 0)), parent=arm, bone="chest")
    for side, bn in [(-1, "arm_l"), (1, "arm_r")]:
        mk_sphere(f"Gb_Sh_{bn}", 0.18, mat=M["gold"], loc=(side * 0.44, 0, 1.36), parent=arm, bone=bn)
        mk_cyl(f"Gb_Arm_{bn}", 0.10, 0.09, 0.42, 10, M["goblin_green"], (side * 0.58, -0.06, 1.10), rot=(0.2, side * 0.45, 0), parent=arm, bone=bn)
    # Jeweled Scepter
    mk_cyl("Gb_Scepter", 0.04, 0.04, 1.12, 10, M["gold"], (0.78, -0.14, 1.24), rot=(0.15, 0.25, 0), parent=arm, bone="arm_r")
    mk_crystal("Gb_ScepterGem", 0.16, 0.32, 6, M["glow_gold"], (0.90, -0.22, 1.82), parent=arm, bone="arm_r")
    # Big-eared Goblin King Head + Crown
    mk_sphere("Gb_Head", 0.24, mat=M["goblin_green"], loc=(0, -0.06, 1.60), parent=arm, bone="head")
    for sx in (-0.30, 0.30):
        mk_cyl(f"Gb_Ear_{sx}", 0.07, 0.015, 0.28, 8, M["goblin_green"], (sx, -0.04, 1.62), rot=(0, -sx * 3.8, 0), parent=arm, bone="head")
    mk_torus("Gb_Crown", 0.22, 0.055, 16, 8, M["gold"], (0, -0.06, 1.80), parent=arm, bone="head")
    for sx in (-0.08, 0.08):
        mk_sphere(f"Gb_Eye_{sx}", 0.044, mat=M["glow_gold"], loc=(sx, -0.28, 1.62), parent=arm, bone="head")
    return arm


# --- 6-Frame Skeletal Poses ---

def _biped_walk():
    return [
        {"pelvis": {"loc": (0, 0, 0.00)}, "chest": {"rot": (6, 0, -8)}, "leg_l": {"rot": (24, 0, 0)}, "leg_r": {"rot": (-22, 0, 0)}, "arm_l": {"rot": (-22, 0, -8)}, "arm_r": {"rot": (20, 0, 8)}},
        {"pelvis": {"loc": (0, 0, 0.05)}, "chest": {"rot": (10, 0, -4)}, "leg_l": {"rot": (12, 0, 0)}, "leg_r": {"rot": (-10, 0, 0)}, "arm_l": {"rot": (-10, 0, -6)}, "arm_r": {"rot": (12, 0, 6)}},
        {"pelvis": {"loc": (0, 0, 0.02)}, "chest": {"rot": (4, 0, 4)}, "leg_l": {"rot": (-10, 0, 0)}, "leg_r": {"rot": (12, 0, 0)}, "arm_l": {"rot": (10, 0, -4)}, "arm_r": {"rot": (-10, 0, 4)}},
        {"pelvis": {"loc": (0, 0, 0.00)}, "chest": {"rot": (6, 0, 8)}, "leg_l": {"rot": (-22, 0, 0)}, "leg_r": {"rot": (24, 0, 0)}, "arm_l": {"rot": (20, 0, -8)}, "arm_r": {"rot": (-22, 0, 8)}},
        {"pelvis": {"loc": (0, 0, 0.05)}, "chest": {"rot": (10, 0, 4)}, "leg_l": {"rot": (-12, 0, 0)}, "leg_r": {"rot": (10, 0, 0)}, "arm_l": {"rot": (12, 0, -6)}, "arm_r": {"rot": (-12, 0, 6)}},
        {"pelvis": {"loc": (0, 0, 0.02)}, "chest": {"rot": (4, 0, -4)}, "leg_l": {"rot": (10, 0, 0)}, "leg_r": {"rot": (-8, 0, 0)}, "arm_l": {"rot": (-12, 0, -4)}, "arm_r": {"rot": (8, 0, 4)}},
    ]


def _biped_cast():
    return [
        {"pelvis": {"loc": (0, 0, 0.02)}, "chest": {"rot": (-8, 0, -10)}, "arm_l": {"rot": (-24, 0, -18)}, "arm_r": {"rot": (-28, 0, 18)}, "head": {"rot": (-6, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.06)}, "chest": {"rot": (-16, 0, -4)}, "arm_l": {"rot": (-46, 0, -30)}, "arm_r": {"rot": (-50, 0, 30)}, "head": {"rot": (-14, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.10)}, "chest": {"rot": (-22, 0, 0)}, "arm_l": {"rot": (-64, 0, -38)}, "arm_r": {"rot": (-64, 0, 38)}, "head": {"rot": (-18, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.04)}, "chest": {"rot": (10, 0, 12)}, "arm_l": {"rot": (16, 0, -28)}, "arm_r": {"rot": (22, 0, 28)}, "head": {"rot": (8, 0, 0)}},
        {"pelvis": {"loc": (0, 0, -0.02)}, "chest": {"rot": (20, 0, 18)}, "arm_l": {"rot": (34, 0, -22)}, "arm_r": {"rot": (38, 0, 22)}, "head": {"rot": (14, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.00)}, "chest": {"rot": (6, 0, 6)}, "arm_l": {"rot": (8, 0, -10)}, "arm_r": {"rot": (10, 0, 10)}, "head": {"rot": (4, 0, 0)}},
    ]


def _biped_death():
    return [
        {"root": {"rot": (8, 0, -4)}, "chest": {"rot": (-12, 0, -8)}, "arm_l": {"rot": (-20, 0, -22)}, "arm_r": {"rot": (-18, 0, 22)}},
        {"root": {"rot": (24, 0, -10)}, "chest": {"rot": (10, 0, -12)}, "arm_l": {"rot": (10, 0, -32)}, "arm_r": {"rot": (12, 0, 32)}},
        {"root": {"rot": (44, 0, -14)}, "chest": {"rot": (18, 0, -8)}, "arm_l": {"rot": (28, 0, -42)}, "arm_r": {"rot": (30, 0, 42)}},
        {"root": {"rot": (64, 0, -18)}, "chest": {"rot": (22, 0, 0)}, "arm_l": {"rot": (40, 0, -48)}, "arm_r": {"rot": (42, 0, 48)}},
        {"root": {"rot": (78, 0, -20)}, "chest": {"rot": (24, 0, 4)}, "arm_l": {"rot": (48, 0, -52)}, "arm_r": {"rot": (48, 0, 52)}},
        {"root": {"rot": (86, 0, -22)}, "chest": {"rot": (26, 0, 6)}, "arm_l": {"rot": (52, 0, -56)}, "arm_r": {"rot": (52, 0, 56)}},
    ]


def _wing_walk():
    return [
        {"pelvis": {"loc": (0, 0, 0.00)}, "wing_l": {"rot": (0, 28, 0)}, "wing_r": {"rot": (0, -28, 0)}, "head": {"rot": (4, 0, -4)}, "tail": {"rot": (6, 0, 6)}},
        {"pelvis": {"loc": (0, 0, 0.08)}, "wing_l": {"rot": (0, 10, 0)}, "wing_r": {"rot": (0, -10, 0)}, "head": {"rot": (0, 0, -2)}, "tail": {"rot": (-4, 0, 3)}},
        {"pelvis": {"loc": (0, 0, 0.14)}, "wing_l": {"rot": (0, -18, 0)}, "wing_r": {"rot": (0, 18, 0)}, "head": {"rot": (-6, 0, 0)}, "tail": {"rot": (-12, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.10)}, "wing_l": {"rot": (0, -28, 0)}, "wing_r": {"rot": (0, 28, 0)}, "head": {"rot": (-4, 0, 4)}, "tail": {"rot": (-6, 0, -6)}},
        {"pelvis": {"loc": (0, 0, 0.04)}, "wing_l": {"rot": (0, -6, 0)}, "wing_r": {"rot": (0, 6, 0)}, "head": {"rot": (2, 0, 2)}, "tail": {"rot": (4, 0, -3)}},
        {"pelvis": {"loc": (0, 0, -0.02)}, "wing_l": {"rot": (0, 18, 0)}, "wing_r": {"rot": (0, -18, 0)}, "head": {"rot": (6, 0, 0)}, "tail": {"rot": (10, 0, 0)}},
    ]


def _wing_cast():
    return [
        {"pelvis": {"loc": (0, 0, 0.06)}, "chest": {"rot": (-10, 0, 0)}, "wing_l": {"rot": (0, 32, -12)}, "wing_r": {"rot": (0, -32, 12)}, "head": {"rot": (-14, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.14)}, "chest": {"rot": (-22, 0, 0)}, "wing_l": {"rot": (0, 46, -20)}, "wing_r": {"rot": (0, -46, 20)}, "head": {"rot": (-24, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.18)}, "chest": {"rot": (-28, 0, 0)}, "wing_l": {"rot": (0, 52, -26)}, "wing_r": {"rot": (0, -52, 26)}, "head": {"rot": (-30, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.08)}, "chest": {"rot": (14, 0, 0)}, "wing_l": {"rot": (0, -24, 14)}, "wing_r": {"rot": (0, 24, -14)}, "head": {"rot": (18, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.02)}, "chest": {"rot": (22, 0, 0)}, "wing_l": {"rot": (0, -36, 18)}, "wing_r": {"rot": (0, 36, -18)}, "head": {"rot": (24, 0, 0)}},
        {"pelvis": {"loc": (0, 0, 0.04)}, "chest": {"rot": (6, 0, 0)}, "wing_l": {"rot": (0, -10, 6)}, "wing_r": {"rot": (0, 10, -6)}, "head": {"rot": (6, 0, 0)}},
    ]


def _wing_death():
    return [
        {"root": {"rot": (10, 0, 0)}, "wing_l": {"rot": (0, -14, -10)}, "wing_r": {"rot": (0, 14, 10)}, "head": {"rot": (14, 0, 0)}},
        {"root": {"rot": (28, 0, -6)}, "wing_l": {"rot": (0, -30, -22)}, "wing_r": {"rot": (0, 30, 22)}, "head": {"rot": (24, 0, 0)}},
        {"root": {"rot": (48, 0, -12)}, "wing_l": {"rot": (0, -44, -34)}, "wing_r": {"rot": (0, 44, 34)}, "head": {"rot": (34, 0, 0)}},
        {"root": {"rot": (66, 0, -16)}, "wing_l": {"rot": (0, -54, -42)}, "wing_r": {"rot": (0, 54, 42)}, "head": {"rot": (42, 0, 0)}},
        {"root": {"rot": (78, 0, -20)}, "wing_l": {"rot": (0, -60, -48)}, "wing_r": {"rot": (0, 60, 48)}, "head": {"rot": (46, 0, 0)}},
        {"root": {"rot": (86, 0, -22)}, "wing_l": {"rot": (0, -64, -52)}, "wing_r": {"rot": (0, 64, 52)}, "head": {"rot": (50, 0, 0)}},
    ]


def render_strip(arm, poses, cell_sz, out_path, tmp_path):
    sc = bpy.context.scene
    sc.render.resolution_x = cell_sz * 2
    sc.render.resolution_y = cell_sz * 2
    strip = Image.new("RGBA", (cell_sz * 6, cell_sz), (0, 0, 0, 0))
    hashes = set()
    for fi, pose in enumerate(poses):
        pose_armature(arm, pose)
        frame = render_cell(tmp_path, cell_sz, cell_sz, outline_px=2, pad_px=9, anchor_bottom=True, fill_ratio=0.92)
        bbox = frame.getbbox()
        assert bbox is not None, f"{out_path} frame {fi} empty!"
        x0, y0, x1, y1 = bbox
        assert x0 >= 4 and y0 >= 4 and x1 <= cell_sz - 4 and y1 <= cell_sz - 4, \
            f"{out_path} frame {fi} clips gutter 4: {bbox} in {cell_sz}x{cell_sz}"
        hashes.add(hashlib.sha256(frame.tobytes()).hexdigest())
        strip.paste(frame, (fi * cell_sz, 0))
    assert len(hashes) == 6, f"{out_path} only {len(hashes)}/6 distinct frames!"
    strip.save(out_path, "PNG")
    print(f"Saved {os.path.basename(out_path)} {strip.size} (6/6 distinct)")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    tmp_path = "/tmp/gc_blender_enemy_frame.png"

    sc = reset_scene(samples=14, res_x=224, res_y=224)
    sc.cycles.adaptive_threshold = 0.035
    setup_studio_lighting()
    setup_isometric_camera(ortho_scale=4.2, pitch_deg=35.0, yaw_deg=-10.0, target=(0.0, 0.0, 1.05))
    M = _mats()

    specs = [
        # (builder_fn, strips: [(filename, cell_sz, poses)])
        (lambda: build_grunt(M), [("grunt_walk.png", 112, _biped_walk())]),
        (lambda: build_ghoul(M), [("ghoul_walk.png", 112, _biped_walk())]),
        (lambda: build_troll(M), [("troll_walk.png", 112, _biped_walk())]),
        (lambda: build_knight(M), [("knight_walk.png", 112, _biped_walk())]),
        (lambda: build_shade(M), [("shade_walk.png", 112, _biped_walk())]),
        (lambda: build_gargoyle(M), [("gargoyle_walk.png", 112, _wing_walk())]),
        (lambda: build_abomination(M, boss=False), [("abomination_walk.png", 112, _biped_walk())]),
        (lambda: build_abomination(M, boss=True), [
            ("boss_abom_walk.png", 144, _biped_walk()),
            ("boss_abom_cast.png", 144, _biped_cast()),
            ("boss_abom_death.png", 144, _biped_death()),
        ]),
        (lambda: build_boss_lich(M), [
            ("boss_lich_lord_walk.png", 112, _biped_walk()),
            ("boss_lich_lord_cast.png", 144, _biped_cast()),
            ("boss_lich_lord_death.png", 144, _biped_death()),
        ]),
        (lambda: build_boss_infernal(M), [
            ("infernal_walk.png", 112, _biped_walk()),
            ("infernal_roar.png", 144, _biped_cast()),
            ("infernal_death.png", 144, _biped_death()),
        ]),
        (lambda: build_boss_frost_wyrm(M), [
            ("boss_frost_wyrm_walk.png", 112, _wing_walk()),
            ("boss_frost_wyrm_cast.png", 144, _wing_cast()),
            ("boss_frost_wyrm_death.png", 144, _wing_death()),
        ]),
        (lambda: build_boss_goblin_bounty(M), [
            ("goblin_bounty_walk.png", 112, _biped_walk()),
            ("goblin_bounty_cast.png", 144, _biped_cast()),
            ("goblin_bounty_death.png", 144, _biped_death()),
        ]),
    ]

    for builder, strips in specs:
        clear_meshes_and_rigs()
        arm = builder()
        for fname, cell_sz, poses in strips:
            render_strip(arm, poses, cell_sz, os.path.join(OUT_DIR, fname), tmp_path)

    if os.path.exists(tmp_path):
        os.remove(tmp_path)
    print("ALL 22 ENEMY & BOSS STRIPS RENDERED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
