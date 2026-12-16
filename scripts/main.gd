extends Control

class SpellOrbWidget extends Control:
	var orb_tex: Texture2D = null
	var cd_rem: float = 0.0
	var cd_max: float = 14.0
	var active_rem: float = 0.0
	var active_max: float = 10.0
	var badge_txt: String = ""
	var dimmed: bool = false
	var pulse_ready: bool = true
	var charge_ratio: float = -1.0
	var hotkey_tag: String = ""
	var hovered: bool = false
	var pressed_fx: bool = false
	var aiming: bool = false
	var urgent_seal: bool = false
	var urgent_interrupt: bool = false

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func () -> void:
			hovered = true
			queue_redraw()
		)
		mouse_exited.connect(func () -> void:
			hovered = false
			pressed_fx = false
			queue_redraw()
		)

	func _draw() -> void:
		var sz: Vector2 = size
		var center: Vector2 = sz * 0.5
		var rad: float = minf(sz.x, sz.y) * 0.45 - (1.5 if pressed_fx else 0.0)
		# Breathing cyan overdrive / warm golden ready halo
		var halo_p: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.007)
		if active_rem > 0.0:
			draw_circle(center, rad + 5.0 + halo_p * 2.2, Color(0.36, 0.92, 1.0, 0.26 + halo_p * 0.18))
			draw_arc(center, rad + 4.6 + halo_p * 1.4, 0.0, TAU, 32, Color(0.56, 0.96, 1.0, 0.44 + halo_p * 0.28), 1.8)
		elif charge_ratio >= 0.999 and cd_rem <= 0.0 and not dimmed:
			draw_circle(center, rad + 4.4 + halo_p * 2.0, Color(0.38, 0.92, 1.0, 0.24 + halo_p * 0.18))
			draw_arc(center, rad + 4.2 + halo_p * 1.2, 0.0, TAU, 32, Color(0.62, 0.96, 1.0, 0.38 + halo_p * 0.26), 1.6)
		elif urgent_seal and cd_rem <= 0.0 and not dimmed:
			var seal_p: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.016)
			draw_circle(center, rad + 4.4 + seal_p * 2.4, Color(0.28, 0.88, 1.0, 0.26 + seal_p * 0.22))
			draw_arc(center, rad + 4.4 + seal_p * 1.6, 0.0, TAU, 32, Color(0.62, 0.98, 1.0, 0.52 + seal_p * 0.36), 2.2)
		elif urgent_interrupt and cd_rem <= 0.0 and not dimmed:
			var int_p: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.018)
			draw_circle(center, rad + 4.4 + int_p * 2.4, Color(1.0, 0.64, 0.14, 0.28 + int_p * 0.22))
			draw_arc(center, rad + 4.4 + int_p * 1.6, 0.0, TAU, 32, Color(1.0, 0.88, 0.32, 0.56 + int_p * 0.34), 2.2)
		elif pulse_ready and cd_rem <= 0.0 and not dimmed:
			draw_circle(center, rad + 3.6 + halo_p * 1.8, Color(0.98, 0.88, 0.42, 0.20 + halo_p * 0.16))
			draw_arc(center, rad + 3.6 + halo_p * 1.1, 0.0, TAU, 32, Color(1.0, 0.92, 0.54, 0.32 + halo_p * 0.22), 1.4)
		# Subtle grounded drop shadow + antique gold bezel ring
		draw_circle(center + Vector2(0.0, 2.0), rad + 1.5, Color(0.18, 0.12, 0.05, 0.28))
		draw_circle(center, rad + 1.5, Color(0.76, 0.56, 0.24, 0.95))
		if aiming:
			draw_arc(center, rad + 3.0, 0.0, TAU, 32, Color(1.0, 0.92, 0.36, 0.95), 2.6)
		elif (hovered or pressed_fx) and not dimmed:
			draw_arc(center, rad + 2.4, 0.0, TAU, 32, Color(1.0, 0.95, 0.72, 0.92 if pressed_fx else 0.82), 2.2 if pressed_fx else 2.0)
		draw_circle(center, rad - 1.0, Color(0.98, 0.94, 0.84, 0.95))
		if orb_tex != null:
			var mod: Color = Color(0.58, 0.56, 0.54, 0.92) if dimmed else Color.WHITE
			draw_texture_rect(orb_tex, Rect2(Vector2(2.0, 2.0), sz - Vector2(4.0, 4.0)), false, mod)
		else:
			draw_circle(center, rad - 2.0, Color(0.24, 0.56, 0.86))

		var font: Font = I18n.main_font if I18n.main_font != null else ThemeDB.fallback_font
		if active_rem <= 0.0 and charge_ratio > 0.0 and charge_ratio < 1.0:
			draw_arc(center, rad + 1.5, -PI * 0.5, -PI * 0.5 + TAU * clampf(charge_ratio, 0.0, 1.0), 28, Color(0.42, 0.88, 1.0, 0.92), 3.0)
		if active_rem > 0.0 and active_max > 0.0:
			var a_ratio: float = clampf(active_rem / maxf(0.01, active_max), 0.0, 1.0)
			draw_arc(center, rad + 1.5, -PI * 0.5, -PI * 0.5 + TAU * a_ratio, 32, Color(0.36, 0.96, 1.0, 0.96), 3.4)
			if font != null:
				var atxt: String = "⚡%ds" % maxi(1, int(ceil(active_rem)))
				var aty: float = center.y + 5.0
				draw_string_outline(font, Vector2(0.0, aty), atxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 14, 4, Color(0.06, 0.14, 0.22, 0.96))
				draw_string(font, Vector2(0.0, aty), atxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 14, Color(0.76, 0.98, 1.0))
		if cd_rem > 0.0 and cd_max > 0.0:
			var ratio: float = clampf(cd_rem / maxf(0.01, cd_max), 0.0, 1.0)
			var inner_r: float = minf(sz.x, sz.y) * 0.40
			var steps: int = maxi(6, int(ceil(ratio * 32.0)))
			var pts: PackedVector2Array = PackedVector2Array()
			pts.append(center)
			for i in range(steps + 1):
				var ang: float = -PI * 0.5 + (ratio * TAU) * (float(i) / float(steps))
				pts.append(center + Vector2(cos(ang), sin(ang)) * inner_r)
			if pts.size() >= 3:
				draw_colored_polygon(pts, Color(0.12, 0.09, 0.05, 0.70))
			if font != null:
				var stxt: String = "%ds" % maxi(1, int(ceil(cd_rem)))
				var ty: float = center.y + 6.0
				draw_string_outline(font, Vector2(0.0, ty), stxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 16, 4, Color(0.16, 0.10, 0.04, 0.96))
				draw_string(font, Vector2(0.0, ty), stxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 16, Color(1.0, 0.96, 0.82))

		if badge_txt != "" and font != null:
			var label_w := font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
			var pill_w := clampf(maxf(sz.x * 0.64, label_w), 34.0, sz.x - 2.0)
			var pill_r: Rect2 = Rect2(center.x - pill_w * 0.5, sz.y - 16.0, pill_w, 16.0)
			var pill_bg: Color = Color(0.32, 0.28, 0.22, 0.92) if dimmed else (Color(1.0, 0.84, 0.34, 0.98) if urgent_interrupt else (Color(0.74, 0.95, 1.0, 0.98) if urgent_seal else Color(0.97, 0.93, 0.82, 0.96)))
			var pill_rim: Color = Color(0.92, 0.24, 0.10, 0.98) if (not dimmed and urgent_interrupt) else (Color(0.22, 0.68, 0.92, 0.98) if (not dimmed and urgent_seal) else Color(0.76, 0.56, 0.24, 0.96))
			var pill_txt_c: Color = Color(0.88, 0.84, 0.76) if dimmed else (Color(0.46, 0.10, 0.04) if urgent_interrupt else (Color(0.06, 0.28, 0.44) if urgent_seal else Color(0.14, 0.44, 0.18)))
			draw_rect(pill_r, pill_bg)
			draw_rect(pill_r, pill_rim, false, 1.4)
			draw_string(font, Vector2(pill_r.position.x + 2.0, pill_r.position.y + 12.0), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w - 4.0, 10, pill_txt_c)

		if hotkey_tag != "" and not OS.has_feature("mobile") and font != null:
			var hk_r: Rect2 = Rect2(2.0, 2.0, 14.0, 14.0)
			draw_rect(hk_r, Color(0.16, 0.11, 0.05, 0.88))
			draw_rect(hk_r, Color(0.86, 0.68, 0.30, 0.92), false, 1.0)
			draw_string(font, Vector2(hk_r.position.x, hk_r.position.y + 11.0), hotkey_tag, HORIZONTAL_ALIGNMENT_CENTER, hk_r.size.x, 9, Color(0.99, 0.94, 0.76))

class StorybookLeafDecor extends Control:
	# Draws delicate hand-painted emerald ivy leaves & warm gold ribbon flourishes
	var mode: String = "ribbon" # "ribbon", "dock", "hero_ring"
	var ult_ready: bool = false
	var ult_ratio: float = 1.0
	var xp_ratio: float = 0.0

	func _draw_leaf(origin: Vector2, angle: float, length: float, width: float, flip: bool = false) -> void:
		var dir: Vector2 = Vector2(cos(angle), sin(angle))
		var perp: Vector2 = Vector2(-dir.y, dir.x) * (-1.0 if flip else 1.0)
		var pts := PackedVector2Array([
			origin,
			origin + dir * (length * 0.35) + perp * (width * 0.55),
			origin + dir * (length * 0.72) + perp * (width * 0.42),
			origin + dir * length,
			origin + dir * (length * 0.68) - perp * (width * 0.36),
			origin + dir * (length * 0.30) - perp * (width * 0.44),
		])
		draw_colored_polygon(pts, Color(0.28, 0.66, 0.30, 0.96))
		# Lighter sunlit upper half highlight
		var hi_pts := PackedVector2Array([
			origin + dir * (length * 0.12),
			origin + dir * (length * 0.40) + perp * (width * 0.42),
			origin + dir * (length * 0.85),
			origin + dir * (length * 0.45) + perp * (width * 0.05),
		])
		draw_colored_polygon(hi_pts, Color(0.54, 0.84, 0.42, 0.72))
		# Crisp forest outline & central vein
		pts.append(origin)
		draw_polyline(pts, Color(0.12, 0.32, 0.14, 0.92), 1.4, true)
		draw_line(origin + dir * 2.0, origin + dir * (length * 0.82), Color(0.76, 0.94, 0.58, 0.82), 1.0, true)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if mode == "ribbon":
			# Curled ivory parchment ribbon tails on left & right ends
			var tail_col := Color(0.90, 0.83, 0.68, 0.96)
			var tail_edge := Color(0.68, 0.49, 0.22, 0.96)
			var l_pts := PackedVector2Array([
				Vector2(18.0, 9.0), Vector2(0.0, 12.0), Vector2(8.0, h * 0.52),
				Vector2(1.0, h - 6.0), Vector2(22.0, h - 8.0)
			])
			draw_colored_polygon(l_pts, tail_col)
			l_pts.append(l_pts[0])
			draw_polyline(l_pts, tail_edge, 1.8, true)
			var r_pts := PackedVector2Array([
				Vector2(w - 18.0, 9.0), Vector2(w, 12.0), Vector2(w - 8.0, h * 0.52),
				Vector2(w - 1.0, h - 6.0), Vector2(w - 22.0, h - 8.0)
			])
			draw_colored_polygon(r_pts, tail_col)
			r_pts.append(r_pts[0])
			draw_polyline(r_pts, tail_edge, 1.8, true)
			# Emerald ivy leaf clusters framing both ribbon corners
			_draw_leaf(Vector2(24.0, 11.0), -2.45, 16.0, 8.5, false)
			_draw_leaf(Vector2(29.0, 8.0), -1.75, 13.0, 7.2, true)
			_draw_leaf(Vector2(w - 24.0, 11.0), -0.68, 16.0, 8.5, true)
			_draw_leaf(Vector2(w - 29.0, 8.0), -1.38, 13.0, 7.2, false)
		elif mode == "dock":
			# Delicate vine tendrils & emerald leaves hugging the floating dock edges
			var vine_c := Color(0.22, 0.50, 0.24, 0.88)
			draw_arc(Vector2(82.0, 14.0), 12.0, PI * 0.9, PI * 1.6, 12, vine_c, 1.8, true)
			draw_arc(Vector2(w - 92.0, 14.0), 12.0, -PI * 0.6, PI * 0.1, 12, vine_c, 1.8, true)
			_draw_leaf(Vector2(86.0, 9.0), -2.55, 15.0, 8.0, false)
			_draw_leaf(Vector2(95.0, 8.0), -1.90, 12.0, 6.8, true)
			_draw_leaf(Vector2(w - 94.0, 9.0), -0.55, 15.0, 8.0, true)
			_draw_leaf(Vector2(w - 103.0, 8.0), -1.25, 12.0, 6.8, false)
			_draw_leaf(Vector2(w - 90.0, h - 10.0), 0.58, 14.0, 7.5, false)
		elif mode == "hero_ring":
			var c := Vector2(w * 0.5, h * 0.5)
			var r := minf(w, h) * 0.45
			if ult_ready:
				var hp: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.007)
				draw_circle(c, r + 4.4 + hp * 2.0, Color(1.0, 0.88, 0.36, 0.20 + hp * 0.16))
				draw_arc(c, r + 4.0 + hp * 1.4, 0.0, TAU, 48, Color(1.0, 0.93, 0.54, 0.46 + hp * 0.32), 2.0, true)
			# Outer warm gold medallion bezel + inner emerald accent
			draw_arc(c, r, 0.0, TAU, 48, Color(0.76, 0.56, 0.24, 0.98), 4.2, true)
			if ult_ratio > 0.0 and ult_ratio < 0.999:
				draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(ult_ratio, 0.0, 1.0), 40, Color(0.32, 0.92, 0.44, 0.94), 3.0, true)
			draw_arc(c, r + 2.2, 0.0, TAU, 48, Color(0.46, 0.30, 0.12, 0.90), 1.5, true)
			draw_arc(c, r - 2.6, 0.0, TAU, 48, Color(0.98, 0.92, 0.72, 0.90), 1.4, true)
			if xp_ratio > 0.01:
				draw_arc(c, r - 2.6, -PI * 0.5, -PI * 0.5 + TAU * clampf(xp_ratio, 0.0, 1.0), 36, Color(0.36, 0.88, 1.0, 0.94), 2.4, true)
			# Small emerald ivy leaves sprouting around lower-left & upper-right of the portrait
			_draw_leaf(c + Vector2(-r * 0.76, r * 0.56), 2.55, 15.0, 8.0, false)
			_draw_leaf(c + Vector2(-r * 0.86, r * 0.28), 2.95, 12.5, 6.8, true)
			_draw_leaf(c + Vector2(r * 0.70, -r * 0.66), -0.75, 14.0, 7.4, true)
			_draw_leaf(c + Vector2(r * 0.48, -r * 0.82), -1.20, 11.5, 6.4, false)

class DangerVignetteOverlay extends Control:
	var intensity: float = 0.0

	func _draw() -> void:
		if intensity <= 0.005:
			return
		var w: float = size.x
		var h: float = size.y
		var edge: float = minf(w, h) * 0.11
		for i in range(4):
			var frac: float = float(i) / 4.0
			var step_w: float = edge * 0.28
			var inset: float = edge * frac
			var a: float = intensity * 0.34 * pow(1.0 - frac, 1.8)
			var col: Color = Color(0.86, 0.12, 0.10, a)
			draw_rect(Rect2(inset, inset, maxf(0.0, w - inset * 2.0), step_w), col)
			draw_rect(Rect2(inset, h - inset - step_w, maxf(0.0, w - inset * 2.0), step_w), col)
			draw_rect(Rect2(inset, inset + step_w, step_w, maxf(0.0, h - (inset + step_w) * 2.0)), col)
			draw_rect(Rect2(w - inset - step_w, inset + step_w, step_w, maxf(0.0, h - (inset + step_w) * 2.0)), col)

class WorldMapStrip extends Control:
	# Scalable horizontal storybook overworld map driven purely by GameData.CHAPTERS
	const SEG_W: float = 432.0
	const FUTURE_W: float = 360.0
	var selected_tier: int = 0
	var hovered_tier: int = -1
	var tex_loader: Callable
	var _t: float = 0.0
	var _future_pill_sb: StyleBoxFlat = null

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta
			queue_redraw()

	func get_node_center(tier: int) -> Vector2:
		var h: float = maxf(320.0, size.y)
		var x: float = float(tier) * SEG_W + SEG_W * 0.5
		var cy: float = clampf(h * 0.33, 104.0, 122.0) if h < 480.0 else clampf(h * 0.39, 128.0, maxf(140.0, h - 196.0))
		return Vector2(x, cy)

	func get_cleared_badge_center(tier: int) -> Vector2:
		var c: Vector2 = get_node_center(tier)
		var h: float = maxf(320.0, size.y)
		if h < 480.0:
			return Vector2(c.x + 62.0, maxf(76.0, c.y - 24.0))
		return c + Vector2(0.0, -54.0)

	func _draw_prop(tex: Texture2D, pos: Vector2, sz: float, mod: Color = Color.WHITE) -> void:
		if tex == null:
			return
		var aspect: float = float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var dw: float = sz * aspect if aspect >= 1.0 else sz
		var dh: float = sz if aspect >= 1.0 else sz / maxf(0.1, aspect)
		draw_texture_rect(tex, Rect2(pos.x - dw * 0.5, pos.y - dh * 0.5, dw, dh), false, mod)

	func _draw_cover_art(tex: Texture2D, rect: Rect2, mod: Color = Color.WHITE) -> void:
		if tex == null:
			return
		var tw: float = maxf(1.0, float(tex.get_width()))
		var th: float = maxf(1.0, float(tex.get_height()))
		var dst_ar: float = rect.size.x / maxf(1.0, rect.size.y)
		var src_ar: float = tw / th
		var src_r: Rect2
		if src_ar > dst_ar:
			var crop_w: float = th * dst_ar
			src_r = Rect2((tw - crop_w) * 0.5, 0.0, crop_w, th)
		else:
			var crop_h: float = tw / maxf(0.01, dst_ar)
			src_r = Rect2(0.0, (th - crop_h) * 0.5, tw, crop_h)
		draw_texture_rect_region(tex, rect, src_r, mod)

	func _draw() -> void:
		var count: int = GameData.CHAPTERS.size()
		var h: float = maxf(320.0, size.y)
		var pulse: float = 0.5 + 0.5 * sin(_t * 3.2)
		var pine_tex: Texture2D = tex_loader.call("res://assets/maps/props/prop_pine.png")
		var rock_tex: Texture2D = tex_loader.call("res://assets/maps/props/prop_rock.png")
		var torch_tex: Texture2D = tex_loader.call("res://assets/maps/props/prop_torch.png")
		var pad_gold: Texture2D = tex_loader.call("res://assets/maps/props/prop_pad_gold.png")
		var portal_tex: Texture2D = tex_loader.call("res://assets/maps/props/prop_portal.png")
		var citadel_sprites: Array[String] = [
			"res://assets/sprites/towers/tower_lunar_temple.png",
			"res://assets/sprites/towers/tower_cryo_fortress.png",
			"res://assets/sprites/towers/tower_wither_altar.png"
		]
		var has_art_flags: Array[bool] = []
		var any_fallback: bool = false

		# 1. Per-chapter biome segments (hand-painted illustration if available, graceful tile fallback otherwise)
		for i in range(count):
			var cm: Dictionary = GameData.CHAPTERS[i]
			var unlocked: bool = GameData.is_chapter_unlocked(i)
			var seg_r: Rect2 = Rect2(float(i) * SEG_W, 0.0, SEG_W + 2.0, h)
			var art_path: String = str(cm.get("map_art", ""))
			var art_tex: Texture2D = tex_loader.call(art_path) if art_path != "" else null
			if art_tex != null:
				has_art_flags.append(true)
				var art_mod: Color = Color.WHITE if unlocked else Color(0.66, 0.70, 0.78, 1.0)
				_draw_cover_art(art_tex, seg_r, art_mod)
				# Subtle warm bottom vignette to keep floating Dock & Launch Card effortlessly readable
				for step_b in range(4):
					var b_top: float = h * (0.80 + float(step_b) * 0.045)
					draw_rect(Rect2(seg_r.position.x, b_top, seg_r.size.x, h - b_top), Color(0.10, 0.12, 0.08, 0.035))
			else:
				has_art_flags.append(false)
				any_fallback = true
				var ft_tex: Texture2D = tex_loader.call(str(cm.get("fallback_tile", "res://assets/maps/tile_grass.png")))
				if ft_tex != null:
					draw_texture_rect(ft_tex, seg_r, true)
				else:
					draw_rect(seg_r, cm.get("biome_accent", Color(0.24, 0.58, 0.28)))
				var tint: Color = cm.get("biome_accent", Color(0.24, 0.62, 0.30))
				for step_t in range(6):
					var band_h: float = h * (0.20 - float(step_t) * 0.03)
					draw_rect(Rect2(seg_r.position.x, 0.0, seg_r.size.x, band_h), Color(tint.r * 0.25 + 0.72, tint.g * 0.25 + 0.74, tint.b * 0.25 + 0.66, 0.045))
				var seed_x: float = seg_r.position.x
				if i == 0:
					_draw_prop(pine_tex, Vector2(seed_x + 68.0, h * 0.26), 82.0)
					_draw_prop(pine_tex, Vector2(seed_x + 334.0, h * 0.28), 76.0)
					_draw_prop(rock_tex, Vector2(seed_x + 318.0, h * 0.65), 48.0)
				elif i == 1:
					_draw_prop(pine_tex, Vector2(seed_x + 76.0, h * 0.25), 76.0, Color(0.76, 0.92, 1.0))
					_draw_prop(rock_tex, Vector2(seed_x + 312.0, h * 0.59), 46.0, Color(0.82, 0.94, 1.0))
				else:
					_draw_prop(torch_tex, Vector2(seed_x + 114.0, h * 0.52), 46.0)
					_draw_prop(portal_tex, Vector2(seed_x + 334.0, h * 0.61), 54.0, Color(1.0, 0.72, 0.46, 0.88))

		# 2. Future Continent Segment ("Ch.N+1 ? — New Realm Soon") at the far right
		var fx: float = float(count) * SEG_W
		var fut_r: Rect2 = Rect2(fx, 0.0, FUTURE_W, h)
		var soon_tex: Texture2D = tex_loader.call("res://assets/ui/lobby_map_soon.jpg")
		if soon_tex != null:
			_draw_cover_art(soon_tex, fut_r, Color(1.0, 0.98, 0.93, 0.94))
			# Gentle dreamy golden veil on the future realm
			draw_rect(fut_r, Color(0.98, 0.94, 0.82, 0.18))
		else:
			draw_rect(fut_r, Color(0.92, 0.86, 0.72, 0.96))
			draw_circle(Vector2(fx + FUTURE_W * 0.55, h * 0.40), 118.0, Color(0.98, 0.94, 0.82, 0.72))

		# 3. Soft feathered watercolor mist seams between adjacent continents
		for b in range(1, count + 1):
			var seam_x: float = float(b) * SEG_W
			var mist_col: Color = Color(0.97, 0.93, 0.82) if b == count else Color(0.95, 0.94, 0.89)
			for k in range(7):
				var half_w: float = 34.0 - float(k) * 4.5
				var alpha: float = 0.055 + float(k) * 0.025
				draw_rect(Rect2(seam_x - half_w, 0.0, half_w * 2.0, h), Color(mist_col.r, mist_col.g, mist_col.b, alpha))

		# 4. Procedural adventure road only if fallback tiles are being used
		if any_fallback:
			var road_pts: PackedVector2Array = PackedVector2Array()
			road_pts.append(Vector2(0.0, h * 0.47))
			for i in range(count):
				road_pts.append(get_node_center(i) + Vector2(0.0, 32.0))
			road_pts.append(Vector2(fx + FUTURE_W * 0.50, h * 0.47))
			if road_pts.size() >= 2:
				draw_polyline(road_pts, Color(0.28, 0.18, 0.08, 0.48), 22.0, true)
				draw_polyline(road_pts, Color(0.93, 0.86, 0.70, 0.88), 14.0, true)

		# 4b. Golden storybook progression waypoints connecting unlocked chapters
		for i in range(count - 1):
			if not GameData.is_chapter_unlocked(i + 1):
				continue
			var p0: Vector2 = get_node_center(i) + Vector2(96.0, 18.0)
			var p1: Vector2 = get_node_center(i + 1) + Vector2(-96.0, 18.0)
			for step_d in range(5):
				var t_d: float = float(step_d + 1) / 6.0
				var wp: Vector2 = p0.lerp(p1, t_d) + Vector2(0.0, -sin(t_d * PI) * 14.0)
				var glow_d: float = 0.5 + 0.5 * sin(_t * 3.0 - float(step_d) * 0.7)
				draw_circle(wp + Vector2(0.0, 1.5), 4.6, Color(0.18, 0.11, 0.03, 0.36))
				draw_circle(wp, 3.8 + glow_d * 0.7, Color(1.0, 0.90, 0.46, 0.86 + glow_d * 0.12))
				draw_arc(wp, 4.0 + glow_d * 0.7, 0.0, TAU, 12, Color(0.56, 0.36, 0.08, 0.80), 1.2, true)

		# 5. Chapter Selection Halo / Hover Halo / Padlock Medallion (respects hand-painted castles when map_art is loaded!)
		var font: Font = I18n.main_font if I18n.main_font != null else ThemeDB.fallback_font
		var compact_strip: bool = h < 480.0
		for i in range(count):
			var c: Vector2 = get_node_center(i)
			var unlocked: bool = GameData.is_chapter_unlocked(i)
			var is_sel: bool = (i == selected_tier)
			var is_hov: bool = (i == hovered_tier and not is_sel)
			var has_art: bool = has_art_flags[i]
			if not has_art:
				if pad_gold != null:
					_draw_prop(pad_gold, c + Vector2(0.0, 26.0), 124.0 if is_sel else 104.0, Color.WHITE if unlocked else Color(0.68, 0.68, 0.72, 0.85))
				var cit_path: String = citadel_sprites[i % citadel_sprites.size()]
				var cit_tex: Texture2D = tex_loader.call(cit_path)
				_draw_prop(cit_tex, c + Vector2(0.0, -8.0), 118.0 if is_sel else 98.0, Color.WHITE if unlocked else Color(0.62, 0.65, 0.72, 0.88))
			# Glowing elliptical emerald selection aura framing the castle
			if is_sel:
				var ring_c: Vector2 = c + Vector2(0.0, 14.0 if compact_strip else 22.0)
				var rx: float = (78.0 + 4.0 * pulse) if compact_strip else (96.0 + 6.0 * pulse)
				var ry: float = (34.0 + 2.0 * pulse) if compact_strip else (48.0 + 3.0 * pulse)
				var e_pts := PackedVector2Array()
				var e_inner := PackedVector2Array()
				for s in range(49):
					var ang: float = TAU * (float(s) / 48.0)
					e_pts.append(ring_c + Vector2(cos(ang) * rx, sin(ang) * ry))
					e_inner.append(ring_c + Vector2(cos(ang) * (rx - 10.0), sin(ang) * (ry - 5.0)))
				draw_colored_polygon(e_pts, Color(0.28, 0.94, 0.50, 0.14 + 0.07 * pulse))
				draw_polyline(e_pts, Color(0.42, 0.98, 0.58, 0.94), 3.6, true)
				draw_polyline(e_inner, Color(1.0, 0.92, 0.46, 0.82), 2.0, true)
			elif is_hov:
				var h_ring_c: Vector2 = c + Vector2(0.0, 14.0 if compact_strip else 22.0)
				var h_rx: float = 74.0 if compact_strip else 90.0
				var h_ry: float = 32.0 if compact_strip else 44.0
				var h_pts := PackedVector2Array()
				for s in range(49):
					var ang: float = TAU * (float(s) / 48.0)
					h_pts.append(h_ring_c + Vector2(cos(ang) * h_rx, sin(ang) * h_ry))
				draw_colored_polygon(h_pts, Color(1.0, 0.90, 0.48, 0.10 + 0.05 * pulse))
				draw_polyline(h_pts, Color(1.0, 0.88, 0.42, 0.78), 2.6, true)
			# Padlock medallion on locked chapters; golden crown medallion on cleared chapters
			if not unlocked and font != null:
				var lc: Vector2 = c + Vector2(0.0, 34.0 if compact_strip else 44.0)
				draw_circle(lc + Vector2(0.0, 2.0), 21.0, Color(0.08, 0.06, 0.03, 0.48))
				draw_circle(lc, 20.0, Color(0.98, 0.94, 0.83, 0.96))
				draw_arc(lc, 20.0, 0.0, TAU, 32, Color(0.76, 0.57, 0.26, 0.98), 2.8, true)
				draw_string(font, Vector2(lc.x - 16.0, lc.y + 7.0), "🔒", HORIZONTAL_ALIGNMENT_CENTER, 32.0, 18, Color(0.32, 0.20, 0.08))
			elif GameData.is_chapter_cleared(i) and font != null:
				var cc: Vector2 = get_cleared_badge_center(i)
				var bw_m: int = int(GameData.best_waves.get(i, 0))
				if bw_m > 30:
					var mpulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.004 + float(i))
					draw_arc(cc, 20.5 + mpulse * 2.5, 0.0, TAU, 32, Color(0.82, 0.54, 1.0, 0.36 + mpulse * 0.28), 2.0, true)
					draw_circle(cc + Vector2(0.0, 2.0), 18.0, Color(0.14, 0.04, 0.24, 0.52))
					draw_circle(cc, 17.0, Color(0.42, 0.16, 0.62, 0.96))
					draw_arc(cc, 17.0, 0.0, TAU, 28, Color(0.96, 0.82, 0.34, 0.98), 2.6, true)
					draw_string(font, Vector2(cc.x - 14.0, cc.y + 6.0), "❂", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 17, Color(1.0, 0.92, 0.52))
					draw_string(font, Vector2(cc.x - 24.0, cc.y + 30.0), "W%d" % bw_m, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 11, Color(1.0, 0.92, 0.62))
				else:
					draw_circle(cc + Vector2(0.0, 2.0), 17.0, Color(0.16, 0.10, 0.02, 0.42))
					draw_circle(cc, 16.0, Color(1.0, 0.88, 0.36, 0.96))
					draw_arc(cc, 16.0, 0.0, TAU, 28, Color(0.58, 0.36, 0.06, 0.98), 2.4, true)
					draw_string(font, Vector2(cc.x - 14.0, cc.y + 6.0), "★", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 17, Color(0.36, 0.20, 0.02))

		# Future continent floating badge ("Ch.N+1 · New Realm Soon")
		if font != null:
			var fc: Vector2 = Vector2(fx + FUTURE_W * 0.50, h * 0.42)
			var ft_lbl: String = I18n.tf("lobby_future_ch_fmt", [count + 1, I18n.t("lobby_future_realm")])
			var pill_r: Rect2 = Rect2(fc.x - 116.0, fc.y + 68.0, 232.0, 34.0)
			if _future_pill_sb == null:
				_future_pill_sb = StyleBoxFlat.new()
				_future_pill_sb.bg_color = Color(0.98, 0.94, 0.85, 0.94)
				_future_pill_sb.border_color = Color(0.76, 0.57, 0.26, 0.96)
				_future_pill_sb.set_border_width_all(2)
				_future_pill_sb.set_corner_radius_all(16)
				_future_pill_sb.shadow_color = Color(0.14, 0.10, 0.04, 0.22)
				_future_pill_sb.shadow_size = 5
			draw_style_box(_future_pill_sb, pill_r)
			draw_string(font, Vector2(pill_r.position.x, pill_r.position.y + 22.0), ft_lbl, HORIZONTAL_ALIGNMENT_CENTER, pill_r.size.x, 13, Color(0.32, 0.20, 0.09))

var lobby_layer: Control
var battle_layer: Control
var modal_layer: Control
var toast_box: CenterContainer
var toast_label: Label
var arena: Arena
# Local presentation preferences, independent of the signed campaign save.
const VISUAL_PREFERENCES := "user://visuals.cfg"
var _field_quality := 1

var selected_chapter: int = 0
var lobby_world_scroll: ScrollContainer = null
var dps_panel_open: bool = false
var dps_panel: PanelContainer
var hud_dps_btn: Button
var _dps_scroll_y: int = 0
var _dps_top3_only: bool = false

var hud_wave_lbl: Label
var hud_cap_box: Control
var hud_cap_lbl: Label
var hud_soul_hb: HBoxContainer
var hud_cap_bar: ProgressBar
var hud_gold_lbl: Label
var hud_soul_lbl: Label
var hud_holy_lbl: Label
var hud_anomaly_lbl: Button
var hud_bonds_btn: Button
var hud_relics_btn: Button
var _cap_style_ok: StyleBoxFlat
var _cap_style_warn: StyleBoxFlat
var _cap_style_danger: StyleBoxFlat
var _cap_style_stage: int = -1
var _danger_vignette: DangerVignetteOverlay
var hud_skull_icon: TextureRect
var hud_combo_lbl: Label
var hud_aura_lbl: Label
var hud_overload_lbl: Label
var hud_status_pill: PanelContainer
var hud_hero_overload_badge: Label
var hud_boss_wrap: Control
var hud_boss_trail_prog: ProgressBar
var hud_boss_prog: ProgressBar
var hud_boss_shield_bar: ColorRect
var hud_boss_btn: Button
var hud_boss_cast_badge: Label
var hud_boss_cast_bar: ColorRect
var _boss_interrupt_flash_until: int = 0
var _boss_trail_ratio: float = 100.0
var _boss_trail_id: String = ""
var _boss_prog_fill_crimson: StyleBoxFlat
var _boss_prog_fill_xp: StyleBoxFlat
var _boss_prog_fill_bounty: StyleBoxFlat
var _boss_prog_fill_kind: String = ""
var _cap_pop_tween: Tween = null
var _last_boss_tip_k: String = ""
var _last_hero_tip_k: String = ""
var _boss_wrap_normal_sb: StyleBoxFlat
var _boss_wrap_warn_sb: StyleBoxFlat
var _boss_badge_warn_sb: StyleBoxFlat
var _boss_badge_delay_sb: StyleBoxFlat
var _last_hud_gold: int = -1
var _last_hud_souls: int = -1
var _last_hud_wave_tip_k: String = ""
var _last_hud_cap_tip_k: String = ""
var _last_hud_soul_tip_k: String = ""
var _last_hud_hammers: int = -1
var _gold_pop_tween: Tween
var _soul_pop_tween: Tween
var hud_early_bar: ColorRect
var hud_wave_banner: PanelContainer
var hud_wave_banner_icon: TextureRect
var hud_wave_banner_title: Label
var hud_wave_banner_sub: Label
var _wave_banner_tween: Tween
var _toast_tween: Tween
var _boss_interrupt_tween: Tween
var hud_mythic_btn: Button
var _mythic_ready_pad: int = -1
var _relic_modal_ids: Array[String] = []
var hud_bounty_btn: Button
var hud_xp_btn: Button
var hud_next_wave_btn: Button
var hud_quick_btn: Button
var hud_quick_label: Label
var hud_quick_target: Label
var _quick_quote: Dictionary = {}
var _quick_pressed: Dictionary = {}
var _quick_gold := -1
var _quick_was_active: bool = false
var _inspector_scroll_y: int = 0
var _codex_scroll_y: int = 0
var _honor_scroll_y: int = 0
var scout_panel: PanelContainer
var scout_row: HBoxContainer
var scout_wave := -1
var scout_endless := false
var gate_row: HBoxContainer
var hud_shield_lbl: Label
var hud_auto_btn: Button
var hud_auto_combat_btn: Button
var hud_speed_btn: Button
var hud_zoom_btn: Button
var hud_hero_btn: Button
var hud_hero_lv_lbl: Label
var hud_hero_ult_fill: ColorRect
var hud_hero_cd_lbl: Label
var hud_hero_ring: StorybookLeafDecor
var hud_hero_clip: PanelContainer
var _pause_scroll_y: int = 0
var hud_blizzard_orb: SpellOrbWidget
var hud_thunder_orb: SpellOrbWidget
var hud_overdrive_orb: SpellOrbWidget
var hud_aim_banner: Label

var _dragging_skill: String = ""
var _skill_press_pos: Vector2 = Vector2.ZERO
var _skill_dragged := false
const SKILL_TAP_SLOP := 20.0
var _gem_filter_tower: String = "all"
var _gem_page: int = 0
var _selected_gem_uid: int = 0
var _shrine_tab: int = 0
var _selected_codex_eid: String = "ghoul"
var _active_pad_dialog_idx: int = -1
var _modal_dismissible: bool = false
var _pad_dialog_gold_lbl: Label = null
var _pad_focus_lbl: Label
var _tex_cache: Dictionary = {}

const INK_DARK: Color = Color(0.24, 0.14, 0.06)
const INK_MID: Color = Color(0.42, 0.27, 0.13)
const INK_GREEN: Color = Color(0.11, 0.46, 0.18)
const INK_RED: Color = Color(0.72, 0.18, 0.14)
const INK_BLUE: Color = Color(0.12, 0.38, 0.58)
const INK_PURPLE: Color = Color(0.44, 0.18, 0.58)
const OUTLINE_DARK: Color = Color(0.20, 0.11, 0.04, 0.94)
const CREAM_TEXT: Color = Color(0.99, 0.96, 0.88)
const GOLD_TEXT: Color = Color(1.0, 0.90, 0.42)
# Plan E: Cozy Emerald Storybook palette
const IVORY_BG: Color = Color(0.98, 0.94, 0.85, 0.97)
const IVORY_SOFT: Color = Color(0.95, 0.90, 0.78, 0.95)
const GOLD_TRIM: Color = Color(0.76, 0.57, 0.26, 0.98)
const OAK_FRAME_BG: Color = Color(0.47, 0.33, 0.18, 0.96)
const OAK_DOCK_BG: Color = Color(0.42, 0.29, 0.16, 0.95)
const IVY_GREEN: Color = Color(0.24, 0.64, 0.30, 0.98)
const CORAL_RED: Color = Color(0.84, 0.27, 0.20, 0.98)

func _ready() -> void:
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	I18n.lang_changed.connect(_on_lang_changed)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_build_root_layers()
	var visual_prefs := ConfigFile.new()
	if visual_prefs.load(VISUAL_PREFERENCES) == OK:
		_field_quality = clampi(int(visual_prefs.get_value("field", "quality", 1)), 0, 2)
	_apply_field_quality()
	_show_lobby()


func _get_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		if t != null:
			_tex_cache[path] = t
			return t
	return null

func _get_strip_icon(path: String) -> Texture2D:
	var key: String = "atlas::" + path
	if _tex_cache.has(key):
		return _tex_cache[key]
	var base: Texture2D = _get_tex(path)
	if base == null:
		return null
	var h: int = maxi(1, base.get_height())
	var frames: int = maxi(1, int(round(float(base.get_width()) / float(h))))
	var fw: float = float(base.get_width()) / float(frames)
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = base
	at.region = Rect2(0.0, 0.0, fw, float(h))
	_tex_cache[key] = at
	return at

# The horizon and five boss cameos occupy the last 384 px of the field atlas.
const BOSS_CAMEO := {"infernal":0, "abom_boss":1, "frost_wyrm":2, "lich_lord":3, "goblin_bounty":4}

func _chapter_art(key: String, region: Rect2) -> Texture2D:
	if not _tex_cache.has(key):
		var image := AtlasTexture.new()
		image.atlas = Arena.RELIQUARY
		image.region = region
		image.filter_clip = true
		_tex_cache[key] = image
	return _tex_cache[key]

func _foe_portrait(id: String) -> Texture2D:
	if BOSS_CAMEO.has(id):
		return _chapter_art("boss:" + id, Rect2(96 * BOSS_CAMEO[id] + 3, 931, 90, 90))
	return _get_strip_icon(GameData.ENEMIES[id].sprite)

func _get_safe_margins() -> Dictionary:
	var vp_sz: Vector2 = get_viewport_rect().size
	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe_r: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = 18
	var right: int = 18
	var top: int = 10
	var bottom: int = 10
	if win_sz.x > 0 and win_sz.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
		var sx: float = vp_sz.x / float(win_sz.x)
		var sy: float = vp_sz.y / float(win_sz.y)
		var cut_l: int = int(round(float(maxi(0, safe_r.position.x)) * sx))
		var cut_r: int = int(round(float(maxi(0, win_sz.x - (safe_r.position.x + safe_r.size.x))) * sx))
		var cut_t: int = int(round(float(maxi(0, safe_r.position.y)) * sy))
		var cut_b: int = int(round(float(maxi(0, win_sz.y - (safe_r.position.y + safe_r.size.y))) * sy))
		left = maxi(16, mini(68, cut_l + 10))
		right = maxi(16, mini(68, cut_r + 10))
		top = maxi(8, mini(32, cut_t + 6))
		bottom = maxi(8, mini(32, cut_b + 6))
	return {"left": left, "right": right, "top": top, "bottom": bottom}

func _apply_safe_margin_container(mc: MarginContainer, extra_x: int = 0, extra_y: int = 0) -> void:
	var sm: Dictionary = _get_safe_margins()
	mc.add_theme_constant_override("margin_left", int(sm["left"]) + extra_x)
	mc.add_theme_constant_override("margin_right", int(sm["right"]) + extra_x)
	mc.add_theme_constant_override("margin_top", int(sm["top"]) + extra_y)
	mc.add_theme_constant_override("margin_bottom", int(sm["bottom"]) + extra_y)

func _on_viewport_resized() -> void:
	if lobby_layer != null and lobby_layer.visible:
		_rebuild_lobby_ui()
	elif battle_layer != null and battle_layer.visible:
		var sel: int = _active_pad_dialog_idx
		_rebuild_battle_hud()
		_refresh_battle_hud()
		if sel >= 0:
			_open_pad_dialog(sel)

func _on_lang_changed(_new_lang: String) -> void:
	GameData.save_data()
	if arena != null and not arena._relic_modal_open:
		arena.battle_paused_by_modal = false
	_clear_modals()
	if lobby_layer.visible:
		_rebuild_lobby_ui()
	elif battle_layer.visible:
		_rebuild_battle_hud()
		_refresh_battle_hud()

func _make_style(bg: Color, border: Color, radius: int = 10, bw: int = 2, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _make_storybook_panel(bg: Color, border: Color, radius: int, bw: int, pad_x: int, pad_y: int, shadow_sz: int = 6) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _make_style(bg, border, radius, bw, pad_x, pad_y)
	sb.shadow_color = Color(0.14, 0.10, 0.04, 0.24)
	sb.shadow_size = shadow_sz
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.anti_aliasing = true
	return sb

func _make_ivory_ribbon_style(pad_x: int = 20, pad_y: int = 6) -> StyleBoxFlat:
	return _make_storybook_panel(IVORY_BG, GOLD_TRIM, 22, 3, pad_x, pad_y, 7)

func _make_ivory_dock_style(pad_x: int = 14, pad_y: int = 6) -> StyleBoxFlat:
	return _make_storybook_panel(IVORY_BG, GOLD_TRIM, 38, 3, pad_x, pad_y, 10)

func _make_ivory_pill_style(pad_x: int = 10, pad_y: int = 4, active_green: bool = false) -> StyleBoxFlat:
	if active_green:
		return _make_storybook_panel(Color(0.22, 0.64, 0.30, 0.96), Color(0.86, 0.72, 0.32), 18, 2, pad_x, pad_y, 4)
	return _make_storybook_panel(Color(0.98, 0.94, 0.85, 0.94), GOLD_TRIM, 18, 2, pad_x, pad_y, 4)

func _make_ivory_round_btn(txt: String, dia: float = 48.0, font_sz: int = 14) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(dia, dia)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", INK_DARK)
	b.add_theme_color_override("font_hover_color", Color(0.14, 0.36, 0.16))
	b.add_theme_color_override("font_pressed_color", INK_DARK)
	b.add_theme_color_override("font_disabled_color", Color(0.62, 0.56, 0.46))
	var rad: int = int(ceil(dia * 0.5))
	b.add_theme_stylebox_override("normal", _make_storybook_panel(IVORY_BG, GOLD_TRIM, rad, 3, 4, 2, 5))
	b.add_theme_stylebox_override("hover", _make_storybook_panel(Color(1.0, 0.98, 0.91, 0.99), Color(0.84, 0.64, 0.28), rad, 3, 4, 2, 6))
	b.add_theme_stylebox_override("pressed", _make_storybook_panel(Color(0.92, 0.86, 0.73, 0.98), Color(0.66, 0.48, 0.20), rad, 3, 4, 4, 2))
	b.add_theme_stylebox_override("disabled", _make_storybook_panel(Color(0.84, 0.80, 0.72, 0.86), Color(0.64, 0.58, 0.48), rad, 2, 4, 2, 2))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_attach_press_bounce(b)
	return b

func _apply_toggle_pill_style(b: Button, active: bool) -> void:
	if active:
		b.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", OUTLINE_DARK)
		b.add_theme_constant_override("outline_size", 3)
		b.add_theme_stylebox_override("normal", _make_storybook_btn_style(Color(0.22, 0.64, 0.30, 0.98), Color(0.88, 0.74, 0.32), 20, 10, 4, false))
		b.add_theme_stylebox_override("hover", _make_storybook_btn_style(Color(0.28, 0.72, 0.36, 0.99), Color(0.94, 0.80, 0.38), 20, 10, 4, false))
		b.add_theme_stylebox_override("pressed", _make_storybook_btn_style(Color(0.16, 0.52, 0.24, 0.98), Color(0.76, 0.62, 0.24), 20, 10, 4, true))
	else:
		b.add_theme_color_override("font_color", INK_DARK)
		b.add_theme_color_override("font_hover_color", INK_GREEN)
		b.add_theme_constant_override("outline_size", 0)
		b.add_theme_stylebox_override("normal", _make_storybook_btn_style(IVORY_BG, GOLD_TRIM, 20, 10, 4, false))
		b.add_theme_stylebox_override("hover", _make_storybook_btn_style(Color(1.0, 0.98, 0.91, 0.99), Color(0.84, 0.64, 0.28), 20, 10, 4, false))
		b.add_theme_stylebox_override("pressed", _make_storybook_btn_style(IVORY_SOFT, Color(0.68, 0.50, 0.20), 20, 10, 4, true))

func _make_tex_style(tex_path: String, slice_px: int, pad_x: int, pad_y: int, mod: Color = Color.WHITE) -> StyleBox:
	var tex: Texture2D = _get_tex(tex_path)
	if tex == null:
		return _make_storybook_panel(OAK_FRAME_BG, GOLD_TRIM, 14, 3, pad_x, pad_y, 6)
	var sbt: StyleBoxTexture = StyleBoxTexture.new()
	sbt.texture = tex
	sbt.texture_margin_left = slice_px
	sbt.texture_margin_right = slice_px
	sbt.texture_margin_top = slice_px
	sbt.texture_margin_bottom = slice_px
	sbt.content_margin_left = pad_x
	sbt.content_margin_right = pad_x
	sbt.content_margin_top = pad_y
	sbt.content_margin_bottom = pad_y
	sbt.modulate_color = mod
	return sbt

func _make_wood_panel_style(pad_x: int = 18, pad_y: int = 14) -> StyleBox:
	# Plan E: Warm honey-oak storybook frame with gilded trim (brighter & airier than heavy dark wood)
	return _make_storybook_panel(OAK_FRAME_BG, GOLD_TRIM, 20, 3, pad_x, pad_y, 10)

func _make_wood_dock_style(pad_x: int = 14, pad_y: int = 10) -> StyleBox:
	return _make_storybook_panel(OAK_DOCK_BG, GOLD_TRIM, 18, 3, pad_x, pad_y, 7)

func _make_wood_plaque_style(pad_x: int = 12, pad_y: int = 4) -> StyleBox:
	return _make_storybook_panel(Color(0.36, 0.25, 0.14, 0.92), Color(0.76, 0.58, 0.28, 0.92), 14, 2, pad_x, pad_y, 3)

func _make_parchment_style(gold_trim: bool = false, pad_x: int = 14, pad_y: int = 10, mod: Color = Color.WHITE) -> StyleBox:
	var bg: Color = Color(0.99, 0.96, 0.87, 0.98) if gold_trim else Color(0.96, 0.92, 0.82, 0.97)
	var bd: Color = Color(0.28, 0.66, 0.32, 0.98) if gold_trim else Color(0.76, 0.58, 0.28, 0.94)
	var sb: StyleBoxFlat = _make_storybook_panel(bg * mod, bd * mod, 16, 3 if gold_trim else 2, pad_x, pad_y, 5)
	return sb

func _make_abyss_parchment_style(pad_x: int = 14, pad_y: int = 10, mod: Color = Color.WHITE) -> StyleBox:
	return _make_storybook_panel(Color(0.18, 0.11, 0.22, 0.96) * mod, Color(0.84, 0.34, 0.34) * mod, 16, 2, pad_x, pad_y, 5)

func _get_gem_tex(rarity: int) -> Texture2D:
	var r: int = clampi(rarity, 0, 4)
	var t: Texture2D = _get_tex("res://assets/ui/kr2_gem_r%d.png" % r)
	if t != null:
		return t
	return _get_tex("res://assets/sprites/loot/loot_rune.png")

func _make_star_row(stars: int, max_stars: int = 5, icon_sz: float = 20.0, sep: int = 2) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", sep)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var full_tex: Texture2D = _get_tex("res://assets/ui/kr2_star_full.png")
	var emp_tex: Texture2D = _get_tex("res://assets/ui/kr2_star_empty.png")
	for i in range(max_stars):
		var filled: bool = (i < stars)
		var st_tex: Texture2D = full_tex if filled else emp_tex
		if st_tex != null:
			hb.add_child(_make_icon_rect(st_tex, Vector2(icon_sz, icon_sz)))
		else:
			var sl: Label = Label.new()
			sl.text = "★" if filled else "☆"
			_style_outlined_label(sl, maxi(11, int(round(icon_sz * 0.8))), GOLD_TEXT if filled else Color(0.65, 0.6, 0.52), 2)
			hb.add_child(sl)
	return hb

func _make_gem_socket_badge(gem: Dictionary, locked: bool = false, sz: float = 36.0) -> Control:
	var box: Control = Control.new()
	box.custom_minimum_size = Vector2(sz, sz)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sock_tex: Texture2D = _get_tex("res://assets/ui/kr2_gem_socket.png")
	if sock_tex != null:
		var s_tr: TextureRect = _make_icon_rect(sock_tex, Vector2(sz, sz))
		box.add_child(s_tr)
	else:
		var bg_p: PanelContainer = PanelContainer.new()
		bg_p.size = Vector2(sz, sz)
		bg_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_p.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.11, 0.06, 0.92), Color(0.72, 0.54, 0.24), int(sz * 0.5), 2, 0, 0))
		box.add_child(bg_p)
	if locked:
		var ll: Label = Label.new()
		ll.size = Vector2(sz, sz)
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ll.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ll.text = "🔒"
		_style_outlined_label(ll, maxi(10, int(round(sz * 0.38))), Color(0.86, 0.8, 0.7), 2)
		box.add_child(ll)
	elif not gem.is_empty():
		var rr: int = clampi(int(gem.get("rarity", 0)), 0, 4)
		var g_tex: Texture2D = _get_gem_tex(rr)
		if g_tex != null:
			var gsz: float = round(sz * 0.74)
			var off: float = round((sz - gsz) * 0.5)
			var g_tr: TextureRect = _make_icon_rect(g_tex, Vector2(gsz, gsz))
			g_tr.position = Vector2(off, off)
			box.add_child(g_tr)
	return box

func _make_wax_seal_stamp(is_red: bool, caption: String = "", seal_sz: float = 36.0, font_sz: int = 12, text_col: Color = INK_GREEN) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spath: String = "res://assets/ui/kr2_wax_seal_red.png" if is_red else "res://assets/ui/kr2_wax_seal_green.png"
	var stex: Texture2D = _get_tex(spath)
	if stex != null:
		hb.add_child(_make_icon_rect(stex, Vector2(seal_sz, seal_sz)))
	if caption != "":
		var cl: Label = Label.new()
		cl.text = caption
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if text_col == GOLD_TEXT or text_col == CREAM_TEXT:
			_style_outlined_label(cl, font_sz, text_col, 3)
		else:
			cl.add_theme_font_size_override("font_size", font_sz)
			cl.add_theme_color_override("font_color", text_col)
		hb.add_child(cl)
	return hb

func _make_ribbon_style(pad_x: int = 24, pad_y: int = 7) -> StyleBox:
	return _make_ivory_ribbon_style(pad_x, pad_y)

func _style_outlined_label(lbl: Label, font_sz: int, col: Color, outline_sz: int = 3) -> void:
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	if outline_sz > 0:
		lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
		lbl.add_theme_constant_override("outline_size", outline_sz)

func _pick_btn_tex_by_color(accent: Color) -> String:
	var r: float = accent.r
	var g: float = accent.g
	var b: float = accent.b
	if maxf(r, maxf(g, b)) < 0.25:
		return "res://assets/ui/kr_btn_wood.png"
	if g > r * 1.12 and g >= b * 0.95:
		return "res://assets/ui/kr_btn_green.png"
	if r > g * 1.35 and r > b * 1.25:
		return "res://assets/ui/kr_btn_red.png"
	if r > 0.42 and g > 0.26 and b < 0.24:
		return "res://assets/ui/kr_btn_gold.png"
	if b > r * 1.1 and b >= g * 0.95:
		return "res://assets/ui/kr_btn_blue.png"
	return "res://assets/ui/kr_btn_wood.png"

func _make_storybook_btn_style(base_col: Color, border_col: Color, radius: int, pad_x: int, pad_y: int, pressed: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _make_storybook_panel(base_col, border_col, radius, 2, pad_x, pad_y + (2 if pressed else 0), 2 if pressed else 5)
	sb.border_width_bottom = 2 if pressed else 4
	return sb

func _pick_storybook_palette(accent: Color) -> Array[Color]:
	var r: float = accent.r
	var g: float = accent.g
	var b: float = accent.b
	if maxf(r, maxf(g, b)) < 0.25:
		return [Color(0.46, 0.34, 0.22, 0.96), Color(0.74, 0.58, 0.32)]
	if g > r * 1.12 and g >= b * 0.95:
		return [Color(0.22, 0.64, 0.30, 0.98), Color(0.84, 0.72, 0.30)]
	if r > g * 1.35 and r > b * 1.25:
		return [Color(0.80, 0.26, 0.20, 0.98), Color(0.92, 0.72, 0.32)]
	if r > 0.42 and g > 0.26 and b < 0.24:
		return [Color(0.82, 0.56, 0.16, 0.98), Color(0.98, 0.84, 0.42)]
	if b > r * 1.1 and b >= g * 0.95:
		return [Color(0.22, 0.54, 0.78, 0.98), Color(0.82, 0.72, 0.38)]
	return [Color(0.50, 0.36, 0.22, 0.96), Color(0.78, 0.60, 0.30)]

func _make_btn(txt: String, min_sz: Vector2 = Vector2(116.0, 48.0), accent: Color = Color(0.2, 0.46, 0.26), font_sz: int = 15, icon_tex: Texture2D = null, square_wood: bool = false) -> Button:
	if square_wood:
		var rb: Button = _make_ivory_round_btn(txt, maxf(48.0, minf(min_sz.x, min_sz.y)), font_sz)
		if icon_tex != null:
			rb.icon = icon_tex
			rb.expand_icon = true
		return rb
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(maxf(48.0, min_sz.x), maxf(48.0, min_sz.y))
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.98))
	b.add_theme_color_override("font_pressed_color", Color(0.96, 0.92, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(0.76, 0.72, 0.64))
	b.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	b.add_theme_constant_override("outline_size", 3)
	var pal: Array[Color] = _pick_storybook_palette(accent)
	var bg: Color = pal[0]
	var bd: Color = pal[1]
	var rad: int = 16
	b.add_theme_stylebox_override("normal", _make_storybook_btn_style(bg, bd, rad, 12, 6, false))
	b.add_theme_stylebox_override("hover", _make_storybook_btn_style(bg.lightened(0.08), bd.lightened(0.10), rad, 12, 6, false))
	b.add_theme_stylebox_override("pressed", _make_storybook_btn_style(bg.darkened(0.10), bd.darkened(0.08), rad, 12, 6, true))
	b.add_theme_stylebox_override("disabled", _make_storybook_btn_style(Color(0.56, 0.51, 0.44, 0.88), Color(0.68, 0.62, 0.52, 0.88), rad, 12, 6, true))
	if icon_tex != null:
		b.icon = icon_tex
		b.expand_icon = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_attach_press_bounce(b)
	return b

func _attach_press_bounce(btn: BaseButton, target: Control = null) -> void:
	if btn == null or btn.get_meta("_bounce_attached", false):
		return
	btn.set_meta("_bounce_attached", true)
	var tgt: Control = target if target != null else btn
	btn.button_down.connect(func () -> void:
		if not is_instance_valid(tgt) or btn.disabled:
			return
		tgt.pivot_offset = tgt.size * 0.5
		var tw := tgt.create_tween()
		tw.tween_property(tgt, "scale", Vector2(0.93, 0.93), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	var release_fn := func () -> void:
		if not is_instance_valid(tgt):
			return
		tgt.pivot_offset = tgt.size * 0.5
		var tw := tgt.create_tween()
		tw.tween_property(tgt, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	btn.button_up.connect(release_fn)
	btn.mouse_exited.connect(release_fn)

func _apply_challenge_btn_visual(btn: Button, state: String, accent: Color) -> void:
	if btn == null:
		return
	if btn.get_meta("ch_state", "") == state:
		if state == "ready":
			var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.0065)
			btn.modulate = Color(1.0 + 0.12 * pulse, 1.0 + 0.10 * pulse, 1.0 + 0.05 * pulse, 1.0)
		return
	btn.set_meta("ch_state", state)
	var rad: int = 16
	if state == "ready":
		var sb := _make_storybook_btn_style(accent.lightened(0.06), Color(1.0, 0.90, 0.42), rad, 10, 5, false)
		sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.45)
		sb.shadow_size = 5
		btn.add_theme_stylebox_override("normal", sb)
		btn.modulate = Color.WHITE
	elif state == "done":
		btn.add_theme_stylebox_override("disabled", _make_storybook_btn_style(Color(0.22, 0.44, 0.26, 0.94), Color(0.58, 0.86, 0.52, 0.95), rad, 10, 5, true))
		btn.modulate = Color(0.92, 1.0, 0.92, 1.0)
	elif state == "cd":
		btn.add_theme_stylebox_override("disabled", _make_storybook_btn_style(accent.darkened(0.45), Color(0.68, 0.64, 0.56, 0.85), rad, 10, 5, true))
		btn.modulate = Color(0.84, 0.84, 0.84, 0.92)
	else:
		btn.add_theme_stylebox_override("disabled", _make_storybook_btn_style(Color(0.50, 0.46, 0.40, 0.80), Color(0.62, 0.58, 0.50, 0.76), rad, 10, 5, true))
		btn.modulate = Color(0.74, 0.72, 0.68, 0.62)

func _make_icon_rect(tex: Texture2D, sz: Vector2) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = tex
	var source := (tex as AtlasTexture).atlas if tex is AtlasTexture else tex
	if source != null and source.resource_path.begins_with("res://assets/sprites/heroes/"):
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.custom_minimum_size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _make_res_chip(icon_path: String, fallback_sym: String, val_txt: String, col: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _make_wood_plaque_style(10, 4))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	pc.add_child(hb)
	var tex: Texture2D = _get_tex(icon_path)
	if tex != null:
		hb.add_child(_make_icon_rect(tex, Vector2(22.0, 22.0)))
	elif fallback_sym != "":
		var sl: Label = Label.new()
		sl.text = fallback_sym
		_style_outlined_label(sl, 15, col, 3)
		hb.add_child(sl)
	var vl: Label = Label.new()
	vl.text = val_txt
	_style_outlined_label(vl, 15, col, 3)
	hb.add_child(vl)
	return pc

func _build_root_layers() -> void:
	lobby_layer = Control.new()
	lobby_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(lobby_layer)

	battle_layer = Control.new()
	battle_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	battle_layer.visible = false
	add_child(battle_layer)

	arena = Arena.new()
	arena.set_anchors_preset(Control.PRESET_FULL_RECT)
	arena.pad_selected.connect(_on_pad_selected)
	arena.branch_choice_requested.connect(_open_branch_modal)
	arena.relic_choice_requested.connect(_open_relic_modal)
	arena.battle_ended.connect(_open_settlement_modal)
	arena.toast_requested.connect(_show_toast)
	arena.wave_banner_requested.connect(_show_wave_banner)
	arena.boss_interrupted.connect(_on_boss_interrupted)
	arena.hud_dirty.connect(_refresh_battle_hud)
	battle_layer.add_child(arena)

	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(modal_layer)

	toast_box = CenterContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_box.offset_top = 66.0
	toast_box.offset_bottom = 116.0
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.visible = false
	add_child(toast_box)

	toast_label = Label.new()
	toast_label.custom_minimum_size = Vector2(440.0, 48.0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.add_theme_font_size_override("font_size", 16)
	toast_label.add_theme_color_override("font_color", INK_DARK)
	toast_label.add_theme_stylebox_override("normal", _make_ribbon_style(28, 8))
	toast_box.add_child(toast_label)

func _show_toast(msg: String, col: Color = GOLD_TEXT) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if msg == "":
		toast_box.visible = false
		return
	var sm_t: Dictionary = _get_safe_margins()
	var top_y: float = float(sm_t["top"]) + 58.0
	if hud_boss_wrap != null and hud_boss_wrap.visible:
		top_y = maxf(top_y, hud_boss_wrap.offset_bottom + 4.0)
	if hud_wave_banner != null and hud_wave_banner.visible:
		top_y = maxf(top_y, hud_wave_banner.offset_bottom + 4.0)
	if hud_aim_banner != null and hud_aim_banner.visible:
		top_y = maxf(top_y, hud_aim_banner.offset_bottom + 4.0)
	var vp_h_t: float = get_viewport_rect().size.y if get_viewport() != null else 720.0
	if vp_h_t < 480.0:
		top_y = minf(top_y, vp_h_t - float(sm_t["bottom"]) - 200.0)
	toast_box.offset_top = top_y
	toast_box.offset_bottom = top_y + 52.0
	var vp_w: float = get_viewport_rect().size.x if get_viewport() != null else 1280.0
	toast_label.custom_minimum_size = Vector2(minf(maxf(280.0, vp_w - 40.0), 620.0), 48.0)
	var ts: StyleBox = _make_ribbon_style(24, 8)
	if ts is StyleBoxFlat and col != GOLD_TEXT:
		var tsf: StyleBoxFlat = (ts as StyleBoxFlat).duplicate() as StyleBoxFlat
		tsf.border_color = col.lerp(Color(0.76, 0.57, 0.24), 0.35)
		ts = tsf
	toast_label.add_theme_stylebox_override("normal", ts)
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", INK_DARK)
	toast_box.modulate.a = 0.0
	toast_box.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast_box, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(toast_box, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(func () -> void:
		toast_box.visible = false
		toast_box.modulate.a = 1.0
	)

func _show_wave_banner(wave_num: int, boss_id: String, is_dual: bool) -> void:
	if hud_wave_banner == null:
		return
	if _wave_banner_tween != null and _wave_banner_tween.is_valid():
		_wave_banner_tween.kill()
	var is_abyss: bool = is_dual or wave_num > 30
	var wb_vpad: int = 4 if get_viewport().get_visible_rect().size.y < 480.0 else 6
	hud_wave_banner.add_theme_stylebox_override("panel", _make_abyss_parchment_style(14, wb_vpad) if is_abyss else _make_parchment_style(true, 14, wb_vpad))
	var banner_title_col: Color = Color(1.0, 0.88, 0.42) if is_abyss else INK_RED
	if boss_id.begins_with("anom:"):
		var ak: String = boss_id.trim_prefix("anom:")
		var ak_short: String = I18n.t("anom_" + ak + "_short").trim_suffix(" ▸")
		hud_wave_banner_title.text = I18n.tf("banner_anom_fmt", [wave_num, ak_short])
		hud_wave_banner_sub.text = I18n.t("anom_" + ak)
		if hud_wave_banner_icon != null:
			hud_wave_banner_icon.visible = false
		banner_title_col = Color(1.0, 0.56, 0.52) if ak == "blood" else (Color(0.84, 0.62, 1.0) if ak == "rift" else Color(0.52, 0.96, 1.0))
	elif boss_id != "" and GameData.ENEMIES.has(boss_id):
		var bname: String = I18n.pick(GameData.ENEMIES[boss_id], "name")
		hud_wave_banner_title.text = I18n.tf("banner_boss_fmt", [wave_num, bname])
		var sub_k: String = "banner_boss_sub_dual" if is_dual else ("banner_boss_sub_lich" if boss_id == "lich_lord" else ("banner_boss_sub_regen" if boss_id == "abom_boss" else ("banner_boss_sub_flyer" if boss_id == "frost_wyrm" else "banner_boss_sub_gen")))
		hud_wave_banner_sub.text = I18n.t(sub_k)
		var btex: Texture2D = _foe_portrait(boss_id)
		if hud_wave_banner_icon != null:
			hud_wave_banner_icon.texture = btex
			hud_wave_banner_icon.visible = btex != null
	else:
		hud_wave_banner_title.text = I18n.t("banner_endless_start")
		hud_wave_banner_sub.text = I18n.t("banner_endless_sub")
		if hud_wave_banner_icon != null:
			hud_wave_banner_icon.visible = false
	var compact_wb_s: bool = get_viewport().get_visible_rect().size.y < 480.0
	if is_abyss:
		_style_outlined_label(hud_wave_banner_title, 12 if compact_wb_s else 14, banner_title_col, 2)
		_style_outlined_label(hud_wave_banner_sub, 10 if compact_wb_s else 11, CREAM_TEXT, 2)
	else:
		hud_wave_banner_title.add_theme_constant_override("outline_size", 0)
		hud_wave_banner_sub.add_theme_constant_override("outline_size", 0)
		hud_wave_banner_title.add_theme_color_override("font_color", banner_title_col)
		hud_wave_banner_sub.add_theme_color_override("font_color", INK_DARK)
	hud_wave_banner.visible = true
	hud_wave_banner.modulate.a = 0.0
	var wb_sz: Vector2 = hud_wave_banner.size
	if wb_sz.x <= 1.0 or wb_sz.y <= 1.0:
		wb_sz = Vector2(hud_wave_banner.offset_right - hud_wave_banner.offset_left, hud_wave_banner.offset_bottom - hud_wave_banner.offset_top)
	hud_wave_banner.pivot_offset = wb_sz * 0.5
	hud_wave_banner.scale = Vector2(0.88, 0.88)
	_wave_banner_tween = create_tween()
	_wave_banner_tween.set_parallel(true)
	_wave_banner_tween.tween_property(hud_wave_banner, "modulate:a", 1.0, 0.22)
	_wave_banner_tween.tween_property(hud_wave_banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_wave_banner_tween.chain().tween_interval(2.0)
	_wave_banner_tween.tween_property(hud_wave_banner, "modulate:a", 0.0, 0.28)
	_wave_banner_tween.tween_callback(func () -> void:
		if hud_wave_banner != null:
			hud_wave_banner.visible = false
	)

func _show_lobby() -> void:
	_cancel_held_skill()
	if arena != null:
		arena.battle_paused_by_modal = false
	_clear_modals()
	if not GameData.is_chapter_unlocked(selected_chapter):
		selected_chapter = 0
	battle_layer.visible = false
	lobby_layer.visible = true
	AudioManager.play_bgm("lobby")
	_rebuild_lobby_ui()

func _scroll_lobby_world_to(tier: int, animate: bool = true) -> void:
	if lobby_world_scroll == null or not is_instance_valid(lobby_world_scroll):
		return
	var vp_w: float = maxf(640.0, get_viewport_rect().size.x)
	var target_x: float = float(tier) * WorldMapStrip.SEG_W + WorldMapStrip.SEG_W * 0.5 - vp_w * 0.42
	var max_x: float = maxf(0.0, float(GameData.CHAPTERS.size()) * WorldMapStrip.SEG_W + WorldMapStrip.FUTURE_W - vp_w)
	var clamped_x: int = int(round(clampf(target_x, 0.0, max_x)))
	if animate:
		var tw: Tween = create_tween()
		tw.tween_property(lobby_world_scroll, "scroll_horizontal", clamped_x, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		lobby_world_scroll.scroll_horizontal = clamped_x

func _make_lobby_ivory_chip(icon_path: String, fallback_sym: String, val_txt: String, col: Color) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.99, 0.96, 0.89, 0.96), GOLD_TRIM, 16, 2, 10, 4, 3))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(hb)
	var tex: Texture2D = _get_tex(icon_path)
	if tex != null:
		hb.add_child(_make_icon_rect(tex, Vector2(20.0, 20.0)))
	elif fallback_sym != "":
		var sl: Label = Label.new()
		sl.text = fallback_sym
		sl.add_theme_font_size_override("font_size", 14)
		sl.add_theme_color_override("font_color", col)
		hb.add_child(sl)
	var vl: Label = Label.new()
	vl.text = val_txt
	vl.add_theme_font_size_override("font_size", 14)
	vl.add_theme_color_override("font_color", INK_DARK)
	hb.add_child(vl)
	return pc

func _make_lobby_dock_icon_btn(icon_path: String, caption: String, on_click: Callable, badge_count: int = 0, badge_col: Color = CORAL_RED, badge_text: String = "", compact: bool = false, tip: String = "", btn_w: float = -1.0) -> Control:
	var box: Control = Control.new()
	var w_px: float = btn_w if btn_w > 0.0 else (60.0 if compact else 74.0)
	box.custom_minimum_size = Vector2(w_px, 66.0 if compact else 68.0)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(vb)

	var ico_wrap: CenterContainer = CenterContainer.new()
	ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ico_wrap)

	var ico_circle: PanelContainer = PanelContainer.new()
	ico_circle.custom_minimum_size = Vector2(38.0, 38.0) if compact else Vector2(44.0, 44.0)
	ico_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico_circle.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.99, 0.96, 0.88, 0.98), GOLD_TRIM, 19 if compact else 22, 2, 5 if compact else 6, 5 if compact else 6, 3))
	ico_wrap.add_child(ico_circle)

	var tex: Texture2D = _get_tex(icon_path)
	if tex != null:
		ico_circle.add_child(_make_icon_rect(tex, Vector2(24.0, 24.0) if compact else Vector2(28.0, 28.0)))
	if badge_count > 0 or badge_text != "":
		var b_pill: PanelContainer = PanelContainer.new()
		b_pill.position = Vector2(w_px - 26.0, 0.0) if compact else Vector2(44.0, 0.0)
		b_pill.custom_minimum_size = Vector2(20.0, 18.0)
		b_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_pill.add_theme_stylebox_override("panel", _make_style(badge_col, Color(1.0, 0.96, 0.86), 9, 1, 4, 1))
		var b_lbl: Label = Label.new()
		b_lbl.text = badge_text if badge_text != "" else ("99+" if badge_count > 99 else str(badge_count))
		b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_outlined_label(b_lbl, 10, Color.WHITE, 2)
		b_pill.add_child(b_lbl)
		box.add_child(b_pill)

	var lbl: Label = Label.new()
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_font_size_override("font_size", 11 if compact else 12)
	lbl.add_theme_color_override("font_color", INK_DARK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl)

	var hit: Button = Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tip != "":
		hit.tooltip_text = tip
	hit.add_theme_stylebox_override("hover", _make_style(Color(0.24, 0.66, 0.30, 0.14), Color(0.24, 0.66, 0.30, 0.45), 14, 1, 0, 0))
	hit.add_theme_stylebox_override("pressed", _make_style(Color(0.24, 0.66, 0.30, 0.24), Color(0.24, 0.66, 0.30, 0.65), 14, 1, 0, 0))
	hit.pressed.connect(on_click)
	box.add_child(hit)
	_attach_press_bounce(hit, box)
	return box

static func _asc_reward_pct(asc_lv: int) -> int:
	return asc_lv * 18 + maxi(0, asc_lv - 6) * 8

func _rebuild_lobby_ui() -> void:
	var prev_scroll: int = lobby_world_scroll.scroll_horizontal if (lobby_world_scroll != null and is_instance_valid(lobby_world_scroll)) else -1
	for c in lobby_layer.get_children():
		lobby_layer.remove_child(c)
		c.queue_free()
	lobby_world_scroll = null

	var sm: Dictionary = _get_safe_margins()
	var sl: int = int(sm["left"])
	var sr: int = int(sm["right"])
	var st_top: int = int(sm["top"])
	var sb_bot: int = int(sm["bottom"])
	var vp_sz: Vector2 = get_viewport_rect().size
	var vp_h: float = maxf(320.0, vp_sz.y)
	var compact_h: bool = vp_sz.y < 480.0
	var ch_count: int = GameData.CHAPTERS.size()
	selected_chapter = clampi(selected_chapter, 0, maxi(0, ch_count - 1))

	# =========================================================================
	# 1. FULL-SCREEN SCALABLE HORIZONTAL SCROLL WORLD MAP (Lobby Plan A!)
	# =========================================================================
	lobby_world_scroll = ScrollContainer.new()
	lobby_world_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	lobby_world_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	lobby_world_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lobby_layer.add_child(lobby_world_scroll)

	var total_map_w: float = maxf(vp_sz.x, float(ch_count) * WorldMapStrip.SEG_W + WorldMapStrip.FUTURE_W)
	var map_strip: WorldMapStrip = WorldMapStrip.new()
	map_strip.custom_minimum_size = Vector2(total_map_w, vp_h)
	map_strip.size = Vector2(total_map_w, vp_h)
	map_strip.name = "WorldMapStrip"
	map_strip.selected_tier = selected_chapter
	map_strip.tex_loader = Callable(self, "_get_tex")
	lobby_world_scroll.add_child(map_strip)

	# Interactive Citadel Landmarks on the World Map (automatically scales with GameData.CHAPTERS!)
	for tier in range(ch_count):
		var cmeta: Dictionary = GameData.CHAPTERS[tier]
		var unlocked: bool = GameData.is_chapter_unlocked(tier)
		var is_sel: bool = (selected_chapter == tier)
		var node_c: Vector2 = map_strip.get_node_center(tier)
		var bw: int = int(GameData.best_waves.get(tier, 0))

		# Chapter nameplate + wave shield below each citadel
		var tag_vb: VBoxContainer = VBoxContainer.new()
		tag_vb.position = Vector2(node_c.x - 118.0, node_c.y + (36.0 if compact_h else 76.0))
		tag_vb.size = Vector2(236.0, 68.0)
		tag_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		tag_vb.add_theme_constant_override("separation", 4)
		tag_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map_strip.add_child(tag_vb)

		var nm_pill: PanelContainer = PanelContainer.new()
		nm_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		nm_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm_pill.add_theme_stylebox_override("panel", _make_ivory_pill_style(14, 4, is_sel))
		tag_vb.add_child(nm_pill)

		var nm_lbl: Label = Label.new()
		nm_lbl.text = I18n.pick(cmeta, "name")
		nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_sel:
			_style_outlined_label(nm_lbl, 14, CREAM_TEXT, 3)
		else:
			nm_lbl.add_theme_font_size_override("font_size", 14)
			nm_lbl.add_theme_color_override("font_color", INK_DARK if unlocked else INK_MID)
		nm_pill.add_child(nm_lbl)

		var sub_pill: PanelContainer = PanelContainer.new()
		sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sub_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_pill.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.99, 0.95, 0.84, 0.94), GOLD_TRIM, 12, 1, 10, 2, 2))
		tag_vb.add_child(sub_pill)

		var sub_l: Label = Label.new()
		if not unlocked:
			sub_l.text = "🔒 " + I18n.t("lobby_locked_tip")
			sub_l.add_theme_color_override("font_color", INK_MID)
		elif bw > 30:
			sub_l.text = "❂ W%d" % bw
			sub_l.add_theme_color_override("font_color", INK_PURPLE)
		elif bw == 30:
			sub_l.text = "★ W30"
			sub_l.add_theme_color_override("font_color", INK_GREEN)
		else:
			sub_l.text = "♛ W%d/30" % bw
			sub_l.add_theme_color_override("font_color", INK_GREEN)
		sub_l.add_theme_font_size_override("font_size", 12)
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_pill.add_child(sub_l)

		# Generous tap zone over each citadel landmark (clamped on compact viewports)
		var node_btn: Button = Button.new()
		node_btn.position = Vector2(node_c.x - 95.0, node_c.y - 44.0) if compact_h else Vector2(node_c.x - 115.0, node_c.y - 88.0)
		node_btn.size = Vector2(190.0, 146.0) if compact_h else Vector2(230.0, 232.0)
		node_btn.flat = true
		node_btn.focus_mode = Control.FOCUS_NONE
		node_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var node_ch_nm: String = I18n.pick(GameData.CHAPTERS[tier], "name")
		node_btn.tooltip_text = ("%s (%s W%d)" % [node_ch_nm, I18n.t("best_wave"), bw]) if (unlocked and bw > 0) else (node_ch_nm if unlocked else ("🔒 " + I18n.t("lobby_locked_tip")))
		node_btn.set_meta("chapter_node", tier)
		node_btn.add_theme_stylebox_override("hover", _make_style(Color(0.98, 0.94, 0.80, 0.10), Color(0.92, 0.78, 0.36, 0.45), 28, 2, 0, 0))
		node_btn.add_theme_stylebox_override("pressed", _make_style(Color(0.28, 0.76, 0.36, 0.16), Color(0.28, 0.76, 0.36, 0.65), 28, 2, 0, 0))
		var t_cap: int = tier
		var u_cap: bool = unlocked
		node_btn.mouse_entered.connect(func () -> void:
			if is_instance_valid(map_strip):
				map_strip.hovered_tier = t_cap
				map_strip.queue_redraw()
		)
		node_btn.mouse_exited.connect(func () -> void:
			if is_instance_valid(map_strip) and map_strip.hovered_tier == t_cap:
				map_strip.hovered_tier = -1
				map_strip.queue_redraw()
		)
		node_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("click", -4.0)
			if not u_cap:
				_show_toast("🔒 " + I18n.t("lobby_locked_tip"), Color(1.0, 0.78, 0.36))
			if selected_chapter != t_cap:
				selected_chapter = t_cap
				_rebuild_lobby_ui()
				_scroll_lobby_world_to(t_cap, true)
			else:
				_scroll_lobby_world_to(t_cap, true)
		)
		map_strip.add_child(node_btn)

	if prev_scroll >= 0:
		lobby_world_scroll.scroll_horizontal = prev_scroll
	else:
		_scroll_lobby_world_to.call_deferred(selected_chapter, false)

	# =========================================================================
	# 2. TOP BAR: Cozy Emerald Storybook Ivory Ribbon (Matches Battle Plan E!)
	# =========================================================================
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = float(sl)
	top_bar.offset_right = -float(sr)
	top_bar.offset_top = float(st_top + 4)
	top_bar.offset_bottom = float(st_top + 60)
	top_bar.add_theme_stylebox_override("panel", _make_ivory_ribbon_style(16, 6))
	lobby_layer.add_child(top_bar)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_hb)

	var crest_tex: Texture2D = _get_tex("res://assets/ui/crest_gold.png")
	if crest_tex != null:
		top_hb.add_child(_make_icon_rect(crest_tex, Vector2(36.0, 36.0)))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 0)
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = I18n.t("game_title")
	title_lbl.add_theme_font_size_override("font_size", 16 if (compact_h or vp_sz.x < 960.0) else 20)
	title_lbl.add_theme_color_override("font_color", INK_DARK)
	if compact_h or vp_sz.x < 960.0:
		title_lbl.clip_text = true
		title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "%s · %s" % [I18n.t("version_tag"), I18n.t(GameData.highest_endless_title)]
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", INK_MID)
	sub_lbl.clip_text = true
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub_lbl.visible = not compact_h and vp_sz.x >= 860.0
	title_vb.add_child(sub_lbl)

	var cp_chip: PanelContainer = _make_lobby_ivory_chip("", "⚔", "%d" % GameData.get_combat_power(), INK_GREEN)
	cp_chip.tooltip_text = I18n.t("lobby_cp_tip")
	top_hb.add_child(cp_chip)
	var soul_chip: PanelContainer = _make_lobby_ivory_chip("res://assets/sprites/loot/loot_rune.png", "◈", str(GameData.souls), INK_PURPLE)
	soul_chip.tooltip_text = I18n.t("lobby_souls_tip")
	top_hb.add_child(soul_chip)
	var dust_chip: PanelContainer = _make_lobby_ivory_chip("res://assets/ui/kr2_star_full.png", "★", str(GameData.stardust), Color(0.76, 0.48, 0.06))
	dust_chip.tooltip_text = I18n.t("lobby_dust_tip")
	top_hb.add_child(dust_chip)
	var key_chip: PanelContainer = _make_lobby_ivory_chip("res://assets/ui/chest_silver.png", "🗝", "%d / %d" % [GameData.silver_keys, GameData.gold_keys], INK_BLUE)
	key_chip.tooltip_text = I18n.t("lobby_keys_tip")
	top_hb.add_child(key_chip)

	var lang_b: Button = _make_ivory_round_btn(I18n.t("lang_btn"), 48.0, 12)
	lang_b.custom_minimum_size = Vector2(76.0, 48.0)
	lang_b.tooltip_text = I18n.t("pause_lang_tip")
	lang_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		I18n.cycle_lang()
	)
	top_hb.add_child(lang_b)
	_attach_press_bounce(lang_b)

	# =========================================================================
	# 3. LEFT / RIGHT EDGE SCROLL ARROWS + BOTTOM PAGE DOT TRACK (1 · 2 · 3 · …)
	# =========================================================================
	var left_arrow: Button = _make_ivory_round_btn("◀", 48.0, 18)
	left_arrow.tooltip_text = I18n.t("lobby_prev_ch_tip")
	left_arrow.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left_arrow.offset_left = float(sl)
	left_arrow.offset_right = float(sl + 48)
	left_arrow.offset_top = -74.0
	left_arrow.offset_bottom = -26.0
	if selected_chapter <= 0:
		left_arrow.disabled = true
		left_arrow.modulate.a = 0.38
	left_arrow.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		var next_t: int = maxi(0, selected_chapter - 1)
		if next_t != selected_chapter:
			selected_chapter = next_t
			_rebuild_lobby_ui()
		_scroll_lobby_world_to(selected_chapter, true)
	)
	lobby_layer.add_child(left_arrow)

	var right_arrow: Button = _make_ivory_round_btn("▶", 48.0, 18)
	right_arrow.tooltip_text = I18n.t("lobby_next_ch_tip")
	right_arrow.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	right_arrow.offset_left = -float(sr + 48)
	right_arrow.offset_right = -float(sr)
	right_arrow.offset_top = -74.0
	right_arrow.offset_bottom = -26.0
	right_arrow.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		var next_t: int = mini(ch_count - 1, selected_chapter + 1)
		if next_t != selected_chapter:
			selected_chapter = next_t
			_rebuild_lobby_ui()
			_scroll_lobby_world_to(selected_chapter, true)
		else:
			# Scroll slightly right to reveal the upcoming future continent mist
			var tw: Tween = create_tween()
			var max_x: int = int(maxf(0.0, total_map_w - vp_sz.x))
			tw.tween_property(lobby_world_scroll, "scroll_horizontal", max_x, 0.28).set_trans(Tween.TRANS_SINE)
	)
	lobby_layer.add_child(right_arrow)

	# Map Index Pill Track (top-center on compact_h to avoid crowding bottom dock/launch card)
	var page_pill: PanelContainer = PanelContainer.new()
	if compact_h:
		page_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
		page_pill.offset_left = -100.0
		page_pill.offset_right = 100.0
		page_pill.offset_top = float(st_top + 60)
		page_pill.offset_bottom = float(st_top + 92)
	else:
		page_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		page_pill.offset_left = -108.0
		page_pill.offset_right = 108.0
		page_pill.offset_top = -float(sb_bot + 136)
		page_pill.offset_bottom = -float(sb_bot + 92)
	page_pill.add_theme_stylebox_override("panel", _make_ivory_pill_style(12, 4, false))
	lobby_layer.add_child(page_pill)

	var page_hb: HBoxContainer = HBoxContainer.new()
	page_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	page_hb.add_theme_constant_override("separation", 6)
	page_pill.add_child(page_hb)

	for tier in range(ch_count):
		var is_cur: bool = (tier == selected_chapter)
		var dot_b: Button = Button.new()
		dot_b.text = str(tier + 1)
		dot_b.focus_mode = Control.FOCUS_NONE
		dot_b.custom_minimum_size = Vector2(30.0, 26.0) if compact_h else Vector2(36.0, 34.0)
		dot_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var dot_ch_nm: String = I18n.pick(GameData.CHAPTERS[tier], "name")
		var dot_bw_tip: int = int(GameData.best_waves.get(tier, 0))
		dot_b.tooltip_text = "%s (%s W%d)" % [dot_ch_nm, I18n.t("best_wave"), dot_bw_tip] if dot_bw_tip > 0 else dot_ch_nm
		dot_b.add_theme_font_size_override("font_size", 13)
		if is_cur:
			dot_b.add_theme_color_override("font_color", Color.WHITE)
			dot_b.add_theme_stylebox_override("normal", _make_style(IVY_GREEN, Color(0.92, 0.78, 0.34), 14, 2, 0, 0))
			dot_b.add_theme_stylebox_override("hover", _make_style(IVY_GREEN.lightened(0.08), Color(0.96, 0.84, 0.40), 14, 2, 0, 0))
		else:
			var dot_unl: bool = GameData.is_chapter_unlocked(tier)
			var dot_bw: int = int(GameData.best_waves.get(tier, 0))
			var dot_bdr: Color = INK_PURPLE if dot_bw > 30 else (GOLD_TRIM if dot_bw >= 30 else Color(0.74, 0.58, 0.30, 0.7))
			var dot_bw_px: int = 2 if dot_bw >= 30 else 1
			dot_b.add_theme_color_override("font_color", INK_PURPLE if dot_bw > 30 else INK_DARK)
			dot_b.add_theme_stylebox_override("normal", _make_style(Color(0.92, 0.87, 0.74, 0.9), dot_bdr, 14, dot_bw_px, 0, 0))
			dot_b.add_theme_stylebox_override("hover", _make_style(IVORY_BG, GOLD_TRIM, 14, dot_bw_px, 0, 0))
			if not dot_unl:
				dot_b.modulate.a = 0.58
		var t_idx: int = tier
		dot_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("click", -5.0)
			selected_chapter = t_idx
			_rebuild_lobby_ui()
			_scroll_lobby_world_to(t_idx, true)
		)
		page_hb.add_child(dot_b)

	var more_l: Label = Label.new()
	more_l.text = "···"
	more_l.add_theme_font_size_override("font_size", 13)
	more_l.add_theme_color_override("font_color", INK_MID)
	page_hb.add_child(more_l)

	# =========================================================================
	# 4. BOTTOM-LEFT: Ivy Hero Medallion + 4-Icon Floating Storybook Dock
	# =========================================================================
	var narrow_lobby: bool = compact_h or vp_sz.x < 860.0
	var ultra_narrow_lobby: bool = vp_sz.x < 760.0
	var bl_dock_wrap: Control = Control.new()
	bl_dock_wrap.name = "LobbyBottomDock"
	bl_dock_wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_dock_wrap.offset_left = float(sl)
	bl_dock_wrap.offset_right = float(sl + (298 if ultra_narrow_lobby else (356 if narrow_lobby else 416)))
	bl_dock_wrap.offset_top = -float(sb_bot + 92)
	bl_dock_wrap.offset_bottom = -float(sb_bot + 2)
	bl_dock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby_layer.add_child(bl_dock_wrap)

	var dock_bg: PanelContainer = PanelContainer.new()
	dock_bg.name = "LobbyDockBg"
	dock_bg.position = Vector2(40.0 if ultra_narrow_lobby else 44.0, 12.0)
	dock_bg.size = Vector2(256.0 if ultra_narrow_lobby else (308.0 if narrow_lobby else 360.0), 74.0)
	var d_sb: StyleBoxFlat = _make_ivory_dock_style(8 if ultra_narrow_lobby else (10 if narrow_lobby else 16), 4)
	d_sb.content_margin_left = 34 if ultra_narrow_lobby else (38 if narrow_lobby else 44)
	d_sb.content_margin_right = 8 if ultra_narrow_lobby else (10 if narrow_lobby else 16)
	dock_bg.add_theme_stylebox_override("panel", d_sb)
	bl_dock_wrap.add_child(dock_bg)

	var dock_hb: HBoxContainer = HBoxContainer.new()
	dock_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_hb.add_theme_constant_override("separation", 2)
	dock_bg.add_child(dock_hb)

	var key_total_l: int = GameData.silver_keys + GameData.gold_keys
	var has_gem_over_l: bool = false
	for ck_l in GemSystem.get_cap_status().values():
		if bool(ck_l.get("over", false)):
			has_gem_over_l = true
			break
	var shrine_ready_l: int = 0
	for t_item_l in GameData.TALENTS:
		var tid_l: String = str(t_item_l["id"])
		var tlv_l: int = GameData.get_talent_level(tid_l)
		var tcost_l: int = int(t_item_l["base_cost"]) + tlv_l * int(t_item_l["step_cost"])
		if tlv_l < int(t_item_l.get("max", 10)) and GameData.souls >= tcost_l:
			shrine_ready_l += 1
	for hk_l in GameData.HEROES.keys():
		var hst_l: int = int(GameData.hero_stars.get(str(hk_l), 1))
		if hst_l < 5 and GameData.souls >= 60 * hst_l:
			shrine_ready_l += 1
	for eid_l in GameData.ENEMIES.keys():
		var es_l: String = str(eid_l)
		if bool(GameData.codex_seen.get(es_l, false)) and not bool(GameData.codex_claimed.get(es_l, false)):
			shrine_ready_l += 1
	for am_l in GameData.ACHIEVEMENTS:
		var aid_l: String = str(am_l["id"])
		if GameData.is_achievement_unlocked(aid_l) and not bool(GameData.ach_claimed.get(aid_l, false)):
			shrine_ready_l += 1
	var patrol_ready_l: bool = GameData.get_patrol_elapsed_sec() >= 900
	var signin_ready_l: bool = not GameData.carnival_claimed_days.has(GameData.carnival_day)
	var dock_btn_w: float = 52.0 if ultra_narrow_lobby else -1.0
	var gem_ico_p: String = "res://assets/ui/kr2_gem_r4.png" if _get_tex("res://assets/ui/kr2_gem_r4.png") != null else "res://assets/ui/chest_gold.png"
	dock_hb.add_child(_make_lobby_dock_icon_btn(gem_ico_p, I18n.t("dock_forge"), func () -> void:
		AudioManager.play_sfx("click")
		_open_gem_workshop_modal()
	, key_total_l, CORAL_RED if key_total_l > 0 else Color(0.86, 0.56, 0.12), "" if key_total_l > 0 else ("!" if has_gem_over_l else ""), narrow_lobby, I18n.t("lobby_dock_forge_tip"), dock_btn_w))
	dock_hb.add_child(_make_lobby_dock_icon_btn("res://assets/ui/crest_gold.png", I18n.t("dock_shrine"), func () -> void:
		AudioManager.play_sfx("click")
		_open_shrine_modal()
	, shrine_ready_l, CORAL_RED, "", narrow_lobby, I18n.t("lobby_dock_shrine_tip"), dock_btn_w))
	var pat_ico_p: String = "res://assets/ui/kr2_hourglass.png" if _get_tex("res://assets/ui/kr2_hourglass.png") != null else "res://assets/sprites/loot/loot_rune.png"
	dock_hb.add_child(_make_lobby_dock_icon_btn(pat_ico_p, I18n.t("dock_patrol"), func () -> void:
		AudioManager.play_sfx("click")
		_open_patrol_modal()
	, 1 if patrol_ready_l else 0, Color(0.24, 0.66, 0.30), "●" if patrol_ready_l else "", narrow_lobby, I18n.t("lobby_dock_patrol_tip"), dock_btn_w))
	dock_hb.add_child(_make_lobby_dock_icon_btn("res://assets/ui/chest_open.png", I18n.t("dock_signin"), func () -> void:
		AudioManager.play_sfx("click")
		_open_carnival_modal()
	, 1 if signin_ready_l else 0, CORAL_RED, "!" if signin_ready_l else "", narrow_lobby, I18n.t("lobby_dock_signin_tip"), dock_btn_w))

	# Circular Ivy-Framed Hero Portrait Medallion (overlapping left end of dock!)
	var hmeta: Dictionary = GameData.HEROES[GameData.selected_hero]
	var h_stars: int = int(GameData.hero_stars.get(GameData.selected_hero, 1))
	var hero_med: Control = Control.new()
	hero_med.position = Vector2(0.0, 2.0)
	hero_med.size = Vector2(86.0, 86.0)
	bl_dock_wrap.add_child(hero_med)

	var h_clip: PanelContainer = PanelContainer.new()
	h_clip.position = Vector2(7.0, 7.0)
	h_clip.size = Vector2(72.0, 72.0)
	h_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	h_clip.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.26, 0.16, 0.98), Color(0, 0, 0, 0), 36, 0, 0, 0))
	h_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_med.add_child(h_clip)

	var h_port_tex: Texture2D = _get_tex(str(hmeta["portrait"]))
	if h_port_tex != null:
		var hp_tr: TextureRect = TextureRect.new()
		hp_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		hp_tr.texture = h_port_tex
		hp_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hp_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hp_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h_clip.add_child(hp_tr)

	var h_ring: StorybookLeafDecor = StorybookLeafDecor.new()
	h_ring.mode = "hero_ring"
	h_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	h_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_med.add_child(h_ring)

	var star_wrap: CenterContainer = CenterContainer.new()
	star_wrap.position = Vector2(-4.0, 68.0)
	star_wrap.size = Vector2(94.0, 18.0)
	star_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_wrap.add_child(_make_star_row(h_stars, 5, 14.0, 1))
	hero_med.add_child(star_wrap)

	var hero_hit: Button = Button.new()
	hero_hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero_hit.flat = true
	hero_hit.focus_mode = Control.FOCUS_NONE
	hero_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hero_hit.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.94, 0.68, 0.14), Color(0.96, 0.82, 0.36, 0.72), 43, 2, 0, 0))
	hero_hit.tooltip_text = I18n.tf("lobby_hero_med_tip_fmt", [I18n.pick(GameData.HEROES[GameData.selected_hero], "name"), h_stars])
	hero_hit.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_shrine_modal()
	)
	hero_med.add_child(hero_hit)
	_attach_press_bounce(hero_hit, hero_med)

	# Pre-Battle Readiness Strip (Active Hero + 1-Tap Gem Preset A/B + Ascension/Mutators badge)
	var ready_strip: HBoxContainer = HBoxContainer.new()
	ready_strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ready_strip.offset_left = float(sl + 6)
	ready_strip.offset_right = float(sl + (314 if ultra_narrow_lobby else (366 if narrow_lobby else 440)))
	ready_strip.offset_top = -float(sb_bot + 142)
	ready_strip.offset_bottom = -float(sb_bot + 94)
	ready_strip.add_theme_constant_override("separation", 6)
	ready_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby_layer.add_child(ready_strip)

	var hero_chip: PanelContainer = PanelContainer.new()
	hero_chip.name = "LobbyHeroChip"
	hero_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_chip.add_theme_stylebox_override("panel", _make_style(Color(0.97, 0.93, 0.82, 0.94), GOLD_TRIM, 12, 2, 10, 4))
	hero_chip.mouse_filter = Control.MOUSE_FILTER_PASS
	ready_strip.add_child(hero_chip)
	var hero_chip_l: Label = Label.new()
	hero_chip_l.text = "⚔ %s" % I18n.pick(hmeta, "name")
	if narrow_lobby:
		hero_chip_l.clip_text = true
		hero_chip_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hero_chip_l.custom_minimum_size = Vector2(96.0, 0.0)
	hero_chip.tooltip_text = hero_chip_l.text
	hero_chip_l.add_theme_font_size_override("font_size", 11)
	hero_chip_l.add_theme_color_override("font_color", INK_DARK)
	hero_chip_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_chip.add_child(hero_chip_l)

	var preset_ch: String = "A" if GemSystem.active_preset == 0 else "B"
	var preset_b: Button = _make_ivory_round_btn("💎 %s" % preset_ch, 48.0, 11)
	preset_b.custom_minimum_size = Vector2(64.0, 48.0)
	preset_b.tooltip_text = I18n.t("lobby_preset_tip")
	preset_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		var next_p: int = 1 - GemSystem.active_preset
		GemSystem.switch_preset(next_p)
		_rebuild_lobby_ui()
		_show_toast(I18n.tf("lobby_preset_swapped_fmt", ["A" if next_p == 0 else "B", GemSystem.get_gem_combat_power()]), Color(0.95, 0.85, 0.35))
	)
	_attach_press_bounce(preset_b)
	ready_strip.add_child(preset_b)

	var asc_r_mul: float = 1.0 + float(_asc_reward_pct(GameData.selected_ascension)) / 100.0
	var mut_s_mul: float = 1.0 + (0.35 if GameData.active_mutators.has("greed_rush") else 0.0) + (0.35 if GameData.active_mutators.has("ironclad") else 0.0) + (0.40 if GameData.active_mutators.has("frenzy_loop") else 0.0)
	var mut_d_mul: float = 1.0 + (0.25 if GameData.active_mutators.has("greed_rush") else 0.0) + (0.25 if GameData.active_mutators.has("ironclad") else 0.0) + (0.35 if GameData.active_mutators.has("frenzy_loop") else 0.0)
	var comb_s_mul: float = asc_r_mul * mut_s_mul
	var comb_d_mul: float = asc_r_mul * mut_d_mul
	var comb_tip: String = I18n.tf("lobby_reward_mult_tip_fmt", [comb_s_mul, comb_d_mul])
	if GameData.selected_ascension > 0 or GameData.active_mutators.size() > 0:
		var am_chip: Button = Button.new()
		am_chip.custom_minimum_size = Vector2(0.0, 48.0)
		am_chip.text = I18n.tf("lobby_ready_asc_mut_fmt", [GameData.selected_ascension, GameData.active_mutators.size()]) + (" · ◈×%.1f" % comb_s_mul)
		if narrow_lobby:
			am_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			am_chip.custom_minimum_size = Vector2(96.0, 48.0)
			am_chip.clip_text = true
			am_chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		am_chip.focus_mode = Control.FOCUS_NONE
		am_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		am_chip.tooltip_text = I18n.t("lobby_mut_tip") + "\n" + comb_tip
		am_chip.add_theme_font_size_override("font_size", 11)
		am_chip.add_theme_color_override("font_color", INK_RED)
		am_chip.add_theme_color_override("font_hover_color", INK_RED.darkened(0.15))
		am_chip.add_theme_stylebox_override("normal", _make_style(Color(0.98, 0.87, 0.82, 0.95), INK_RED, 12, 2, 9, 4))
		am_chip.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.92, 0.88, 1.0), INK_RED, 12, 2, 9, 4))
		am_chip.add_theme_stylebox_override("pressed", _make_style(Color(0.94, 0.80, 0.74, 0.98), INK_RED, 12, 2, 9, 4))
		am_chip.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			_open_mutator_modal()
		)
		ready_strip.add_child(am_chip)

	# =========================================================================
	# 5. BOTTOM-RIGHT: Compact Floating Launch Card for Selected Chapter!
	# =========================================================================
	var sel_meta: Dictionary = GameData.CHAPTERS[selected_chapter]
	var sel_unlocked: bool = GameData.is_chapter_unlocked(selected_chapter)
	var sel_cleared: bool = GameData.is_chapter_cleared(selected_chapter)
	var sel_bw: int = int(GameData.best_waves.get(selected_chapter, 0))
	var has_resume: bool = GameData.has_battle_checkpoint()

	var launch_card: PanelContainer = PanelContainer.new()
	launch_card.name = "LobbyLaunchCard"
	launch_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	launch_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	launch_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	launch_card.offset_left = -float(sr + (292 if ultra_narrow_lobby else (344 if narrow_lobby else 416)))
	launch_card.offset_right = -float(sr)
	var lc_bot_pad: float = float(sb_bot + (6 if compact_h else 10))
	launch_card.offset_bottom = -lc_bot_pad
	launch_card.offset_top = -lc_bot_pad
	launch_card.add_theme_stylebox_override("panel", _make_storybook_panel(IVORY_BG, GOLD_TRIM, 22, 3, 14, 8 if compact_h else 10, 8 if compact_h else 10))
	lobby_layer.add_child(launch_card)
	launch_card.modulate.a = 0.82
	var lc_tw: Tween = launch_card.create_tween()
	lc_tw.tween_property(launch_card, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var lvb: VBoxContainer = VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 4 if compact_h else 6)
	launch_card.add_child(lvb)

	# Card Header: Chapter Title + Optional Ascension Switch
	var ch_hdr: HBoxContainer = HBoxContainer.new()
	ch_hdr.add_theme_constant_override("separation", 6)
	lvb.add_child(ch_hdr)

	var ch_title: Label = Label.new()
	ch_title.text = I18n.pick(sel_meta, "name")
	ch_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_title.clip_text = true
	ch_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ch_title.mouse_filter = Control.MOUSE_FILTER_PASS
	ch_title.tooltip_text = ch_title.text
	ch_title.add_theme_font_size_override("font_size", 17)
	ch_title.add_theme_color_override("font_color", INK_DARK)
	ch_hdr.add_child(ch_title)

	if GameData.max_ascension_unlocked > 0:
		var asc_i: int = GameData.selected_ascension
		var asc_txt: String = I18n.t("asc_normal") if asc_i == 0 else I18n.tf("asc_tier_fmt", [asc_i, _asc_reward_pct(asc_i)])
		var asc_h: float = 40.0 if compact_h else 48.0
		var asc_b: Button = _make_btn(asc_txt, Vector2(124.0, asc_h), Color(0.68, 0.24, 0.20) if asc_i > 0 else Color(0.46, 0.34, 0.20), 11)
		asc_b.custom_minimum_size = Vector2(124.0, asc_h)
		asc_b.clip_text = true
		asc_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		asc_b.tooltip_text = I18n.t("lobby_asc_tip") + "\n" + comb_tip
		asc_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			GameData.selected_ascension = (GameData.selected_ascension + 1) % (GameData.max_ascension_unlocked + 1)
			GameData.save_data()
			_rebuild_lobby_ui()
		)
		ch_hdr.add_child(asc_b)
	var cur_cp_l: int = GameData.get_combat_power()
	var rec_cp_l: int = int(sel_meta["rec_cp"])
	var cp_ready: bool = cur_cp_l >= rec_cp_l
	var cp_tag: Label = Label.new()
	var bw_sfx: String = ""
	if sel_bw > 30:
		bw_sfx = " · ❂ W%d" % sel_bw
	elif sel_bw == 30:
		bw_sfx = " · ★ W30"
	elif sel_bw > 0:
		bw_sfx = " · ♛ W%d/30" % sel_bw
	cp_tag.text = "%s %d (%s)%s" % [I18n.t("rec_cp"), rec_cp_l, I18n.t("lobby_cp_ready" if cp_ready else "lobby_cp_warn"), bw_sfx]
	cp_tag.clip_text = true
	cp_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cp_tag.mouse_filter = Control.MOUSE_FILTER_PASS
	cp_tag.tooltip_text = cp_tag.text
	cp_tag.add_theme_font_size_override("font_size", 12)
	cp_tag.add_theme_color_override("font_color", INK_GREEN if cp_ready else Color(0.76, 0.34, 0.08))
	lvb.add_child(cp_tag)

	# Subtitle: Biome feature tag (hidden on compact_h to keep card uncluttered)
	if not compact_h:
		var rtag_lbl: Label = Label.new()
		rtag_lbl.text = I18n.pick(sel_meta, "ring_tag") if sel_meta.has("ring_tag") else I18n.pick(sel_meta, "desc")
		rtag_lbl.add_theme_font_size_override("font_size", 12)
		rtag_lbl.add_theme_color_override("font_color", INK_MID)
		lvb.add_child(rtag_lbl)

	# Middle Row: Boss Portrait + Visual Loot Icons + Compact Vault/Affix Chips
	var mid_info: HBoxContainer = HBoxContainer.new()
	mid_info.add_theme_constant_override("separation", 10)
	mid_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_child(mid_info)

	# Boss Portrait Mini-Badge
	var boss_box: HBoxContainer = HBoxContainer.new()
	boss_box.add_theme_constant_override("separation", 6)
	boss_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_info.add_child(boss_box)

	var boss_ico: Texture2D = _get_strip_icon(str(sel_meta.get("boss_sprite", "res://assets/sprites/enemies/infernal_walk.png")))
	if boss_ico != null:
		var b_pan: PanelContainer = PanelContainer.new()
		b_pan.custom_minimum_size = Vector2(42.0, 42.0) if compact_h else Vector2(54.0, 54.0)
		b_pan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b_pan.mouse_filter = Control.MOUSE_FILTER_PASS
		var lb_id: String = ["infernal", "frost_wyrm", "lich_lord"][clampi(selected_chapter, 0, 2)]
		b_pan.tooltip_text = "%s\n%s" % [I18n.pick(sel_meta, "boss_label"), I18n.t("codex_hint_" + lb_id)]
		b_pan.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.94, 0.88, 0.74, 0.96), Color(0.76, 0.42, 0.22, 0.85), 12 if compact_h else 14, 2, 3 if compact_h else 4, 3 if compact_h else 4, 2))
		b_pan.add_child(_make_icon_rect(boss_ico, Vector2(34.0, 34.0) if compact_h else Vector2(44.0, 44.0)))
		boss_box.add_child(b_pan)

	var boss_txt_vb: VBoxContainer = VBoxContainer.new()
	boss_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	boss_txt_vb.add_theme_constant_override("separation", 2)
	boss_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_box.add_child(boss_txt_vb)

	var bl_nm: Label = Label.new()
	bl_nm.text = "♛ " + I18n.pick(sel_meta, "boss_label")
	bl_nm.clip_text = true
	bl_nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bl_nm.tooltip_text = bl_nm.text
	bl_nm.mouse_filter = Control.MOUSE_FILTER_PASS
	bl_nm.add_theme_font_size_override("font_size", 12)
	bl_nm.add_theme_color_override("font_color", INK_RED)
	boss_txt_vb.add_child(bl_nm)

	# Visual Loot Icon Strip (gems / keys / crystals instead of walls of text!)
	var loot_hb: HBoxContainer = HBoxContainer.new()
	loot_hb.add_theme_constant_override("separation", 5)
	boss_txt_vb.add_child(loot_hb)
	var l_icons: Array = sel_meta.get("loot_icons", ["res://assets/ui/kr2_gem_r2.png", "res://assets/ui/chest_silver.png", "res://assets/sprites/loot/loot_rune.png"])
	for lp in l_icons:
		var lp_s: String = str(lp)
		var l_slot: PanelContainer = PanelContainer.new()
		l_slot.custom_minimum_size = Vector2(30.0, 30.0)
		l_slot.mouse_filter = Control.MOUSE_FILTER_PASS
		l_slot.tooltip_text = I18n.t("lobby_loot_gem_tip" if lp_s.contains("gem") else ("lobby_loot_key_tip" if lp_s.contains("chest") else "lobby_loot_soul_tip"))
		l_slot.add_theme_stylebox_override("panel", _make_style(Color(0.93, 0.88, 0.74, 0.92), Color(0.76, 0.58, 0.28, 0.75), 8, 1, 3, 3))
		var lt: Texture2D = _get_tex(lp_s)
		if lt != null:
			l_slot.add_child(_make_icon_rect(lt, Vector2(22.0, 22.0)))
		loot_hb.add_child(l_slot)

	# Compact Vault & Affix Quick Chips (right side of middle row)
	var side_pills: VBoxContainer = VBoxContainer.new()
	side_pills.alignment = BoxContainer.ALIGNMENT_CENTER
	side_pills.add_theme_constant_override("separation", 5)
	mid_info.add_child(side_pills)

	var sp_h: float = 30.0 if compact_h else 40.0
	var vault_b: Button = _make_ivory_round_btn("🪙 %s %d/2" % [I18n.t("vault_short"), GameData.vault_tickets], sp_h, 11)
	vault_b.custom_minimum_size = Vector2(108.0, sp_h)
	vault_b.clip_text = true
	vault_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vault_b.tooltip_text = ("🔒 " + I18n.t("lobby_locked_tip")) if not sel_unlocked else (I18n.t("lobby_vault_tip") if GameData.vault_tickets > 0 else I18n.t("lobby_vault_empty_tip"))
	vault_b.disabled = (not sel_unlocked) or GameData.vault_tickets <= 0
	vault_b.pressed.connect(func () -> void:
		if sel_unlocked and GameData.vault_tickets > 0:
			GameData.vault_tickets -= 1
			GameData.save_data()
			AudioManager.play_sfx("coin")
			_enter_battle(selected_chapter, false, true)
	)
	_attach_press_bounce(vault_b)
	side_pills.add_child(vault_b)

	var mut_b: Button = _make_ivory_round_btn("☠ %s (%d)" % [I18n.t("affix_short"), GameData.active_mutators.size()], sp_h, 11)
	mut_b.custom_minimum_size = Vector2(108.0, sp_h)
	mut_b.clip_text = true
	mut_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mut_b.tooltip_text = I18n.t("lobby_mut_tip") + "\n" + comb_tip
	if GameData.active_mutators.size() > 0:
		mut_b.add_theme_color_override("font_color", INK_RED)
		mut_b.add_theme_stylebox_override("normal", _make_style(Color(0.98, 0.86, 0.82, 0.98), INK_RED, 16, 2, 10, 4))
		mut_b.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.91, 0.87, 1.0), INK_RED, 16, 2, 10, 4))
	mut_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_mutator_modal()
	)
	_attach_press_bounce(mut_b)
	side_pills.add_child(mut_b)

	# Bottom Primary CTA Row: Prominent PLAY + CONTINUE / ENDLESS
	var cta_hb: HBoxContainer = HBoxContainer.new()
	cta_hb.add_theme_constant_override("separation", 6 if compact_h else 8)
	lvb.add_child(cta_hb)

	var play_btn: Button = _make_btn(
		I18n.t("start_campaign"),
		Vector2(104.0 if compact_h else 146.0, 48.0),
		Color(0.20, 0.62, 0.28) if sel_unlocked else Color(0.2, 0.2, 0.2),
		13 if compact_h else 15
	)
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.clip_text = true
	play_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	play_btn.disabled = not sel_unlocked
	if not sel_unlocked:
		play_btn.tooltip_text = I18n.t("chapter_locked_tip")
	else:
		play_btn.tooltip_text = I18n.tf("lobby_play_ready_tip_fmt", [I18n.pick(GameData.CHAPTERS[selected_chapter], "name"), I18n.t("start_campaign")])
	var sel_cap: int = selected_chapter
	play_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_enter_battle(sel_cap, false, false)
	)
	cta_hb.add_child(play_btn)

	if has_resume:
		var res_btn: Button = _make_btn(I18n.t("resume_battle"), Vector2(98.0 if compact_h else 128.0, 48.0), Color(0.76, 0.50, 0.14), 12 if compact_h else 14)
		res_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		res_btn.clip_text = true
		res_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var ck_preview: Dictionary = GameData.load_battle_checkpoint()
		if not ck_preview.is_empty():
			var ck_tier: int = clampi(int(ck_preview.get("chapter_tier", 0)), 0, GameData.CHAPTERS.size() - 1)
			res_btn.tooltip_text = I18n.tf("resume_checkpoint_tip_fmt", [I18n.pick(GameData.CHAPTERS[ck_tier], "name"), int(ck_preview.get("wave", 1))])
		else:
			res_btn.tooltip_text = res_btn.text
		res_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("click", -4.0)
			var st: Dictionary = GameData.load_battle_checkpoint()
			if not st.is_empty():
				lobby_layer.visible = false
				battle_layer.visible = true
				_rebuild_battle_hud()
				arena.restore_battle(st)
				_refresh_battle_hud()
		)
		cta_hb.add_child(res_btn)
		if sel_cleared:
			var end_mini: Button = _make_btn("❂", Vector2(48.0, 48.0), Color(0.76, 0.24, 0.18), 16)
			end_mini.tooltip_text = I18n.t("direct_endless")
			end_mini.pressed.connect(func () -> void:
				AudioManager.play_sfx("horn")
				_enter_battle(sel_cap, true, false)
			)
			cta_hb.add_child(end_mini)
	else:
		var end_btn: Button = _make_btn(
			I18n.t("direct_endless") if sel_cleared else I18n.t("direct_endless_locked"),
			Vector2(104.0 if compact_h else 138.0, 48.0),
			Color(0.76, 0.24, 0.18) if sel_cleared else Color(0.2, 0.2, 0.2),
			11 if compact_h else 12
		)
		end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_btn.clip_text = true
		end_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		end_btn.disabled = not sel_cleared
		if not sel_cleared:
			end_btn.tooltip_text = I18n.t("lobby_endless_locked_tip")
		else:
			end_btn.tooltip_text = I18n.t("lobby_endless_ready_tip")
		end_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("horn")
			_enter_battle(sel_cap, true, false)
		)
		cta_hb.add_child(end_btn)

func _enter_battle(tier: int, direct_endless: bool, is_vault: bool) -> void:
	_clear_modals()
	lobby_layer.visible = false
	battle_layer.visible = true
	_rebuild_battle_hud()
	arena.start_battle(tier, direct_endless, is_vault)
	_refresh_battle_hud()

func _rebuild_battle_hud() -> void:
	_cancel_held_skill()
	_last_hud_wave_tip_k = ""
	_last_hud_cap_tip_k = ""
	_last_hud_soul_tip_k = ""
	_last_boss_tip_k = ""
	_last_hero_tip_k = ""
	_last_hud_gold = -1
	for c in battle_layer.get_children():
		if c != arena:
			c.queue_free()

	var sm: Dictionary = _get_safe_margins()
	var sl: int = int(sm["left"])
	var sr: int = int(sm["right"])
	var st_top: int = int(sm["top"])
	var sb_bot: int = int(sm["bottom"])

	# =========================================================================
	# 1. TOP-CENTER: Cozy Emerald Storybook Ivory Ribbon (Single-Row Slim HUD)
	#    Frees the entire top-left corner for maximum mobile battlefield view!
	# =========================================================================
	var vp_w: float = get_viewport_rect().size.x
	var compact_top: bool = vp_w < 1100.0
	var ultra_narrow_top: bool = vp_w < 760.0
	var top_wrap: Control = Control.new()
	if compact_top:
		top_wrap.set_anchors_preset(Control.PRESET_TOP_LEFT)
		top_wrap.offset_left = float(sl)
		top_wrap.offset_right = float(sl) + minf(548.0, vp_w - float(sl + sr) - 224.0)
	else:
		top_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
		top_wrap.offset_left = -324.0
		top_wrap.offset_right = 324.0
	top_wrap.offset_top = float(st_top + 4)
	top_wrap.offset_bottom = float(st_top + 54)
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(top_wrap)

	var rib_decor: StorybookLeafDecor = StorybookLeafDecor.new()
	rib_decor.mode = "ribbon"
	rib_decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	rib_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_wrap.add_child(rib_decor)

	var top_ribbon: PanelContainer = PanelContainer.new()
	top_ribbon.position = Vector2(12.0 if compact_top else 16.0, 2.0)
	top_ribbon.size = Vector2((top_wrap.offset_right - top_wrap.offset_left - 24.0) if compact_top else 616.0, 46.0)
	top_ribbon.add_theme_stylebox_override("panel", _make_ivory_ribbon_style(12 if compact_top else 18, 4))
	top_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_wrap.add_child(top_ribbon)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_theme_constant_override("separation", 4 if ultra_narrow_top else (6 if compact_top else 10))
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_ribbon.add_child(top_hb)

	# Wave badge
	var wave_ico: Label = Label.new()
	wave_ico.text = "⚑"
	wave_ico.add_theme_font_size_override("font_size", 16)
	wave_ico.add_theme_color_override("font_color", INK_GREEN)
	wave_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_child(wave_ico)

	hud_wave_lbl = Label.new()
	hud_wave_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_wave_lbl.add_theme_font_size_override("font_size", 13 if ultra_narrow_top else 15)
	hud_wave_lbl.add_theme_color_override("font_color", INK_DARK)
	hud_wave_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	top_hb.add_child(hud_wave_lbl)

	var _add_top_sep := func () -> void:
		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(1.5, 22.0)
		sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sep.color = Color(0.76, 0.58, 0.28, 0.45)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_hb.add_child(sep)

	_add_top_sep.call()

	# Monster-cap coral bar with skull emblem
	var cap_row: HBoxContainer = HBoxContainer.new()
	cap_row.add_theme_constant_override("separation", 4)
	cap_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_child(cap_row)

	hud_skull_icon = null
	var skull_tex: Texture2D = _get_tex("res://assets/ui/kr_skull_badge.png")
	if skull_tex != null:
		hud_skull_icon = _make_icon_rect(skull_tex, Vector2(24.0, 24.0))
		cap_row.add_child(hud_skull_icon)

	var cap_box: Control = Control.new()
	cap_box.custom_minimum_size = Vector2(74.0 if ultra_narrow_top else (90.0 if compact_top else 114.0), 24.0)
	cap_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap_box.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_cap_box = cap_box
	cap_row.add_child(cap_box)

	hud_cap_bar = ProgressBar.new()
	hud_cap_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_cap_bar.max_value = 100.0
	hud_cap_bar.value = 0.0
	hud_cap_bar.show_percentage = false
	hud_cap_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap_style_ok = _make_style(Color(0.24, 0.66, 0.34), Color(0.58, 0.90, 0.62), 11, 1, 0, 0)
	_cap_style_warn = _make_style(Color(0.88, 0.58, 0.14), Color(1.0, 0.84, 0.42), 11, 1, 0, 0)
	_cap_style_danger = _make_style(CORAL_RED, Color(1.0, 0.66, 0.52), 11, 1, 0, 0)
	_cap_style_stage = 0
	hud_cap_bar.add_theme_stylebox_override("background", _make_style(Color(0.30, 0.19, 0.11, 0.88), Color(0.76, 0.58, 0.28, 0.85), 11, 1, 0, 0))
	hud_cap_bar.add_theme_stylebox_override("fill", _cap_style_ok)
	_danger_vignette = DangerVignetteOverlay.new()
	_danger_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_vignette.visible = false
	battle_layer.add_child(_danger_vignette)
	cap_box.add_child(hud_cap_bar)

	hud_cap_lbl = Label.new()
	hud_cap_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_cap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_cap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(hud_cap_lbl, 13, Color.WHITE, 3)
	cap_box.add_child(hud_cap_lbl)

	hud_holy_lbl = Label.new()
	hud_holy_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_holy_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_style_outlined_label(hud_holy_lbl, 14, Color(0.28, 0.78, 0.72), 2)
	cap_row.add_child(hud_holy_lbl)

	_add_top_sep.call()

	# Gold counter
	var gold_hb: HBoxContainer = HBoxContainer.new()
	gold_hb.add_theme_constant_override("separation", 4)
	gold_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	gold_hb.mouse_filter = Control.MOUSE_FILTER_PASS
	top_hb.add_child(gold_hb)

	var pouch_tex: Texture2D = _get_tex("res://assets/ui/kr_coin_pouch.png")
	if pouch_tex != null:
		gold_hb.add_child(_make_icon_rect(pouch_tex, Vector2(24.0, 24.0)))

	hud_gold_lbl = Label.new()
	hud_gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_gold_lbl.add_theme_font_size_override("font_size", 13 if ultra_narrow_top else 15)
	hud_gold_lbl.add_theme_color_override("font_color", Color(0.56, 0.31, 0.04))
	hud_gold_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	gold_hb.add_child(hud_gold_lbl)

	_add_top_sep.call()

	# Soul crystal & hammer counter
	var soul_hb: HBoxContainer = HBoxContainer.new()
	soul_hb.add_theme_constant_override("separation", 4)
	soul_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	soul_hb.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_soul_hb = soul_hb
	top_hb.add_child(soul_hb)

	var rune_tex: Texture2D = _get_tex("res://assets/sprites/loot/loot_rune.png")
	if rune_tex != null:
		soul_hb.add_child(_make_icon_rect(rune_tex, Vector2(22.0, 22.0)))

	hud_soul_lbl = Label.new()
	hud_soul_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_soul_lbl.add_theme_font_size_override("font_size", 12 if ultra_narrow_top else 14)
	hud_soul_lbl.add_theme_color_override("font_color", INK_BLUE)
	hud_soul_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soul_hb.add_child(hud_soul_lbl)

	# Dynamic Combo / Aura / Overload / Endless Anomaly Pill (below top ribbon)
	hud_status_pill = PanelContainer.new()
	hud_status_pill.position = Vector2(float(sl), float(st_top + 60))
	hud_status_pill.set_meta("st_top", st_top)
	hud_status_pill.set_meta("sl", sl)
	hud_status_pill.add_theme_stylebox_override("panel", _make_ivory_pill_style(12, 5, false))
	hud_status_pill.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_status_pill.visible = false
	battle_layer.add_child(hud_status_pill)

	var st_vb: VBoxContainer = VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 2)
	st_vb.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_status_pill.add_child(st_vb)

	hud_aura_lbl = Label.new()
	hud_aura_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_aura_lbl.tooltip_text = I18n.t("hud_aura_tip")
	hud_aura_lbl.add_theme_font_size_override("font_size", 12)
	hud_aura_lbl.add_theme_color_override("font_color", Color(0.58, 0.34, 0.04))
	hud_aura_lbl.visible = false
	st_vb.add_child(hud_aura_lbl)

	hud_overload_lbl = Label.new()
	hud_overload_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_overload_lbl.tooltip_text = I18n.t("hud_overload_tip")
	hud_overload_lbl.add_theme_font_size_override("font_size", 12)
	hud_overload_lbl.add_theme_color_override("font_color", Color(0.08, 0.44, 0.62))
	hud_overload_lbl.visible = false
	st_vb.add_child(hud_overload_lbl)

	hud_combo_lbl = Label.new()
	hud_combo_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_combo_lbl.add_theme_font_size_override("font_size", 13)
	hud_combo_lbl.add_theme_color_override("font_color", Color(0.66, 0.34, 0.04))
	st_vb.add_child(hud_combo_lbl)

	var _st_compact: bool = get_viewport().get_visible_rect().size.y < 480.0
	var st_br_parent: Control = st_vb
	if _st_compact:
		var br_hb: HBoxContainer = HBoxContainer.new()
		br_hb.add_theme_constant_override("separation", 6)
		br_hb.mouse_filter = Control.MOUSE_FILTER_PASS
		st_vb.add_child(br_hb)
		st_br_parent = br_hb

	hud_bonds_btn = Button.new()
	hud_bonds_btn.flat = true
	hud_bonds_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_bonds_btn.focus_mode = Control.FOCUS_NONE
	hud_bonds_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_bonds_btn.tooltip_text = I18n.t("hud_bonds_tip")
	hud_bonds_btn.add_theme_font_size_override("font_size", 11 if _st_compact else 12)
	hud_bonds_btn.add_theme_color_override("font_color", Color(0.18, 0.44, 0.22))
	hud_bonds_btn.add_theme_color_override("font_hover_color", Color(0.10, 0.34, 0.14))
	hud_bonds_btn.visible = false
	hud_bonds_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_open_tactical_status_modal()
	)
	st_br_parent.add_child(hud_bonds_btn)

	hud_relics_btn = Button.new()
	hud_relics_btn.flat = true
	hud_relics_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_relics_btn.focus_mode = Control.FOCUS_NONE
	hud_relics_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_relics_btn.tooltip_text = I18n.t("hud_relics_tip")
	hud_relics_btn.add_theme_font_size_override("font_size", 11 if _st_compact else 12)
	hud_relics_btn.add_theme_color_override("font_color", Color(0.58, 0.34, 0.06))
	hud_relics_btn.add_theme_color_override("font_hover_color", Color(0.42, 0.22, 0.02))
	hud_relics_btn.visible = false
	hud_relics_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_open_tactical_status_modal()
	)
	st_br_parent.add_child(hud_relics_btn)

	hud_mythic_btn = Button.new()
	hud_mythic_btn.text = I18n.t("mythic_ready_short")
	hud_mythic_btn.tooltip_text = I18n.t("mythic_ready_tip")
	hud_mythic_btn.focus_mode = Control.FOCUS_NONE
	hud_mythic_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_mythic_btn.add_theme_font_size_override("font_size", 11 if _st_compact else 12)
	hud_mythic_btn.add_theme_color_override("font_color", Color(0.56, 0.24, 0.02))
	hud_mythic_btn.add_theme_stylebox_override("normal", _make_style(Color(1.0, 0.92, 0.62, 0.96), Color(0.84, 0.56, 0.10), 10, 2, 7, 1))
	hud_mythic_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.96, 0.76, 1.0), Color(0.96, 0.72, 0.18), 10, 2, 7, 1))
	hud_mythic_btn.visible = false
	hud_mythic_btn.pressed.connect(func () -> void:
		if _mythic_ready_pad >= 0 and arena != null:
			AudioManager.play_sfx("click", -4.0)
			_open_pad_dialog(_mythic_ready_pad)
	)
	st_br_parent.add_child(hud_mythic_btn)

	hud_anomaly_lbl = Button.new()
	hud_anomaly_lbl.flat = true
	hud_anomaly_lbl.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_anomaly_lbl.focus_mode = Control.FOCUS_NONE
	hud_anomaly_lbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_anomaly_lbl.clip_text = _st_compact
	if _st_compact:
		hud_anomaly_lbl.custom_minimum_size = Vector2(148.0, 0.0)
	hud_anomaly_lbl.add_theme_font_size_override("font_size", 11 if _st_compact else 12)
	hud_anomaly_lbl.add_theme_color_override("font_color", INK_RED)
	hud_anomaly_lbl.add_theme_color_override("font_hover_color", INK_RED.darkened(0.18))
	hud_anomaly_lbl.visible = false
	hud_anomaly_lbl.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_open_tactical_status_modal()
	)
	st_vb.add_child(hud_anomaly_lbl)

	# =========================================================================
	# 2. TOP-RIGHT: 4 Round Ivory & Gold Storybook Utility Buttons
	# =========================================================================
	var tr_hb: HBoxContainer = HBoxContainer.new()
	tr_hb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_hb.offset_left = -float(sr + 220)
	tr_hb.offset_right = -float(sr)
	tr_hb.offset_top = float(st_top + 6)
	tr_hb.offset_bottom = float(st_top + 54)
	tr_hb.alignment = BoxContainer.ALIGNMENT_END
	tr_hb.add_theme_constant_override("separation", 6)
	battle_layer.add_child(tr_hb)

	hud_zoom_btn = _make_ivory_round_btn("🔍\n%d%%" % int(round(arena.get_default_zoom() * 100.0)), 48.0, 11)
	hud_zoom_btn.tooltip_text = I18n.t("zoom_camera_controls")
	hud_zoom_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		arena.cycle_zoom_preset()
		_refresh_live_counters()
	)
	tr_hb.add_child(hud_zoom_btn)

	hud_dps_btn = _make_ivory_round_btn("📊", 48.0, 18)
	hud_dps_btn.tooltip_text = I18n.t("dps_meter_tip")
	hud_dps_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		dps_panel_open = not dps_panel_open
		dps_panel.visible = dps_panel_open
		_refresh_battle_hud()
	)
	tr_hb.add_child(hud_dps_btn)

	hud_speed_btn = _make_ivory_round_btn("⏩\n1.0x", 48.0, 11)
	hud_speed_btn.tooltip_text = I18n.t("speed_btn_tip")
	hud_speed_btn.pressed.connect(_cycle_battle_speed)
	tr_hb.add_child(hud_speed_btn)

	var menu_b: Button = _make_ivory_round_btn("⚙", 48.0, 20)
	menu_b.tooltip_text = I18n.t("pause_btn_tip")
	menu_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		_open_pause_modal()
	)
	tr_hb.add_child(menu_b)

	# Top-Center Boss HP Crimson Bar (docked neatly below top ribbon when active)
	hud_boss_wrap = PanelContainer.new()
	hud_boss_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	var bw_hw: float = minf(210.0, vp_w * 0.5 - 16.0)
	hud_boss_wrap.offset_left = -bw_hw
	hud_boss_wrap.offset_right = bw_hw
	hud_boss_wrap.offset_top = float(st_top + 58)
	hud_boss_wrap.offset_bottom = float(st_top + 96)
	_boss_wrap_normal_sb = _make_ivory_ribbon_style(6, 5)
	_boss_wrap_warn_sb = _make_ivory_ribbon_style(6, 5)
	_boss_wrap_warn_sb.set_border_width_all(3)
	_boss_badge_warn_sb = _make_style(Color(0.42, 0.08, 0.06, 0.94), Color(1.0, 0.78, 0.24), 8, 2, 6, 1)
	_boss_badge_delay_sb = _make_style(Color(0.10, 0.34, 0.18, 0.94), Color(1.0, 0.88, 0.32), 8, 2, 6, 1)
	hud_boss_wrap.add_theme_stylebox_override("panel", _boss_wrap_normal_sb)
	hud_boss_wrap.visible = false
	battle_layer.add_child(hud_boss_wrap)

	var boss_inner: Control = Control.new()
	hud_boss_wrap.add_child(boss_inner)

	_boss_prog_fill_crimson = _make_style(CORAL_RED, Color(1.0, 0.80, 0.36), 12, 1, 0, 0)
	_boss_prog_fill_xp = _make_style(Color(0.16, 0.62, 0.82), Color(0.58, 0.96, 1.0), 12, 1, 0, 0)
	_boss_prog_fill_bounty = _make_style(Color(0.84, 0.56, 0.12), Color(1.0, 0.90, 0.44), 12, 1, 0, 0)
	_boss_prog_fill_kind = "crimson"
	_boss_trail_ratio = 100.0
	_boss_trail_id = ""

	hud_boss_trail_prog = ProgressBar.new()
	hud_boss_trail_prog.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_trail_prog.max_value = 100.0
	hud_boss_trail_prog.value = 100.0
	hud_boss_trail_prog.show_percentage = false
	hud_boss_trail_prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_boss_trail_prog.add_theme_stylebox_override("background", _make_style(Color(0.24, 0.13, 0.08, 0.92), Color(0.64, 0.42, 0.18), 12, 1, 0, 0))
	hud_boss_trail_prog.add_theme_stylebox_override("fill", _make_style(Color(1.0, 0.93, 0.72, 0.85), Color(1.0, 0.96, 0.82, 0.90), 12, 1, 0, 0))
	boss_inner.add_child(hud_boss_trail_prog)

	hud_boss_prog = ProgressBar.new()
	hud_boss_prog.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_prog.max_value = 100.0
	hud_boss_prog.value = 100.0
	hud_boss_prog.show_percentage = false
	hud_boss_prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_boss_prog.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	hud_boss_prog.add_theme_stylebox_override("fill", _boss_prog_fill_crimson)
	boss_inner.add_child(hud_boss_prog)

	for tick_frac in [0.25, 0.50, 0.75]:
		var tick_r: ColorRect = ColorRect.new()
		tick_r.anchor_left = tick_frac
		tick_r.anchor_right = tick_frac
		tick_r.anchor_top = 0.0
		tick_r.anchor_bottom = 1.0
		tick_r.offset_left = -0.5
		tick_r.offset_right = 0.5
		tick_r.offset_top = 3.0
		tick_r.offset_bottom = -3.0
		tick_r.color = Color(0.14, 0.08, 0.04, 0.42)
		tick_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boss_inner.add_child(tick_r)

	hud_boss_shield_bar = ColorRect.new()
	hud_boss_shield_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud_boss_shield_bar.offset_left = 4.0
	hud_boss_shield_bar.offset_right = 4.0
	hud_boss_shield_bar.offset_top = 1.0
	hud_boss_shield_bar.offset_bottom = 4.0
	hud_boss_shield_bar.color = Color(0.46, 0.92, 1.0, 0.94)
	hud_boss_shield_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_boss_shield_bar.visible = false
	boss_inner.add_child(hud_boss_shield_bar)

	hud_boss_btn = Button.new()
	hud_boss_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_btn.tooltip_text = I18n.t("boss_bar_tip")
	hud_boss_btn.flat = true
	hud_boss_btn.focus_mode = Control.FOCUS_NONE
	hud_boss_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_boss_btn.expand_icon = true
	hud_boss_btn.clip_text = true
	hud_boss_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_boss_btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud_boss_btn.add_theme_constant_override("icon_max_width", 30)
	hud_boss_btn.add_theme_font_size_override("font_size", 13)
	hud_boss_btn.add_theme_color_override("font_color", Color.WHITE)
	hud_boss_btn.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	hud_boss_btn.add_theme_constant_override("outline_size", 3)
	hud_boss_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		arena.focus_active_boss()
	)
	boss_inner.add_child(hud_boss_btn)
	_attach_press_bounce(hud_boss_btn, hud_boss_wrap)

	hud_boss_cast_badge = Label.new()
	hud_boss_cast_badge.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	hud_boss_cast_badge.offset_left = -114.0
	hud_boss_cast_badge.offset_right = -6.0
	hud_boss_cast_badge.offset_top = -13.0
	hud_boss_cast_badge.offset_bottom = 13.0
	hud_boss_cast_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_boss_cast_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_boss_cast_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(hud_boss_cast_badge, 12, Color(1.0, 0.92, 0.42), 3)
	hud_boss_cast_badge.add_theme_stylebox_override("normal", _boss_badge_warn_sb)
	hud_boss_cast_badge.visible = false
	boss_inner.add_child(hud_boss_cast_badge)

	hud_boss_cast_bar = ColorRect.new()
	hud_boss_cast_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud_boss_cast_bar.offset_left = 4.0
	hud_boss_cast_bar.offset_right = 4.0
	hud_boss_cast_bar.offset_top = -3.0
	hud_boss_cast_bar.offset_bottom = 0.0
	hud_boss_cast_bar.color = Color(1.0, 0.80, 0.24, 0.92)
	hud_boss_cast_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_boss_cast_bar.visible = false
	boss_inner.add_child(hud_boss_cast_bar)

	# Boss Arrival & Endless Milestone Parchment Banner
	hud_wave_banner = PanelContainer.new()
	hud_wave_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	var hud_vp: Vector2 = get_viewport().get_visible_rect().size
	var wb_hw: float = minf(195.0, hud_vp.x * 0.5 - 80.0)
	hud_wave_banner.offset_left = -wb_hw
	hud_wave_banner.offset_right = wb_hw
	var compact_wb: bool = hud_vp.y < 480.0
	hud_wave_banner.offset_top = float(st_top + (98 if compact_wb else 102))
	hud_wave_banner.offset_bottom = float(st_top + (144 if compact_wb else 148))
	hud_wave_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_wave_banner.visible = false
	battle_layer.add_child(hud_wave_banner)
	var wb_hb: HBoxContainer = HBoxContainer.new()
	wb_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	wb_hb.add_theme_constant_override("separation", 8 if compact_wb else 10)
	wb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_wave_banner.add_child(wb_hb)
	hud_wave_banner_icon = TextureRect.new()
	hud_wave_banner_icon.custom_minimum_size = Vector2(26.0, 26.0) if compact_wb else Vector2(32.0, 32.0)
	hud_wave_banner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud_wave_banner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud_wave_banner_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_hb.add_child(hud_wave_banner_icon)
	var wb_vb: VBoxContainer = VBoxContainer.new()
	wb_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wb_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	wb_vb.add_theme_constant_override("separation", 1)
	wb_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_hb.add_child(wb_vb)
	hud_wave_banner_title = Label.new()
	hud_wave_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_wave_banner_title.add_theme_font_size_override("font_size", 12 if compact_wb else 14)
	hud_wave_banner_title.clip_text = true
	hud_wave_banner_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_wave_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_vb.add_child(hud_wave_banner_title)
	hud_wave_banner_sub = Label.new()
	hud_wave_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_wave_banner_sub.add_theme_font_size_override("font_size", 10 if compact_wb else 11)
	hud_wave_banner_sub.clip_text = true
	hud_wave_banner_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_wave_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_vb.add_child(hud_wave_banner_sub)

	# Aiming Ivory Banner (clamped to viewport width; shifts below boss bar when active)
	var aim_hw: float = minf(220.0, hud_vp.x * 0.5 - 24.0)
	hud_aim_banner = Label.new()
	hud_aim_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_aim_banner.offset_left = -aim_hw
	hud_aim_banner.offset_right = aim_hw
	hud_aim_banner.offset_top = float(st_top + 58)
	hud_aim_banner.offset_bottom = float(st_top + 100)
	hud_aim_banner.set_meta("st_top", st_top)
	hud_aim_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_aim_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_aim_banner.text = I18n.t("bullet_time_tip")
	hud_aim_banner.clip_text = true
	hud_aim_banner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_aim_banner.add_theme_font_size_override("font_size", 12 if compact_wb else 15)
	hud_aim_banner.add_theme_color_override("font_color", INK_DARK)
	hud_aim_banner.add_theme_stylebox_override("normal", _make_ivory_ribbon_style(12 if compact_wb else 20, 4 if compact_wb else 6))
	hud_aim_banner.visible = false
	battle_layer.add_child(hud_aim_banner)

	# Top-Right Collapsible Storybook DPS Card
	dps_panel = PanelContainer.new()
	dps_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var dps_w: int = 244 if hud_vp.x < 1060.0 else 296
	dps_panel.offset_left = -float(sr + dps_w)
	dps_panel.offset_right = -float(sr)
	dps_panel.offset_top = float(st_top + 60)
	var dps_bot_pad_init: int = 108 if hud_vp.x < 1180.0 else 64
	dps_panel.offset_bottom = minf(float(st_top + 332), get_viewport_rect().size.y - float(sb_bot + dps_bot_pad_init))
	dps_panel.set_meta("st_top", st_top)
	dps_panel.set_meta("sb_bot", sb_bot)
	dps_panel.visible = dps_panel_open
	dps_panel.add_theme_stylebox_override("panel", _make_storybook_panel(IVORY_BG, GOLD_TRIM, 18, 3, 10, 8, 8))
	battle_layer.add_child(dps_panel)

	# =========================================================================
	# 3. BOTTOM-CENTER FLOATING STORYBOOK DOCK (Plan E Signature Layout!)
	#    Leaves bottom-left & bottom-right battlefield edges open and airy.
	# =========================================================================
	var dock_shift_x: float = -46.0 if ultra_narrow_top else 0.0
	var dock_wrap: Control = Control.new()
	dock_wrap.name = "BattleBottomDock"
	dock_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock_wrap.offset_left = -258.0 + dock_shift_x
	dock_wrap.offset_right = 258.0 + dock_shift_x
	dock_wrap.offset_top = -float(sb_bot + 90)
	dock_wrap.offset_bottom = -float(sb_bot + 2)
	dock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(dock_wrap)

	# Ivory capsule dock backdrop (symmetrical between hero medallion & next-wave orb)
	var dock_capsule: PanelContainer = PanelContainer.new()
	dock_capsule.position = Vector2(18.0, 9.0)
	dock_capsule.size = Vector2(458.0 if ultra_narrow_top else 466.0, 74.0)
	dock_capsule.add_theme_stylebox_override("panel", _make_ivory_dock_style(14, 6))
	dock_capsule.mouse_filter = Control.MOUSE_FILTER_PASS
	dock_wrap.add_child(dock_capsule)

	# Hand-painted emerald ivy vine accents hugging the dock
	var dock_vines: StorybookLeafDecor = StorybookLeafDecor.new()
	dock_vines.mode = "dock"
	dock_vines.set_anchors_preset(Control.PRESET_FULL_RECT)
	dock_vines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_wrap.add_child(dock_vines)

	# (A) Circular Ivy-Framed Hero Medallion (projects gracefully above left end)
	var hero_box: Control = Control.new()
	hero_box.position = Vector2(2.0, 2.0)
	hero_box.size = Vector2(84.0, 84.0)
	dock_wrap.add_child(hero_box)

	var hero_clip: PanelContainer = PanelContainer.new()
	hud_hero_clip = hero_clip
	hero_clip.position = Vector2(6.0, 6.0)
	hero_clip.size = Vector2(72.0, 72.0)
	hero_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	hero_clip.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.26, 0.16, 0.98), Color(0, 0, 0, 0), 36, 0, 0, 0))
	hero_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(hero_clip)

	var h_port_tex: Texture2D = _get_tex(str(GameData.HEROES[GameData.selected_hero]["portrait"]))
	if h_port_tex != null:
		var hp_tr: TextureRect = TextureRect.new()
		hp_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		hp_tr.texture = h_port_tex
		hp_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hp_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hp_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero_clip.add_child(hp_tr)

	var hero_ring: StorybookLeafDecor = StorybookLeafDecor.new()
	hud_hero_ring = hero_ring
	hero_ring.mode = "hero_ring"
	hero_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(hero_ring)

	var ult_track: ColorRect = ColorRect.new()
	ult_track.position = Vector2(16.0, 68.0)
	ult_track.size = Vector2(52.0, 7.0)
	ult_track.color = Color(0.14, 0.10, 0.05, 0.92)
	ult_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(ult_track)

	hud_hero_ult_fill = ColorRect.new()
	hud_hero_ult_fill.position = Vector2(17.0, 69.0)
	hud_hero_ult_fill.size = Vector2(50.0, 5.0)
	hud_hero_ult_fill.color = Color(0.32, 0.90, 0.28, 0.98)
	hud_hero_ult_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(hud_hero_ult_fill)

	hud_hero_lv_lbl = Label.new()
	hud_hero_lv_lbl.position = Vector2(2.0, 2.0)
	hud_hero_lv_lbl.size = Vector2(50.0, 20.0)
	_style_outlined_label(hud_hero_lv_lbl, 12, GOLD_TEXT, 4)
	hero_box.add_child(hud_hero_lv_lbl)

	hud_hero_cd_lbl = Label.new()
	hud_hero_cd_lbl.position = Vector2(8.0, 26.0)
	hud_hero_cd_lbl.size = Vector2(68.0, 28.0)
	hud_hero_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_hero_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hud_hero_cd_lbl, 16, Color(1.0, 0.96, 0.78), 4)
	hero_box.add_child(hud_hero_cd_lbl)

	hud_hero_btn = Button.new()
	hud_hero_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_hero_btn.flat = true
	hud_hero_btn.focus_mode = Control.FOCUS_NONE
	hud_hero_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.94, 0.68, 0.14), Color(0.96, 0.82, 0.36, 0.72), 42, 2, 0, 0))
	hud_hero_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_hero_btn.pressed.connect(func () -> void:
		arena.cast_hero_ultimate()
	)
	hud_hero_overload_badge = Label.new()
	hud_hero_overload_badge.position = Vector2(36.0, 2.0)
	hud_hero_overload_badge.size = Vector2(46.0, 18.0)
	hud_hero_overload_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_hero_overload_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(hud_hero_overload_badge, 12, Color(0.52, 0.96, 1.0), 3)
	hud_hero_overload_badge.visible = false
	hero_box.add_child(hud_hero_overload_badge)
	if not OS.has_feature("mobile"):
		var hero_hk_bg: PanelContainer = PanelContainer.new()
		hero_hk_bg.position = Vector2(4.0, 50.0)
		hero_hk_bg.size = Vector2(16.0, 16.0)
		hero_hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero_hk_bg.add_theme_stylebox_override("panel", _make_style(Color(0.16, 0.11, 0.05, 0.88), Color(0.86, 0.68, 0.30, 0.92), 3, 1, 0, 0))
		var hero_hk_lbl: Label = Label.new()
		hero_hk_lbl.text = "3"
		hero_hk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hero_hk_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hero_hk_lbl.add_theme_font_size_override("font_size", 9)
		hero_hk_lbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.76))
		hero_hk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero_hk_bg.add_child(hero_hk_lbl)
		hero_box.add_child(hero_hk_bg)
	hero_box.add_child(hud_hero_btn)
	_attach_press_bounce(hud_hero_btn, hero_box)

	# (B) 3 Luminous Round Spell Gems (Blizzard, Thunder, Overdrive)
	hud_blizzard_orb = SpellOrbWidget.new()
	hud_blizzard_orb.position = Vector2(94.0, 12.0)
	hud_blizzard_orb.size = Vector2(68.0, 68.0)
	hud_blizzard_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_blizzard.png")
	hud_blizzard_orb.hotkey_tag = "1"
	hud_blizzard_orb.tooltip_text = I18n.t("skill_blizzard_tip")
	hud_blizzard_orb.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "blizzard")
	)
	dock_wrap.add_child(hud_blizzard_orb)

	hud_thunder_orb = SpellOrbWidget.new()
	hud_thunder_orb.position = Vector2(170.0, 12.0)
	hud_thunder_orb.size = Vector2(68.0, 68.0)
	hud_thunder_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_thunder.png")
	hud_thunder_orb.hotkey_tag = "2"
	hud_thunder_orb.tooltip_text = I18n.t("skill_thunder_tip")
	hud_thunder_orb.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "thunder")
	)
	dock_wrap.add_child(hud_thunder_orb)

	hud_overdrive_orb = SpellOrbWidget.new()
	hud_overdrive_orb.position = Vector2(246.0, 15.0)
	hud_overdrive_orb.size = Vector2(62.0, 62.0)
	hud_overdrive_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_overdrive.png")
	hud_overdrive_orb.hotkey_tag = "4"
	hud_overdrive_orb.badge_txt = "3◈"
	hud_overdrive_orb.gui_input.connect(func (ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				hud_overdrive_orb.pressed_fx = mb.pressed
				hud_overdrive_orb.queue_redraw()
				if mb.pressed:
					if not arena.trigger_soul_overdrive():
						AudioManager.play_sfx("click", -8.0)
						_show_toast(I18n.tf("overdrive_need_souls_fmt", [arena.run_souls, 3]), CORAL_RED)
	)
	dock_wrap.add_child(hud_overdrive_orb)

	# Delicate gold vertical divider between spells & tactical actions
	var dock_sep: ColorRect = ColorRect.new()
	dock_sep.position = Vector2(313.0 if ultra_narrow_top else 317.0, 22.0)
	dock_sep.size = Vector2(2.0, 46.0)
	dock_sep.color = Color(0.76, 0.58, 0.28, 0.42)
	dock_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_wrap.add_child(dock_sep)

	# (C) Glossy Emerald Quick-Upgrade Gem Medallion
	var upg_box: Control = Control.new()
	upg_box.position = Vector2(322.0 if ultra_narrow_top else 328.0, 10.0)
	upg_box.size = Vector2(72.0, 72.0)
	dock_wrap.add_child(upg_box)

	var upg_bg: PanelContainer = PanelContainer.new()
	upg_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	upg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_bg.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	upg_bg.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.20, 0.66, 0.30, 0.98), Color(0.88, 0.72, 0.28), 36, 3, 0, 0, 5))
	upg_box.add_child(upg_bg)

	var up_tex: Texture2D = _get_tex("res://assets/ui/kr_upgrade_plaque.png")
	if up_tex != null:
		var up_tr: TextureRect = _make_icon_rect(up_tex, Vector2(54.0, 54.0))
		up_tr.position = Vector2(9.0, 0.0)
		upg_bg.add_child(up_tr)

	var upg_rim: PanelContainer = PanelContainer.new()
	upg_rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	upg_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_rim.add_theme_stylebox_override("panel", _make_style(Color(0, 0, 0, 0), Color(0.90, 0.74, 0.30), 36, 3, 0, 0))
	upg_box.add_child(upg_rim)

	hud_quick_label = Label.new()
	hud_quick_label.position = Vector2(2.0, 44.0)
	hud_quick_label.size = Vector2(68.0, 24.0)
	hud_quick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_quick_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hud_quick_label, 14, CREAM_TEXT, 4)
	upg_box.add_child(hud_quick_label)

	hud_quick_btn = Button.new()
	hud_quick_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_quick_btn.tooltip_text = I18n.t("quick_up_tip")
	hud_quick_btn.flat = true
	hud_quick_btn.focus_mode = Control.FOCUS_NONE
	hud_quick_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.94, 0.68, 0.14), Color(0.96, 0.82, 0.36, 0.72), 36, 2, 0, 0))
	hud_quick_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_quick_btn.button_down.connect(func () -> void:
		_quick_pressed = _quick_quote
	)
	hud_quick_btn.pressed.connect(func () -> void:
		if _quick_pressed != arena.quick_upgrade_offer():
			_show_toast(I18n.t("quick_change"))
		else:
			arena.quick_upgrade_cheapest(_quick_pressed)
	)
	upg_box.add_child(hud_quick_btn)
	if not OS.has_feature("mobile"):
		var upg_hk_bg: PanelContainer = PanelContainer.new()
		upg_hk_bg.position = Vector2(2.0, 2.0)
		upg_hk_bg.size = Vector2(18.0, 16.0)
		upg_hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		upg_hk_bg.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.08, 0.03, 0.88), Color(0.92, 0.76, 0.34, 0.90), 5, 1, 2, 0))
		upg_box.add_child(upg_hk_bg)
		var upg_hk_l: Label = Label.new()
		upg_hk_l.text = "E"
		upg_hk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		upg_hk_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		upg_hk_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_outlined_label(upg_hk_l, 10, Color(1.0, 0.94, 0.72), 2)
		upg_hk_bg.add_child(upg_hk_l)
	_attach_press_bounce(hud_quick_btn, upg_box)

	# (D) Prominent Crimson-Gold Next Wave Medallion (projects gracefully on right end)
	var shield_box: Control = Control.new()
	shield_box.position = Vector2(402.0 if ultra_narrow_top else 410.0, 0.0)
	shield_box.size = Vector2(88.0, 88.0)
	dock_wrap.add_child(shield_box)

	var sh_bg: PanelContainer = PanelContainer.new()
	sh_bg.position = Vector2(2.0, 2.0)
	sh_bg.size = Vector2(84.0, 84.0)
	sh_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh_bg.add_theme_stylebox_override("panel", _make_storybook_panel(CORAL_RED, Color(0.94, 0.78, 0.34), 42, 4, 0, 0, 7))
	shield_box.add_child(sh_bg)

	hud_early_bar = ColorRect.new()
	hud_early_bar.position = Vector2(18.0, 78.0)
	hud_early_bar.size = Vector2(52.0, 4.0)
	hud_early_bar.color = GOLD_TEXT
	hud_early_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_early_bar.visible = false
	shield_box.add_child(hud_early_bar)

	var sh_tex: Texture2D = _get_tex("res://assets/ui/kr_shield_wave.png")
	if sh_tex != null:
		var sh_tr: TextureRect = _make_icon_rect(sh_tex, Vector2(56.0, 56.0))
		sh_tr.position = Vector2(16.0, 4.0)
		shield_box.add_child(sh_tr)

	hud_shield_lbl = Label.new()
	hud_shield_lbl.position = Vector2(4.0, 50.0)
	hud_shield_lbl.size = Vector2(80.0, 32.0)
	hud_shield_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_shield_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_shield_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_outlined_label(hud_shield_lbl, 12, Color(1.0, 0.97, 0.86), 4)
	shield_box.add_child(hud_shield_lbl)

	hud_next_wave_btn = Button.new()
	hud_next_wave_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_next_wave_btn.flat = true
	hud_next_wave_btn.focus_mode = Control.FOCUS_NONE
	hud_next_wave_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.94, 0.68, 0.14), Color(0.96, 0.82, 0.36, 0.72), 42, 2, 0, 0))
	hud_next_wave_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_next_wave_btn.pressed.connect(func () -> void:
		arena.launch_next_wave()
	)
	shield_box.add_child(hud_next_wave_btn)
	if not OS.has_feature("mobile"):
		var wv_hk_bg: PanelContainer = PanelContainer.new()
		wv_hk_bg.position = Vector2(62.0, 2.0)
		wv_hk_bg.size = Vector2(24.0, 16.0)
		wv_hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wv_hk_bg.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.08, 0.03, 0.88), Color(0.92, 0.76, 0.34, 0.90), 5, 1, 2, 0))
		shield_box.add_child(wv_hk_bg)
		var wv_hk_l: Label = Label.new()
		wv_hk_l.text = "␣"
		wv_hk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wv_hk_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		wv_hk_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_outlined_label(wv_hk_l, 10, Color(1.0, 0.94, 0.72), 2)
		wv_hk_bg.add_child(wv_hk_l)
	_attach_press_bounce(hud_next_wave_btn, shield_box)

	# =========================================================================
	# 4. FLOATING MINI-PILLS ABOVE DOCK + SIDE UTILITY CLUSTERS
	#    Non-overlapping across 1280x720, 800x360, and 640x360 viewports.
	# =========================================================================
	# Wave Enemy Forecast Ivory Capsule (above left-center of dock, <= 366px wide)
	scout_panel = PanelContainer.new()
	scout_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	scout_panel.offset_left = -254.0 + dock_shift_x
	scout_panel.offset_right = 98.0 + dock_shift_x
	scout_panel.offset_top = -float(sb_bot + 144)
	scout_panel.offset_bottom = -float(sb_bot + 94)
	scout_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	scout_panel.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.98, 0.94, 0.85, 0.93), GOLD_TRIM, 16, 2, 8, 2, 4))
	battle_layer.add_child(scout_panel)

	scout_row = HBoxContainer.new()
	scout_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scout_row.add_theme_constant_override("separation", 2)
	scout_row.alignment = BoxContainer.ALIGNMENT_CENTER
	scout_panel.add_child(scout_row)
	scout_wave = -1

	# Quick-Upgrade Target Pill (above emerald upgrade button, clear of scout_panel)
	hud_quick_target = Label.new()
	hud_quick_target.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud_quick_target.offset_left = (102.0 if ultra_narrow_top else 104.0) + dock_shift_x
	hud_quick_target.offset_right = (232.0 if ultra_narrow_top else 264.0) + dock_shift_x
	hud_quick_target.offset_top = -float(sb_bot + 128)
	hud_quick_target.offset_bottom = -float(sb_bot + 96)
	hud_quick_target.clip_text = true
	hud_quick_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_quick_target.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_quick_target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(hud_quick_target, 13, CREAM_TEXT, 2)
	hud_quick_target.add_theme_stylebox_override("normal", _make_ivory_pill_style(4, 2, true))
	battle_layer.add_child(hud_quick_target)

	# Bottom-Left Prep-Only Frost Gate Planning Row (hides during active waves)
	var narrow_gate: bool = hud_vp.x < 1180.0
	gate_row = HBoxContainer.new()
	gate_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	gate_row.offset_left = float(sl)
	gate_row.offset_right = float(sl + (276 if narrow_gate else 324))
	gate_row.offset_top = -float(sb_bot + (198 if narrow_gate else 62))
	gate_row.offset_bottom = -float(sb_bot + (148 if narrow_gate else 6))
	gate_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gate_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	gate_row.add_theme_constant_override("separation", 4)
	battle_layer.add_child(gate_row)

	# Bottom-Right Compact Storybook Toggle Pills (AUTO Combat, Auto-Wave, XP Boss, Bounty)
	var narrow_br: bool = get_viewport().get_visible_rect().size.x < 1180.0
	var br_w: float = 52.0 if ultra_narrow_top else (56.0 if narrow_br else 72.0)
	var br_pills: Container
	if narrow_br:
		var br_grid: GridContainer = GridContainer.new()
		br_grid.name = "BattleRightPills"
		br_grid.columns = 2
		br_grid.add_theme_constant_override("h_separation", 4)
		br_grid.add_theme_constant_override("v_separation", 4)
		br_grid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		br_grid.offset_left = -float(sr + (108 if ultra_narrow_top else 116))
		br_grid.offset_right = -float(sr)
		br_grid.offset_top = -float(sb_bot + 102)
		br_grid.offset_bottom = -float(sb_bot + 2)
		br_pills = br_grid
	else:
		var br_hb: HBoxContainer = HBoxContainer.new()
		br_hb.name = "BattleRightPills"
		br_hb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		br_hb.offset_left = -float(sr + 312)
		br_hb.offset_right = -float(sr)
		br_hb.offset_top = -float(sb_bot + 56)
		br_hb.offset_bottom = -float(sb_bot + 8)
		br_hb.alignment = BoxContainer.ALIGNMENT_END
		br_hb.add_theme_constant_override("separation", 5)
		br_pills = br_hb
	br_pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(br_pills)

	var br_fs: int = 11 if narrow_br else 12
	hud_auto_combat_btn = _make_btn(I18n.t("auto_combat_short_on"), Vector2(br_w if narrow_br else 76.0, 48.0), Color(0.22, 0.62, 0.28), br_fs)
	hud_auto_combat_btn.clip_text = true
	hud_auto_combat_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_auto_combat_btn.tooltip_text = I18n.t("auto_combat_btn_tip")
	hud_auto_combat_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.auto_combat = not arena.auto_combat
		_show_toast(I18n.t("auto_combat_toast_on" if arena.auto_combat else "auto_combat_toast_off"))
		_refresh_battle_hud()
	)
	br_pills.add_child(hud_auto_combat_btn)

	hud_auto_btn = _make_btn(I18n.t("auto_wave_short_off"), Vector2(br_w if narrow_br else 68.0, 48.0), Color(0.32, 0.24, 0.16), br_fs)
	hud_auto_btn.clip_text = true
	hud_auto_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_auto_btn.tooltip_text = I18n.t("auto_wave_btn_tip")
	hud_auto_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.auto_wave = not arena.auto_wave
		if arena.auto_wave and arena.frost_gate >= 0:
			arena.frost_gate = -1
			_show_toast(I18n.t("ward_clear"))
		_refresh_battle_hud()
	)
	br_pills.add_child(hud_auto_btn)

	hud_xp_btn = _make_btn(I18n.t("xp_boss_short"), Vector2(br_w if narrow_br else 72.0, 48.0), Color(0.20, 0.54, 0.78), br_fs)
	hud_xp_btn.clip_text = true
	hud_xp_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_xp_btn.pressed.connect(func () -> void:
		arena.summon_xp_boss()
	)
	br_pills.add_child(hud_xp_btn)

	hud_bounty_btn = _make_btn(I18n.t("bounty_short"), Vector2(br_w if narrow_br else 72.0, 48.0), Color(0.68, 0.46, 0.14), br_fs)
	hud_bounty_btn.clip_text = true
	hud_bounty_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_bounty_btn.pressed.connect(func () -> void:
		if arena.vault_mode:
			arena.settle_vault_now()
		else:
			arena.summon_bounty_boss()
	)
	br_pills.add_child(hud_bounty_btn)

	_refresh_quick_offer()

func _refresh_mythic_ready_pad() -> void:
	_mythic_ready_pad = -1
	if arena == null or arena.vault_mode:
		return
	for mp_i in range(arena.pads.size()):
		var mp_d: Dictionary = arena.pads[mp_i]
		if str(mp_d.get("mythic_id", "")) == "" and int(mp_d.get("level", 0)) >= 5 and int(mp_d.get("ice_seal_hp", 0)) <= 0:
			var cands_m: Array[Dictionary] = arena.get_fusion_candidates(mp_i)
			for cm_d in cands_m:
				if arena.gold >= int(cm_d.get("cost", 999999)):
					_mythic_ready_pad = mp_i
					return

func _refresh_quick_offer() -> void:
	if hud_quick_btn == null:
		return
	_quick_gold = arena.gold
	_quick_quote = arena.quick_upgrade_offer()
	var q := _quick_quote
	var active: bool = not q.is_empty() and q.cost <= arena.gold
	var became_active: bool = active and not _quick_was_active
	_quick_was_active = active
	arena.quick_pad = q.pad if active else -1
	hud_quick_btn.disabled = not active
	var q_wrap: Control = hud_quick_btn.get_parent() as Control
	q_wrap.modulate = Color.WHITE if active else Color("c4b8ac")
	if became_active and q_wrap != null and q_wrap.is_inside_tree():
		q_wrap.pivot_offset = q_wrap.size * 0.5
		var q_tw: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		q_tw.tween_property(q_wrap, "scale", Vector2(1.08, 1.08), 0.09)
		q_tw.tween_property(q_wrap, "scale", Vector2.ONE, 0.09)
	hud_quick_target.visible = not q.is_empty()
	if q.is_empty():
		hud_quick_label.text = I18n.t("plaque_upgrade")
		hud_quick_btn.tooltip_text = I18n.t("quick_up_none_tip")
		return
	var p := arena.pads[q.pad]
	var meta: Dictionary = GameData.TOWERS[p.tower_id] if p.mythic_id == "" else GameData.MYTHIC_TOWERS[p.mythic_id]
	var tower := I18n.pick(meta, "name")
	# English mythic names end in a generic structure (Temple, Fortress,
	# etc.). Keep the distinct name and the full star level on a small HUD.
	if p.mythic_id != "" and I18n.lang == "en":
		tower = tower.rsplit(" ", true, 1)[0]
	var tier: String = ("★+%d" if q.kind == "star" else "Lv.%d") % q.goal
	var offer := "%s → %s" % [tower, tier] if q.kind != "choice" else "%s · %s" % [tower, tier]
	var font := hud_quick_target.get_theme_font("font")
	for sz in [15, 14, 13, 12, 11, 10]:
		hud_quick_target.add_theme_font_size_override("font_size", sz)
		if font.get_string_size(offer, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= 148:
			break
	hud_quick_target.text = offer
	if active and q.kind == "choice":
		hud_quick_target.add_theme_stylebox_override("normal", _make_style(Color(0.56, 0.32, 0.08, 0.96), Color(1.0, 0.84, 0.34), 10, 2, 4, 2))
	else:
		hud_quick_target.add_theme_stylebox_override("normal", _make_ivory_pill_style(4, 2, active))
	if active:
		hud_quick_target.add_theme_color_override("font_color", CREAM_TEXT)
		hud_quick_target.add_theme_color_override("font_outline_color", OUTLINE_DARK)
		hud_quick_target.add_theme_constant_override("outline_size", 2)
	else:
		hud_quick_target.add_theme_color_override("font_color", INK_MID)
		hud_quick_target.add_theme_constant_override("outline_size", 0)
	hud_quick_label.text = I18n.t("quick_path") if q.kind == "choice" else "%dG" % q.cost
	if active:
		hud_quick_btn.tooltip_text = "%s (%s)\n%s" % [offer, hud_quick_label.text, I18n.t("quick_up_tip")]
	else:
		hud_quick_btn.tooltip_text = "%s (%dG)\n%s" % [offer, q.cost, I18n.tf("shortfall_gold_fmt", [maxi(1, q.cost - arena.gold)])]

# Once a finger leaves the tap slop it can never silently become a smart
# cast again. Returning to the bottom dock or leaving the window cancels.
func _skill_on_map(pos: Vector2) -> bool:
	var viewport := get_viewport_rect()
	return viewport.has_point(pos) and pos.y < viewport.end.y - 104.0

func _track_skill_pointer(pos: Vector2) -> void:
	if pos.distance_to(_skill_press_pos) > SKILL_TAP_SLOP:
		_skill_dragged = true
	arena.update_skill_aim(arena.screen_to_world(pos), _skill_dragged and _skill_on_map(pos))

func _cancel_held_skill() -> void:
	if _dragging_skill.is_empty():
		return
	_dragging_skill = ""
	_skill_dragged = false
	hud_aim_banner.visible = false
	arena.cancel_skill_aim()

func _on_skill_btn_input(ev: InputEvent, skill_id: String) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if not _dragging_skill.is_empty():
				return
			var wpos := arena.screen_to_world(mb.global_position)
			if arena.begin_skill_aim(skill_id, wpos):
				_skill_press_pos = mb.global_position
				_skill_dragged = false
				_dragging_skill = skill_id
				_track_skill_pointer(_skill_press_pos)
				hud_aim_banner.text = I18n.t("bullet_time_tip")
				hud_aim_banner.visible = true
		elif _dragging_skill == skill_id:
			if mb.canceled:
				_cancel_held_skill()
				return
			var drop := mb.global_position
			_track_skill_pointer(drop)
			var manual := _skill_dragged
			_cancel_held_skill()
			if manual:
				if not _skill_on_map(drop):
					_show_toast(I18n.t("skill_canceled"))
					return
				arena.cast_skill_at(skill_id, arena.screen_to_world(drop))
			else:
				var best := arena.best_skill_cluster(skill_id)
				if not bool(best["ok"]):
					_show_toast(I18n.t("skill_miss"))
					return
				arena.cast_skill_at(skill_id, best["pos"])
	elif ev is InputEventMouseMotion and _dragging_skill == skill_id:
		_track_skill_pointer(ev.global_position)

func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey):
		return
	var ke: InputEventKey = ev as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_ESCAPE:
		if _dragging_skill != "":
			_cancel_held_skill()
			get_viewport().set_input_as_handled()
			return
		if _active_pad_dialog_idx >= 0:
			_close_pad_dialog()
			get_viewport().set_input_as_handled()
			return
		if modal_layer != null and modal_layer.get_child_count() > 0:
			if _modal_dismissible and (arena == null or not arena._relic_modal_open):
				AudioManager.play_sfx("click", -6.0)
				if battle_layer.visible and arena != null:
					arena.battle_paused_by_modal = false
				_clear_modals()
				if lobby_layer.visible:
					_rebuild_lobby_ui()
				get_viewport().set_input_as_handled()
			return
		if battle_layer.visible:
			_open_pause_modal()
			get_viewport().set_input_as_handled()
		return
	if arena != null and arena._relic_modal_open and _relic_modal_ids.size() > 0:
		var rel_k_idx: int = -1
		if ke.keycode == KEY_1:
			rel_k_idx = 0
		elif ke.keycode == KEY_2:
			rel_k_idx = 1
		elif ke.keycode == KEY_3:
			rel_k_idx = 2
		if rel_k_idx >= 0 and rel_k_idx < _relic_modal_ids.size():
			var chosen_rid: String = _relic_modal_ids[rel_k_idx]
			_clear_modals()
			arena.apply_relic_choice(chosen_rid)
			get_viewport().set_input_as_handled()
		return
	if lobby_layer.visible and (modal_layer == null or modal_layer.get_child_count() == 0):
		if ke.keycode == KEY_LEFT and selected_chapter > 0:
			AudioManager.play_sfx("click", -5.0)
			selected_chapter -= 1
			_rebuild_lobby_ui()
			_scroll_lobby_world_to(selected_chapter, true)
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_RIGHT and selected_chapter < GameData.CHAPTERS.size() - 1:
			AudioManager.play_sfx("click", -5.0)
			selected_chapter += 1
			_rebuild_lobby_ui()
			_scroll_lobby_world_to(selected_chapter, true)
			get_viewport().set_input_as_handled()
			return
		elif (ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER) and GameData.is_chapter_unlocked(selected_chapter):
			AudioManager.play_sfx("click")
			_enter_battle(selected_chapter, false, false)
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_G:
			AudioManager.play_sfx("click")
			_open_gem_workshop_modal()
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_H:
			AudioManager.play_sfx("click")
			_open_shrine_modal()
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_P:
			AudioManager.play_sfx("click")
			_open_patrol_modal()
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_C:
			AudioManager.play_sfx("click")
			_open_carnival_modal()
			get_viewport().set_input_as_handled()
			return
		elif ke.keycode == KEY_M:
			AudioManager.play_sfx("click")
			_open_mutator_modal()
			get_viewport().set_input_as_handled()
			return
	if not battle_layer.visible or arena == null or (modal_layer != null and modal_layer.get_child_count() > 0):
		return
	match ke.keycode:
		KEY_1, KEY_2:
			var hk_sid: String = "blizzard" if ke.keycode == KEY_1 else "thunder"
			var hk_cd: float = float(arena.skill_cds[hk_sid])
			if hk_cd <= 0.0:
				if not arena.has_skill_target(hk_sid):
					_show_toast(I18n.t("skill_wait_" + hk_sid), Color.WHITE)
				else:
					var best_hk: Dictionary = arena.best_skill_cluster(hk_sid)
					if bool(best_hk["ok"]):
						arena.cast_skill_at(hk_sid, best_hk["pos"])
					else:
						_show_toast(I18n.t("skill_miss"))
			else:
				AudioManager.play_sfx("click", -8.0)
				_show_toast(I18n.tf("skill_cd_toast_fmt", [I18n.t("skill_" + hk_sid), maxi(1, int(ceil(hk_cd)))]), Color(1.0, 0.88, 0.45))
			get_viewport().set_input_as_handled()
		KEY_3:
			arena.cast_hero_ultimate()
			get_viewport().set_input_as_handled()
		KEY_4:
			if not arena.trigger_soul_overdrive():
				AudioManager.play_sfx("click", -8.0)
				_show_toast(I18n.tf("overdrive_need_souls_fmt", [arena.run_souls, 3]), CORAL_RED)
			get_viewport().set_input_as_handled()
		KEY_SPACE:
			if arena.can_call_next_wave():
				arena.launch_next_wave()
				get_viewport().set_input_as_handled()
		KEY_TAB:
			_cycle_battle_speed()
			get_viewport().set_input_as_handled()
		KEY_E:
			if hud_quick_btn != null and not hud_quick_btn.disabled:
				arena.quick_upgrade_cheapest(arena.quick_upgrade_offer())
			else:
				AudioManager.play_sfx("click", -8.0)
				var q_e: Dictionary = arena.quick_upgrade_offer()
				if q_e.is_empty():
					_show_toast(I18n.t("quick_up_none_tip"), Color(1.0, 0.88, 0.45))
				else:
					_show_toast(I18n.tf("shortfall_gold_fmt", [maxi(1, int(q_e["cost"]) - arena.gold)]), CORAL_RED)
			get_viewport().set_input_as_handled()
		KEY_D:
			AudioManager.play_sfx("click", -5.0)
			dps_panel_open = not dps_panel_open
			_refresh_battle_hud()
			get_viewport().set_input_as_handled()
		KEY_A:
			AudioManager.play_sfx("click", -5.0)
			arena.auto_combat = not arena.auto_combat
			_show_toast(I18n.t("auto_combat_toast_on" if arena.auto_combat else "auto_combat_toast_off"), Color(0.55, 0.96, 0.58) if arena.auto_combat else GOLD_TEXT)
			_refresh_battle_hud()
			get_viewport().set_input_as_handled()
		KEY_P:
			_open_pause_modal()
			get_viewport().set_input_as_handled()

func _cycle_battle_speed() -> void:
	if arena == null:
		return
	AudioManager.play_sfx("click", -5.0)
	if arena.game_speed < 1.4:
		arena.game_speed = 1.5
	elif arena.game_speed < 1.9:
		arena.game_speed = 2.0
	else:
		arena.game_speed = 1.0
	AudioManager.combat_speed_scale = arena.game_speed
	_refresh_battle_hud()

func _process(_delta: float) -> void:
	if battle_layer.visible:
		_refresh_live_counters()

func frost_gate_clear_view() -> Rect2:
	var margins := _get_safe_margins()
	var left := float(margins["left"]) + 16.0
	var top := float(margins["top"]) + 60.0
	var right := get_viewport_rect().end.x - float(margins["right"]) - 16.0
	# The scout plaque sits above the centered floating dock. Use its real top edge
	# rather than guessing by viewport size; keep a gap around pad hit areas.
	var bottom := scout_panel.get_global_rect().position.y - 10.0
	return Rect2(Vector2(left, top), Vector2(maxf(1.0, right - left), maxf(1.0, bottom - top)))

func _build_gates(forecast: Dictionary) -> void:
	for child in gate_row.get_children():
		gate_row.remove_child(child)
		child.queue_free()
	if forecast.is_empty():
		return
	var title := Label.new()
	title.text = I18n.t("ward_title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_outlined_label(title, 13, Color("a8edff"), 3)
	gate_row.add_child(title)
	var names := [["gate_only"], ["gate_west", "gate_east"], ["gate_west", "gate_mid", "gate_boss"]]
	for gate: int in forecast.gates:
		var text := I18n.t(names[arena.chapter_tier][gate]) + "\n×" + str(forecast.gates[gate])
		var narrow_gb: bool = get_viewport_rect().size.x < 1180.0
		var button := _make_btn(text, Vector2(56, 48) if narrow_gb else Vector2(68, 52), Color("317fad"), 11 if narrow_gb else 12)
		button.set_meta("gate", gate)
		button.set_meta("name", text)
		button.pressed.connect(func () -> void:
			arena.toggle_frost_gate(gate, frost_gate_clear_view())
		)
		gate_row.add_child(button)

func _refresh_gates() -> void:
	gate_row.visible = arena.can_plan_gate() and scout_panel.visible
	if not gate_row.visible:
		return
	var gp: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.008)
	var armed_col: Color = Color(0.84, 1.24, 1.48).lerp(Color(1.06, 1.42, 1.58), gp)
	for button in gate_row.get_children():
		if button is Button:
			var selected: bool = button.get_meta("gate") == arena.frost_gate
			button.disabled = arena.run_souls < 1
			button.text = ("✓ " if selected else "") + str(button.get_meta("name"))
			button.modulate = armed_col if selected else Color.WHITE
			if button.disabled:
				button.tooltip_text = I18n.t("ward_need_soul_tip")
			elif selected:
				button.tooltip_text = I18n.t("ward_armed_tip")
			else:
				button.tooltip_text = I18n.t("ward_ready_tip")

func _refresh_scout() -> void:
	if scout_wave == arena.wave and scout_endless == arena.endless_mode:
		return
	scout_wave = arena.wave
	scout_endless = arena.endless_mode
	for child in scout_row.get_children():
		scout_row.remove_child(child)
		child.queue_free()
	var forecast := arena.scout_next_wave()
	_build_gates(forecast)
	scout_panel.visible = not forecast.is_empty()
	if not scout_panel.visible:
		return
	var boss_id_sc: String = str(forecast.get("boss_id", ""))
	if boss_id_sc != "" and GameData.ENEMIES.has(boss_id_sc):
		scout_panel.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.99, 0.90, 0.80, 0.95), Color(0.84, 0.28, 0.18), 16, 2, 8, 2, 4))
		var sc_b_tip: String = I18n.tf("scout_boss_tip_fmt", [I18n.pick(GameData.ENEMIES[boss_id_sc], "name"), I18n.t("codex_hint_" + boss_id_sc)])
		if bool(forecast.get("dual_affix", false)):
			sc_b_tip += "\n" + I18n.t("boss_dual_affix_tag")
		scout_panel.tooltip_text = sc_b_tip
	else:
		scout_panel.add_theme_stylebox_override("panel", _make_storybook_panel(Color(0.98, 0.94, 0.85, 0.93), GOLD_TRIM, 16, 2, 8, 2, 4))
		var roster_parts: PackedStringArray = PackedStringArray()
		for r_id in forecast.counts:
			if GameData.ENEMIES.has(r_id):
				roster_parts.append("%s ×%d" % [I18n.pick(GameData.ENEMIES[r_id], "name"), int(forecast.counts[r_id])])
		scout_panel.tooltip_text = I18n.tf("scout_wave_tip_fmt", [int(forecast.wave), " · ".join(roster_parts)])
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sc_pfx: String = "♛ " if boss_id_sc != "" else ""
	label.text = sc_pfx + I18n.tf("scout_fmt", [forecast.wave, forecast.total]) + "\n" + I18n.tf("scout_traits", [forecast.air, forecast.elite])
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sc_fs: int = 11 if (I18n.lang == "en" or get_viewport_rect().size.x < 960.0 or forecast.counts.size() >= 7) else 12
	label.add_theme_font_size_override("font_size", sc_fs)
	label.add_theme_color_override("font_color", INK_RED if boss_id_sc != "" else INK_DARK)
	scout_row.add_child(label)
	for id in forecast.counts:
		var meta: Dictionary = GameData.ENEMIES[id]
		var portrait := _make_icon_rect(_foe_portrait(id), Vector2(28, 46))
		if BOSS_CAMEO.has(id):
			portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		portrait.mouse_filter = Control.MOUSE_FILTER_PASS
		portrait.tooltip_text = I18n.tf("scout_foe_tip_fmt", [I18n.pick(meta, "name"), int(forecast.counts[id]), I18n.t("codex_hint_" + id)])
		scout_row.add_child(portrait)
		var count := Label.new()
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.position = Vector2(0, 25)
		count.size = Vector2(28, 20)
		var tint := Color("ff976c") if meta.get("boss", false) else (Color("89e7ff") if meta.get("flying", false) else Color.WHITE)
		_style_outlined_label(count, 13, tint, 3)
		count.text = ("★" if meta.get("boss", false) else "") + str(forecast.counts[id])
		portrait.add_child(count)
		if bool(meta.get("boss", false)) or bool(meta.get("flying", false)):
			var pip := Label.new()
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip.position = Vector2(16.0, 0.0)
			pip.size = Vector2(12.0, 12.0)
			pip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pip.text = "♛" if bool(meta.get("boss", false)) else "▲"
			_style_outlined_label(pip, 9, Color(1.0, 0.78, 0.32) if bool(meta.get("boss", false)) else Color(0.54, 0.90, 1.0), 2)
			portrait.add_child(pip)

func _refresh_spell_orb(orb: SpellOrbWidget, skill_id: String) -> void:
	if orb == null:
		return
	orb.cd_rem = float(arena.skill_cds[skill_id])
	orb.cd_max = float(arena.skill_max_cds[skill_id])
	orb.dimmed = orb.cd_rem <= 0.0 and not arena.has_skill_target(skill_id)
	var has_sealed_pad: bool = false
	var has_boss_windup: bool = false
	if skill_id == "thunder":
		for sp_p in arena.pads:
			if int(sp_p.get("ice_seal_hp", 0)) > 0:
				has_sealed_pad = true
				break
	if (skill_id == "thunder" or skill_id == "blizzard") and orb.cd_rem <= 0.0:
		var ab_th: Dictionary = arena.get_active_boss()
		if not ab_th.is_empty() and arena._has_threat_boss_cast(ab_th):
			var b_ccd: float = float(ab_th.get("cast_cd", 99.0))
			if b_ccd > 0.0 and b_ccd < 2.5:
				has_boss_windup = true
	orb.urgent_seal = has_sealed_pad
	orb.urgent_interrupt = has_boss_windup
	orb.aiming = (_dragging_skill == skill_id)
	orb.badge_txt = "" if orb.cd_rem > 0.0 else I18n.t("skill_empty" if orb.dimmed else "skill_ready")
	orb.queue_redraw()

func _refresh_live_counters() -> void:
	if hud_wave_lbl == null:
		return
	_refresh_scout()
	_refresh_gates()
	if arena.gold != _quick_gold:
		_refresh_quick_offer()
		_refresh_mythic_ready_pad()
	if arena.vault_mode:
		hud_wave_lbl.text = I18n.tf("vault_timer_fmt", [int(ceil(arena.vault_timer))])
	elif arena.endless_mode:
		hud_wave_lbl.text = I18n.tf("wave_endless_fmt", [maxi(30, arena.wave)])
	else:
		hud_wave_lbl.text = I18n.tf("wave_fmt", [arena.wave])
	var w_tip_k: String = "%d:%d:%d:%d" % [arena.chapter_tier, arena.ascension_lv, arena.run_mutators.size(), int(arena.vault_mode)]
	if w_tip_k != _last_hud_wave_tip_k:
		_last_hud_wave_tip_k = w_tip_k
		var ch_nm_w: String = I18n.pick(GameData.CHAPTERS[clampi(arena.chapter_tier, 0, GameData.CHAPTERS.size() - 1)], "name")
		hud_wave_lbl.tooltip_text = "" if arena.vault_mode else I18n.tf("hud_wave_tip_fmt", [ch_nm_w, arena.ascension_lv, arena.run_mutators.size()])

	var alive: int = arena.enemies.size()
	var cap: int = maxi(1, arena.get_monster_cap())
	hud_cap_lbl.text = "%d / %d" % [alive, cap]
	var cap_tip_k: String = "%d/%d" % [alive, cap]
	if hud_cap_box != null and is_instance_valid(hud_cap_box) and cap_tip_k != _last_hud_cap_tip_k:
		_last_hud_cap_tip_k = cap_tip_k
		hud_cap_box.tooltip_text = I18n.tf("hud_cap_tip_fmt", [alive, cap, int(round(float(alive) * 100.0 / float(cap)))])
	var cap_ratio: float = float(alive) / float(cap)
	if hud_cap_bar != null:
		hud_cap_bar.max_value = float(cap)
		hud_cap_bar.value = float(alive)
		var st_now: int = 2 if cap_ratio >= 0.78 else (1 if cap_ratio >= 0.55 else 0)
		if st_now != _cap_style_stage:
			var prev_st: int = _cap_style_stage
			_cap_style_stage = st_now
			hud_cap_bar.add_theme_stylebox_override("fill", _cap_style_danger if st_now == 2 else (_cap_style_warn if st_now == 1 else _cap_style_ok))
			if prev_st >= 0 and st_now > prev_st and hud_cap_box != null and is_instance_valid(hud_cap_box) and is_inside_tree():
				if _cap_pop_tween != null and _cap_pop_tween.is_valid():
					_cap_pop_tween.kill()
				hud_cap_box.pivot_offset = hud_cap_box.size * 0.5
				_cap_pop_tween = create_tween()
				_cap_pop_tween.tween_property(hud_cap_box, "scale", Vector2(1.12, 1.12), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				_cap_pop_tween.tween_property(hud_cap_box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	hud_cap_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.48) if cap_ratio >= 0.78 else Color.WHITE)
	var danger_pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.0085)
	if _danger_vignette != null and is_instance_valid(_danger_vignette):
		var in_danger: bool = (not arena.vault_mode) and cap_ratio >= 0.72
		_danger_vignette.visible = in_danger
		if in_danger:
			var ramp: float = clampf((cap_ratio - 0.72) / 0.28, 0.0, 1.0)
			_danger_vignette.intensity = ramp * (0.55 + 0.45 * danger_pulse)
			_danger_vignette.queue_redraw()
		else:
			_danger_vignette.intensity = 0.0
	if hud_skull_icon != null and is_instance_valid(hud_skull_icon):
		if (not arena.vault_mode) and cap_ratio >= 0.78:
			hud_skull_icon.pivot_offset = hud_skull_icon.size * 0.5
			var s_sc: float = 1.0 + 0.14 * danger_pulse
			hud_skull_icon.scale = Vector2(s_sc, s_sc)
		else:
			hud_skull_icon.scale = Vector2.ONE

	if arena.vault_mode:
		hud_gold_lbl.text = "%dG (+%d)" % [arena.gold, arena.vault_gold_earned]
		hud_gold_lbl.tooltip_text = ""
	else:
		hud_gold_lbl.text = str(arena.gold)
		if arena.gold != _last_hud_gold:
			var econ_lv_t: int = GameData.get_talent_level("econ_mastery")
			var gl_add_t: int = (25 + (maxi(0, arena.wave - 30) * 2 if arena.endless_mode else 0)) if arena.relics_owned.has("goblin_ledger") else 0
			var end_m_t: float = ((1.0 + float(maxi(0, arena.wave - 30)) * 0.08) * pow(1.03, float(maxi(0, arena.wave - 60)))) if (arena.endless_mode and arena.wave > 30) else 1.0
			var cap_t: int = int(round(float(45 + econ_lv_t * 6 + gl_add_t) * end_m_t))
			var br_m_t: float = end_m_t * (1.0 + float(econ_lv_t) * 0.04 + (0.25 if arena.relics_owned.has("goblin_ledger") else 0.0))
			var t1_t: float = 200.0 * br_m_t
			var t2_t: float = 300.0 * br_m_t
			var b3_r: float = 0.055 if (arena.endless_mode and arena.wave > 30) else 0.045
			var est_int: int = mini(cap_t, int(round(minf(float(arena.gold), t1_t) * 0.1 + clampf(float(arena.gold) - t1_t, 0.0, t2_t) * 0.06 + maxf(0.0, float(arena.gold) - (t1_t + t2_t)) * b3_r)))
			hud_gold_lbl.tooltip_text = I18n.tf("hud_gold_interest_tip_fmt", [est_int, cap_t])
	if _last_hud_gold >= 0 and arena.gold - _last_hud_gold >= 25 and hud_gold_lbl != null and is_inside_tree():
		if _gold_pop_tween != null and _gold_pop_tween.is_valid():
			_gold_pop_tween.kill()
		hud_gold_lbl.pivot_offset = hud_gold_lbl.size * 0.5
		_gold_pop_tween = create_tween()
		_gold_pop_tween.set_parallel(true)
		_gold_pop_tween.tween_property(hud_gold_lbl, "scale", Vector2(1.22, 1.22), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_gold_pop_tween.tween_property(hud_gold_lbl, "modulate", Color(1.0, 0.94, 0.56), 0.10)
		_gold_pop_tween.chain().set_parallel(true)
		_gold_pop_tween.tween_property(hud_gold_lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_gold_pop_tween.tween_property(hud_gold_lbl, "modulate", Color.WHITE, 0.16)
	_last_hud_gold = arena.gold
	if hud_soul_lbl != null:
		var ultra_narrow_live: bool = get_viewport_rect().size.x < 760.0
		hud_soul_lbl.text = ("%d·⚒%d" if ultra_narrow_live else "%d   ·   ⚒ %d") % [arena.run_souls, arena.hammers]
		var sh_tip_k: String = "%d:%d" % [arena.run_souls, arena.hammers]
		if hud_soul_hb != null and is_instance_valid(hud_soul_hb) and sh_tip_k != _last_hud_soul_tip_k:
			_last_hud_soul_tip_k = sh_tip_k
			hud_soul_hb.tooltip_text = I18n.tf("hud_soul_hammer_tip_fmt", [arena.run_souls, arena.hammers])
		var soul_up: bool = _last_hud_souls >= 0 and arena.run_souls > _last_hud_souls
		var ham_up: bool = _last_hud_hammers >= 0 and arena.hammers > _last_hud_hammers
		if (soul_up or ham_up) and is_inside_tree():
			if _soul_pop_tween != null and _soul_pop_tween.is_valid():
				_soul_pop_tween.kill()
			hud_soul_lbl.pivot_offset = hud_soul_lbl.size * 0.5
			_soul_pop_tween = create_tween()
			_soul_pop_tween.set_parallel(true)
			_soul_pop_tween.tween_property(hud_soul_lbl, "scale", Vector2(1.24, 1.24), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_soul_pop_tween.tween_property(hud_soul_lbl, "modulate", Color(0.55, 0.96, 1.0) if soul_up else Color(1.0, 0.88, 0.36), 0.10)
			_soul_pop_tween.chain().set_parallel(true)
			_soul_pop_tween.tween_property(hud_soul_lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_soul_pop_tween.tween_property(hud_soul_lbl, "modulate", Color.WHITE, 0.18)
	_last_hud_souls = arena.run_souls
	_last_hud_hammers = arena.hammers

	if _pad_dialog_gold_lbl != null and is_instance_valid(_pad_dialog_gold_lbl):
		_pad_dialog_gold_lbl.text = "🪙 %dG   ⚒ %d" % [arena.gold, arena.hammers]

	_refresh_pad_focus()
	hud_holy_lbl.text = "🛡"
	hud_holy_lbl.modulate.a = 1.0 if arena.holy_grace_ready else 0.35
	if arena.holy_grace_ready:
		hud_holy_lbl.tooltip_text = I18n.t("holy_ready_tip")
	elif arena.endless_mode:
		var next_rech: int = 45 if arena.wave < 45 else (45 + ((arena.wave - 45) / 15 + 1) * 15)
		hud_holy_lbl.tooltip_text = I18n.tf("holy_recharge_fmt", [next_rech])
	else:
		hud_holy_lbl.tooltip_text = I18n.t("holy_used_tip")

	var h_lv_now: int = maxi(1, int(arena.hero.get("lv", 1)))
	var xp_ov_now: int = int(arena.relics_owned.get("xp_overdrive", 0))
	var xp_ov_eff: int = mini(16, xp_ov_now)
	var has_aura: bool = h_lv_now >= 2
	var has_ov: bool = xp_ov_now > 0
	if hud_aura_lbl != null:
		hud_aura_lbl.visible = has_aura
		if has_aura:
			var dmg_pct: int = int(round(float(h_lv_now - 1) * 3.2 + float(xp_ov_eff) * 3.5))
			var spd_pct: int = int(round(float(h_lv_now - 1) * 1.0))
			hud_aura_lbl.text = I18n.tf("hero_aura_hud_fmt", [dmg_pct, spd_pct])
	if hud_overload_lbl != null:
		hud_overload_lbl.visible = has_ov
		if has_ov:
			hud_overload_lbl.text = I18n.tf("xp_overload_hud_fmt", [xp_ov_now, int(round(float(xp_ov_eff) * 3.5))])
	if hud_hero_overload_badge != null:
		hud_hero_overload_badge.visible = has_ov
		if has_ov:
			hud_hero_overload_badge.text = "★×%d" % xp_ov_now
	var has_combo: bool = arena.combo_count >= 15
	var blood_frenzy_on: bool = arena._is_blood_frenzy_active()
	var has_anom: bool = arena.active_anomaly != ""
	if has_combo:
		var bonus_p: int = 15 if arena.combo_count >= 50 else (10 if arena.combo_count >= 30 else 5)
		hud_combo_lbl.text = I18n.tf("combo_fmt", [arena.combo_count, bonus_p]) + (" 🩸+12%" if blood_frenzy_on else "")
		hud_combo_lbl.tooltip_text = I18n.t("bloodlust_combo_tip") if blood_frenzy_on else ""
		hud_combo_lbl.add_theme_color_override("font_color", Color(0.72, 0.14, 0.12) if blood_frenzy_on else INK_RED)
		hud_combo_lbl.visible = true
	elif blood_frenzy_on:
		hud_combo_lbl.text = I18n.t("bloodlust_boss_short")
		hud_combo_lbl.tooltip_text = I18n.t("bloodlust_combo_tip")
		hud_combo_lbl.add_theme_color_override("font_color", Color(0.72, 0.14, 0.12))
		hud_combo_lbl.visible = true
	else:
		hud_combo_lbl.text = ""
		hud_combo_lbl.tooltip_text = ""
		hud_combo_lbl.visible = false
	var bond_cnt: int = arena.active_bonds.size()
	var has_bonds: bool = bond_cnt > 0
	if hud_bonds_btn != null:
		hud_bonds_btn.visible = has_bonds
		if has_bonds:
			hud_bonds_btn.text = I18n.tf("hud_bonds_pill_fmt", [bond_cnt])
	hud_anomaly_lbl.visible = has_anom
	if has_anom:
		var anom_col: Color = Color(0.10, 0.42, 0.72) if arena.active_anomaly == "rift" else (Color(0.52, 0.18, 0.68) if arena.active_anomaly == "soul" else Color(0.68, 0.22, 0.16))
		hud_anomaly_lbl.add_theme_color_override("font_color", anom_col)
		hud_anomaly_lbl.add_theme_color_override("font_hover_color", anom_col.darkened(0.15))
	var rel_cnt_h: int = _count_battle_relics()
	var has_relics_h: bool = rel_cnt_h > 0
	if hud_relics_btn != null:
		hud_relics_btn.visible = has_relics_h
		if has_relics_h:
			hud_relics_btn.text = I18n.tf("hud_relics_pill_fmt", [rel_cnt_h])
	var has_mythic_r: bool = (_mythic_ready_pad >= 0)
	if hud_mythic_btn != null:
		hud_mythic_btn.visible = has_mythic_r
		if has_mythic_r:
			hud_mythic_btn.text = I18n.t("mythic_ready_short")
	if hud_status_pill != null:
		hud_status_pill.visible = has_aura or has_ov or has_combo or blood_frenzy_on or has_anom or has_bonds or has_relics_h or has_mythic_r

	var boss: Dictionary = arena.get_active_boss()
	if not boss.is_empty():
		hud_boss_wrap.visible = true
		var bmeta: Dictionary = GameData.ENEMIES[str(boss["id"])]
		var ratio: float = clampf(100.0 * float(boss["hp"]) / maxf(1.0, float(boss["max_hp"])), 0.0, 100.0)
		hud_boss_prog.value = ratio
		var boss_key: String = "%s:%d" % [str(boss["id"]), int(round(float(boss["max_hp"])))]
		if boss_key != _boss_trail_id or ratio > _boss_trail_ratio:
			_boss_trail_id = boss_key
			_boss_trail_ratio = ratio
		else:
			var dt_t: float = maxf(0.016, get_process_delta_time())
			_boss_trail_ratio = maxf(ratio, _boss_trail_ratio - maxf(18.0, (_boss_trail_ratio - ratio) * 3.8) * dt_t)
		if hud_boss_trail_prog != null:
			hud_boss_trail_prog.value = _boss_trail_ratio
		var fill_kind: String = "xp" if bool(boss.get("xp_boss", false)) else ("bounty" if bool(boss.get("bounty_boss", false)) else "crimson")
		if fill_kind != _boss_prog_fill_kind:
			_boss_prog_fill_kind = fill_kind
			hud_boss_prog.add_theme_stylebox_override("fill", _boss_prog_fill_xp if fill_kind == "xp" else (_boss_prog_fill_bounty if fill_kind == "bounty" else _boss_prog_fill_crimson))
		hud_boss_btn.icon = _foe_portrait(str(boss["id"]))
		var cast_cd: float = float(boss.get("cast_cd", 999.0))
		var can_threat_cast: bool = arena._has_threat_boss_cast(boss)
		var casting_soon: bool = (cast_cd > 0.0 and cast_cd < 2.5 and can_threat_cast)
		var interrupt_flash: bool = Time.get_ticks_msec() < _boss_interrupt_flash_until
		var badge_on: bool = casting_soon or interrupt_flash
		var sh_taps: int = int(boss.get("shield_taps", 0))
		var sh_tag: String = ("🛡×%d " % sh_taps) if sh_taps > 0 else ""
		var db_shock: float = float(boss.get("shock_timer", 0.0))
		var db_sunder: float = float(boss.get("sunder_timer", 0.0))
		var db_anti: float = float(boss.get("anti_heal_timer", 0.0))
		var db_hex: float = float(boss.get("hex_timer", 0.0))
		var db_glyphs: String = ("⚡" if db_shock > 0.0 else "") + ("▼" if db_sunder > 0.0 else "") + ("☠" if db_anti > 0.0 else "") + ("✦" if db_hex > 0.0 else "")
		var db_tag: String = ("[%s] " % db_glyphs) if db_glyphs != "" else ""
		hud_boss_btn.offset_right = -116.0 if badge_on else 0.0
		hud_boss_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT if badge_on else HORIZONTAL_ALIGNMENT_CENTER
		if badge_on:
			hud_boss_btn.text = "%s%s%s %d%% (%s)" % [sh_tag, db_tag, I18n.pick(bmeta, "name"), int(round(ratio)), _fmt_compact_num(float(boss["hp"]))]
		else:
			hud_boss_btn.text = "%s%s%s  %d%% (%s / %s)" % [sh_tag, db_tag, I18n.pick(bmeta, "name"), int(round(ratio)), _fmt_compact_num(float(boss["hp"])), _fmt_compact_num(float(boss["max_hp"]))]
		var b_shred_i: int = int(round(float(boss.get("armor_shred", 0.0))))
		var b_arm_live: int = int(round(maxf(0.0, float(boss.get("armor", 0.0)) - float(boss.get("armor_shred", 0.0)))))
		var b_tip_k: String = "%s|%d|%d|%d|%d|%d|%d|%d|%s" % [str(boss["id"]), b_arm_live, b_shred_i, sh_taps, int(ceil(db_shock)), int(ceil(db_sunder)), int(ceil(db_anti)), int(ceil(db_hex)), I18n.lang]
		if b_tip_k != _last_boss_tip_k:
			_last_boss_tip_k = b_tip_k
			var arm_stat: String = I18n.tf("boss_bar_live_stat_fmt", [b_arm_live, sh_taps]) + ((" (-%d)" % b_shred_i) if b_shred_i > 0 else "")
			var db_parts: PackedStringArray = PackedStringArray()
			if db_shock > 0.0:
				db_parts.append("⚡%s %.0fs" % [I18n.t("boss_debuff_shock"), ceil(db_shock)])
			if db_sunder > 0.0:
				db_parts.append("▼%s %.0fs" % [I18n.t("boss_debuff_sunder"), ceil(db_sunder)])
			if db_anti > 0.0:
				db_parts.append("☠%s %.0fs" % [I18n.t("boss_debuff_anti_heal"), ceil(db_anti)])
			if db_hex > 0.0:
				db_parts.append("✦%s %.0fs" % [I18n.t("boss_debuff_hex"), ceil(db_hex)])
			var db_line: String = ("
" + " · ".join(db_parts)) if not db_parts.is_empty() else ""
			hud_boss_btn.tooltip_text = "%s · %s%s
%s
%s" % [I18n.pick(bmeta, "name"), arm_stat, db_line, I18n.t("codex_hint_" + str(boss["id"])), I18n.t("boss_bar_tip")]
		if hud_boss_cast_badge != null:
			hud_boss_cast_badge.visible = casting_soon or interrupt_flash
			if interrupt_flash:
				hud_boss_cast_badge.text = I18n.t("boss_delay_callout")
				if str(hud_boss_cast_badge.get_meta("badge_mode", "")) != "delay":
					hud_boss_cast_badge.add_theme_stylebox_override("normal", _boss_badge_delay_sb)
					hud_boss_cast_badge.add_theme_color_override("font_color", Color(0.84, 1.0, 0.72))
					hud_boss_cast_badge.set_meta("badge_mode", "delay")
				hud_boss_cast_badge.modulate = Color.WHITE
			elif casting_soon:
				hud_boss_cast_badge.text = I18n.tf("boss_cast_warn_fmt", [cast_cd])
				if str(hud_boss_cast_badge.get_meta("badge_mode", "")) != "warn":
					hud_boss_cast_badge.add_theme_stylebox_override("normal", _boss_badge_warn_sb)
					hud_boss_cast_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
					hud_boss_cast_badge.set_meta("badge_mode", "warn")
				var urg_a: float = 0.78 + 0.22 * sin(float(Time.get_ticks_msec()) * 0.024) if cast_cd < 1.0 else 1.0
				hud_boss_cast_badge.modulate = Color(1.0, 1.0, 1.0, urg_a)
		if hud_boss_shield_bar != null:
			var sh_p: Control = hud_boss_shield_bar.get_parent() as Control
			var sh_max_w: float = maxf(0.0, (sh_p.size.x if sh_p != null else 300.0) - 8.0)
			if sh_taps > 0:
				hud_boss_shield_bar.visible = true
				hud_boss_shield_bar.offset_right = 4.0 + sh_max_w * clampf(float(sh_taps) / 4.0, 0.15, 1.0)
			else:
				hud_boss_shield_bar.visible = false
		if hud_boss_cast_bar != null:
			var bi_p: Control = hud_boss_cast_bar.get_parent() as Control
			var bar_max_w: float = maxf(0.0, (bi_p.size.x if bi_p != null else 300.0) - 8.0)
			if interrupt_flash:
				hud_boss_cast_bar.visible = true
				hud_boss_cast_bar.offset_right = 4.0 + bar_max_w
				hud_boss_cast_bar.color = Color(0.42, 0.96, 0.56, 0.95)
			elif casting_soon:
				hud_boss_cast_bar.visible = true
				var wind_r: float = clampf(1.0 - cast_cd / 2.5, 0.0, 1.0)
				hud_boss_cast_bar.offset_right = 4.0 + bar_max_w * wind_r
				if cast_cd < 1.0:
					var bp_c: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.024)
					hud_boss_cast_bar.color = Color(1.0, 0.68, 0.20, 0.95).lerp(Color(1.0, 0.24, 0.20, 0.98), bp_c)
				else:
					hud_boss_cast_bar.color = Color(1.0, 0.80, 0.24, 0.92)
			else:
				hud_boss_cast_bar.visible = false
		if interrupt_flash:
			if _boss_wrap_warn_sb != null:
				_boss_wrap_warn_sb.border_color = Color(0.42, 0.94, 0.56)
				if not bool(hud_boss_wrap.get_meta("cast_warn", false)):
					hud_boss_wrap.add_theme_stylebox_override("panel", _boss_wrap_warn_sb)
				hud_boss_wrap.set_meta("cast_warn", true)
		elif casting_soon:
			if _boss_wrap_warn_sb != null:
				var bpulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * (0.024 if cast_cd < 1.0 else 0.016))
				_boss_wrap_warn_sb.border_color = Color(1.0, 0.72, 0.16).lerp(Color(0.95, 0.22, 0.18), bpulse)
				if not bool(hud_boss_wrap.get_meta("cast_warn", false)):
					hud_boss_wrap.add_theme_stylebox_override("panel", _boss_wrap_warn_sb)
				hud_boss_wrap.set_meta("cast_warn", true)
		elif bool(hud_boss_wrap.get_meta("cast_warn", false)):
			if _boss_wrap_normal_sb != null:
				hud_boss_wrap.add_theme_stylebox_override("panel", _boss_wrap_normal_sb)
			hud_boss_wrap.set_meta("cast_warn", false)
	else:
		hud_boss_wrap.visible = false
		hud_boss_wrap.scale = Vector2.ONE
		_boss_trail_id = ""
		_boss_trail_ratio = 100.0
		if hud_boss_shield_bar != null:
			hud_boss_shield_bar.visible = false
		if hud_boss_cast_badge != null:
			hud_boss_cast_badge.visible = false
		if hud_boss_cast_bar != null:
			hud_boss_cast_bar.visible = false
	var hud_vp_w: float = get_viewport_rect().size.x
	if hud_status_pill != null and is_instance_valid(hud_status_pill):
		var sp_st: int = int(hud_status_pill.get_meta("st_top", 8))
		var sp_sl: int = int(hud_status_pill.get_meta("sl", 8))
		hud_status_pill.position = Vector2(float(sp_sl), float(sp_st + (100 if (hud_boss_wrap.visible and hud_vp_w < 1060.0) else 60)))
	if dps_panel != null and is_instance_valid(dps_panel):
		var dps_st: int = int(dps_panel.get_meta("st_top", 8))
		var dps_sb: int = int(dps_panel.get_meta("sb_bot", 8))
		var dps_vp: Vector2 = get_viewport_rect().size
		var dps_top_y: float = float(dps_st + (100 if (hud_boss_wrap.visible and dps_vp.x < 1060.0) else 60))
		dps_panel.offset_top = dps_top_y
		var dps_max_h: float = 132.0 if _dps_top3_only else 272.0
		var dps_bot_pad: int = 108 if dps_vp.x < 1180.0 else 64
		dps_panel.offset_bottom = maxf(dps_top_y + 110.0, minf(dps_top_y + dps_max_h, dps_vp.y - float(dps_sb + dps_bot_pad)))

	var ucd: float = float(arena.hero["ult_cd"])
	var umax: float = maxf(1.0, float(arena.hero["ult_max_cd"]))
	var uratio: float = clampf(1.0 - ucd / umax, 0.0, 1.0)
	var hero_ready_live: bool = (ucd <= 0.0 and not arena.enemies.is_empty())
	if hud_hero_lv_lbl != null:
		hud_hero_lv_lbl.text = "Lv.%d" % int(arena.hero["lv"])
	if hud_hero_ult_fill != null:
		hud_hero_ult_fill.size = Vector2(50.0 * uratio, 5.0)
		hud_hero_ult_fill.color = Color(1.0, 0.84, 0.26, 0.98) if uratio >= 0.999 else Color(0.32, 0.90, 0.28, 0.98)
	var h_xp_info: Dictionary = arena.get_hero_xp_progress()
	if hud_hero_ring != null and is_instance_valid(hud_hero_ring):
		hud_hero_ring.ult_ready = hero_ready_live
		hud_hero_ring.ult_ratio = uratio
		hud_hero_ring.xp_ratio = float(h_xp_info.get("ratio", 0.0))
		hud_hero_ring.queue_redraw()
	if hud_hero_clip != null and is_instance_valid(hud_hero_clip):
		hud_hero_clip.modulate = Color(0.76, 0.74, 0.70, 0.95) if (ucd <= 0.0 and arena.enemies.is_empty()) else Color.WHITE
	if hud_hero_cd_lbl != null:
		hud_hero_cd_lbl.text = ("%ds" % maxi(1, int(ceil(ucd)))) if ucd > 0.0 else ""
	if hud_hero_btn != null:
		var h_id_hud: String = str(arena.hero.get("id", GameData.selected_hero))
		var h_lv_cur: int = int(h_xp_info.get("lv", 1))
		var h_tip_k: String = "%s|%d|%d|%d|%s" % [h_id_hud, int(ceil(ucd)), h_lv_cur, int(h_xp_info.get("xp", 0)), I18n.lang]
		if h_tip_k != _last_hero_tip_k:
			_last_hero_tip_k = h_tip_k
			var h_nm_hud: String = I18n.pick(GameData.HEROES.get(h_id_hud, GameData.HEROES["blademaster"]), "name")
			var h_ult_tip: String = I18n.tf("hero_ult_tip_cd_fmt", [h_nm_hud, ucd]) if ucd > 0.0 else I18n.tf("hero_ult_tip_ready_fmt", [h_nm_hud])
			var h_lv_max: int = int(h_xp_info.get("max_lv", 15))
			var h_xp_line: String = I18n.tf("hero_xp_max_tip_fmt", [h_lv_cur, h_lv_max]) if h_lv_cur >= h_lv_max else I18n.tf("hero_xp_tip_fmt", [h_lv_cur, h_lv_max, int(h_xp_info.get("xp", 0)), int(h_xp_info.get("need", 100))])
			hud_hero_btn.tooltip_text = "%s\n%s" % [h_ult_tip, h_xp_line]
		var h_wrap: Control = hud_hero_btn.get_parent() as Control
		if h_wrap != null:
			if hero_ready_live:
				var upulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.0065)
				h_wrap.modulate = Color(1.0 + 0.14 * upulse, 1.0 + 0.10 * upulse, 1.0 - 0.04 * upulse, 1.0)
			else:
				h_wrap.modulate = Color.WHITE

	_refresh_spell_orb(hud_blizzard_orb, "blizzard")
	_refresh_spell_orb(hud_thunder_orb, "thunder")
	if _dragging_skill != "" and arena.aim_skill_id == _dragging_skill:
		var aim_st_top: int = int(hud_aim_banner.get_meta("st_top", 8))
		var aim_y_off: int = 100 if (hud_boss_wrap != null and hud_boss_wrap.visible) else 58
		hud_aim_banner.offset_top = float(aim_st_top + aim_y_off)
		hud_aim_banner.offset_bottom = float(aim_st_top + aim_y_off + 42)
		if arena.show_aim_reticle:
			hud_aim_banner.text = arena.skill_aim_summary()
		else:
			hud_aim_banner.text = I18n.t("skill_cancel_hint" if _skill_dragged else "bullet_time_tip")
	if hud_overdrive_orb != null:
		var od_t: float = arena.soul_overdrive_timer
		hud_overdrive_orb.active_rem = od_t
		hud_overdrive_orb.active_max = 24.0 if od_t > 12.0 else 12.0
		hud_overdrive_orb.charge_ratio = clampf(float(arena.run_souls) / 3.0, 0.0, 1.0) if od_t <= 0.0 else -1.0
		hud_overdrive_orb.dimmed = (arena.run_souls < 3 and od_t <= 0.0)
		if od_t > 0.0:
			var od_sec_i: int = int(ceil(od_t))
			hud_overdrive_orb.badge_txt = ("%s·%ds" % [I18n.t("overdrive_cd_cut_short" if od_t >= 23.0 else "overdrive_ext_short"), od_sec_i]) if arena.run_souls >= 3 else "%ds" % od_sec_i
			hud_overdrive_orb.tooltip_text = I18n.tf("overdrive_rem_fmt", [od_sec_i])
		elif arena.run_souls < 3:
			hud_overdrive_orb.badge_txt = "%d/3◈" % arena.run_souls
			hud_overdrive_orb.tooltip_text = I18n.tf("overdrive_need_souls_fmt", [arena.run_souls, 3]) + "\n" + I18n.t("overdrive_tip")
		else:
			hud_overdrive_orb.badge_txt = "3◈"
			hud_overdrive_orb.tooltip_text = I18n.t("overdrive_tip")
		hud_overdrive_orb.queue_redraw()

	if hud_zoom_btn != null:
		hud_zoom_btn.text = "🔍\n%d%%" % int(round(arena.cam_zoom * 100.0))

	if hud_xp_btn != null:
		hud_xp_btn.visible = not arena.vault_mode
		if arena.xp_boss_used_this_wave:
			hud_xp_btn.text = I18n.t("xp_boss_done_short")
			hud_xp_btn.tooltip_text = I18n.t("boss_btn_used_tip") + "\n" + I18n.t("xp_boss_tip")
			hud_xp_btn.disabled = true
			_apply_challenge_btn_visual(hud_xp_btn, "done", Color(0.20, 0.54, 0.78))
		elif not arena.in_wave:
			hud_xp_btn.text = I18n.t("xp_boss_short")
			hud_xp_btn.tooltip_text = I18n.t("boss_btn_wait_wave_tip") + "\n" + I18n.t("xp_boss_tip")
			hud_xp_btn.disabled = true
			_apply_challenge_btn_visual(hud_xp_btn, "idle", Color(0.20, 0.54, 0.78))
		elif arena.xp_boss_cd > 0.0:
			hud_xp_btn.text = "★ %ds" % int(ceil(arena.xp_boss_cd))
			hud_xp_btn.tooltip_text = I18n.tf("boss_btn_cd_tip_fmt", [int(ceil(arena.xp_boss_cd))]) + "\n" + I18n.t("xp_boss_tip")
			hud_xp_btn.disabled = true
			_apply_challenge_btn_visual(hud_xp_btn, "cd", Color(0.20, 0.54, 0.78))
		else:
			hud_xp_btn.text = I18n.t("xp_boss_short")
			hud_xp_btn.tooltip_text = I18n.t("xp_boss_tip")
			hud_xp_btn.disabled = false
			_apply_challenge_btn_visual(hud_xp_btn, "ready", Color(0.20, 0.54, 0.78))

	if hud_bounty_btn != null:
		if arena.vault_mode:
			hud_bounty_btn.text = I18n.t("early_settle")
			hud_bounty_btn.tooltip_text = I18n.t("vault_early_settle_tip")
			hud_bounty_btn.disabled = false
			_apply_challenge_btn_visual(hud_bounty_btn, "ready", Color(0.68, 0.46, 0.14))
		elif arena.bounty_used_this_wave:
			hud_bounty_btn.text = I18n.t("bounty_done_short")
			hud_bounty_btn.tooltip_text = I18n.t("boss_btn_used_tip") + "\n" + I18n.t("bounty_tip")
			hud_bounty_btn.disabled = true
			_apply_challenge_btn_visual(hud_bounty_btn, "done", Color(0.68, 0.46, 0.14))
		elif not arena.in_wave:
			hud_bounty_btn.text = I18n.t("bounty_short")
			hud_bounty_btn.tooltip_text = I18n.t("boss_btn_wait_wave_tip") + "\n" + I18n.t("bounty_tip")
			hud_bounty_btn.disabled = true
			_apply_challenge_btn_visual(hud_bounty_btn, "idle", Color(0.68, 0.46, 0.14))
		elif arena.bounty_cd > 0.0:
			hud_bounty_btn.text = "♛ %ds" % int(ceil(arena.bounty_cd))
			hud_bounty_btn.tooltip_text = I18n.tf("boss_btn_cd_tip_fmt", [int(ceil(arena.bounty_cd))]) + "\n" + I18n.t("bounty_tip")
			hud_bounty_btn.disabled = true
			_apply_challenge_btn_visual(hud_bounty_btn, "cd", Color(0.68, 0.46, 0.14))
		else:
			hud_bounty_btn.text = I18n.t("bounty_short")
			hud_bounty_btn.tooltip_text = I18n.t("bounty_tip")
			hud_bounty_btn.disabled = false
			_apply_challenge_btn_visual(hud_bounty_btn, "ready", Color(0.68, 0.46, 0.14))

	if hud_shield_lbl != null and hud_next_wave_btn != null:
		var ec_urgent: bool = false
		if arena.vault_mode:
			hud_shield_lbl.text = I18n.t("shield_next")
			hud_next_wave_btn.tooltip_text = I18n.t("shield_vault_tip")
			hud_next_wave_btn.disabled = true
		elif arena.in_wave and arena.spawn_queue.size() > 0:
			hud_shield_lbl.text = I18n.tf("shield_spawn_fmt", [arena.spawn_queue.size()])
			hud_next_wave_btn.tooltip_text = I18n.tf("shield_spawn_tip_fmt", [arena.spawn_queue.size()])
			hud_next_wave_btn.disabled = true
		elif arena.in_wave and arena.wave % 5 == 0:
			hud_shield_lbl.text = I18n.t("shield_boss")
			hud_next_wave_btn.tooltip_text = I18n.t("shield_boss_tip")
			hud_next_wave_btn.disabled = true
		elif arena.in_wave and arena.can_call_next_wave():
			var ec_g: int = arena.overlap_gold()
			var ec_s: int = maxi(1, int(ceil(arena.wave_overtime)))
			ec_urgent = (ec_s <= 8)
			hud_shield_lbl.text = I18n.tf("shield_early_fmt", [ec_g, ec_s])
			hud_next_wave_btn.tooltip_text = I18n.tf("early_call_tip_fmt", [ec_g])
			hud_next_wave_btn.disabled = false
		else:
			hud_shield_lbl.text = I18n.t("shield_next")
			hud_next_wave_btn.tooltip_text = I18n.t("next_wave_tip")
			hud_next_wave_btn.disabled = not arena.can_call_next_wave()
		hud_shield_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.56) if ec_urgent else GOLD_TEXT)
		if hud_early_bar != null:
			var show_eb: bool = (not arena.vault_mode and arena.in_wave and arena.spawn_queue.is_empty() and arena.wave % 5 != 0 and arena.can_call_next_wave())
			hud_early_bar.visible = show_eb
			if show_eb:
				var eb_max: float = maxf(1.0, 30.0 + float(arena.chapter_tier) * 8.0)
				hud_early_bar.size.x = maxf(4.0, 52.0 * clampf(arena.wave_overtime / eb_max, 0.0, 1.0))
				hud_early_bar.color = Color(1.0, 0.45, 0.36) if ec_urgent else GOLD_TEXT
		if hud_next_wave_btn.get_parent() is Control:
			var nw_p: Control = hud_next_wave_btn.get_parent() as Control
			if hud_next_wave_btn.disabled:
				nw_p.modulate = Color(0.72, 0.68, 0.65)
			elif arena.in_wave and arena.can_call_next_wave():
				var ep_freq: float = 0.016 if ec_urgent else 0.008
				var ep: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * ep_freq)
				var ep_base: Color = Color(1.0, 0.55, 0.45) if ec_urgent else Color(1.0, 0.94, 0.74)
				nw_p.modulate = ep_base.lerp(Color.WHITE, ep)
			else:
				nw_p.modulate = Color.WHITE

func _refresh_battle_hud() -> void:
	if not battle_layer.visible or hud_speed_btn == null:
		return
	_refresh_quick_offer()
	hud_speed_btn.text = "⏩\n%.1fx" % arena.game_speed
	if arena.game_speed >= 1.9:
		hud_speed_btn.add_theme_color_override("font_color", Color(0.10, 0.48, 0.22))
	elif arena.game_speed >= 1.4:
		hud_speed_btn.add_theme_color_override("font_color", Color(0.68, 0.36, 0.04))
	else:
		hud_speed_btn.add_theme_color_override("font_color", INK_DARK)
	if hud_zoom_btn != null:
		hud_zoom_btn.text = "🔍\n%d%%" % int(round(arena.cam_zoom * 100.0))
	if hud_auto_btn != null:
		hud_auto_btn.text = I18n.t("auto_wave_short_on" if arena.auto_wave else "auto_wave_short_off")
		hud_auto_btn.tooltip_text = "%s\n%s" % [I18n.t("auto_wave_on" if arena.auto_wave else "auto_wave_off"), I18n.t("auto_wave_btn_tip")]
		_apply_toggle_pill_style(hud_auto_btn, arena.auto_wave)
	if hud_auto_combat_btn != null:
		hud_auto_combat_btn.text = I18n.t("auto_combat_short_on" if arena.auto_combat else "auto_combat_short_off")
		hud_auto_combat_btn.tooltip_text = "%s\n%s" % [I18n.t("auto_combat_on" if arena.auto_combat else "auto_combat_off"), I18n.t("auto_combat_btn_tip")]
		_apply_toggle_pill_style(hud_auto_combat_btn, arena.auto_combat)
	if arena.active_anomaly != "":
		var full_anom: String = I18n.t("anom_" + arena.active_anomaly)
		var anom_compact: bool = get_viewport().get_visible_rect().size.y < 480.0
		var anom_txt: String = I18n.t("anom_" + arena.active_anomaly + "_short") if anom_compact else full_anom
		var anom_tip: String = full_anom
		if arena.endless_mode:
			var na: Dictionary = arena.get_next_abyss_anomaly_info()
			anom_txt += " (%dW)" % int(na["waves_left"])
			anom_tip += "\n" + I18n.tf("anom_next_fmt", [int(na["waves_left"]), int(na["next_wave"]), I18n.t("anom_" + str(na["next_id"]))])
		hud_anomaly_lbl.text = anom_txt
		hud_anomaly_lbl.tooltip_text = anom_tip
	else:
		hud_anomaly_lbl.text = ""
		hud_anomaly_lbl.tooltip_text = ""
	_refresh_mythic_ready_pad()
	if hud_dps_btn != null:
		hud_dps_btn.modulate = Color(0.82, 1.0, 0.86) if dps_panel_open else Color.WHITE
	if dps_panel != null:
		dps_panel.visible = dps_panel_open
		if dps_panel.visible:
			_rebuild_dps_bars()

func _on_boss_interrupted(_boss_id: String, _delay_sec: float) -> void:
	_boss_interrupt_flash_until = Time.get_ticks_msec() + 650
	AudioManager.play_boss_interrupt_sfx()
	if hud_boss_wrap != null and hud_boss_wrap.visible and is_inside_tree():
		if _boss_interrupt_tween != null and _boss_interrupt_tween.is_valid():
			_boss_interrupt_tween.kill()
		hud_boss_wrap.pivot_offset = hud_boss_wrap.size * 0.5
		_boss_interrupt_tween = create_tween()
		_boss_interrupt_tween.tween_property(hud_boss_wrap, "scale", Vector2(1.06, 1.08), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_boss_interrupt_tween.tween_property(hud_boss_wrap, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_refresh_battle_hud()

func _fmt_compact_num(v: float) -> String:
	if v >= 1000000000.0:
		return "%.1fB" % (v / 1000000000.0)
	if v >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if v >= 10000.0:
		return "%.1fK" % (v / 1000.0)
	return "%d" % int(round(v))

func _rebuild_dps_bars() -> void:
	for c in dps_panel.get_children():
		c.queue_free()
	var p_inner: PanelContainer = PanelContainer.new()
	p_inner.add_theme_stylebox_override("panel", _make_parchment_style(true, 10, 8))
	dps_panel.add_child(p_inner)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p_inner.add_child(vb)

	var keys: Array[String] = ["archer", "frost", "poison", "cannon", "lightning", "aura", "hero", "skills"]
	var total: float = 0.0
	var top_val: float = 0.0
	for k in keys:
		var dv: float = float(arena.damage_stats.get(k, 0.0))
		total += dv
		if dv > top_val:
			top_val = dv
	var denom: float = maxf(1.0, total)
	keys.sort_custom(func (a: String, b: String) -> bool:
		return float(arena.damage_stats.get(a, 0.0)) > float(arena.damage_stats.get(b, 0.0))
	)

	var hdr_hb: HBoxContainer = HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 6)
	vb.add_child(hdr_hb)

	var hdr_l: Label = Label.new()
	hdr_l.text = I18n.t("dps_scroll_title")
	hdr_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_l.clip_text = true
	hdr_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_l.mouse_filter = Control.MOUSE_FILTER_PASS
	hdr_l.tooltip_text = hdr_l.text
	hdr_l.add_theme_font_size_override("font_size", 13)
	hdr_l.add_theme_color_override("font_color", INK_DARK)
	hdr_hb.add_child(hdr_l)

	var tot_l: Label = Label.new()
	tot_l.text = "⚔ %s" % _fmt_compact_num(total)
	tot_l.mouse_filter = Control.MOUSE_FILTER_PASS
	tot_l.tooltip_text = "%s: %s" % [I18n.t("dps_title"), _fmt_compact_num(total)]
	tot_l.add_theme_font_size_override("font_size", 12)
	tot_l.add_theme_color_override("font_color", INK_RED)
	hdr_hb.add_child(tot_l)

	var top_b: Button = _make_btn(I18n.t("dps_all_short" if _dps_top3_only else "dps_top3_short"), Vector2(46.0, 32.0), Color(0.24, 0.44, 0.30) if _dps_top3_only else Color(0.42, 0.32, 0.20), 11)
	top_b.tooltip_text = I18n.t("dps_toggle_all_tip" if _dps_top3_only else "dps_toggle_top3_tip")
	top_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		_dps_top3_only = not _dps_top3_only
		_dps_scroll_y = 0
		_refresh_battle_hud()
	)
	hdr_hb.add_child(top_b)

	var cls_b: Button = _make_btn("✕", Vector2(36.0, 36.0), Color(0.56, 0.24, 0.16), 13)
	cls_b.tooltip_text = I18n.t("close")
	cls_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		dps_panel_open = false
		dps_panel.visible = false
		_refresh_battle_hud()
	)
	hdr_hb.add_child(cls_b)

	var rows_sc: ScrollContainer = ScrollContainer.new()
	rows_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows_sc.get_v_scroll_bar().value_changed.connect(func (v: float) -> void: _dps_scroll_y = int(v))
	rows_sc.set_deferred("scroll_vertical", _dps_scroll_y)
	vb.add_child(rows_sc)

	var rows_vb: VBoxContainer = VBoxContainer.new()
	rows_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_vb.add_theme_constant_override("separation", 4)
	rows_sc.add_child(rows_vb)

	if total <= 0.0:
		var emp_l: Label = Label.new()
		emp_l.text = I18n.t("dps_empty_hint")
		emp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emp_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		emp_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		emp_l.custom_minimum_size = Vector2(0.0, 72.0)
		emp_l.add_theme_font_size_override("font_size", 12)
		emp_l.add_theme_color_override("font_color", INK_MID)
		rows_vb.add_child(emp_l)
		return

	var rank_i: int = 0
	for k in keys:
		if _dps_top3_only and rank_i >= 3:
			break
		var val: float = float(arena.damage_stats.get(k, 0.0))
		if total > 0.0 and val <= 0.0:
			continue
		var pct: float = (val * 100.0 / denom) if total > 0.0 else 0.0
		var rel_pct: float = (val * 100.0 / maxf(1.0, top_val)) if total > 0.0 else 0.0
		var is_mvp: bool = (total > 0.0 and rank_i == 0)
		rank_i += 1
		var nm: String = I18n.pick(GameData.TOWERS[k], "name") if GameData.TOWERS.has(k) else (
			I18n.t("dps_hero") if k == "hero" else I18n.t("dps_skills")
		)
		var bar_col: Color = GameData.TOWERS[k]["color"] if GameData.TOWERS.has(k) else (
			Color(0.95, 0.62, 0.16) if k == "hero" else Color(0.28, 0.68, 0.92)
		)
		var ico_tex: Texture2D = null
		if GameData.TOWERS.has(k):
			ico_tex = _get_tex(str(GameData.TOWERS[k]["sprite"]))
		elif k == "hero":
			var cur_hid: String = str(arena.hero.get("id", GameData.selected_hero))
			ico_tex = _get_tex(str(GameData.HEROES.get(cur_hid, GameData.HEROES["blademaster"])["portrait"]))
		else:
			ico_tex = _get_tex("res://assets/ui/kr_orb_thunder.png")

		var r_hb: HBoxContainer = HBoxContainer.new()
		r_hb.add_theme_constant_override("separation", 5)
		rows_vb.add_child(r_hb)

		if ico_tex != null:
			r_hb.add_child(_make_icon_rect(ico_tex, Vector2(20.0, 20.0)))

		var row: Control = Control.new()
		row.custom_minimum_size = Vector2(168.0 if get_viewport_rect().size.x < 1060.0 else 216.0, 21.0)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_hb.add_child(row)

		var pb: ProgressBar = ProgressBar.new()
		pb.set_anchors_preset(Control.PRESET_FULL_RECT)
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.max_value = 100.0
		pb.value = rel_pct
		pb.show_percentage = false
		pb.add_theme_stylebox_override("background", _make_style(Color(0.24, 0.15, 0.08, 0.92), Color(0.96, 0.80, 0.28) if is_mvp else Color(0.46, 0.30, 0.14), 5, 2 if is_mvp else 1, 0, 0))
		pb.add_theme_stylebox_override("fill", _make_style(bar_col.darkened(0.22), bar_col.lightened(0.18), 5, 1, 0, 0))
		row.add_child(pb)

		var txt_hb: HBoxContainer = HBoxContainer.new()
		txt_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		txt_hb.offset_left = 6.0
		txt_hb.offset_right = -6.0
		txt_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_hb.add_theme_constant_override("separation", 4)
		row.add_child(txt_hb)

		var name_txt: String = "%s%s" % ["♛ " if is_mvp else "", nm]
		var val_txt: String = "%s (%d%%)" % [_fmt_compact_num(val), int(round(pct))]
		var l: Label = Label.new()
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.text = name_txt
		_style_outlined_label(l, 11, GOLD_TEXT if is_mvp else Color.WHITE, 3)
		txt_hb.add_child(l)

		var vl: Label = Label.new()
		vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vl.text = val_txt
		_style_outlined_label(vl, 11, GOLD_TEXT if is_mvp else Color.WHITE, 3)
		txt_hb.add_child(vl)

		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.tooltip_text = "%s  %s" % [name_txt, val_txt]

func _on_pad_selected(pad_idx: int) -> void:
	if pad_idx < 0 or pad_idx >= arena.pads.size():
		if _active_pad_dialog_idx >= 0:
			_close_pad_dialog()
		return
	_open_pad_dialog(pad_idx)

func _close_pad_dialog() -> void:
	_active_pad_dialog_idx = -1
	_pad_dialog_gold_lbl = null
	if arena != null:
		arena.selected_pad = -1
		arena.pending_sell_pad = -1
		arena.queue_redraw()
	_clear_modals()

func _open_pad_dialog(pad_idx: int, animate: bool = true) -> void:
	if pad_idx < 0 or pad_idx >= arena.pads.size():
		return
	_active_pad_dialog_idx = pad_idx
	arena.selected_pad = pad_idx
	var p: Dictionary = arena.pads[pad_idx]
	var tid: String = str(p["tower_id"])
	if tid == "":
		_build_empty_pad_dialog(pad_idx, p)
	else:
		_build_tower_inspector_dialog(pad_idx, p, animate)

# Let the player recognize each upgrade on the field before spending gold.
# The face and keep share the atlas and pivot used by Arena._draw_bastion.
func _armory_icon(kind: String, branch: String, size_px: float) -> TextureRect:
	var col: int = Arena.CROWN_COL[kind]
	var crown := Arena.crown_row(kind, branch)
	var foot := AtlasTexture.new()
	foot.atlas = Arena.ARMORY
	foot.region = Arena.armory_region(col, 2 if crown == 3 else 0)
	var head := AtlasTexture.new()
	head.atlas = Arena.ARMORY
	head.region = Arena.armory_region(col, crown)
	var icon := _make_icon_rect(foot, Vector2.ONE * size_px)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var overlay := _make_icon_rect(head, Vector2.ZERO)
	icon.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return icon

func _armory_preview(kind: String) -> HBoxContainer:
	var ribbon := HBoxContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_constant_override("separation", 3)
	var rank := Label.new()
	rank.text = "Lv.4"
	rank.add_theme_font_size_override("font_size", 12)
	rank.add_theme_color_override("font_color", INK_RED)
	ribbon.add_child(rank)
	for option in GameData.TOWERS[kind].branches:
		ribbon.add_child(_armory_icon(kind, option.id, 36.0))
		var title := Label.new()
		title.text = I18n.pick(option, "name")
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_font_size_override("font_size", 12)
		title.add_theme_color_override("font_color", INK_DARK)
		ribbon.add_child(title)
	return ribbon

func _build_empty_pad_dialog(pad_idx: int, p: Dictionary) -> void:
	var title: String = I18n.t("build_tower")
	if bool(p["vip"]):
		title += "  ·  " + I18n.t("vip_pad_bonus")
	elif bool(p["econ_zone"]):
		title += "  ·  " + I18n.t("econ_zone_bonus")
	var vb: VBoxContainer = _create_modal_card(title, Vector2(1080.0, 536.0), true)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer

	_pad_dialog_gold_lbl = Label.new()
	_pad_dialog_gold_lbl.text = "🪙 %dG   ⚒ %d" % [arena.gold, arena.hammers]
	_style_outlined_label(_pad_dialog_gold_lbl, 16, GOLD_TEXT, 3)
	hdr.add_child(_pad_dialog_gold_lbl)

	var cb: Button = _make_btn("✕ " + I18n.t("close"), Vector2(96.0, 48.0), Color(0.68, 0.22, 0.18), 14)
	cb.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_close_pad_dialog()
	)
	hdr.add_child(cb)

	var vp_b: Vector2 = get_viewport().get_visible_rect().size
	var compact_build: bool = vp_b.y < 480.0 or vp_b.x < 960.0
	var tip_l: Label = Label.new()
	tip_l.text = I18n.t("tap_outside_tip")
	tip_l.visible = not compact_build
	_style_outlined_label(tip_l, 13, CREAM_TEXT, 2)
	vb.add_child(tip_l)
	var b_scroll: ScrollContainer = ScrollContainer.new()
	b_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	b_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(b_scroll)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2 if compact_build else 3
	grid.add_theme_constant_override("h_separation", 8 if compact_build else 12)
	grid.add_theme_constant_override("v_separation", 8 if compact_build else 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b_scroll.add_child(grid)

	var next_fc_b: Dictionary = arena.scout_next_wave()
	var next_has_air: bool = int(next_fc_b.get("air", 0)) > 0
	for bt in GameData.TOWER_ORDER:
		var tmeta: Dictionary = GameData.TOWERS[bt]
		var cost: int = int(tmeta["cost"])
		var can_afford: bool = arena.gold >= cost
		var syn_txt: String = arena.get_build_synergy_hint(pad_idx, bt)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if compact_build:
			card.custom_minimum_size = Vector2(0.0, 118.0 if syn_txt != "" else 106.0)
		var p_mod: Color = Color.WHITE if can_afford else Color(0.76, 0.72, 0.68, 0.92)
		card.add_theme_stylebox_override("panel", _make_parchment_style(syn_txt != "" and can_afford, 0, 0, p_mod))
		grid.add_child(card)

		var stack: Control = Control.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(stack)

		var inner_mc: MarginContainer = MarginContainer.new()
		inner_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner_mc.add_theme_constant_override("margin_left", 10 if compact_build else 20)
		inner_mc.add_theme_constant_override("margin_right", 10 if compact_build else 22)
		inner_mc.add_theme_constant_override("margin_top", 8 if compact_build else 16)
		inner_mc.add_theme_constant_override("margin_bottom", 8 if compact_build else 16)
		inner_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(inner_mc)

		var face := VBoxContainer.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_theme_constant_override("separation", 2)
		inner_mc.add_child(face)
		var chb := HBoxContainer.new()
		chb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		chb.add_theme_constant_override("separation", 8 if compact_build else 10)
		chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(chb)
		if not compact_build:
			face.add_child(_armory_preview(bt))

		var ico_center: CenterContainer = CenterContainer.new()
		ico_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(ico_center)
		var tr := _armory_icon(bt, "", 46.0 if compact_build else 64.0)
		tr.modulate = Color.WHITE if can_afford else Color(0.58, 0.56, 0.54)
		ico_center.add_child(tr)

		var rvb: VBoxContainer = VBoxContainer.new()
		rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvb.add_theme_constant_override("separation", 4)
		rvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(rvb)

		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rvb.add_child(top_row)

		var nm_l: Label = Label.new()
		nm_l.text = I18n.pick(tmeta, "name")
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_l.clip_text = true
		nm_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm_l.add_theme_font_size_override("font_size", 17)
		nm_l.add_theme_color_override("font_color", INK_DARK if can_afford else INK_MID)
		top_row.add_child(nm_l)

		var cost_l: Label = Label.new()
		cost_l.text = "🪙 %dG" % cost
		cost_l.add_theme_font_size_override("font_size", 16)
		cost_l.add_theme_color_override("font_color", INK_GREEN if can_afford else INK_RED)
		top_row.add_child(cost_l)

		var role_l: Label = Label.new()
		role_l.text = I18n.t("cap_tag_" + bt) + I18n.t("role_" + bt)
		role_l.clip_text = true
		role_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		role_l.add_theme_font_size_override("font_size", 12)
		var is_air_ctr: bool = next_has_air and (bt == "archer" or bt == "lightning")
		role_l.add_theme_color_override("font_color", INK_BLUE if is_air_ctr else INK_MID)
		rvb.add_child(role_l)

		var st_l: Label = Label.new()
		st_l.text = "%s %d  ·  %.2fs  ·  %s %d" % [
			I18n.t("stat_dmg"), int(tmeta["dmg"]),
			float(tmeta["rate"]),
			I18n.t("stat_range"), int(tmeta["range"])
		]
		st_l.clip_text = true
		st_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		st_l.add_theme_font_size_override("font_size", 12)
		st_l.add_theme_color_override("font_color", INK_BLUE)
		rvb.add_child(st_l)

		if syn_txt != "":
			var syn_l: Label = Label.new()
			syn_l.text = syn_txt
			if compact_build:
				syn_l.clip_text = true
				syn_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			else:
				syn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				syn_l.add_theme_constant_override("line_spacing", -3)
			syn_l.add_theme_font_size_override("font_size", 11 if compact_build else 12)
			syn_l.add_theme_color_override("font_color", INK_PURPLE)
			rvb.add_child(syn_l)

		var hit_btn: Button = Button.new()
		hit_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit_btn.flat = true
		hit_btn.focus_mode = Control.FOCUS_NONE
		hit_btn.disabled = not can_afford
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var bt_tip: String = role_l.text
		if syn_txt != "":
			bt_tip += "
" + syn_txt
		if not can_afford:
			bt_tip += "
" + I18n.tf("shortfall_gold_fmt", [cost - arena.gold])
		hit_btn.tooltip_text = bt_tip
		hit_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.9, 0.35, 0.14), Color(0.84, 0.56, 0.12), 12, 2, 0, 0))
		hit_btn.add_theme_stylebox_override("pressed", _make_style(Color(0.9, 0.72, 0.24, 0.24), Color(0.84, 0.56, 0.12), 12, 2, 0, 0))
		var bt_cap: String = bt
		hit_btn.pressed.connect(func () -> void:
			if arena.build_tower(pad_idx, bt_cap):
				_close_pad_dialog()
		)
		stack.add_child(hit_btn)
		_attach_press_bounce(hit_btn, card)

func _refresh_pad_focus() -> void:
	if _pad_focus_lbl == null or _active_pad_dialog_idx < 0 or _active_pad_dialog_idx >= arena.pads.size():
		return
	var p := arena.pads[_active_pad_dialog_idx]
	var target := arena.tower_focus(_active_pad_dialog_idx)
	var text := I18n.t("prio_wait" if arena.can_target_air(p) else "prio_ground")
	if p.ice_seal_hp > 0:
		text = I18n.t("trait_iceseal")
	elif not target.is_empty():
		var hp := clampi(ceili(100.0 * target.hp / target.max_hp), 1, 100)
		text = "%s · %.0f HP (%d%%)" % [I18n.pick(GameData.ENEMIES[target.id], "name"), ceilf(target.hp), hp]
	_pad_focus_lbl.text = I18n.tf("target_prio_fmt", [text])

func _build_tower_inspector_dialog(pad_idx: int, p: Dictionary, animate: bool = true) -> void:
	if animate:
		_inspector_scroll_y = 0
	var tid: String = str(p["tower_id"])
	var mid: String = str(p["mythic_id"])
	var is_mythic: bool = mid != ""
	var tmeta: Dictionary = GameData.MYTHIC_TOWERS[mid] if is_mythic else GameData.TOWERS[tid]
	var lv: int = int(p["level"])
	var star_lv: int = int(p["star_lv"])

	var hdr_title: String = "%s   %s%s" % [
		I18n.pick(tmeta, "name"),
		I18n.t("inspector_mythic_tag") if is_mythic else ("Lv.%d / 5" % lv),
		("   ★+%d" % star_lv) if star_lv > 0 else ""
	]
	var vb: VBoxContainer = _create_modal_card(hdr_title, Vector2(920.0, 500.0), true, animate)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer

	_pad_dialog_gold_lbl = Label.new()
	_pad_dialog_gold_lbl.text = "🪙 %dG   ⚒ %d" % [arena.gold, arena.hammers]
	_style_outlined_label(_pad_dialog_gold_lbl, 16, GOLD_TEXT, 3)
	hdr.add_child(_pad_dialog_gold_lbl)

	var cb: Button = _make_btn("✕ " + I18n.t("close"), Vector2(96.0, 48.0), Color(0.68, 0.22, 0.18), 14)
	cb.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_close_pad_dialog()
	)
	hdr.add_child(cb)

	var body_sc: ScrollContainer = ScrollContainer.new()
	body_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(body_sc)
	body_sc.get_v_scroll_bar().value_changed.connect(func (v: float) -> void:
		_inspector_scroll_y = int(v)
	)
	if not animate and _inspector_scroll_y > 0:
		body_sc.set_deferred("scroll_vertical", _inspector_scroll_y)

	var body_hb: HBoxContainer = HBoxContainer.new()
	body_hb.add_theme_constant_override("separation", 14)
	body_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_sc.add_child(body_hb)

	var vp_insp: Vector2 = get_viewport_rect().size
	var compact_insp: bool = vp_insp.y < 480.0 or vp_insp.x < 860.0
	var narrow_insp: bool = vp_insp.x < 720.0
	# Left Parchment Scroll: Tower Art & Live Tactical Stats
	var left_card: PanelContainer = PanelContainer.new()
	left_card.custom_minimum_size = Vector2(216.0 if narrow_insp else (256.0 if compact_insp else 344.0), 0.0)
	left_card.add_theme_stylebox_override("panel", _make_parchment_style(is_mythic, 10 if compact_insp else 14, 8 if compact_insp else 12))
	body_hb.add_child(left_card)

	var lvb: VBoxContainer = VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 6 if compact_insp else 8)
	left_card.add_child(lvb)

	var top_profile: HBoxContainer = HBoxContainer.new()
	top_profile.add_theme_constant_override("separation", 8 if compact_insp else 12)
	lvb.add_child(top_profile)

	top_profile.add_child(_armory_icon(mid if is_mythic else tid, p.branch, 58.0 if compact_insp else 84.0))

	var p_meta_vb: VBoxContainer = VBoxContainer.new()
	p_meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_meta_vb.add_theme_constant_override("separation", 4)
	top_profile.add_child(p_meta_vb)

	var role_txt: String = I18n.pick(tmeta, "desc") if is_mythic else I18n.t("role_" + tid)
	var role_lbl: Label = Label.new()
	role_lbl.text = role_txt
	role_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role_lbl.add_theme_font_size_override("font_size", 13)
	role_lbl.add_theme_color_override("font_color", INK_DARK)
	p_meta_vb.add_child(role_lbl)

	if bool(p["vip"]):
		var vip_l: Label = Label.new()
		vip_l.text = I18n.t("vip_pad_bonus")
		vip_l.add_theme_font_size_override("font_size", 12)
		vip_l.add_theme_color_override("font_color", INK_RED)
		p_meta_vb.add_child(vip_l)

	if not is_mythic and str(p["branch"]) != "":
		for br in GameData.TOWERS[tid]["branches"]:
			var bd: Dictionary = br
			if str(bd["id"]) == str(p["branch"]):
				var br_l: Label = Label.new()
				br_l.text = "✦ %s: %s" % [I18n.pick(bd, "name"), I18n.pick(bd, "desc")]
				br_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				br_l.add_theme_font_size_override("font_size", 12)
				br_l.add_theme_color_override("font_color", INK_GREEN)
				p_meta_vb.add_child(br_l)

	var st: Dictionary = arena.get_pad_tower_stats(pad_idx)
	var cur_dmg: int = int(round(float(st.get("dmg", 0.0))))
	var nxt_dmg: int = int(round(float(st.get("next_dmg", 0.0))))
	var dmg_str: String = "%d → %d" % [cur_dmg, nxt_dmg] if nxt_dmg > cur_dmg else str(cur_dmg)

	var stats_box: PanelContainer = PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", _make_style(Color(0.86, 0.77, 0.58, 0.65), Color(0.56, 0.38, 0.18), 8, 1, 10, 8))
	lvb.add_child(stats_box)

	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = 2
	s_grid.add_theme_constant_override("h_separation", 12)
	s_grid.add_theme_constant_override("v_separation", 6)
	stats_box.add_child(s_grid)

	var cur_dps: int = int(round(float(st.get("dps", 0.0))))
	var nxt_dps: int = int(round(float(st.get("next_dps", 0.0))))
	var dps_delta: int = maxi(0, nxt_dps - cur_dps)
	var dps_str: String = "%d → %d (+%d)" % [cur_dps, nxt_dps, dps_delta] if dps_delta > 0 else str(cur_dps)
	var pen_v: float = float(st.get("pierce", 0.0))
	var crit_pct: int = int(round(float(st.get("crit_rate", 0.08)) * 100.0))
	var over_crit_v: float = float(st.get("over_crit", 0.0))
	var pen_crit_str: String = I18n.tf("inspector_crit_over_fmt", [pen_v, I18n.t("stat_crit"), int(round(over_crit_v * 150.0))]) if over_crit_v > 0.005 else ("%.1f  (%s %d%%)" % [pen_v, I18n.t("stat_crit"), crit_pct])
	var pen_crit_col: Color = Color(0.72, 0.38, 0.04) if over_crit_v > 0.005 else INK_BLUE
	var stat_rows: Array = [
		[I18n.t("stat_dmg"), dmg_str, INK_GREEN if nxt_dmg > cur_dmg else INK_DARK],
		[I18n.t("stat_dps"), dps_str, INK_GREEN if nxt_dps > cur_dps else INK_DARK],
		[I18n.t("stat_rate"), "%.2fs" % float(st.get("rate", 0.5)), INK_DARK],
		[I18n.t("stat_range"), "%d" % int(round(float(st.get("range", 220.0)))), INK_DARK],
		[I18n.t("stat_pen"), pen_crit_str, pen_crit_col],
		[I18n.t("stat_dealt"), "%s  (%s %d)" % [_fmt_compact_num(float(st.get("dealt", 0.0))), I18n.t("stat_kills"), int(st.get("kills", 0))], INK_RED]
	]
	var a_dmg_p: int = int(round(float(st.get("aura_dmg", 0.0)) * 100.0))
	var a_spd_p: int = int(round(float(st.get("aura_spd", 0.0)) * 100.0))
	var a_crit_p: int = int(round(float(st.get("aura_crit", 0.0)) * 100.0))
	if a_dmg_p > 0 or a_spd_p > 0 or a_crit_p > 0:
		var a_parts: PackedStringArray = PackedStringArray()
		if a_dmg_p > 0:
			a_parts.append("+%d%% %s" % [a_dmg_p, I18n.t("stat_dmg")])
		if a_spd_p > 0:
			a_parts.append("+%d%% %s" % [a_spd_p, I18n.t("stat_spd_short")])
		if a_crit_p > 0:
			a_parts.append("+%d%% %s" % [a_crit_p, I18n.t("stat_crit")])
		stat_rows.append([I18n.t("stat_aura_buff"), " · ".join(a_parts), INK_GREEN])
	var dup_sc_v: float = float(st.get("dup_scale", 1.0))
	if is_mythic and dup_sc_v < 0.99:
		stat_rows.append(["", I18n.tf("mythic_dup_penalty_fmt", [int(st.get("same_cnt", 3)), int(round(dup_sc_v * 100.0))]), Color(0.84, 0.32, 0.08)])
	for sr_row in stat_rows:
		var kl: Label = Label.new()
		kl.text = str(sr_row[0])
		kl.add_theme_font_size_override("font_size", 13)
		kl.add_theme_color_override("font_color", INK_MID)
		s_grid.add_child(kl)

		var vl: Label = Label.new()
		vl.text = str(sr_row[1])
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.clip_text = true
		vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		vl.tooltip_text = str(sr_row[1])
		vl.mouse_filter = Control.MOUSE_FILTER_PASS
		vl.add_theme_font_size_override("font_size", 12 if narrow_insp else 13)
		vl.add_theme_color_override("font_color", sr_row[2])
		s_grid.add_child(vl)

	var matching_bonds: Array[Dictionary] = []
	var near_bonds: Array[Dictionary] = []
	var my_tags: Array = [tid] if not is_mythic else [str(p.get("p1", "")), str(p.get("p2", ""))]
	var board_tags: Dictionary = {}
	for bp in arena.pads:
		var btid: String = str(bp.get("tower_id", ""))
		if btid != "":
			board_tags[btid] = true
			if str(bp.get("mythic_id", "")) != "":
				board_tags[str(bp.get("p1", ""))] = true
				board_tags[str(bp.get("p2", ""))] = true
	for b_meta in GameData.BONDS:
		var bid: String = str(b_meta["id"])
		var reqs: Array = b_meta.get("req", [])
		var touches: bool = false
		for tg in my_tags:
			if tg != "" and reqs.has(tg):
				touches = true
				break
		if not touches:
			continue
		if arena.active_bonds.has(bid):
			matching_bonds.append({"name": I18n.pick(b_meta, "name"), "desc": I18n.pick(b_meta, "desc")})
		elif not compact_insp and (is_mythic or str(p["branch"]) != "") and near_bonds.size() < 2:
			var miss_cnt: int = 0
			for rq in reqs:
				if not board_tags.has(str(rq)):
					miss_cnt += 1
			if miss_cnt == 1:
				near_bonds.append({"name": I18n.pick(b_meta, "name"), "desc": I18n.pick(b_meta, "desc")})
	if not matching_bonds.is_empty() or not near_bonds.is_empty():
		var b_chips_hb: HFlowContainer = HFlowContainer.new()
		b_chips_hb.add_theme_constant_override("h_separation", 4)
		b_chips_hb.add_theme_constant_override("v_separation", 4)
		lvb.add_child(b_chips_hb)
		var b_hdr_l: Label = Label.new()
		b_hdr_l.text = I18n.t("inspector_bonds_hdr")
		b_hdr_l.add_theme_font_size_override("font_size", 11)
		b_hdr_l.add_theme_color_override("font_color", INK_MID)
		b_chips_hb.add_child(b_hdr_l)
		for bm_d in matching_bonds:
			var b_pc: PanelContainer = PanelContainer.new()
			b_pc.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.50, 0.26), Color(0.54, 0.86, 0.56), 6, 1, 6, 1))
			b_pc.tooltip_text = str(bm_d["desc"])
			b_chips_hb.add_child(b_pc)
			var b_lb: Label = Label.new()
			b_lb.text = "✦ " + str(bm_d["name"])
			_style_outlined_label(b_lb, 10, Color.WHITE, 2)
			b_pc.add_child(b_lb)
		for nb_d in near_bonds:
			var nb_pc: PanelContainer = PanelContainer.new()
			nb_pc.add_theme_stylebox_override("panel", _make_style(Color(0.58, 0.42, 0.16, 0.82), Color(0.94, 0.78, 0.36), 6, 1, 6, 1))
			nb_pc.tooltip_text = str(nb_d["desc"])
			b_chips_hb.add_child(nb_pc)
			var nb_lb: Label = Label.new()
			nb_lb.text = I18n.tf("inspector_bond_near_fmt", [str(nb_d["name"])])
			_style_outlined_label(nb_lb, 10, Color(1.0, 0.94, 0.76), 2)
			nb_pc.add_child(nb_lb)

	var pd_gems: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
	var g_slots: Array = pd_gems.get(tid, [0, 0])
	var slot2_open: bool = GemSystem.is_second_slot_unlocked()
	var gem_box: PanelContainer = PanelContainer.new()
	gem_box.add_theme_stylebox_override("panel", _make_style(Color(0.84, 0.74, 0.54, 0.56), Color(0.56, 0.38, 0.18), 8, 1, 8, 6))
	lvb.add_child(gem_box)

	var gem_vb: VBoxContainer = VBoxContainer.new()
	gem_vb.add_theme_constant_override("separation", 4)
	gem_box.add_child(gem_vb)

	var r_text_cols: Array[Color] = [INK_MID, INK_BLUE, INK_PURPLE, Color(0.68, 0.34, 0.04), INK_RED]
	for si in range(2):
		var is_lck_slot: bool = (si == 1 and not slot2_open)
		var gd: Dictionary = GemSystem.get_gem_by_uid(int(g_slots[si])) if (not is_lck_slot and si < g_slots.size()) else {}
		var s_hb: HBoxContainer = HBoxContainer.new()
		s_hb.add_theme_constant_override("separation", 8)
		gem_vb.add_child(s_hb)
		s_hb.add_child(_make_gem_socket_badge(gd, is_lck_slot, 30.0))

		var gl: Label = Label.new()
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.clip_text = true
		gl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		gl.mouse_filter = Control.MOUSE_FILTER_PASS
		gl.add_theme_font_size_override("font_size", 12)
		if is_lck_slot:
			gl.text = I18n.t("locked_slot2")
			gl.add_theme_color_override("font_color", INK_MID)
		elif gd.is_empty():
			gl.text = I18n.t("empty_slot")
			gl.add_theme_color_override("font_color", INK_MID)
		else:
			var gr: int = clampi(int(gd.get("rarity", 0)), 0, 4)
			gl.text = "[%s] %s" % [GemSystem.get_rarity_name(gr), GemSystem.format_gem_desc(gd)]
			gl.tooltip_text = gl.text
			gl.add_theme_color_override("font_color", r_text_cols[gr])
		s_hb.add_child(gl)

	# Right Column: Upgrades, Specialization Branches, Mythic Fusion & Controls
	var rvb: VBoxContainer = VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 10)
	body_hb.add_child(rvb)

	if not is_mythic and lv == 4 and str(p["branch"]) == "":
		var b_hdr: Label = Label.new()
		b_hdr.text = "✦ " + I18n.t("branch_pick_title")
		_style_outlined_label(b_hdr, 16, GOLD_TEXT, 3)
		rvb.add_child(b_hdr)

		var bhb: HBoxContainer = HBoxContainer.new()
		bhb.add_theme_constant_override("separation", 12)
		bhb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		rvb.add_child(bhb)

		for br in GameData.TOWERS[tid]["branches"]:
			var bd: Dictionary = br
			var bc: PanelContainer = PanelContainer.new()
			bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bc.add_theme_stylebox_override("panel", _make_parchment_style(true, 10, 8))
			bhb.add_child(bc)

			var bvb: VBoxContainer = VBoxContainer.new()
			bvb.add_theme_constant_override("separation", 4)
			bc.add_child(bvb)
			bvb.add_child(_armory_icon(tid, bd.id, 54.0 if compact_insp else 60.0))

			var bnl: Label = Label.new()
			bnl.text = I18n.pick(bd, "name")
			bnl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bnl.clip_text = true
			bnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			bnl.add_theme_font_size_override("font_size", 14 if compact_insp else 16)
			bnl.add_theme_color_override("font_color", INK_DARK)
			bvb.add_child(bnl)

			var br_id_p: String = str(bd["id"])
			var trait_cols: Dictionary = {
				"sniper": [Color(0.18, 0.44, 0.72), Color(0.66, 0.24, 0.16)],
				"multishot": [Color(0.18, 0.54, 0.28), Color(0.56, 0.36, 0.10)],
				"ice_lance": [Color(0.14, 0.48, 0.76), Color(0.46, 0.22, 0.68)],
				"blizzard_spire": [Color(0.14, 0.48, 0.76), Color(0.18, 0.54, 0.44)],
				"venom_lord": [Color(0.32, 0.56, 0.14), Color(0.66, 0.18, 0.24)],
				"plague_cloud": [Color(0.32, 0.56, 0.14), Color(0.46, 0.22, 0.68)],
				"siege_breaker": [Color(0.68, 0.28, 0.12), Color(0.58, 0.40, 0.10)],
				"cluster_bomb": [Color(0.68, 0.28, 0.12), Color(0.18, 0.46, 0.72)],
				"chain_storm": [Color(0.24, 0.42, 0.78), Color(0.58, 0.40, 0.10)],
				"thunder_orb": [Color(0.24, 0.42, 0.78), Color(0.66, 0.22, 0.18)],
				"war_drum": [Color(0.72, 0.24, 0.16), Color(0.62, 0.40, 0.10)],
				"gold_totem": [Color(0.62, 0.42, 0.08), Color(0.18, 0.54, 0.28)]
			}
			if trait_cols.has(br_id_p):
				var pill_hb: HFlowContainer = HFlowContainer.new()
				pill_hb.alignment = FlowContainer.ALIGNMENT_CENTER
				pill_hb.add_theme_constant_override("h_separation", 4)
				pill_hb.add_theme_constant_override("v_separation", 3)
				bvb.add_child(pill_hb)
				var t_arr: Array = trait_cols[br_id_p]
				for ti_p in range(t_arr.size()):
					var t_pc: PanelContainer = PanelContainer.new()
					var t_col: Color = t_arr[ti_p]
					t_pc.add_theme_stylebox_override("panel", _make_style(t_col, t_col.lightened(0.32), 6, 1, 6, 2))
					pill_hb.add_child(t_pc)
					var t_lb: Label = Label.new()
					t_lb.text = I18n.t("branch_trait_%s_%d" % [br_id_p, ti_p + 1])
					_style_outlined_label(t_lb, 10, Color.WHITE, 2)
					t_pc.add_child(t_lb)
			var bdl: Label = Label.new()
			bdl.text = I18n.pick(bd, "desc")
			bdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bdl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bdl.add_theme_font_size_override("font_size", 12)
			bdl.add_theme_color_override("font_color", INK_MID)
			var inset := MarginContainer.new()
			inset.add_theme_constant_override("margin_left", 8)
			inset.add_theme_constant_override("margin_right", 8)
			inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
			inset.add_child(bdl)
			bvb.add_child(inset)

			var bid: String = str(bd["id"])
			var pick_b: Button = _make_btn(I18n.t("confirm"), Vector2(0.0 if compact_insp else 120.0, 48.0), Color(0.2, 0.56, 0.28), 14)
			pick_b.pressed.connect(func () -> void:
				arena.choose_branch(pad_idx, bid)
				_open_pad_dialog(pad_idx, false)
			)
			bvb.add_child(pick_b)
	else:
		if not is_mythic and lv < 5:
			var ucost: int = arena.get_upgrade_cost(pad_idx)
			var up_lbl: String = I18n.tf("upgrade_to_fmt", [lv + 1, ucost]) + (" (+%d DPS)" % dps_delta if dps_delta > 0 else "")
			var up_b: Button = _make_btn(up_lbl, Vector2(0.0 if compact_insp else 240.0, 52.0 if compact_insp else 58.0), Color(0.22, 0.58, 0.28), 14 if compact_insp else 15)
			up_b.clip_text = true
			up_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			up_b.disabled = arena.gold < ucost
			up_b.tooltip_text = I18n.tf("shortfall_gold_fmt", [ucost - arena.gold]) if up_b.disabled else up_lbl
			up_b.pressed.connect(func () -> void:
				if arena.upgrade_tower(pad_idx, false, false):
					_open_pad_dialog(pad_idx, false)
			)
			rvb.add_child(up_b)

			if arena.hammers > 0:
				var hm_b: Button = _make_btn("%s (%d)" % [I18n.t("hammer_up"), arena.hammers], Vector2(0.0 if compact_insp else 240.0, 48.0 if compact_insp else 50.0), Color(0.62, 0.42, 0.12), 14 if compact_insp else 15, _get_tex("res://assets/sprites/loot/loot_hammer.png"))
				hm_b.clip_text = true
				hm_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				hm_b.tooltip_text = hm_b.text
				hm_b.pressed.connect(func () -> void:
					if arena.upgrade_tower(pad_idx, true, false):
						_open_pad_dialog(pad_idx, false)
				)
				rvb.add_child(hm_b)

		var f_cands: Array[Dictionary] = arena.get_fusion_candidates(pad_idx)
		if not f_cands.is_empty():
			for fc in f_cands:
				var fmid: String = str(fc["mythic_id"])
				var fm: Dictionary = GameData.MYTHIC_TOWERS[fmid]
				var fcost: int = int(fc["cost"])
				var pidx: int = int(fc["partner_idx"])
				var f_card: PanelContainer = PanelContainer.new()
				f_card.add_theme_stylebox_override("panel", _make_parchment_style(true, 12, 8))
				rvb.add_child(f_card)

				var fhb: HBoxContainer = HBoxContainer.new()
				fhb.add_theme_constant_override("separation", 10)
				f_card.add_child(fhb)

				var m_ico: Texture2D = _get_tex(str(fm["sprite"]))
				if m_ico != null:
					fhb.add_child(_make_icon_rect(m_ico, Vector2(52.0, 62.0)))

				var f_info_vb: VBoxContainer = VBoxContainer.new()
				f_info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				fhb.add_child(f_info_vb)

				var fnl: Label = Label.new()
				fnl.text = "❂ %s (%dG)" % [I18n.pick(fm, "name"), fcost]
				fnl.clip_text = true
				fnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				fnl.add_theme_font_size_override("font_size", 15)
				fnl.add_theme_color_override("font_color", INK_RED)
				f_info_vb.add_child(fnl)

				var p_tid_f: String = str(fc.get("partner_tid", arena.pads[pidx]["tower_id"]))
				var p_nm_f: String = I18n.pick(GameData.TOWERS[p_tid_f], "name") if GameData.TOWERS.has(p_tid_f) else p_tid_f
				var f_sub: Label = Label.new()
				f_sub.text = I18n.tf("fusion_consumes_fmt", [p_nm_f])
				f_sub.add_theme_font_size_override("font_size", 11)
				f_sub.add_theme_color_override("font_color", Color(0.68, 0.36, 0.04))
				f_info_vb.add_child(f_sub)

				var fdl: Label = Label.new()
				fdl.text = I18n.pick(fm, "desc")
				fdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				fdl.add_theme_font_size_override("font_size", 12)
				fdl.add_theme_color_override("font_color", INK_DARK)
				f_info_vb.add_child(fdl)

				var fb: Button = _make_btn(I18n.t("fuse_mythic"), Vector2(124.0, 50.0), Color(0.68, 0.24, 0.18), 14)
				fb.clip_text = true
				fb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				fb.disabled = arena.gold < fcost
				if fb.disabled:
					fb.tooltip_text = I18n.tf("fusion_shortfall_tip_fmt", [maxi(1, fcost - arena.gold)])
				else:
					fb.tooltip_text = I18n.tf("fusion_ready_tip_fmt", [fcost, I18n.pick(fm, "name")])
				var pidx_cap: int = pidx
				fb.mouse_entered.connect(func () -> void:
					arena.fusion_highlight_pad = pidx_cap
					arena.queue_redraw()
				)
				fb.mouse_exited.connect(func () -> void:
					if arena.fusion_highlight_pad == pidx_cap:
						arena.fusion_highlight_pad = -1
						arena.queue_redraw()
				)
				fb.pressed.connect(func () -> void:
					arena.fusion_highlight_pad = -1
					if arena.fuse_mythic(pad_idx, pidx_cap, fmid):
						_open_pad_dialog(pad_idx, false)
				)
				fhb.add_child(fb)
		elif not is_mythic:
			var rec_panel: PanelContainer = PanelContainer.new()
			rec_panel.add_theme_stylebox_override("panel", _make_parchment_style(false, 12, 8))
			rvb.add_child(rec_panel)
			var rec_vb: VBoxContainer = VBoxContainer.new()
			rec_vb.add_theme_constant_override("separation", 4)
			rec_panel.add_child(rec_vb)
			var rec_l: Label = Label.new()
			rec_l.text = (I18n.t("max_lv_ready") + "\n" if lv >= 5 else "") + I18n.tf("recipe_hint_fmt", [str(st.get("partners", ""))])
			rec_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rec_l.add_theme_font_size_override("font_size", 13)
			rec_l.add_theme_color_override("font_color", INK_DARK)
			rec_vb.add_child(rec_l)
			if lv >= 5:
				var near_hints: Array[Dictionary] = arena.get_fusion_near_miss_hints(pad_idx)
				for hi in range(mini(2, near_hints.size())):
					var nh: Dictionary = near_hints[hi]
					var ptid: String = str(nh["partner_tid"])
					var pnm: String = I18n.pick(GameData.TOWERS[ptid], "name") if GameData.TOWERS.has(ptid) else ptid
					var hl: Label = Label.new()
					if str(nh["kind"]) == "level_up":
						var mid_h: String = str(nh.get("mythic_id", ""))
						var mnm: String = I18n.pick(GameData.MYTHIC_TOWERS[mid_h], "name") if GameData.MYTHIC_TOWERS.has(mid_h) else mid_h
						hl.text = I18n.tf("fusion_need_lv5_fmt", [pnm, int(nh["partner_lv"]), mnm])
						hl.add_theme_color_override("font_color", Color(0.62, 0.34, 0.06))
					else:
						hl.text = I18n.tf("fusion_too_far_fmt", [pnm])
						hl.add_theme_color_override("font_color", INK_RED)
					hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					hl.add_theme_font_size_override("font_size", 12)
					rec_vb.add_child(hl)

		var cur_star_i: int = int(arena.pads[pad_idx].get("star_lv", 0))
		if arena.can_star_break(pad_idx):
			var sp_lbl: Label = Label.new()
			var sp_pct: String = "24" if str(arena.pads[pad_idx].get("mythic_id", "")) != "" else "23.5"
			sp_lbl.text = I18n.tf("star_progress_fmt", [cur_star_i, sp_pct])
			sp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sp_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
			var sf_cnt_i: int = int(arena.relics_owned.get("abyss_starforge", 0))
			if sf_cnt_i > 0:
				var sf_disc_pct: int = int(round((1.0 - maxf(0.64, pow(0.92, float(sf_cnt_i)))) * 100.0))
				sp_lbl.tooltip_text = I18n.tf("starforge_disc_tip_fmt", [sf_cnt_i, sf_disc_pct])
			else:
				sp_lbl.tooltip_text = I18n.t("star_progress_tip")
			_style_outlined_label(sp_lbl, 11 if compact_insp else 12, GOLD_TEXT, 2)
			rvb.add_child(sp_lbl)

			var sb_row: HBoxContainer = HBoxContainer.new()
			sb_row.add_theme_constant_override("separation", 6)
			rvb.add_child(sb_row)

			var scost: int = arena.star_break_cost(pad_idx)
			var hcost: int = arena.star_break_hammer_cost(pad_idx)
			var use_h: bool = arena.hammers >= hcost
			var batch_plan: Dictionary = arena.preview_star_break_batch(pad_idx, 5, use_h)
			var b_steps: int = int(batch_plan.get("steps", 0))
			var sb_lbl_head: String = I18n.t("star_break_short") if (compact_insp or b_steps >= 2) else I18n.t("star_break")
			var sb_full: String = ("%s +1 (⚒%d)" % [I18n.t("star_break"), hcost] if use_h else "%s +1 (%dG)" % [I18n.t("star_break"), scost]) + (" +%d" % dps_delta if dps_delta > 0 else "")
			var sb_txt: String = ("%s +1 (⚒%d)" % [sb_lbl_head, hcost] if use_h else "%s +1 (%dG)" % [sb_lbl_head, scost]) + (" +%d" % dps_delta if dps_delta > 0 else "")
			var sb_btn: Button = _make_btn(sb_txt, Vector2(116.0 if compact_insp else 128.0, 50.0), Color(0.22, 0.56, 0.30) if use_h else Color(0.62, 0.42, 0.12), 12 if compact_insp else 13)
			sb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sb_btn.clip_text = true
			sb_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sb_btn.disabled = (not use_h) and arena.gold < scost
			sb_btn.tooltip_text = I18n.tf("shortfall_gold_fmt", [scost - arena.gold]) if sb_btn.disabled else sb_full
			sb_btn.pressed.connect(func () -> void:
				if arena.star_break_tower(pad_idx, use_h):
					_open_pad_dialog(pad_idx, false)
			)
			sb_row.add_child(sb_btn)

			if b_steps >= 2:
				var b_txt: String = I18n.tf("star_batch_hammer_fmt", [b_steps, int(batch_plan["hammer_cost"])]) if use_h else I18n.tf("star_batch_gold_fmt", [b_steps, int(batch_plan["gold_cost"])])
				var sb_batch: Button = _make_btn(b_txt, Vector2(104.0 if compact_insp else 110.0, 50.0), Color(0.16, 0.46, 0.24) if use_h else Color(0.52, 0.32, 0.08), 12 if compact_insp else 13)
				sb_batch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				sb_batch.clip_text = true
				sb_batch.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				sb_batch.tooltip_text = b_txt
				sb_batch.pressed.connect(func () -> void:
					if arena.star_break_batch(pad_idx, 5, use_h) > 0:
						_open_pad_dialog(pad_idx, false)
				)
				sb_row.add_child(sb_batch)
		elif cur_star_i >= 25:
			var sm_lbl: Label = Label.new()
			sm_lbl.text = I18n.t("star_maxed_badge")
			sm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_outlined_label(sm_lbl, 12, Color(0.66, 1.0, 0.72), 2)
			rvb.add_child(sm_lbl)
		elif is_mythic and not arena.endless_mode:
			var me_lbl: Label = Label.new()
			me_lbl.text = I18n.t("mythic_endless_star_hint")
			me_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			me_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_outlined_label(me_lbl, 11, CREAM_TEXT, 2)
			rvb.add_child(me_lbl)

		var spacer_r: Control = Control.new()
		spacer_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(spacer_r)

	_pad_focus_lbl = Label.new()
	_style_outlined_label(_pad_focus_lbl, 15, GOLD_TEXT, 3)
	_pad_focus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rvb.add_child(_pad_focus_lbl)
	_refresh_pad_focus()

	# All orders are visible at once. Show the selected order with both a
	# check and a contrasting wax colour; don't hide air priority in a cycle.
	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 6)
	vb.add_child(bot_row)
	for mode in Arena.PRIO_ORDER:
		if mode == "air" and not arena.can_target_air(p):
			continue
		var selected: bool = p.prio == mode
		var title := ("✓ " if selected else "") + I18n.t("prio_" + mode)
		var accent := Color(0.2, 0.56, 0.28) if selected else Color(0.22, 0.46, 0.72)
		var prio_b := _make_btn(title, Vector2(0.0 if compact_insp else 76.0, 48.0 if compact_insp else 50.0), accent, 12 if compact_insp else 13)
		prio_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prio_b.clip_text = true
		prio_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		prio_b.tooltip_text = title
		prio_b.pressed.connect(func () -> void:
			arena.set_tower_prio(pad_idx, mode)
			_open_pad_dialog(pad_idx, false)
		)
		bot_row.add_child(prio_b)

	var refund: int = int(round(float(p["spent"]) * arena.get_sell_refund_ratio()))
	var is_confirm: bool = (arena.pending_sell_pad == pad_idx)
	var sell_txt: String = "%s (+%dG)" % [I18n.t("confirm_sell" if is_confirm else "sell"), refund]
	var sell_b: Button = _make_btn(sell_txt, Vector2(0.0 if compact_insp else 110.0, 48.0 if compact_insp else 50.0), Color(0.74, 0.2, 0.18) if is_confirm else Color(0.46, 0.28, 0.16), 12 if compact_insp else 13)
	sell_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_b.clip_text = true
	sell_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sell_b.tooltip_text = sell_txt + "\n" + I18n.tf("sell_refund_tip_fmt", [int(round(arena.get_sell_refund_ratio() * 100.0)), int(p.get("spent", 0))])
	sell_b.pressed.connect(func () -> void:
		if arena.sell_tower(pad_idx):
			_close_pad_dialog()
		else:
			_open_pad_dialog(pad_idx, false)
	)
	bot_row.add_child(sell_b)

func _clear_modals() -> void:
	_modal_dismissible = false
	_relic_modal_ids.clear()
	_pad_dialog_gold_lbl = null
	if arena != null:
		arena.fusion_highlight_pad = -1
	_pad_focus_lbl = null
	for c in modal_layer.get_children():
		c.queue_free()
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _create_modal_card(title_txt: String, card_sz: Vector2 = Vector2(980.0, 560.0), dismiss_on_outside: bool = false, animate: bool = true) -> VBoxContainer:
	if arena != null:
		arena.reset_touch_gestures()
	_clear_modals()
	_modal_dismissible = dismiss_on_outside
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.13, 0.07, 0.52)
	if dismiss_on_outside:
		dim.gui_input.connect(func (ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
					AudioManager.play_sfx("click", -6.0)
					if _active_pad_dialog_idx >= 0:
						_close_pad_dialog()
					else:
						if battle_layer.visible and arena != null and not arena._relic_modal_open:
							arena.battle_paused_by_modal = false
						_clear_modals()
						if lobby_layer.visible:
							_rebuild_lobby_ui()
		)
	modal_layer.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	modal_layer.add_child(center)

	var vp_sz: Vector2 = get_viewport_rect().size
	var sm: Dictionary = _get_safe_margins()
	var max_w: float = maxf(480.0, vp_sz.x - float(int(sm["left"]) + int(sm["right"]) + 20))
	var max_h: float = maxf(320.0, vp_sz.y - float(int(sm["top"]) + int(sm["bottom"]) + 20))

	var compact_card: bool = vp_sz.y < 480.0
	# Heavy Iron-Riveted Oak Wood Modal Board
	var card: PanelContainer = PanelContainer.new()
	var fin_sz: Vector2 = Vector2(minf(card_sz.x, max_w), minf(card_sz.y, max_h))
	card.custom_minimum_size = fin_sz
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _make_wood_panel_style(14 if compact_card else 22, 10 if compact_card else 18))
	center.add_child(card)
	if animate:
		dim.color.a = 0.0
		var dim_tw: Tween = dim.create_tween()
		dim_tw.tween_property(dim, "color:a", 0.52, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		card.pivot_offset = fin_sz * 0.5
		card.scale = Vector2(0.95, 0.95)
		var card_tw: Tween = card.create_tween()
		card_tw.tween_property(card, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6 if compact_card else 10)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8 if compact_card else 12)
	vb.add_child(hdr)

	var rib: PanelContainer = PanelContainer.new()
	rib.custom_minimum_size = Vector2(0.0, 48.0 if compact_card else 52.0)
	rib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rib.add_theme_stylebox_override("panel", _make_ribbon_style(18 if compact_card else 26, 6 if compact_card else 7))
	hdr.add_child(rib)

	var tl: Label = Label.new()
	tl.text = title_txt
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.add_theme_font_size_override("font_size", 16 if compact_card else 18)
	tl.add_theme_color_override("font_color", INK_DARK)
	rib.add_child(tl)

	return vb

func _add_close_header_btn(vb: VBoxContainer) -> void:
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	var cb: Button = _make_btn("✕ " + I18n.t("close"), Vector2(102.0, 48.0), Color(0.68, 0.22, 0.18), 14)
	cb.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		if battle_layer.visible and arena != null and not arena._relic_modal_open:
			arena.battle_paused_by_modal = false
		_clear_modals()
		if lobby_layer.visible:
			_rebuild_lobby_ui()
	)
	hdr.add_child(cb)

func _open_branch_modal(pad_idx: int, _tower_id: String) -> void:
	_open_pad_dialog(pad_idx)

func _count_battle_relics() -> int:
	if arena == null:
		return 0
	var cnt: int = 0
	if typeof(arena.relics_owned) == TYPE_DICTIONARY:
		for rk in arena.relics_owned.keys():
			if str(rk) == "xp_overdrive":
				continue
			cnt += maxi(1, int(arena.relics_owned[rk]))
	return cnt

# =============================================================================
# 7. 圣物三选一奇遇 (_open_relic_modal, 1020x470) — 3 Ornate Kingdom Rush Tarot Tomes
# =============================================================================
func _open_relic_modal(options: Array) -> void:
	_active_pad_dialog_idx = -1
	var vb: VBoxContainer = _create_modal_card(I18n.t("relic_pick_title"), Vector2(1020.0, 470.0), false)
	_relic_modal_ids.clear()
	var compact_rel: bool = get_viewport().get_visible_rect().size.y < 480.0
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10 if compact_rel else 16)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if compact_rel:
		var rel_sc: ScrollContainer = ScrollContainer.new()
		rel_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rel_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rel_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(rel_sc)
		rel_sc.add_child(hb)
	else:
		vb.add_child(hb)

	for opt_i in range(options.size()):
		var rd: Dictionary = options[opt_i]
		var is_ab: bool = bool(rd.get("abyss", false))

		var tome: PanelContainer = PanelContainer.new()
		tome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tome.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var rpad_x: int = 10 if compact_rel else 16
		var rpad_y: int = 6 if compact_rel else 14
		if is_ab:
			tome.add_theme_stylebox_override("panel", _make_abyss_parchment_style(rpad_x, rpad_y))
		else:
			tome.add_theme_stylebox_override("panel", _make_parchment_style(true, rpad_x, rpad_y))
		hb.add_child(tome)
		tome.modulate.a = 0.0
		var tome_tw: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tome_tw.tween_interval(float(opt_i) * 0.035)
		tome_tw.tween_property(tome, "modulate:a", 1.0, 0.16)
		tome.mouse_entered.connect(func () -> void:
			tome.modulate = Color(1.06, 1.04, 0.98, 1.0)
		)
		tome.mouse_exited.connect(func () -> void:
			tome.modulate = Color.WHITE
		)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 3 if compact_rel else 8)
		tome.add_child(cvb)

		var sub_pill: PanelContainer = PanelContainer.new()
		var sub_py: int = 2 if compact_rel else 4
		if is_ab:
			sub_pill.add_theme_stylebox_override("panel", _make_style(Color(0.28, 0.07, 0.14, 0.88), Color(0.92, 0.34, 0.34), 8, 1, 10, sub_py))
		else:
			sub_pill.add_theme_stylebox_override("panel", _make_style(Color(0.86, 0.74, 0.48, 0.65), Color(0.66, 0.46, 0.16), 8, 1, 10, sub_py))
		cvb.add_child(sub_pill)

		var sub_l: Label = Label.new()
		sub_l.text = I18n.t("relic_abyss_sub" if is_ab else "relic_blessing_sub")
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_l.clip_text = true
		sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_l.mouse_filter = Control.MOUSE_FILTER_PASS
		sub_l.tooltip_text = sub_l.text
		var sub_fs: int = 11 if compact_rel else 13
		if is_ab:
			_style_outlined_label(sub_l, sub_fs, Color(1.0, 0.66, 0.56), 3)
		else:
			sub_l.add_theme_font_size_override("font_size", sub_fs)
			sub_l.add_theme_color_override("font_color", INK_PURPLE)
		sub_pill.add_child(sub_l)

		var med_center: CenterContainer = CenterContainer.new()
		cvb.add_child(med_center)

		var disc_sz: float = 42.0 if compact_rel else 96.0
		var disc_rad: int = 21 if compact_rel else 48
		var aura_disc: PanelContainer = PanelContainer.new()
		aura_disc.custom_minimum_size = Vector2(disc_sz, disc_sz)
		if is_ab:
			aura_disc.add_theme_stylebox_override("panel", _make_style(Color(0.32, 0.08, 0.16, 0.72), Color(0.96, 0.32, 0.36, 0.9), disc_rad, 2, 4, 4))
		else:
			aura_disc.add_theme_stylebox_override("panel", _make_style(Color(0.96, 0.84, 0.46, 0.42), Color(0.82, 0.58, 0.18, 0.85), disc_rad, 2, 4, 4))
		med_center.add_child(aura_disc)

		var r_tex_path: String = "res://assets/ui/kr2_relic_abyss.png" if is_ab else "res://assets/ui/kr2_relic_blessing.png"
		var r_tex: Texture2D = _get_tex(r_tex_path)
		if r_tex == null:
			r_tex = _get_tex("res://assets/ui/crest_gold.png")
		if r_tex != null:
			var ic_wrap: CenterContainer = CenterContainer.new()
			var ic_sz: float = 34.0 if compact_rel else 84.0
			ic_wrap.add_child(_make_icon_rect(r_tex, Vector2(ic_sz, ic_sz)))
			aura_disc.add_child(ic_wrap)

		var nl: Label = Label.new()
		nl.text = I18n.pick(rd, "name")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var nl_fs: int = 15 if compact_rel else 18
		if is_ab:
			_style_outlined_label(nl, nl_fs, GOLD_TEXT, 3)
		else:
			nl.add_theme_font_size_override("font_size", nl_fs)
			nl.add_theme_color_override("font_color", INK_DARK)
		cvb.add_child(nl)
		var rid_tag: String = str(rd.get("id", ""))
		var syn_txt: String = ""
		var syn_warn: bool = false
		if is_ab:
			var cur_st: int = int(arena.relics_owned.get(rid_tag, 0))
			if rid_tag == "abyss_starforge":
				syn_txt = I18n.tf("relic_starforge_syn_fmt", [cur_st, cur_st + 1, arena.hammers])
			else:
				syn_txt = I18n.tf("relic_stack_next_fmt", [cur_st, cur_st + 1])
		elif rid_tag == "goblin_ledger":
			var gl_add: int = 25 + (maxi(0, arena.wave - 30) * 2 if arena.endless_mode else 0)
			syn_txt = I18n.tf("relic_ledger_syn_fmt", [arena.gold, gl_add])
		elif rid_tag == "arcane_tome":
			syn_txt = I18n.tf("relic_tome_syn_fmt", [int(arena.hero.get("lv", 1))])
		else:
			var match_t: int = 0
			var lv5_cnt: int = 0
			for p_r in arena.pads:
				var pt_r: String = str(p_r.get("tower_id", ""))
				var pm_r: String = str(p_r.get("mythic_id", ""))
				if pt_r == "":
					continue
				if pm_r == "" and int(p_r.get("level", 1)) >= 5:
					lv5_cnt += 1
				if rid_tag == "mythic_crown" and pm_r != "":
					match_t += 1
				elif rid_tag == "frost_heart" and (pt_r == "frost" or pm_r == "frost_dragon" or pm_r == "cryo_fortress"):
					match_t += 1
				elif rid_tag in ["sharp_blades", "haste_drums", "eagle_lens", "giant_slayer"]:
					match_t += 1
			if match_t > 0:
				syn_txt = I18n.tf("relic_match_towers_fmt", [match_t])
			elif rid_tag == "mythic_crown":
				syn_txt = I18n.tf("relic_mythic_none_fmt", [lv5_cnt])
				syn_warn = true
		if syn_txt != "":
			var syn_l: Label = Label.new()
			syn_l.text = syn_txt
			syn_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			syn_l.clip_text = true
			syn_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			syn_l.mouse_filter = Control.MOUSE_FILTER_PASS
			syn_l.tooltip_text = syn_txt
			syn_l.add_theme_font_size_override("font_size", 11)
			syn_l.add_theme_color_override("font_color", Color(0.76, 0.34, 0.08) if syn_warn else (Color(1.0, 0.84, 0.42) if is_ab else INK_GREEN))
			cvb.add_child(syn_l)

		var eff_box: PanelContainer = PanelContainer.new()
		eff_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var eff_py: int = 4 if compact_rel else 8
		if is_ab:
			eff_box.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.05, 0.13, 0.78), Color(0.76, 0.24, 0.28, 0.85), 8, 1, 10 if compact_rel else 12, eff_py))
		else:
			eff_box.add_theme_stylebox_override("panel", _make_style(Color(0.86, 0.77, 0.58, 0.56), Color(0.60, 0.42, 0.18, 0.78), 8, 1, 10 if compact_rel else 12, eff_py))
		cvb.add_child(eff_box)

		var dl: Label = Label.new()
		dl.text = I18n.pick(rd, "desc")
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var dl_fs: int = 12 if compact_rel else 14
		if is_ab:
			_style_outlined_label(dl, dl_fs, CREAM_TEXT, 3)
		else:
			dl.add_theme_font_size_override("font_size", dl_fs)
			dl.add_theme_color_override("font_color", INK_DARK)
		eff_box.add_child(dl)

		var rid: String = str(rd["id"])
		_relic_modal_ids.append(rid)
		var btn_txt: String = I18n.t("relic_pact_btn" if is_ab else "relic_inscribe_btn") + ("" if OS.has_feature("mobile") else " [%d]" % (opt_i + 1))
		var btn_col: Color = Color(0.72, 0.20, 0.18) if is_ab else Color(0.22, 0.58, 0.28)
		var rb: Button = _make_btn(btn_txt, Vector2(0.0 if compact_rel else 160.0, 48.0 if compact_rel else 50.0), btn_col, 12 if compact_rel else 15)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.clip_text = true
		rb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rb.tooltip_text = btn_txt
		rb.pressed.connect(func () -> void:
			AudioManager.play_sfx("bond" if is_ab else "upgrade")
			_clear_modals()
			arena.apply_relic_choice(rid)
		)
		cvb.add_child(rb)

# =============================================================================
# 9. 战术暂停面板 (_open_pause_modal, 640x500) — Commander's Field Tent Board
# =============================================================================
func _apply_field_quality() -> void:
	if arena != null and arena.has_method("set_biome_quality"):
		arena.call("set_biome_quality", _field_quality)

func _cycle_field_quality() -> void:
	_field_quality = (_field_quality + 1) % 3
	_apply_field_quality()
	var visual_prefs := ConfigFile.new()
	visual_prefs.set_value("field", "quality", _field_quality)
	if visual_prefs.save(VISUAL_PREFERENCES) != OK:
		push_warning("Visual preference could not be saved")

func _open_pause_modal(animate: bool = true) -> void:
	_cancel_held_skill()
	_active_pad_dialog_idx = -1
	if animate:
		_pause_scroll_y = 0
	if arena != null:
		arena.battle_paused_by_modal = true
	var vb: VBoxContainer = _create_modal_card(I18n.t("pause_btn"), Vector2(640.0, 500.0), true, animate)
	_add_close_header_btn(vb)

	var p_sc: ScrollContainer = ScrollContainer.new()
	p_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(p_sc)
	if not animate and _pause_scroll_y > 0:
		p_sc.call_deferred("set_v_scroll", _pause_scroll_y)
	var p_body: VBoxContainer = VBoxContainer.new()
	p_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_body.add_theme_constant_override("separation", 8)
	p_sc.add_child(p_body)

	# Top Battlefield Situation Parchment Box
	var sit_card: PanelContainer = PanelContainer.new()
	sit_card.add_theme_stylebox_override("panel", _make_parchment_style(true, 16, 10))
	p_body.add_child(sit_card)

	var sit_vb: VBoxContainer = VBoxContainer.new()
	sit_vb.add_theme_constant_override("separation", 6)
	sit_card.add_child(sit_vb)

	var c_tier: int = clampi(arena.chapter_tier if arena != null else 0, 0, 2)
	var ch_title: String = I18n.pick(GameData.CHAPTERS[c_tier], "name")
	var run_asc: int = arena.ascension_lv if arena != null else GameData.selected_ascension
	if run_asc > 0:
		ch_title += "  ·  ❂ " + I18n.tf("asc_tier_fmt", [run_asc, _asc_reward_pct(run_asc)])

	var ch_lbl: Label = Label.new()
	ch_lbl.text = ch_title
	ch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ch_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ch_lbl.add_theme_font_size_override("font_size", 16)
	ch_lbl.add_theme_color_override("font_color", INK_DARK)
	sit_vb.add_child(ch_lbl)

	var wave_str: String = "W1"
	if arena != null:
		if arena.vault_mode:
			wave_str = I18n.tf("vault_timer_fmt", [int(ceil(arena.vault_timer))])
		elif arena.endless_mode:
			wave_str = I18n.tf("wave_endless_fmt", [maxi(30, arena.wave)])
		else:
			wave_str = I18n.tf("wave_fmt", [arena.wave])

	var zoom_pct: int = int(round((arena.cam_zoom if arena != null else 1.15) * 100.0))
	var relic_cnt: int = _count_battle_relics()
	var mut_cnt: int = arena.run_mutators.size() if arena != null else GameData.active_mutators.size()

	var info_grid: GridContainer = GridContainer.new()
	info_grid.columns = 2
	info_grid.add_theme_constant_override("h_separation", 16)
	info_grid.add_theme_constant_override("v_separation", 6)
	sit_vb.add_child(info_grid)

	var sit_items: Array = [
		["⚔ " + I18n.t("pause_wave_lbl"), wave_str, INK_RED],
		["🔍 " + I18n.t("pause_zoom_lbl"), "%d%%" % zoom_pct, INK_BLUE],
		["✦ " + I18n.t("pause_relics_lbl"), str(relic_cnt), INK_PURPLE],
		["☠ " + I18n.t("pause_mutators_lbl"), "%d / 3" % mut_cnt, INK_GREEN if mut_cnt == 0 else INK_RED]
	]
	for s_it in sit_items:
		var cell_p: PanelContainer = PanelContainer.new()
		cell_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell_p.add_theme_stylebox_override("panel", _make_style(Color(0.85, 0.75, 0.56, 0.55), Color(0.58, 0.40, 0.18, 0.72), 6, 1, 10, 4))
		info_grid.add_child(cell_p)

		var chb: HBoxContainer = HBoxContainer.new()
		cell_p.add_child(chb)

		var kl: Label = Label.new()
		kl.text = str(s_it[0])
		kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kl.add_theme_font_size_override("font_size", 13)
		kl.add_theme_color_override("font_color", INK_MID)
		chb.add_child(kl)

		var vl: Label = Label.new()
		vl.text = str(s_it[1])
		vl.add_theme_font_size_override("font_size", 14)
		vl.add_theme_color_override("font_color", s_it[2])
		chb.add_child(vl)

	# 3-Button Tactical Camera Zoom Bar
	var z_row: HBoxContainer = HBoxContainer.new()
	z_row.add_theme_constant_override("separation", 10)
	p_body.add_child(z_row)

	var z_out: Button = _make_btn("🔍 －", Vector2(140.0, 48.0), Color(0.46, 0.30, 0.16), 15)
	z_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_out.tooltip_text = I18n.t("pause_zoom_out_tip")
	z_out.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_pause_scroll_y = p_sc.scroll_vertical
		arena.step_zoom(-0.18)
		_open_pause_modal(false)
	)
	z_row.add_child(z_out)

	var z_cur: Button = _make_btn("🔍 %d%%" % zoom_pct, Vector2(160.0, 48.0), Color(0.22, 0.46, 0.72), 15)
	z_cur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_cur.tooltip_text = I18n.t("pause_zoom_cycle_tip")
	z_cur.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_pause_scroll_y = p_sc.scroll_vertical
		arena.cycle_zoom_preset()
		_open_pause_modal(false)
	)
	z_row.add_child(z_cur)

	var z_in: Button = _make_btn("🔍 ＋", Vector2(140.0, 48.0), Color(0.46, 0.30, 0.16), 15)
	z_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_in.tooltip_text = I18n.t("pause_zoom_in_tip")
	z_in.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_pause_scroll_y = p_sc.scroll_vertical
		arena.step_zoom(0.18)
		_open_pause_modal(false)
	)
	z_row.add_child(z_in)

	# 2-Column Audio, Language & Auto-Combat Switch Grid
	var sw_grid: GridContainer = GridContainer.new()
	sw_grid.columns = 2
	sw_grid.add_theme_constant_override("h_separation", 10)
	sw_grid.add_theme_constant_override("v_separation", 8)
	p_body.add_child(sw_grid)

	var bgm_on: bool = AudioManager.bgm_enabled
	var bgm_b: Button = _make_btn("%s: %s" % [I18n.t("bgm_toggle"), I18n.t("state_on" if bgm_on else "state_off")], Vector2(220.0, 48.0), Color(0.22, 0.56, 0.28) if bgm_on else Color(0.36, 0.24, 0.14), 14)
	bgm_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_b.clip_text = true
	bgm_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bgm_b.tooltip_text = I18n.t("pause_bgm_tip")
	bgm_b.pressed.connect(func () -> void:
		_pause_scroll_y = p_sc.scroll_vertical
		AudioManager.set_bgm_enabled(not AudioManager.bgm_enabled)
		GameData.save_data()
		_open_pause_modal(false)
	)
	sw_grid.add_child(bgm_b)

	var sfx_on: bool = AudioManager.sfx_enabled
	var sfx_b: Button = _make_btn("%s: %s" % [I18n.t("sfx_toggle"), I18n.t("state_on" if sfx_on else "state_off")], Vector2(220.0, 48.0), Color(0.22, 0.56, 0.28) if sfx_on else Color(0.36, 0.24, 0.14), 14)
	sfx_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_b.clip_text = true
	sfx_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sfx_b.tooltip_text = I18n.t("pause_sfx_tip")
	sfx_b.pressed.connect(func () -> void:
		_pause_scroll_y = p_sc.scroll_vertical
		AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
		GameData.save_data()
		_open_pause_modal(false)
	)
	sw_grid.add_child(sfx_b)

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(220.0, 48.0), Color(0.62, 0.42, 0.12), 14)
	lang_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_b.clip_text = true
	lang_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lang_b.tooltip_text = I18n.t("pause_lang_tip")
	lang_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_pause_scroll_y = p_sc.scroll_vertical
		I18n.cycle_lang()
		_open_pause_modal(false)
	)
	sw_grid.add_child(lang_b)

	var ac_on: bool = arena.auto_combat if arena != null else false
	var ac_b: Button = _make_btn("%s: %s" % [I18n.t("auto_combat_toggle"), I18n.t("state_on" if ac_on else "state_off")], Vector2(220.0, 48.0), Color(0.22, 0.56, 0.28) if ac_on else Color(0.36, 0.24, 0.14), 14)
	ac_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ac_b.clip_text = true
	ac_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ac_b.tooltip_text = I18n.t("pause_auto_tip")
	ac_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		if arena != null:
			arena.auto_combat = not arena.auto_combat
			_refresh_battle_hud()
		_pause_scroll_y = p_sc.scroll_vertical
		_open_pause_modal(false)
	)
	sw_grid.add_child(ac_b)

	if arena.has_method("set_biome_quality"):
		var quality_key := ["field_fx_off", "field_fx_light", "field_fx_high"][_field_quality] as String
		var quality_b := _make_btn(I18n.tf("field_fx_level", [I18n.t(quality_key)]),
			Vector2(220.0, 48.0), Color(0.25, 0.42, 0.63), 14)
		quality_b.name = "BiomeQuality"
		quality_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quality_b.clip_text = true
		quality_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		quality_b.tooltip_text = I18n.t("field_fx_hint")
		quality_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("click", -4.0)
			_pause_scroll_y = p_sc.scroll_vertical
			_cycle_field_quality()
			_open_pause_modal(false)
		)
		p_body.add_child(quality_b)

	var hk_strip: PanelContainer = PanelContainer.new()
	hk_strip.add_theme_stylebox_override("panel", _make_style(Color(0.94, 0.88, 0.74, 0.92), Color(0.56, 0.38, 0.18, 0.85), 6, 1, 10, 5))
	p_body.add_child(hk_strip)
	var hk_lbl: Label = Label.new()
	hk_lbl.text = I18n.t("pause_hotkeys_hint")
	hk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hk_lbl.add_theme_font_size_override("font_size", 11)
	hk_lbl.add_theme_color_override("font_color", INK_DARK)
	hk_strip.add_child(hk_lbl)

	# Bottom Wide Action Row
	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 12)
	vb.add_child(bot_hb)

	var res_b: Button = _make_btn(I18n.t("resume_game"), Vector2(220.0, 52.0), Color(0.22, 0.58, 0.28), 15)
	res_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_b.clip_text = true
	res_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	res_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		if arena != null and not arena._relic_modal_open:
			arena.battle_paused_by_modal = false
		_clear_modals()
	)
	bot_hb.add_child(res_b)

	var exit_label := I18n.t("save_and_exit")
	var exit_tip := I18n.t("pause_exit_save_tip")
	if arena.vault_mode:
		exit_label = I18n.t("vault_abandon")
		exit_tip = I18n.t("pause_exit_vault_tip")
	elif arena.in_wave:
		exit_label = I18n.tf("retreat_retry", [arena.retry_wave()])
		exit_tip = I18n.tf("pause_exit_retry_tip_fmt", [arena.retry_wave()])
	var exit_b: Button = _make_btn(exit_label, Vector2(220.0, 52.0), Color(0.68, 0.22, 0.18), 15)
	exit_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_b.clip_text = true
	exit_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	exit_b.tooltip_text = exit_tip
	exit_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.save_and_retreat()
		_show_lobby()
	)
	bot_hb.add_child(exit_b)

# =============================================================================
# 8. 战役结算 (_open_settlement_modal, 840x520) — Heraldic Victory / Defeat Screen
# =============================================================================
func _open_settlement_modal(kind: String, summary: Dictionary) -> void:
	_active_pad_dialog_idx = -1
	var is_defeat: bool = (kind == "defeat")
	var title_key: String = "victory_title"
	if is_defeat:
		title_key = "defeat_title"
	elif kind == "endless_over":
		title_key = "endless_settle_title"
	elif kind == "vault_done":
		title_key = "vault_settle_title"
	var vb: VBoxContainer = _create_modal_card(I18n.t(title_key), Vector2(840.0, 520.0), false)
	var vp_settle: Vector2 = get_viewport().get_visible_rect().size
	var compact_settle: bool = vp_settle.y < 480.0 or vp_settle.x < 860.0

	# Top Heraldic Crest Showcase Plaque
	var crest_stage: PanelContainer = PanelContainer.new()
	crest_stage.custom_minimum_size = Vector2(0.0, 92.0 if compact_settle else 140.0)
	if is_defeat:
		crest_stage.add_theme_stylebox_override("panel", _make_abyss_parchment_style(18, 10))
	else:
		crest_stage.add_theme_stylebox_override("panel", _make_wood_dock_style(18, 10))
	vb.add_child(crest_stage)

	var crest_hb: HBoxContainer = HBoxContainer.new()
	crest_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	crest_hb.add_theme_constant_override("separation", 20)
	crest_stage.add_child(crest_hb)

	var wave_tag: String = "90s" if kind == "vault_done" else ("W%d" % int(summary.get("wave", 0)))

	# Left Wing Ornament / Stars / Rank Badge
	var left_wing: VBoxContainer = VBoxContainer.new()
	left_wing.alignment = BoxContainer.ALIGNMENT_CENTER
	left_wing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_wing.add_theme_constant_override("separation", 6)
	crest_hb.add_child(left_wing)

	if kind == "endless_over":
		var grade_str: String = str(summary.get("grade", "A"))
		var grade_lbl: Label = Label.new()
		grade_lbl.text = "[ %s ]" % grade_str
		grade_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_outlined_label(grade_lbl, 30, GOLD_TEXT, 4)
		left_wing.add_child(grade_lbl)

		var rtitle_lbl: Label = Label.new()
		rtitle_lbl.text = I18n.t(str(summary.get("title_key", "rank_a")))
		rtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_outlined_label(rtitle_lbl, 15, CREAM_TEXT, 3)
		left_wing.add_child(rtitle_lbl)
	elif kind == "vault_done":
		var vp_ico: Texture2D = _get_tex("res://assets/ui/kr_coin_pouch.png")
		if vp_ico != null:
			var vp_c: CenterContainer = CenterContainer.new()
			vp_c.add_child(_make_icon_rect(vp_ico, Vector2(54.0, 54.0)))
			left_wing.add_child(vp_c)
		var vs_l: Label = Label.new()
		vs_l.text = "+%dG" % int(summary.get("vault_gold", 0))
		vs_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_outlined_label(vs_l, 22, GOLD_TEXT, 4)
		left_wing.add_child(vs_l)
	elif is_defeat:
		var sk_tex: Texture2D = _get_tex("res://assets/ui/kr2_mutator_skull.png")
		if sk_tex != null:
			var sk_c: CenterContainer = CenterContainer.new()
			sk_c.add_child(_make_icon_rect(sk_tex, Vector2(56.0, 56.0)))
			left_wing.add_child(sk_c)
	else:
		var star_c: CenterContainer = CenterContainer.new()
		star_c.add_child(_make_star_row(3, 3, 38.0, 6))
		left_wing.add_child(star_c)

	# Centerpiece Heraldic Crest (210x124)
	var crest_path: String = "res://assets/ui/kr2_defeat_crest.png" if is_defeat else "res://assets/ui/kr2_victory_crest.png"
	var main_crest_tex: Texture2D = _get_tex(crest_path)
	if main_crest_tex == null:
		main_crest_tex = _get_tex("res://assets/ui/crest_gold.png")
	if main_crest_tex != null:
		var c_wrap: CenterContainer = CenterContainer.new()
		c_wrap.add_child(_make_icon_rect(main_crest_tex, Vector2(104.0, 62.0) if compact_settle else Vector2(204.0, 122.0)))
		crest_hb.add_child(c_wrap)

	# Right Wing Stage / Wave Summary
	var right_wing: VBoxContainer = VBoxContainer.new()
	right_wing.alignment = BoxContainer.ALIGNMENT_CENTER
	right_wing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wing.add_theme_constant_override("separation", 6)
	crest_hb.add_child(right_wing)

	var stg_lbl: Label = Label.new()
	stg_lbl.text = I18n.tf("settle_wave_reached_fmt", [wave_tag])
	stg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_outlined_label(stg_lbl, 13 if compact_settle else 16, GOLD_TEXT if not is_defeat else CREAM_TEXT, 3)
	right_wing.add_child(stg_lbl)

	var commander_id := str(arena.hero.get("id", GameData.selected_hero)) if arena != null else GameData.selected_hero
	var commander: Dictionary = GameData.HEROES.get(commander_id, GameData.HEROES.blademaster)
	var commander_tex := _get_tex(str(commander.get("portrait", "")))
	if commander_tex != null:
		var portrait_holder := CenterContainer.new()
		portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var commander_icon := _make_icon_rect(commander_tex, Vector2(40.0, 40.0) if compact_settle else Vector2(60.0, 60.0))
		commander_icon.name = "SettlementPortrait"
		commander_icon.tooltip_text = I18n.pick(commander, "name")
		portrait_holder.add_child(commander_icon)
		right_wing.add_child(portrait_holder)

	if kind == "vault_done":
		var vd_lbl: Label = Label.new()
		vd_lbl.text = I18n.tf("vault_score_fmt", [int(summary.get("vault_gold", 0))])
		vd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vd_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_outlined_label(vd_lbl, 12, CREAM_TEXT, 3)
		right_wing.add_child(vd_lbl)
	elif not is_defeat:
		var cp_now: Label = Label.new()
		cp_now.text = "⚔ %s %d" % [I18n.t("cp_label"), GameData.get_combat_power()]
		cp_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_outlined_label(cp_now, 14, Color(0.66, 1.0, 0.70), 3)
		right_wing.add_child(cp_now)
	else:
		var ch_idx_d: int = clampi(arena.chapter_tier if arena != null else selected_chapter, 0, GameData.CHAPTERS.size() - 1)
		var rec_cp_d: int = int(GameData.CHAPTERS[ch_idx_d].get("rec_cp", 1200))
		var cur_cp_d: int = GameData.get_combat_power()
		var dcp_lbl: Label = Label.new()
		dcp_lbl.text = I18n.tf("settle_defeat_cp_fmt", [cur_cp_d, rec_cp_d])
		dcp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dcp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dcp_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		dcp_lbl.tooltip_text = I18n.t("settle_defeat_tip")
		_style_outlined_label(dcp_lbl, 12 if compact_settle else 13, Color(1.0, 0.78, 0.44) if cur_cp_d < rec_cp_d else Color(0.66, 1.0, 0.70), 3)
		right_wing.add_child(dcp_lbl)

	var set_sc: ScrollContainer = ScrollContainer.new()
	set_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	set_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(set_sc)
	var set_body: VBoxContainer = VBoxContainer.new()
	set_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_body.add_theme_constant_override("separation", 8)
	set_sc.add_child(set_body)

	# Middle 4 Illustrated Loot Spoil Cards
	var spoils_hb: HBoxContainer = HBoxContainer.new()
	spoils_hb.add_theme_constant_override("separation", 12)
	set_body.add_child(spoils_hb)

	var spoil_defs: Array = [
		["res://assets/sprites/loot/loot_rune.png", I18n.t("loot_souls_name"), "◈ +%d" % int(summary.get("souls", 0)), INK_PURPLE, int(summary.get("souls", 0))],
		["res://assets/ui/kr2_star_full.png", I18n.t("loot_dust_name"), "★ +%d" % int(summary.get("dust", 0)), Color(0.70, 0.38, 0.04), int(summary.get("dust", 0))],
		["res://assets/ui/chest_silver.png", I18n.t("loot_silver_name"), "+%d" % int(summary.get("silver_keys", 0)), INK_BLUE, int(summary.get("silver_keys", 0))],
		["res://assets/ui/chest_gold.png", I18n.t("loot_gold_name"), "+%d" % int(summary.get("gold_keys", 0)), INK_RED, int(summary.get("gold_keys", 0))]
	]
	for sd in spoil_defs:
		var sp_card: PanelContainer = PanelContainer.new()
		sp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp_card.mouse_filter = Control.MOUSE_FILTER_PASS
		sp_card.tooltip_text = "%s: %s" % [str(sd[1]), str(sd[2])]
		sp_card.add_theme_stylebox_override("panel", _make_parchment_style(not is_defeat, 8 if compact_settle else 12, 6 if compact_settle else 10))
		if int(sd[4]) <= 0:
			sp_card.modulate.a = 0.56
		spoils_hb.add_child(sp_card)

		var svb: VBoxContainer = VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 3 if compact_settle else 6)
		sp_card.add_child(svb)

		var s_tex: Texture2D = _get_tex(str(sd[0]))
		if s_tex != null:
			var sc: CenterContainer = CenterContainer.new()
			sc.add_child(_make_icon_rect(s_tex, Vector2(30.0, 30.0) if compact_settle else Vector2(46.0, 46.0)))
			svb.add_child(sc)

		var snl: Label = Label.new()
		snl.text = str(sd[1])
		snl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		snl.add_theme_font_size_override("font_size", 11 if compact_settle else 13)
		snl.add_theme_color_override("font_color", INK_MID)
		svb.add_child(snl)

		var svl: Label = Label.new()
		svl.text = str(sd[2])
		svl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		svl.add_theme_font_size_override("font_size", 16 if compact_settle else 20)
		svl.add_theme_color_override("font_color", sd[3])
		svb.add_child(svl)

	var s_asc: int = int(summary.get("asc_lv", 0))
	var s_mut: int = int(summary.get("mutator_count", 0))
	if s_asc > 0 or s_mut > 0:
		var mod_parts: PackedStringArray = PackedStringArray()
		if s_asc > 0:
			mod_parts.append(I18n.tf("settle_mod_asc_fmt", [s_asc, _asc_reward_pct(s_asc)]))
		if s_mut > 0:
			mod_parts.append(I18n.tf("settle_mod_mut_fmt", [s_mut, int(summary.get("souls_mul_pct", 0)), int(summary.get("dust_mul_pct", 0))]))
		var mod_pill: PanelContainer = PanelContainer.new()
		mod_pill.add_theme_stylebox_override("panel", _make_style(Color(0.26, 0.16, 0.08, 0.88), GOLD_TRIM, 8, 1, 10, 4))
		set_body.add_child(mod_pill)
		var mod_l: Label = Label.new()
		mod_l.text = "  ·  ".join(mod_parts)
		mod_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mod_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_outlined_label(mod_l, 12, GOLD_TEXT, 2)
		mod_pill.add_child(mod_l)

	# Run-Context Summary Pill (Mythics / Bonds / Relics / Anomaly)
	var s_myth: int = int(summary.get("mythic_count", 0))
	var s_bond: int = int(summary.get("bond_count", 0))
	var s_rel: int = int(summary.get("relic_count", 0))
	var s_anom: String = str(summary.get("active_anomaly", ""))
	var s_top_star: int = int(summary.get("top_star_lv", 0))
	var s_top_id: String = str(summary.get("top_star_id", ""))
	var s_top_m: bool = bool(summary.get("top_star_mythic", false))
	if s_myth > 0 or s_bond > 0 or s_rel > 0 or s_anom != "" or s_top_star > 0:
		var ctx_parts: PackedStringArray = PackedStringArray()
		ctx_parts.append(I18n.tf("settle_build_summary_fmt", [s_myth, s_bond, s_rel]))
		if s_top_star > 0 and s_top_id != "":
			var ts_nm: String = I18n.pick(GameData.MYTHIC_TOWERS[s_top_id], "name") if (s_top_m and GameData.MYTHIC_TOWERS.has(s_top_id)) else (I18n.pick(GameData.TOWERS[s_top_id], "name") if GameData.TOWERS.has(s_top_id) else s_top_id)
			ctx_parts.append(I18n.tf("settle_top_star_fmt", [s_top_star, ts_nm]))
		if s_anom in ["blood", "rift", "soul"]:
			var anom_lbl: String = I18n.t("anom_" + s_anom + "_short").replace(" ▸", "").strip_edges()
			ctx_parts.append(I18n.tf("settle_anom_fmt", [anom_lbl]))
		var ctx_pill: PanelContainer = PanelContainer.new()
		ctx_pill.mouse_filter = Control.MOUSE_FILTER_PASS
		ctx_pill.add_theme_stylebox_override("panel", _make_style(Color(0.20, 0.14, 0.09, 0.86), Color(0.66, 0.48, 0.24, 0.85), 8, 1, 10, 4))
		set_body.add_child(ctx_pill)
		var ctx_l: Label = Label.new()
		ctx_l.text = "  ·  ".join(ctx_parts)
		ctx_pill.tooltip_text = ctx_l.text
		ctx_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ctx_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_outlined_label(ctx_l, 11, Color(0.92, 0.88, 0.78), 2)
		ctx_pill.add_child(ctx_l)

	# Damage Contribution Breakdown Bar
	var total_dmg: float = float(summary.get("total_dmg", 0.0))
	var dmg_list: Array = summary.get("damage_breakdown", [])
	if total_dmg > 0.0 and not dmg_list.is_empty():
		var dmg_card: PanelContainer = PanelContainer.new()
		dmg_card.add_theme_stylebox_override("panel", _make_parchment_style(false, 12, 8))
		set_body.add_child(dmg_card)
		var dvb_s: VBoxContainer = VBoxContainer.new()
		dvb_s.add_theme_constant_override("separation", 6)
		dmg_card.add_child(dvb_s)
		var dhdr: HBoxContainer = HBoxContainer.new()
		dvb_s.add_child(dhdr)
		var dhl: Label = Label.new()
		dhl.text = I18n.t("settle_dmg_hdr")
		dhl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dhl.add_theme_font_size_override("font_size", 13)
		dhl.add_theme_color_override("font_color", INK_DARK)
		dhdr.add_child(dhl)
		var mvp_e: Dictionary = dmg_list[0]
		var mvp_id: String = str(mvp_e.get("id", "other"))
		var mvp_name: String = I18n.t("settle_dmg_other")
		if mvp_id == "hero":
			var m_hid: String = str(mvp_e.get("hero_id", GameData.selected_hero))
			mvp_name = I18n.pick(GameData.HEROES.get(m_hid, GameData.HEROES.blademaster), "name")
		elif mvp_id == "skills":
			mvp_name = I18n.t("dps_skills")
		elif bool(mvp_e.get("is_mythic", false)) and GameData.MYTHIC_TOWERS.has(mvp_id):
			mvp_name = I18n.pick(GameData.MYTHIC_TOWERS[mvp_id], "name")
		elif GameData.TOWERS.has(mvp_id):
			mvp_name = I18n.pick(GameData.TOWERS[mvp_id], "name")
		var mvp_star: int = int(mvp_e.get("star_lv", 0))
		var mvp_disp: String = ("%s ★%d" % [mvp_name, mvp_star]) if mvp_star > 0 else mvp_name
		var mvp_dmg: float = float(mvp_e.get("dmg", 0.0))
		var mvp_spent: int = int(mvp_e.get("spent", 0))
		var mvp_pill: PanelContainer = PanelContainer.new()
		mvp_pill.add_theme_stylebox_override("panel", _make_style(Color(0.32, 0.20, 0.06, 0.92), GOLD_TRIM, 7, 1, 8, 2))
		var mvp_l: Label = Label.new()
		if mvp_spent > 0:
			mvp_l.text = I18n.tf("settle_mvp_eff_fmt", [mvp_disp, _fmt_compact_num(mvp_dmg / float(mvp_spent))])
		else:
			mvp_l.text = I18n.tf("settle_mvp_share_fmt", [mvp_disp, int(round(clampf(mvp_dmg / total_dmg, 0.0, 1.0) * 100.0))])
		mvp_l.clip_text = true
		mvp_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mvp_pill.mouse_filter = Control.MOUSE_FILTER_PASS
		mvp_pill.tooltip_text = mvp_l.text
		_style_outlined_label(mvp_l, 11, GOLD_TEXT, 2)
		mvp_pill.add_child(mvp_l)
		if compact_settle:
			mvp_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dvb_s.add_child(mvp_pill)
		else:
			dhdr.add_child(mvp_pill)
		var dtot_s: String = _fmt_compact_num(total_dmg)
		var dtr: Label = Label.new()
		dtr.text = "⚔ %s" % dtot_s
		dtr.add_theme_font_size_override("font_size", 13)
		dtr.add_theme_color_override("font_color", INK_RED)
		dhdr.add_child(dtr)
		var bar_trough: PanelContainer = PanelContainer.new()
		bar_trough.custom_minimum_size = Vector2(0.0, 14.0)
		bar_trough.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.15, 0.08, 0.92), GOLD_TRIM, 6, 1, 2, 2))
		dvb_s.add_child(bar_trough)
		var bar_hb: HBoxContainer = HBoxContainer.new()
		bar_hb.add_theme_constant_override("separation", 2)
		bar_trough.add_child(bar_hb)
		var leg_flow: HFlowContainer = HFlowContainer.new()
		leg_flow.add_theme_constant_override("h_separation", 12)
		leg_flow.add_theme_constant_override("v_separation", 3)
		dvb_s.add_child(leg_flow)
		var seg_cols: Array[Color] = [Color(0.86, 0.34, 0.22), Color(0.22, 0.62, 0.86), Color(0.76, 0.56, 0.16), Color(0.46, 0.40, 0.34)]
		for di in range(dmg_list.size()):
			var de: Dictionary = dmg_list[di]
			var dval: float = float(de.get("dmg", 0.0))
			var share: float = clampf(dval / total_dmg, 0.0, 1.0)
			var scol: Color = seg_cols[mini(di, seg_cols.size() - 1)]
			var seg: ColorRect = ColorRect.new()
			seg.color = scol
			seg.custom_minimum_size = Vector2(4.0, 8.0)
			seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seg.size_flags_stretch_ratio = maxf(0.04, share)
			bar_hb.add_child(seg)
			var eid_s: String = str(de.get("id", "other"))
			var ename: String = I18n.t("settle_dmg_other")
			if eid_s == "hero":
				var hid_s: String = str(de.get("hero_id", GameData.selected_hero))
				ename = I18n.pick(GameData.HEROES.get(hid_s, GameData.HEROES.blademaster), "name")
			elif eid_s == "skills":
				ename = I18n.t("dps_skills")
			elif bool(de.get("is_mythic", false)) and GameData.MYTHIC_TOWERS.has(eid_s):
				ename = I18n.pick(GameData.MYTHIC_TOWERS[eid_s], "name")
			elif GameData.TOWERS.has(eid_s):
				ename = I18n.pick(GameData.TOWERS[eid_s], "name")
			var dval_s: String = _fmt_compact_num(dval)
			var dk: int = int(de.get("kills", 0))
			var leg_hb: HBoxContainer = HBoxContainer.new()
			leg_hb.add_theme_constant_override("separation", 4)
			var sw_r: ColorRect = ColorRect.new()
			sw_r.color = scol
			sw_r.custom_minimum_size = Vector2(8.0, 8.0)
			sw_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			leg_hb.add_child(sw_r)
			var leg_l: Label = Label.new()
			var d_slv: int = int(de.get("star_lv", 0))
			var e_disp: String = ("%s ★%d" % [ename, d_slv]) if d_slv > 0 else ename
			var k_suf: String = (" · " + I18n.tf("settle_kills_fmt", [dk])) if dk > 0 else ""
			leg_l.text = "%s %d%% (%s%s)" % [e_disp, int(round(share * 100.0)), dval_s, k_suf]
			leg_l.add_theme_font_size_override("font_size", 11)
			leg_l.add_theme_color_override("font_color", INK_DARK)
			leg_hb.add_child(leg_l)
			leg_flow.add_child(leg_hb)

	# Highlighted Bonus Gem Banner (if dropped)
	var bonus_gem_str: String = str(summary.get("bonus_gem", ""))
	if bonus_gem_str != "":
		var bg_card: PanelContainer = PanelContainer.new()
		bg_card.add_theme_stylebox_override("panel", _make_parchment_style(true, 16, 8))
		set_body.add_child(bg_card)

		var bg_hb: HBoxContainer = HBoxContainer.new()
		bg_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		bg_hb.add_theme_constant_override("separation", 10)
		bg_card.add_child(bg_hb)

		var g3_tex: Texture2D = _get_gem_tex(clampi(int(summary.get("bonus_gem_rarity", 3)), 1, 4))
		if g3_tex != null:
			bg_hb.add_child(_make_icon_rect(g3_tex, Vector2(34.0, 34.0)))

		var bg_lbl: Label = Label.new()
		bg_lbl.text = I18n.tf("settle_bonus_gem_fmt", [bonus_gem_str])
		bg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bg_lbl.add_theme_font_size_override("font_size", 14 if compact_settle else 15)
		bg_lbl.add_theme_color_override("font_color", INK_RED)
		bg_hb.add_child(bg_lbl)

	# Bottom Big Glossy Action Buttons
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8 if compact_settle else 16)
	vb.add_child(hb)

	var set_btn_h: float = 48.0 if compact_settle else 52.0
	var set_btn_w: float = 0.0 if compact_settle else 210.0
	var set_btn_fs: int = 14 if compact_settle else 16
	if kind == "victory":
		var end_b: Button = _make_btn(I18n.t("enter_endless"), Vector2(set_btn_w, set_btn_h), Color(0.68, 0.22, 0.18), set_btn_fs)
		end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_b.clip_text = true
		end_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		end_b.tooltip_text = end_b.text
		end_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("horn")
			_clear_modals()
			arena.continue_endless()
		)
		hb.add_child(end_b)
		var next_ch: int = arena.chapter_tier + 1
		if next_ch < GameData.CHAPTERS.size() and GameData.is_chapter_unlocked(next_ch):
			var nxt_b: Button = _make_btn(I18n.t("next_chapter_btn"), Vector2(set_btn_w, set_btn_h), Color(0.22, 0.58, 0.28), set_btn_fs)
			nxt_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nxt_b.clip_text = true
			nxt_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nxt_b.tooltip_text = nxt_b.text
			nxt_b.pressed.connect(func () -> void:
				AudioManager.play_sfx("horn")
				selected_chapter = next_ch
				_enter_battle(next_ch, false, false)
			)
			hb.add_child(nxt_b)
	elif kind == "endless_over":
		var re_end_b: Button = _make_btn(I18n.t("retry_endless_btn"), Vector2(set_btn_w, set_btn_h), Color(0.68, 0.22, 0.18), set_btn_fs)
		re_end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		re_end_b.clip_text = true
		re_end_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		re_end_b.tooltip_text = re_end_b.text
		re_end_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("horn")
			_enter_battle(arena.chapter_tier, true, false)
		)
		hb.add_child(re_end_b)
	elif kind == "vault_done" and GameData.vault_tickets > 0:
		var v_again_b: Button = _make_btn(I18n.tf("vault_again_fmt", [GameData.vault_tickets]), Vector2(set_btn_w, set_btn_h), Color(0.72, 0.48, 0.14), set_btn_fs)
		v_again_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_again_b.clip_text = true
		v_again_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v_again_b.tooltip_text = v_again_b.text
		v_again_b.pressed.connect(func () -> void:
			if GameData.vault_tickets > 0:
				GameData.vault_tickets -= 1
				GameData.save_data()
				AudioManager.play_sfx("coin")
				_enter_battle(arena.chapter_tier, false, true)
		)
		hb.add_child(v_again_b)
	elif is_defeat:
		var ret_b: Button = _make_btn(I18n.t("retry_battle"), Vector2(set_btn_w, set_btn_h), Color(0.22, 0.58, 0.28), set_btn_fs)
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.clip_text = true
		ret_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ret_b.tooltip_text = ret_b.text
		ret_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			_enter_battle(arena.chapter_tier, false, false)
		)
		hb.add_child(ret_b)

	var lob_key: String = "back_lobby" if is_defeat else "back_lobby_win"
	var lob_b: Button = _make_btn(I18n.t(lob_key), Vector2(set_btn_w, set_btn_h), Color(0.22, 0.46, 0.74), set_btn_fs)
	lob_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lob_b.clip_text = true
	lob_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lob_b.tooltip_text = lob_b.text
	lob_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_show_lobby()
	)
	hb.add_child(lob_b)

# =============================================================================
# 1. 宝石工坊 (_open_gem_workshop_modal, 1180x660) — Dwarven Gem Forge & Altar
# =============================================================================
func _open_gem_workshop_modal(animate: bool = true) -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("gem_workshop"), Vector2(1180.0, 660.0), true, animate)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	hdr.add_child(_make_res_chip("res://assets/ui/kr2_star_full.png", "★", str(GameData.stardust), GOLD_TEXT))
	hdr.add_child(_make_res_chip("res://assets/ui/chest_silver.png", "🗝", str(GameData.silver_keys), Color(0.92, 0.95, 1.0)))
	hdr.add_child(_make_res_chip("res://assets/ui/chest_gold.png", "🗝", str(GameData.gold_keys), Color(1.0, 0.84, 0.34)))
	_add_close_header_btn(vb)

	# Filter inventory & clamp page (ZERO ScrollContainer!)
	var filtered: Array[Dictionary] = []
	for g in GemSystem.inventory:
		if _gem_filter_tower == "all" or str(g.get("tower", "")) == _gem_filter_tower:
			filtered.append(g)
	filtered.sort_custom(func (a: Dictionary, b: Dictionary) -> bool:
		var ra: int = int(a.get("rarity", 0))
		var rb_r: int = int(b.get("rarity", 0))
		if ra != rb_r:
			return ra > rb_r
		return int(a.get("uid", 0)) < int(b.get("uid", 0))
	)
	var vp_gem: Vector2 = get_viewport_rect().size
	var vp_w_gem: float = vp_gem.x
	var compact_gw: bool = vp_w_gem < 960.0 or vp_gem.y < 480.0
	var per_page: int = 6 if compact_gw else 9
	var total_pages: int = maxi(1, int(ceil(float(filtered.size()) / float(per_page))))
	_gem_page = clampi(_gem_page, 0, total_pages - 1)

	if _selected_gem_uid <= 0 or GemSystem.get_gem_by_uid(_selected_gem_uid).is_empty():
		if not filtered.is_empty():
			_selected_gem_uid = int(filtered[0].get("uid", 0))
		elif not GemSystem.inventory.is_empty():
			_selected_gem_uid = int(GemSystem.inventory[0].get("uid", 0))
		else:
			_selected_gem_uid = 0

	var cap_status: Dictionary = GemSystem.get_cap_status()
	var capped_parts: PackedStringArray = PackedStringArray()
	var over_affix_k: String = ""
	for c_k in cap_status.keys():
		var st_c: Dictionary = cap_status[c_k]
		var cap_v: float = float(st_c["cap"])
		var raw_v: float = float(st_c["raw"])
		var is_capped_c: bool = bool(st_c.get("capped", false))
		var is_near_c: bool = (not is_capped_c) and cap_v > 0.0 and (raw_v / cap_v) >= 0.80
		if is_capped_c or is_near_c:
			var af_meta_c: Dictionary = GemSystem.get_affix_meta(str(c_k))
			var af_lbl_c: String = I18n.pick(af_meta_c, "name")
			var is_flat: bool = bool(af_meta_c.get("flat", false))
			var raw_s: String = ("+%d" % int(round(raw_v))) if is_flat else ("+%d%%" % int(round(raw_v * 100.0)))
			var cap_s: String = ("%d" % int(round(cap_v))) if is_flat else ("%d%%" % int(round(cap_v * 100.0)))
			if bool(st_c.get("over", false)):
				if over_affix_k == "":
					over_affix_k = str(c_k)
				capped_parts.append(I18n.tf("gem_cap_over_fmt", [af_lbl_c, raw_s, cap_s]))
			elif is_capped_c:
				capped_parts.append("%s %s/%s [%s]" % [af_lbl_c, raw_s, cap_s, I18n.t("gem_cap_max_tag")])
			else:
				capped_parts.append("%s %s/%s [%s]" % [af_lbl_c, raw_s, cap_s, I18n.t("gem_cap_near_tag")])
	if not capped_parts.is_empty():
		var cap_bar: PanelContainer = PanelContainer.new()
		cap_bar.add_theme_stylebox_override("panel", _make_style(Color(0.32, 0.16, 0.06, 0.92), Color(0.92, 0.64, 0.18), 8, 2, 10, 4))
		vb.add_child(cap_bar)
		var cap_hb: HBoxContainer = HBoxContainer.new()
		cap_hb.add_theme_constant_override("separation", 8)
		cap_bar.add_child(cap_hb)
		var cap_full_txt: String = I18n.t("gem_cap_bar_prefix") + "  " + "  ·  ".join(capped_parts)
		var cap_l: Label = Label.new()
		cap_l.text = cap_full_txt
		cap_l.tooltip_text = cap_full_txt
		cap_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if compact_gw:
			cap_l.clip_text = true
			cap_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			cap_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_outlined_label(cap_l, 12, Color(1.0, 0.88, 0.48), 2)
		cap_hb.add_child(cap_l)
		if over_affix_k != "":
			var fix_cap_b: Button = _make_btn(I18n.t("gem_cap_fix_btn"), Vector2(88.0 if compact_gw else 104.0, 48.0), Color(0.76, 0.44, 0.10), 11 if compact_gw else 12)
			fix_cap_b.clip_text = true
			fix_cap_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			fix_cap_b.tooltip_text = fix_cap_b.text
			fix_cap_b.pressed.connect(func () -> void:
				var rep: Dictionary = GemSystem.replace_overflow_gem(over_affix_k)
				if bool(rep.get("replaced", false)):
					_gem_filter_tower = str(rep.get("tower", "all"))
					_selected_gem_uid = int(rep.get("new_uid", 0))
					var af_nm: String = I18n.pick(GemSystem.get_affix_meta(str(rep.get("affix", over_affix_k))), "name")
					AudioManager.play_sfx("upgrade")
					_show_toast(I18n.tf("gem_cap_auto_fixed_fmt", [af_nm]), GOLD_TEXT)
					_open_gem_workshop_modal(false)
					return
				if int(rep.get("old_uid", 0)) > 0:
					_gem_filter_tower = str(rep.get("tower", "all"))
					_selected_gem_uid = int(rep.get("old_uid", 0))
					AudioManager.play_sfx("click")
					_open_gem_workshop_modal(false)
			)
			cap_hb.add_child(fix_cap_b)

	var wings_hb: HBoxContainer = HBoxContainer.new()
	wings_hb.add_theme_constant_override("separation", 10)
	wings_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wings_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if get_viewport_rect().size.y < 480.0:
		var gw_sc: ScrollContainer = ScrollContainer.new()
		gw_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gw_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gw_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(gw_sc)
		gw_sc.add_child(wings_hb)
	else:
		vb.add_child(wings_hb)

	# -------------------------------------------------------------------------
	# LEFT WING (responsive ~310-436px): Preset Bar + 2x3 Tower Socket Altar + Treasure Chests
	# -------------------------------------------------------------------------
	var left_vb: VBoxContainer = VBoxContainer.new()
	left_vb.custom_minimum_size = Vector2(clampf(vp_w_gem * (0.37 if compact_gw else 0.40), 270.0 if compact_gw else 300.0, 436.0), 0.0)
	left_vb.add_theme_constant_override("separation", 6 if compact_gw else 8)
	wings_hb.add_child(left_vb)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4 if compact_gw else 6)
	left_vb.add_child(preset_row)

	var gw_btn_h: float = 48.0
	var gw_btn_fs: int = 11 if compact_gw else 13
	for pi in [0, 1]:
		var is_act_p: bool = (GemSystem.active_preset == pi)
		var pb: Button = _make_btn(
			("✓ " if is_act_p else "") + I18n.t("preset_a" if pi == 0 else "preset_b"),
			Vector2(54.0 if compact_gw else 82.0, gw_btn_h),
			Color(0.22, 0.56, 0.28) if is_act_p else Color(0.36, 0.24, 0.14),
			gw_btn_fs
		)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.tooltip_text = I18n.t("lobby_preset_tip")
		var p_cap: int = pi
		pb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			var prev_cp: int = GemSystem.get_gem_power_score()
			GemSystem.switch_preset(p_cap)
			var next_cp: int = GemSystem.get_gem_power_score()
			var d_cp: int = next_cp - prev_cp
			var d_str: String = ("+%d" % d_cp) if d_cp > 0 else str(d_cp)
			_open_gem_workshop_modal(false)
			_show_toast(I18n.tf("gw_preset_swapped_fmt", ["A" if p_cap == 0 else "B", next_cp, d_str]), GOLD_TEXT)
		)
		preset_row.add_child(pb)

	var auto_b: Button = _make_btn(I18n.t("auto_equip"), Vector2(68.0 if compact_gw else 106.0, gw_btn_h), Color(0.20, 0.46, 0.74), gw_btn_fs)
	auto_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_b.clip_text = true
	auto_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	auto_b.tooltip_text = I18n.t("gw_auto_equip_tip")
	auto_b.pressed.connect(func () -> void:
		var chg_n: int = GemSystem.auto_equip_best()
		if chg_n > 0:
			AudioManager.play_sfx("upgrade")
			_show_toast(I18n.tf("auto_equip_done_fmt", [chg_n]), GOLD_TEXT)
		else:
			AudioManager.play_sfx("click")
			_show_toast(I18n.t("auto_equip_same_toast"))
		_open_gem_workshop_modal(false)
	)
	preset_row.add_child(auto_b)

	var merge_buckets: Dictionary = {}
	for mg in GemSystem.inventory:
		var m_uid: int = int(mg.get("uid", 0))
		var m_r: int = int(mg.get("rarity", 0))
		if m_r >= 4 or bool(mg.get("locked", false)) or GemSystem.is_gem_equipped_anywhere(m_uid):
			continue
		var m_k: String = "%s_%d" % [str(mg.get("tower", "archer")), m_r]
		merge_buckets[m_k] = int(merge_buckets.get(m_k, 0)) + 1
	var merge_ready: int = 0
	for mv in merge_buckets.values():
		merge_ready += int(mv) / 3
	var mrg_lbl: String = ("%s (%d)" % [I18n.t("merge_3"), merge_ready]) if merge_ready > 0 else I18n.t("merge_3")
	var mrg_b: Button = _make_btn(mrg_lbl, Vector2(72.0 if compact_gw else 114.0, gw_btn_h), Color(0.66, 0.44, 0.12) if merge_ready > 0 else Color(0.36, 0.24, 0.14), gw_btn_fs)
	mrg_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrg_b.clip_text = true
	mrg_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mrg_b.tooltip_text = I18n.tf("gw_merge_ready_tip_fmt", [merge_ready]) if merge_ready > 0 else I18n.t("gw_merge_none_tip")
	mrg_b.pressed.connect(func () -> void:
		var merged_n: int = GemSystem.merge_three_in_one()
		if merged_n > 0:
			AudioManager.play_sfx("bond")
			_show_toast(I18n.tf("merge_toast_fmt", [merged_n]))
		else:
			AudioManager.play_sfx("click")
			_show_toast(I18n.t("merge_none_toast"))
		_open_gem_workshop_modal(false)
	)
	preset_row.add_child(mrg_b)

	# 2x3 Tower Socket Altar Cards
	var altar_grid: GridContainer = GridContainer.new()
	altar_grid.columns = 2
	altar_grid.add_theme_constant_override("h_separation", 8)
	altar_grid.add_theme_constant_override("v_separation", 8)
	altar_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(altar_grid)

	var pd: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
	var slot2_ok: bool = GemSystem.is_second_slot_unlocked()
	var r_cols: Array[Color] = [INK_MID, INK_BLUE, INK_PURPLE, Color(0.68, 0.34, 0.04), INK_RED]

	for tid in GameData.TOWER_ORDER:
		var tmeta: Dictionary = GameData.TOWERS[tid]
		var is_flt: bool = (_gem_filter_tower == tid)
		var arr: Array = pd.get(tid, [0, 0])
		var g0: Dictionary = GemSystem.get_gem_by_uid(int(arr[0])) if arr.size() > 0 else {}
		var g1: Dictionary = GemSystem.get_gem_by_uid(int(arr[1])) if (slot2_ok and arr.size() > 1) else {}

		var t_card: PanelContainer = PanelContainer.new()
		t_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		t_card.add_theme_stylebox_override("panel", _make_parchment_style(is_flt, 0, 0))
		altar_grid.add_child(t_card)

		var t_stack: Control = Control.new()
		t_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		t_card.add_child(t_stack)

		var t_mc: MarginContainer = MarginContainer.new()
		t_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		t_mc.add_theme_constant_override("margin_left", 15)
		t_mc.add_theme_constant_override("margin_right", 15)
		t_mc.add_theme_constant_override("margin_top", 11)
		t_mc.add_theme_constant_override("margin_bottom", 11)
		t_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_stack.add_child(t_mc)

		var svb: VBoxContainer = VBoxContainer.new()
		svb.add_theme_constant_override("separation", 4)
		svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_mc.add_child(svb)

		var th_hb: HBoxContainer = HBoxContainer.new()
		th_hb.add_theme_constant_override("separation", 6)
		th_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.add_child(th_hb)

		var t_ico: Texture2D = _get_tex(str(tmeta["sprite"]))
		if t_ico != null:
			th_hb.add_child(_make_icon_rect(t_ico, Vector2(38.0, 42.0)))

		var tnl: Label = Label.new()
		tnl.text = I18n.pick(tmeta, "name")
		tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tnl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tnl.clip_text = true
		tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tnl.add_theme_font_size_override("font_size", 13)
		tnl.add_theme_color_override("font_color", INK_RED if is_flt else INK_DARK)
		th_hb.add_child(tnl)

		# 2 Visual Circular Gem Sockets (32x32)
		th_hb.add_child(_make_gem_socket_badge(g0, false, 32.0))
		th_hb.add_child(_make_gem_socket_badge(g1, not slot2_ok, 32.0))

		# Concise 2-line affix summary
		for si in range(2):
			var sl_lbl: Label = Label.new()
			sl_lbl.add_theme_font_size_override("font_size", 11)
			sl_lbl.clip_text = true
			sl_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if si == 1 and not slot2_ok:
				sl_lbl.text = I18n.t("locked_slot2")
				sl_lbl.add_theme_color_override("font_color", INK_MID)
			else:
				var eq_g: Dictionary = g0 if si == 0 else g1
				if eq_g.is_empty():
					sl_lbl.text = "· " + I18n.t("empty_slot")
					sl_lbl.add_theme_color_override("font_color", INK_MID)
				else:
					var rr: int = clampi(int(eq_g.get("rarity", 0)), 0, 4)
					var eq_stat: String = str(eq_g.get("affix", ""))
					var is_c_eq: bool = cap_status.has(eq_stat) and bool((cap_status[eq_stat] as Dictionary).get("capped", false))
					sl_lbl.text = "❖ " + GemSystem.format_gem_desc(eq_g) + (" " + I18n.t("gem_cap_max_tag") if is_c_eq else "")
					sl_lbl.add_theme_color_override("font_color", Color(0.95, 0.56, 0.14) if is_c_eq else r_cols[rr])
			svb.add_child(sl_lbl)

		var card_hit: Button = Button.new()
		card_hit.set_anchors_preset(Control.PRESET_FULL_RECT)
		card_hit.flat = true
		card_hit.focus_mode = Control.FOCUS_NONE
		card_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card_hit.tooltip_text = "%s — %s" % [I18n.pick(tmeta, "name"), I18n.t("gem_card_filter_tip")]
		card_hit.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.9, 0.35, 0.14), Color(0.84, 0.56, 0.12), 10, 2, 0, 0))
		card_hit.add_theme_stylebox_override("pressed", _make_style(Color(0.9, 0.72, 0.24, 0.22), Color(0.84, 0.56, 0.12), 10, 2, 0, 0))
		var tid_cap: String = tid
		var g0_uid: int = int(g0.get("uid", 0))
		card_hit.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			_gem_filter_tower = "all" if _gem_filter_tower == tid_cap else tid_cap
			_gem_page = 0
			if g0_uid > 0:
				_selected_gem_uid = g0_uid
			_open_gem_workshop_modal(false)
		)
		t_stack.add_child(card_hit)

	# Bottom Treasure Chest Bar
	var chest_dock: PanelContainer = PanelContainer.new()
	chest_dock.add_theme_stylebox_override("panel", _make_wood_dock_style(8, 6))
	left_vb.add_child(chest_dock)

	var chest_hb: HBoxContainer = HBoxContainer.new()
	chest_hb.add_theme_constant_override("separation", 6)
	chest_dock.add_child(chest_hb)

	var sv_b: Button = _make_btn(I18n.t("open_silver"), Vector2(78.0 if compact_gw else 120.0, gw_btn_h), Color(0.22, 0.46, 0.72), gw_btn_fs, _get_tex("res://assets/ui/chest_silver.png"))
	sv_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv_b.disabled = GameData.silver_keys <= 0
	sv_b.clip_text = true
	sv_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sv_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [sv_b.text, GameData.silver_keys, 1])
	sv_b.pressed.connect(func () -> void:
		if GameData.silver_keys > 0:
			GameData.silver_keys -= 1
			var res: Array[Dictionary] = GemSystem.open_chest(false, 1)
			AudioManager.play_sfx("chest_open")
			_open_gacha_result_modal(res, false)
	)
	chest_hb.add_child(sv_b)

	var gd_b: Button = _make_btn(I18n.t("open_gold"), Vector2(78.0 if compact_gw else 120.0, gw_btn_h), Color(0.62, 0.42, 0.12), gw_btn_fs, _get_tex("res://assets/ui/chest_gold.png"))
	gd_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gd_b.disabled = GameData.gold_keys <= 0
	gd_b.clip_text = true
	gd_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gd_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [gd_b.text, GameData.gold_keys, 1])
	gd_b.pressed.connect(func () -> void:
		if GameData.gold_keys > 0:
			GameData.gold_keys -= 1
			var res: Array[Dictionary] = GemSystem.open_chest(true, 1)
			AudioManager.play_sfx("chest_open")
			_open_gacha_result_modal(res, true)
	)
	chest_hb.add_child(gd_b)

	var gd10_b: Button = _make_btn(I18n.t("open_gold_10"), Vector2(84.0 if compact_gw else 132.0, gw_btn_h), Color(0.68, 0.22, 0.18), gw_btn_fs, _get_tex("res://assets/ui/chest_gold.png"))
	gd10_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gd10_b.disabled = GameData.gold_keys < 10
	gd10_b.clip_text = true
	gd10_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gd10_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [gd10_b.text, GameData.gold_keys, 10])
	gd10_b.pressed.connect(func () -> void:
		if GameData.gold_keys >= 10:
			GameData.gold_keys -= 10
			var res: Array[Dictionary] = GemSystem.open_chest(true, 10)
			AudioManager.play_sfx("gacha_legend")
			_open_gacha_result_modal(res, true)
	)
	chest_hb.add_child(gd10_b)

	# -------------------------------------------------------------------------
	# RIGHT WING (SIZE_EXPAND_FILL): Filter + Pagination + 3x3 Gem Vault + Anvil
	# -------------------------------------------------------------------------
	var right_vb: VBoxContainer = VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 8)
	wings_hb.add_child(right_vb)

	var filter_hb: HBoxContainer = HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 5)
	right_vb.add_child(filter_hb)

	var filters: Array[String] = ["all", "archer", "frost", "poison", "cannon", "lightning", "aura"]
	for ft in filters:
		var fnm: String = I18n.t("all_filter") if ft == "all" else I18n.t("short_" + ft)
		var is_af: bool = (_gem_filter_tower == ft)
		var fb: Button = _make_btn(fnm, Vector2(0.0 if compact_gw else 60.0, gw_btn_h), Color(0.22, 0.56, 0.28) if is_af else Color(0.36, 0.24, 0.14), gw_btn_fs)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.clip_text = true
		fb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fb.tooltip_text = fnm
		var ft_cap: String = ft
		fb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			_gem_filter_tower = ft_cap
			_gem_page = 0
			_open_gem_workshop_modal(false)
		)
		filter_hb.add_child(fb)

	var prev_b: Button = _make_btn("◀", Vector2(34.0 if compact_gw else 48.0, gw_btn_h), Color(0.46, 0.30, 0.16), 12 if compact_gw else 14, null, true)
	prev_b.disabled = _gem_page <= 0
	prev_b.tooltip_text = I18n.t("page_prev_tip")
	prev_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_gem_page = maxi(0, _gem_page - 1)
		_open_gem_workshop_modal(false)
	)
	filter_hb.add_child(prev_b)

	var pg_plaque: PanelContainer = PanelContainer.new()
	pg_plaque.add_theme_stylebox_override("panel", _make_wood_plaque_style(5 if compact_gw else 8, 4))
	filter_hb.add_child(pg_plaque)

	var pg_lbl: Label = Label.new()
	pg_lbl.text = "%d/%d (%d)" % [_gem_page + 1, total_pages, filtered.size()]
	pg_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(pg_lbl, 11 if compact_gw else 12, GOLD_TEXT, 3)
	pg_plaque.add_child(pg_lbl)

	var next_b: Button = _make_btn("▶", Vector2(34.0 if compact_gw else 48.0, gw_btn_h), Color(0.46, 0.30, 0.16), 12 if compact_gw else 14, null, true)
	next_b.disabled = _gem_page >= total_pages - 1
	next_b.tooltip_text = I18n.t("page_next_tip")
	next_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_gem_page = mini(total_pages - 1, _gem_page + 1)
		_open_gem_workshop_modal(false)
	)
	filter_hb.add_child(next_b)

	# Responsive Bespoke Parchment Gem Cards (2x3 on compact, 3x3 on desktop)
	var vault_grid: GridContainer = GridContainer.new()
	vault_grid.columns = 2 if compact_gw else 3
	vault_grid.add_theme_constant_override("h_separation", 6 if compact_gw else 8)
	vault_grid.add_theme_constant_override("v_separation", 6 if compact_gw else 8)
	vault_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vault_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(vault_grid)

	var start_i: int = _gem_page * per_page
	var r_pill_bg: Array[Color] = [
		Color(0.34, 0.32, 0.30, 0.88),
		Color(0.14, 0.38, 0.68, 0.90),
		Color(0.46, 0.18, 0.68, 0.90),
		Color(0.74, 0.44, 0.08, 0.92),
		Color(0.76, 0.16, 0.20, 0.94)
	]

	for slot_i in range(per_page):
		var idx: int = start_i + slot_i
		if idx < filtered.size():
			var g: Dictionary = filtered[idx]
			var uid: int = int(g.get("uid", 0))
			var r: int = clampi(int(g.get("rarity", 0)), 0, 4)
			var g_tid: String = str(g.get("tower", "archer"))
			var eq: bool = GemSystem.is_gem_equipped_in_preset(uid, GemSystem.active_preset)
			var lck: bool = bool(g.get("locked", false))
			var is_sel_g: bool = (_selected_gem_uid == uid)

			var g_card: PanelContainer = PanelContainer.new()
			g_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			g_card.add_theme_stylebox_override("panel", _make_parchment_style(is_sel_g or eq, 0, 0))
			vault_grid.add_child(g_card)

			var g_stack: Control = Control.new()
			g_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
			g_card.add_child(g_stack)

			if r >= 3:
				var rare_rim: PanelContainer = PanelContainer.new()
				rare_rim.set_anchors_preset(Control.PRESET_FULL_RECT)
				rare_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var rcol_rim: Color = GemSystem.RARITY_COLORS[r]
				rare_rim.add_theme_stylebox_override("panel", _make_style(Color(rcol_rim.r, rcol_rim.g, rcol_rim.b, 0.06), Color(rcol_rim.r, rcol_rim.g, rcol_rim.b, 0.78), 10, 2, 0, 0))
				g_stack.add_child(rare_rim)

			if is_sel_g:
				var sel_ring: PanelContainer = PanelContainer.new()
				sel_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
				sel_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sel_ring.add_theme_stylebox_override("panel", _make_style(Color(1.0, 0.88, 0.32, 0.08), Color(0.92, 0.42, 0.12, 0.92), 10, 2, 0, 0))
				g_stack.add_child(sel_ring)

			var g_mc: MarginContainer = MarginContainer.new()
			g_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
			g_mc.add_theme_constant_override("margin_left", 8 if compact_gw else 15)
			g_mc.add_theme_constant_override("margin_right", 8 if compact_gw else 16)
			g_mc.add_theme_constant_override("margin_top", 6 if compact_gw else 12)
			g_mc.add_theme_constant_override("margin_bottom", 6 if compact_gw else 12)
			g_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_stack.add_child(g_mc)

			var card_vb: VBoxContainer = VBoxContainer.new()
			card_vb.add_theme_constant_override("separation", 3 if compact_gw else 4)
			card_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_mc.add_child(card_vb)

			# Top Row: Faceted 3D Gem + Rarity/Tower/Seal
			var top_g_hb: HBoxContainer = HBoxContainer.new()
			top_g_hb.add_theme_constant_override("separation", 6 if compact_gw else 8)
			top_g_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_vb.add_child(top_g_hb)

			top_g_hb.add_child(_make_gem_socket_badge(g, false, 36.0 if compact_gw else 48.0))

			var meta_vb: VBoxContainer = VBoxContainer.new()
			meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meta_vb.add_theme_constant_override("separation", 3)
			meta_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_g_hb.add_child(meta_vb)

			var badge_hb: HBoxContainer = HBoxContainer.new()
			badge_hb.add_theme_constant_override("separation", 4)
			badge_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_vb.add_child(badge_hb)

			var r_pill: PanelContainer = PanelContainer.new()
			r_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r_pill.add_theme_stylebox_override("panel", _make_style(r_pill_bg[r], GemSystem.RARITY_COLORS[r], 6, 1, 6, 1))
			badge_hb.add_child(r_pill)

			var r_lbl: Label = Label.new()
			r_lbl.text = GemSystem.get_rarity_name(r)
			_style_outlined_label(r_lbl, 11, CREAM_TEXT, 2)
			r_pill.add_child(r_lbl)

			if lck:
				var lk_l: Label = Label.new()
				lk_l.text = "🔒"
				lk_l.add_theme_font_size_override("font_size", 12)
				badge_hb.add_child(lk_l)

			var b_spacer: Control = Control.new()
			b_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_hb.add_child(b_spacer)

			var g_af_cap: Dictionary = cap_status.get(str(g.get("affix", "")), {})
			if bool(g_af_cap.get("over", false)) or bool(g_af_cap.get("capped", false)):
				var is_ov_p: bool = bool(g_af_cap.get("over", false))
				var cp_pill: PanelContainer = PanelContainer.new()
				cp_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cp_pill.add_theme_stylebox_override("panel", _make_style(Color(0.68, 0.22, 0.10) if is_ov_p else Color(0.56, 0.40, 0.10), GOLD_TRIM, 5, 1, 5, 1))
				var cp_pl: Label = Label.new()
				cp_pl.text = I18n.t("gem_cap_over_short") if is_ov_p else I18n.t("gem_cap_max_tag")
				_style_outlined_label(cp_pl, 10, CREAM_TEXT, 2)
				cp_pill.add_child(cp_pl)
				badge_hb.add_child(cp_pill)
			if eq:
				badge_hb.add_child(_make_wax_seal_stamp(false, I18n.t("gem_equipped_tag"), 20.0, 10, INK_GREEN))

			var tw_hb: HBoxContainer = HBoxContainer.new()
			tw_hb.add_theme_constant_override("separation", 4)
			tw_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_vb.add_child(tw_hb)

			var tw_tex: Texture2D = _get_tex(str(GameData.TOWERS[g_tid]["sprite"]))
			if tw_tex != null:
				tw_hb.add_child(_make_icon_rect(tw_tex, Vector2(18.0, 20.0)))

			var tw_l: Label = Label.new()
			tw_l.text = I18n.pick(GameData.TOWERS[g_tid], "name")
			tw_l.clip_text = true
			tw_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tw_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tw_l.add_theme_font_size_override("font_size", 12)
			tw_l.add_theme_color_override("font_color", INK_DARK)
			tw_hb.add_child(tw_l)

			# Bottom Affix Inscription
			var af_box: PanelContainer = PanelContainer.new()
			af_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
			af_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			af_box.add_theme_stylebox_override("panel", _make_style(Color(0.85, 0.75, 0.56, 0.46), Color(0.58, 0.40, 0.18, 0.55), 6, 1, 6, 3))
			card_vb.add_child(af_box)

			var af_l: Label = Label.new()
			af_l.text = GemSystem.format_gem_desc(g)
			af_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			af_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			af_l.add_theme_font_size_override("font_size", 10 if compact_gw else 12)
			af_l.add_theme_color_override("font_color", r_cols[r] if r >= 1 else INK_DARK)
			af_box.add_child(af_l)

			var g_hit: Button = Button.new()
			g_hit.set_anchors_preset(Control.PRESET_FULL_RECT)
			g_hit.flat = true
			g_hit.focus_mode = Control.FOCUS_NONE
			g_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			g_hit.tooltip_text = "[%s] %s · %s\n%s" % [GemSystem.get_rarity_name(r), I18n.pick(GameData.TOWERS[g_tid], "name"), GemSystem.format_gem_desc(g), I18n.t("gem_bag_socket_tip")]
			g_hit.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.92, 0.4, 0.15), Color(0.86, 0.58, 0.14), 10, 2, 0, 0))
			g_hit.add_theme_stylebox_override("pressed", _make_style(Color(0.92, 0.74, 0.24, 0.24), Color(0.86, 0.58, 0.14), 10, 2, 0, 0))
			var uid_cap: int = uid
			var g_tid_cap: String = g_tid
			g_hit.pressed.connect(func () -> void:
				if _selected_gem_uid == uid_cap and not GemSystem.is_gem_equipped_in_preset(uid_cap, GemSystem.active_preset):
					GemSystem.equip_gem(uid_cap, g_tid_cap)
					AudioManager.play_sfx("upgrade")
				else:
					_selected_gem_uid = uid_cap
					AudioManager.play_sfx("click")
				_open_gem_workshop_modal(false)
			)
			g_stack.add_child(g_hit)
		else:
			var emp_card: PanelContainer = PanelContainer.new()
			emp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			emp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			emp_card.add_theme_stylebox_override("panel", _make_style(Color(0.22, 0.13, 0.07, 0.44), Color(0.44, 0.28, 0.14, 0.55), 10, 1, 8, 8))
			vault_grid.add_child(emp_card)

			var emp_c: CenterContainer = CenterContainer.new()
			emp_card.add_child(emp_c)
			if slot_i == 4 and filtered.is_empty():
				var emp_l: Label = Label.new()
				emp_l.text = "❖"
				_style_outlined_label(emp_l, 22, Color(0.75, 0.62, 0.44, 0.6), 2)
				emp_c.add_child(emp_l)
			else:
				var sk_tr: Control = _make_gem_socket_badge({}, false, 36.0)
				sk_tr.modulate = Color(1.0, 1.0, 1.0, 0.36)
				emp_c.add_child(sk_tr)

	# Bottom Dwarven Starlight Anvil Dock
	var anvil_dock: PanelContainer = PanelContainer.new()
	anvil_dock.custom_minimum_size = Vector2(0.0, 70.0)
	anvil_dock.add_theme_stylebox_override("panel", _make_wood_dock_style(12, 8))
	right_vb.add_child(anvil_dock)

	var anvil_root_vb: VBoxContainer = VBoxContainer.new()
	anvil_root_vb.add_theme_constant_override("separation", 5 if compact_gw else 0)
	anvil_dock.add_child(anvil_root_vb)

	var anvil_hb: HBoxContainer = HBoxContainer.new()
	anvil_hb.add_theme_constant_override("separation", 6 if compact_gw else 10)
	anvil_root_vb.add_child(anvil_hb)

	var anvil_actions_hb: HBoxContainer = anvil_hb
	if compact_gw:
		anvil_actions_hb = HBoxContainer.new()
		anvil_actions_hb.add_theme_constant_override("separation", 5)
		anvil_root_vb.add_child(anvil_actions_hb)

	var anvil_tex: Texture2D = _get_tex("res://assets/ui/kr2_forge_anvil.png")
	if anvil_tex == null:
		anvil_tex = _get_tex("res://assets/sprites/loot/loot_hammer.png")
	if anvil_tex != null and not compact_gw:
		anvil_hb.add_child(_make_icon_rect(anvil_tex, Vector2(52.0, 52.0)))

	var sel_g: Dictionary = GemSystem.get_gem_by_uid(_selected_gem_uid)
	if not sel_g.is_empty():
		var sr: int = clampi(int(sel_g.get("rarity", 0)), 0, 4)
		var st_id: String = str(sel_g.get("tower", "archer"))
		var is_lck: bool = bool(sel_g.get("locked", false))
		var is_eq: bool = GemSystem.is_gem_equipped_in_preset(_selected_gem_uid, GemSystem.active_preset)

		anvil_hb.add_child(_make_gem_socket_badge(sel_g, false, 44.0))

		var sel_info_vb: VBoxContainer = VBoxContainer.new()
		sel_info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		sel_info_vb.add_theme_constant_override("separation", 2)
		anvil_hb.add_child(sel_info_vb)

		var sel_hdr: Label = Label.new()
		sel_hdr.text = "[%s] %s%s" % [
			GemSystem.get_rarity_name(sr),
			I18n.pick(GameData.TOWERS[st_id], "name"),
			"  ·  " + I18n.t("gem_equipped_tag") if is_eq else ""
		]
		sel_hdr.clip_text = true
		sel_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sel_hdr.tooltip_text = sel_hdr.text
		sel_hdr.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_outlined_label(sel_hdr, 12 if compact_gw else 14, GOLD_TEXT, 3)
		sel_info_vb.add_child(sel_hdr)

		var sel_desc: Label = Label.new()
		sel_desc.text = GemSystem.format_gem_desc(sel_g)
		sel_desc.clip_text = true
		sel_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sel_desc.tooltip_text = sel_desc.text
		sel_desc.mouse_filter = Control.MOUSE_FILTER_PASS
		_style_outlined_label(sel_desc, 11 if compact_gw else 13, CREAM_TEXT, 3)
		sel_info_vb.add_child(sel_desc)

		if not is_eq:
			var p_cur: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
			var sl_cur: Array = p_cur.get(st_id, [0, 0])
			var max_sc: int = GemSystem.max_slots_per_tower()
			var tgt_si: int = 0
			for si_p in range(max_sc):
				if int(sl_cur[si_p]) == 0:
					tgt_si = si_p
					break
			var rep_g: Dictionary = GemSystem.get_gem_by_uid(int(sl_cur[tgt_si])) if tgt_si < sl_cur.size() else {}
			var prev_txt: String = I18n.tf("gem_preview_empty_fmt", [tgt_si + 1]) if rep_g.is_empty() else I18n.tf("gem_preview_replace_fmt", [GemSystem.get_rarity_name(int(rep_g.get("rarity", 0))), GemSystem.format_gem_desc(rep_g)])
			var cp_delta: int = GemSystem.preview_equip_cp_delta(_selected_gem_uid, st_id, tgt_si)
			if cp_delta != 0:
				prev_txt += " (%s%d CP)" % ["+" if cp_delta > 0 else "", cp_delta]
			var prev_col: Color = Color(0.52, 0.96, 0.62) if (rep_g.is_empty() or cp_delta > 0) else (Color(1.0, 0.56, 0.46) if cp_delta < 0 else Color(1.0, 0.86, 0.44))
			var sel_af: String = str(sel_g.get("affix", ""))
			if GemSystem.BONUS_CAPS.has(sel_af):
				var cur_r: float = float(cap_status.get(sel_af, {}).get("raw", 0.0))
				var rep_v: float = float(rep_g.get("val", 0.0)) if (not rep_g.is_empty() and str(rep_g.get("affix", "")) == sel_af) else 0.0
				var proj_v: float = cur_r + float(sel_g.get("val", 0.0)) - rep_v
				var cap_v: float = float(GemSystem.BONUS_CAPS[sel_af])
				if proj_v > cap_v + 0.0005:
					var sel_af_meta: Dictionary = GemSystem.get_affix_meta(sel_af)
					if bool(sel_af_meta.get("flat", false)):
						var waste_flat: int = maxi(1, int(round(proj_v - cap_v)))
						prev_txt += "  " + I18n.tf("gem_preview_cap_flat_warn_fmt", [waste_flat])
					else:
						var waste_pct: int = maxi(1, int(round((proj_v - cap_v) * 100.0)))
						prev_txt += "  " + I18n.tf("gem_preview_cap_warn_fmt", [waste_pct])
					prev_col = Color(1.0, 0.62, 0.24)
			var prev_l: Label = Label.new()
			prev_l.text = prev_txt
			prev_l.tooltip_text = prev_txt
			prev_l.mouse_filter = Control.MOUSE_FILTER_PASS
			prev_l.clip_text = true
			prev_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_style_outlined_label(prev_l, 11, prev_col, 2)
			sel_info_vb.add_child(prev_l)

		var anv_h: float = 48.0
		var anv_fs: int = 11 if compact_gw else 12
		if is_eq:
			var ueq_b: Button = _make_btn(I18n.t("unequip_btn"), Vector2(0.0 if compact_gw else 80.0, anv_h), Color(0.42, 0.28, 0.16), anv_fs)
			ueq_b.clip_text = true
			ueq_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ueq_b.tooltip_text = ueq_b.text
			if compact_gw:
				ueq_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ueq_b.pressed.connect(func () -> void:
				var p_dict: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
				var t_slots: Array = p_dict.get(st_id, [0, 0])
				for s_idx in range(t_slots.size()):
					if int(t_slots[s_idx]) == _selected_gem_uid:
						GemSystem.unequip_slot(st_id, s_idx)
				AudioManager.play_sfx("click")
				_open_gem_workshop_modal(false)
			)
			anvil_actions_hb.add_child(ueq_b)
		else:
			var eq_b: Button = _make_btn(I18n.t("gem_equip_btn"), Vector2(0.0 if compact_gw else 82.0, anv_h), Color(0.20, 0.56, 0.28), anv_fs)
			eq_b.clip_text = true
			eq_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			eq_b.tooltip_text = eq_b.text
			if compact_gw:
				eq_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eq_b.pressed.connect(func () -> void:
				GemSystem.equip_gem(_selected_gem_uid, st_id)
				AudioManager.play_sfx("upgrade")
				_open_gem_workshop_modal(false)
			)
			anvil_actions_hb.add_child(eq_b)

		var lb: Button = _make_btn(I18n.t("unlock_btn" if is_lck else "lock_btn"), Vector2(0.0 if compact_gw else 90.0, anv_h), Color(0.62, 0.42, 0.12), anv_fs)
		lb.clip_text = true
		lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lb.tooltip_text = lb.text
		if compact_gw:
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			GemSystem.toggle_lock(_selected_gem_uid)
			_open_gem_workshop_modal(false)
		)
		anvil_actions_hb.add_child(lb)

		var rf_g: Dictionary = GemSystem.get_gem_by_uid(_selected_gem_uid)
		var rf_rarity: int = int(rf_g.get("rarity", 0))
		var rf_cost: int = GemSystem.get_reforge_cost(rf_rarity)
		var rf_b: Button = _make_btn("%s (%d★)" % [I18n.t("reforge_gem"), rf_cost], Vector2(0.0 if compact_gw else 134.0, anv_h), Color(0.22, 0.46, 0.74), anv_fs)
		rf_b.clip_text = true
		rf_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if compact_gw:
			rf_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rf_b.disabled = is_lck or GameData.stardust < rf_cost
		if is_lck:
			rf_b.tooltip_text = I18n.t("gem_reforge_locked_tip")
		elif GameData.stardust < rf_cost:
			rf_b.tooltip_text = I18n.tf("shortfall_dust_fmt", [rf_cost - GameData.stardust])
		else:
			rf_b.tooltip_text = I18n.t("gem_reforge_tip")
		rf_b.pressed.connect(func () -> void:
			if GemSystem.reforge_gem(_selected_gem_uid):
				AudioManager.play_gem_reforge_sfx(rf_rarity)
				_open_gem_workshop_modal(false)
		)
		anvil_actions_hb.add_child(rf_b)
		if not is_lck and not is_eq:
			var sv_dust: int = GemSystem.get_salvage_value(rf_rarity)
			var salv_btn: Button = _make_btn(I18n.tf("gem_salvage_fmt", [sv_dust]), Vector2(0.0 if compact_gw else 104.0, anv_h), Color(0.56, 0.22, 0.16), anv_fs)
			salv_btn.clip_text = true
			salv_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			salv_btn.tooltip_text = salv_btn.text
			if compact_gw:
				salv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			salv_btn.pressed.connect(func () -> void:
				var gained_d: int = GemSystem.salvage_gem(_selected_gem_uid)
				if gained_d > 0:
					_selected_gem_uid = 0
					AudioManager.play_sfx("sell")
					_show_toast(I18n.tf("gem_salvaged_toast_fmt", [gained_d]), GOLD_TEXT)
					_open_gem_workshop_modal(false)
			)
			anvil_actions_hb.add_child(salv_btn)
	else:
		var tip_vb: VBoxContainer = VBoxContainer.new()
		tip_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		anvil_hb.add_child(tip_vb)

		var anv_t: Label = Label.new()
		anv_t.text = I18n.t("forge_anvil_title")
		_style_outlined_label(anv_t, 14, GOLD_TEXT, 3)
		tip_vb.add_child(anv_t)

		var anv_d: Label = Label.new()
		anv_d.text = I18n.t("gem_vault_empty" if filtered.is_empty() else "forge_select_tip")
		_style_outlined_label(anv_d, 12, CREAM_TEXT, 2)
		tip_vb.add_child(anv_d)

# =============================================================================
# 2. 宝箱开箱展示 (_open_gacha_result_modal, 980x560) — Royal Treasure Reveal Stage
# =============================================================================
func _open_gacha_result_modal(items: Array[Dictionary], is_gold_pull: bool = true) -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("gacha_reveal_title"), Vector2(980.0, 560.0), false)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	hdr.add_child(_make_res_chip("res://assets/ui/chest_silver.png", "🗝", str(GameData.silver_keys), Color(0.92, 0.95, 1.0)))
	hdr.add_child(_make_res_chip("res://assets/ui/chest_gold.png", "🗝", str(GameData.gold_keys), Color(1.0, 0.84, 0.34)))

	var r_pill_bg: Array[Color] = [
		Color(0.34, 0.32, 0.30, 0.90),
		Color(0.14, 0.38, 0.68, 0.92),
		Color(0.46, 0.18, 0.68, 0.92),
		Color(0.76, 0.44, 0.08, 0.94),
		Color(0.80, 0.16, 0.20, 0.96)
	]
	var r_text_cols: Array[Color] = [INK_DARK, INK_BLUE, INK_PURPLE, Color(0.68, 0.34, 0.04), INK_RED]

	var compact_g: bool = get_viewport_rect().size.y < 480.0
	var gacha_sc: ScrollContainer = ScrollContainer.new()
	gacha_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gacha_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gacha_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(gacha_sc)

	if items.size() <= 1:
		# Single-Pull Centered Grand Showcase Stage
		var stage_c: CenterContainer = CenterContainer.new()
		stage_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gacha_sc.add_child(stage_c)

		var showcase_hb: HBoxContainer = HBoxContainer.new()
		showcase_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		showcase_hb.add_theme_constant_override("separation", 14 if compact_g else 26)
		stage_c.add_child(showcase_hb)

		var open_tex: Texture2D = _get_tex("res://assets/ui/chest_open.png")
		if open_tex != null:
			var left_ch: CenterContainer = CenterContainer.new()
			var ch_sz: float = 64.0 if compact_g else 96.0
			left_ch.add_child(_make_icon_rect(open_tex, Vector2(ch_sz, ch_sz)))
			showcase_hb.add_child(left_ch)

		if not items.is_empty():
			var g1: Dictionary = items[0]
			var r1: int = clampi(int(g1.get("rarity", 0)), 0, 4)
			var t1: String = str(g1.get("tower", "archer"))
			var gcol1: Color = GemSystem.RARITY_COLORS[r1]

			var ped: PanelContainer = PanelContainer.new()
			ped.custom_minimum_size = Vector2(280.0, 178.0) if compact_g else Vector2(330.0, 336.0)
			ped.add_theme_stylebox_override("panel", _make_parchment_style(r1 >= 2, 12 if compact_g else 20, 8 if compact_g else 16))
			showcase_hb.add_child(ped)

			var pvb: VBoxContainer = VBoxContainer.new()
			pvb.alignment = BoxContainer.ALIGNMENT_CENTER
			pvb.add_theme_constant_override("separation", 4 if compact_g else 10)
			ped.add_child(pvb)

			var rp1: PanelContainer = PanelContainer.new()
			rp1.add_theme_stylebox_override("panel", _make_style(r_pill_bg[r1], gcol1, 8, 2, 10 if compact_g else 14, 3 if compact_g else 4))
			pvb.add_child(rp1)

			var rl1: Label = Label.new()
			rl1.text = "✦ %s ✦" % GemSystem.get_rarity_name(r1)
			rl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_outlined_label(rl1, 13 if compact_g else 16, GOLD_TEXT if r1 >= 3 else CREAM_TEXT, 3)
			rp1.add_child(rl1)

			var glow_c: CenterContainer = CenterContainer.new()
			pvb.add_child(glow_c)

			var gd_sz: float = 64.0 if compact_g else 96.0
			var glow_disc: PanelContainer = PanelContainer.new()
			glow_disc.custom_minimum_size = Vector2(gd_sz, gd_sz)
			glow_disc.add_theme_stylebox_override("panel", _make_style(Color(gcol1.r, gcol1.g, gcol1.b, 0.28), gcol1, int(gd_sz * 0.5), 2, 6 if compact_g else 12, 6 if compact_g else 12))
			glow_c.add_child(glow_disc)
			if r1 >= 3:
				var g1_tw: Tween = glow_disc.create_tween().set_loops()
				g1_tw.tween_property(glow_disc, "modulate", Color(1.22, 1.18, 1.05), 0.75).set_trans(Tween.TRANS_SINE)
				g1_tw.tween_property(glow_disc, "modulate", Color.WHITE, 0.75).set_trans(Tween.TRANS_SINE)

			var gt1: Texture2D = _get_gem_tex(r1)
			if gt1 != null:
				var gic: CenterContainer = CenterContainer.new()
				var gi_sz: float = 50.0 if compact_g else 72.0
				gic.add_child(_make_icon_rect(gt1, Vector2(gi_sz, gi_sz)))
				glow_disc.add_child(gic)

			var tw_row1: HBoxContainer = HBoxContainer.new()
			tw_row1.alignment = BoxContainer.ALIGNMENT_CENTER
			tw_row1.add_theme_constant_override("separation", 8)
			pvb.add_child(tw_row1)

			var tw_ico1: Texture2D = _get_tex(str(GameData.TOWERS[t1]["sprite"]))
			if tw_ico1 != null:
				tw_row1.add_child(_make_icon_rect(tw_ico1, Vector2(22.0, 24.0) if compact_g else Vector2(32.0, 36.0)))

			var tnl1: Label = Label.new()
			tnl1.text = I18n.pick(GameData.TOWERS[t1], "name")
			tnl1.add_theme_font_size_override("font_size", 13 if compact_g else 17)
			tnl1.add_theme_color_override("font_color", INK_DARK)
			tw_row1.add_child(tnl1)

			var af_box1: PanelContainer = PanelContainer.new()
			af_box1.add_theme_stylebox_override("panel", _make_style(Color(0.86, 0.77, 0.58, 0.62), Color(0.60, 0.42, 0.18), 8, 1, 8 if compact_g else 12, 4 if compact_g else 8))
			pvb.add_child(af_box1)

			var afl1: Label = Label.new()
			afl1.text = GemSystem.format_gem_desc(g1)
			afl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			afl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			afl1.add_theme_font_size_override("font_size", 12 if compact_g else 16)
			afl1.add_theme_color_override("font_color", r_text_cols[r1])
			af_box1.add_child(afl1)
	else:
		# 10-Pull Rarity Tally Summary Pill + 5x2 Grid of Vertical Parchment Gem Pedestal Cards
		var r_counts: Array[int] = [0, 0, 0, 0, 0]
		for g_cnt in items:
			r_counts[clampi(int(g_cnt.get("rarity", 0)), 0, 4)] += 1
		var tally_parts: PackedStringArray = PackedStringArray()
		for ri_t in range(4, -1, -1):
			if r_counts[ri_t] > 0:
				tally_parts.append("%s ×%d" % [GemSystem.get_rarity_name(ri_t), r_counts[ri_t]])
		var g10_vb: VBoxContainer = VBoxContainer.new()
		g10_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g10_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		g10_vb.add_theme_constant_override("separation", 5 if compact_g else 8)
		gacha_sc.add_child(g10_vb)
		if not tally_parts.is_empty():
			var tally_pill: PanelContainer = PanelContainer.new()
			tally_pill.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.14, 0.07, 0.90), GOLD_TRIM, 8, 1, 10, 3))
			g10_vb.add_child(tally_pill)
			var tally_l: Label = Label.new()
			tally_l.text = I18n.tf("gacha_rarity_tally_fmt", ["  ·  ".join(tally_parts)])
			tally_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tally_l.clip_text = true
			tally_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_style_outlined_label(tally_l, 11 if compact_g else 13, GOLD_TEXT, 2)
			tally_pill.add_child(tally_l)
		var grid: GridContainer = GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6 if compact_g else 10)
		grid.add_theme_constant_override("v_separation", 6 if compact_g else 10)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		g10_vb.add_child(grid)

		for g in items:
			var r: int = clampi(int(g.get("rarity", 0)), 0, 4)
			var t_id: String = str(g.get("tower", "archer"))
			var gcol: Color = GemSystem.RARITY_COLORS[r]

			var ped_card: PanelContainer = PanelContainer.new()
			ped_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ped_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			ped_card.mouse_filter = Control.MOUSE_FILTER_PASS
			ped_card.tooltip_text = "[%s] %s\n%s" % [GemSystem.get_rarity_name(r), I18n.pick(GameData.TOWERS[t_id], "name"), GemSystem.format_gem_desc(g)]
			ped_card.add_theme_stylebox_override("panel", _make_parchment_style(r >= 2, 10, 8))
			grid.add_child(ped_card)

			var cvb: VBoxContainer = VBoxContainer.new()
			cvb.alignment = BoxContainer.ALIGNMENT_CENTER
			cvb.add_theme_constant_override("separation", 5)
			ped_card.add_child(cvb)

			var r_pill: PanelContainer = PanelContainer.new()
			r_pill.add_theme_stylebox_override("panel", _make_style(r_pill_bg[r], gcol, 6, 1, 6, 2))
			cvb.add_child(r_pill)

			var r_lbl: Label = Label.new()
			r_lbl.text = GemSystem.get_rarity_name(r)
			r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_outlined_label(r_lbl, 12, GOLD_TEXT if r >= 3 else CREAM_TEXT, 2)
			r_pill.add_child(r_lbl)

			var g_center: CenterContainer = CenterContainer.new()
			cvb.add_child(g_center)

			var d10_sz: float = 44.0 if compact_g else 68.0
			var disc: PanelContainer = PanelContainer.new()
			disc.custom_minimum_size = Vector2(d10_sz, d10_sz)
			disc.add_theme_stylebox_override("panel", _make_style(Color(gcol.r, gcol.g, gcol.b, 0.26), gcol, int(d10_sz * 0.5), 2, 4 if compact_g else 6, 4 if compact_g else 6))
			g_center.add_child(disc)
			if r >= 3:
				var d_tw: Tween = disc.create_tween().set_loops()
				d_tw.tween_property(disc, "modulate", Color(1.22, 1.18, 1.05), 0.75).set_trans(Tween.TRANS_SINE)
				d_tw.tween_property(disc, "modulate", Color.WHITE, 0.75).set_trans(Tween.TRANS_SINE)

			var g_tex: Texture2D = _get_gem_tex(r)
			if g_tex != null:
				var gc_in: CenterContainer = CenterContainer.new()
				var gt10_sz: float = 36.0 if compact_g else 56.0
				gc_in.add_child(_make_icon_rect(g_tex, Vector2(gt10_sz, gt10_sz)))
				disc.add_child(gc_in)

			var tw_hb: HBoxContainer = HBoxContainer.new()
			tw_hb.alignment = BoxContainer.ALIGNMENT_CENTER
			tw_hb.add_theme_constant_override("separation", 4)
			cvb.add_child(tw_hb)

			var t_tex: Texture2D = _get_tex(str(GameData.TOWERS[t_id]["sprite"]))
			if t_tex != null:
				tw_hb.add_child(_make_icon_rect(t_tex, Vector2(16.0, 18.0) if compact_g else Vector2(20.0, 22.0)))

			var tnl: Label = Label.new()
			tnl.text = I18n.pick(GameData.TOWERS[t_id], "name")
			tnl.clip_text = true
			tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tnl.add_theme_font_size_override("font_size", 10 if compact_g else 12)
			tnl.add_theme_color_override("font_color", INK_DARK)
			tw_hb.add_child(tnl)

			var afl: Label = Label.new()
			afl.text = GemSystem.format_gem_desc(g)
			afl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			afl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			afl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			afl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			afl.add_theme_font_size_override("font_size", 10 if compact_g else 12)
			afl.add_theme_color_override("font_color", r_text_cols[r])
			cvb.add_child(afl)

	# Bottom Action Bar
	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hb.add_theme_constant_override("separation", 16)
	vb.add_child(bot_hb)

	var g_btn_h: float = 48.0 if compact_g else 52.0
	var ok_b: Button = _make_btn(I18n.t("gacha_collect"), Vector2(180.0 if compact_g else 210.0, g_btn_h), Color(0.22, 0.58, 0.28), 14 if compact_g else 16)
	ok_b.clip_text = true
	ok_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ok_b.tooltip_text = I18n.t("gacha_collect")
	ok_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		if not items.is_empty():
			var best_g: Dictionary = items[0]
			for gi_b in items:
				if int(gi_b.get("rarity", 0)) > int(best_g.get("rarity", 0)):
					best_g = gi_b
			_selected_gem_uid = int(best_g.get("uid", _selected_gem_uid))
		_open_gem_workshop_modal(false)
	)
	bot_hb.add_child(ok_b)

	if items.size() == 1:
		if is_gold_pull and GameData.gold_keys >= 1:
			var ag1_b: Button = _make_btn(I18n.t("gacha_again_1"), Vector2(170.0 if compact_g else 190.0, g_btn_h), Color(0.62, 0.42, 0.12), 13 if compact_g else 15, _get_tex("res://assets/ui/chest_gold.png"))
			ag1_b.clip_text = true
			ag1_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ag1_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [I18n.t("gacha_again_1"), GameData.gold_keys, 1])
			ag1_b.pressed.connect(func () -> void:
				if GameData.gold_keys > 0:
					GameData.gold_keys -= 1
					var res: Array[Dictionary] = GemSystem.open_chest(true, 1)
					AudioManager.play_sfx("chest_open")
					_open_gacha_result_modal(res, true)
			)
			bot_hb.add_child(ag1_b)
		elif (not is_gold_pull) and GameData.silver_keys >= 1:
			var ags_b: Button = _make_btn(I18n.t("gacha_again_1"), Vector2(170.0 if compact_g else 190.0, g_btn_h), Color(0.22, 0.46, 0.72), 13 if compact_g else 15, _get_tex("res://assets/ui/chest_silver.png"))
			ags_b.clip_text = true
			ags_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ags_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [I18n.t("gacha_again_1"), GameData.silver_keys, 1])
			ags_b.pressed.connect(func () -> void:
				if GameData.silver_keys > 0:
					GameData.silver_keys -= 1
					var res: Array[Dictionary] = GemSystem.open_chest(false, 1)
					AudioManager.play_sfx("chest_open")
					_open_gacha_result_modal(res, false)
			)
			bot_hb.add_child(ags_b)

	if GameData.gold_keys >= 10:
		var ag10_b: Button = _make_btn(I18n.t("gacha_again_10"), Vector2(190.0 if compact_g else 220.0, g_btn_h), Color(0.68, 0.22, 0.18), 14 if compact_g else 16, _get_tex("res://assets/ui/chest_gold.png"))
		ag10_b.clip_text = true
		ag10_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ag10_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [I18n.t("gacha_again_10"), GameData.gold_keys, 10])
		ag10_b.pressed.connect(func () -> void:
			if GameData.gold_keys >= 10:
				GameData.gold_keys -= 10
				var res: Array[Dictionary] = GemSystem.open_chest(true, 10)
				AudioManager.play_sfx("gacha_legend")
				_open_gacha_result_modal(res, true)
		)
		bot_hb.add_child(ag10_b)

# =============================================================================
# 3. 统帅神殿 (_open_shrine_modal, 1140x640) — 4 Bespoke Storybook Pages
# =============================================================================
func _open_shrine_modal(animate: bool = true) -> void:
	if animate:
		_codex_scroll_y = 0
		_honor_scroll_y = 0
	var vb: VBoxContainer = _create_modal_card(I18n.t("shrine_btn"), Vector2(1140.0, 640.0), true, animate)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	hdr.add_child(_make_res_chip("res://assets/sprites/loot/loot_rune.png", "◈", str(GameData.souls), Color(0.86, 0.78, 1.0)))
	hdr.add_child(_make_res_chip("res://assets/ui/kr2_star_full.png", "★", str(GameData.stardust), GOLD_TEXT))
	hdr.add_child(_make_res_chip("res://assets/ui/chest_gold.png", "🗝", str(GameData.gold_keys), Color(1.0, 0.84, 0.34)))
	_add_close_header_btn(vb)

	var ready_codex: int = 0
	for eid in GameData.ENEMIES.keys():
		if bool(GameData.codex_seen.get(eid, false)) and not bool(GameData.codex_claimed.get(eid, false)):
			ready_codex += 1
	var ready_ach: int = 0
	for am in GameData.ACHIEVEMENTS:
		var aid_chk: String = str(am["id"])
		if GameData.is_achievement_unlocked(aid_chk) and not bool(GameData.ach_claimed.get(aid_chk, false)):
			ready_ach += 1

	var vp_sh: Vector2 = get_viewport().get_visible_rect().size
	var compact_sh: bool = vp_sh.y < 480.0 or vp_sh.x < 960.0
	var tabs_hb: HBoxContainer = HBoxContainer.new()
	tabs_hb.add_theme_constant_override("separation", 6 if compact_sh else 10)
	vb.add_child(tabs_hb)

	var tab_keys: Array[String] = ["tab_heroes", "tab_talents", "tab_codex", "tab_ach"]
	var tab_icons: Array[String] = [
		"res://assets/sprites/heroes/hero_blademaster.png",
		"res://assets/ui/kr2_talent_atk.png",
		"res://assets/ui/kr2_mutator_skull.png",
		"res://assets/ui/kr2_medal_gold.png"
	]
	var ready_heroes: int = 0
	for h_k_s in GameData.HEROES.keys():
		var h_st_s: int = int(GameData.hero_stars.get(h_k_s, 1))
		if h_st_s < 5 and GameData.souls >= 60 * h_st_s:
			ready_heroes += 1
	var ready_talents: int = 0
	for t_m_s in GameData.TALENTS:
		var t_id_s: String = str(t_m_s["id"])
		var t_lv_s: int = GameData.get_talent_level(t_id_s)
		var t_cost_s: int = int(t_m_s["base_cost"]) + t_lv_s * int(t_m_s["step_cost"])
		if t_lv_s < int(t_m_s.get("max", 10)) and GameData.souls >= t_cost_s:
			ready_talents += 1
	var tab_badges: Array[int] = [0, ready_talents, ready_codex, ready_ach]

	for ti in range(4):
		var t_txt: String = I18n.t(tab_keys[ti])
		if tab_badges[ti] > 0:
			t_txt += " (%d)" % tab_badges[ti]
		var tb: Button = _make_btn(
			t_txt,
			Vector2(0.0, 48.0) if compact_sh else Vector2(180.0, 48.0),
			Color(0.22, 0.56, 0.28) if _shrine_tab == ti else Color(0.36, 0.24, 0.14),
			13 if compact_sh else 15,
			_get_tex(tab_icons[ti])
		)
		tb.clip_text = true
		tb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tb.tooltip_text = t_txt
		if tab_keys[ti] == "tab_heroes":
			tb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if ready_heroes > 0:
				var hb_dot: Label = Label.new()
				hb_dot.text = "%d" % ready_heroes
				hb_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				hb_dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				hb_dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
				hb_dot.offset_left = -22.0
				hb_dot.offset_right = -4.0
				hb_dot.offset_top = 4.0
				hb_dot.offset_bottom = 22.0
				hb_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hb_dot.add_theme_font_size_override("font_size", 11)
				hb_dot.add_theme_color_override("font_color", Color.WHITE)
				hb_dot.add_theme_stylebox_override("normal", _make_style(CORAL_RED, GOLD_TRIM, 9, 1, 2, 0))
				tb.add_child(hb_dot)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t_cap: int = ti
		tb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			_shrine_tab = t_cap
			_open_shrine_modal(false)
		)
		tabs_hb.add_child(tb)

	if _shrine_tab == 0:
		_build_shrine_heroes_tab(vb)
	elif _shrine_tab == 1:
		_build_shrine_talents_tab(vb)
	elif _shrine_tab == 2:
		_build_shrine_codex_tab(vb, ready_codex)
	else:
		_build_shrine_honor_tab(vb, ready_ach)

func _build_shrine_heroes_tab(vb: VBoxContainer) -> void:
	var vp_sh: Vector2 = get_viewport_rect().size
	var compact_sh: bool = vp_sh.x < 960.0 or vp_sh.y < 460.0
	var h_scroll: ScrollContainer = ScrollContainer.new()
	h_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(h_scroll)

	var h_hb: HBoxContainer = HBoxContainer.new()
	h_hb.add_theme_constant_override("separation", 6 if compact_sh else 12)
	h_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h_scroll.add_child(h_hb)

	for hid in ["blademaster", "archmage", "shadow_hunter"]:
		var hm: Dictionary = GameData.HEROES[hid]
		var star: int = clampi(int(GameData.hero_stars.get(hid, 1)), 1, 5)
		var dep: bool = (GameData.selected_hero == hid)
		var star_mul: float = 1.0 + float(star - 1) * 0.22

		var p_card: PanelContainer = PanelContainer.new()
		p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p_card.add_theme_stylebox_override("panel", _make_parchment_style(dep, 8 if compact_sh else 14, 6 if compact_sh else 10))
		h_hb.add_child(p_card)

		var hvb: VBoxContainer = VBoxContainer.new()
		hvb.add_theme_constant_override("separation", 4 if compact_sh else 6)
		p_card.add_child(hvb)

		# Top Showcase Stage: 112x112 Framed Portrait + 58x58 Combat Sprite + Wax Seal Stamp
		var stage_hb: HBoxContainer = HBoxContainer.new()
		stage_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		stage_hb.add_theme_constant_override("separation", 6 if compact_sh else 10)
		hvb.add_child(stage_hb)

		var frame_box: Control = Control.new()
		var f_dim: float = 72.0 if compact_sh else 112.0
		var f_sc: float = f_dim / 112.0
		frame_box.custom_minimum_size = Vector2(f_dim, f_dim)
		stage_hb.add_child(frame_box)

		var well: ColorRect = ColorRect.new()
		well.position = Vector2(12.0, 12.0) * f_sc
		well.size = Vector2(88.0, 86.0) * f_sc
		well.color = Color(0.11, 0.07, 0.04, 0.96)
		frame_box.add_child(well)

		var ptex: Texture2D = _get_tex(str(hm["portrait"]))
		if ptex != null:
			var ptr: TextureRect = _make_icon_rect(ptex, Vector2(86.0, 84.0) * f_sc)
			ptr.position = Vector2(13.0, 13.0) * f_sc
			frame_box.add_child(ptr)

		var ftex: Texture2D = _get_tex("res://assets/ui/kr_hero_frame.png")
		if ftex != null:
			frame_box.add_child(_make_icon_rect(ftex, Vector2(f_dim, f_dim)))

		var side_vb: VBoxContainer = VBoxContainer.new()
		side_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		side_vb.add_theme_constant_override("separation", 4)
		stage_hb.add_child(side_vb)

		if dep:
			var seal_tex: Texture2D = _get_tex("res://assets/ui/kr2_wax_seal_green.png")
			var seal_hb: HBoxContainer = HBoxContainer.new()
			seal_hb.alignment = BoxContainer.ALIGNMENT_CENTER
			seal_hb.add_theme_constant_override("separation", 4)
			side_vb.add_child(seal_hb)
			if seal_tex != null:
				seal_hb.add_child(_make_icon_rect(seal_tex, Vector2(24.0, 24.0) if compact_sh else Vector2(38.0, 38.0)))
			var dep_l: Label = Label.new()
			dep_l.text = I18n.t("deploy_stamp")
			dep_l.add_theme_font_size_override("font_size", 11 if compact_sh else 13)
			dep_l.add_theme_color_override("font_color", INK_GREEN)
			if compact_sh:
				dep_l.clip_text = true
				dep_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			seal_hb.add_child(dep_l)

		var anim_ped: PanelContainer = PanelContainer.new()
		anim_ped.add_theme_stylebox_override("panel", _make_style(Color(0.20, 0.13, 0.07, 0.86), Color(0.72, 0.52, 0.22), 10, 2, 6, 4))
		side_vb.add_child(anim_ped)

		var anim_tex: Texture2D = _get_strip_icon(str(hm["anim"]))
		if anim_tex != null:
			anim_ped.add_child(_make_icon_rect(anim_tex, Vector2(40.0, 40.0) if compact_sh else Vector2(56.0, 56.0)))

		# Row of 5 Painted 3D Stars (24x24)
		var stars_c: CenterContainer = CenterContainer.new()
		var act_star_a: int = int(GameData.hero_stars.get(GameData.selected_hero, 1))
		var bench_stars_a: int = 0
		for _bh_k in GameData.HEROES.keys():
			if str(_bh_k) != GameData.selected_hero:
				bench_stars_a += maxi(0, int(GameData.hero_stars.get(_bh_k, 1)) - 1)
		var bench_pct_a: float = minf(28.0, float(bench_stars_a) * 3.5)
		var bench_pct_s: String = ("%.1f" % bench_pct_a) if fmod(bench_pct_a, 1.0) > 0.05 else ("%d" % int(round(bench_pct_a)))
		stars_c.mouse_filter = Control.MOUSE_FILTER_PASS
		stars_c.tooltip_text = I18n.tf("hero_star_aura_tip_fmt", [(act_star_a - 1) * 8, bench_pct_s])
		stars_c.add_child(_make_star_row(star, 5, 16.0 if compact_sh else 24.0, 3 if compact_sh else 4))
		hvb.add_child(stars_c)

		# Hero Name & Class Role Pill
		var nl: Label = Label.new()
		nl.text = I18n.pick(hm, "name")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.mouse_filter = Control.MOUSE_FILTER_PASS
		nl.tooltip_text = nl.text
		nl.add_theme_font_size_override("font_size", 15 if compact_sh else 18)
		nl.add_theme_color_override("font_color", INK_DARK)
		hvb.add_child(nl)

		var role_pill: PanelContainer = PanelContainer.new()
		role_pill.add_theme_stylebox_override("panel", _make_style(Color(0.84, 0.74, 0.54, 0.62), Color(0.58, 0.40, 0.18), 8, 1, 8, 3))
		hvb.add_child(role_pill)

		var rl: Label = Label.new()
		rl.text = I18n.pick(hm, "role")
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.clip_text = true
		rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rl.mouse_filter = Control.MOUSE_FILTER_PASS
		rl.tooltip_text = rl.text
		rl.add_theme_font_size_override("font_size", 11 if compact_sh else 12)
		rl.add_theme_color_override("font_color", INK_PURPLE)
		role_pill.add_child(rl)

		# Visual Stat Bars scaled with star_mul = 1 + (star - 1) * 0.22
		var scaled_dmg: int = int(round(float(hm["dmg"]) * star_mul))
		var scaled_aps: float = (1.0 / maxf(0.1, float(hm["rate"]))) * (1.0 + float(star - 1) * 0.10)
		var scaled_rng: int = int(round(float(hm["range"]) * (1.0 + float(star - 1) * 0.06)))
		var nxt_dmg: int = int(round(float(hm["dmg"]) * (1.0 + float(star) * 0.22)))
		var nxt_aps: float = (1.0 / maxf(0.1, float(hm["rate"]))) * (1.0 + float(star) * 0.10)
		var nxt_rng: int = int(round(float(hm["range"]) * (1.0 + float(star) * 0.06)))

		var stat_specs: Array = [
			[I18n.t("hero_stat_atk"), ("%d→%d" % [scaled_dmg, nxt_dmg]) if star < 5 else str(scaled_dmg), clampf(float(scaled_dmg) / 115.0 * 100.0, 12.0, 100.0), Color(0.86, 0.28, 0.20)],
			[I18n.t("hero_stat_spd"), ("%.2f→%.2f/s" % [scaled_aps, nxt_aps]) if star < 5 else ("%.2f/s" % scaled_aps), clampf(scaled_aps / 3.2 * 100.0, 12.0, 100.0), Color(0.24, 0.68, 0.34)],
			[I18n.t("hero_stat_rng"), ("%d→%d" % [scaled_rng, nxt_rng]) if star < 5 else str(scaled_rng), clampf(float(scaled_rng) / 310.0 * 100.0, 12.0, 100.0), Color(0.24, 0.56, 0.88)]
		]
		var bars_vb: VBoxContainer = VBoxContainer.new()
		bars_vb.add_theme_constant_override("separation", 4)
		hvb.add_child(bars_vb)

		for sp in stat_specs:
			var s_row: HBoxContainer = HBoxContainer.new()
			s_row.add_theme_constant_override("separation", 6)
			bars_vb.add_child(s_row)

			var skl: Label = Label.new()
			skl.text = str(sp[0])
			skl.custom_minimum_size = Vector2(54.0 if compact_sh else 74.0, 0.0)
			skl.clip_text = true
			skl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			skl.mouse_filter = Control.MOUSE_FILTER_PASS
			skl.tooltip_text = "%s: %s" % [str(sp[0]), str(sp[1])]
			skl.add_theme_font_size_override("font_size", 11 if compact_sh else 12)
			skl.add_theme_color_override("font_color", INK_MID)
			s_row.add_child(skl)

			var b_ctrl: Control = Control.new()
			b_ctrl.custom_minimum_size = Vector2(0.0, 18.0)
			b_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s_row.add_child(b_ctrl)

			var pb: ProgressBar = ProgressBar.new()
			pb.set_anchors_preset(Control.PRESET_FULL_RECT)
			pb.max_value = 100.0
			pb.value = float(sp[2])
			pb.show_percentage = false
			var fcol: Color = sp[3]
			pb.add_theme_stylebox_override("background", _make_style(Color(0.24, 0.15, 0.08, 0.88), Color(0.42, 0.26, 0.12), 5, 1, 0, 0))
			pb.add_theme_stylebox_override("fill", _make_style(fcol.darkened(0.18), fcol.lightened(0.22), 5, 1, 0, 0))
			b_ctrl.add_child(pb)

			var svl: Label = Label.new()
			svl.set_anchors_preset(Control.PRESET_FULL_RECT)
			svl.offset_right = -6.0
			svl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			svl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			svl.text = str(sp[1])
			_style_outlined_label(svl, 11, Color.WHITE, 2)
			b_ctrl.add_child(svl)

		# Ultimate Skill Parchment Inset
		var ult_box: PanelContainer = PanelContainer.new()
		ult_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ult_box.add_theme_stylebox_override("panel", _make_style(Color(0.86, 0.76, 0.56, 0.56), Color(0.62, 0.42, 0.18), 8, 1, 10, 6))
		hvb.add_child(ult_box)

		var uvb: VBoxContainer = VBoxContainer.new()
		uvb.add_theme_constant_override("separation", 2)
		ult_box.add_child(uvb)

		var utl: Label = Label.new()
		utl.text = "⚡ " + I18n.pick(hm, "ult_name")
		utl.add_theme_font_size_override("font_size", 13)
		utl.add_theme_color_override("font_color", INK_RED)
		uvb.add_child(utl)

		var udl: Label = Label.new()
		udl.text = I18n.t("ult_desc_" + hid)
		udl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		udl.add_theme_font_size_override("font_size", 11)
		udl.add_theme_color_override("font_color", INK_DARK)
		uvb.add_child(udl)

		# Bottom Side-by-Side Deploy + Star-Up Buttons
		var btn_hb: HBoxContainer = HBoxContainer.new()
		btn_hb.add_theme_constant_override("separation", 5 if compact_sh else 8)
		hvb.add_child(btn_hb)

		var db: Button = _make_btn(
			I18n.t("deploy_hero" if dep else "select_hero"),
			Vector2(0.0, 48.0) if compact_sh else Vector2(118.0, 48.0),
			Color(0.22, 0.56, 0.28) if dep else Color(0.22, 0.46, 0.72),
			11 if compact_sh else 14
		)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.tooltip_text = db.text
		if compact_sh:
			db.clip_text = true
			db.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var hid_c: String = hid
		db.pressed.connect(func () -> void:
			GameData.selected_hero = hid_c
			GameData.save_data()
			AudioManager.play_hero_voice(hid_c)
			_open_shrine_modal(false)
		)
		btn_hb.add_child(db)

		var up_cost: int = 60 * star
		var can_star_up: bool = star < 5 and GameData.souls >= up_cost
		var sb_txt: String = I18n.t("hero_max_star") if star >= 5 else (("%s%s (%d◈)" % ["▲ " if can_star_up else "", I18n.t("star_up_hero"), up_cost]))
		var sb: Button = _make_btn(sb_txt, Vector2(0.0, 48.0) if compact_sh else Vector2(132.0, 48.0), Color(0.24, 0.56, 0.24) if can_star_up else Color(0.62, 0.42, 0.12), 11 if compact_sh else 14)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if compact_sh:
			sb.clip_text = true
			sb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sb.disabled = not can_star_up
		if star < 5:
			var d_tip: String = I18n.t("hero_star_delta_tip_fmt")
			sb.tooltip_text = d_tip if can_star_up else (I18n.tf("shortfall_souls_fmt", [up_cost - GameData.souls]) + "\n" + d_tip)
		else:
			sb.tooltip_text = sb_txt
		sb.pressed.connect(func () -> void:
			if GameData.upgrade_hero_star(hid_c):
				AudioManager.play_sfx("upgrade")
				_open_shrine_modal(false)
		)
		btn_hb.add_child(sb)

func _build_shrine_talents_tab(vb: VBoxContainer) -> void:
	var vp: Vector2 = get_viewport_rect().size
	var compact_t: bool = (vp.y < 480.0 or vp.x < 960.0)
	var t_scroll: ScrollContainer = ScrollContainer.new()
	t_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(t_scroll)

	var t_grid: GridContainer = GridContainer.new()
	t_grid.columns = 2
	t_grid.add_theme_constant_override("h_separation", 8 if compact_t else 12)
	t_grid.add_theme_constant_override("v_separation", 8 if compact_t else 12)
	t_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t_scroll.add_child(t_grid)

	var talent_icons: Dictionary = {
		"atk_mastery": "res://assets/ui/kr2_talent_atk.png",
		"econ_mastery": "res://assets/ui/kr2_talent_econ.png",
		"mythic_mastery": "res://assets/ui/kr2_talent_mythic.png",
		"cap_mastery": "res://assets/ui/kr2_talent_cap.png"
	}

	for tm in GameData.TALENTS:
		var tid: String = str(tm["id"])
		var lv: int = GameData.get_talent_level(tid)
		var mx: int = int(tm["max"])
		var is_max: bool = (lv >= mx)
		var cost: int = int(tm["base_cost"]) + lv * int(tm["step_cost"])

		var tc: PanelContainer = PanelContainer.new()
		tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tc.add_theme_stylebox_override("panel", _make_parchment_style(is_max, 10 if compact_t else 16, 8 if compact_t else 12))
		t_grid.add_child(tc)

		var thb: HBoxContainer = HBoxContainer.new()
		thb.add_theme_constant_override("separation", 8 if compact_t else 14)
		tc.add_child(thb)

		# Left Painted Medallion (60x60 compact / 76x76 standard inside ornate dark-oak frame)
		var left_col: VBoxContainer = VBoxContainer.new()
		left_col.alignment = BoxContainer.ALIGNMENT_CENTER
		left_col.add_theme_constant_override("separation", 4 if compact_t else 6)
		thb.add_child(left_col)

		var med_sz: float = 60.0 if compact_t else 88.0
		var ico_sz: float = 50.0 if compact_t else 76.0
		var med_frame: PanelContainer = PanelContainer.new()
		med_frame.custom_minimum_size = Vector2(med_sz, med_sz)
		med_frame.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.11, 0.06, 0.94), Color(0.84, 0.62, 0.22), 12 if compact_t else 14, 3, 4 if compact_t else 6, 4 if compact_t else 6))
		left_col.add_child(med_frame)

		var t_tex: Texture2D = _get_tex(str(talent_icons.get(tid, "")))
		if t_tex == null:
			t_tex = _get_tex("res://assets/ui/crest_gold.png")
		if t_tex != null:
			var mc: CenterContainer = CenterContainer.new()
			mc.add_child(_make_icon_rect(t_tex, Vector2(ico_sz, ico_sz)))
			med_frame.add_child(mc)

		var lv_plaque: PanelContainer = PanelContainer.new()
		lv_plaque.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.14, 0.07, 0.96), Color(0.82, 0.62, 0.24), 7, 2, 6 if compact_t else 8, 2))
		left_col.add_child(lv_plaque)

		var lv_lbl: Label = Label.new()
		lv_lbl.text = "Lv.%d / %d" % [lv, mx]
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_outlined_label(lv_lbl, 11 if compact_t else 13, GOLD_TEXT, 3)
		lv_plaque.add_child(lv_lbl)

		# Right Tome Details + Segmented Pip Bar + Upgrade Button
		var rvb: VBoxContainer = VBoxContainer.new()
		rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvb.add_theme_constant_override("separation", 5 if compact_t else 8)
		thb.add_child(rvb)

		var tnl: Label = Label.new()
		tnl.text = I18n.pick(tm, "name")
		tnl.clip_text = true
		tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tnl.mouse_filter = Control.MOUSE_FILTER_PASS
		tnl.tooltip_text = tnl.text
		tnl.add_theme_font_size_override("font_size", 15 if compact_t else 19)
		tnl.add_theme_color_override("font_color", INK_DARK)
		rvb.add_child(tnl)

		# Discrete Wooden / Glowing Emerald-Gold Pip Bar
		var pip_hb: HBoxContainer = HBoxContainer.new()
		pip_hb.add_theme_constant_override("separation", 3 if compact_t else 4)
		rvb.add_child(pip_hb)

		for pi in range(mx):
			var lit: bool = (pi < lv)
			var pip: PanelContainer = PanelContainer.new()
			pip.custom_minimum_size = Vector2(10.0 if compact_t else 14.0, 12.0 if compact_t else 16.0)
			pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if lit:
				var p_fill: Color = Color(0.96, 0.76, 0.20) if is_max else Color(0.20, 0.76, 0.34)
				pip.add_theme_stylebox_override("panel", _make_style(p_fill, Color(1.0, 0.92, 0.50), 4, 1, 0, 0))
			else:
				pip.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.15, 0.08, 0.85), Color(0.46, 0.30, 0.16), 4, 1, 0, 0))
			pip_hb.add_child(pip)

		var tdl: Label = Label.new()
		tdl.text = I18n.pick(tm, "desc")
		tdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tdl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tdl.add_theme_font_size_override("font_size", 12 if compact_t else 14)
		tdl.add_theme_color_override("font_color", INK_MID)
		rvb.add_child(tdl)

		var cur_sum_t: String = ""
		var nxt_sum_t: String = ""
		if tid == "atk_mastery":
			cur_sum_t = "+%.1f%% / +%.1f" % [float(lv) * 7.5, float(lv) * 0.4]
			nxt_sum_t = "+%.1f%% / +%.1f" % [float(lv + 1) * 7.5, float(lv + 1) * 0.4]
		elif tid == "econ_mastery":
			cur_sum_t = "+%dG / +%dG / +%d%% / +%.1f%%" % [lv * 25, lv * 6, lv * 4, float(lv) * 1.5]
			nxt_sum_t = "+%dG / +%dG / +%d%% / +%.1f%%" % [(lv + 1) * 25, (lv + 1) * 6, (lv + 1) * 4, float(lv + 1) * 1.5]
		elif tid == "mythic_mastery":
			cur_sum_t = "+%d%% / +%d%%" % [lv * 9, lv * 2]
			nxt_sum_t = "+%d%% / +%d%%" % [(lv + 1) * 9, (lv + 1) * 2]
		else:
			cur_sum_t = "+%d / +%.1f%%" % [lv * 2, float(lv) * 2.5]
			nxt_sum_t = "+%d / +%.1f%%" % [(lv + 1) * 2, float(lv + 1) * 2.5]
		var t_cum: Label = Label.new()
		t_cum.text = I18n.tf("talent_cumul_max_fmt", [cur_sum_t]) if is_max else I18n.tf("talent_cumul_fmt", [cur_sum_t, nxt_sum_t])
		t_cum.clip_text = true
		t_cum.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t_cum.mouse_filter = Control.MOUSE_FILTER_PASS
		t_cum.tooltip_text = t_cum.text
		t_cum.add_theme_font_size_override("font_size", 11 if compact_t else 12)
		t_cum.add_theme_color_override("font_color", INK_GREEN if is_max else INK_BLUE)
		rvb.add_child(t_cum)

		if is_max:
			var max_hb: HBoxContainer = HBoxContainer.new()
			max_hb.alignment = BoxContainer.ALIGNMENT_END
			max_hb.add_child(_make_wax_seal_stamp(false, I18n.t("talent_maxed"), 34.0 if compact_t else 42.0, 13 if compact_t else 16, INK_GREEN))
			rvb.add_child(max_hb)
		else:
			var tb_btn: Button = _make_btn(I18n.tf("talent_research_fmt", [cost]), Vector2(140.0 if compact_t else 200.0, 48.0), Color(0.22, 0.56, 0.28), 13 if compact_t else 15)
			tb_btn.clip_text = true
			tb_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tb_btn.disabled = GameData.souls < cost
			tb_btn.tooltip_text = I18n.tf("shortfall_souls_fmt", [cost - GameData.souls]) if tb_btn.disabled else tb_btn.text
			var tid_cap: String = tid
			tb_btn.pressed.connect(func () -> void:
				if GameData.upgrade_talent(tid_cap):
					AudioManager.play_sfx("upgrade")
					_open_shrine_modal(false)
			)
			rvb.add_child(tb_btn)

func _build_shrine_codex_tab(vb: VBoxContainer, ready_codex: int) -> void:
	if not GameData.ENEMIES.has(_selected_codex_eid):
		_selected_codex_eid = "ghoul"

	var split_hb: HBoxContainer = HBoxContainer.new()
	split_hb.add_theme_constant_override("separation", 14)
	split_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(split_hb)

	var vp_cx: Vector2 = get_viewport().get_visible_rect().size
	var compact_cx: bool = vp_cx.y < 480.0 or vp_cx.x < 960.0
	# LEFT PAGE (~60%): Scrollable Grid of Bestiary Portrait Tiles
	var c_scroll: ScrollContainer = ScrollContainer.new()
	c_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c_scroll.size_flags_stretch_ratio = 1.45
	split_hb.add_child(c_scroll)
	c_scroll.get_v_scroll_bar().value_changed.connect(func (v: float) -> void:
		_codex_scroll_y = int(v)
	)
	if _codex_scroll_y > 0:
		c_scroll.set_deferred("scroll_vertical", _codex_scroll_y)

	var c_grid: GridContainer = GridContainer.new()
	c_grid.columns = 3 if compact_cx else 4
	c_grid.add_theme_constant_override("h_separation", 6 if compact_cx else 8)
	c_grid.add_theme_constant_override("v_separation", 6 if compact_cx else 8)
	c_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c_scroll.add_child(c_grid)

	for eid_key in GameData.ENEMIES.keys():
		var eid: String = str(eid_key)
		var em: Dictionary = GameData.ENEMIES[eid]
		var seen: bool = bool(GameData.codex_seen.get(eid, false))
		var clm: bool = bool(GameData.codex_claimed.get(eid, false))
		var is_sel: bool = (_selected_codex_eid == eid)
		var is_boss: bool = bool(em.get("boss", false))

		var tile: PanelContainer = PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(0.0, 86.0 if compact_cx else 108.0)
		tile.add_theme_stylebox_override("panel", _make_parchment_style(is_sel, 0, 0))
		c_grid.add_child(tile)

		var t_stack: Control = Control.new()
		t_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.add_child(t_stack)

		var t_mc: MarginContainer = MarginContainer.new()
		t_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		t_mc.add_theme_constant_override("margin_left", 6 if compact_cx else 12)
		t_mc.add_theme_constant_override("margin_right", 6 if compact_cx else 12)
		t_mc.add_theme_constant_override("margin_top", 4 if compact_cx else 9)
		t_mc.add_theme_constant_override("margin_bottom", 6 if compact_cx else 12)
		t_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_stack.add_child(t_mc)

		var tvb: VBoxContainer = VBoxContainer.new()
		tvb.add_theme_constant_override("separation", 3)
		tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_mc.add_child(tvb)

		var top_bar: HBoxContainer = HBoxContainer.new()
		top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvb.add_child(top_bar)

		var glyph_s: String = "♛" if is_boss else ""
		if seen:
			if bool(em.get("flying", false)):
				glyph_s += "▲"
			if int(em.get("shield", 0)) > 0 or int(em.get("shield_taps", 0)) > 0:
				glyph_s += "🛡"
			if float(em.get("regen", 0.0)) > 0.0:
				glyph_s += "✚"
			if float(em.get("evasion", 0.0)) > 0.0:
				glyph_s += "◈"
			if bool(em.get("ice_seal", false)):
				glyph_s += "❄"
		var cr_lbl: Label = Label.new()
		cr_lbl.text = glyph_s
		cr_lbl.add_theme_font_size_override("font_size", 11 if glyph_s.length() > 1 else 13)
		cr_lbl.add_theme_color_override("font_color", INK_RED if is_boss else INK_MID)
		top_bar.add_child(cr_lbl)

		var t_sp: Control = Control.new()
		t_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.add_child(t_sp)

		if seen and not clm:
			var rseal: Texture2D = _get_tex("res://assets/ui/kr2_wax_seal_red.png")
			if rseal != null:
				top_bar.add_child(_make_icon_rect(rseal, Vector2(20.0, 20.0)))
		elif clm:
			var gseal: Texture2D = _get_tex("res://assets/ui/kr2_wax_seal_green.png")
			if gseal != null:
				top_bar.add_child(_make_icon_rect(gseal, Vector2(20.0, 20.0)))

		var sp_center: CenterContainer = CenterContainer.new()
		sp_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvb.add_child(sp_center)

		var m_tex := _foe_portrait(eid)
		if m_tex != null:
			var m_tr: TextureRect = _make_icon_rect(m_tex, Vector2(38.0, 38.0) if compact_cx else Vector2(46.0, 46.0))
			if not seen:
				m_tr.modulate = Color(0.12, 0.09, 0.07, 0.92)
			sp_center.add_child(m_tr)

		var m_nm: Label = Label.new()
		m_nm.text = I18n.pick(em, "name") if seen else "???"
		m_nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m_nm.clip_text = true
		m_nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		m_nm.add_theme_font_size_override("font_size", 12)
		m_nm.add_theme_color_override("font_color", INK_RED if is_sel else (INK_DARK if seen else INK_MID))
		tvb.add_child(m_nm)

		var hit: Button = Button.new()
		hit.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cx_tags: PackedStringArray = PackedStringArray()
		if seen:
			if bool(em.get("boss", false)):
				cx_tags.append("♛")
			if bool(em.get("flying", false)):
				cx_tags.append("▲")
			if float(em.get("regen", 0.0)) > 0.0:
				cx_tags.append("✚")
			if float(em.get("evasion", 0.0)) > 0.0:
				cx_tags.append("◈")
			if float(em.get("armor", 0.0)) >= 8.0:
				cx_tags.append("🛡")
		hit.tooltip_text = ("%s · %s" % [m_nm.text, " ".join(cx_tags)]) if not cx_tags.is_empty() else m_nm.text
		hit.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.9, 0.35, 0.14), Color(0.84, 0.56, 0.12), 10, 2, 0, 0))
		var eid_cap: String = eid
		hit.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			_selected_codex_eid = eid_cap
			_open_shrine_modal(false)
		)
		t_stack.add_child(hit)

	# RIGHT PAGE (~40%): Detailed Bestiary Dossier Scroll
	var dossier: PanelContainer = PanelContainer.new()
	dossier.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dossier.size_flags_stretch_ratio = 1.0
	dossier.add_theme_stylebox_override("panel", _make_parchment_style(true, 16, 12))
	split_hb.add_child(dossier)

	var dvb: VBoxContainer = VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	dossier.add_child(dvb)

	var sel_em: Dictionary = GameData.ENEMIES[_selected_codex_eid]
	var sel_seen: bool = bool(GameData.codex_seen.get(_selected_codex_eid, false))
	var sel_clm: bool = bool(GameData.codex_claimed.get(_selected_codex_eid, false))

	var d_sc: ScrollContainer = ScrollContainer.new()
	d_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvb.add_child(d_sc)
	var d_body: VBoxContainer = VBoxContainer.new()
	d_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_body.add_theme_constant_override("separation", 8)
	d_sc.add_child(d_body)

	var prof_hb: HBoxContainer = HBoxContainer.new()
	prof_hb.add_theme_constant_override("separation", 12)
	d_body.add_child(prof_hb)

	var vig: PanelContainer = PanelContainer.new()
	vig.custom_minimum_size = Vector2(72.0, 72.0) if compact_cx else Vector2(114.0, 114.0)
	vig.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.09, 0.06, 0.94), Color(0.76, 0.54, 0.20), 12, 2, 4, 4))
	prof_hb.add_child(vig)

	var big_m_tex: Texture2D = _get_strip_icon(str(sel_em["sprite"]))
	if big_m_tex != null:
		var vc: CenterContainer = CenterContainer.new()
		var big_tr: TextureRect = _make_icon_rect(big_m_tex, Vector2(64.0, 64.0) if compact_cx else Vector2(104.0, 104.0))
		if not sel_seen:
			big_tr.modulate = Color(0.12, 0.09, 0.07, 0.92)
		vc.add_child(big_tr)
		vig.add_child(vc)

	var p_info_vb: VBoxContainer = VBoxContainer.new()
	p_info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	p_info_vb.add_theme_constant_override("separation", 5)
	prof_hb.add_child(p_info_vb)

	var d_title: Label = Label.new()
	d_title.text = I18n.pick(sel_em, "name") if sel_seen else ("??? · " + I18n.t("codex_unseen_title"))
	d_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_title.add_theme_font_size_override("font_size", 15 if compact_cx else 18)
	d_title.add_theme_color_override("font_color", INK_DARK)
	p_info_vb.add_child(d_title)

	# Trait Tags
	var tags_flow: HFlowContainer = HFlowContainer.new()
	tags_flow.add_theme_constant_override("h_separation", 5)
	tags_flow.add_theme_constant_override("v_separation", 4)
	p_info_vb.add_child(tags_flow)

	var traits: Array = []
	if bool(sel_em.get("boss", false)):
		traits.append([I18n.t("trait_boss"), Color(0.76, 0.16, 0.16)])
	if bool(sel_em.get("bounty_boss", false)):
		traits.append([I18n.t("trait_bounty"), Color(0.72, 0.44, 0.08)])
	if bool(sel_em.get("xp_boss", false)):
		traits.append([I18n.t("trait_xp_boss"), Color(0.16, 0.50, 0.72)])
	if bool(sel_em.get("flying", false)):
		traits.append([I18n.t("trait_flying"), Color(0.16, 0.44, 0.76)])
	if float(sel_em.get("armor", 0.0)) >= 6.0:
		traits.append([I18n.tf("trait_armored_fmt", [int(sel_em["armor"])]), Color(0.42, 0.34, 0.24)])
	if float(sel_em.get("regen", 0.0)) > 0.0:
		traits.append([I18n.tf("trait_regen_fmt", [float(sel_em["regen"])]), Color(0.18, 0.56, 0.24)])
	if float(sel_em.get("evasion", 0.0)) > 0.0:
		traits.append([I18n.tf("trait_evasion_fmt", [int(round(float(sel_em["evasion"]) * 100.0))]), Color(0.46, 0.20, 0.68)])
	if bool(sel_em.get("ice_seal", false)):
		traits.append([I18n.t("trait_iceseal"), Color(0.14, 0.52, 0.68)])
	if traits.is_empty():
		traits.append([I18n.t("trait_ground"), Color(0.42, 0.28, 0.16)])

	for tr_pair in traits:
		var tp: PanelContainer = PanelContainer.new()
		tp.add_theme_stylebox_override("panel", _make_style(tr_pair[1], Color(0.96, 0.84, 0.48), 6, 1, 7, 2))
		tags_flow.add_child(tp)
		var tl_tag: Label = Label.new()
		tl_tag.text = str(tr_pair[0]) if sel_seen else "???"
		_style_outlined_label(tl_tag, 11, CREAM_TEXT, 2)
		tp.add_child(tl_tag)

	# 2x2 Stat Grid
	var st_grid: GridContainer = GridContainer.new()
	st_grid.columns = 2
	st_grid.add_theme_constant_override("h_separation", 8)
	st_grid.add_theme_constant_override("v_separation", 6)
	d_body.add_child(st_grid)

	var sel_arm_i: int = int(sel_em["armor"])
	var arm_mit_pct: int = int(round(100.0 * float(sel_arm_i) / (float(sel_arm_i) + 16.0))) if sel_arm_i > 0 else 0
	var arm_val_txt: String = (("%d (-%d%%)" % [sel_arm_i, arm_mit_pct]) if sel_arm_i > 0 else "0") if sel_seen else "???"
	var arm_tip_txt: String = I18n.tf("codex_armor_tip_fmt", [sel_arm_i, arm_mit_pct]) if (sel_seen and sel_arm_i > 0) else ""
	var c_stats: Array = [
		[I18n.t("codex_hp"), str(int(sel_em["hp"])) if sel_seen else "???", INK_RED, ""],
		[I18n.t("codex_spd"), str(int(sel_em["spd"])) if sel_seen else "???", INK_BLUE, ""],
		[I18n.t("codex_arm"), arm_val_txt, INK_DARK, arm_tip_txt],
		[I18n.t("codex_gold"), ("%dG" % int(sel_em["gold"])) if sel_seen else "???", Color(0.66, 0.36, 0.04), ""]
	]
	for cs in c_stats:
		var sp_box: PanelContainer = PanelContainer.new()
		sp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_box.mouse_filter = Control.MOUSE_FILTER_PASS
		sp_box.tooltip_text = str(cs[3]) if str(cs[3]) != "" else ("%s: %s" % [str(cs[0]), str(cs[1])])
		sp_box.add_theme_stylebox_override("panel", _make_style(Color(0.85, 0.75, 0.56, 0.58), Color(0.58, 0.40, 0.18, 0.72), 6, 1, 10, 5))
		st_grid.add_child(sp_box)

		var shb_s: HBoxContainer = HBoxContainer.new()
		sp_box.add_child(shb_s)

		var skl_s: Label = Label.new()
		skl_s.text = str(cs[0])
		skl_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skl_s.clip_text = true
		skl_s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		skl_s.add_theme_font_size_override("font_size", 11 if compact_cx else 12)
		skl_s.add_theme_color_override("font_color", INK_MID)
		shb_s.add_child(skl_s)

		var svl_s: Label = Label.new()
		svl_s.text = str(cs[1])
		svl_s.add_theme_font_size_override("font_size", 12 if compact_cx else 14)
		svl_s.add_theme_color_override("font_color", cs[2])
		shb_s.add_child(svl_s)

	# Tactical Counter Hint Scroll Inset
	var hint_box: PanelContainer = PanelContainer.new()
	hint_box.add_theme_stylebox_override("panel", _make_style(Color(0.86, 0.77, 0.58, 0.52), Color(0.58, 0.40, 0.18, 0.72), 8, 1, 12, 8))
	d_body.add_child(hint_box)

	var hint_vb: VBoxContainer = VBoxContainer.new()
	hint_vb.add_theme_constant_override("separation", 5)
	hint_box.add_child(hint_vb)

	var hh_l: Label = Label.new()
	hh_l.text = I18n.t("codex_counter_hdr")
	hh_l.add_theme_font_size_override("font_size", 13)
	hh_l.add_theme_color_override("font_color", INK_PURPLE)
	hint_vb.add_child(hh_l)

	var counter_flow: HFlowContainer = HFlowContainer.new()
	counter_flow.add_theme_constant_override("h_separation", 5)
	counter_flow.add_theme_constant_override("v_separation", 4)
	hint_vb.add_child(counter_flow)
	var c_pills: Array = []
	if not sel_seen:
		c_pills.append(["???", INK_MID])
	else:
		if bool(sel_em.get("ice_seal", false)):
			c_pills.append([I18n.t("counter_thunder_interrupt"), Color(0.74, 0.48, 0.08)])
			c_pills.append([I18n.t("counter_shield_break"), INK_BLUE])
		elif bool(sel_em.get("boss", false)) and not bool(sel_em.get("bounty_boss", false)) and not bool(sel_em.get("xp_boss", false)):
			c_pills.append([I18n.t("counter_boss_interrupt"), Color(0.74, 0.48, 0.08)])
		if float(sel_em.get("regen", 0.0)) > 0.0:
			c_pills.append([I18n.t("counter_anti_heal"), INK_GREEN])
		if float(sel_em.get("armor", 0.0)) >= 6.0:
			c_pills.append([I18n.t("counter_armor_pen"), INK_RED])
		if bool(sel_em.get("flying", false)):
			c_pills.append([I18n.t("counter_anti_air"), INK_BLUE])
		if float(sel_em.get("evasion", 0.0)) > 0.0:
			c_pills.append([I18n.t("counter_freeze_lock"), Color(0.14, 0.52, 0.68)])
		if bool(sel_em.get("bounty_boss", false)) or bool(sel_em.get("xp_boss", false)):
			c_pills.append([I18n.t("counter_burst"), Color(0.70, 0.38, 0.04)])
		if c_pills.is_empty():
			c_pills.append([I18n.t("counter_aoe_splash"), INK_MID])
	for cp in c_pills.slice(0, 3):
		var cp_box: PanelContainer = PanelContainer.new()
		cp_box.add_theme_stylebox_override("panel", _make_style(Color(0.96, 0.91, 0.78, 0.96), cp[1], 7, 2, 8, 2))
		var cp_l: Label = Label.new()
		cp_l.text = str(cp[0])
		cp_l.add_theme_font_size_override("font_size", 11)
		cp_l.add_theme_color_override("font_color", cp[1])
		cp_box.add_child(cp_l)
		counter_flow.add_child(cp_box)

	var hd_l: Label = Label.new()
	hd_l.text = I18n.t("codex_hint_" + _selected_codex_eid) if sel_seen else I18n.t("codex_unseen_hint")
	hd_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hd_l.add_theme_font_size_override("font_size", 13)
	hd_l.add_theme_color_override("font_color", INK_DARK)
	hint_vb.add_child(hd_l)

	# Bottom Claim Buttons
	var c_btns_hb: HBoxContainer = HBoxContainer.new()
	c_btns_hb.add_theme_constant_override("separation", 8)
	dvb.add_child(c_btns_hb)

	var single_txt: String = I18n.t("codex_claimed_single") if sel_clm else (I18n.t("codex_claim_single") if sel_seen else I18n.t("codex_locked_btn"))
	var single_b: Button = _make_btn(single_txt, Vector2(0.0, 48.0), Color(0.22, 0.56, 0.28) if (sel_seen and not sel_clm) else Color(0.36, 0.24, 0.14), 11 if compact_cx else 13)
	single_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	single_b.clip_text = true
	single_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	single_b.tooltip_text = single_txt
	single_b.disabled = (not sel_seen) or sel_clm
	var sel_eid_cap: String = _selected_codex_eid
	single_b.pressed.connect(func () -> void:
		if bool(GameData.codex_seen.get(sel_eid_cap, false)) and not bool(GameData.codex_claimed.get(sel_eid_cap, false)):
			GameData.codex_claimed[sel_eid_cap] = true
			GameData.souls += 15
			GameData.stardust += 25
			GameData.save_data()
			AudioManager.play_claim_sfx(1)
			_open_shrine_modal(false)
	)
	c_btns_hb.add_child(single_b)

	var ca_btn: Button = _make_btn(I18n.t("claim_all"), Vector2(0.0, 48.0), Color(0.62, 0.42, 0.12), 11 if compact_cx else 13)
	ca_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ca_btn.clip_text = true
	ca_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ca_btn.tooltip_text = ("%s (%d)" % [I18n.t("claim_all"), ready_codex]) if ready_codex > 0 else I18n.t("claim_all")
	ca_btn.disabled = ready_codex <= 0
	ca_btn.pressed.connect(func () -> void:
		var cl_cnt: int = GameData.claim_all_codex()
		if cl_cnt > 0:
			AudioManager.play_claim_sfx(cl_cnt)
			_open_shrine_modal(false)
	)
	c_btns_hb.add_child(ca_btn)

func _build_shrine_honor_tab(vb: VBoxContainer, ready_ach: int = 0) -> void:
	var vp_h: Vector2 = get_viewport().get_visible_rect().size
	var compact_h: bool = vp_h.y < 480.0 or vp_h.x < 960.0
	var unl_cnt: int = 0
	for _am_c in GameData.ACHIEVEMENTS:
		if GameData.is_achievement_unlocked(str(_am_c["id"])):
			unl_cnt += 1
	var h_hdr: HBoxContainer = HBoxContainer.new()
	h_hdr.add_theme_constant_override("separation", 10)
	vb.add_child(h_hdr)
	var h_prog: Label = Label.new()
	h_prog.text = I18n.tf("honor_progress_fmt", [unl_cnt, GameData.ACHIEVEMENTS.size()])
	h_prog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_outlined_label(h_prog, 13 if compact_h else 15, GOLD_TEXT, 3)
	h_hdr.add_child(h_prog)
	if ready_ach > 0:
		var claim_all_btn: Button = _make_btn(
			"%s (%d)" % [I18n.t("claim_all"), ready_ach],
			Vector2(156.0, 48.0) if compact_h else Vector2(184.0, 48.0),
			Color(0.20, 0.56, 0.24),
			12 if compact_h else 14
		)
		claim_all_btn.clip_text = true
		claim_all_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		claim_all_btn.tooltip_text = claim_all_btn.text
		claim_all_btn.pressed.connect(func () -> void:
			var claimed_n: int = 0
			for _am_ca in GameData.ACHIEVEMENTS:
				var _aid_ca: String = str(_am_ca["id"])
				if GameData.is_achievement_unlocked(_aid_ca) and not bool(GameData.ach_claimed.get(_aid_ca, false)):
					if GameData.claim_achievement(_aid_ca):
						claimed_n += 1
			if claimed_n > 0:
				AudioManager.play_claim_sfx(claimed_n)
				_rebuild_lobby_ui()
				_open_shrine_modal(false)
		)
		h_hdr.add_child(claim_all_btn)

	var a_scroll: ScrollContainer = ScrollContainer.new()
	a_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	a_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(a_scroll)
	a_scroll.get_v_scroll_bar().value_changed.connect(func (v: float) -> void:
		_honor_scroll_y = int(v)
	)
	if _honor_scroll_y > 0:
		a_scroll.set_deferred("scroll_vertical", _honor_scroll_y)

	var a_grid: GridContainer = GridContainer.new()
	a_grid.columns = 2 if compact_h else 3
	a_grid.add_theme_constant_override("h_separation", 8 if compact_h else 12)
	a_grid.add_theme_constant_override("v_separation", 8 if compact_h else 12)
	a_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	a_scroll.add_child(a_grid)

	for am in GameData.ACHIEVEMENTS:
		var aid: String = str(am["id"])
		var unl: bool = GameData.is_achievement_unlocked(aid)
		var clm: bool = bool(GameData.ach_claimed.get(aid, false))

		var plaque: PanelContainer = PanelContainer.new()
		plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		plaque.size_flags_vertical = Control.SIZE_EXPAND_FILL
		plaque.add_theme_stylebox_override("panel", _make_parchment_style(unl, 10 if compact_h else 14, 8 if compact_h else 12))
		a_grid.add_child(plaque)

		var pvb: VBoxContainer = VBoxContainer.new()
		pvb.add_theme_constant_override("separation", 8)
		plaque.add_child(pvb)

		var top_hb: HBoxContainer = HBoxContainer.new()
		top_hb.add_theme_constant_override("separation", 12)
		top_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pvb.add_child(top_hb)

		var medal_path: String = "res://assets/ui/kr2_medal_gold.png" if unl else "res://assets/ui/kr2_medal_locked.png"
		var medal_tex: Texture2D = _get_tex(medal_path)
		if medal_tex == null:
			medal_tex = _get_tex("res://assets/ui/crest_gold.png")
		if medal_tex != null:
			var mc: CenterContainer = CenterContainer.new()
			var mtr: TextureRect = _make_icon_rect(medal_tex, Vector2(44.0, 44.0) if compact_h else Vector2(64.0, 64.0))
			if not unl and medal_path.ends_with("crest_gold.png"):
				mtr.modulate = Color(0.35, 0.35, 0.35, 0.85)
			mc.add_child(mtr)
			top_hb.add_child(mc)

		var txt_vb: VBoxContainer = VBoxContainer.new()
		txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		txt_vb.add_theme_constant_override("separation", 4)
		top_hb.add_child(txt_vb)

		var anl: Label = Label.new()
		anl.text = I18n.pick(am, "name")
		anl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		anl.add_theme_font_size_override("font_size", 14 if compact_h else 16)
		anl.add_theme_color_override("font_color", INK_DARK if unl else INK_MID)
		txt_vb.add_child(anl)

		var adl: Label = Label.new()
		adl.text = I18n.pick(am, "desc")
		adl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		adl.add_theme_font_size_override("font_size", 11 if compact_h else 13)
		adl.add_theme_color_override("font_color", INK_MID)
		txt_vb.add_child(adl)

		var ach_p: Vector2i = GameData.get_achievement_progress(aid)
		if not unl:
			var prog_hb: HBoxContainer = HBoxContainer.new()
			prog_hb.add_theme_constant_override("separation", 6)
			txt_vb.add_child(prog_hb)
			var apb: ProgressBar = ProgressBar.new()
			apb.custom_minimum_size = Vector2(0.0, 12.0)
			apb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			apb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			apb.max_value = float(maxi(1, ach_p.y))
			apb.value = float(clampi(ach_p.x, 0, ach_p.y))
			apb.show_percentage = false
			apb.add_theme_stylebox_override("background", _make_style(Color(0.24, 0.15, 0.08, 0.85), Color(0.46, 0.30, 0.16), 4, 1, 0, 0))
			apb.add_theme_stylebox_override("fill", _make_style(Color(0.24, 0.62, 0.34), Color(0.56, 0.90, 0.62), 4, 1, 0, 0))
			prog_hb.add_child(apb)
			var apl: Label = Label.new()
			apl.text = "%d / %d" % [ach_p.x, ach_p.y]
			apl.add_theme_font_size_override("font_size", 10 if compact_h else 11)
			apl.add_theme_color_override("font_color", INK_MID)
			prog_hb.add_child(apl)

		# Bottom Reward Chips + Right-Side Claim Button / Green Wax Seal
		var bot_hb: HBoxContainer = HBoxContainer.new()
		bot_hb.add_theme_constant_override("separation", 8)
		pvb.add_child(bot_hb)

		var sc_chip: PanelContainer = _make_res_chip("res://assets/sprites/loot/loot_rune.png", "◈", "+%d" % int(am["reward_souls"]), Color(0.88, 0.80, 1.0))
		sc_chip.mouse_filter = Control.MOUSE_FILTER_PASS
		sc_chip.tooltip_text = "%s +%d" % [I18n.t("loot_souls_name"), int(am["reward_souls"])]
		bot_hb.add_child(sc_chip)
		var kc_chip: PanelContainer = _make_res_chip("res://assets/ui/chest_gold.png", "🗝", "+%d" % int(am["reward_keys"]), GOLD_TEXT)
		kc_chip.mouse_filter = Control.MOUSE_FILTER_PASS
		kc_chip.tooltip_text = "%s +%d" % [I18n.t("loot_gold_name"), int(am["reward_keys"])]
		bot_hb.add_child(kc_chip)

		var b_sp: Control = Control.new()
		b_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_hb.add_child(b_sp)

		if clm:
			bot_hb.add_child(_make_wax_seal_stamp(false, I18n.t("claimed"), 36.0, 13, INK_GREEN))
		else:
			var ab: Button = _make_btn(
				I18n.t("claim") if unl else "🔒",
				Vector2(78.0, 48.0) if compact_h else Vector2(94.0, 48.0),
				Color(0.22, 0.56, 0.28) if unl else Color(0.36, 0.24, 0.14),
				12 if compact_h else 14
			)
			ab.clip_text = true
			ab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ab.disabled = not unl
			if not unl:
				ab.tooltip_text = I18n.tf("ach_locked_prog_fmt", [ach_p.x, ach_p.y])
			var aid_cap: String = aid
			ab.pressed.connect(func () -> void:
				if GameData.claim_achievement(aid_cap):
					AudioManager.play_claim_sfx(1)
					if lobby_layer != null and lobby_layer.visible:
						_rebuild_lobby_ui()
					_open_shrine_modal(false)
			)
			bot_hb.add_child(ab)

# =============================================================================
# 4. 挂机巡逻 (_open_patrol_modal, 820x500) — Ranger Outpost Campfire Diorama
# =============================================================================
func _open_patrol_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("patrol_btn"), Vector2(820.0, 500.0), true)
	_add_close_header_btn(vb)

	var is_short_p: bool = get_viewport_rect().size.y < 480.0
	var patrol_sc: ScrollContainer = ScrollContainer.new()
	patrol_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	patrol_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	patrol_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(patrol_sc)

	var patrol_body: VBoxContainer = VBoxContainer.new()
	patrol_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	patrol_body.add_theme_constant_override("separation", 10)
	patrol_sc.add_child(patrol_body)

	var ban_h: float = 104.0 if is_short_p else 156.0
	var banner_frame: PanelContainer = PanelContainer.new()
	banner_frame.custom_minimum_size = Vector2(0.0, ban_h)
	banner_frame.clip_contents = true
	banner_frame.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.09, 0.05), Color(0.76, 0.54, 0.20), 12, 3, 0, 0))
	patrol_body.add_child(banner_frame)

	var dio_stage: Control = Control.new()
	dio_stage.custom_minimum_size = Vector2(0.0, ban_h)
	banner_frame.add_child(dio_stage)

	var camp_tex: Texture2D = _get_tex("res://assets/ui/kr2_campfire_banner.png")
	if camp_tex == null:
		camp_tex = _get_tex("res://assets/maps/tile_grass.png")
	if camp_tex != null:
		var camp_tr: TextureRect = TextureRect.new()
		camp_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		camp_tr.texture = camp_tex
		camp_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		camp_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		dio_stage.add_child(camp_tr)

	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.05, 0.02, 0.26)
	dio_stage.add_child(shade)

	var dio_hb: HBoxContainer = HBoxContainer.new()
	dio_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	dio_hb.offset_left = 22.0
	dio_hb.offset_right = -22.0
	dio_hb.add_theme_constant_override("separation", 18)
	dio_stage.add_child(dio_hb)

	var hmeta: Dictionary = GameData.HEROES[GameData.selected_hero]
	var h_anim: Texture2D = _get_strip_icon(str(hmeta["anim"]))
	if h_anim != null:
		var hc: CenterContainer = CenterContainer.new()
		var h_sz_p: float = 68.0 if is_short_p else 92.0
		hc.add_child(_make_icon_rect(h_anim, Vector2(h_sz_p, h_sz_p)))
		dio_hb.add_child(hc)

	var cap_vb: VBoxContainer = VBoxContainer.new()
	cap_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	cap_vb.add_theme_constant_override("separation", 6)
	dio_hb.add_child(cap_vb)

	var cap_title: Label = Label.new()
	cap_title.text = I18n.t("patrol_banner_caption")
	cap_title.clip_text = true
	cap_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap_title.mouse_filter = Control.MOUSE_FILTER_PASS
	cap_title.tooltip_text = cap_title.text
	_style_outlined_label(cap_title, 15 if is_short_p else 19, GOLD_TEXT, 4)
	cap_vb.add_child(cap_title)

	var cap_sub: Label = Label.new()
	cap_sub.text = I18n.t("patrol_desc")
	cap_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_outlined_label(cap_sub, 13, CREAM_TEXT, 3)
	cap_vb.add_child(cap_sub)

	# Middle Row: Golden Hourglass Progress Plaque + 2 Loot Crate Parchment Cards
	var sec_p: int = GameData.get_patrol_elapsed_sec()
	var mins: int = sec_p / 60
	var mins_f: float = float(sec_p) / 60.0
	var ch_prog_p: int = int(GameData.is_chapter_cleared(0)) + int(GameData.is_chapter_cleared(1)) + int(GameData.is_chapter_cleared(2))
	var prog_mul_p: float = 1.0 + float(ch_prog_p) * 0.18
	var est_souls: int = 0 if sec_p < 300 else maxi(2, int(round(mins_f * 0.45 * prog_mul_p)))
	var est_dust: int = 0 if sec_p < 300 else maxi(5, int(round(mins_f * 1.1 * prog_mul_p)))
	var est_silver: int = 0 if sec_p < 300 else mini(4, int(mins_f / 90.0))
	var est_gem_r: int = -1 if mins_f < 15.0 else (3 if (mins_f >= 660.0 and ch_prog_p >= 3) else (2 if (mins_f >= 360.0 or (mins_f >= 180.0 and ch_prog_p >= 2)) else (1 if mins_f >= 90.0 else 0)))

	var mid_hb: HBoxContainer = HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 12)
	mid_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	patrol_body.add_child(mid_hb)

	var hg_card: PanelContainer = PanelContainer.new()
	hg_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hg_card.size_flags_stretch_ratio = 1.25
	hg_card.add_theme_stylebox_override("panel", _make_parchment_style(true, 16, 12))
	mid_hb.add_child(hg_card)

	var hg_vb: VBoxContainer = VBoxContainer.new()
	hg_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hg_vb.add_theme_constant_override("separation", 8)
	hg_card.add_child(hg_vb)

	var hg_top: HBoxContainer = HBoxContainer.new()
	hg_top.add_theme_constant_override("separation", 12)
	hg_vb.add_child(hg_top)

	var hg_tex: Texture2D = _get_tex("res://assets/ui/kr2_hourglass.png")
	if hg_tex != null:
		var hg_sz: float = 38.0 if is_short_p else 54.0
		hg_top.add_child(_make_icon_rect(hg_tex, Vector2(hg_sz, hg_sz)))

	var hg_txt_vb: VBoxContainer = VBoxContainer.new()
	hg_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hg_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hg_top.add_child(hg_txt_vb)

	var h_tl: Label = Label.new()
	h_tl.text = I18n.t("patrol_time_title")
	h_tl.clip_text = true
	h_tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h_tl.add_theme_font_size_override("font_size", 14)
	h_tl.add_theme_color_override("font_color", INK_MID)
	hg_txt_vb.add_child(h_tl)

	var h_vl: Label = Label.new()
	h_vl.text = I18n.tf("patrol_mins_fmt", [mins])
	h_vl.clip_text = true
	h_vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h_vl.add_theme_font_size_override("font_size", 17 if is_short_p else 22)
	h_vl.add_theme_color_override("font_color", INK_DARK)
	hg_txt_vb.add_child(h_vl)

	var bar_frame: PanelContainer = PanelContainer.new()
	bar_frame.custom_minimum_size = Vector2(0.0, 22.0)
	bar_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	bar_frame.tooltip_text = I18n.tf("patrol_bar_tip_fmt", [mini(720, mins), int(round(clampf(float(mins) * 100.0 / 720.0, 0.0, 100.0)))])
	bar_frame.add_theme_stylebox_override("panel", _make_style(Color(0.22, 0.12, 0.06, 0.96), Color(0.74, 0.52, 0.20), 8, 2, 3, 3))
	hg_vb.add_child(bar_frame)

	var hg_bar: ProgressBar = ProgressBar.new()
	hg_bar.custom_minimum_size = Vector2(0.0, 16.0)
	hg_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hg_bar.max_value = 720.0
	hg_bar.value = clampf(float(mins), 0.0, 720.0)
	hg_bar.show_percentage = false
	hg_bar.add_theme_stylebox_override("background", _make_style(Color(0.16, 0.09, 0.05, 0.92), Color(0.32, 0.18, 0.08), 6, 1, 0, 0))
	hg_bar.add_theme_stylebox_override("fill", _make_style(Color(0.92, 0.68, 0.16, 0.96), Color(1.0, 0.92, 0.48), 6, 1, 0, 0))
	bar_frame.add_child(hg_bar)

	var rate_l: Label = Label.new()
	rate_l.text = I18n.t("patrol_rate_tip")
	rate_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rate_l.add_theme_font_size_override("font_size", 12)
	rate_l.add_theme_color_override("font_color", INK_GREEN)
	hg_vb.add_child(rate_l)
	if est_silver > 0 or est_gem_r >= 0:
		var bp_p: PackedStringArray = PackedStringArray()
		if est_gem_r >= 0:
			bp_p.append("❖ %s" % GemSystem.get_rarity_name(est_gem_r))
		if est_silver > 0:
			bp_p.append("🗝 +%d" % est_silver)
		var bonus_prev_l: Label = Label.new()
		bonus_prev_l.text = I18n.tf("patrol_bonus_ready_fmt", ["  ·  ".join(bp_p)])
		bonus_prev_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bonus_prev_l.add_theme_font_size_override("font_size", 12)
		bonus_prev_l.add_theme_color_override("font_color", INK_PURPLE)
		hg_vb.add_child(bonus_prev_l)
	var next_m_min: int = -1
	var next_m_txt: String = ""
	if mins < 15:
		next_m_min = 15 - mins
		next_m_txt = "❖ " + GemSystem.get_rarity_name(0)
	elif mins < 90:
		next_m_min = 90 - mins
		next_m_txt = "❖ %s · 🗝 +1" % GemSystem.get_rarity_name(1)
	elif ch_prog_p >= 2 and mins < 180:
		next_m_min = 180 - mins
		next_m_txt = "❖ %s · 🗝 +2" % GemSystem.get_rarity_name(2)
	elif ch_prog_p < 2 and mins < 360:
		next_m_min = 360 - mins
		next_m_txt = "❖ " + GemSystem.get_rarity_name(2)
	elif ch_prog_p >= 3 and mins < 660:
		next_m_min = 660 - mins
		next_m_txt = "❖ " + GemSystem.get_rarity_name(3)
	if next_m_min > 0:
		var next_m_l: Label = Label.new()
		next_m_l.text = I18n.tf("patrol_next_milestone_fmt", [next_m_min, next_m_txt])
		next_m_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_m_l.add_theme_font_size_override("font_size", 11)
		next_m_l.add_theme_color_override("font_color", INK_MID)
		hg_vb.add_child(next_m_l)

	# 2 Loot Crate Parchment Cards
	var crates_hb: HBoxContainer = HBoxContainer.new()
	crates_hb.add_theme_constant_override("separation", 10)
	crates_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crates_hb.size_flags_stretch_ratio = 1.05
	mid_hb.add_child(crates_hb)

	var crate_specs: Array = [
		["res://assets/sprites/loot/loot_rune.png", I18n.t("loot_souls_name"), "◈ +%d" % est_souls, INK_PURPLE],
		["res://assets/ui/kr2_star_full.png", I18n.t("loot_dust_name"), "★ +%d" % est_dust, Color(0.70, 0.38, 0.04)]
	]
	for cs in crate_specs:
		var cc: PanelContainer = PanelContainer.new()
		cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cc.mouse_filter = Control.MOUSE_FILTER_PASS
		cc.tooltip_text = "%s: %s" % [str(cs[1]), str(cs[2])]
		if sec_p < 300:
			cc.modulate.a = 0.62
		cc.add_theme_stylebox_override("panel", _make_parchment_style(false, 12, 10))
		crates_hb.add_child(cc)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 6)
		cc.add_child(cvb)

		var c_tex: Texture2D = _get_tex(str(cs[0]))
		if c_tex != null:
			var ic_c: CenterContainer = CenterContainer.new()
			var cr_sz: float = 34.0 if is_short_p else 48.0
			ic_c.add_child(_make_icon_rect(c_tex, Vector2(cr_sz, cr_sz)))
			cvb.add_child(ic_c)

		var c_nm: Label = Label.new()
		c_nm.text = str(cs[1])
		c_nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_nm.clip_text = true
		c_nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		c_nm.add_theme_font_size_override("font_size", 13)
		c_nm.add_theme_color_override("font_color", INK_MID)
		cvb.add_child(c_nm)

		var c_val: Label = Label.new()
		c_val.text = str(cs[2])
		c_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_val.clip_text = true
		c_val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		c_val.add_theme_font_size_override("font_size", 20)
		c_val.add_theme_color_override("font_color", cs[3])
		cvb.add_child(c_val)

	# Bottom Centered Glossy Emerald Claim Button
	var bot_c: CenterContainer = CenterContainer.new()
	vb.add_child(bot_c)

	var cb: Button = _make_btn(I18n.t("patrol_claim_btn"), Vector2(240.0, 48.0) if is_short_p else Vector2(280.0, 52.0), Color(0.22, 0.58, 0.28), 14 if is_short_p else 16)
	cb.disabled = sec_p < 300
	if sec_p < 300:
		cb.tooltip_text = I18n.tf("patrol_wait_min_fmt", [maxi(1, ceili(float(300 - sec_p) / 60.0))])
	cb.pressed.connect(func () -> void:
		var r: Dictionary = GameData.claim_patrol_rewards()
		if not r.is_empty():
			AudioManager.play_sfx("coin")
			var s_k: int = int(r.get("silver", 0))
			var k_s: String = ("  +%d🗝" % s_k) if s_k > 0 else ""
			var g_drop: Dictionary = r.get("gem", {})
			var g_s: String = ("  +❖[%s] %s" % [GemSystem.get_rarity_name(int(g_drop.get("rarity", 0))), GemSystem.format_gem_desc(g_drop)]) if not g_drop.is_empty() else ""
			_show_toast("+%d◈  +%d★%s%s" % [int(r["souls"]), int(r["dust"]), k_s, g_s])
			_clear_modals()
			_rebuild_lobby_ui()
	)
	bot_c.add_child(cb)

# =============================================================================
# 5. 七日嘉年华签到 (_open_carnival_modal, 1080x470) — 7-Day Royal Bounty Scrolls
# =============================================================================
func _open_carnival_modal(animate: bool = true) -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("carnival_btn"), Vector2(1080.0, 470.0), true, animate)
	_add_close_header_btn(vb)

	var vp_c: Vector2 = get_viewport_rect().size
	var is_compact_c: bool = (vp_c.x < 960.0 or vp_c.y < 480.0)
	var carn_sc: ScrollContainer = ScrollContainer.new()
	carn_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	carn_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carn_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if is_compact_c else ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(carn_sc)
	if is_compact_c:
		carn_sc.call_deferred("set_h_scroll", maxi(0, (GameData.carnival_day - 2) * 124))

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	carn_sc.add_child(hb)

	var silver_tex: Texture2D = _get_tex("res://assets/ui/chest_silver.png")
	var gold_tex: Texture2D = _get_tex("res://assets/ui/chest_gold.png")
	var open_tex: Texture2D = _get_tex("res://assets/ui/chest_open.png")

	for d in range(1, 8):
		var clm: bool = GameData.carnival_claimed_days.has(d)
		var avail: bool = (d == GameData.carnival_day and not clm)
		var is_grand: bool = (d == 7)

		var dc: PanelContainer = PanelContainer.new()
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dc.size_flags_stretch_ratio = 1.45 if is_grand else 1.0
		if is_compact_c:
			dc.custom_minimum_size = Vector2(152.0 if is_grand else 116.0, 0.0)
		dc.add_theme_stylebox_override("panel", _make_parchment_style(avail or is_grand, 8, 5 if is_compact_c else 10))
		hb.add_child(dc)

		var dvb: VBoxContainer = VBoxContainer.new()
		dvb.add_theme_constant_override("separation", 3 if is_compact_c else 6)
		dc.add_child(dvb)

		# Top Day Ribbon Pill
		var day_pill: PanelContainer = PanelContainer.new()
		if is_grand:
			day_pill.add_theme_stylebox_override("panel", _make_style(Color(0.68, 0.22, 0.16, 0.94), Color(0.98, 0.80, 0.30), 7, 1, 6, 4))
		elif avail:
			day_pill.add_theme_stylebox_override("panel", _make_style(Color(0.20, 0.56, 0.26, 0.94), Color(0.92, 0.82, 0.34), 7, 1, 6, 4))
		else:
			day_pill.add_theme_stylebox_override("panel", _make_style(Color(0.26, 0.15, 0.08, 0.95), Color(0.76, 0.56, 0.24), 7, 2, 6, 4))
		dvb.add_child(day_pill)

		var dl: Label = Label.new()
		dl.text = I18n.t("carnival_day7_title") if is_grand else I18n.tf("carnival_day_fmt", [d])
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.clip_text = true
		dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dl.mouse_filter = Control.MOUSE_FILTER_PASS
		dl.tooltip_text = dl.text
		_style_outlined_label(dl, 13, GOLD_TEXT if (is_grand or avail) else CREAM_TEXT, 3)
		day_pill.add_child(dl)

		# Center Treasure Icon Showcase
		var ic_c: CenterContainer = CenterContainer.new()
		ic_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dvb.add_child(ic_c)

		var art_hb: HBoxContainer = HBoxContainer.new()
		art_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		art_hb.add_theme_constant_override("separation", 4)
		ic_c.add_child(art_hb)

		var c_sc: float = 0.66 if is_compact_c else 1.0
		if is_grand:
			if open_tex != null:
				art_hb.add_child(_make_icon_rect(open_tex, Vector2(64.0, 64.0) * c_sc))
			var g3: Texture2D = _get_gem_tex(3)
			if g3 != null:
				art_hb.add_child(_make_icon_rect(g3, Vector2(42.0, 42.0) * c_sc))
		elif d == 3:
			if silver_tex != null:
				art_hb.add_child(_make_icon_rect(silver_tex, Vector2(50.0, 50.0) * c_sc))
			var g2: Texture2D = _get_gem_tex(2)
			if g2 != null:
				art_hb.add_child(_make_icon_rect(g2, Vector2(30.0, 30.0) * c_sc))
		elif d <= 2:
			if silver_tex != null:
				art_hb.add_child(_make_icon_rect(silver_tex, Vector2(54.0, 54.0) * c_sc))
		else:
			if gold_tex != null:
				art_hb.add_child(_make_icon_rect(gold_tex, Vector2(56.0, 56.0) * c_sc))

		# Itemized Reward Badges Box
		var rw_box: PanelContainer = PanelContainer.new()
		rw_box.add_theme_stylebox_override("panel", _make_style(Color(0.85, 0.75, 0.56, 0.58), Color(0.58, 0.40, 0.18, 0.70), 7, 1, 6, 6))
		dvb.add_child(rw_box)

		var rw_vb: VBoxContainer = VBoxContainer.new()
		rw_vb.add_theme_constant_override("separation", 2)
		rw_box.add_child(rw_vb)

		var rwl: Label = Label.new()
		rwl.text = "◈ +%d\n★ +%d\n🗝 ×%d" % [25 + d * 12, 40 + d * 15, 2 if is_grand else 1]
		rwl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rwl.add_theme_font_size_override("font_size", 11 if is_compact_c else 13)
		rwl.add_theme_color_override("font_color", INK_DARK)
		rw_vb.add_child(rwl)

		if d == 3 or is_grand:
			var g_tag: Label = Label.new()
			g_tag.text = I18n.t("carnival_legend_gem" if is_grand else "carnival_epic_gem")
			g_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			g_tag.clip_text = true
			g_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			g_tag.mouse_filter = Control.MOUSE_FILTER_PASS
			g_tag.tooltip_text = g_tag.text
			g_tag.add_theme_font_size_override("font_size", 12)
			g_tag.add_theme_color_override("font_color", INK_RED if is_grand else INK_PURPLE)
			rw_vb.add_child(g_tag)

		# Bottom Wax Seal or Claim Button (>= 48px)
		if clm:
			var seal_wrap: CenterContainer = CenterContainer.new()
			seal_wrap.custom_minimum_size = Vector2(0.0, 48.0)
			seal_wrap.add_child(_make_wax_seal_stamp(false, I18n.t("claimed"), 34.0, 13, INK_GREEN))
			dvb.add_child(seal_wrap)
		else:
			var btn_txt: String = I18n.t("claim") if avail else I18n.t("carnival_upcoming")
			var db: Button = _make_btn(btn_txt, Vector2(84.0, 48.0), Color(0.22, 0.58, 0.28) if avail else Color(0.36, 0.24, 0.14), 13)
			db.clip_text = true
			db.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			db.disabled = not avail
			if db.disabled:
				db.tooltip_text = I18n.tf("carnival_unlock_day_tip_fmt", [d, GameData.carnival_day])
			db.pressed.connect(func () -> void:
				var res_c: Dictionary = GameData.claim_carnival_today()
				if not res_c.is_empty():
					AudioManager.play_sfx("gacha_legend")
					var g_c: Dictionary = res_c.get("gem", {})
					var g_cs: String = ("  +❖[%s] %s" % [GemSystem.get_rarity_name(int(g_c.get("rarity", 0))), GemSystem.format_gem_desc(g_c)]) if not g_c.is_empty() else ""
					_show_toast("+%d◈  +%d★  +%d🗝%s" % [int(res_c["souls"]), int(res_c["dust"]), int(res_c["gold_keys"]), g_cs])
					_rebuild_lobby_ui()
					_open_carnival_modal(false)
			)
			dvb.add_child(db)

# =============================================================================
# 6. 词缀挑战契约 (_open_mutator_modal, 940x480) — 3 Forbidden Demon-Hunt Contracts
# =============================================================================
func _open_mutator_modal(animate: bool = true) -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("mutator_btn"), Vector2(940.0, 480.0), true, animate)
	if not GameData.active_mutators.is_empty():
		var m_hdr: HBoxContainer = vb.get_meta("header_row")
		if m_hdr != null:
			var clr_b: Button = _make_btn(I18n.t("mutator_clear_all"), Vector2(124.0, 48.0), Color(0.46, 0.28, 0.16), 13)
			clr_b.clip_text = true
			clr_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			clr_b.tooltip_text = I18n.t("mutator_clear_all_tip")
			clr_b.pressed.connect(func () -> void:
				AudioManager.play_sfx("click")
				GameData.active_mutators.clear()
				GameData.save_data()
				_open_mutator_modal(false)
			)
			m_hdr.add_child(clr_b)
	_add_close_header_btn(vb)

	# Top Summary Plaque
	var sum_dock: PanelContainer = PanelContainer.new()
	sum_dock.add_theme_stylebox_override("panel", _make_wood_dock_style(14, 8))
	vb.add_child(sum_dock)

	var sum_vb: VBoxContainer = VBoxContainer.new()
	sum_vb.add_theme_constant_override("separation", 3)
	sum_dock.add_child(sum_vb)

	var sum_l: Label = Label.new()
	sum_l.text = I18n.tf("mutator_summary_fmt", [GameData.active_mutators.size()])
	sum_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sum_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_outlined_label(sum_l, 14, GOLD_TEXT if GameData.active_mutators.size() > 0 else CREAM_TEXT, 3)
	sum_vb.add_child(sum_l)

	if not GameData.active_mutators.is_empty():
		var b_parts: PackedStringArray = PackedStringArray()
		if GameData.active_mutators.has("greed_rush"):
			b_parts.append(I18n.t("mut_bonus_bounty"))
		var s_pct: int = (35 if GameData.active_mutators.has("greed_rush") else 0) + (35 if GameData.active_mutators.has("ironclad") else 0) + (40 if GameData.active_mutators.has("frenzy_loop") else 0)
		if s_pct > 0:
			b_parts.append(I18n.tf("mut_bonus_souls_fmt", [s_pct]))
		var d_pct: int = (25 if GameData.active_mutators.has("greed_rush") else 0) + (25 if GameData.active_mutators.has("ironclad") else 0) + (35 if GameData.active_mutators.has("frenzy_loop") else 0)
		if d_pct > 0:
			b_parts.append(I18n.tf("mut_bonus_dust_keys_fmt", [d_pct]))
		var bonus_l: Label = Label.new()
		var m_asc_m: float = 1.0 + float(_asc_reward_pct(GameData.selected_ascension)) / 100.0
		var m_s_m: float = 1.0 + float(s_pct) / 100.0
		var m_d_m: float = 1.0 + float(d_pct) / 100.0
		bonus_l.text = I18n.tf("mutator_active_bonuses_fmt", [GameData.active_mutators.size(), "  ·  ".join(b_parts)]) + "  |  " + I18n.tf("lobby_reward_mult_tip_fmt", [m_asc_m * m_s_m, m_asc_m * m_d_m])
		bonus_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bonus_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_outlined_label(bonus_l, 12, Color(0.68, 0.96, 0.52), 2)
		sum_vb.add_child(bonus_l)

	# 3 Side-by-Side Tall Contract Scrolls (ScrollContainer-safe for 800x360)
	var vp_m: Vector2 = get_viewport_rect().size
	var compact_m: bool = vp_m.y < 480.0 or vp_m.x < 860.0
	var m_scroll: ScrollContainer = ScrollContainer.new()
	m_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(m_scroll)

	var scrolls_hb: HBoxContainer = HBoxContainer.new()
	scrolls_hb.add_theme_constant_override("separation", 8 if compact_m else 12)
	scrolls_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrolls_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_scroll.add_child(scrolls_hb)

	var skull_tex: Texture2D = _get_tex("res://assets/ui/kr2_mutator_skull.png")
	if skull_tex == null:
		skull_tex = _get_tex("res://assets/ui/kr_skull_badge.png")

	for m in GameData.MUTATORS:
		var mid: String = str(m["id"])
		var on: bool = GameData.active_mutators.has(mid)

		var sc_card: PanelContainer = PanelContainer.new()
		sc_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc_card.mouse_filter = Control.MOUSE_FILTER_PASS
		sc_card.tooltip_text = "%s\n%s: %s\n%s: %s" % [I18n.pick(m, "name"), I18n.t("mutator_risk_hdr"), I18n.t("mut_risk_" + mid), I18n.t("mutator_rew_hdr"), I18n.t("mut_rew_" + mid)]
		var m_px: int = 10 if compact_m else 16
		var m_py: int = 8 if compact_m else 12
		if on:
			sc_card.add_theme_stylebox_override("panel", _make_abyss_parchment_style(m_px, m_py))
		else:
			sc_card.add_theme_stylebox_override("panel", _make_parchment_style(false, m_px, m_py))
		scrolls_hb.add_child(sc_card)

		var svb: VBoxContainer = VBoxContainer.new()
		svb.add_theme_constant_override("separation", 5 if compact_m else 8)
		sc_card.add_child(svb)

		# Top Skull Medallion + Red Wax Seal Stamp when Active
		var art_hb: HBoxContainer = HBoxContainer.new()
		art_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		art_hb.add_theme_constant_override("separation", 6 if compact_m else 10)
		svb.add_child(art_hb)

		if skull_tex != null:
			var sk_sz: float = 40.0 if compact_m else 64.0
			art_hb.add_child(_make_icon_rect(skull_tex, Vector2(sk_sz, sk_sz)))

		if on:
			art_hb.add_child(_make_wax_seal_stamp(true, I18n.t("mutator_active_stamp"), 32.0 if compact_m else 44.0, 11 if compact_m else 14, GOLD_TEXT))

		var nl: Label = Label.new()
		nl.text = I18n.pick(m, "name")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if on:
			_style_outlined_label(nl, 15 if compact_m else 19, GOLD_TEXT, 3)
		else:
			nl.add_theme_font_size_override("font_size", 15 if compact_m else 19)
			nl.add_theme_color_override("font_color", INK_DARK)
		svb.add_child(nl)

		# Risk vs. Reward Split Pills
		var split_vb: VBoxContainer = VBoxContainer.new()
		split_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split_vb.add_theme_constant_override("separation", 4 if compact_m else 6)
		svb.add_child(split_vb)

		var risk_box: PanelContainer = PanelContainer.new()
		risk_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if on:
			risk_box.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.06, 0.09, 0.78), Color(0.88, 0.28, 0.30, 0.88), 8, 1, 8 if compact_m else 10, 4 if compact_m else 6))
		else:
			risk_box.add_theme_stylebox_override("panel", _make_style(Color(0.88, 0.74, 0.56, 0.58), Color(0.68, 0.30, 0.22, 0.75), 8, 1, 8 if compact_m else 10, 4 if compact_m else 6))
		split_vb.add_child(risk_box)

		var r_lbl: Label = Label.new()
		r_lbl.text = "%s\n%s" % [I18n.t("mutator_risk_hdr"), I18n.t("mut_risk_" + mid)]
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if on:
			_style_outlined_label(r_lbl, 11 if compact_m else 13, Color(1.0, 0.68, 0.64), 3)
		else:
			r_lbl.add_theme_font_size_override("font_size", 11 if compact_m else 13)
			r_lbl.add_theme_color_override("font_color", INK_RED)
		risk_box.add_child(r_lbl)

		var rew_box: PanelContainer = PanelContainer.new()
		rew_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if on:
			rew_box.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.20, 0.14, 0.78), Color(0.36, 0.86, 0.48, 0.88), 8, 1, 8 if compact_m else 10, 4 if compact_m else 6))
		else:
			rew_box.add_theme_stylebox_override("panel", _make_style(Color(0.84, 0.78, 0.56, 0.58), Color(0.28, 0.56, 0.26, 0.75), 8, 1, 8 if compact_m else 10, 4 if compact_m else 6))
		split_vb.add_child(rew_box)

		var w_lbl: Label = Label.new()
		w_lbl.text = "%s\n%s" % [I18n.t("mutator_rew_hdr"), I18n.t("mut_rew_" + mid)]
		w_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		w_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if on:
			_style_outlined_label(w_lbl, 11 if compact_m else 13, Color(0.66, 1.0, 0.74), 3)
		else:
			w_lbl.add_theme_font_size_override("font_size", 11 if compact_m else 13)
			w_lbl.add_theme_color_override("font_color", INK_GREEN)
		rew_box.add_child(w_lbl)

		# Sign / Revoke Contract Button
		var mb: Button = _make_btn(
			I18n.t("mutator_unsign" if on else "mutator_sign"),
			Vector2(0.0 if compact_m else 160.0, 48.0),
			Color(0.22, 0.46, 0.72) if on else Color(0.68, 0.22, 0.18),
			13 if compact_m else 15
		)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.clip_text = true
		mb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mb.tooltip_text = mb.text
		var mid_cap: String = mid
		mb.pressed.connect(func () -> void:
			AudioManager.play_sfx("bond" if not GameData.active_mutators.has(mid_cap) else "click")
			if GameData.active_mutators.has(mid_cap):
				GameData.active_mutators.erase(mid_cap)
			else:
				GameData.active_mutators.append(mid_cap)
			GameData.save_data()
			_open_mutator_modal(false)
		)
		svb.add_child(mb)

func _open_tactical_status_modal() -> void:
	if arena == null:
		return
	var compact_ts: bool = get_viewport_rect().size.y < 480.0
	var vb: VBoxContainer = _create_modal_card(I18n.t("tactical_bonds_title"), Vector2(820.0, 500.0), true)
	_add_close_header_btn(vb)

	var anom_box: PanelContainer = null
	if arena.active_anomaly != "":
		var anom_col: Color = Color(0.14, 0.44, 0.72) if arena.active_anomaly == "rift" else (Color(0.52, 0.18, 0.68) if arena.active_anomaly == "soul" else Color(0.68, 0.22, 0.16))
		anom_box = PanelContainer.new()
		anom_box.add_theme_stylebox_override("panel", _make_style(Color(0.16, 0.10, 0.08, 0.92), anom_col, 10, 2, 12, 8))
		var anom_vb: VBoxContainer = VBoxContainer.new()
		anom_vb.add_theme_constant_override("separation", 3)
		anom_box.add_child(anom_vb)
		var anom_l: Label = Label.new()
		anom_l.text = I18n.t("anom_" + arena.active_anomaly)
		anom_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		anom_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_outlined_label(anom_l, 14, anom_col.lightened(0.45), 3)
		anom_vb.add_child(anom_l)
		if arena.endless_mode:
			var na_m: Dictionary = arena.get_next_abyss_anomaly_info()
			var anom_next_l: Label = Label.new()
			anom_next_l.text = I18n.tf("anom_next_fmt", [int(na_m["waves_left"]), int(na_m["next_wave"]), I18n.t("anom_" + str(na_m["next_id"]))])
			anom_next_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			anom_next_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_outlined_label(anom_next_l, 12, GOLD_TEXT, 2)
			anom_vb.add_child(anom_next_l)
		if not compact_ts:
			vb.add_child(anom_box)

	var b_scroll: ScrollContainer = ScrollContainer.new()
	b_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(b_scroll)

	var ts_vb: VBoxContainer = VBoxContainer.new()
	ts_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ts_vb.add_theme_constant_override("separation", 6 if compact_ts else 10)
	b_scroll.add_child(ts_vb)
	if compact_ts and anom_box != null:
		ts_vb.add_child(anom_box)

	if _count_battle_relics() > 0:
		var rel_hdr: Label = Label.new()
		rel_hdr.text = I18n.t("tactical_relics_hdr")
		_style_outlined_label(rel_hdr, 14, GOLD_TEXT, 3)
		ts_vb.add_child(rel_hdr)
		var r_grid: GridContainer = GridContainer.new()
		r_grid.columns = 2
		r_grid.add_theme_constant_override("h_separation", 8)
		r_grid.add_theme_constant_override("v_separation", 8)
		r_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ts_vb.add_child(r_grid)
		var all_rel_meta: Dictionary = {}
		for r_entry in GameData.RELICS:
			all_rel_meta[str(r_entry["id"])] = r_entry
		for ab_entry in GameData.ABYSS_BLESSINGS:
			all_rel_meta[str(ab_entry["id"])] = ab_entry
		for rk_ts in arena.relics_owned.keys():
			var rk_s: String = str(rk_ts)
			if rk_s == "xp_overdrive" or not all_rel_meta.has(rk_s):
				continue
			var rmeta_ts: Dictionary = all_rel_meta[rk_s]
			var is_ab_ts: bool = bool(rmeta_ts.get("abyss", false))
			var rcnt_ts: int = int(arena.relics_owned[rk_ts])
			var rcard: PanelContainer = PanelContainer.new()
			rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rcard.add_theme_stylebox_override("panel", _make_abyss_parchment_style(10, 6) if is_ab_ts else _make_parchment_style(true, 10, 6))
			r_grid.add_child(rcard)
			var rcvb: VBoxContainer = VBoxContainer.new()
			rcvb.add_theme_constant_override("separation", 2)
			rcard.add_child(rcvb)
			var rtl: Label = Label.new()
			rtl.text = I18n.pick(rmeta_ts, "name") + ((" ×%d" % rcnt_ts) if rcnt_ts > 1 else "")
			rtl.clip_text = true
			rtl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			rtl.mouse_filter = Control.MOUSE_FILTER_PASS
			rtl.tooltip_text = rtl.text
			rtl.add_theme_font_size_override("font_size", 14)
			rtl.add_theme_color_override("font_color", GOLD_TEXT if is_ab_ts else Color(0.54, 0.24, 0.06))
			rcvb.add_child(rtl)
			var rdl: Label = Label.new()
			rdl.text = I18n.pick(rmeta_ts, "desc")
			rdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rdl.add_theme_font_size_override("font_size", 12)
			rdl.add_theme_color_override("font_color", CREAM_TEXT if is_ab_ts else INK_DARK)
			rcvb.add_child(rdl)

	var active_bond_n: int = 0
	for b_cnt in GameData.BONDS:
		if arena.active_bonds.has(str(b_cnt["id"])):
			active_bond_n += 1
	var b_hdr: Label = Label.new()
	b_hdr.text = "%s (%d/%d)" % [I18n.t("tactical_bonds_hdr"), active_bond_n, GameData.BONDS.size()]
	_style_outlined_label(b_hdr, 13 if compact_ts else 14, GOLD_TEXT, 3)
	ts_vb.add_child(b_hdr)

	var b_grid: GridContainer = GridContainer.new()
	b_grid.columns = 2
	b_grid.add_theme_constant_override("h_separation", 6 if compact_ts else 10)
	b_grid.add_theme_constant_override("v_separation", 6 if compact_ts else 10)
	b_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ts_vb.add_child(b_grid)

	var owned_tw: Dictionary = {}
	for p_ob in arena.pads:
		var t_ob: String = str(p_ob.get("tower_id", ""))
		if t_ob != "":
			owned_tw[t_ob] = true
		if str(p_ob.get("mythic_id", "")) != "":
			owned_tw[str(p_ob.get("p1", ""))] = true
			owned_tw[str(p_ob.get("p2", ""))] = true
	var sorted_bonds: Array[Dictionary] = []
	for b_ord in GameData.BONDS:
		sorted_bonds.append(b_ord)
	sorted_bonds.sort_custom(func(a: Dictionary, b2: Dictionary) -> bool:
		var a_on: bool = arena.active_bonds.has(str(a["id"]))
		var b_on: bool = arena.active_bonds.has(str(b2["id"]))
		if a_on != b_on:
			return a_on
		var a_have: int = 0
		for ra in a["req"]:
			if owned_tw.has(str(ra)):
				a_have += 1
		var b_have: int = 0
		for rb in b2["req"]:
			if owned_tw.has(str(rb)):
				b_have += 1
		return a_have > b_have
	)
	for b in sorted_bonds:
		var bid: String = str(b["id"])
		var is_on: bool = arena.active_bonds.has(bid)
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_parchment_style(is_on, 8 if compact_ts else 12, 6 if compact_ts else 8))
		if not is_on:
			card.modulate.a = 0.70
		b_grid.add_child(card)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2 if compact_ts else 3)
		card.add_child(cvb)

		var title_l: Label = Label.new()
		title_l.text = ("✓ " if is_on else "○ ") + I18n.pick(b, "name")
		title_l.clip_text = true
		title_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title_l.mouse_filter = Control.MOUSE_FILTER_PASS
		title_l.tooltip_text = title_l.text
		title_l.add_theme_font_size_override("font_size", 13 if compact_ts else 15)
		title_l.add_theme_color_override("font_color", Color(0.16, 0.48, 0.20) if is_on else INK_MID)
		cvb.add_child(title_l)

		var desc_l: Label = Label.new()
		desc_l.text = I18n.pick(b, "desc")
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.add_theme_font_size_override("font_size", 13)
		desc_l.add_theme_color_override("font_color", INK_DARK if is_on else INK_MID)
		cvb.add_child(desc_l)

		var req_names: PackedStringArray = PackedStringArray()
		for r_tid in b["req"]:
			var has_r: bool = is_on or owned_tw.has(str(r_tid))
			req_names.append(("✓" if has_r else "○") + I18n.pick(GameData.TOWERS[str(r_tid)], "name"))
		var req_l: Label = Label.new()
		req_l.text = I18n.tf("bond_req_fmt", [req_names[0], req_names[1]]) if req_names.size() >= 2 else " + ".join(req_names)
		req_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		req_l.add_theme_font_size_override("font_size", 11)
		req_l.add_theme_color_override("font_color", Color(0.45, 0.30, 0.14))
		cvb.add_child(req_l)

