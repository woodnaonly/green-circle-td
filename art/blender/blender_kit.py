"""Shared EL4CTEO/blender-skills production toolkit for Emerald Loop TD (Blender 3.4.1).

Provides:
- Clean scene reset & Cycles CPU setup (adaptive sampling, transparent film)
- Measured PBR smart material builders (curvature wear, cavity AO, roughness breakup, micro-bump, clearcoat, emission)
- Hard-surface bevel + weighted-normal geometry polish
- Studio 3-point lookdev lighting & ~35 deg forward 3/4 isometric camera
- Articulated Armature rigging helpers for Heroes, Enemies, and Bosses
- 2x supersampled render + Lanczos downsample + anti-aliased storybook ink contour & gutter-safe framing
"""

import math
import os
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix
import numpy as np
from PIL import Image, ImageFilter

# Measured metallic F0 (linear RGB) from EL4CTEO/blender-skills references/pbr-values.md
PBR_METALS = {
    "gold": (1.000, 0.766, 0.336),
    "brass": (0.910, 0.778, 0.423),
    "copper": (0.955, 0.638, 0.538),
    "silver": (0.972, 0.960, 0.915),
    "steel": (0.560, 0.570, 0.580),
    "dark_iron": (0.320, 0.330, 0.360),
    "bronze": (0.780, 0.520, 0.280),
}


def reset_scene(samples=24, res_x=288, res_y=288):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.025
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 2
    sc.cycles.transmission_bounces = 2
    sc.cycles.transparent_max_bounces = 4
    sc.render.resolution_x = res_x
    sc.render.resolution_y = res_y
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Filmic"
    sc.view_settings.look = "Medium High Contrast"
    sc.view_settings.exposure = 0.15

    # Soft studio world ambient
    world = bpy.data.worlds.new("LookdevWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.16, 0.18, 0.24, 1.0)
        bg.inputs[1].default_value = 0.55
    return sc


def setup_studio_lighting():
    sc = bpy.context.scene
    col = sc.collection

    def add_area(name, loc, target, energy, size, color):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        direction = Vector(target) - lo.location
        lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        col.objects.link(lo)
        return lo

    # Three-point studio lookdev rig (warm key front-right, cool fill front-left, crisp rim back-top)
    add_area("KeyLight", (4.2, -4.6, 5.2), (0.0, 0.0, 0.8), energy=360.0, size=3.4, color=(1.0, 0.94, 0.84))
    add_area("FillLight", (-4.8, -3.2, 3.0), (0.0, 0.0, 0.7), energy=155.0, size=4.6, color=(0.76, 0.88, 1.0))
    add_area("RimLight", (-1.4, 4.8, 4.4), (0.0, 0.0, 0.9), energy=280.0, size=2.6, color=(1.0, 0.96, 0.90))
    # Subtle warm bounce from below to keep under-chins readable on 2.5D sprites
    add_area("BounceLight", (0.0, -2.5, -2.6), (0.0, 0.0, 0.5), energy=55.0, size=5.0, color=(0.95, 0.86, 0.72))


def setup_isometric_camera(ortho_scale=2.9, pitch_deg=35.0, yaw_deg=0.0, target=(0.0, 0.0, 0.75)):
    sc = bpy.context.scene
    cd = bpy.data.cameras.new("IsoCam")
    cd.type = "ORTHO"
    cd.ortho_scale = ortho_scale
    cd.clip_start = 0.1
    cd.clip_end = 100.0
    co = bpy.data.objects.new("IsoCam", cd)
    sc.collection.objects.link(co)

    dist = 10.0
    pitch = math.radians(pitch_deg)
    yaw = math.radians(yaw_deg)
    # Forward 3/4 top-down: camera in -Y looking toward +Y, pitched down by pitch_deg
    cx = math.sin(yaw) * math.cos(pitch) * dist
    cy = -math.cos(yaw) * math.cos(pitch) * dist
    cz = math.sin(pitch) * dist
    co.location = Vector(target) + Vector((cx, cy, cz))
    direction = Vector(target) - co.location
    co.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    return co


def make_smart_pbr(
    name,
    base_color=(0.5, 0.5, 0.5),
    metallic=0.0,
    roughness=0.5,
    coat=0.0,
    coat_roughness=0.08,
    sheen=0.0,
    emission_color=None,
    emission_strength=0.0,
    noise_scale=12.0,
    rough_var=0.10,
    bump_strength=0.08,
    ao_dark=0.35,
    edge_wear=0.18,
):
    """Build a Blender 3.4.1 Principled BSDF smart material with AO cavity grime, curvature edge highlight, roughness breakup, and micro-bump."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Base color -> AO cavity darkening -> Pointiness edge highlight
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.35
    ao.inputs["Color"].default_value = (*base_color, 1.0)

    dark_col = tuple(max(0.02, c * (1.0 - ao_dark)) for c in base_color)
    mix_ao = nt.nodes.new("ShaderNodeMixRGB")
    mix_ao.blend_type = "MIX"
    mix_ao.inputs["Color1"].default_value = (*dark_col, 1.0)
    mix_ao.inputs["Color2"].default_value = (*base_color, 1.0)
    nt.links.new(ao.outputs["AO"], mix_ao.inputs["Fac"])

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.48
    ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ramp.color_ramp.elements[1].position = 0.56
    ramp.color_ramp.elements[1].color = (edge_wear, edge_wear, edge_wear, 1.0)
    nt.links.new(geom.outputs["Pointiness"], ramp.inputs["Fac"])

    hi_col = tuple(min(0.98, c * 1.32 + 0.08) for c in base_color)
    mix_edge = nt.nodes.new("ShaderNodeMixRGB")
    mix_edge.blend_type = "MIX"
    mix_edge.inputs["Color2"].default_value = (*hi_col, 1.0)
    nt.links.new(ramp.outputs["Color"], mix_edge.inputs["Fac"])
    nt.links.new(mix_ao.outputs["Color"], mix_edge.inputs["Color1"])
    nt.links.new(mix_edge.outputs["Color"], bsdf.inputs["Base Color"])

    # Noise roughness breakup + micro-bump
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 4.0
    noise.inputs["Roughness"].default_value = 0.6
    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])

    map_r = nt.nodes.new("ShaderNodeMapRange")
    map_r.inputs["From Min"].default_value = 0.25
    map_r.inputs["From Max"].default_value = 0.75
    map_r.inputs["To Min"].default_value = max(0.04, roughness - rough_var)
    map_r.inputs["To Max"].default_value = min(0.98, roughness + rough_var)
    nt.links.new(noise.outputs["Fac"], map_r.inputs["Value"])
    nt.links.new(map_r.outputs["Result"], bsdf.inputs["Roughness"])

    if bump_strength > 0.001:
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.02
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    bsdf.inputs["Metallic"].default_value = metallic
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = coat
        bsdf.inputs["Clearcoat Roughness"].default_value = coat_roughness
    if "Sheen" in bsdf.inputs:
        bsdf.inputs["Sheen"].default_value = sheen
    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission"].default_value = (*emission_color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_gem_mat(name, color, emission_strength=2.6):
    return make_smart_pbr(
        name,
        base_color=color,
        metallic=0.05,
        roughness=0.10,
        coat=1.0,
        coat_roughness=0.03,
        emission_color=color,
        emission_strength=emission_strength,
        noise_scale=18.0,
        rough_var=0.03,
        bump_strength=0.02,
        ao_dark=0.10,
        edge_wear=0.35,
    )


def polish_mesh(obj, bevel_width=0.018, bevel_segs=2, auto_smooth_deg=35.0, hard_surface=True):
    me = obj.data
    me.use_auto_smooth = True
    me.auto_smooth_angle = math.radians(auto_smooth_deg)
    for p in me.polygons:
        p.use_smooth = True
    if hard_surface and bevel_width > 0.0:
        bv = obj.modifiers.new("Bevel", "BEVEL")
        bv.limit_method = "ANGLE"
        bv.angle_limit = math.radians(30.0)
        bv.width = bevel_width
        bv.segments = bevel_segs
        bv.miter_outer = "MITER_ARC"
        bv.use_clamp_overlap = True
        bv.harden_normals = True
        wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
        wn.keep_sharp = True


def assign_mat(obj, mat):
    if len(obj.data.materials) == 0:
        obj.data.materials.append(mat)
    else:
        obj.data.materials[0] = mat


def add_mesh_from_bm(name, bm, mat, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1),
                     bevel=0.016, hard_surface=True, parent=None, bone=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.scale = Vector(scale)
    bpy.context.scene.collection.objects.link(obj)
    assign_mat(obj, mat)
    polish_mesh(obj, bevel_width=bevel, hard_surface=hard_surface)
    if parent is not None:
        obj.parent = parent
        if bone is not None:
            obj.parent_type = "BONE"
            obj.parent_bone = bone
            bpy.context.view_layer.update()
            pb = parent.pose.bones[bone]
            bone_tail_mat = parent.matrix_world @ pb.matrix @ Matrix.Translation((0.0, pb.length, 0.0))
            obj.matrix_parent_inverse = bone_tail_mat.inverted()
    return obj


def mk_box(name, size=(1, 1, 1), mat=None, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.018, parent=None, bone=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    return add_mesh_from_bm(name, bm, mat, loc=loc, rot=rot, bevel=bevel, hard_surface=True, parent=parent, bone=bone)


def mk_cyl(name, r1=0.5, r2=0.5, depth=1.0, segs=16, mat=None, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.014, hard_surface=True, parent=None, bone=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    return add_mesh_from_bm(name, bm, mat, loc=loc, rot=rot, bevel=bevel, hard_surface=hard_surface, parent=parent, bone=bone)


def mk_sphere(name, radius=0.5, scale=(1, 1, 1), segs=20, rings=14, mat=None, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bone=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    return add_mesh_from_bm(name, bm, mat, loc=loc, rot=rot, scale=scale, bevel=0.0, hard_surface=False, parent=parent, bone=bone)


def mk_icosphere(name, radius=0.5, subdiv=2, scale=(1, 1, 1), mat=None, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bone=None):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    return add_mesh_from_bm(name, bm, mat, loc=loc, rot=rot, scale=scale, bevel=0.0, hard_surface=False, parent=parent, bone=bone)


def mk_torus(name, major_r=0.5, minor_r=0.1, major_seg=24, minor_seg=10, mat=None, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bone=None):
    bm = bmesh.new()
    verts = []
    for i in range(major_seg):
        a = (i / major_seg) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for j in range(minor_seg):
            b = (j / minor_seg) * math.tau
            cb, sb = math.cos(b), math.sin(b)
            r = major_r + minor_r * cb
            ring.append(bm.verts.new((r * ca, r * sa, minor_r * sb)))
        verts.append(ring)
    for i in range(major_seg):
        ni = (i + 1) % major_seg
        for j in range(minor_seg):
            nj = (j + 1) % minor_seg
            bm.faces.new((verts[i][j], verts[ni][j], verts[ni][nj], verts[i][nj]))
    return add_mesh_from_bm(name, bm, mat, loc=loc, rot=rot, bevel=0.0, hard_surface=False, parent=parent, bone=bone)


def mk_crystal(name, radius=0.22, height=0.7, segs=6, mat=None, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, bone=None):
    bm = bmesh.new()
    top = bm.verts.new((0, 0, height * 0.55))
    bot = bm.verts.new((0, 0, -height * 0.45))
    ring_hi = []
    ring_lo = []
    for i in range(segs):
        a = (i / segs) * math.tau
        ring_hi.append(bm.verts.new((math.cos(a) * radius, math.sin(a) * radius, height * 0.12)))
        ring_lo.append(bm.verts.new((math.cos(a) * radius * 0.72, math.sin(a) * radius * 0.72, -height * 0.18)))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((ring_hi[i], ring_hi[ni], top))
        bm.faces.new((ring_lo[i], ring_lo[ni], ring_hi[ni], ring_hi[i]))
        bm.faces.new((ring_lo[ni], ring_lo[i], bot))
    return add_mesh_from_bm(name, bm, mat, loc=loc, rot=rot, bevel=0.008, hard_surface=True, parent=parent, bone=bone)


def create_armature(name, bone_specs):
    """Create a real Blender Armature with hierarchical bones.
    bone_specs: list of (bone_name, head_xyz, tail_xyz, parent_name_or_None)
    """
    arm_data = bpy.data.armatures.new(name + "_Data")
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    ebones = {}
    for bname, head, tail, pname in bone_specs:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        if pname and pname in ebones:
            eb.parent = ebones[pname]
        ebones[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def pose_armature(arm_obj, pose_dict):
    """Apply pose rotations (degrees XYZ) and optional locations to armature pose bones."""
    bpy.context.view_layer.objects.active = arm_obj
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


def add_storybook_outline(img, outline_px=2, outline_color=(24, 15, 11)):
    """Add an anti-aliased warm-espresso storybook ink outline around an RGBA PIL Image."""
    arr = np.array(img, dtype=np.uint8)
    alpha = arr[:, :, 3]
    alpha_img = Image.fromarray(alpha, mode="L")
    # Dilate alpha smoothly via MaxFilter + slight Gaussian blur for crisp AA contour
    dilated = alpha_img.filter(ImageFilter.MaxFilter(outline_px * 2 + 1))
    dilated = dilated.filter(ImageFilter.GaussianBlur(radius=0.55))
    d_arr = np.array(dilated, dtype=np.float32) / 255.0
    a_arr = alpha.astype(np.float32) / 255.0

    # Composite foreground premultiplied over ink outline
    out_a = np.clip(a_arr + d_arr * (1.0 - a_arr), 0.0, 1.0)
    out_rgb = np.zeros((arr.shape[0], arr.shape[1], 3), dtype=np.float32)
    for c in range(3):
        fg = arr[:, :, c].astype(np.float32) * a_arr
        bg = float(outline_color[c]) * d_arr * (1.0 - a_arr)
        out_rgb[:, :, c] = np.where(out_a > 1e-4, (fg + bg) / np.maximum(out_a, 1e-4), 0.0)

    res = np.zeros_like(arr)
    res[:, :, :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
    res[:, :, 3] = np.clip(np.round(out_a * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(res, mode="RGBA")


def render_cell(tmp_path, target_w, target_h, outline_px=2, pad_px=6, anchor_bottom=True, fill_ratio=0.84):
    """Render current Blender scene, downsample 2x->1x with Lanczos, apply ink outline, and frame cleanly with safe gutter."""
    sc = bpy.context.scene
    sc.render.filepath = tmp_path
    bpy.ops.render.render(write_still=True)
    raw = Image.open(tmp_path).convert("RGBA")

    # Trim alpha bbox with slight margin before rescaling so every frame fills its cell consistently
    bbox = raw.getbbox()
    if bbox is None:
        return Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    crop = raw.crop(bbox)
    max_w = max(8, int((target_w - pad_px * 2) * fill_ratio))
    max_h = max(8, int((target_h - pad_px * 2) * fill_ratio))
    cw, ch = crop.size
    sc_f = min(max_w / float(cw), max_h / float(ch))
    nw = max(1, int(round(cw * sc_f)))
    nh = max(1, int(round(ch * sc_f)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    ox = (target_w - nw) // 2
    if anchor_bottom:
        oy = target_h - pad_px - nh
    else:
        oy = (target_h - nh) // 2
    oy = max(pad_px, min(target_h - pad_px - nh, oy))
    canvas.paste(resized, (ox, oy), resized)

    if outline_px > 0:
        canvas = add_storybook_outline(canvas, outline_px=outline_px)
    return canvas


def clear_meshes_and_rigs():
    """Remove all non-camera, non-light objects between model builds."""
    for obj in list(bpy.data.objects):
        if obj.type not in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(obj, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)
    for arm in list(bpy.data.armatures):
        if arm.users == 0:
            bpy.data.armatures.remove(arm)
