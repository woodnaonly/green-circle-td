"""Build all 42 3D PBR tower bastions, crowns, mythic forms, specializations, projectiles,
and 96x96 composite tower/turret icons for Emerald Loop TD using Blender 3.4.1 (EL4CTEO/blender-skills).

Outputs:
- assets/sprites/towers/armory.png (864x1008, 6 cols x 7 rows of 144x144)
- assets/sprites/towers/tower_*.png (12 composite 96x96 icons)
- assets/sprites/towers/turret_archer.png & turret_cannon.png (96x96)
"""

import math
import os
import sys
import bpy
from PIL import Image

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
sys.path.insert(0, SCRIPT_DIR)

import blender_kit as bk

OUT_DIR = os.path.join(REPO_ROOT, "assets", "sprites", "towers")
TMP_PNG = "/tmp/gc_blender_armory_cell.png"

BASE_COLS = ["archer", "frost", "poison", "cannon", "lightning", "aura"]
MYTHIC_COLS = ["frost_dragon", "plague_doom", "lunar_temple", "storm_shrine", "cryo_fortress", "wither_altar"]

# Shared PBR material palette grounded in EL4CTEO/blender-skills references/pbr-values.md
MATS = {}


def init_materials():
    MATS["gold"] = bk.make_smart_pbr("M_Gold", bk.PBR_METALS["gold"], metallic=1.0, roughness=0.22, bump_strength=0.05)
    MATS["brass"] = bk.make_smart_pbr("M_Brass", bk.PBR_METALS["brass"], metallic=1.0, roughness=0.28, bump_strength=0.06)
    MATS["copper"] = bk.make_smart_pbr("M_Copper", bk.PBR_METALS["copper"], metallic=1.0, roughness=0.26, bump_strength=0.06)
    MATS["steel"] = bk.make_smart_pbr("M_Steel", bk.PBR_METALS["steel"], metallic=1.0, roughness=0.34, bump_strength=0.07)
    MATS["iron"] = bk.make_smart_pbr("M_DarkIron", bk.PBR_METALS["dark_iron"], metallic=0.95, roughness=0.44, bump_strength=0.10)
    MATS["oak"] = bk.make_smart_pbr("M_Oak", (0.34, 0.20, 0.10), metallic=0.0, roughness=0.58, coat=0.20, bump_strength=0.12)
    MATS["stone"] = bk.make_smart_pbr("M_Stone", (0.32, 0.34, 0.38), metallic=0.0, roughness=0.78, bump_strength=0.14)
    MATS["obsidian"] = bk.make_smart_pbr("M_Obsidian", (0.14, 0.13, 0.18), metallic=0.15, roughness=0.32, coat=0.55, bump_strength=0.08)
    MATS["emerald_wood"] = bk.make_smart_pbr("M_EmeraldWood", (0.12, 0.44, 0.24), metallic=0.0, roughness=0.48, coat=0.35, bump_strength=0.10)
    MATS["frost_stone"] = bk.make_smart_pbr("M_FrostStone", (0.18, 0.38, 0.62), metallic=0.05, roughness=0.38, coat=0.50, bump_strength=0.10)
    MATS["venom_slate"] = bk.make_smart_pbr("M_VenomSlate", (0.26, 0.18, 0.36), metallic=0.05, roughness=0.50, coat=0.25, bump_strength=0.10)
    MATS["crimson_lacquer"] = bk.make_smart_pbr("M_CrimsonLacquer", (0.58, 0.14, 0.12), metallic=0.05, roughness=0.28, coat=0.80, bump_strength=0.06)
    MATS["arcane_indigo"] = bk.make_smart_pbr("M_ArcaneIndigo", (0.28, 0.16, 0.54), metallic=0.10, roughness=0.34, coat=0.60, bump_strength=0.08)
    MATS["ivory"] = bk.make_smart_pbr("M_Ivory", (0.82, 0.76, 0.62), metallic=0.0, roughness=0.45, coat=0.25, bump_strength=0.06)

    # Emissive clearcoat gems & energy cores
    MATS["gem_emerald"] = bk.make_gem_mat("G_Emerald", (0.16, 0.92, 0.48), 2.4)
    MATS["gem_ice"] = bk.make_gem_mat("G_Ice", (0.24, 0.84, 1.00), 2.6)
    MATS["gem_venom"] = bk.make_gem_mat("G_Venom", (0.48, 0.98, 0.18), 2.8)
    MATS["gem_ruby"] = bk.make_gem_mat("G_Ruby", (1.00, 0.26, 0.14), 2.6)
    MATS["gem_lightning"] = bk.make_gem_mat("G_Lightning", (0.68, 0.42, 1.00), 3.0)
    MATS["gem_amber"] = bk.make_gem_mat("G_Amber", (1.00, 0.74, 0.14), 2.6)
    MATS["gem_moon"] = bk.make_gem_mat("G_Moon", (0.84, 0.94, 1.00), 3.2)
    MATS["gem_gold_glow"] = bk.make_gem_mat("G_GoldGlow", (1.00, 0.88, 0.36), 3.0)


def build_bastion(theme, mythic=False):
    """Build a beveled octagonal 3D fortified tower bastion with metallic collar, wings, and inset gem."""
    body_map = {
        "archer": (MATS["emerald_wood"], MATS["gold"], MATS["gem_emerald"]),
        "frost": (MATS["frost_stone"], MATS["steel"], MATS["gem_ice"]),
        "poison": (MATS["venom_slate"], MATS["brass"], MATS["gem_venom"]),
        "cannon": (MATS["iron"], MATS["crimson_lacquer"], MATS["gem_ruby"]),
        "lightning": (MATS["arcane_indigo"], MATS["gold"], MATS["gem_lightning"]),
        "aura": (MATS["crimson_lacquer"], MATS["gold"], MATS["gem_amber"]),
        "frost_dragon": (MATS["frost_stone"], MATS["gold"], MATS["gem_ice"]),
        "plague_doom": (MATS["venom_slate"], MATS["iron"], MATS["gem_venom"]),
        "lunar_temple": (MATS["obsidian"], MATS["gold"], MATS["gem_moon"]),
        "storm_shrine": (MATS["arcane_indigo"], MATS["gold"], MATS["gem_lightning"]),
        "cryo_fortress": (MATS["frost_stone"], MATS["steel"], MATS["gem_ice"]),
        "wither_altar": (MATS["obsidian"], MATS["venom_slate"], MATS["gem_venom"]),
    }
    body_m, trim_m, gem_m = body_map[theme]

    # Lower foundation slab (8-sided)
    bk.mk_cyl("BasePlinth", 0.94, 0.86, 0.24, segs=8, mat=MATS["obsidian"], loc=(0, 0, 0.12), bevel=0.022)
    # Main tapered armored wall
    bk.mk_cyl("BaseWall", 0.82, 0.72, 0.44, segs=8, mat=body_m, loc=(0, 0, 0.42), bevel=0.020)
    # Metallic upper rim ring
    bk.mk_torus("BaseRim", 0.72, 0.085, major_seg=24, minor_seg=10, mat=trim_m, loc=(0, 0, 0.66))
    # Dark interior well
    bk.mk_cyl("BaseWell", 0.62, 0.62, 0.12, segs=16, mat=MATS["obsidian"], loc=(0, 0, 0.62), bevel=0.01)
    # 4 corner buttress pillars
    for i in range(4):
        ang = math.radians(45 + i * 90)
        bx, by = math.cos(ang) * 0.76, math.sin(ang) * 0.76
        bk.mk_box(f"Buttress_{i}", (0.20, 0.20, 0.50), mat=trim_m, loc=(bx, by, 0.42), rot=(0, 0, ang), bevel=0.02)
    # Front inset heraldic crystal + gold bezel
    bk.mk_box("FrontBezel", (0.34, 0.14, 0.38), mat=MATS["gold"], loc=(0, -0.76, 0.40), bevel=0.018)
    bk.mk_crystal("FrontGem", 0.13, 0.34, segs=6, mat=gem_m, loc=(0, -0.82, 0.40))

    # Side signature fins / canisters / runes
    for side in (-1, 1):
        if theme in ("archer", "lunar_temple"):
            bk.mk_box(f"Wing_{side}", (0.38, 0.10, 0.24), mat=body_m if not mythic else MATS["gold"],
                      loc=(side * 0.86, -0.05, 0.52), rot=(0.15, side * -0.42, 0), bevel=0.018)
        elif theme in ("frost", "frost_dragon", "cryo_fortress"):
            bk.mk_crystal(f"IceFin_{side}", 0.16, 0.54, segs=6, mat=MATS["gem_ice"],
                          loc=(side * 0.84, 0.0, 0.52), rot=(0, side * 0.35, 0))
        elif theme in ("poison", "plague_doom", "wither_altar"):
            bk.mk_cyl(f"Vial_{side}", 0.14, 0.14, 0.46, segs=12, mat=MATS["gem_venom"],
                      loc=(side * 0.82, 0.0, 0.48), bevel=0.014)
            bk.mk_cyl(f"VialCap_{side}", 0.16, 0.16, 0.08, segs=12, mat=MATS["iron"],
                      loc=(side * 0.82, 0.0, 0.72), bevel=0.01)
        elif theme == "cannon":
            bk.mk_sphere(f"Knob_{side}", 0.18, mat=MATS["iron"], loc=(side * 0.82, -0.1, 0.46))
            bk.mk_sphere(f"KnobGem_{side}", 0.10, mat=MATS["gem_ruby"], loc=(side * 0.86, -0.22, 0.46))
        elif theme in ("lightning", "storm_shrine"):
            bk.mk_cyl(f"Coil_{side}", 0.11, 0.18, 0.48, segs=8, mat=MATS["copper"],
                      loc=(side * 0.84, 0.0, 0.50), rot=(0, side * 0.25, 0), bevel=0.012)
            bk.mk_sphere(f"CoilTip_{side}", 0.12, mat=MATS["gem_lightning"], loc=(side * 0.90, 0.0, 0.74))
        elif theme == "aura":
            bk.mk_box(f"Banner_{side}", (0.28, 0.10, 0.36), mat=MATS["crimson_lacquer"],
                      loc=(side * 0.84, 0.0, 0.48), rot=(0, side * -0.28, 0), bevel=0.016)
    if mythic:
        # Mythic golden crown collar & glowing rune ring
        bk.mk_torus("MythicHalo", 0.88, 0.045, major_seg=28, minor_seg=8, mat=gem_m, loc=(0, 0, 0.28))


def build_base_crown(tid):
    """Row 1: 6 base tower crowns."""
    if tid == "archer":
        # Sculpted emerald ranger hood + golden recurve bow + nocked arrow
        bk.mk_cyl("Ped", 0.42, 0.34, 0.22, segs=8, mat=MATS["oak"], loc=(0, 0, 0.15))
        bk.mk_torus("BowArc", 0.58, 0.075, major_seg=24, minor_seg=10, mat=MATS["gold"],
                    loc=(0, -0.08, 0.48), rot=(math.radians(78), 0, 0))
        bk.mk_cyl("Hood", 0.36, 0.06, 0.62, segs=12, mat=MATS["emerald_wood"], loc=(0, 0.06, 0.68), rot=(-0.22, 0, 0))
        bk.mk_cyl("ArrowShaft", 0.04, 0.04, 0.92, segs=8, mat=MATS["gold"], loc=(0.14, -0.22, 0.56), rot=(0, math.radians(60), math.radians(-22)))
        bk.mk_crystal("ArrowHead", 0.10, 0.28, segs=4, mat=MATS["gem_emerald"], loc=(0.50, -0.36, 0.74), rot=(0, math.radians(60), math.radians(-22)))
        bk.mk_crystal("CenterGem", 0.13, 0.28, segs=6, mat=MATS["gem_emerald"], loc=(0, -0.58, 0.42))
    elif tid == "frost":
        # Faceted crystal spire cluster in silver claw cradle
        bk.mk_cyl("Cradle", 0.46, 0.38, 0.24, segs=8, mat=MATS["steel"], loc=(0, 0, 0.18))
        bk.mk_crystal("MainIce", 0.28, 1.05, segs=6, mat=MATS["gem_ice"], loc=(0, 0, 0.66))
        for side in (-1, 1):
            bk.mk_crystal(f"SubIce_{side}", 0.18, 0.68, segs=6, mat=MATS["frost_stone"],
                          loc=(side * 0.42, -0.05, 0.48), rot=(0, side * 0.42, 0))
        bk.mk_sphere("CoreOrb", 0.14, mat=MATS["gem_moon"], loc=(0, -0.42, 0.28))
    elif tid == "poison":
        # Cast-iron alchemical cauldron with bubbling toxic emerald brew
        bk.mk_sphere("Cauldron", 0.54, scale=(1.05, 1.05, 0.78), mat=MATS["iron"], loc=(0, 0, 0.42))
        bk.mk_torus("CauldronRim", 0.50, 0.08, mat=MATS["brass"], loc=(0, 0, 0.66))
        bk.mk_cyl("Brew", 0.46, 0.46, 0.08, segs=16, mat=MATS["gem_venom"], loc=(0, 0, 0.65))
        for bx, by, bz, br in [(0.0, 0.0, 0.88, 0.24), (-0.22, -0.12, 0.78, 0.14), (0.24, 0.08, 0.96, 0.12), (-0.08, 0.16, 1.08, 0.09)]:
            bk.mk_sphere(f"Bub_{bx}_{bz}", br, mat=MATS["gem_venom"], loc=(bx, by, bz))
    elif tid == "cannon":
        # Heavy cast-iron mortar cannon with golden muzzle ring & ruby rivets
        bk.mk_cyl("Mount", 0.50, 0.44, 0.26, segs=8, mat=MATS["iron"], loc=(0, 0, 0.18))
        bk.mk_cyl("Barrel", 0.34, 0.40, 0.86, segs=16, mat=MATS["iron"], loc=(0.06, -0.06, 0.62), rot=(math.radians(32), math.radians(24), 0), bevel=0.02)
        bk.mk_torus("MuzzleGold", 0.38, 0.075, mat=MATS["gold"], loc=(0.24, -0.32, 0.94), rot=(math.radians(32), math.radians(24), 0))
        bk.mk_sphere("FuseCore", 0.22, mat=MATS["gem_amber"], loc=(0.22, -0.30, 0.90))
        bk.mk_sphere("SideGem", 0.13, mat=MATS["gem_ruby"], loc=(-0.34, -0.26, 0.38))
    elif tid == "lightning":
        # Arcane Tesla coil orb flanked by gilded wing conductors
        bk.mk_cyl("CoilBase", 0.46, 0.34, 0.24, segs=8, mat=MATS["arcane_indigo"], loc=(0, 0, 0.18))
        bk.mk_sphere("PlasmaOrb", 0.42, mat=MATS["gem_lightning"], loc=(0, 0, 0.64))
        bk.mk_torus("OrbRing", 0.48, 0.055, mat=MATS["gold"], loc=(0, 0, 0.64), rot=(math.radians(65), math.radians(22), 0))
        for side in (-1, 1):
            bk.mk_box(f"Conductor_{side}", (0.20, 0.12, 0.66), mat=MATS["gold"],
                      loc=(side * 0.56, 0.0, 0.62), rot=(0, side * 0.32, 0), bevel=0.018)
        bk.mk_crystal("BoltCore", 0.16, 0.46, segs=4, mat=MATS["gem_gold_glow"], loc=(0, -0.44, 0.64))
    elif tid == "aura":
        # Gilded crimson war drum with twin bronze mallets
        bk.mk_cyl("DrumBody", 0.58, 0.52, 0.36, segs=16, mat=MATS["crimson_lacquer"], loc=(0, 0, 0.36), bevel=0.02)
        bk.mk_cyl("DrumSkin", 0.50, 0.50, 0.04, segs=16, mat=MATS["ivory"], loc=(0, 0, 0.55), bevel=0.008)
        bk.mk_torus("DrumRim", 0.54, 0.06, mat=MATS["gold"], loc=(0, 0, 0.55))
        bk.mk_crystal("StarCrest", 0.22, 0.12, segs=6, mat=MATS["gem_ruby"], loc=(0, 0, 0.60))
        for side in (-1, 1):
            bk.mk_cyl(f"Stick_{side}", 0.04, 0.04, 0.68, segs=8, mat=MATS["oak"],
                      loc=(side * 0.52, -0.05, 0.72), rot=(0, side * 0.55, 0))
            bk.mk_sphere(f"Mallet_{side}", 0.15, mat=MATS["gem_ruby"], loc=(side * 0.70, -0.05, 0.96))


def build_mythic_crown(mid):
    """Row 3: 6 mythic tower crowns."""
    if mid == "frost_dragon":
        # Sculpted crystal dragon head with horned crown & glacial wings
        bk.mk_sphere("Skull", 0.42, scale=(1.1, 1.25, 0.85), mat=MATS["frost_stone"], loc=(0, -0.08, 0.56))
        bk.mk_box("Snout", (0.36, 0.44, 0.26), mat=MATS["gem_ice"], loc=(0, -0.46, 0.46), bevel=0.025)
        for side in (-1, 1):
            bk.mk_crystal(f"Horn_{side}", 0.13, 0.64, segs=6, mat=MATS["gem_ice"],
                          loc=(side * 0.28, 0.16, 0.92), rot=(-0.45, side * 0.35, 0))
            bk.mk_box(f"Wing_{side}", (0.58, 0.12, 0.34), mat=MATS["gem_ice"],
                      loc=(side * 0.64, 0.06, 0.60), rot=(0.2, side * -0.35, 0), bevel=0.02)
            bk.mk_sphere(f"Eye_{side}", 0.08, mat=MATS["gem_moon"], loc=(side * 0.18, -0.44, 0.62))
    elif mid == "plague_doom":
        # Twin-vial alchemical doom mortar with skull emblem & glowing acid core
        bk.mk_cyl("Mortar", 0.38, 0.44, 0.86, segs=16, mat=MATS["venom_slate"], loc=(-0.10, -0.04, 0.60), rot=(0.35, -0.32, 0))
        bk.mk_torus("MouthGold", 0.42, 0.07, mat=MATS["gold"], loc=(-0.28, -0.26, 0.92), rot=(0.35, -0.32, 0))
        bk.mk_sphere("AcidCore", 0.24, mat=MATS["gem_venom"], loc=(-0.28, -0.26, 0.92))
        bk.mk_sphere("Skull", 0.28, scale=(1.0, 0.9, 1.05), mat=MATS["ivory"], loc=(0.36, -0.32, 0.42))
        for side in (-1, 1):
            bk.mk_sphere(f"SkEye_{side}", 0.06, mat=MATS["obsidian"], loc=(0.36 + side * 0.09, -0.54, 0.46))
    elif mid == "lunar_temple":
        # Gilded crescent moon sanctuary cradling a levitating radiant moonstone
        bk.mk_cyl("AltarBase", 0.44, 0.32, 0.22, segs=8, mat=MATS["obsidian"], loc=(0, 0, 0.16))
        # Crescent forged from overlapping curved horns
        for side in (-1, 1):
            bk.mk_cyl(f"Crescent_{side}", 0.16, 0.04, 0.84, segs=12, mat=MATS["gold"],
                      loc=(side * 0.42, 0.0, 0.62), rot=(0, side * -0.52, 0))
        bk.mk_torus("LowerArc", 0.50, 0.10, mat=MATS["gold"], loc=(0, 0, 0.42), rot=(math.radians(82), 0, 0))
        bk.mk_sphere("MoonOrb", 0.28, mat=MATS["gem_moon"], loc=(0, -0.08, 0.82))
        bk.mk_crystal("MoonStar", 0.14, 0.44, segs=4, mat=MATS["gem_ice"], loc=(0, -0.14, 0.82))
    elif mid == "storm_shrine":
        # Winged gilded storm spearhead + floating plasma conductor
        bk.mk_cyl("Shaft", 0.12, 0.12, 1.05, segs=8, mat=MATS["arcane_indigo"], loc=(0, 0, 0.56))
        bk.mk_crystal("SpearTip", 0.22, 0.68, segs=4, mat=MATS["gem_lightning"], loc=(0, 0, 0.98))
        for side in (-1, 1):
            bk.mk_box(f"StormWing_{side}", (0.62, 0.12, 0.28), mat=MATS["gold"],
                      loc=(side * 0.54, 0.0, 0.66), rot=(0.15, side * -0.35, 0), bevel=0.018)
            bk.mk_crystal(f"WingTip_{side}", 0.12, 0.36, segs=4, mat=MATS["gem_ice"],
                          loc=(side * 0.84, 0.0, 0.82), rot=(0, side * 0.55, 0))
        bk.mk_sphere("StormCore", 0.18, mat=MATS["gem_lightning"], loc=(0, -0.18, 0.32))
    elif mid == "cryo_fortress":
        # Glacial siege mortar flanked by twin massive ice shards
        bk.mk_cyl("CryoBarrel", 0.34, 0.40, 0.84, segs=16, mat=MATS["frost_stone"], loc=(0, -0.05, 0.58), rot=(0.38, 0.20, 0))
        bk.mk_torus("CryoRim", 0.38, 0.07, mat=MATS["gold"], loc=(0.12, -0.32, 0.90), rot=(0.38, 0.20, 0))
        bk.mk_sphere("FrostCore", 0.22, mat=MATS["gem_ice"], loc=(0.12, -0.32, 0.90))
        for side in (-1, 1):
            bk.mk_crystal(f"CryoShard_{side}", 0.22, 0.78, segs=6, mat=MATS["gem_ice"],
                          loc=(side * 0.58, -0.04, 0.52), rot=(0, side * 0.48, 0))
    elif mid == "wither_altar":
        # All-seeing glowing emerald eye suspended in obsidian gilded diamond frame
        bk.mk_torus("EyeFrame", 0.52, 0.09, mat=MATS["gold"], loc=(0, 0, 0.68), rot=(math.radians(82), 0, 0))
        bk.mk_sphere("EyeWhite", 0.36, scale=(1.1, 0.7, 0.9), mat=MATS["gem_venom"], loc=(0, -0.04, 0.68))
        bk.mk_sphere("Pupil", 0.16, scale=(0.6, 1.0, 1.15), mat=MATS["obsidian"], loc=(0, -0.26, 0.68))
        for side in (-1, 1):
            bk.mk_box(f"AltarWing_{side}", (0.48, 0.10, 0.24), mat=MATS["arcane_indigo"],
                      loc=(side * 0.62, 0.02, 0.66), rot=(0, side * -0.32, 0), bevel=0.016)
        bk.mk_sphere("AltarSkull", 0.20, mat=MATS["ivory"], loc=(0, -0.34, 0.28))


def build_projectile(idx):
    """Row 4: 6 volumetric 3D projectiles & muzzle bursts."""
    if idx == 0:  # Golden emerald-fletched arrow pointing right
        bk.mk_cyl("Shaft", 0.06, 0.06, 1.25, segs=8, mat=MATS["gold"], loc=(-0.05, 0, 0.5), rot=(0, math.radians(90), 0))
        bk.mk_crystal("Tip", 0.18, 0.46, segs=4, mat=MATS["gem_emerald"], loc=(0.56, 0, 0.5), rot=(0, math.radians(90), 0))
        bk.mk_box("Fletch", (0.28, 0.06, 0.28), mat=MATS["gem_amber"], loc=(-0.60, 0, 0.5), bevel=0.01)
    elif idx == 1:  # Faceted glowing ice lance shard
        bk.mk_crystal("IceProj", 0.28, 1.15, segs=6, mat=MATS["gem_ice"], loc=(0, 0, 0.5), rot=(0, math.radians(90), 0))
        bk.mk_crystal("IceCore", 0.16, 0.65, segs=6, mat=MATS["gem_moon"], loc=(0.15, 0, 0.5), rot=(0, math.radians(90), 0))
    elif idx == 2:  # Glowing toxic venom globule + trailing droplets
        bk.mk_sphere("Glob", 0.36, scale=(1.25, 0.9, 0.9), mat=MATS["gem_venom"], loc=(0.15, 0, 0.5))
        bk.mk_sphere("Drop1", 0.16, mat=MATS["gem_venom"], loc=(-0.38, 0.12, 0.52))
        bk.mk_sphere("Drop2", 0.11, mat=MATS["gem_venom"], loc=(-0.62, -0.10, 0.46))
    elif idx == 3:  # Blazing iron cannonball with fiery core
        bk.mk_sphere("Ball", 0.42, mat=MATS["iron"], loc=(0.14, 0, 0.5))
        bk.mk_sphere("HotCore", 0.26, mat=MATS["gem_amber"], loc=(0.24, -0.26, 0.56))
        for k in range(3):
            bk.mk_crystal(f"Flame_{k}", 0.12, 0.48, segs=4, mat=MATS["gem_ruby"],
                          loc=(-0.34, 0, 0.5 + (k - 1) * 0.18), rot=(0, math.radians(-90 + (k - 1) * 18), 0))
    elif idx == 4:  # Golden 6-point muzzle flare
        for k in range(3):
            bk.mk_crystal(f"GoldRay_{k}", 0.16, 1.30, segs=4, mat=MATS["gem_gold_glow"],
                          loc=(0, 0, 0.5), rot=(math.radians(k * 60), math.radians(90), 0))
    elif idx == 5:  # Cyan/ice 6-point arcane flare
        for k in range(3):
            bk.mk_crystal(f"CyanRay_{k}", 0.16, 1.30, segs=4, mat=MATS["gem_ice"],
                          loc=(0, 0, 0.5), rot=(math.radians(k * 60), math.radians(90), 0))


def build_branch_crown(bid):
    """Rows 5 & 6: 12 distinct 3D specialization crowns (guaranteed 12 unique silhouettes)."""
    if bid == "sniper":
        # Long-barrel emerald sniper crossbow with glowing gilded scope lens
        bk.mk_cyl("Stock", 0.14, 0.10, 1.05, segs=8, mat=MATS["emerald_wood"], loc=(-0.05, 0, 0.50), rot=(0, math.radians(64), 0))
        bk.mk_torus("ScopeRing", 0.30, 0.06, mat=MATS["gold"], loc=(0.36, -0.18, 0.72), rot=(math.radians(82), 0, 0))
        bk.mk_sphere("ScopeLens", 0.24, scale=(1, 0.4, 1), mat=MATS["gem_emerald"], loc=(0.36, -0.18, 0.72))
        bk.mk_box("HoodCrest", (0.56, 0.26, 0.36), mat=MATS["emerald_wood"], loc=(-0.22, 0.08, 0.56), bevel=0.02)
    elif bid == "multishot":
        # Triple-fanned golden arrow volley rack with emerald core
        bk.mk_torus("VolleyBow", 0.62, 0.075, mat=MATS["gold"], loc=(0, -0.05, 0.42), rot=(math.radians(80), 0, 0))
        for k in (-1, 0, 1):
            ang = k * 0.42
            bk.mk_cyl(f"Sh_{k}", 0.045, 0.045, 0.84, segs=8, mat=MATS["gold"],
                      loc=(k * 0.26, -0.06, 0.68), rot=(0, ang, 0))
            bk.mk_crystal(f"Tp_{k}", 0.12, 0.34, segs=4, mat=MATS["gem_amber"],
                          loc=(k * 0.44, -0.06, 1.06), rot=(0, ang, 0))
        bk.mk_sphere("CenterGem", 0.20, mat=MATS["gem_emerald"], loc=(0, -0.44, 0.40))
    elif bid == "ice_lance":
        # 8-point crystalline frost rosette medallion
        bk.mk_sphere("IceHub", 0.28, mat=MATS["gem_moon"], loc=(0, 0, 0.58))
        for k in range(8):
            a = k * (math.tau / 8.0)
            bk.mk_crystal(f"Spoke_{k}", 0.12 if k % 2 == 0 else 0.09, 0.62 if k % 2 == 0 else 0.44, segs=4,
                          mat=MATS["gem_ice"] if k % 2 == 0 else MATS["frost_stone"],
                          loc=(math.cos(a) * 0.42, 0, 0.58 + math.sin(a) * 0.42), rot=(0, -a + math.pi * 0.5, 0))
    elif bid == "blizzard_spire":
        # Tall triple-spire frost obelisk with floating ice crown
        bk.mk_crystal("TallSpire", 0.24, 1.24, segs=6, mat=MATS["gem_ice"], loc=(0, 0, 0.72))
        for side in (-1, 1):
            bk.mk_crystal(f"SideSpire_{side}", 0.17, 0.76, segs=6, mat=MATS["frost_stone"],
                          loc=(side * 0.44, -0.04, 0.50), rot=(0, side * 0.38, 0))
        bk.mk_torus("CrownRing", 0.44, 0.05, mat=MATS["gold"], loc=(0, 0, 0.40), rot=(math.radians(78), 0, 0))
    elif bid == "venom_lord":
        # Horned toxic skull chalice with glowing emerald fangs
        bk.mk_sphere("VSkull", 0.40, scale=(1.0, 0.9, 1.1), mat=MATS["ivory"], loc=(0, -0.06, 0.58))
        for side in (-1, 1):
            bk.mk_box(f"Collar_{side}", (0.24, 0.12, 0.62), mat=MATS["venom_slate"],
                      loc=(side * 0.46, 0.06, 0.60), rot=(0, side * 0.28, 0), bevel=0.016)
            bk.mk_sphere(f"VEye_{side}", 0.08, mat=MATS["gem_venom"], loc=(side * 0.14, -0.40, 0.64))
        bk.mk_crystal("VenomCrown", 0.18, 0.42, segs=6, mat=MATS["gem_venom"], loc=(0, 0, 1.02))
    elif bid == "plague_cloud":
        # Billowing 4-lobe radioactive miasma cloud over iron brazier
        bk.mk_cyl("Brazier", 0.46, 0.38, 0.28, segs=8, mat=MATS["iron"], loc=(0, 0, 0.22))
        for cx, cy, cz, cr in [(0, 0, 0.68, 0.36), (-0.36, -0.04, 0.58, 0.26), (0.36, -0.04, 0.58, 0.26), (0, 0.04, 0.94, 0.24)]:
            bk.mk_sphere(f"Cloud_{cx}_{cz}", cr, mat=MATS["gem_venom"], loc=(cx, cy, cz))
        bk.mk_sphere("FrontOrb", 0.13, mat=MATS["gem_gold_glow"], loc=(0, -0.44, 0.28))
    elif bid == "siege_breaker":
        # Triple-barrel heavy rotary siege battery with gilded muzzles
        bk.mk_box("Carriage", (0.82, 0.54, 0.32), mat=MATS["iron"], loc=(0, 0, 0.24), bevel=0.025)
        for bx, bz in [(-0.26, 0.52), (0.26, 0.52), (0.0, 0.80)]:
            bk.mk_cyl(f"Tube_{bx}_{bz}", 0.19, 0.22, 0.72, segs=12, mat=MATS["steel"],
                      loc=(bx, -0.06, bz), rot=(math.radians(38), math.radians(16), 0))
            bk.mk_torus(f"TubeRim_{bx}_{bz}", 0.21, 0.045, mat=MATS["gold"],
                        loc=(bx + 0.08, -0.28, bz + 0.26), rot=(math.radians(38), math.radians(16), 0))
    elif bid == "cluster_bomb":
        # Wide-bore crimson magma mortar with glowing bomb core & brass cheek plates
        bk.mk_cyl("WideMortar", 0.46, 0.54, 0.76, segs=16, mat=MATS["crimson_lacquer"],
                  loc=(0.04, -0.04, 0.56), rot=(math.radians(28), math.radians(18), 0))
        bk.mk_torus("WideGold", 0.52, 0.085, mat=MATS["gold"], loc=(0.14, -0.26, 0.86), rot=(math.radians(28), math.radians(18), 0))
        bk.mk_sphere("ClusterBomb", 0.30, mat=MATS["gem_ruby"], loc=(0.14, -0.26, 0.86))
        bk.mk_sphere("BrassKnob", 0.18, mat=MATS["gold"], loc=(-0.44, -0.26, 0.38))
    elif bid == "chain_storm":
        # Ring of 6 orbiting copper/plasma tesla spheres around central lightning core
        bk.mk_sphere("StormHub", 0.34, mat=MATS["gem_lightning"], loc=(0, 0, 0.60))
        for k in range(6):
            a = k * (math.tau / 6.0)
            bk.mk_sphere(f"Node_{k}", 0.16, mat=MATS["gold"], loc=(math.cos(a) * 0.48, -0.04, 0.60 + math.sin(a) * 0.48))
            bk.mk_sphere(f"NodeGem_{k}", 0.10, mat=MATS["gem_lightning"], loc=(math.cos(a) * 0.48, -0.14, 0.60 + math.sin(a) * 0.48))
    elif bid == "thunder_orb":
        # Giant golden lightning bolt crest framed by jagged dark-violet crown wings
        bk.mk_box("ThShield", (0.64, 0.24, 0.68), mat=MATS["arcane_indigo"], loc=(0, 0.06, 0.56), bevel=0.03)
        for side in (-1, 1):
            bk.mk_crystal(f"ThWing_{side}", 0.18, 0.72, segs=4, mat=MATS["gold"],
                          loc=(side * 0.52, 0.0, 0.64), rot=(0, side * 0.45, 0))
        bk.mk_crystal("MainBolt", 0.22, 0.96, segs=4, mat=MATS["gem_gold_glow"], loc=(0, -0.22, 0.66), rot=(0, 0.18, 0))
    elif bid == "war_drum":
        # Twin gilded war drums backed by a crimson-gold battle standard crest
        for side in (-1, 1):
            bk.mk_cyl(f"Drum_{side}", 0.36, 0.32, 0.30, segs=14, mat=MATS["crimson_lacquer"], loc=(side * 0.36, -0.10, 0.36))
            bk.mk_cyl(f"Skin_{side}", 0.30, 0.30, 0.04, segs=14, mat=MATS["ivory"], loc=(side * 0.36, -0.10, 0.52))
            bk.mk_torus(f"Rim_{side}", 0.33, 0.045, mat=MATS["gold"], loc=(side * 0.36, -0.10, 0.52))
        bk.mk_crystal("WarBanner", 0.26, 0.64, segs=4, mat=MATS["gem_ruby"], loc=(0, 0.16, 0.78))
    elif bid == "gold_totem":
        # Giant ancient gilded fortune coin with square hole & crimson jewel base
        bk.mk_torus("GoldCoin", 0.48, 0.14, major_seg=24, minor_seg=12, mat=MATS["gold"], loc=(0, 0, 0.62), rot=(math.radians(82), 0, 0))
        bk.mk_box("SquareRim", (0.34, 0.18, 0.34), mat=MATS["brass"], loc=(0, 0, 0.62), bevel=0.018)
        bk.mk_box("SquareHole", (0.18, 0.24, 0.18), mat=MATS["obsidian"], loc=(0, 0, 0.62), bevel=0.01)
        for side in (-1, 1):
            bk.mk_box(f"CoinWing_{side}", (0.32, 0.10, 0.22), mat=MATS["gold"],
                      loc=(side * 0.60, 0, 0.52), rot=(0, side * -0.45, 0), bevel=0.015)
        bk.mk_sphere("CoinRuby", 0.14, mat=MATS["gem_ruby"], loc=(0, -0.26, 0.22))


def main():
    bk.reset_scene(samples=24, res_x=288, res_y=288)
    bk.setup_studio_lighting()
    bk.setup_isometric_camera(ortho_scale=2.55, pitch_deg=34.0, yaw_deg=0.0, target=(0.0, 0.0, 0.52))
    init_materials()

    sheet = Image.new("RGBA", (864, 1008), (0, 0, 0, 0))
    cell_cache = {}

    def bake_cell(col, row, builder, anchor_bottom=True, fill_ratio=0.84, outline_px=2):
        bk.clear_meshes_and_rigs()
        builder()
        img = bk.render_cell(TMP_PNG, 144, 144, outline_px=outline_px, pad_px=6,
                             anchor_bottom=anchor_bottom, fill_ratio=fill_ratio)
        sheet.paste(img, (col * 144, row * 144), img)
        cell_cache[(col, row)] = img
        print(f"  baked armory ({col},{row})")

    # Row 0: Base Bastions
    for ci, tid in enumerate(BASE_COLS):
        bake_cell(ci, 0, lambda t=tid: build_bastion(t, mythic=False), anchor_bottom=True, fill_ratio=0.84)
    # Row 1: Base Crowns
    for ci, tid in enumerate(BASE_COLS):
        bake_cell(ci, 1, lambda t=tid: build_base_crown(t), anchor_bottom=False, fill_ratio=0.78)
    # Row 2: Mythic Bastions
    for ci, mid in enumerate(MYTHIC_COLS):
        bake_cell(ci, 2, lambda m=mid: build_bastion(m, mythic=True), anchor_bottom=True, fill_ratio=0.86)
    # Row 3: Mythic Crowns
    for ci, mid in enumerate(MYTHIC_COLS):
        bake_cell(ci, 3, lambda m=mid: build_mythic_crown(m), anchor_bottom=False, fill_ratio=0.82)
    # Row 4: Projectiles & Muzzle Flares
    for ci in range(6):
        bake_cell(ci, 4, lambda i=ci: build_projectile(i), anchor_bottom=False, fill_ratio=0.70, outline_px=2 if ci < 4 else 0)
    # Row 5 & 6: 12 Specialization Crowns
    branch_row5 = ["sniper", "ice_lance", "venom_lord", "siege_breaker", "chain_storm", "war_drum"]
    branch_row6 = ["multishot", "blizzard_spire", "plague_cloud", "cluster_bomb", "thunder_orb", "gold_totem"]
    for ci, bid in enumerate(branch_row5):
        bake_cell(ci, 5, lambda b=bid: build_branch_crown(b), anchor_bottom=False, fill_ratio=0.80)
    for ci, bid in enumerate(branch_row6):
        bake_cell(ci, 6, lambda b=bid: build_branch_crown(b), anchor_bottom=False, fill_ratio=0.80)

    armory_path = os.path.join(OUT_DIR, "armory.png")
    sheet.save(armory_path)
    print(f"Saved {armory_path} ({sheet.size})")

    # Also bake 96x96 composite tower icons + turret_archer/turret_cannon
    def save_composite(filename, base_img, crown_img):
        comp = Image.new("RGBA", (144, 144), (0, 0, 0, 0))
        comp.paste(base_img, (0, 12), base_img)
        comp.paste(crown_img, (0, -22), crown_img)
        icon = comp.resize((96, 96), Image.Resampling.LANCZOS)
        icon.save(os.path.join(OUT_DIR, filename))

    for ci, tid in enumerate(BASE_COLS):
        save_composite(f"tower_{tid}.png", cell_cache[(ci, 0)], cell_cache[(ci, 1)])
    for ci, mid in enumerate(MYTHIC_COLS):
        save_composite(f"tower_{mid}.png", cell_cache[(ci, 2)], cell_cache[(ci, 3)])
    # Aiming turrets (96x96)
    cell_cache[(0, 1)].resize((96, 96), Image.Resampling.LANCZOS).save(os.path.join(OUT_DIR, "turret_archer.png"))
    cell_cache[(3, 1)].resize((96, 96), Image.Resampling.LANCZOS).save(os.path.join(OUT_DIR, "turret_cannon.png"))
    print("Saved 12 composite tower_*.png + turret_archer/turret_cannon (96x96)")


if __name__ == "__main__":
    main()
