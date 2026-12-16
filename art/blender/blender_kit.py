"""Emerald Loop TD — Blender 5.3.1 + EL4CTEO/blender-skills Stylized 3D Storybook Toolkit.

Upgrades over legacy 3.4.1 primitive kit:
- Uses Blender 5.3.1 + NVIDIA OptiX GPU Cycles + OpenImageDenoise (zero noise)
- Directly integrates EL4CTEO/blender-skills:
    * toon_setup (3-band NPR Toon shader, Standard color management, Grease Pencil Line Art)
    * bind_mesh (Bone Heat + voxel-proxy smooth skinning + weight cleanup/normalization)
    * rig_check (automated rig & weight QA)
- Organic sculpting-grade procedural mesh builders (lathe, tapered splines, capsules,
  faceted blades, curved capes/banners, articulated wings, expressive Q-chibi faces)
- Saves clean, animated, editable Blender 5.3 .blend files with proper slotted actions
- Pure numpy supersampled downsampling + crisp warm-espresso storybook outer contour
"""

import math
import os
import sys
import tempfile

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector
from bpy_extras import anim_utils

# Hook EL4CTEO/blender-skills global installation
SKILLS_ROOT = os.environ.get(
    "BLENDER_SKILLS_ROOT",
    r"C:\Users\Admin\.agents\skills\blender-skills\skills",
)
for _sub in (
    "blender-stylized-npr",
    "blender-character-rigging",
    "blender-asset-qa",
    "blender-core",
):
    _p = os.path.join(SKILLS_ROOT, _sub, "scripts")
    if os.path.isdir(_p) and _p not in sys.path:
        sys.path.insert(0, _p)

import toon_setup  # noqa: E402
import bind_mesh  # noqa: E402
import rig_check  # noqa: E402


# ---------------------------------------------------------------------------
# Color helpers (sRGB <-> Linear)
# ---------------------------------------------------------------------------

def srgb_to_lin(c):
    def _f(v):
        v = max(0.0, min(1.0, float(v)))
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (_f(c[0]), _f(c[1]), _f(c[2]))


def hex_srgb(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


# ---------------------------------------------------------------------------
# Scene, GPU Cycles + Denoise, Camera & Stylized Lighting
# ---------------------------------------------------------------------------

def reset_scene(samples=36, res_x=384, res_y=384):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"

    # Enable RTX OptiX / CUDA GPU if available
    gpu_ok = False
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for backend in ("OPTIX", "CUDA"):
            try:
                prefs.compute_device_type = backend
                prefs.get_devices()
                devs = [d for d in prefs.devices if d.type == backend]
                if devs:
                    for d in prefs.devices:
                        d.use = (d.type == backend)
                    sc.cycles.device = "GPU"
                    gpu_ok = True
                    break
            except Exception:
                continue
    except Exception:
        pass
    if not gpu_ok:
        sc.cycles.device = "CPU"

    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.02
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 2
    sc.cycles.transparent_max_bounces = 6

    sc.render.resolution_x = res_x
    sc.render.resolution_y = res_y
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.media_type = "IMAGE"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "8"
    sc.render.fps = 24

    # Standard view transform keeps storybook colors vivid & saturated
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.view_settings.exposure = 0.0

    world = bpy.data.worlds.new("StorybookWorld")
    sc.world = world
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.28, 0.30, 0.38, 1.0)
        bg.inputs[1].default_value = 0.45

    return sc


def setup_storybook_lights():
    """Key sun for EL4CTEO toon_setup + fill/rim helpers for specular/gloss."""
    sc = bpy.context.scene
    col = sc.collection

    # Primary key sun (shines from upper front-left-ish to give crisp 3D volume)
    sun_d = bpy.data.lights.new("StorybookKey", type="SUN")
    sun_d.energy = 3.2
    sun_d.color = (1.0, 0.97, 0.90)
    sun_o = bpy.data.objects.new("StorybookKey", sun_d)
    # Direction from upper-left-front toward character
    sun_o.rotation_euler = Euler((math.radians(42.0), math.radians(-18.0), math.radians(-32.0)), "XYZ")
    col.objects.link(sun_o)

    # Warm rim area light (helps emissive/metallic highlights when inspecting in Cycles)
    rim_d = bpy.data.lights.new("StorybookRim", type="AREA")
    rim_d.energy = 120.0
    rim_d.size = 3.0
    rim_d.color = (1.0, 0.95, 0.85)
    rim_o = bpy.data.objects.new("StorybookRim", rim_d)
    rim_o.location = Vector((-2.5, 4.0, 3.8))
    rim_o.rotation_euler = (Vector((0, 0, 1.0)) - rim_o.location).to_track_quat("-Z", "Y").to_euler()
    col.objects.link(rim_o)
    return sun_o


def setup_game_camera(ortho_scale=2.7, pitch_deg=18.0, yaw_deg=-22.0, target=(0.0, 0.0, 0.95)):
    """3/4 right-facing storybook isometric camera matching 14th-Dec sprite orientation.

    Character faces -Y (front) slightly turned toward +X (right in camera view),
    so yaw_deg < 0 places the camera slightly to the character's right-front,
    making the character look dynamically toward screen-right!
    """
    sc = bpy.context.scene
    cd = bpy.data.cameras.new("GameCam")
    cd.type = "ORTHO"
    cd.ortho_scale = ortho_scale
    cd.clip_start = 0.1
    cd.clip_end = 100.0
    co = bpy.data.objects.new("GameCam", cd)
    sc.collection.objects.link(co)

    dist = 10.0
    pitch = math.radians(pitch_deg)
    yaw = math.radians(yaw_deg)
    cx = math.sin(yaw) * math.cos(pitch) * dist
    cy = -math.cos(yaw) * math.cos(pitch) * dist
    cz = math.sin(pitch) * dist
    co.location = Vector(target) + Vector((cx, cy, cz))
    co.rotation_euler = (Vector(target) - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    return co


# ---------------------------------------------------------------------------
# Hand-Painted Storybook Materials (compatible with EL4CTEO toon_setup!)
# ---------------------------------------------------------------------------

def make_painted_mat(
    name,
    base_srgb,
    dark_srgb=None,
    highlight_srgb=None,
    ao_strength=0.38,
    grad_strength=0.18,
    noise_var=0.05,
    metallic=0.0,
    roughness=0.45,
):
    """Create a rich hand-painted base Principled material.

    Its Base Color socket carries baked-in AO cavity darkening + gentle top-to-bottom
    warmth gradient + subtle painterly variation, which EL4CTEO toon_setup automatically
    feeds into its 3-band NPR Toon shader!
    """
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    base_l = srgb_to_lin(base_srgb)
    if dark_srgb is None:
        dark_l = (max(0.01, base_l[0] * 0.45), max(0.01, base_l[1] * 0.40), max(0.015, base_l[2] * 0.56))
    else:
        dark_l = srgb_to_lin(dark_srgb)
    if highlight_srgb is None:
        hi_l = (min(1.0, base_l[0] * 1.28 + 0.04), min(1.0, base_l[1] * 1.24 + 0.04), min(1.0, base_l[2] * 1.15 + 0.02))
    else:
        hi_l = srgb_to_lin(highlight_srgb)

    # Subtle vertical warmth gradient using Generated Z
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])

    mix_grad = nt.nodes.new("ShaderNodeMix")
    mix_grad.data_type = "RGBA"
    mix_grad.inputs["Factor"].default_value = grad_strength
    nt.links.new(sep.outputs["Z"], mix_grad.inputs["Factor"])
    # Remap Z gently so base stays rich
    mr_z = nt.nodes.new("ShaderNodeMapRange")
    mr_z.clamp = True
    mr_z.inputs[1].default_value = 0.0
    mr_z.inputs[2].default_value = 1.0
    mr_z.inputs[3].default_value = 0.0
    mr_z.inputs[4].default_value = grad_strength
    nt.links.new(sep.outputs["Z"], mr_z.inputs[0])
    nt.links.new(mr_z.outputs[0], mix_grad.inputs["Factor"])
    mix_grad.inputs[6].default_value = (*base_l, 1.0)
    mix_grad.inputs[7].default_value = (*hi_l, 1.0)

    # Subtle painterly noise breakup
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 7.5
    noise.inputs["Detail"].default_value = 3.0
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    mr_n = nt.nodes.new("ShaderNodeMapRange")
    mr_n.clamp = True
    mr_n.inputs[1].default_value = 0.25
    mr_n.inputs[2].default_value = 0.75
    mr_n.inputs[3].default_value = 0.0
    mr_n.inputs[4].default_value = noise_var
    nt.links.new(noise.outputs["Fac"], mr_n.inputs[0])

    mix_n = nt.nodes.new("ShaderNodeMix")
    mix_n.data_type = "RGBA"
    nt.links.new(mr_n.outputs[0], mix_n.inputs["Factor"])
    nt.links.new(mix_grad.outputs[2], mix_n.inputs[6])
    mix_n.inputs[7].default_value = (*hi_l, 1.0)

    # AO cavity darkening for crisp 3D hand-painted crevices
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.28
    ao.only_local = False

    mr_ao = nt.nodes.new("ShaderNodeMapRange")
    mr_ao.clamp = True
    mr_ao.inputs[1].default_value = 0.15
    mr_ao.inputs[2].default_value = 0.95
    mr_ao.inputs[3].default_value = 1.0 - ao_strength
    mr_ao.inputs[4].default_value = 1.0
    nt.links.new(ao.outputs["AO"], mr_ao.inputs[0])

    mix_ao = nt.nodes.new("ShaderNodeMix")
    mix_ao.data_type = "RGBA"
    nt.links.new(mr_ao.outputs[0], mix_ao.inputs["Factor"])
    mix_ao.inputs[6].default_value = (*dark_l, 1.0)
    nt.links.new(mix_n.outputs[2], mix_ao.inputs[7])

    nt.links.new(mix_ao.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def make_emissive_mat(name, color_srgb, strength=1.15):
    """Vivid unlit emissive material (eyes, pupils, highlights, glowing runes, magic orbs).

    Marked with `_storybook_unlit = True` so toon_setup leaves its bright colors untouched.
    """
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat["_storybook_unlit"] = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*srgb_to_lin(color_srgb), 1.0)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def make_gem_glow_mat(name, core_srgb, edge_srgb, strength=1.15):
    """Stylized faceted crystal/magic gem with bright core and rich saturated edge."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat["_storybook_unlit"] = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.42
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(lw.outputs["Facing"], mix.inputs["Factor"])
    mix.inputs[6].default_value = (*srgb_to_lin(core_srgb), 1.0)
    mix.inputs[7].default_value = (*srgb_to_lin(edge_srgb), 1.0)
    nt.links.new(mix.outputs[2], em.inputs["Color"])
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return mat


def apply_storybook_npr(
    mesh_objects,
    key_light_name="StorybookKey",
    bands=3,
    shadow_tint=(0.64, 0.56, 0.78),
    softness=0.10,
    rim=0.22,
    spec=0.0,
    line_radius=0.008,
    line_color=(0.11, 0.055, 0.035),
):
    """Apply EL4CTEO/blender-skills toon_setup + Grease Pencil Line Art internal ink lines."""
    toon_targets = []
    for ob in mesh_objects:
        if ob.type != "MESH":
            continue
        # Skip objects whose only materials are unlit emissives (eyes, glow runes, slash VFX)
        mats = [s.material for s in ob.material_slots if s.material]
        if mats and all(m.get("_storybook_unlit", False) for m in mats):
            continue
        toon_targets.append(ob.name)

    res = toon_setup.run(
        objects=toon_targets,
        bands=bands,
        shadow_tint=shadow_tint,
        threshold=0.02,
        softness=softness,
        rim=rim,
        spec=spec,
        lighting="key",
        light=key_light_name,
        outline=0.0,
        line_art=True,
        line_radius=line_radius,
        outline_color=line_color,
    )

    # Tune Line Art crease threshold & color for crisp interior comic linework without clutter
    la_ob = bpy.data.objects.get("NPR_LineArt")
    if la_ob is not None:
        md = la_ob.modifiers.get("LineArt")
        if md is not None:
            md.use_contour = True
            md.use_crease = True
            md.crease_threshold = math.radians(118.0)
            md.use_intersection = True
            md.use_material = True
            md.use_edge_mark = False
            md.use_loose = False
            md.chaining_image_threshold = 0.004
        # Ensure Grease Pencil stroke material uses warm storybook dark-espresso ink
        for gm in la_ob.data.materials:
            if gm and gm.is_grease_pencil:
                gm.grease_pencil.color = (*srgb_to_lin(line_color), 1.0)
    return res


# ---------------------------------------------------------------------------
# Organic & Hard-Surface Sculpting-Grade Mesh Builders
# ---------------------------------------------------------------------------

def _finalize_mesh(name, bm, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1),
                   subsurf=0, smooth=True, crease_angle_deg=None, bevel=0.0, collection=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(me)
    bm.free()

    ob = bpy.data.objects.new(name, me)
    (collection or bpy.context.scene.collection).objects.link(ob)
    ob.location = Vector(loc)
    ob.rotation_euler = Euler(rot, "XYZ")
    ob.scale = Vector(scale)
    if mat is not None:
        ob.data.materials.append(mat)

    if bevel > 0.0:
        bv = ob.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bv.limit_method = "ANGLE"
        bv.angle_limit = math.radians(32.0)

    if subsurf > 0:
        ss = ob.modifiers.new("Subsurf", "SUBSURF")
        ss.levels = subsurf
        ss.render_levels = subsurf

    # Apply transforms & modifiers cleanly into real high-quality geometry before skinning
    bpy.context.view_layer.update()
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob], selected_editable_objects=[ob]):
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        for m in list(ob.modifiers):
            try:
                bpy.ops.object.modifier_apply(modifier=m.name)
            except Exception:
                pass
        if smooth:
            if crease_angle_deg is not None:
                bpy.ops.object.shade_smooth_by_angle(angle=math.radians(crease_angle_deg))
            else:
                bpy.ops.object.shade_smooth()
        else:
            bpy.ops.object.shade_flat()
    return ob


def mk_capsule(name, radius=0.2, height=0.5, segs=20, rings=8, mat=None,
               loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), subsurf=0):
    """Smooth organic capsule along Z centered at origin (total height = height + 2*radius)."""
    bm = bmesh.new()
    half = max(0.0, height * 0.5)
    profile = []
    # Bottom hemisphere
    for i in range(rings + 1):
        a = -math.pi * 0.5 + (math.pi * 0.5) * (i / rings)
        profile.append((math.cos(a) * radius, math.sin(a) * radius - half))
    # Middle cylinder subdivisions for clean bone deformation!
    if half > 1e-4:
        for k in range(1, 5):
            t = k / 5.0
            profile.append((radius, -half + t * height))
    # Top hemisphere
    for i in range(rings + 1):
        a = (math.pi * 0.5) * (i / rings)
        profile.append((math.cos(a) * radius, math.sin(a) * radius + half))
    return mk_lathe(name, profile, segs=segs, mat=mat, loc=loc, rot=rot, scale=scale, subsurf=subsurf)


def mk_lathe(name, profile_rz, segs=20, mat=None, loc=(0, 0, 0), rot=(0, 0, 0),
             scale=(1, 1, 1), subsurf=0, smooth=True, crease_angle_deg=None,
             oval_xy=(1.0, 1.0), arc_rad=math.tau):
    """Revolution mesh from [(r, z), ...]. Supports oval cross-section & partial arcs."""
    bm = bmesh.new()
    ox, oy = oval_xy
    full = abs(arc_rad - math.tau) < 1e-4
    ring_verts = []
    pts = list(profile_rz)
    bot_cap = pts[0][0] < 1e-4
    top_cap = pts[-1][0] < 1e-4
    inner_pts = pts[1 if bot_cap else 0 : (-1 if top_cap else len(pts))]

    n_cols = segs if full else segs + 1
    for r, z in inner_pts:
        row = []
        for s in range(n_cols):
            ang = (arc_rad * s) / segs
            v = bm.verts.new((math.cos(ang) * r * ox, math.sin(ang) * r * oy, z))
            row.append(v)
        ring_verts.append(row)

    for ri in range(len(ring_verts) - 1):
        r0, r1 = ring_verts[ri], ring_verts[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs if full else s + 1
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    if full and ring_verts:
        if bot_cap:
            vp = bm.verts.new((0.0, 0.0, pts[0][1]))
            r0 = ring_verts[0]
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((vp, r0[sn], r0[s]))
        else:
            bm.faces.new(list(reversed(ring_verts[0])))
        if top_cap:
            vp = bm.verts.new((0.0, 0.0, pts[-1][1]))
            rt = ring_verts[-1]
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((rt[s], rt[sn], vp))
        else:
            bm.faces.new(ring_verts[-1])

    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, scale=scale,
                          subsurf=subsurf, smooth=smooth, crease_angle_deg=crease_angle_deg)


def mk_tube(name, points_r, segs=12, mat=None, loc=(0, 0, 0), rot=(0, 0, 0),
            scale=(1, 1, 1), subsurf=0, smooth=True, cap_ends=True, flatten_y=1.0):
    """Organic variable-radius tube along 3D polyline: points_r = [(x, y, z, r), ...]."""
    bm = bmesh.new()
    pts = [Vector((p[0], p[1], p[2])) for p in points_r]
    rads = [float(p[3]) for p in points_r]
    n = len(pts)
    rings = []

    prev_n = None
    for i in range(n):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        if tang.length < 1e-6:
            tang = Vector((0, 0, 1))

        if prev_n is None:
            ref = Vector((0, 0, 1)) if abs(tang.z) < 0.92 else Vector((1, 0, 0))
            nrm = tang.cross(ref).normalized()
        else:
            # Parallel transport frame to prevent twisting
            nrm = (prev_n - tang * prev_n.dot(tang))
            if nrm.length < 1e-5:
                ref = Vector((0, 0, 1)) if abs(tang.z) < 0.92 else Vector((1, 0, 0))
                nrm = tang.cross(ref)
            nrm.normalize()
        bnrm = tang.cross(nrm).normalized()
        prev_n = nrm

        r = max(1e-4, rads[i])
        row = []
        for s in range(segs):
            a = math.tau * s / segs
            offset = nrm * (math.cos(a) * r) + bnrm * (math.sin(a) * r * flatten_y)
            row.append(bm.verts.new(pts[i] + offset))
        rings.append(row)

    for i in range(n - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    if cap_ends:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, scale=scale, subsurf=subsurf, smooth=smooth)


def mk_sphere(name, radius=0.25, segs=24, rings=16, mat=None,
              loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), subsurf=0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, scale=scale, subsurf=subsurf, smooth=True)


def mk_rounded_box(name, size=(0.4, 0.4, 0.4), mat=None, loc=(0, 0, 0), rot=(0, 0, 0),
                   bevel=0.05, subsurf=0, crease_angle_deg=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, bevel=bevel, subsurf=subsurf,
                          smooth=True, crease_angle_deg=crease_angle_deg)


def mk_torus(name, major_r=0.3, minor_r=0.05, major_s=24, minor_s=12, mat=None,
             loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    bm = bmesh.new()
    rings = []
    for i in range(major_s):
        a = math.tau * i / major_s
        ca, sa = math.cos(a), math.sin(a)
        row = []
        for j in range(minor_s):
            b = math.tau * j / minor_s
            r = major_r + math.cos(b) * minor_r
            row.append(bm.verts.new((ca * r, sa * r, math.sin(b) * minor_r)))
        rings.append(row)
    for i in range(major_s):
        ni = (i + 1) % major_s
        for j in range(minor_s):
            nj = (j + 1) % minor_s
            bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, scale=scale, smooth=True)


def mk_crystal(name, radius=0.12, height=0.28, segs=6, mat=None,
               loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    """Sharp faceted fantasy diamond / crystal gem."""
    bm = bmesh.new()
    top = bm.verts.new((0, 0, height * 0.55))
    bot = bm.verts.new((0, 0, -height * 0.45))
    mid = []
    for i in range(segs):
        a = math.tau * i / segs
        mid.append(bm.verts.new((math.cos(a) * radius, math.sin(a) * radius, height * 0.05)))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((mid[i], mid[ni], top))
        bm.faces.new((mid[ni], mid[i], bot))
    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, scale=scale, smooth=False)


def mk_blade(name, length=1.1, base_w=0.14, mid_w=0.18, thick=0.045, curve_x=0.10,
             mat=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Curved double-beveled hero sword / katana blade with crisp central ridge & sharp tip."""
    bm = bmesh.new()
    steps = 8
    rings = []
    for i in range(steps):
        t = i / float(steps)
        z = t * length
        w = base_w * (1.0 - t) + mid_w * t
        if t > 0.72:
            w *= max(0.28, 1.0 - (t - 0.72) * 2.2)
        cx = curve_x * (t ** 2)
        th = thick * (1.0 - 0.35 * t)
        # Diamond cross-section: sharp front edge, crisp spine, flat-beveled back
        v_front = bm.verts.new((cx + w * 0.55, 0.0, z))
        v_right = bm.verts.new((cx, th * 0.5, z))
        v_back = bm.verts.new((cx - w * 0.45, 0.0, z))
        v_left = bm.verts.new((cx, -th * 0.5, z))
        rings.append((v_front, v_right, v_back, v_left))
    for i in range(steps - 1):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(4):
            kn = (k + 1) % 4
            bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
    tip = bm.verts.new((curve_x * 1.15 + base_w * 0.15, 0.0, length * 1.08))
    rt = rings[-1]
    for k in range(4):
        kn = (k + 1) % 4
        bm.faces.new((rt[k], rt[kn], tip))
    bm.faces.new(list(reversed(rings[0])))
    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, smooth=True, crease_angle_deg=38.0)


def mk_cape(name, top_w=0.45, bot_w=0.95, height=0.95, depth_curve=0.35, thickness=0.035,
            sway_x=0.0, mat=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Flowing wavy stylized cape / war banner with solid thickness & scalloped edge."""
    bm = bmesh.new()
    nx, nz = 8, 8
    grid_f = []
    grid_b = []
    for iz in range(nz + 1):
        tz = iz / float(nz)  # 0=top, 1=bottom
        w = top_w * (1.0 - tz) + bot_w * tz
        z = -tz * height
        y_base = depth_curve * (tz ** 1.35)
        row_f = []
        row_b = []
        for ix in range(nx + 1):
            tx = (ix / float(nx)) * 2.0 - 1.0  # -1..1
            x = tx * w * 0.5 + sway_x * (tz ** 1.5)
            wave = math.sin(tx * math.pi * 2.0) * 0.045 * tz
            scallop = -abs(math.sin(tx * math.pi * 1.5)) * 0.07 * (tz ** 2)
            # Slight wrap-around at shoulders
            wrap_y = -0.08 * (1.0 - tx * tx) * (1.0 - tz * 0.4)
            y = y_base + wave + wrap_y
            row_f.append(bm.verts.new((x, y, z + scallop)))
            row_b.append(bm.verts.new((x, y + thickness, z + scallop)))
        grid_f.append(row_f)
        grid_b.append(row_b)

    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((grid_f[iz][ix], grid_f[iz][ix + 1], grid_f[iz + 1][ix + 1], grid_f[iz + 1][ix]))
            bm.faces.new((grid_b[iz][ix + 1], grid_b[iz][ix], grid_b[iz + 1][ix], grid_b[iz + 1][ix + 1]))
    # Stitch edges
    for ix in range(nx):
        bm.faces.new((grid_f[0][ix + 1], grid_f[0][ix], grid_b[0][ix], grid_b[0][ix + 1]))
        bm.faces.new((grid_f[nz][ix], grid_f[nz][ix + 1], grid_b[nz][ix + 1], grid_b[nz][ix]))
    for iz in range(nz):
        bm.faces.new((grid_f[iz][0], grid_f[iz + 1][0], grid_b[iz + 1][0], grid_b[iz][0]))
        bm.faces.new((grid_f[iz + 1][nx], grid_f[iz][nx], grid_b[iz][nx], grid_b[iz + 1][nx]))

    return _finalize_mesh(name, bm, mat, loc=loc, rot=rot, subsurf=1, smooth=True)


def mk_wing_mesh(name, side=1, span=1.25, chord=0.68, mat_bone=None, mat_mem=None,
                 loc=(0, 0, 0)):
    """Articulated dragon/gargoyle wing with curved leading spar, finger ribs & translucent-look membrane."""
    objs = []
    s = float(side)
    # Main curved leading wing spar
    spar_pts = [
        (0.0, 0.0, 0.0, 0.07),
        (s * span * 0.35, 0.08, 0.36, 0.06),
        (s * span * 0.72, 0.14, 0.52, 0.048),
        (s * span * 1.0, 0.06, 0.30, 0.022),
    ]
    objs.append(mk_tube(f"{name}_Spar", spar_pts, segs=10, mat=mat_bone, loc=loc))
    # Wing claw spike at wrist joint
    claw_pts = [
        (s * span * 0.68, 0.12, 0.50, 0.045),
        (s * span * 0.74, 0.02, 0.72, 0.012),
    ]
    objs.append(mk_tube(f"{name}_Claw", claw_pts, segs=8, mat=mat_bone, loc=loc))

    # Finger ribs radiating from wrist
    wrist = Vector((s * span * 0.68, 0.13, 0.50))
    tips = [
        Vector((s * span * 1.02, 0.06, 0.22)),
        Vector((s * span * 0.90, 0.10, -0.18)),
        Vector((s * span * 0.56, 0.12, -0.34)),
        Vector((s * span * 0.22, 0.06, -0.30)),
    ]
    for idx, tp in enumerate(tips):
        mid = wrist.lerp(tp, 0.5) + Vector((0, 0.04, 0.04))
        objs.append(mk_tube(
            f"{name}_Rib{idx}",
            [(wrist.x, wrist.y, wrist.z, 0.032), (mid.x, mid.y, mid.z, 0.024), (tp.x, tp.y, tp.z, 0.012)],
            segs=8, mat=mat_bone, loc=loc,
        ))

    # Scalloped double-sided membrane
    bm = bmesh.new()
    root_top = Vector((0.0, 0.02, 0.02))
    root_bot = Vector((0.0, 0.05, -0.26))
    mid_top = Vector((s * span * 0.35, 0.08, 0.34))
    poly_pts = [root_top, mid_top, wrist, tips[0], tips[1], tips[2], tips[3], root_bot]
    # Add thickness along Y
    vf = [bm.verts.new(p + Vector((0, -0.015, 0))) for p in poly_pts]
    vb = [bm.verts.new(p + Vector((0, 0.025, 0))) for p in poly_pts]
    c_f = bm.verts.new(Vector((s * span * 0.45, 0.04, 0.05)))
    c_b = bm.verts.new(Vector((s * span * 0.45, 0.08, 0.05)))
    m = len(poly_pts)
    for i in range(m):
        ni = (i + 1) % m
        bm.faces.new((c_f, vf[i], vf[ni]))
        bm.faces.new((c_b, vb[ni], vb[i]))
        bm.faces.new((vf[i], vb[i], vb[ni], vf[ni]))
    objs.append(_finalize_mesh(f"{name}_Mem", bm, mat_mem, loc=loc, smooth=True, crease_angle_deg=45.0))
    return objs


def mk_chibi_eyes(
    prefix,
    head_center,
    head_r,
    eye_sep=0.145,
    eye_z_off=-0.02,
    eye_scale=1.0,
    iris_mat=None,
    white_mat=None,
    pupil_mat=None,
    shine_mat=None,
    brow_mat=None,
    brow_angle=0.28,
    glow_only=False,
):
    """Build expressive Q-chibi storybook eyes (sclera + iris + pupil + specular catchlight + angled brows)."""
    objs = []
    hx, hy, hz = head_center
    y_front = hy - head_r * 0.88
    er = 0.095 * eye_scale

    for side in (-1, 1):
        sx = hx + side * eye_sep
        ez = hz + eye_z_off
        if glow_only:
            objs.append(mk_sphere(
                f"{prefix}_EyeGlow_{side}", radius=er * 0.95, segs=16, rings=10,
                mat=iris_mat, loc=(sx, y_front, ez), scale=(1.05, 0.55, 0.92),
            ))
            if shine_mat:
                objs.append(mk_sphere(
                    f"{prefix}_EyeHi_{side}", radius=er * 0.30, segs=10, rings=8,
                    mat=shine_mat, loc=(sx - 0.022, y_front - er * 0.48, ez + 0.025),
                ))
        else:
            # Sclera (white eye)
            objs.append(mk_sphere(
                f"{prefix}_EyeW_{side}", radius=er, segs=16, rings=10,
                mat=white_mat, loc=(sx, y_front + 0.015, ez), scale=(1.02, 0.55, 1.08),
            ))
            # Iris
            objs.append(mk_sphere(
                f"{prefix}_Iris_{side}", radius=er * 0.68, segs=14, rings=8,
                mat=iris_mat, loc=(sx + 0.012, y_front - er * 0.32, ez - 0.005), scale=(1.0, 0.45, 1.05),
            ))
            # Pupil
            if pupil_mat:
                objs.append(mk_sphere(
                    f"{prefix}_Pupil_{side}", radius=er * 0.36, segs=12, rings=8,
                    mat=pupil_mat, loc=(sx + 0.016, y_front - er * 0.54, ez - 0.006), scale=(1.0, 0.40, 1.05),
                ))
            # Catchlight sparkle!
            if shine_mat:
                objs.append(mk_sphere(
                    f"{prefix}_Hi_{side}", radius=er * 0.24, segs=10, rings=6,
                    mat=shine_mat, loc=(sx - 0.018, y_front - er * 0.64, ez + 0.028),
                ))

        # Sculpted expressive eyebrow (brow_angle > 0 = fierce V-brow: inner low, outer high!)
        if brow_mat is not None:
            dz = math.sin(brow_angle) * er * 0.85
            # Inner end is toward x=0 (sx - side*w), outer end is away from x=0 (sx + side*w)
            objs.append(mk_tube(
                f"{prefix}_Brow_{side}",
                [
                    (sx - side * er * 1.05, y_front - er * 0.48, ez + er * 1.02 - dz, 0.038 * eye_scale),
                    (sx, y_front - er * 0.56, ez + er * 1.08, 0.044 * eye_scale),
                    (sx + side * er * 1.15, y_front - er * 0.34, ez + er * 1.08 + dz, 0.032 * eye_scale),
                ],
                segs=8, mat=brow_mat,
            ))
    return objs


# ---------------------------------------------------------------------------
# Armature Creation, Real Smooth Skinning (EL4CTEO bind_mesh) & 5.3 Actions
# ---------------------------------------------------------------------------

def create_armature(name, bone_specs):
    """Create hierarchical Blender 5.3 Armature.
    bone_specs: [(bone_name, head_xyz, tail_xyz, parent_name_or_None, connected_bool_optional), ...]
    """
    arm_data = bpy.data.armatures.new(name + "_Data")
    arm_data.display_type = "OCTAHEDRAL"
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = {}
    for spec in bone_specs:
        bname, head, tail, pname = spec[0], spec[1], spec[2], spec[3]
        conn = spec[4] if len(spec) > 4 else False
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        eb.use_deform = True
        if pname and pname in ebones:
            eb.parent = ebones[pname]
            eb.use_connect = conn
        ebones[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def skin_meshes_smooth(arm_obj, deform_meshes, rigid_map=None):
    """Skin continuous organic meshes via EL4CTEO bind_mesh (Bone Heat + voxel proxy fallback),
    and bind rigid accessories (weapons, gems, eyes, hats) cleanly via 1.0 vertex groups on the same Armature.
    """
    deform_names = [o.name for o in deform_meshes if o is not None and o.type == "MESH"]
    report = {}
    if deform_names:
        report = bind_mesh.run(armature=arm_obj.name, meshes=deform_names, method="auto", limit=4, clean=0.01)

    if rigid_map:
        for bone_name, objs in rigid_map.items():
            for ob in objs:
                if ob is None or ob.type != "MESH":
                    continue
                # Parent to armature with Armature modifier + 100% single-bone vertex group
                ob.parent = arm_obj
                ob.matrix_parent_inverse = arm_obj.matrix_world.inverted()
                for m in [m for m in ob.modifiers if m.type == "ARMATURE"]:
                    ob.modifiers.remove(m)
                am = ob.modifiers.new("Armature", "ARMATURE")
                am.object = arm_obj
                ob.vertex_groups.clear()
                vg = ob.vertex_groups.new(name=bone_name)
                all_idx = [v.index for v in ob.data.vertices]
                if all_idx:
                    vg.add(all_idx, 1.0, "REPLACE")

    # Run EL4CTEO rig_check QA on the bound character!
    all_mesh_names = list(deform_names)
    if rigid_map:
        for objs in rigid_map.values():
            for o in objs:
                if o and o.type == "MESH" and o.name not in all_mesh_names:
                    all_mesh_names.append(o.name)
    qa = {}
    if all_mesh_names:
        try:
            qa = rig_check.run(armature=arm_obj.name, meshes=all_mesh_names, profile="game")
        except Exception as e:
            qa = {"warn": str(e)}
    return {"bind": report, "rig_check": qa}


def join_meshes(objs, new_name):
    """Join multiple mesh objects cleanly into one continuous mesh object (preserving multi-material slots)."""
    valid = [o for o in objs if o is not None and o.type == "MESH"]
    if not valid:
        return None
    if len(valid) == 1:
        valid[0].name = new_name
        return valid[0]
    with bpy.context.temp_override(
        object=valid[0], active_object=valid[0],
        selected_objects=valid, selected_editable_objects=valid,
    ):
        bpy.ops.object.join()
    valid[0].name = new_name
    return valid[0]


def write_action_poses(arm_obj, action_name, frame_poses, make_active=True):
    """Write real Blender 5.3 slotted keyframes for a sequence of poses: [(frame_int, pose_dict), ...]."""
    sc = bpy.context.scene
    act = bpy.data.actions.new(action_name)
    act.use_fake_user = True
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act
    slot = act.slots.new(id_type="OBJECT", name=arm_obj.name)
    arm_obj.animation_data.action_slot = slot
    # Ensure channelbag exists for 5.3 slotted actions
    anim_utils.action_ensure_channelbag_for_slot(act, slot)

    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"

    for frame_num, pose_dict in frame_poses:
        sc.frame_set(int(frame_num))
        # Reset all bones first
        for pb in arm_obj.pose.bones:
            pb.location = Vector((0.0, 0.0, 0.0))
            pb.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
            pb.scale = Vector((1.0, 1.0, 1.0))
        # Apply target pose
        for bname, xf in pose_dict.items():
            pb = arm_obj.pose.bones.get(bname)
            if pb is None:
                continue
            if "rot" in xf:
                rx, ry, rz = xf["rot"]
                pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ")
            if "loc" in xf:
                pb.location = Vector(xf["loc"])
            if "scale" in xf:
                pb.scale = Vector(xf["scale"])
        # Insert keyframes on every bone so pose transitions are cleanly recorded
        for pb in arm_obj.pose.bones:
            pb.keyframe_insert(data_path="location", frame=int(frame_num))
            pb.keyframe_insert(data_path="rotation_euler", frame=int(frame_num))
            pb.keyframe_insert(data_path="scale", frame=int(frame_num))

    if frame_poses:
        sc.frame_start = int(frame_poses[0][0])
        sc.frame_end = int(frame_poses[-1][0])
        if make_active:
            sc.frame_set(int(frame_poses[0][0]))
    return act


def set_pose_immediate(arm_obj, pose_dict):
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        pb.scale = Vector((1.0, 1.0, 1.0))
    for bname, xf in pose_dict.items():
        pb = arm_obj.pose.bones.get(bname)
        if pb is None:
            continue
        if "rot" in xf:
            rx, ry, rz = xf["rot"]
            pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ")
        if "loc" in xf:
            pb.location = Vector(xf["loc"])
        if "scale" in xf:
            pb.scale = Vector(xf["scale"])
    bpy.context.view_layer.update()


# ---------------------------------------------------------------------------
# Pure-NumPy High-Quality PNG I/O, Downsampling, Outer Storybook Ink Contour
# ---------------------------------------------------------------------------

def _load_rgba_u8(png_path):
    img = bpy.data.images.load(png_path, check_existing=False)
    try:
        w, h = img.size[0], img.size[1]
        arr = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(arr)
        arr = arr.reshape((h, w, 4))
        # Flip vertically because Blender image origin is bottom-left
        arr = np.flipud(arr)
        u8 = np.clip(np.round(arr * 255.0), 0, 255).astype(np.uint8)
        return u8
    finally:
        bpy.data.images.remove(img)


def save_rgba_u8(arr_u8, out_path):
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    h, w, _ = arr_u8.shape
    flipped = np.flipud(arr_u8).astype(np.float32) / 255.0
    img = bpy.data.images.new("_tmp_save", width=w, height=h, alpha=True)
    try:
        img.pixels.foreach_set(flipped.ravel())
        img.filepath_raw = out_path
        img.file_format = "PNG"
        img.save()
    finally:
        bpy.data.images.remove(img)


def _resize_rgba_area(src_u8, dst_w, dst_h):
    """High-quality premultiplied area/bilinear downsample in pure NumPy (zero haloing!)."""
    sh, sw, _ = src_u8.shape
    if sw == dst_w and sh == dst_h:
        return src_u8.copy()
    src = src_u8.astype(np.float32) / 255.0
    # Premultiply RGB by Alpha before filtering to avoid dark fringes
    pre = np.empty_like(src)
    pre[:, :, :3] = src[:, :, :3] * src[:, :, 3:4]
    pre[:, :, 3] = src[:, :, 3]

    # Separable area/box-weighted resampling (clean anti-aliasing for 2x-4x downsampling)
    def _resample_1d(arr, new_len, axis):
        old_len = arr.shape[axis]
        scale = old_len / float(new_len)
        edges = np.linspace(0.0, old_len, new_len + 1)
        out_shape = list(arr.shape)
        out_shape[axis] = new_len
        out = np.zeros(out_shape, dtype=np.float32)
        for i in range(new_len):
            x0, x1 = edges[i], edges[i + 1]
            # Expand kernel slightly when upscaling or matching
            if scale < 1.0:
                c = 0.5 * (x0 + x1)
                x0, x1 = max(0.0, c - 0.5), min(float(old_len), c + 0.5)
            i0 = int(math.floor(x0))
            i1 = min(old_len - 1, int(math.ceil(x1)) - 1)
            w_sum = 0.0
            acc = None
            for k in range(i0, i1 + 1):
                ov = min(x1, float(k + 1)) - max(x0, float(k))
                if ov <= 0.0:
                    continue
                sl = arr[k] if axis == 0 else arr[:, k]
                acc = sl * ov if acc is None else (acc + sl * ov)
                w_sum += ov
            if w_sum > 0.0 and acc is not None:
                if axis == 0:
                    out[i] = acc / w_sum
                else:
                    out[:, i] = acc / w_sum
        return out

    tmp = _resample_1d(pre, dst_h, axis=0)
    res = _resample_1d(tmp, dst_w, axis=1)
    a = np.clip(res[:, :, 3:4], 0.0, 1.0)
    rgb = np.where(a > 1e-4, np.clip(res[:, :, :3] / np.maximum(a, 1e-4), 0.0, 1.0), 0.0)
    out = np.concatenate([rgb, a], axis=2)
    return np.clip(np.round(out * 255.0), 0, 255).astype(np.uint8)


def add_storybook_outline_np(arr_u8, radius_px=2.4, color_rgb=(36, 18, 12)):
    """Crisp anti-aliased warm-espresso storybook outer outline using Euclidean distance field."""
    h, w, _ = arr_u8.shape
    a = arr_u8[:, :, 3].astype(np.float32) / 255.0
    rad = int(math.ceil(radius_px)) + 1
    # Compute smooth max-dilated alpha within circular kernel
    dil = np.zeros_like(a)
    for dy in range(-rad, rad + 1):
        for dx in range(-rad, rad + 1):
            dist = math.hypot(dx, dy)
            if dist > radius_px + 0.85:
                continue
            # Smooth anti-aliased falloff over last 0.85 px
            falloff = 1.0 if dist <= radius_px else max(0.0, 1.0 - (dist - radius_px) / 0.85)
            # Shift alpha
            sy0 = max(0, -dy)
            sy1 = min(h, h - dy)
            sx0 = max(0, -dx)
            sx1 = min(w, w - dx)
            dy0 = max(0, dy)
            dy1 = min(h, h + dy)
            dx0 = max(0, dx)
            dx1 = min(w, w + dx)
            if sy1 > sy0 and sx1 > sx0:
                dil[dy0:dy1, dx0:dx1] = np.maximum(dil[dy0:dy1, dx0:dx1], a[sy0:sy1, sx0:sx1] * falloff)

    out_a = np.clip(a + dil * (1.0 - a), 0.0, 1.0)
    out_rgb = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        fg = (arr_u8[:, :, c].astype(np.float32) / 255.0) * a
        bg = (float(color_rgb[c]) / 255.0) * dil * (1.0 - a)
        out_rgb[:, :, c] = np.where(out_a > 1e-4, (fg + bg) / np.maximum(out_a, 1e-4), 0.0)
    res = np.zeros_like(arr_u8)
    res[:, :, :3] = np.clip(np.round(out_rgb * 255.0), 0, 255).astype(np.uint8)
    res[:, :, 3] = np.clip(np.round(out_a * 255.0), 0, 255).astype(np.uint8)
    return res


def render_frame_u8(res_px=384):
    """Render active scene camera into RGBA uint8 numpy array."""
    sc = bpy.context.scene
    sc.render.resolution_x = res_px
    sc.render.resolution_y = res_px
    fd, tmp_path = tempfile.mkstemp(suffix=".png")
    os.close(fd)
    try:
        sc.render.filepath = tmp_path
        bpy.ops.render.render(write_still=True)
        return _load_rgba_u8(tmp_path)
    finally:
        if os.path.exists(tmp_path):
            try:
                os.remove(tmp_path)
            except OSError:
                pass


def pack_strip_from_renders(
    raw_frames,
    cell_w,
    cell_h,
    pad_px=5,
    outline_px=2.2,
    fill_ratio=0.90,
    anchor_bottom=True,
    shared_bbox=True,
):
    """Assemble rendered frames into a clean horizontal sprite strip with consistent framing!

    Using `shared_bbox=True` keeps character scale & ground line rock-steady across walk/cast frames
    (zero jitter or bobbing pops!).
    """
    bboxes = []
    for raw in raw_frames:
        ys, xs = np.where(raw[:, :, 3] > 8)
        if len(xs) > 0:
            bboxes.append((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
        else:
            bboxes.append(None)

    valid_bb = [b for b in bboxes if b is not None]
    if not valid_bb:
        return np.zeros((cell_h, cell_w * len(raw_frames), 4), dtype=np.uint8)

    if shared_bbox:
        gx0 = min(b[0] for b in valid_bb)
        gy0 = min(b[1] for b in valid_bb)
        gx1 = max(b[2] for b in valid_bb)
        gy1 = max(b[3] for b in valid_bb)
        union_bb = (gx0, gy0, gx1, gy1)
    else:
        union_bb = None

    # Reserve explicit margin for outer storybook outline expansion so final alpha gutter always >= pad_px!
    inner_pad = pad_px + (int(math.ceil(outline_px)) + 2 if outline_px > 0.0 else 0)
    max_w = max(8, int((cell_w - inner_pad * 2) * fill_ratio))
    max_h = max(8, int((cell_h - inner_pad * 2) * fill_ratio))

    strip = np.zeros((cell_h, cell_w * len(raw_frames), 4), dtype=np.uint8)
    for idx, (raw, bb) in enumerate(zip(raw_frames, bboxes)):
        use_bb = union_bb if union_bb is not None else bb
        if use_bb is None:
            continue
        x0, y0, x1, y1 = use_bb
        crop = raw[y0:y1, x0:x1]
        ch, cw = crop.shape[:2]
        sc_f = min(max_w / float(cw), max_h / float(ch))
        nw = max(1, int(round(cw * sc_f)))
        nh = max(1, int(round(ch * sc_f)))
        resized = _resize_rgba_area(crop, nw, nh)

        cell = np.zeros((cell_h, cell_w, 4), dtype=np.uint8)
        ox = (cell_w - nw) // 2
        if anchor_bottom:
            oy = cell_h - inner_pad - nh
        else:
            oy = (cell_h - nh) // 2
        oy = max(inner_pad, min(cell_h - inner_pad - nh, oy))
        cell[oy:oy + nh, ox:ox + nw] = resized

        if outline_px > 0.0:
            cell = add_storybook_outline_np(cell, radius_px=outline_px)
        strip[:, idx * cell_w:(idx + 1) * cell_w] = cell
    return strip


def save_blend(path):
    """Save clean, self-contained Blender 5.3 .blend file."""
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(path), compress=True)
