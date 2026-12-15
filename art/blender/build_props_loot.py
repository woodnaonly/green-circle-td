"""Build all 9 Map Props & Loot Sprites with Blender 3.4.1 PBR smart materials (EL4CTEO/blender-skills).

Exact target dimensions & visual anchor alignment:
  - assets/maps/props/prop_pad_stone.png   (112x104)  — stone tower plinth
  - assets/maps/props/prop_pad_gold.png    (112x104)  — VIP golden tower plinth
  - assets/maps/props/prop_torch.png       (108x108)  — forged iron brazier torch
  - assets/maps/props/prop_portal.png      (140x140)  — arcane swirl stone portal
  - assets/maps/props/prop_pine.png        (128x128)  — layered 3D storybook pine
  - assets/maps/props/prop_rock.png        (120x112)  — mossy beveled boulder cluster
  - assets/sprites/loot/loot_gold.png      (88x88)    — stacked gold coins + faceted ruby
  - assets/sprites/loot/loot_hammer.png    (88x88)    — oak & steel smithing hammer
  - assets/sprites/loot/loot_rune.png      (88x88)    — glowing cyan carved rune tablet
"""

import math
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
PROPS_DIR = os.path.join(REPO_ROOT, "assets", "maps", "props")
LOOT_DIR = os.path.join(REPO_ROOT, "assets", "sprites", "loot")
sys.path.insert(0, SCRIPT_DIR)

from blender_kit import (
    PBR_METALS,
    clear_meshes_and_rigs,
    make_gem_mat,
    make_smart_pbr,
    mk_box,
    mk_crystal,
    mk_cyl,
    mk_icosphere,
    mk_sphere,
    mk_torus,
    render_cell,
    reset_scene,
    setup_isometric_camera,
    setup_studio_lighting,
)


def _mats():
    return {
        "stone": make_smart_pbr("P_Stone", (0.42, 0.41, 0.39), metallic=0.0, roughness=0.72, bump_strength=0.14),
        "stone_dark": make_smart_pbr("P_StoneDark", (0.24, 0.25, 0.28), metallic=0.0, roughness=0.76, bump_strength=0.14),
        "limestone": make_smart_pbr("P_Lime", (0.62, 0.58, 0.50), metallic=0.0, roughness=0.66, bump_strength=0.12),
        "moss": make_smart_pbr("P_Moss", (0.18, 0.42, 0.14), metallic=0.0, roughness=0.78, bump_strength=0.12),
        "pine_dark": make_smart_pbr("P_PineDark", (0.09, 0.30, 0.14), metallic=0.0, roughness=0.68, sheen=0.35, bump_strength=0.10),
        "pine_mid": make_smart_pbr("P_PineMid", (0.14, 0.42, 0.18), metallic=0.0, roughness=0.64, sheen=0.35, bump_strength=0.09),
        "pine_hi": make_smart_pbr("P_PineHi", (0.22, 0.54, 0.22), metallic=0.0, roughness=0.60, sheen=0.40, bump_strength=0.08),
        "oak": make_smart_pbr("P_Oak", (0.30, 0.17, 0.08), metallic=0.0, roughness=0.58, bump_strength=0.11),
        "gold": make_smart_pbr("P_Gold", PBR_METALS["gold"], metallic=1.0, roughness=0.22, bump_strength=0.05),
        "brass": make_smart_pbr("P_Brass", PBR_METALS["brass"], metallic=1.0, roughness=0.28, bump_strength=0.06),
        "steel": make_smart_pbr("P_Steel", PBR_METALS["steel"], metallic=1.0, roughness=0.24, bump_strength=0.05),
        "dark_iron": make_smart_pbr("P_Iron", PBR_METALS["dark_iron"], metallic=1.0, roughness=0.42, bump_strength=0.09),
        "ruby": make_gem_mat("P_Ruby", (0.96, 0.14, 0.20), emission_strength=2.2),
        "cyan": make_gem_mat("P_Cyan", (0.26, 0.88, 1.0), emission_strength=3.4),
        "violet": make_gem_mat("P_Violet", (0.64, 0.28, 1.0), emission_strength=3.2),
        "ember": make_gem_mat("P_Ember", (1.0, 0.48, 0.10), emission_strength=3.0),
    }


def build_pad(M, gold=False):
    rim_mat = M["gold"] if gold else M["limestone"]
    body_mat = M["brass"] if gold else M["stone"]
    core_mat = M["limestone"] if gold else M["stone_dark"]
    # Stepped octagonal plinth matching 3D tower bases
    mk_cyl("Pad_Foot", 1.05, 0.98, 0.20, 8, M["stone_dark"], (0, 0, 0.10), rot=(0, 0, math.pi / 8.0), bevel=0.025)
    mk_cyl("Pad_Body", 0.94, 0.88, 0.24, 8, body_mat, (0, 0, 0.30), rot=(0, 0, math.pi / 8.0), bevel=0.025)
    mk_cyl("Pad_Top", 0.78, 0.78, 0.08, 16, core_mat, (0, 0, 0.44), bevel=0.015)
    mk_torus("Pad_Rim", 0.84, 0.065, 24, 10, rim_mat, (0, 0, 0.44))
    # 4 cardinal corner rivets/gems
    for i in range(4):
        a = i * (math.pi / 2.0) + math.pi / 4.0
        gmat = M["ruby"] if gold else M["moss"]
        mk_sphere(f"Pad_Stud_{i}", 0.09, mat=gmat, loc=(math.cos(a) * 0.86, math.sin(a) * 0.86, 0.44))


def build_torch(M):
    # Forged iron brazier tripod aligned so bowl sits cleanly at upper center for flame_c
    mk_cyl("T_Base", 0.36, 0.28, 0.14, 8, M["stone_dark"], (0, 0, 0.07))
    mk_cyl("T_Shaft", 0.10, 0.085, 0.88, 10, M["oak"], (0, 0, 0.54))
    mk_torus("T_Band", 0.11, 0.03, 14, 8, M["dark_iron"], (0, 0, 0.46))
    mk_cyl("T_Bowl", 0.14, 0.36, 0.30, 12, M["dark_iron"], (0, 0, 1.06))
    mk_torus("T_Rim", 0.36, 0.045, 18, 8, M["brass"], (0, 0, 1.20))
    # Glowing coal bed inside bowl
    mk_icosphere("T_Coals", 0.24, subdiv=2, scale=(1.0, 1.0, 0.55), mat=M["ember"], loc=(0, 0, 1.18))


def build_portal(M):
    mk_cyl("Po_Step", 1.08, 0.96, 0.18, 12, M["stone_dark"], (0, 0, 0.09))
    # Carved stone archway torus + glowing arcane vortex core
    mk_torus("Po_Arch", 0.78, 0.16, 28, 12, M["stone"], (0, 0, 0.96), rot=(math.pi / 2, 0, 0))
    mk_torus("Po_Trim", 0.64, 0.055, 24, 10, M["gold"], (0, -0.02, 0.96), rot=(math.pi / 2, 0, 0))
    mk_cyl("Po_Vortex", 0.62, 0.62, 0.06, 24, M["violet"], (0, 0, 0.96), rot=(math.pi / 2, 0, 0), bevel=0.0, hard_surface=False)
    mk_torus("Po_Swirl", 0.38, 0.05, 20, 8, M["cyan"], (0, -0.05, 0.96), rot=(math.pi / 2, 0, 0))
    mk_crystal("Po_Keystone", 0.16, 0.36, 6, M["cyan"], (0, -0.10, 1.78))


def build_pine(M):
    mk_cyl("Pi_Trunk", 0.22, 0.16, 0.52, 10, M["oak"], (0, 0, 0.26))
    # 3 lush beveled bough tiers
    mk_cyl("Pi_Tier1", 0.92, 0.18, 0.78, 10, M["pine_dark"], (0, 0, 0.78), bevel=0.04)
    mk_cyl("Pi_Tier2", 0.72, 0.14, 0.72, 10, M["pine_mid"], (0, 0, 1.24), rot=(0, 0, 0.32), bevel=0.04)
    mk_cyl("Pi_Tier3", 0.48, 0.04, 0.66, 10, M["pine_hi"], (0, 0, 1.68), rot=(0, 0, 0.64), bevel=0.03)


def build_rock(M):
    mk_icosphere("Rk_Main", 0.68, subdiv=2, scale=(1.22, 0.98, 0.82), mat=M["stone"], loc=(-0.10, 0.02, 0.46))
    mk_icosphere("Rk_Side", 0.44, subdiv=2, scale=(1.10, 0.95, 0.76), mat=M["stone_dark"], loc=(0.56, -0.14, 0.30))
    mk_icosphere("Rk_Small", 0.28, subdiv=1, scale=(1.15, 1.0, 0.72), mat=M["limestone"], loc=(-0.56, -0.26, 0.20))
    mk_icosphere("Rk_Moss", 0.38, subdiv=2, scale=(1.25, 0.92, 0.36), mat=M["moss"], loc=(-0.06, -0.08, 0.86))


def build_loot_gold(M):
    # Stacked gold coins + faceted ruby centerpiece
    for cx, cy, h in [(-0.34, 0.08, 0.42), (0.34, 0.06, 0.34), (0.0, -0.24, 0.24)]:
        mk_cyl(f"Lg_Stack_{cx}", 0.28, 0.28, h, 18, M["gold"], (cx, cy, h * 0.5), bevel=0.02)
    mk_crystal("Lg_Ruby", 0.32, 0.68, 6, M["ruby"], (0.0, 0.14, 0.56), rot=(0.15, -0.12, 0.2))


def build_loot_hammer(M):
    # Diagonal oak & steel smithing hammer
    mk_cyl("Lh_Handle", 0.085, 0.075, 1.35, 10, M["oak"], (-0.16, 0, 0.62), rot=(0, -0.68, 0))
    mk_torus("Lh_Pommel", 0.10, 0.035, 14, 8, M["gold"], (-0.56, 0, 0.14), rot=(0, -0.68, 0))
    mk_box("Lh_Head", (0.76, 0.38, 0.40), M["steel"], (0.28, 0, 1.14), rot=(0, -0.68, 0), bevel=0.045)
    mk_box("Lh_Band", (0.18, 0.42, 0.44), M["gold"], (0.28, 0, 1.14), rot=(0, -0.68, 0), bevel=0.02)


def build_loot_rune(M):
    # Carved dark stone rune tablet with glowing cyan crystal & gold bezel
    mk_box("Lr_Slab", (0.86, 0.26, 1.12), M["stone_dark"], (0, 0, 0.66), rot=(-0.18, 0, 0), bevel=0.05)
    mk_torus("Lr_Ring", 0.34, 0.055, 20, 8, M["gold"], (0, -0.14, 0.68), rot=(math.pi / 2 - 0.18, 0, 0))
    mk_crystal("Lr_Core", 0.20, 0.58, 6, M["cyan"], (0, -0.18, 0.70), rot=(-0.18, 0, 0))


def main():
    os.makedirs(PROPS_DIR, exist_ok=True)
    os.makedirs(LOOT_DIR, exist_ok=True)
    tmp_path = "/tmp/gc_blender_prop.png"

    sc = reset_scene(samples=22, res_x=256, res_y=256)
    setup_studio_lighting()
    setup_isometric_camera(ortho_scale=2.7, pitch_deg=35.0, yaw_deg=0.0, target=(0.0, 0.0, 0.65))
    M = _mats()

    jobs = [
        (PROPS_DIR, "prop_pad_stone.png", 112, 104, False, 0.90, lambda: build_pad(M, False)),
        (PROPS_DIR, "prop_pad_gold.png", 112, 104, False, 0.90, lambda: build_pad(M, True)),
        (PROPS_DIR, "prop_torch.png", 108, 108, True, 0.86, lambda: build_torch(M)),
        (PROPS_DIR, "prop_portal.png", 140, 140, True, 0.88, lambda: build_portal(M)),
        (PROPS_DIR, "prop_pine.png", 128, 128, True, 0.88, lambda: build_pine(M)),
        (PROPS_DIR, "prop_rock.png", 120, 112, True, 0.88, lambda: build_rock(M)),
        (LOOT_DIR, "loot_gold.png", 88, 88, False, 0.86, lambda: build_loot_gold(M)),
        (LOOT_DIR, "loot_hammer.png", 88, 88, False, 0.86, lambda: build_loot_hammer(M)),
        (LOOT_DIR, "loot_rune.png", 88, 88, False, 0.86, lambda: build_loot_rune(M)),
    ]

    for folder, fname, w, h, anc_bot, fill_r, fn in jobs:
        clear_meshes_and_rigs()
        fn()
        sc.render.resolution_x = w * 2
        sc.render.resolution_y = h * 2
        img = render_cell(tmp_path, w, h, outline_px=2, pad_px=4, anchor_bottom=anc_bot, fill_ratio=fill_r)
        out = os.path.join(folder, fname)
        img.save(out, "PNG")
        print(f"Saved {fname} {img.size} bbox={img.getbbox()}")

    if os.path.exists(tmp_path):
        os.remove(tmp_path)


if __name__ == "__main__":
    main()
