class_name ArenaStaticLayer
extends Node2D

# Static world-space layer rendered once per chapter/quality change.
# Positioned/scaled each frame to match Arena's world transform exactly.

const PERSP_Y: float = 0.70

var chapter_tier: int = 0
var biome_quality: int = 1
var world_w: float = 1280.0
var world_h: float = 720.0
var loop_rects: Array[Rect2] = []
var bridge_rects: Array[Rect2] = []
var bg_tex: Texture2D = null
var road_tex: Texture2D = null
var reliquary_tex: Texture2D = null
var field_tint: Color = Color.WHITE
var stamp_ink: Color = Color.WHITE
var stamp_edge: Color = Color.WHITE
var curb_col: Color = Color(0.14, 0.13, 0.10, 0.94)
var road_tint: Color = Color(0.96, 0.94, 0.90)

var _scratch_quad: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _scratch_tri: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _scratch_fan_curb: PackedVector2Array = PackedVector2Array()
var _scratch_fan_road: PackedVector2Array = PackedVector2Array()
var _scratch_fan_uvs: PackedVector2Array = PackedVector2Array()

const CURB_COLS_T0: Array[Color] = [
	Color(0.38, 0.34, 0.26, 0.94),
	Color(0.46, 0.41, 0.31, 0.94),
	Color(0.86, 0.78, 0.54, 0.44),
	Color(0.14, 0.11, 0.07, 0.88)
]
const CURB_COLS_T1: Array[Color] = [
	Color(0.32, 0.46, 0.60, 0.94),
	Color(0.42, 0.58, 0.72, 0.94),
	Color(0.76, 0.92, 1.0, 0.48),
	Color(0.08, 0.14, 0.22, 0.88)
]
const CURB_COLS_T2: Array[Color] = [
	Color(0.26, 0.16, 0.14, 0.95),
	Color(0.34, 0.21, 0.18, 0.95),
	Color(0.92, 0.48, 0.22, 0.36),
	Color(0.09, 0.04, 0.03, 0.92)
]

const EMBANK_COLS_T0: Array[Color] = [
	Color(0.30, 0.22, 0.14, 0.92),
	Color(0.37, 0.28, 0.18, 0.92),
	Color(0.13, 0.09, 0.05, 0.92),
	Color(0.20, 0.33, 0.15, 0.42)
]
const EMBANK_COLS_T1: Array[Color] = [
	Color(0.26, 0.36, 0.48, 0.92),
	Color(0.33, 0.45, 0.58, 0.92),
	Color(0.09, 0.15, 0.24, 0.92),
	Color(0.70, 0.90, 1.0, 0.34)
]
const EMBANK_COLS_T2: Array[Color] = [
	Color(0.18, 0.11, 0.14, 0.94),
	Color(0.25, 0.15, 0.18, 0.94),
	Color(0.07, 0.03, 0.04, 0.95),
	Color(0.92, 0.34, 0.10, 0.32)
]

func _init() -> void:
	name = "ArenaStaticLayer"
	show_behind_parent = true
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func configure(
		p_chapter_tier: int,
		p_biome_quality: int,
		p_world_w: float,
		p_world_h: float,
		p_loop_rects: Array[Rect2],
		p_bridge_rects: Array[Rect2],
		p_bg_tex: Texture2D,
		p_road_tex: Texture2D,
		p_reliquary_tex: Texture2D,
		p_field_tint: Color,
		p_stamp_ink: Color,
		p_stamp_edge: Color,
		p_curb_col: Color,
		p_road_tint: Color
	) -> void:
	chapter_tier = p_chapter_tier
	biome_quality = p_biome_quality
	world_w = p_world_w
	world_h = p_world_h
	loop_rects = p_loop_rects.duplicate()
	bridge_rects = p_bridge_rects.duplicate()
	bg_tex = p_bg_tex
	road_tex = p_road_tex
	reliquary_tex = p_reliquary_tex
	field_tint = p_field_tint
	stamp_ink = p_stamp_ink
	stamp_edge = p_stamp_edge
	curb_col = p_curb_col
	road_tint = p_road_tint
	queue_redraw()

func _det_hash(ix: int, iy: int, salt: int = 0) -> float:
	var n: int = (ix * 374761393 + iy * 668265263 + salt * 1442695041 + chapter_tier * 224682519) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n & 0xffff) / 65535.0

func _draw_world_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	draw_set_transform(center, 0.0, Vector2(1.0, ry / rx))
	draw_circle(Vector2.ZERO, rx, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_world_ellipse_arc(center: Vector2, rx: float, ry: float, col: Color, line_w: float = 2.0, pts: int = 24, a0: float = 0.0, a1: float = TAU) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var eff_pts: int = mini(pts, 14) if biome_quality == 0 else pts
	draw_set_transform(center, 0.0, Vector2(1.0, ry / rx))
	draw_arc(Vector2.ZERO, rx, a0, a1, eff_pts, col, line_w)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_world_diamond(center: Vector2, rad: float, fill_col: Color, rim_col: Color = Color(0.0, 0.0, 0.0, 0.0), rim_w: float = 1.5, rot: float = 0.0) -> void:
	if rad <= 0.1:
		return
	var s: float = rad * 0.70710678
	draw_set_transform(center, rot + PI * 0.25, Vector2.ONE)
	var r_box: Rect2 = Rect2(-s, -s, s * 2.0, s * 2.0)
	draw_rect(r_box, fill_col)
	if rim_col.a > 0.01:
		draw_rect(r_box, rim_col, false, rim_w)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _relic_tile(col: int, row: int) -> Rect2:
	return Rect2(160 * (col + (3 if row >= 4 else 0)), 160 * (row % 4), 160, 160)

func _get_curb_stone_colors() -> Array[Color]:
	if chapter_tier == 1:
		return CURB_COLS_T1
	elif chapter_tier == 2:
		return CURB_COLS_T2
	return CURB_COLS_T0

func _get_embankment_colors() -> Array[Color]:
	if chapter_tier == 1:
		return EMBANK_COLS_T1
	elif chapter_tier == 2:
		return EMBANK_COLS_T2
	return EMBANK_COLS_T0

func _draw() -> void:
	if loop_rects.is_empty():
		return
	var full_cull: Rect2 = Rect2(-640.0, -480.0, world_w + 1280.0, world_h + 960.0)

	# When BiomeField shader is disabled (biome_quality == 0), bake tiled ground here
	# so it sits strictly behind static roads and Arena's dynamic layer.
	if biome_quality == 0 or bg_tex == null:
		if bg_tex != null:
			var tw: float = 256.0
			var start_tx: int = int(floor(full_cull.position.x / tw))
			var end_tx: int = int(ceil(full_cull.end.x / tw))
			var start_ty: int = int(floor(full_cull.position.y / tw))
			var end_ty: int = int(ceil(full_cull.end.y / tw))
			for tx in range(start_tx, end_tx):
				for ty in range(start_ty, end_ty):
					draw_texture_rect(bg_tex, Rect2(float(tx) * tw, float(ty) * tw, tw, tw), false, field_tint)
		elif biome_quality == 0:
			draw_rect(full_cull, Color(0.11, 0.18, 0.12))

	_draw_terrain_biome_accents()
	_draw_heraldry()

	for lr in loop_rects:
		_draw_textured_road_rect(lr, full_cull)
	for br_r in bridge_rects:
		_draw_bridge_causeway(br_r, full_cull)

func _draw_terrain_biome_accents() -> void:
	var cell: float = 210.0
	var gx0: int = -1
	var gx1: int = int(ceil(world_w / cell)) + 1
	var gy0: int = -1
	var gy1: int = int(ceil(world_h / cell)) + 1
	for gx in range(gx0, gx1 + 1):
		for gy in range(gy0, gy1 + 1):
			var h0: float = _det_hash(gx, gy, 11)
			if h0 < 0.34:
				continue
			var px: float = (float(gx) + 0.18 + _det_hash(gx, gy, 17) * 0.64) * cell
			var py: float = (float(gy) + 0.18 + _det_hash(gx, gy, 23) * 0.64) * cell
			var pt: Vector2 = Vector2(px, py)
			if chapter_tier == 0:
				var rx0: float = 12.0 + h0 * 6.0
				_draw_world_ellipse(pt, rx0, rx0 * PERSP_Y, Color(0.14, 0.38, 0.18, 0.24))
				_draw_world_ellipse(pt + Vector2(-4.0, -1.0), 4.2, 4.2 * PERSP_Y, Color(0.26, 0.64, 0.28, 0.40))
				_draw_world_ellipse(pt + Vector2(3.5, 1.0), 3.4, 3.4 * PERSP_Y, Color(0.46, 0.82, 0.36, 0.38))
				if h0 > 0.72:
					_draw_world_ellipse(pt + Vector2(1.0, -2.0), 2.0, 1.5, Color(1.0, 0.92, 0.46, 0.64))
			elif chapter_tier == 1:
				var rx1: float = 14.0 + h0 * 7.0
				_draw_world_ellipse(pt, rx1, rx1 * PERSP_Y, Color(0.74, 0.92, 1.0, 0.18))
				if h0 > 0.62:
					_draw_world_diamond(pt + Vector2(3.0, -1.5), 3.2, Color(0.76, 0.96, 1.0, 0.55), Color(0.24, 0.56, 0.78, 0.45), 1.0, h0 * 1.4)
			else:
				var rx2: float = 13.0 + h0 * 6.0
				_draw_world_ellipse(pt, rx2, rx2 * PERSP_Y, Color(0.08, 0.03, 0.02, 0.30))
				draw_line(pt + Vector2(-7.0, -1.5), pt + Vector2(1.5, 1.5), Color(1.0, 0.38, 0.10, 0.48), 2.0)
				draw_line(pt + Vector2(1.5, 1.5), pt + Vector2(8.0, -1.0), Color(1.0, 0.76, 0.24, 0.44), 1.3)

func _draw_heraldry() -> void:
	if reliquary_tex == null:
		return
	for ring in loop_rects:
		if ring.size.y < 300.0:
			continue
		var center := ring.get_center()
		var dest := Rect2(center - Vector2(125.0, 94.0), Vector2(250.0, 188.0))
		var stamp := _relic_tile(chapter_tier, 2)
		draw_texture_rect_region(reliquary_tex, Rect2(dest.position + Vector2(0.0, 2.0), dest.size), stamp, Color(stamp_edge, 0.26))
		draw_texture_rect_region(reliquary_tex, dest, stamp, Color(stamp_ink, 0.38))
		for i in 5:
			var rnd := _det_hash(i, int(ring.position.x), 28)
			var t := (float(i) + 0.20 + 0.64 * rnd) / 5.0
			var x := lerpf(ring.position.x, ring.end.x, t)
			var span := 74.0 + 55.0 * rnd
			var above := Vector2(x, ring.position.y - 124.0 - 9.0 * rnd)
			var below := Vector2(x + 46.0 - 73.0 * rnd, ring.end.y + 137.0)
			_draw_grove(above, span, 5 if i % 2 == 1 else int(i == 2))
			if i != 2:
				_draw_grove(below, 178.0 - span * 0.73, 5 if i % 2 == 0 else int(i == 1))
	for side in 2:
		var edge := 40.0 if side == 0 else world_w - 40.0
		for i in 6:
			var jitter := _det_hash(i, side, 61)
			var point := Vector2(edge + 64.0 * (jitter - 0.5), 38.0 + i * 126.0 + 26.0 * jitter)
			if i == 2 and side == 1:
				_draw_grove(point, 139.0, 4)
			elif (i + side) % 3 == 1:
				_draw_grove(point, 82.0 + 20.0 * jitter, 5)
			else:
				_draw_grove(point, 172.0 - jitter * 63.0, (side + i) % 2)

func _draw_grove(center: Vector2, span: float, variant: int) -> void:
	var sh_rx: float = span * 0.34
	_draw_world_ellipse(center + Vector2(0.0, span * 0.24), sh_rx, sh_rx * PERSP_Y, Color(0.11, 0.07, 0.04, 0.24))
	var patch := Rect2(center - Vector2.ONE * span * 0.5, Vector2.ONE * span)
	draw_texture_rect_region(reliquary_tex, patch, _relic_tile(chapter_tier, variant), Color(0.90, 0.97, 0.94, 0.86))

func _draw_tiled_road_strip(rect_s: Rect2, tint: Color, horizontal: bool) -> void:
	if road_tex == null:
		draw_rect(rect_s, tint)
		return
	var tile_sz: float = 88.0
	var tw: float = float(road_tex.get_width())
	var th: float = float(road_tex.get_height())
	if horizontal:
		var x: float = rect_s.position.x
		var end_x: float = rect_s.end.x
		var idx: int = 0
		while x < end_x - 0.5:
			var seg_w: float = minf(tile_sz, end_x - x)
			var src_y: float = 36.0 if (idx % 2 == 0) else 128.0
			var src_w: float = tw * (seg_w / tile_sz)
			var src_h: float = th * (rect_s.size.y / tile_sz)
			draw_texture_rect_region(road_tex, Rect2(x, rect_s.position.y, seg_w, rect_s.size.y), Rect2(0.0, src_y, src_w, minf(th - src_y, src_h)), tint)
			x += seg_w
			idx += 1
	else:
		var y: float = rect_s.position.y
		var end_y: float = rect_s.end.y
		var idx_y: int = 0
		while y < end_y - 0.5:
			var seg_h: float = minf(tile_sz, end_y - y)
			var src_x: float = 36.0 if (idx_y % 2 == 0) else 128.0
			var src_w2: float = tw * (rect_s.size.x / tile_sz)
			var src_h2: float = th * (seg_h / tile_sz)
			draw_texture_rect_region(road_tex, Rect2(rect_s.position.x, y, rect_s.size.x, seg_h), Rect2(src_x, 0.0, minf(tw - src_x, src_w2), src_h2), tint)
			y += seg_h
			idx_y += 1

func _draw_road_front_embankment_h(x0: float, x1: float, y_top: float, riser_h: float, salt: int) -> void:
	if x1 <= x0:
		return
	draw_rect(Rect2(x0, y_top + riser_h, x1 - x0, 6.0), Color(0.0, 0.0, 0.0, 0.24))
	draw_rect(Rect2(x0, y_top + riser_h, x1 - x0, 2.8), Color(0.0, 0.0, 0.0, 0.18))
	var ecols: Array[Color] = _get_embankment_colors()
	var step_w: float = 32.0
	var end_idx: int = int(ceil((x1 - x0) / step_w))
	for bi in range(end_idx):
		var bx: float = x0 + float(bi) * step_w
		var bw: float = minf(step_w, x1 - bx)
		if bw <= 1.0:
			continue
		var h_val: float = _det_hash(bi + int(x0), int(y_top), salt)
		var c_fill: Color = ecols[0].lerp(ecols[1], h_val)
		draw_rect(Rect2(bx, y_top, bw, riser_h), c_fill)
		draw_rect(Rect2(bx, y_top + riser_h - 2.4, bw, 2.4), ecols[3])
		draw_line(Vector2(bx, y_top), Vector2(bx, y_top + riser_h), ecols[2], 1.5)
		if h_val > 0.56 and bw > 8.0:
			var split_y: float = y_top + riser_h * 0.52
			draw_line(Vector2(bx + 1.0, split_y), Vector2(bx + bw - 1.0, split_y), Color(ecols[2].r, ecols[2].g, ecols[2].b, 0.55), 1.1)
	draw_line(Vector2(x0, y_top + 0.8), Vector2(x1, y_top + 0.8), ecols[2], 1.8)
	draw_line(Vector2(x0, y_top + riser_h), Vector2(x1, y_top + riser_h), ecols[2], 1.4)

func _draw_road_verge_clump(pt: Vector2, scale_mul: float, h_a: float, h_b: float) -> void:
	if chapter_tier == 0:
		var r_base: float = (5.8 + h_a * 2.4) * scale_mul
		_draw_world_ellipse(pt + Vector2(0.0, 1.8), r_base * 1.15, r_base * 1.15 * PERSP_Y, Color(0.06, 0.14, 0.06, 0.34))
		_draw_world_ellipse(pt, r_base, r_base * PERSP_Y, Color(0.16, 0.44, 0.20, 0.86))
		_draw_world_ellipse(pt + Vector2(3.4 * scale_mul, -1.2 * scale_mul), r_base * 0.76, r_base * 0.76 * PERSP_Y, Color(0.28, 0.66, 0.28, 0.84))
		_draw_world_ellipse(pt + Vector2(-2.5 * scale_mul, 0.6 * scale_mul), r_base * 0.60, r_base * 0.60 * PERSP_Y, Color(0.56, 0.86, 0.36, 0.78))
		if h_b > 0.58:
			_draw_world_ellipse(pt + Vector2(1.2 * scale_mul, -1.8 * scale_mul), 2.1 * scale_mul, 1.6 * scale_mul, Color(1.0, 0.92, 0.44, 0.88))
	elif chapter_tier == 1:
		var r_snow: float = (6.4 + h_a * 2.4) * scale_mul
		_draw_world_ellipse(pt + Vector2(0.0, 1.6), r_snow * 1.12, r_snow * 1.12 * PERSP_Y, Color(0.10, 0.22, 0.36, 0.32))
		_draw_world_ellipse(pt, r_snow, r_snow * PERSP_Y, Color(0.64, 0.86, 0.98, 0.86))
		_draw_world_ellipse(pt + Vector2(-1.4 * scale_mul, -1.0 * scale_mul), r_snow * 0.72, r_snow * 0.72 * PERSP_Y, Color(0.90, 0.98, 1.0, 0.90))
		if h_b > 0.42:
			_draw_world_diamond(pt + Vector2(3.8 * scale_mul, -1.4 * scale_mul), 3.2 * scale_mul, Color(0.76, 0.96, 1.0, 0.88), Color(0.20, 0.50, 0.74, 0.72), 1.0, h_a * 1.7)
	else:
		var r_rock: float = (5.6 + h_a * 2.2) * scale_mul
		_draw_world_ellipse(pt + Vector2(0.0, 1.8), r_rock * 1.15, r_rock * 1.15 * PERSP_Y, Color(0.04, 0.01, 0.01, 0.46))
		_draw_world_ellipse(pt, r_rock, r_rock * PERSP_Y, Color(0.17, 0.10, 0.12, 0.94))
		_draw_world_ellipse(pt + Vector2(2.8 * scale_mul, -1.0 * scale_mul), r_rock * 0.68, r_rock * 0.68 * PERSP_Y, Color(0.28, 0.17, 0.19, 0.92))
		draw_line(pt + Vector2(-3.2 * scale_mul, 0.8 * scale_mul), pt + Vector2(2.6 * scale_mul, -0.6 * scale_mul), Color(1.0, 0.44, 0.12, 0.72), 1.5)

func _draw_outer_corner_rounded(cp: Vector2, dir_x: float, dir_y: float, hw: float, cb_w: float, riser_h: float, trim_col: Color, salt: int) -> void:
	var htw: float = hw + cb_w
	var a0: float = 0.0
	var a1: float = PI * 0.5
	if dir_x < 0.0 and dir_y < 0.0:
		a0 = PI
		a1 = PI * 1.5
	elif dir_x > 0.0 and dir_y < 0.0:
		a0 = PI * 1.5
		a1 = TAU
	elif dir_x < 0.0 and dir_y > 0.0:
		a0 = PI * 0.5
		a1 = PI

	var segs: int = 6
	if dir_y > 0.0:
		var ecols: Array[Color] = _get_embankment_colors()
		for si in range(segs):
			var t0: float = float(si) / float(segs)
			var t1: float = float(si + 1) / float(segs)
			var ang0: float = lerpf(a0, a1, t0)
			var ang1: float = lerpf(a0, a1, t1)
			var p0: Vector2 = cp + Vector2(cos(ang0), sin(ang0)) * htw
			var p1: Vector2 = cp + Vector2(cos(ang1), sin(ang1)) * htw
			_scratch_quad[0] = p0 + Vector2(0.0, riser_h)
			_scratch_quad[1] = p1 + Vector2(0.0, riser_h)
			_scratch_quad[2] = p1 + Vector2(0.0, riser_h + 6.0)
			_scratch_quad[3] = p0 + Vector2(0.0, riser_h + 6.0)
			draw_colored_polygon(_scratch_quad, Color(0.0, 0.0, 0.0, 0.24))
			var h_e: float = _det_hash(si + int(cp.x), int(cp.y), salt + 3)
			var c_riser: Color = ecols[0].lerp(ecols[1], h_e)
			_scratch_quad[0] = p0
			_scratch_quad[1] = p1
			_scratch_quad[2] = p1 + Vector2(0.0, riser_h)
			_scratch_quad[3] = p0 + Vector2(0.0, riser_h)
			draw_colored_polygon(_scratch_quad, c_riser)
			_scratch_quad[0] = p0 + Vector2(0.0, riser_h - 2.4)
			_scratch_quad[1] = p1 + Vector2(0.0, riser_h - 2.4)
			_scratch_quad[2] = p1 + Vector2(0.0, riser_h)
			_scratch_quad[3] = p0 + Vector2(0.0, riser_h)
			draw_colored_polygon(_scratch_quad, ecols[3])
			draw_line(p0, p0 + Vector2(0.0, riser_h), ecols[2], 1.4)
			draw_line(p0 + Vector2(0.0, 0.8), p1 + Vector2(0.0, 0.8), ecols[2], 1.6)
			draw_line(p0 + Vector2(0.0, riser_h), p1 + Vector2(0.0, riser_h), ecols[2], 1.4)
	else:
		draw_arc(cp, htw + 2.0, a0, a1, 10, Color(0.0, 0.0, 0.0, 0.20), 4.0)

	var fan_steps: int = 10
	if _scratch_fan_curb.size() != fan_steps + 2:
		_scratch_fan_curb.resize(fan_steps + 2)
		_scratch_fan_road.resize(fan_steps + 2)
		_scratch_fan_uvs.resize(fan_steps + 2)
	_scratch_fan_curb[0] = cp
	_scratch_fan_road[0] = cp
	_scratch_fan_uvs[0] = Vector2(0.5, 0.5)
	for fi in range(fan_steps + 1):
		var ang_f: float = lerpf(a0, a1, float(fi) / float(fan_steps))
		var dv: Vector2 = Vector2(cos(ang_f), sin(ang_f))
		_scratch_fan_curb[fi + 1] = cp + dv * htw
		_scratch_fan_road[fi + 1] = cp + dv * hw
		_scratch_fan_uvs[fi + 1] = Vector2(0.5 + dv.x * 0.28, 0.5 + dv.y * 0.28)
	draw_colored_polygon(_scratch_fan_curb, curb_col)
	if road_tex != null:
		draw_colored_polygon(_scratch_fan_road, road_tint, _scratch_fan_uvs, road_tex)
	else:
		draw_colored_polygon(_scratch_fan_road, road_tint)

	var ccols: Array[Color] = _get_curb_stone_colors()
	for ci in range(segs):
		var ca0: float = lerpf(a0, a1, float(ci) / float(segs))
		var ca1: float = lerpf(a0, a1, float(ci + 1) / float(segs))
		var in0: Vector2 = cp + Vector2(cos(ca0), sin(ca0)) * hw
		var in1: Vector2 = cp + Vector2(cos(ca1), sin(ca1)) * hw
		var out0: Vector2 = cp + Vector2(cos(ca0), sin(ca0)) * htw
		var out1: Vector2 = cp + Vector2(cos(ca1), sin(ca1)) * htw
		var h_c: float = _det_hash(ci + int(cp.x), int(cp.y), salt + 11)
		_scratch_quad[0] = in0
		_scratch_quad[1] = out0
		_scratch_quad[2] = out1
		_scratch_quad[3] = in1
		draw_colored_polygon(_scratch_quad, ccols[0].lerp(ccols[1], h_c))
		draw_line(in0.lerp(out0, 0.25), in1.lerp(out1, 0.25), ccols[2], 1.2)
		draw_line(in0, out0, ccols[3], 1.4)
	draw_arc(cp, htw, a0, a1, 12, trim_col, 1.8)

func _draw_inner_corner_apron(ic: Vector2, dx: float, dy: float, cut: float, riser_h: float, trim_col: Color, salt: int) -> void:
	var p_h: Vector2 = ic + Vector2(dx * cut, 0.0)
	var p_v: Vector2 = ic + Vector2(0.0, dy * cut)
	if dy > 0.0:
		var ecols: Array[Color] = _get_embankment_colors()
		_scratch_quad[0] = p_h + Vector2(0.0, riser_h)
		_scratch_quad[1] = p_v + Vector2(0.0, riser_h)
		_scratch_quad[2] = p_v + Vector2(0.0, riser_h + 6.0)
		_scratch_quad[3] = p_h + Vector2(0.0, riser_h + 6.0)
		draw_colored_polygon(_scratch_quad, Color(0.0, 0.0, 0.0, 0.22))
		_scratch_quad[0] = p_h
		_scratch_quad[1] = p_v
		_scratch_quad[2] = p_v + Vector2(0.0, riser_h)
		_scratch_quad[3] = p_h + Vector2(0.0, riser_h)
		draw_colored_polygon(_scratch_quad, ecols[0].lerp(ecols[1], 0.35))
		draw_line(p_h + Vector2(0.0, riser_h), p_v + Vector2(0.0, riser_h), ecols[2], 1.4)
		var mid_p: Vector2 = (p_h + p_v) * 0.5
		draw_line(mid_p, mid_p + Vector2(0.0, riser_h), ecols[2], 1.3)
	var ccols: Array[Color] = _get_curb_stone_colors()
	_scratch_tri[0] = ic
	_scratch_tri[1] = p_h
	_scratch_tri[2] = p_v
	draw_colored_polygon(_scratch_tri, ccols[0].lerp(ccols[1], 0.45))
	draw_line(p_h, p_v, ccols[3], 1.6)
	draw_line(p_h, p_v, trim_col, 1.5)
	var verge_pt: Vector2 = (p_h + p_v) * 0.5 + Vector2(dx * 3.0, dy * (riser_h + 2.0 if dy > 0.0 else 3.0))
	var h_a: float = _det_hash(int(ic.x), int(ic.y), salt + 5)
	var h_b: float = _det_hash(int(ic.x), int(ic.y), salt + 19)
	_draw_road_verge_clump(verge_pt, 0.92, h_a, h_b)

func _draw_road_corner_slab(cp: Vector2, hw: float, dir_x: float = -1.0, dir_y: float = -1.0) -> void:
	var p_rx: float = hw * 0.78
	var p_ry: float = p_rx * 0.76
	var plaza_fill: Color = Color(road_tint.r, road_tint.g, road_tint.b, 0.34).lightened(0.14)
	if road_tex == null:
		plaza_fill = road_tint.lightened(0.08)
	_draw_world_ellipse(cp, p_rx, p_ry, plaza_fill)
	var ring_c: Color = Color(0.96, 0.82, 0.40, 0.38) if chapter_tier == 0 else (Color(0.78, 0.94, 1.0, 0.42) if chapter_tier == 1 else Color(0.96, 0.50, 0.22, 0.36))
	_draw_world_ellipse_arc(cp, p_rx, p_ry, ring_c, 1.6, 24)
	_draw_world_ellipse_arc(cp, p_rx * 0.62, p_ry * 0.62, Color(0.16, 0.11, 0.06, 0.28), 1.2, 18)
	_draw_world_diamond(cp, 5.2, Color(0.95, 0.78, 0.32, 0.48), Color(0.16, 0.10, 0.05, 0.58), 1.2)

	var out_ang: float = atan2(dir_y, dir_x)
	var h_a: float = _det_hash(int(cp.x), int(cp.y), 29)
	var h_b: float = _det_hash(int(cp.x), int(cp.y), 37)
	var r_verge: float = hw + 6.5
	var y_drop: float = 9.5 if dir_y > 0.0 else 0.0
	var v_pt1: Vector2 = cp + Vector2(cos(out_ang - 0.36) * r_verge, sin(out_ang - 0.36) * r_verge + y_drop * maxf(0.0, sin(out_ang - 0.36)))
	var v_pt2: Vector2 = cp + Vector2(cos(out_ang + 0.38) * r_verge, sin(out_ang + 0.38) * r_verge + y_drop * maxf(0.0, sin(out_ang + 0.38)))
	_draw_road_verge_clump(v_pt1, 1.05, h_a, h_b)
	if h_a > 0.28:
		_draw_road_verge_clump(v_pt2, 0.88, h_b, h_a)

func _draw_curb_stones_h(x0: float, x1: float, y_pos: float, curb_h: float, salt: int) -> void:
	if x1 <= x0:
		return
	var cols: Array[Color] = _get_curb_stone_colors()
	var step_w: float = 36.0
	var end_idx: int = int(ceil((x1 - x0) / step_w))
	for bi in range(end_idx):
		var bx: float = x0 + float(bi) * step_w
		var bw: float = minf(step_w, x1 - bx)
		if bw <= 1.0:
			continue
		var h_val: float = _det_hash(bi + int(x0), int(y_pos), salt)
		var c_fill: Color = cols[0].lerp(cols[1], h_val)
		draw_rect(Rect2(bx, y_pos, bw, curb_h), c_fill)
		draw_line(Vector2(bx + 1.0, y_pos + 1.0), Vector2(bx + bw - 1.0, y_pos + 1.0), cols[2], 1.2)
		draw_line(Vector2(bx, y_pos), Vector2(bx, y_pos + curb_h), cols[3], 1.4)

func _draw_curb_stones_v(x_pos: float, y0: float, y1: float, curb_w: float, salt: int) -> void:
	if y1 <= y0:
		return
	var cols: Array[Color] = _get_curb_stone_colors()
	var step_h: float = 36.0
	var end_idx: int = int(ceil((y1 - y0) / step_h))
	for bi in range(end_idx):
		var by: float = y0 + float(bi) * step_h
		var bh: float = minf(step_h, y1 - by)
		if bh <= 1.0:
			continue
		var h_val: float = _det_hash(int(x_pos), bi + int(y0), salt)
		var c_fill: Color = cols[0].lerp(cols[1], h_val)
		draw_rect(Rect2(x_pos, by, curb_w, bh), c_fill)
		draw_line(Vector2(x_pos + 1.0, by + 1.0), Vector2(x_pos + 1.0, by + bh - 1.0), cols[2], 1.2)
		draw_line(Vector2(x_pos, by), Vector2(x_pos + curb_w, by), cols[3], 1.4)

func _draw_road_biome_details(strip_r: Rect2, horizontal: bool, salt: int) -> void:
	var step_len: float = 54.0
	var total_len: float = strip_r.size.x if horizontal else strip_r.size.y
	if total_len <= 12.0:
		return
	var i1: int = int(floor(total_len / step_len))
	for si in range(i1):
		var h_a: float = _det_hash(si + int(strip_r.position.x), int(strip_r.position.y), salt)
		var h_b: float = _det_hash(si + int(strip_r.position.x), int(strip_r.position.y), salt + 31)
		var along: float = (float(si) + 0.22 + h_a * 0.56) * step_len
		if along >= total_len - 8.0:
			continue
		var across: float = 10.0 + h_b * maxf(6.0, (strip_r.size.y if horizontal else strip_r.size.x) - 20.0)
		var cob_pt: Vector2 = Vector2(strip_r.position.x + along, strip_r.position.y + across) if horizontal else Vector2(strip_r.position.x + across, strip_r.position.y + along)
		if h_a > 0.30:
			var cob_col: Color = Color(0.92, 0.86, 0.70, 0.20) if chapter_tier == 0 else (Color(0.82, 0.95, 1.0, 0.24) if chapter_tier == 1 else Color(0.46, 0.30, 0.26, 0.26))
			var cob_rim: Color = Color(0.20, 0.15, 0.09, 0.24) if chapter_tier != 1 else Color(0.18, 0.34, 0.50, 0.25)
			var cob_rx: float = 7.5 + h_b * 3.5
			var cob_ry: float = cob_rx * PERSP_Y
			_draw_world_ellipse(cob_pt, cob_rx, cob_ry, cob_col)
			_draw_world_ellipse_arc(cob_pt, cob_rx, cob_ry, cob_rim, 1.1, 16)
			if biome_quality == 2:
				var cob_hi: Color = Color(1.0, 0.96, 0.84, 0.24) if chapter_tier == 0 else (Color(0.92, 0.99, 1.0, 0.28) if chapter_tier == 1 else Color(0.82, 0.56, 0.42, 0.22))
				var hl_a: Vector2 = cob_pt + Vector2(-cob_rx * 0.62, -cob_ry * 0.48)
				var hl_b: Vector2 = cob_pt + Vector2(cob_rx * 0.28, -cob_ry * 0.72)
				draw_line(hl_a, hl_b, cob_hi, 1.1, true)
				if si % 3 == 0:
					var wear_col: Color = Color(0.18, 0.12, 0.06, 0.10) if chapter_tier != 1 else Color(0.16, 0.30, 0.46, 0.11)
					for lane_i in range(2):
						var lane_f: float = 0.36 if lane_i == 0 else 0.64
						if horizontal:
							var wy_l: float = strip_r.position.y + strip_r.size.y * lane_f
							draw_line(Vector2(strip_r.position.x + along - 8.0, wy_l), Vector2(strip_r.position.x + along + 8.0, wy_l), wear_col, 1.4, true)
						else:
							var wx_l: float = strip_r.position.x + strip_r.size.x * lane_f
							draw_line(Vector2(wx_l, strip_r.position.y + along - 8.0), Vector2(wx_l, strip_r.position.y + along + 8.0), wear_col, 1.4, true)
		if h_b > 0.42:
			var on_high_edge: bool = (si % 2 == 0)
			var edge_pt: Vector2 = Vector2.ZERO
			if horizontal:
				edge_pt = Vector2(strip_r.position.x + along, strip_r.position.y + (1.5 if on_high_edge else strip_r.size.y - 1.5))
			else:
				edge_pt = Vector2(strip_r.position.x + (1.5 if on_high_edge else strip_r.size.x - 1.5), strip_r.position.y + along)
			if chapter_tier == 2 and h_a < 0.52:
				var dir_in: Vector2 = (Vector2(0.0, 1.0 if on_high_edge else -1.0) if horizontal else Vector2(1.0 if on_high_edge else -1.0, 0.0))
				var lat: Vector2 = Vector2(-dir_in.y, dir_in.x)
				var p_mid: Vector2 = edge_pt + dir_in * 6.5 + lat * ((h_a - 0.5) * 7.0)
				var p_tip: Vector2 = edge_pt + dir_in * 13.0 + lat * ((h_b - 0.5) * 9.0)
				draw_line(edge_pt, p_mid, Color(0.14, 0.04, 0.02, 0.88), 3.4)
				draw_line(p_mid, p_tip, Color(0.14, 0.04, 0.02, 0.82), 2.4)
				draw_line(edge_pt, p_mid, Color(1.0, 0.42, 0.10, 0.78), 2.0)
				draw_line(p_mid, p_tip, Color(1.0, 0.82, 0.26, 0.72), 1.2)
			else:
				_draw_road_verge_clump(edge_pt, 0.84, h_a, h_b)

func _draw_textured_road_rect(r_world: Rect2, _cull_r: Rect2) -> void:
	var tl: Vector2 = r_world.position
	var br: Vector2 = r_world.end
	var rw: float = 46.0
	var hw: float = rw * 0.5
	var cb_w: float = 6.0
	var htw: float = hw + cb_w
	var riser_h: float = 9.0
	var outer_r: Rect2 = Rect2(tl.x - htw, tl.y - htw, (br.x - tl.x) + htw * 2.0, (br.y - tl.y) + htw * 2.0)
	var inner_hole: Rect2 = Rect2(tl.x + htw, tl.y + htw, maxf(0.0, (br.x - tl.x) - htw * 2.0), maxf(0.0, (br.y - tl.y) - htw * 2.0))
	var trim_col: Color = Color(0.76, 0.94, 1.0, 0.38) if chapter_tier == 1 else (Color(1.0, 0.54, 0.20, 0.36) if chapter_tier == 2 else Color(0.96, 0.80, 0.34, 0.38))

	draw_rect(Rect2(tl.x, outer_r.position.y - 3.5, maxf(0.0, br.x - tl.x), 4.0), Color(0.0, 0.0, 0.0, 0.18))
	draw_rect(Rect2(outer_r.position.x - 4.0, tl.y, 4.5, maxf(0.0, br.y - tl.y)), Color(0.0, 0.0, 0.0, 0.20))
	draw_rect(Rect2(outer_r.end.x - 0.5, tl.y, 4.5, maxf(0.0, br.y - tl.y)), Color(0.0, 0.0, 0.0, 0.20))
	if inner_hole.size.x > 12.0 and inner_hole.size.y > 12.0:
		draw_rect(Rect2(inner_hole.position.x, inner_hole.end.y - 4.0, inner_hole.size.x, 4.0), Color(0.0, 0.0, 0.0, 0.18))
		draw_rect(Rect2(inner_hole.position.x, inner_hole.position.y, 4.0, inner_hole.size.y), Color(0.0, 0.0, 0.0, 0.18))
		draw_rect(Rect2(inner_hole.end.x - 4.0, inner_hole.position.y, 4.0, inner_hole.size.y), Color(0.0, 0.0, 0.0, 0.18))

	_draw_road_front_embankment_h(tl.x, br.x, outer_r.end.y, riser_h, 83)
	var inner_cut: float = 16.0 if (inner_hole.size.x > 64.0 and inner_hole.size.y > 64.0) else 0.0
	if inner_hole.size.x > 12.0 and inner_hole.size.y > 12.0:
		_draw_road_front_embankment_h(inner_hole.position.x + inner_cut, inner_hole.end.x - inner_cut, inner_hole.position.y, riser_h, 81)

	draw_rect(Rect2(tl.x, outer_r.position.y, maxf(0.0, br.x - tl.x), htw * 2.0), curb_col)
	draw_rect(Rect2(tl.x, br.y - htw, maxf(0.0, br.x - tl.x), htw * 2.0), curb_col)
	draw_rect(Rect2(outer_r.position.x, tl.y, htw * 2.0, maxf(0.0, br.y - tl.y)), curb_col)
	draw_rect(Rect2(br.x - htw, tl.y, htw * 2.0, maxf(0.0, br.y - tl.y)), curb_col)

	_draw_outer_corner_rounded(tl, -1.0, -1.0, hw, cb_w, riser_h, trim_col, 101)
	_draw_outer_corner_rounded(Vector2(br.x, tl.y), 1.0, -1.0, hw, cb_w, riser_h, trim_col, 107)
	_draw_outer_corner_rounded(br, 1.0, 1.0, hw, cb_w, riser_h, trim_col, 113)
	_draw_outer_corner_rounded(Vector2(tl.x, br.y), -1.0, 1.0, hw, cb_w, riser_h, trim_col, 119)

	var top_strip: Rect2 = Rect2(tl.x, tl.y - hw, maxf(0.0, br.x - tl.x), rw)
	var bot_strip: Rect2 = Rect2(tl.x, br.y - hw, maxf(0.0, br.x - tl.x), rw)
	var lft_strip: Rect2 = Rect2(tl.x - hw, tl.y, rw, maxf(0.0, br.y - tl.y))
	var rgt_strip: Rect2 = Rect2(br.x - hw, tl.y, rw, maxf(0.0, br.y - tl.y))

	_draw_tiled_road_strip(top_strip, road_tint, true)
	_draw_tiled_road_strip(bot_strip, road_tint, true)
	_draw_tiled_road_strip(lft_strip, road_tint, false)
	_draw_tiled_road_strip(rgt_strip, road_tint, false)

	_draw_curb_stones_h(tl.x, br.x, outer_r.position.y, cb_w, 3)
	_draw_curb_stones_h(tl.x, br.x, outer_r.end.y - cb_w, cb_w, 5)
	_draw_curb_stones_h(inner_hole.position.x, inner_hole.end.x, tl.y + hw, cb_w, 7)
	_draw_curb_stones_h(inner_hole.position.x, inner_hole.end.x, br.y - hw - cb_w, cb_w, 9)

	_draw_curb_stones_v(outer_r.position.x, tl.y, br.y, cb_w, 13)
	_draw_curb_stones_v(outer_r.end.x - cb_w, tl.y, br.y, cb_w, 15)
	_draw_curb_stones_v(tl.x + hw, inner_hole.position.y, inner_hole.end.y, cb_w, 19)
	_draw_curb_stones_v(br.x - hw - cb_w, inner_hole.position.y, inner_hole.end.y, cb_w, 21)

	if inner_cut > 0.0:
		_draw_inner_corner_apron(inner_hole.position, 1.0, 1.0, inner_cut, riser_h, trim_col, 131)
		_draw_inner_corner_apron(Vector2(inner_hole.end.x, inner_hole.position.y), -1.0, 1.0, inner_cut, riser_h, trim_col, 137)
		_draw_inner_corner_apron(inner_hole.end, -1.0, -1.0, inner_cut, riser_h, trim_col, 143)
		_draw_inner_corner_apron(Vector2(inner_hole.position.x, inner_hole.end.y), 1.0, -1.0, inner_cut, riser_h, trim_col, 149)

	_draw_road_corner_slab(tl, hw, -1.0, -1.0)
	_draw_road_corner_slab(Vector2(br.x, tl.y), hw, 1.0, -1.0)
	_draw_road_corner_slab(br, hw, 1.0, 1.0)
	_draw_road_corner_slab(Vector2(tl.x, br.y), hw, -1.0, 1.0)

	var strip_in_top: Rect2 = Rect2(tl.x + hw, tl.y - hw, maxf(0.0, (br.x - tl.x) - rw), rw)
	var strip_in_bot: Rect2 = Rect2(tl.x + hw, br.y - hw, maxf(0.0, (br.x - tl.x) - rw), rw)
	var strip_in_lft: Rect2 = Rect2(tl.x - hw, tl.y + hw, rw, maxf(0.0, (br.y - tl.y) - rw))
	var strip_in_rgt: Rect2 = Rect2(br.x - hw, tl.y + hw, rw, maxf(0.0, (br.y - tl.y) - rw))
	_draw_road_biome_details(strip_in_top, true, 41)
	_draw_road_biome_details(strip_in_bot, true, 43)
	_draw_road_biome_details(strip_in_lft, false, 47)
	_draw_road_biome_details(strip_in_rgt, false, 53)

	var dyn_trim: Color = Color(1.0, 0.94, 0.72, 0.34) if chapter_tier == 0 else (Color(0.76, 0.94, 1.0, 0.42) if chapter_tier == 1 else Color(1.0, 0.54, 0.20, 0.42))
	draw_line(Vector2(tl.x, outer_r.position.y), Vector2(br.x, outer_r.position.y), dyn_trim, 1.8)
	draw_line(Vector2(tl.x, outer_r.end.y), Vector2(br.x, outer_r.end.y), dyn_trim, 1.8)
	if biome_quality > 0 and chapter_tier == 2:
		draw_rect(Rect2(tl.x, outer_r.end.y + riser_h, maxf(0.0, br.x - tl.x), 3.5), Color(1.0, 0.36, 0.08, 0.14))
	draw_line(Vector2(outer_r.position.x, tl.y), Vector2(outer_r.position.x, br.y), dyn_trim, 1.8)
	draw_line(Vector2(outer_r.end.x, tl.y), Vector2(outer_r.end.x, br.y), dyn_trim if chapter_tier == 2 else trim_col, 1.8)
	if inner_hole.size.x > inner_cut * 2.0 and inner_hole.size.y > inner_cut * 2.0:
		draw_line(Vector2(inner_hole.position.x + inner_cut, inner_hole.position.y), Vector2(inner_hole.end.x - inner_cut, inner_hole.position.y), trim_col, 1.6)
		draw_line(Vector2(inner_hole.position.x + inner_cut, inner_hole.end.y), Vector2(inner_hole.end.x - inner_cut, inner_hole.end.y), trim_col, 1.6)
		draw_line(Vector2(inner_hole.position.x, inner_hole.position.y + inner_cut), Vector2(inner_hole.position.x, inner_hole.end.y - inner_cut), trim_col, 1.6)
		draw_line(Vector2(inner_hole.end.x, inner_hole.position.y + inner_cut), Vector2(inner_hole.end.x, inner_hole.end.y - inner_cut), trim_col, 1.6)

func _draw_bridge_causeway(b_world: Rect2, _cull_r: Rect2) -> void:
	var rs: Rect2 = b_world
	var hw: float = rs.size.y * 0.5
	var cb_w: float = 6.0
	var riser_h: float = 10.0
	var cx0: float = rs.position.x + hw
	var cx1: float = rs.end.x - hw
	if cx1 > cx0 + 8.0:
		draw_rect(Rect2(cx0, rs.position.y - cb_w - 3.5, cx1 - cx0, 4.0), Color(0.0, 0.0, 0.0, 0.20))
		_draw_road_front_embankment_h(cx0 + cb_w, cx1 - cb_w, rs.end.y + cb_w, riser_h, 69)
		var arch_span: float = (cx1 - cb_w) - (cx0 + cb_w)
		if arch_span > 80.0:
			for ai in range(2):
				var ax: float = (cx0 + cb_w) + arch_span * (0.32 + float(ai) * 0.36)
				var arch_fill: Color = Color(0.04, 0.03, 0.03, 0.62)
				var arch_rim: Color = Color(0.86, 0.72, 0.38, 0.30)
				if chapter_tier == 1:
					arch_fill = Color(0.05, 0.14, 0.24, 0.64)
					arch_rim = Color(0.72, 0.94, 1.0, 0.44)
				elif chapter_tier == 2:
					arch_fill = Color(0.35, 0.095, 0.03, 0.72)
					arch_rim = Color(1.0, 0.52, 0.16, 0.56)
				var arch_c: Vector2 = Vector2(ax, rs.end.y + cb_w + riser_h - 1.5)
				_draw_world_ellipse(arch_c, 14.0, 5.2, arch_fill)
				_draw_world_ellipse_arc(arch_c, 14.0, 5.2, arch_rim, 1.4, 14, PI, TAU)
		draw_rect(Rect2(cx0, rs.position.y - cb_w, cx1 - cx0, rs.size.y + cb_w * 2.0), curb_col)
	_draw_tiled_road_strip(rs, road_tint.lightened(0.05), true)
	if cx1 > cx0 + 8.0:
		_draw_curb_stones_h(cx0, cx1, rs.position.y - cb_w, cb_w, 61)
		_draw_curb_stones_h(cx0, cx1, rs.end.y, cb_w, 67)
		var trim_b: Color = Color(1.0, 0.84, 0.34, 0.52)
		draw_line(Vector2(cx0 + cb_w, rs.position.y - cb_w), Vector2(cx1 - cb_w, rs.position.y - cb_w), trim_b, 1.8)
		draw_line(Vector2(cx0 + cb_w, rs.end.y + cb_w), Vector2(cx1 - cb_w, rs.end.y + cb_w), trim_b, 1.8)
		var l_core: Color = Color(0.64, 0.94, 1.0) if chapter_tier == 1 else (Color(1.0, 0.54, 0.18) if chapter_tier == 2 else Color(1.0, 0.86, 0.42))
		var l_posts: Array[Vector2] = [
			Vector2(cx0 + cb_w, rs.position.y - cb_w * 0.5),
			Vector2(cx1 - cb_w, rs.position.y - cb_w * 0.5),
			Vector2(cx0 + cb_w, rs.end.y + cb_w * 0.5),
			Vector2(cx1 - cb_w, rs.end.y + cb_w * 0.5)
		]
		for li_b in range(4):
			var lp_pt: Vector2 = l_posts[li_b]
			_draw_world_diamond(lp_pt, 3.6, Color(0.96, 0.82, 0.36, 0.75), Color(0.14, 0.08, 0.04, 0.82), 1.1)
			_draw_world_ellipse(lp_pt + Vector2(0.0, 2.5), 11.0, 11.0 * PERSP_Y, Color(l_core.r, l_core.g, l_core.b, 0.15))
			draw_line(lp_pt, lp_pt + Vector2(0.0, -10.5), Color(0.16, 0.09, 0.04, 0.92), 3.0)
			draw_line(lp_pt, lp_pt + Vector2(0.0, -10.5), Color(0.46, 0.30, 0.16, 0.95), 1.5)
			_draw_world_diamond(lp_pt + Vector2(0.0, -11.5), 2.9, Color(l_core.r, l_core.g, l_core.b, 0.94), Color(0.14, 0.08, 0.03, 0.88), 1.0)
	var j_l: Vector2 = Vector2(rs.position.x, rs.position.y + hw)
	var j_r: Vector2 = Vector2(rs.end.x, rs.position.y + hw)
	_draw_world_ellipse_arc(j_l, hw * 0.72, hw * 0.72 * PERSP_Y, Color(0.96, 0.82, 0.38, 0.34), 1.5, 20)
	_draw_world_ellipse_arc(j_r, hw * 0.72, hw * 0.72 * PERSP_Y, Color(0.96, 0.82, 0.38, 0.34), 1.5, 20)
	_draw_road_biome_details(Rect2(cx0, rs.position.y, maxf(0.0, cx1 - cx0), rs.size.y), true, 71)
