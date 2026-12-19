class_name AstrolabeChargeButton
extends Button

const UITheme = preload("res://scripts/ui_theme.gd")

# Icon themes: "xp" (Arcane XP Sage), "bounty" (Bounty King), "vault_start", "vault_settle"
var icon_kind: String = "xp"
# Visual state: "ready", "cd", "idle", "locked"
var visual_state: String = "idle"
var charges: int = 0
var max_charges: int = 3
var cd_rem: float = 0.0
var cd_max: float = 40.0
var charge_ratio: float = 0.0
var pill_text: String = ""
var center_text: String = ""
var corner_cd_text: String = ""
var cost_text: String = ""
var cost_affordable: bool = true

var _hovered: bool = false
var _pressed_fx: bool = false


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	text = ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_sb := StyleBoxEmpty.new()
	add_theme_stylebox_override("normal", empty_sb)
	add_theme_stylebox_override("hover", empty_sb)
	add_theme_stylebox_override("pressed", empty_sb)
	add_theme_stylebox_override("disabled", empty_sb)
	add_theme_stylebox_override("focus", empty_sb)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)


func _on_mouse_entered() -> void:
	_hovered = true
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	_pressed_fx = false
	queue_redraw()


func _on_button_down() -> void:
	if not disabled:
		_pressed_fx = true
		queue_redraw()


func _on_button_up() -> void:
	if _pressed_fx:
		_pressed_fx = false
		queue_redraw()


func set_charge_state(
	p_icon_kind: String,
	p_state: String,
	p_charges: int,
	p_max_charges: int,
	p_cd_rem: float,
	p_cd_max: float,
	p_charge_ratio: float,
	p_pill_text: String,
	p_center_text: String,
	p_corner_cd_text: String,
	p_cost_text: String,
	p_cost_affordable: bool,
	p_tooltip: String,
	p_disabled: bool
) -> void:
	var dirty: bool = (
		icon_kind != p_icon_kind
		or visual_state != p_state
		or charges != p_charges
		or max_charges != p_max_charges
		or absf(cd_rem - p_cd_rem) > 0.04
		or absf(cd_max - p_cd_max) > 0.04
		or absf(charge_ratio - p_charge_ratio) > 0.002
		or pill_text != p_pill_text
		or center_text != p_center_text
		or corner_cd_text != p_corner_cd_text
		or cost_text != p_cost_text
		or cost_affordable != p_cost_affordable
		or disabled != p_disabled
	)
	icon_kind = p_icon_kind
	visual_state = p_state
	charges = p_charges
	max_charges = maxi(1, p_max_charges)
	cd_rem = maxf(0.0, p_cd_rem)
	cd_max = maxf(0.01, p_cd_max)
	charge_ratio = clampf(p_charge_ratio, 0.0, 1.0)
	pill_text = p_pill_text
	center_text = p_center_text
	corner_cd_text = p_corner_cd_text
	cost_text = p_cost_text
	cost_affordable = p_cost_affordable
	if tooltip_text != p_tooltip:
		tooltip_text = p_tooltip
	if disabled != p_disabled:
		disabled = p_disabled
		if disabled:
			_pressed_fx = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	if dirty:
		queue_redraw()


func update_live_progress(p_cd_rem: float, p_cd_max: float, p_charge_ratio: float, pulse_active: bool) -> void:
	var clamped_r: float = clampf(p_charge_ratio, 0.0, 1.0)
	var changed: bool = (
		absf(charge_ratio - clamped_r) > 0.002
		or absf(cd_rem - p_cd_rem) > 0.04
		or absf(cd_max - p_cd_max) > 0.04
	)
	cd_rem = maxf(0.0, p_cd_rem)
	cd_max = maxf(0.01, p_cd_max)
	charge_ratio = clamped_r
	if changed or pulse_active:
		queue_redraw()


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x < 16.0 or sz.y < 16.0:
		return
	var is_ready: bool = (visual_state == "ready" and not disabled)
	var is_cd: bool = (visual_state == "cd")
	var is_locked: bool = (visual_state == "locked")
	var is_dim: bool = not is_ready
	var press_off: float = 1.4 if (_pressed_fx and not disabled) else 0.0

	var center: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.45 + press_off * 0.65)
	var outer_r: float = minf(sz.x * 0.405, sz.y * 0.39) - press_off
	var track_r: float = outer_r * 0.77
	var track_w: float = maxf(3.2, outer_r * 0.148)
	var inner_r: float = outer_r * 0.635
	var now_s: float = float(Time.get_ticks_msec()) * 0.001
	var pulse: float = 0.5 + 0.5 * sin(now_s * 5.2)

	# 1. Outer ready halo (classic astrolabe luminous aura)
	if is_ready:
		var halo_c: Color = _get_halo_color()
		draw_circle(center, outer_r + 5.2 + pulse * 2.2, Color(halo_c.r, halo_c.g, halo_c.b, 0.16 + pulse * 0.12))
		draw_circle(center, outer_r + 2.8 + pulse * 1.4, Color(halo_c.r, halo_c.g, halo_c.b, 0.24 + pulse * 0.16))
		draw_arc(center, outer_r + 3.2 + pulse * 1.1, 0.0, TAU, 40, Color(1.0, 0.94, 0.62, 0.34 + pulse * 0.28), 1.5, true)

	# 2. Ground drop shadow
	draw_circle(center + Vector2(0.0, 2.6), outer_r + 1.8, Color(0.02, 0.03, 0.06, 0.54))

	# 3. Ornate bronze-and-gold astrolabe bezel with 8 cardinal & diagonal studs
	var stroke_c: Color = Color(0.13, 0.09, 0.05, 0.96)
	var metal_base: Color = Color(0.76, 0.59, 0.32, 0.98) if not is_dim else Color(0.50, 0.41, 0.27, 0.96)
	var metal_hi: Color = Color(0.98, 0.86, 0.54, 0.95) if not is_dim else Color(0.72, 0.62, 0.44, 0.78)
	var metal_shade: Color = Color(0.45, 0.32, 0.15, 0.96) if not is_dim else Color(0.30, 0.24, 0.16, 0.96)

	# Cardinal diamond lugs (N, E, S, W) protruding from the medallion
	var lug_rx: float = maxf(3.2, outer_r * 0.15)
	var lug_ry: float = maxf(4.0, outer_r * 0.19)
	for ci in range(4):
		var ca: float = float(ci) * PI * 0.5 - PI * 0.5
		var dir: Vector2 = Vector2(cos(ca), sin(ca))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var base_p: Vector2 = center + dir * (outer_r - 1.0)
		var lug_pts := PackedVector2Array([
			base_p + dir * lug_ry,
			base_p + perp * lug_rx,
			base_p - dir * (lug_ry * 0.45),
			base_p - perp * lug_rx,
		])
		draw_colored_polygon(lug_pts, metal_base)
		var lug_outline := PackedVector2Array([lug_pts[0], lug_pts[1], lug_pts[2], lug_pts[3], lug_pts[0]])
		draw_polyline(lug_outline, stroke_c, 1.5, true)

	# Main outer bronze ring disc
	draw_circle(center, outer_r + 1.4, stroke_c)
	draw_circle(center, outer_r, metal_base)
	draw_arc(center, outer_r - 1.1, PI * 0.12, PI * 0.88, 24, metal_shade, 1.6, true)
	draw_arc(center, outer_r - 1.1, -PI * 0.86, -PI * 0.14, 24, metal_hi, 1.5, true)

	# 4 diagonal rivets + 4 cardinal gem studs on the bezel rim
	var stud_r: float = outer_r * 0.915
	for si in range(8):
		var sa: float = float(si) * PI * 0.25 - PI * 0.5
		var sp: Vector2 = center + Vector2(cos(sa), sin(sa)) * stud_r
		if si % 2 == 0:
			_draw_diamond(sp, maxf(1.9, outer_r * 0.075), maxf(1.9, outer_r * 0.075), metal_hi, stroke_c)
		else:
			draw_circle(sp, maxf(1.5, outer_r * 0.055), stroke_c)
			draw_circle(sp, maxf(1.0, outer_r * 0.036), metal_hi)

	if (_hovered or _pressed_fx) and not disabled:
		draw_arc(center, outer_r + 1.2, 0.0, TAU, 36, Color(1.0, 0.92, 0.56, 0.85), 1.8, true)

	# 4. Recessed dark charge progress track
	draw_circle(center, track_r + track_w * 0.5 + 1.4, stroke_c)
	draw_circle(center, track_r + track_w * 0.5 + 0.4, Color(0.08, 0.11, 0.18, 0.98))
	draw_arc(center, track_r, 0.0, TAU, 40, Color(0.14, 0.18, 0.27, 0.92), track_w, true)

	# 5. Inner disc background + hand-drawn emblem icon
	var soft_idle: bool = (is_dim and not is_cd and not is_locked and charges > 0)
	draw_circle(center, inner_r + 1.6, metal_shade)
	draw_circle(center, inner_r + 0.8, metal_hi if not is_dim else Color(0.62, 0.52, 0.34, 0.84))
	_draw_inner_disc_bg(center, inner_r, is_dim, soft_idle)
	_draw_emblem_icon(center, inner_r, is_dim and not soft_idle)

	# 6. Radial clockwise cooldown wedge overlay inside inner disc (Style 1 signature)
	if not is_locked and (is_cd or charges <= 0) and charge_ratio < 0.996:
		var shade_c := Color(0.05, 0.07, 0.12, 0.62)
		if charge_ratio <= 0.004:
			draw_circle(center, inner_r, shade_c)
		else:
			var start_a: float = -PI * 0.5
			var prog_a: float = start_a + TAU * charge_ratio
			var rem_span: float = TAU * (1.0 - charge_ratio)
			var steps: int = maxi(8, int(ceil(rem_span / TAU * 36.0)))
			var wedge := PackedVector2Array()
			wedge.append(center)
			for wi in range(steps + 1):
				var wa: float = prog_a + rem_span * (float(wi) / float(steps))
				wedge.append(center + Vector2(cos(wa), sin(wa)) * inner_r)
			if wedge.size() >= 3:
				draw_colored_polygon(wedge, shade_c)
			if charge_ratio > 0.015:
				var sweep_c: Color = _get_arc_tip_color()
				draw_line(center, center + Vector2(cos(prog_a), sin(prog_a)) * inner_r, Color(sweep_c.r, sweep_c.g, sweep_c.b, 0.72), 1.4, true)
				draw_line(center, center + Vector2(0.0, -inner_r), Color(sweep_c.r, sweep_c.g, sweep_c.b, 0.42), 1.1, true)

	# 7. Luminous perimeter charge progress arc + leading tip orb spark
	if not is_locked and charge_ratio > 0.005:
		_draw_charge_arc(center, track_r, track_w, charge_ratio, is_dim, pulse)

	# 8. Center bold countdown text ("8s" / "W3")
	var font: Font = I18n.main_font if I18n.main_font != null else ThemeDB.fallback_font
	if center_text != "" and font != null:
		var cfs: int = clampi(int(round(inner_r * 0.86)), 13, 18)
		var baseline_y: float = center.y + (font.get_ascent(cfs) - font.get_descent(cfs)) * 0.5
		var txt_col: Color = Color(0.86, 0.90, 0.96, 0.95) if is_locked else Color(1.0, 0.98, 0.90, 1.0)
		draw_string_outline(font, Vector2(0.0, baseline_y), center_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, cfs, 4, Color(0.08, 0.05, 0.03, 0.98))
		draw_string(font, Vector2(0.0, baseline_y), center_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, cfs, txt_col)

	# 9. Optional top-left deposit badge (for Bounty King, avoids clipping bottom label)
	if cost_text != "" and font != null:
		var cost_fs: int = 9 if sz.x < 70.0 else 10
		var cw: float = maxf(24.0, font.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_fs).x + 7.0)
		var ch: float = float(cost_fs) + 5.0
		var cost_r: Rect2 = Rect2(1.0, 1.0 + press_off * 0.5, cw, ch)
		var c_bg: Color = Color(0.11, 0.09, 0.07, 0.94) if cost_affordable else Color(0.32, 0.08, 0.08, 0.96)
		var c_rim: Color = Color(0.92, 0.74, 0.32, 0.95) if cost_affordable else Color(1.0, 0.42, 0.36, 0.98)
		var c_txt: Color = Color(1.0, 0.88, 0.44) if cost_affordable else Color(1.0, 0.68, 0.62)
		_draw_capsule(cost_r, c_bg, c_rim, stroke_c)
		var cost_by: float = cost_r.position.y + ch * 0.5 + (font.get_ascent(cost_fs) - font.get_descent(cost_fs)) * 0.5
		draw_string(font, Vector2(cost_r.position.x, cost_by), cost_text, HORIZONTAL_ALIGNMENT_CENTER, cw, cost_fs, c_txt)

	# 10. Optional top-right mini next-charge countdown badge (when charges > 0 & still charging)
	if corner_cd_text != "" and font != null:
		var cd_fs: int = 9 if sz.x < 70.0 else 10
		var cdw: float = maxf(22.0, font.get_string_size(corner_cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, cd_fs).x + 7.0)
		var cdh: float = float(cd_fs) + 5.0
		var cd_r: Rect2 = Rect2(sz.x - cdw - 1.0, 1.0 + press_off * 0.5, cdw, cdh)
		var cd_rim: Color = Color(0.46, 0.88, 1.0, 0.94) if icon_kind == "xp" else Color(1.0, 0.78, 0.30, 0.94)
		_draw_capsule(cd_r, Color(0.07, 0.10, 0.16, 0.95), cd_rim, stroke_c)
		var cd_by: float = cd_r.position.y + cdh * 0.5 + (font.get_ascent(cd_fs) - font.get_descent(cd_fs)) * 0.5
		draw_string(font, Vector2(cd_r.position.x, cd_by), corner_cd_text, HORIZONTAL_ALIGNMENT_CENTER, cdw, cd_fs, Color(0.94, 0.97, 1.0))

	# 11. Bottom dark pill nameplate ("魔灵 1/3" / "赏金 1/3")
	if pill_text != "" and font != null:
		var pfs: int = 11 if sz.x >= 72.0 else 10
		var tw: float = font.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x
		if tw > sz.x - 10.0:
			pfs = 9
			tw = font.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x
		var pill_w: float = clampf(tw + 12.0, sz.x * 0.72, sz.x - 2.0)
		var pill_h: float = float(pfs) + 7.0
		var pill_y: float = sz.y - pill_h - 1.0 + press_off * 0.4
		var pill_r: Rect2 = Rect2(center.x - pill_w * 0.5, pill_y, pill_w, pill_h)
		var pill_bg: Color = Color(0.09, 0.11, 0.16, 0.97) if not is_dim else Color(0.08, 0.10, 0.14, 0.93)
		var pill_rim: Color = metal_hi if is_ready else Color(0.56, 0.48, 0.34, 0.86)
		var pill_txt_c: Color = Color(1.0, 0.98, 0.92) if is_ready else Color(0.80, 0.83, 0.88, 0.92)
		_draw_capsule(pill_r, pill_bg, pill_rim, stroke_c)
		var py: float = pill_r.position.y + pill_h * 0.5 + (font.get_ascent(pfs) - font.get_descent(pfs)) * 0.5
		draw_string_outline(font, Vector2(pill_r.position.x, py), pill_text, HORIZONTAL_ALIGNMENT_CENTER, pill_w, pfs, 2, Color(0.04, 0.05, 0.08, 0.96))
		draw_string(font, Vector2(pill_r.position.x, py), pill_text, HORIZONTAL_ALIGNMENT_CENTER, pill_w, pfs, pill_txt_c)


func _get_halo_color() -> Color:
	if icon_kind == "xp":
		return Color(0.36, 0.92, 1.0)
	if icon_kind == "vault_start":
		return Color(0.32, 0.92, 0.48)
	return Color(1.0, 0.80, 0.28)


func _get_arc_tip_color() -> Color:
	if icon_kind == "xp":
		return Color(0.62, 0.98, 1.0)
	if icon_kind == "vault_start":
		return Color(0.54, 1.0, 0.64)
	return Color(1.0, 0.86, 0.36)


func _draw_inner_disc_bg(center: Vector2, r: float, is_dim: bool, soft_idle: bool = false) -> void:
	var outer_bg: Color
	var mid_bg: Color
	var core_bg: Color
	if is_dim and not soft_idle:
		if icon_kind == "xp":
			outer_bg = Color(0.09, 0.14, 0.22, 0.98)
			mid_bg = Color(0.13, 0.20, 0.31, 0.98)
			core_bg = Color(0.18, 0.26, 0.38, 0.95)
		else:
			outer_bg = Color(0.11, 0.12, 0.16, 0.98)
			mid_bg = Color(0.16, 0.16, 0.20, 0.98)
			core_bg = Color(0.21, 0.20, 0.23, 0.95)
	elif soft_idle:
		if icon_kind == "xp":
			outer_bg = Color(0.10, 0.20, 0.42, 0.98)
			mid_bg = Color(0.15, 0.30, 0.56, 0.98)
			core_bg = Color(0.22, 0.42, 0.70, 0.95)
		else:
			outer_bg = Color(0.24, 0.16, 0.08, 0.98)
			mid_bg = Color(0.36, 0.24, 0.10, 0.98)
			core_bg = Color(0.48, 0.33, 0.14, 0.95)
	elif icon_kind == "xp":
		outer_bg = Color(0.11, 0.23, 0.54, 0.99)
		mid_bg = Color(0.17, 0.38, 0.74, 0.99)
		core_bg = Color(0.28, 0.58, 0.92, 0.95)
	elif icon_kind == "vault_start":
		outer_bg = Color(0.10, 0.34, 0.20, 0.99)
		mid_bg = Color(0.16, 0.52, 0.30, 0.99)
		core_bg = Color(0.28, 0.72, 0.42, 0.95)
	else:
		outer_bg = Color(0.32, 0.19, 0.07, 0.99)
		mid_bg = Color(0.52, 0.32, 0.10, 0.99)
		core_bg = Color(0.74, 0.48, 0.16, 0.95)

	draw_circle(center, r, outer_bg)
	draw_circle(center, r * 0.78, mid_bg)
	draw_circle(center - Vector2(0.0, r * 0.10), r * 0.50, core_bg)
	# Subtle upper glass specular sheen
	draw_arc(center, r * 0.82, -PI * 0.78, -PI * 0.22, 18, Color(1.0, 1.0, 1.0, 0.24 if not is_dim else (0.14 if soft_idle else 0.08)), 1.6, true)


func _draw_emblem_icon(center: Vector2, r: float, is_dim: bool) -> void:
	if icon_kind == "xp":
		_draw_xp_star_crystal(center, r * 0.76, is_dim)
	elif icon_kind == "vault_start":
		_draw_vault_play_icon(center, r * 0.62, is_dim)
	else:
		_draw_bounty_crown_coin(center, r * 0.76, is_dim)


func _draw_xp_star_crystal(c: Vector2, s: float, is_dim: bool) -> void:
	var outline_c: Color = Color(0.08, 0.16, 0.36, 0.95) if not is_dim else Color(0.08, 0.10, 0.15, 0.90)
	var sub_c: Color = Color(0.42, 0.68, 0.98, 0.95) if not is_dim else Color(0.32, 0.42, 0.56, 0.68)
	var main_c: Color = Color(0.62, 0.92, 1.0, 0.99) if not is_dim else Color(0.44, 0.56, 0.70, 0.74)
	var core_c: Color = Color(0.95, 0.99, 1.0, 1.0) if not is_dim else Color(0.68, 0.76, 0.86, 0.75)

	# Secondary diagonal 4-point facets
	var sub_pts := _make_star4_poly(c, s * 0.62, s * 0.24, PI * 0.25)
	draw_colored_polygon(sub_pts, sub_c)
	sub_pts.append(sub_pts[0])
	draw_polyline(sub_pts, outline_c, 1.2, true)

	# Primary cardinal 4-point arcane crystal star
	var main_pts := _make_star4_poly(c, s * 0.96, s * 0.29, 0.0)
	draw_colored_polygon(main_pts, main_c)
	main_pts.append(main_pts[0])
	draw_polyline(main_pts, outline_c, 1.4, true)

	# Facet cross highlight + bright white crystal core
	var core_pts := _make_star4_poly(c, s * 0.48, s * 0.14, 0.0)
	draw_colored_polygon(core_pts, core_c)
	draw_line(c + Vector2(-s * 0.62, 0.0), c + Vector2(s * 0.62, 0.0), Color(1.0, 1.0, 1.0, 0.55 if not is_dim else 0.18), 1.0, true)
	draw_line(c + Vector2(0.0, -s * 0.62), c + Vector2(0.0, s * 0.62), Color(1.0, 1.0, 1.0, 0.55 if not is_dim else 0.18), 1.0, true)

	# Two subtle flanking starlight glints
	if not is_dim:
		_draw_diamond(c + Vector2(s * 0.58, -s * 0.54), s * 0.15, s * 0.15, Color(0.86, 0.98, 1.0, 0.95), Color(0.32, 0.78, 1.0, 0.7))
		_draw_diamond(c + Vector2(-s * 0.56, s * 0.50), s * 0.11, s * 0.11, Color(0.82, 0.96, 1.0, 0.85), Color(0.32, 0.78, 1.0, 0.6))


func _draw_bounty_crown_coin(c: Vector2, s: float, is_dim: bool) -> void:
	var stroke_c: Color = Color(0.16, 0.10, 0.04, 0.96) if not is_dim else Color(0.08, 0.07, 0.06, 0.90)
	var gold_main: Color = Color(0.95, 0.74, 0.22, 0.99) if not is_dim else Color(0.56, 0.45, 0.24, 0.72)
	var gold_hi: Color = Color(1.0, 0.92, 0.56, 0.99) if not is_dim else Color(0.72, 0.60, 0.36, 0.65)
	var gold_deep: Color = Color(0.68, 0.44, 0.10, 0.98) if not is_dim else Color(0.38, 0.29, 0.15, 0.72)

	# Crown slightly tilted & shifted upper-left so a stacked coin sits cleanly at bottom-right
	var cr_c: Vector2 = c + Vector2(-s * 0.08, -s * 0.10)
	var crown_pts := PackedVector2Array([
		cr_c + Vector2(-s * 0.62, s * 0.30),
		cr_c + Vector2(-s * 0.74, -s * 0.30),
		cr_c + Vector2(-s * 0.30, -s * 0.02),
		cr_c + Vector2(0.0, -s * 0.56),
		cr_c + Vector2(s * 0.30, -s * 0.02),
		cr_c + Vector2(s * 0.74, -s * 0.30),
		cr_c + Vector2(s * 0.62, s * 0.30),
	])
	draw_colored_polygon(crown_pts, gold_main)
	# Crown base band
	var band_pts := PackedVector2Array([
		cr_c + Vector2(-s * 0.62, s * 0.30),
		cr_c + Vector2(s * 0.62, s * 0.30),
		cr_c + Vector2(s * 0.58, s * 0.48),
		cr_c + Vector2(-s * 0.58, s * 0.48),
	])
	draw_colored_polygon(band_pts, gold_deep)
	crown_pts.append(crown_pts[0])
	draw_polyline(crown_pts, stroke_c, 1.4, true)
	band_pts.append(band_pts[0])
	draw_polyline(band_pts, stroke_c, 1.3, true)

	# Three crown tip pearls
	for tip in [
		cr_c + Vector2(-s * 0.74, -s * 0.36),
		cr_c + Vector2(0.0, -s * 0.62),
		cr_c + Vector2(s * 0.74, -s * 0.36),
	]:
		draw_circle(tip, maxf(1.8, s * 0.11), stroke_c)
		draw_circle(tip, maxf(1.2, s * 0.075), gold_hi)

	# Center crown jewel
	_draw_diamond(cr_c + Vector2(0.0, s * 0.12), s * 0.12, s * 0.15, Color(0.95, 0.28, 0.24) if not is_dim else Color(0.50, 0.24, 0.22, 0.75), stroke_c)

	# Gold coin tucked at lower-right
	var coin_c: Vector2 = c + Vector2(s * 0.36, s * 0.34)
	var coin_r: float = s * 0.34
	draw_circle(coin_c, coin_r + 1.1, stroke_c)
	draw_circle(coin_c, coin_r, gold_deep)
	draw_circle(coin_c - Vector2(0.5, 0.6), coin_r * 0.84, gold_main)
	draw_arc(coin_c, coin_r * 0.58, 0.0, TAU, 16, gold_hi, 1.1, true)


func _draw_vault_play_icon(c: Vector2, s: float, is_dim: bool) -> void:
	var fill_c: Color = Color(0.86, 1.0, 0.82) if not is_dim else Color(0.56, 0.66, 0.58, 0.8)
	var stroke_c: Color = Color(0.06, 0.20, 0.10, 0.96)
	var tri := PackedVector2Array([
		c + Vector2(-s * 0.42, -s * 0.62),
		c + Vector2(s * 0.64, 0.0),
		c + Vector2(-s * 0.42, s * 0.62),
	])
	draw_colored_polygon(tri, fill_c)
	tri.append(tri[0])
	draw_polyline(tri, stroke_c, 1.6, true)


func _draw_charge_arc(center: Vector2, r: float, w: float, ratio: float, is_dim: bool, pulse: float) -> void:
	var start_a: float = -PI * 0.5
	var span: float = TAU * clampf(ratio, 0.0, 1.0)
	var end_a: float = start_a + span
	var col_start: Color
	var col_end: Color
	var glow_c: Color
	if icon_kind == "xp":
		col_start = Color(0.32, 0.88, 1.0, 0.98) if not is_dim else Color(0.28, 0.78, 0.96, 0.94)
		col_end = Color(1.0, 0.92, 0.52, 0.99) if not is_dim else Color(0.68, 0.94, 1.0, 0.96)
		glow_c = Color(0.45, 0.95, 1.0, 0.30 if not is_dim else 0.22)
	elif icon_kind == "vault_start":
		col_start = Color(0.36, 0.92, 0.48, 0.98)
		col_end = Color(0.86, 1.0, 0.58, 0.99)
		glow_c = Color(0.40, 0.96, 0.54, 0.30)
	else:
		col_start = Color(0.96, 0.62, 0.14, 0.98)
		col_end = Color(1.0, 0.90, 0.42, 0.99)
		glow_c = Color(1.0, 0.76, 0.22, 0.30 if not is_dim else 0.24)

	# Full ring (max charges): seamless uniform luminous ring without 12 o'clock gradient seam
	if ratio >= 0.998:
		var full_c: Color = col_start.lerp(col_end, 0.45)
		draw_arc(center, r, 0.0, TAU, 44, glow_c, w + 3.4, true)
		draw_arc(center, r, 0.0, TAU, 44, full_c, w, true)
		draw_arc(center, r, 0.0, TAU, 44, Color(1.0, 0.99, 0.90, 0.62), maxf(1.1, w * 0.32), true)
		return

	# Soft outer bloom along the arc
	draw_arc(center, r, start_a, end_a, maxi(10, int(ceil(ratio * 44.0))), glow_c, w + 3.4, true)

	# Smooth segmented gradient progress arc
	var segs: int = maxi(4, int(ceil(ratio * 32.0)))
	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = start_a + span * t0
		var a1: float = start_a + span * t1
		var seg_c: Color = col_start.lerp(col_end, (t0 + t1) * 0.5)
		draw_arc(center, r, a0, a1, 3, seg_c, w, true)

	# Bright specular filament along the center of the luminous arc
	draw_arc(center, r, start_a, end_a, maxi(8, int(ceil(ratio * 40.0))), Color(1.0, 0.99, 0.90, 0.65), maxf(1.1, w * 0.32), true)

	# Rounded start cap
	var start_p: Vector2 = center + Vector2(cos(start_a), sin(start_a)) * r
	draw_circle(start_p, w * 0.48, col_start)

	# Leading tip glowing orb spark (when actively charging < 100%)
	var tip_p: Vector2 = center + Vector2(cos(end_a), sin(end_a)) * r
	var spark_r: float = w * (0.95 + pulse * 0.22)
	draw_circle(tip_p, spark_r * 1.9, Color(col_end.r, col_end.g, col_end.b, 0.28 + pulse * 0.14))
	draw_circle(tip_p, spark_r * 1.05, Color(col_end.r, col_end.g, col_end.b, 0.88))
	draw_circle(tip_p, spark_r * 0.58, Color(1.0, 1.0, 0.96, 1.0))


func _make_star4_poly(c: Vector2, r_out: float, r_in: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(8):
		var ang: float = rot - PI * 0.5 + float(i) * (PI * 0.25)
		var rad: float = r_out if (i % 2 == 0) else r_in
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	return pts


func _draw_diamond(c: Vector2, rx: float, ry: float, fill: Color, rim: Color) -> void:
	var pts := PackedVector2Array([
		c + Vector2(0.0, -ry),
		c + Vector2(rx, 0.0),
		c + Vector2(0.0, ry),
		c + Vector2(-rx, 0.0),
	])
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, rim, 1.1, true)


func _draw_capsule(rect: Rect2, fill_c: Color, rim_c: Color, outer_c: Color) -> void:
	var h: float = rect.size.y
	var r: float = minf(h * 0.5, rect.size.x * 0.5)
	if r <= 0.5:
		return
	var x0: float = rect.position.x + r
	var x1: float = rect.position.x + rect.size.x - r
	var cy: float = rect.position.y + h * 0.5
	var pts := PackedVector2Array()
	var arc_steps: int = 8
	for i in range(arc_steps + 1):
		var a: float = -PI * 0.5 + PI * (float(i) / float(arc_steps))
		var p := Vector2(x1 + cos(a) * r, cy + sin(a) * r)
		if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(p) > 0.01:
			pts.append(p)
	for i in range(arc_steps + 1):
		var a: float = PI * 0.5 + PI * (float(i) / float(arc_steps))
		var p := Vector2(x0 + cos(a) * r, cy + sin(a) * r)
		if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(p) > 0.01:
			pts.append(p)
	if pts.size() >= 3 and pts[pts.size() - 1].distance_squared_to(pts[0]) <= 0.01:
		pts.remove_at(pts.size() - 1)
	if pts.size() >= 3:
		draw_colored_polygon(pts, fill_c)
		var outline := PackedVector2Array(pts)
		outline.append(pts[0])
		draw_polyline(outline, outer_c, 2.4, true)
		draw_polyline(outline, rim_c, 1.2, true)
