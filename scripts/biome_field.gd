extends Sprite2D

# One world-anchored sheet, always behind Arena's immediate-mode drawings.
# Not a Control: no GUI focus, pointer hit area or input handler.
const FIELD := preload("res://shaders/biome_field.gdshader")
const FIELD_LITE := preload("res://shaders/biome_field_lite.gdshader")
const LEAF := preload("res://assets/maps/wind_leaf.svg")

const U_CHAPTER: StringName = &"chapter"
const U_FIELD: StringName = &"field"
const U_TILE_SPAN: StringName = &"tile_span"
const U_ELAPSED: StringName = &"elapsed"
const U_HIGH_DETAIL: StringName = &"high_detail"
const U_TENSION: StringName = &"tension"
const U_BOSS_FOCUS: StringName = &"boss_focus"
const U_OVERDRIVE_FOCUS: StringName = &"overdrive_focus"
const U_OVERDRIVE_URGENT: StringName = &"overdrive_urgent"
const U_WAVE_WARMTH: StringName = &"wave_warmth"
const U_SKILL_FLASH: StringName = &"skill_flash"
const U_SKILL_TINT: StringName = &"skill_tint"
const U_SKILL_ORIGIN: StringName = &"skill_origin"
const U_SKILL_RADIUS: StringName = &"skill_radius"
const U_BULLET_TIME: StringName = &"bullet_time"
const U_ANOMALY_TINT: StringName = &"anomaly_tint"
const U_ANOMALY_STRENGTH: StringName = &"anomaly_strength"
const U_ANOMALY_KIND: StringName = &"anomaly_kind"

var _leaf_uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
var _leaf_quad := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _leaf_col := PackedColorArray([Color.WHITE])
var _snow_glint := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var elapsed := 0.0
var _chapter := -1
var _paint_high := ShaderMaterial.new()
var _paint_lite := ShaderMaterial.new()
var _paint: ShaderMaterial = null
var _active_quality := -1
var _cache_ready := false
var _last_viewport_size := Vector2(-1.0, -1.0)
var _last_field := Vector4(NAN, NAN, NAN, NAN)
var _last_tile_span := -1.0
var _last_elapsed := -1.0
var _last_high_detail := false
var _last_tension := -1.0
var _last_boss_focus := -1.0
var _last_overdrive_focus := -1.0
var _last_overdrive_urgent := -1.0
var _last_wave_warmth := -1.0
var _last_skill_flash := -1.0
var _last_skill_tint := Vector3(-1.0, -1.0, -1.0)
var _last_skill_origin := Vector2(NAN, NAN)
var _last_skill_radius := -1.0
var _last_bullet_time := -1.0
var _last_anomaly_tint := Vector3(-1.0, -1.0, -1.0)
var _last_anomaly_strength := -1.0
var _last_anomaly_kind := -1
var _tension := 0.0
var _boss_focus := 0.0
var _overdrive_focus := 0.0
var _overdrive_urgent := 0.0
var _wave_warmth := 0.0
var _skill_flash := 0.0
var _skill_tint := Color(0.45, 0.88, 1.0)
var _skill_origin := Vector2.ZERO
var _skill_radius := 0.0
var _bullet_time := 0.0
var _anomaly_strength := 0.0
var _anomaly_tint := Color(0.0, 0.0, 0.0)
var _anomaly_id := ""

func _init() -> void:
	name = "BiomeField"
	show_behind_parent = true
	centered = false
	visible = false
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_paint_high.shader = FIELD
	_paint_lite.shader = FIELD_LITE
	_paint = _paint_lite
	material = _paint

func place_tile(tile: Texture2D, view: Rect2, viewport_size: Vector2, span: float,
		ink: Color, chapter: int, quality: int) -> bool:
	visible = quality > 0 and tile != null
	if not visible:
		return false
	var is_high: bool = quality == 2
	if _active_quality != quality:
		_active_quality = quality
		_paint = _paint_high if is_high else _paint_lite
		material = _paint
		_cache_ready = false
		_chapter = -1
	var tex_changed: bool = texture != tile
	if tex_changed:
		texture = tile
	if self_modulate != ink:
		self_modulate = ink
	if tex_changed or viewport_size != _last_viewport_size:
		_last_viewport_size = viewport_size
		scale = viewport_size / tile.get_size()
	if not _cache_ready or _chapter != chapter:
		_chapter = chapter
		_paint.set_shader_parameter(U_CHAPTER, chapter)
	var new_field := Vector4(view.position.x, view.position.y, view.size.x, view.size.y)
	if not _cache_ready or new_field != _last_field:
		_last_field = new_field
		_paint.set_shader_parameter(U_FIELD, new_field)
	if not _cache_ready or span != _last_tile_span:
		_last_tile_span = span
		_paint.set_shader_parameter(U_TILE_SPAN, span)
	if not _cache_ready or elapsed != _last_elapsed:
		_last_elapsed = elapsed
		_paint.set_shader_parameter(U_ELAPSED, elapsed)
	if is_high and (not _cache_ready or is_high != _last_high_detail):
		_last_high_detail = is_high
		_paint.set_shader_parameter(U_HIGH_DETAIL, is_high)
	if not _cache_ready or _tension != _last_tension:
		_last_tension = _tension
		_paint.set_shader_parameter(U_TENSION, _tension)
	var bf: float = _boss_focus * (1.0 if is_high else 0.65)
	if not _cache_ready or bf != _last_boss_focus:
		_last_boss_focus = bf
		_paint.set_shader_parameter(U_BOSS_FOCUS, bf)
	var odf: float = _overdrive_focus * (1.0 if is_high else 0.60)
	if not _cache_ready or odf != _last_overdrive_focus:
		_last_overdrive_focus = odf
		_paint.set_shader_parameter(U_OVERDRIVE_FOCUS, odf)
	if not _cache_ready or _overdrive_urgent != _last_overdrive_urgent:
		_last_overdrive_urgent = _overdrive_urgent
		_paint.set_shader_parameter(U_OVERDRIVE_URGENT, _overdrive_urgent)
	var ww: float = _wave_warmth * (1.0 if is_high else 0.60)
	if not _cache_ready or ww != _last_wave_warmth:
		_last_wave_warmth = ww
		_paint.set_shader_parameter(U_WAVE_WARMTH, ww)
	var sf: float = _skill_flash * (1.0 if is_high else 0.65)
	if not _cache_ready or sf != _last_skill_flash:
		_last_skill_flash = sf
		_paint.set_shader_parameter(U_SKILL_FLASH, sf)
	var st_vec := Vector3(_skill_tint.r, _skill_tint.g, _skill_tint.b)
	if not _cache_ready or st_vec != _last_skill_tint:
		_last_skill_tint = st_vec
		_paint.set_shader_parameter(U_SKILL_TINT, st_vec)
	if not _cache_ready or _skill_origin != _last_skill_origin:
		_last_skill_origin = _skill_origin
		_paint.set_shader_parameter(U_SKILL_ORIGIN, _skill_origin)
	if not _cache_ready or _skill_radius != _last_skill_radius:
		_last_skill_radius = _skill_radius
		_paint.set_shader_parameter(U_SKILL_RADIUS, _skill_radius)
	if not _cache_ready or _bullet_time != _last_bullet_time:
		_last_bullet_time = _bullet_time
		_paint.set_shader_parameter(U_BULLET_TIME, _bullet_time)
	var at_vec := Vector3(_anomaly_tint.r, _anomaly_tint.g, _anomaly_tint.b)
	if not _cache_ready or at_vec != _last_anomaly_tint:
		_last_anomaly_tint = at_vec
		_paint.set_shader_parameter(U_ANOMALY_TINT, at_vec)
	if not _cache_ready or _anomaly_strength != _last_anomaly_strength:
		_last_anomaly_strength = _anomaly_strength
		_paint.set_shader_parameter(U_ANOMALY_STRENGTH, _anomaly_strength)
	if is_high:
		var a_kind: int = 1 if _anomaly_id == "blood" else (2 if _anomaly_id == "rift" else (3 if _anomaly_id == "soul" else 0))
		if not _cache_ready or a_kind != _last_anomaly_kind:
			_last_anomaly_kind = a_kind
			_paint.set_shader_parameter(U_ANOMALY_KIND, a_kind)
	_cache_ready = true
	return true

func step_atmosphere(dt: float, target_tension: float, anomaly_id: String = "", boss_active: bool = false, overdrive_rem: float = 0.0, bullet_time: bool = false) -> void:
	_tension = move_toward(_tension, clampf(target_tension, 0.0, 1.0), dt * 0.85)
	_boss_focus = move_toward(_boss_focus, 1.0 if boss_active else 0.0, dt * 1.15)
	_overdrive_focus = move_toward(_overdrive_focus, 1.0 if overdrive_rem > 0.0 else 0.0, dt * 1.65)
	_overdrive_urgent = move_toward(_overdrive_urgent, 1.0 if (overdrive_rem > 0.0 and overdrive_rem <= 3.5) else 0.0, dt * 3.0)
	_wave_warmth = move_toward(_wave_warmth, 0.0, dt * 0.58)
	_skill_flash = move_toward(_skill_flash, 0.0, dt * 2.4)
	_bullet_time = move_toward(_bullet_time, 1.0 if bullet_time else 0.0, dt * 6.0)
	var target_a := 1.0 if anomaly_id != "" else 0.0
	_anomaly_strength = move_toward(_anomaly_strength, target_a, dt * 0.65)
	if anomaly_id != "":
		_anomaly_id = anomaly_id
		var goal_col := Color(0.88, 0.16, 0.22) if anomaly_id == "blood" else (Color(0.28, 0.76, 1.0) if anomaly_id == "rift" else Color(0.70, 0.34, 0.98))
		_anomaly_tint = _anomaly_tint.lerp(goal_col, clampf(dt * 3.0, 0.0, 1.0))

func pulse_wave_warmth(strength: float = 0.72) -> void:
	_wave_warmth = maxf(_wave_warmth, clampf(strength, 0.0, 1.0))

func pulse_skill_flash(col: Color, strength: float = 0.70, world_pos: Vector2 = Vector2.ZERO, world_radius: float = 0.0) -> void:
	_skill_tint = col
	_skill_flash = maxf(_skill_flash, clampf(strength, 0.0, 1.0))
	_skill_origin = world_pos
	_skill_radius = world_radius

# Draw sparse folded leaves in the existing world transform, before roads,
# pedestals or actors. A fixed sequence means no use of the battle RNG.
func draw_leaves(surface: CanvasItem, view: Rect2, quality: int) -> void:
	var reach := view.grow(15.0)
	var span_w: float = maxf(640.0, view.size.x)
	var span_h: float = maxf(360.0, view.size.y)
	for i in (17 if quality == 2 else 8):
		var near_p: bool = (i % 2 == 0)
		var p_k: float = 1.14 if near_p else 0.86
		var seed_angle := float(i) * 2.39996
		var cycle := fposmod(elapsed * (0.097 + 0.009 * (i % 4)) * (1.12 if near_p else 0.88) + i * 0.618, 1.0)
		var sway := sin(seed_angle + cycle * TAU * 1.6) * (1.0 + 0.30 * _tension + 0.24 * _boss_focus)
		var center := Vector2(
			view.position.x + fposmod(float(i * 439) - view.position.x * p_k + 72.0 * cycle + 23.0 * sway, span_w),
			view.position.y + fposmod(float(i * 169) - view.position.y * p_k + cycle * span_h * 0.72 + 6.0 * sway, span_h)
		)
		if not reach.has_point(center):
			continue
		var tip := Vector2.from_angle(sway * 0.88 + 0.45) * (8.0 + i % 4)
		var rib := tip.orthogonal() * (0.46 + 0.17 * sin(seed_angle + cycle * TAU * 2.5))
		var fade := smoothstep(0.0, 0.16, minf(cycle, 1.0 - cycle))
		surface.draw_circle(center + Vector2(6.0, 12.0), (5.0 + float(i % 3)) * 0.72, Color(0.11, 0.08, 0.04, 0.14 * fade))
		_leaf_col[0] = Color(1.0, 0.85, 0.60, 0.85 * fade) if i % 3 == 0 else Color(1, 1, 1, 0.84 * fade)
		_leaf_quad[0] = center - tip - rib
		_leaf_quad[1] = center + tip - rib
		_leaf_quad[2] = center + tip + rib
		_leaf_quad[3] = center - tip + rib
		surface.draw_polygon(_leaf_quad, _leaf_col, _leaf_uv, LEAF)
	if quality == 2:
		for m in 8:
			var m_near: bool = (m % 2 == 0)
			var m_pk: float = 1.14 if m_near else 0.86
			var m_seed := float(m) * 2.39996 + 1.1
			var m_cyc := fposmod(elapsed * (0.062 + 0.008 * float(m % 3)) * (1.16 if m_near else 0.84) + float(m) * 0.37, 1.0)
			var m_pos := Vector2(
				view.position.x + fposmod(float(m * 313) - view.position.x * m_pk + 34.0 * m_cyc + 16.0 * sin(m_seed + m_cyc * TAU), span_w),
				view.position.y + fposmod(float(m * 211) - view.position.y * m_pk + (1.0 - m_cyc) * span_h * 0.68, span_h)
			)
			if not reach.has_point(m_pos):
				continue
			var m_fade := smoothstep(0.0, 0.22, minf(m_cyc, 1.0 - m_cyc)) * (0.82 + 0.18 * sin(elapsed * (2.6 + 1.1 * _boss_focus) + m_seed))
			var mr: float = (1.6 if m_near else 1.1) * (1.0 + 0.16 * _boss_focus)
			if m_near:
				surface.draw_circle(m_pos + Vector2(0.0, 10.0), mr * 1.15, Color(0.14, 0.10, 0.04, 0.12 * m_fade))
			surface.draw_circle(m_pos, mr * 2.5, Color(1.0, 0.92, 0.52, minf(0.32, (0.16 if m_near else 0.10) * m_fade * (1.0 + 0.40 * _boss_focus))))
			surface.draw_circle(m_pos, mr, Color(1.0, 0.97, 0.78, minf(0.86, (0.68 if m_near else 0.44) * m_fade * (1.0 + 0.22 * _boss_focus))))
		for bi in 3:
			var b_cyc := fposmod(elapsed * (0.11 + float(bi) * 0.018) + float(bi) * 0.33, 1.0)
			var bf := smoothstep(0.0, 0.22, minf(b_cyc, 1.0 - b_cyc))
			var bx := view.position.x + fposmod(float(bi * 467) - view.position.x * 1.08 + b_cyc * span_w * 0.65, span_w)
			var by := view.position.y + fposmod(float(bi * 271) - view.position.y * 0.94 + sin(elapsed * 0.7 + float(bi) * 2.1) * 28.0, span_h)
			var bp0 := Vector2(bx, by)
			if not reach.has_point(bp0):
				continue
			var b_dir := Vector2(46.0 + float(bi % 2) * 14.0, 8.0 + sin(elapsed * 1.2 + float(bi)) * 5.0)
			var b_gain: float = 1.0 + 0.35 * _boss_focus
			surface.draw_line(bp0 + Vector2(4.0, 9.0), bp0 + b_dir + Vector2(4.0, 9.0), Color(0.14, 0.10, 0.04, 0.09 * bf * b_gain), 2.2, true)
			surface.draw_line(bp0, bp0 + b_dir, Color(1.0, 0.96, 0.82, minf(0.28, 0.18 * bf * b_gain)), 1.6, true)
		for di in 4:
			var d_tw := 0.5 + 0.5 * sin(elapsed * (1.8 + float(di) * 0.31) + float(di) * 2.1)
			var d_fade := pow(d_tw, 3.0)
			if d_fade < 0.08:
				continue
			var d_pos := Vector2(
				view.position.x + fposmod(float(di * 389 + 73) - view.position.x, span_w),
				view.position.y + fposmod(float(di * 241 + 59) - view.position.y, span_h)
			)
			if not reach.has_point(d_pos):
				continue
			var dr: float = 2.6 + 1.4 * d_fade
			_snow_glint[0] = d_pos + Vector2(0.0, -dr)
			_snow_glint[1] = d_pos + Vector2(dr * 0.72, 0.0)
			_snow_glint[2] = d_pos + Vector2(0.0, dr)
			_snow_glint[3] = d_pos + Vector2(-dr * 0.72, 0.0)
			surface.draw_colored_polygon(_snow_glint, Color(1.0, 0.98, 0.78, 0.44 * d_fade))

func draw_ambient(surface: CanvasItem, view: Rect2, chapter: int, quality: int) -> void:
	if quality <= 0:
		return
	var reach := view.grow(18.0)
	var span_w: float = maxf(640.0, view.size.x)
	var span_h: float = maxf(360.0, view.size.y)
	if chapter == 0:
		draw_leaves(surface, view, quality)
	elif chapter == 1:
		for i in (16 if quality == 2 else 8):
			var near_plane: bool = (i % 2 == 0)
			var seed_a := float(i) * 2.39996
			var spd_mul: float = 1.24 if near_plane else 0.78
			var cycle := fposmod(elapsed * (0.085 + 0.011 * (i % 4)) * spd_mul + i * 0.618, 1.0)
			var drift := sin(seed_a + cycle * TAU * 1.2) * (1.0 + 0.42 * _tension + 0.28 * _boss_focus)
			var s_pk: float = 1.14 if near_plane else 0.86
			var p := Vector2(view.position.x + fposmod(float(i * 421) - view.position.x * s_pk + cycle * (112.0 if near_plane else 72.0) + drift * (24.0 if near_plane else 15.0), span_w),
				view.position.y + fposmod(float(i * 193) - view.position.y * s_pk + cycle * span_h, span_h))
			if not reach.has_point(p):
				continue
			var fade := smoothstep(0.0, 0.18, minf(cycle, 1.0 - cycle))
			var r := (2.6 + float(i % 3) * 0.8) if near_plane else (1.5 + float(i % 2) * 0.55)
			if quality == 2 and near_plane:
				surface.draw_circle(p + Vector2(5.0, 11.0), r * 0.92, Color(0.08, 0.18, 0.30, 0.13 * fade))
			surface.draw_circle(p, r, Color(0.86, 0.96, 1.0, (0.60 if near_plane else 0.36) * fade))
			if quality == 2 and near_plane and (i % 4 == 0):
				var sr := r * 1.65
				_snow_glint[0] = p + Vector2(0.0, -sr)
				_snow_glint[1] = p + Vector2(sr * 0.65, 0.0)
				_snow_glint[2] = p + Vector2(0.0, sr)
				_snow_glint[3] = p + Vector2(-sr * 0.65, 0.0)
				surface.draw_colored_polygon(_snow_glint, Color(0.96, 1.0, 1.0, 0.48 * fade))
		if quality == 2:
			for wi in 4:
				var wc: float = fposmod(elapsed * (0.20 + 0.03 * float(wi)) + float(wi) * 0.27, 1.0)
				var wx: float = view.position.x + fposmod(float(wi * 317) + wc * span_w * 1.15, span_w)
				var wy: float = view.position.y + span_h * (0.18 + 0.21 * float(wi)) + sin(elapsed * 1.4 + float(wi) * 1.9) * 12.0
				var wp: Vector2 = Vector2(wx, wy)
				if not reach.has_point(wp):
					continue
				var wf: float = smoothstep(0.0, 0.22, minf(wc, 1.0 - wc))
				var wlen: float = 42.0 + float(wi % 2) * 22.0
				surface.draw_line(wp + Vector2(4.0, 9.0), wp + Vector2(wlen + 4.0, 13.5 + float(wi % 2) * 2.0), Color(0.14, 0.26, 0.42, 0.11 * wf), 2.4, true)
				surface.draw_line(wp, wp + Vector2(wlen, 4.5 + float(wi % 2) * 2.0), Color(0.90, 0.97, 1.0, 0.20 * wf), 1.8, true)
			for ai in 6:
				var ac: float = fposmod(elapsed * (0.075 + 0.014 * float(ai % 3)) + float(ai) * 0.317, 1.0)
				var ax: float = view.position.x + fposmod(float(ai * 431) - view.position.x * 0.92 + sin(elapsed * 0.9 + float(ai) * 1.7) * 24.0, span_w)
				var ay: float = view.position.y + fposmod(float(ai * 257) - view.position.y * 0.92 - ac * span_h * 0.45, span_h)
				var ap: Vector2 = Vector2(ax, ay)
				if not reach.has_point(ap):
					continue
				var af: float = smoothstep(0.0, 0.28, minf(ac, 1.0 - ac)) * (0.58 + 0.42 * sin(elapsed * (2.8 + 0.9 * _boss_focus) + float(ai) * 2.1))
				var ar: float = (3.2 + float(ai % 2) * 1.3) * (1.0 + 0.18 * _boss_focus)
				_snow_glint[0] = ap + Vector2(0.0, -ar)
				_snow_glint[1] = ap + Vector2(ar * 0.65, 0.0)
				_snow_glint[2] = ap + Vector2(0.0, ar)
				_snow_glint[3] = ap + Vector2(-ar * 0.65, 0.0)
				var a_boost: float = 1.0 + 0.45 * _boss_focus
				var aur_c: Color = Color(0.46, 0.96, 0.88, minf(0.52, 0.24 * af * a_boost)) if (ai % 2 == 0) else Color(0.62, 0.88, 1.0, minf(0.48, 0.22 * af * a_boost))
				surface.draw_colored_polygon(_snow_glint, aur_c)
			for fi in 4:
				var f_tw: float = 0.5 + 0.5 * sin(elapsed * (2.0 + float(fi) * 0.37) + float(fi) * 2.4)
				var f_fade: float = pow(f_tw, 3.0)
				if f_fade < 0.08:
					continue
				var f_pos := Vector2(
					view.position.x + fposmod(float(fi * 401 + 61) - view.position.x, span_w),
					view.position.y + fposmod(float(fi * 263 + 47) - view.position.y, span_h)
				)
				if not reach.has_point(f_pos):
					continue
				var fr: float = (2.5 + 1.5 * f_fade) * (1.0 + 0.18 * _boss_focus)
				_snow_glint[0] = f_pos + Vector2(0.0, -fr)
				_snow_glint[1] = f_pos + Vector2(fr * 0.68, 0.0)
				_snow_glint[2] = f_pos + Vector2(0.0, fr)
				_snow_glint[3] = f_pos + Vector2(-fr * 0.68, 0.0)
				surface.draw_colored_polygon(_snow_glint, Color(0.84, 0.98, 1.0, minf(0.56, 0.42 * f_fade * (1.0 + 0.30 * _boss_focus))))
	else:
		for i in (16 if quality == 2 else 7):
			var e_near: bool = (i % 2 == 0)
			var e_pk: float = 1.14 if e_near else 0.86
			var seed_a := float(i) * 2.39996
			var cycle := fposmod(elapsed * (0.14 + 0.018 * (i % 4)) * (1.18 if e_near else 0.82) + i * 0.618, 1.0)
			var sway := sin(seed_a + cycle * TAU * 1.8) * (1.0 + 0.38 * _tension + 0.32 * _boss_focus)
			var p := Vector2(view.position.x + fposmod(float(i * 389) - view.position.x * e_pk + sway * (22.0 if e_near else 13.0), span_w),
				view.position.y + span_h - fposmod(float(i * 173) + view.position.y * e_pk + cycle * span_h * 0.9, span_h))
			if not reach.has_point(p):
				continue
			var fade := smoothstep(0.0, 0.22, minf(cycle, 1.0 - cycle))
			var r := (2.2 + float(i % 3) * 0.75) if e_near else (1.4 + float(i % 2) * 0.5)
			if quality == 2 and cycle < 0.35:
				var g_al: float = (1.0 - cycle / 0.35) * (0.20 if e_near else 0.12) * fade * (1.0 + 0.45 * _boss_focus)
				surface.draw_circle(p + Vector2(0.0, 10.0), r * (2.6 + 0.45 * _boss_focus), Color(1.0, 0.38, 0.08, minf(0.34, g_al)))
			surface.draw_line(p, p + Vector2(-sway * 2.2, 7.5 + r * 1.4), Color(1.0, 0.52, 0.14, (0.40 if e_near else 0.24) * fade), 1.4, true)
			surface.draw_circle(p, r * 1.9, Color(1.0, 0.45, 0.12, (0.24 if e_near else 0.15) * fade))
			surface.draw_circle(p, r, Color(1.0, 0.86, 0.42, (0.84 if e_near else 0.56) * fade))
		if quality == 2:
			for ai in 6:
				var a_near: bool = (ai % 2 == 0)
				var a_pk: float = 1.14 if a_near else 0.86
				var ac: float = fposmod(elapsed * (0.11 + 0.02 * float(ai % 4)) + float(ai) * 0.21, 1.0)
				var ax: float = view.position.x + fposmod(float(ai * 271) - view.position.x * a_pk + ac * span_w * 0.85, span_w)
				var ay: float = view.position.y + fposmod(float(ai * 157) - view.position.y * a_pk + ac * span_h * 0.65 + sin(elapsed * 1.1 + float(ai) * 2.1) * 14.0, span_h)
				var ap: Vector2 = Vector2(ax, ay)
				if not reach.has_point(ap):
					continue
				var af: float = smoothstep(0.0, 0.22, minf(ac, 1.0 - ac))
				var ar: float = (3.6 if a_near else 2.6) + float(ai % 2) * 0.8
				if a_near:
					surface.draw_circle(ap + Vector2(5.0, 11.0), ar * 0.95, Color(0.08, 0.03, 0.04, 0.14 * af))
				_snow_glint[0] = ap + Vector2(0.0, -ar * 0.85)
				_snow_glint[1] = ap + Vector2(ar * 1.1, 0.0)
				_snow_glint[2] = ap + Vector2(0.0, ar * 0.75)
				_snow_glint[3] = ap + Vector2(-ar * 0.9, 0.0)
				surface.draw_colored_polygon(_snow_glint, Color(0.16, 0.11, 0.14, (0.46 if a_near else 0.34) * af))
				surface.draw_circle(ap + Vector2(ar * 0.5, -0.5), 1.0 + 0.35 * _boss_focus, Color(1.0, 0.56, 0.18, minf(0.72, 0.45 * af * (1.0 + 0.42 * _boss_focus))))
			for hi in 4:
				var hc: float = fposmod(elapsed * (0.09 + 0.018 * float(hi)) + float(hi) * 0.25, 1.0)
				var hx: float = view.position.x + fposmod(float(hi * 313 + 97) + sin(elapsed * 1.6 + float(hi) * 2.1) * 18.0, span_w)
				var hy: float = view.end.y - hc * span_h
				var hp: Vector2 = Vector2(hx, hy)
				if not reach.has_point(hp):
					continue
				var hf: float = smoothstep(0.0, 0.24, minf(hc, 1.0 - hc))
				var sway_dx: float = sin(elapsed * (2.1 + 0.65 * _boss_focus) + float(hi) * 1.9) * (10.0 + 3.5 * _boss_focus)
				var h_tail: Vector2 = hp + Vector2(sway_dx, (26.0 + float(hi % 2) * 10.0) * (1.0 + 0.20 * _boss_focus))
				surface.draw_line(hp, h_tail, Color(0.24, 0.12, 0.10, 0.16 * hf * (1.0 + 0.25 * _boss_focus)), 3.2, true)
				surface.draw_line(hp, h_tail, Color(1.0, 0.54, 0.16, minf(0.32, 0.18 * hf * (1.0 + 0.50 * _boss_focus))), 1.2 + 0.35 * _boss_focus, true)
			for gi in 4:
				var g_tw: float = 0.5 + 0.5 * sin(elapsed * (1.9 + float(gi) * 0.33) + float(gi) * 1.9)
				var g_fade: float = pow(g_tw, 3.0)
				if g_fade < 0.08:
					continue
				var g_pos := Vector2(
					view.position.x + fposmod(float(gi * 373 + 83) - view.position.x, span_w),
					view.position.y + fposmod(float(gi * 229 + 53) - view.position.y, span_h)
				)
				if not reach.has_point(g_pos):
					continue
				var gr: float = (2.4 + 1.4 * g_fade) * (1.0 + 0.22 * _boss_focus)
				_snow_glint[0] = g_pos + Vector2(0.0, -gr)
				_snow_glint[1] = g_pos + Vector2(gr * 0.72, 0.0)
				_snow_glint[2] = g_pos + Vector2(0.0, gr)
				_snow_glint[3] = g_pos + Vector2(-gr * 0.72, 0.0)
				surface.draw_colored_polygon(_snow_glint, Color(1.0, 0.80, 0.34, minf(0.58, 0.44 * g_fade * (1.0 + 0.35 * _boss_focus))))
	if _anomaly_strength > 0.1 and quality >= 1 and _anomaly_id != "":
		var mote_n: int = 6 if quality == 2 else 3
		for mi in mote_n:
			var mc: float = fposmod(elapsed * (0.18 + 0.025 * float(mi % 3)) + float(mi) * 0.173, 1.0)
			var mx: float = view.position.x + fposmod(float(mi * 353) + sin(elapsed * 1.5 + float(mi) * 1.7) * 26.0, span_w)
			var my: float = view.position.y + span_h - fposmod(float(mi * 191) + mc * span_h * 0.95, span_h)
			var mp: Vector2 = Vector2(mx, my)
			if not reach.has_point(mp):
				continue
			var mf: float = smoothstep(0.0, 0.20, minf(mc, 1.0 - mc)) * _anomaly_strength
			if quality == 2:
				surface.draw_circle(mp + Vector2(4.0, 10.0), 3.0, Color(0.08, 0.05, 0.07, 0.14 * mf))
			if _anomaly_id == "blood":
				surface.draw_circle(mp, 4.0, Color(0.18, 0.04, 0.06, 0.50 * mf))
				surface.draw_circle(mp, 3.0, Color(0.92, 0.16, 0.24, 0.58 * mf))
				surface.draw_circle(mp + Vector2(0.0, 4.5), 1.8, Color(0.68, 0.08, 0.14, 0.42 * mf))
			elif _anomaly_id == "rift":
				var dr_o: float = 5.2
				_snow_glint[0] = mp + Vector2(0.0, -dr_o)
				_snow_glint[1] = mp + Vector2(dr_o * 0.72, 0.0)
				_snow_glint[2] = mp + Vector2(0.0, dr_o)
				_snow_glint[3] = mp + Vector2(-dr_o * 0.72, 0.0)
				surface.draw_colored_polygon(_snow_glint, Color(0.06, 0.16, 0.26, 0.52 * mf))
				var dr: float = 4.0
				_snow_glint[0] = mp + Vector2(0.0, -dr)
				_snow_glint[1] = mp + Vector2(dr * 0.72, 0.0)
				_snow_glint[2] = mp + Vector2(0.0, dr)
				_snow_glint[3] = mp + Vector2(-dr * 0.72, 0.0)
				surface.draw_colored_polygon(_snow_glint, Color(0.36, 0.88, 1.0, 0.60 * mf))
			else:
				surface.draw_circle(mp, 4.8, Color(0.14, 0.04, 0.22, 0.44 * mf))
				surface.draw_circle(mp, 3.6, Color(0.72, 0.34, 1.0, 0.30 * mf))
				surface.draw_circle(mp, 2.2, Color(0.94, 0.74, 1.0, 0.68 * mf))
	if _overdrive_focus > 0.08 and quality >= 1:
		var od_n: int = 8 if quality == 2 else 4
		var od_spd_m: float = 1.6 if _overdrive_urgent > 0.2 else 1.0
		for oi in od_n:
			var oc: float = fposmod(elapsed * (0.22 + 0.03 * float(oi % 3)) * od_spd_m + float(oi) * 0.147, 1.0)
			var ox: float = view.position.x + fposmod(float(oi * 331) + sin(elapsed * 2.0 + float(oi) * 1.9) * 20.0, span_w)
			var oy: float = view.position.y + span_h - fposmod(float(oi * 179) + oc * span_h * 0.92, span_h)
			var op: Vector2 = Vector2(ox, oy)
			if not reach.has_point(op):
				continue
			var ofade: float = smoothstep(0.0, 0.18, minf(oc, 1.0 - oc)) * _overdrive_focus
			var orad: float = 3.8 if (oi % 2 == 0) else 2.8
			var od_c: Color = Color(1.0, 0.90, 0.42, 0.76 * ofade) if (oi % 2 == 0) else Color(0.36, 0.92, 1.0, 0.74 * ofade)
			if quality == 2:
				surface.draw_line(op, op + Vector2(0.0, 8.5 + 3.5 * _overdrive_urgent), Color(od_c.r, od_c.g, od_c.b, 0.32 * ofade), 1.3, true)
			var orad_o: float = orad + 1.2
			_snow_glint[0] = op + Vector2(0.0, -orad_o)
			_snow_glint[1] = op + Vector2(orad_o * 0.72, 0.0)
			_snow_glint[2] = op + Vector2(0.0, orad_o)
			_snow_glint[3] = op + Vector2(-orad_o * 0.72, 0.0)
			surface.draw_colored_polygon(_snow_glint, Color(0.10, 0.08, 0.14, 0.62 * ofade))
			_snow_glint[0] = op + Vector2(0.0, -orad)
			_snow_glint[1] = op + Vector2(orad * 0.72, 0.0)
			_snow_glint[2] = op + Vector2(0.0, orad)
			_snow_glint[3] = op + Vector2(-orad * 0.72, 0.0)
			surface.draw_colored_polygon(_snow_glint, od_c)
	if _wave_warmth > 0.06 and quality >= 1:
		var wm_cnt: int = 5 if quality == 2 else 3
		for wi in range(wm_cnt):
			var wc: float = fposmod(elapsed * 0.42 + float(wi) * 0.217, 1.0)
			var wx: float = view.position.x + view.size.x * (0.14 + float(wi) * 0.18 + sin(elapsed * 1.1 + float(wi) * 1.9) * 0.025)
			var wy: float = view.position.y + view.size.y * (0.86 - wc * 0.62)
			var wp: Vector2 = Vector2(wx, wy)
			var wfade: float = smoothstep(0.0, 0.22, minf(wc, 1.0 - wc)) * _wave_warmth
			var wrad: float = 3.4 if (wi % 2 == 0) else 2.6
			var wrad_o: float = wrad + 1.1
			_snow_glint[0] = wp + Vector2(0.0, -wrad_o)
			_snow_glint[1] = wp + Vector2(wrad_o * 0.72, 0.0)
			_snow_glint[2] = wp + Vector2(0.0, wrad_o)
			_snow_glint[3] = wp + Vector2(-wrad_o * 0.72, 0.0)
			surface.draw_colored_polygon(_snow_glint, Color(0.18, 0.10, 0.02, 0.56 * wfade))
			_snow_glint[0] = wp + Vector2(0.0, -wrad)
			_snow_glint[1] = wp + Vector2(wrad * 0.72, 0.0)
			_snow_glint[2] = wp + Vector2(0.0, wrad)
			_snow_glint[3] = wp + Vector2(-wrad * 0.72, 0.0)
			surface.draw_colored_polygon(_snow_glint, Color(1.0, 0.94, 0.56, 0.82 * wfade))

# Paper light, tension vignette, and anomaly vignette are merged directly into
# biome_field.gdshader / biome_field_lite.gdshader to eliminate 3 fullscreen
# translucent overdraw passes. Signature kept for backward compatibility.
func draw_paper_light(_surface: CanvasItem, _view_size: Vector2, _chapter: int, _quality: int) -> void:
	return
