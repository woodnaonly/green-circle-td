extends Control

const UITheme = preload("res://scripts/ui_theme.gd")
const _SettingsStore = preload("res://scripts/settings_store.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")
const _InfoPopover = preload("res://scripts/ui/info_popover.gd")
const _DpsPanel = preload("res://scripts/ui/dps_panel.gd")
const _ModalSettlement = preload("res://scripts/ui/modal_settlement.gd")
const _ModalGemWorkshop = preload("res://scripts/ui/modal_gem_workshop.gd")
const _ModalShrine = preload("res://scripts/ui/modal_shrine.gd")
const _ModalLobbyEvents = preload("res://scripts/ui/modal_lobby_events.gd")
const _AstrolabeChargeButton = preload("res://scripts/ui/astrolabe_charge_button.gd")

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
		# Deep obsidian shadow + gilded antique bronze double bezel
		draw_circle(center + Vector2(0.0, 2.5), rad + 2.0, Color(0.01, 0.02, 0.05, 0.58))
		draw_circle(center, rad + 1.8, UITheme.GOLD_RIM if not dimmed else Color(0.36, 0.34, 0.32, 0.85))
		draw_arc(center, rad + 1.8, -PI * 0.82, -PI * 0.18, 20, UITheme.GOLD_BRIGHT, 1.3, true)
		if aiming:
			draw_arc(center, rad + 3.2, 0.0, TAU, 32, UITheme.GOLD_BRIGHT, 2.6, true)
		elif (hovered or pressed_fx) and not dimmed:
			draw_arc(center, rad + 2.6, 0.0, TAU, 32, UITheme.GOLD_BRIGHT, 2.2 if pressed_fx else 1.8, true)
		draw_circle(center, rad - 1.0, UITheme.OBSIDIAN_WELL)
		if orb_tex != null:
			var mod: Color = Color(0.48, 0.50, 0.56, 0.88) if dimmed else Color.WHITE
			draw_texture_rect(orb_tex, Rect2(Vector2(2.0, 2.0), sz - Vector2(4.0, 4.0)), false, mod)
		else:
			draw_circle(center, rad - 2.0, UITheme.ICE_BG)

		var font: Font = I18n.main_font if I18n.main_font != null else ThemeDB.fallback_font
		if active_rem <= 0.0 and charge_ratio > 0.0 and charge_ratio < 1.0:
			draw_arc(center, rad + 1.5, -PI * 0.5, -PI * 0.5 + TAU * clampf(charge_ratio, 0.0, 1.0), 28, Color(0.42, 0.88, 1.0, 0.92), 3.0)
		if active_rem > 0.0 and active_max > 0.0:
			var a_ratio: float = clampf(active_rem / maxf(0.01, active_max), 0.0, 1.0)
			draw_circle(center, minf(sz.x, sz.y) * 0.36, Color(0.08, 0.06, 0.18, 0.58))
			draw_arc(center, rad + 1.5, -PI * 0.5, -PI * 0.5 + TAU * a_ratio, 32, Color(0.36, 0.96, 1.0, 0.96), 3.4)
			if font != null:
				var atxt: String = "%ds" % maxi(1, int(ceil(active_rem)))
				var aty: float = center.y + 5.0
				draw_string_outline(font, Vector2(0.0, aty), atxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 15, 3, Color(0.04, 0.08, 0.16, 0.98))
				draw_string(font, Vector2(0.0, aty), atxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 15, Color(0.84, 0.99, 1.0))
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
			var badge_fs: int = 12
			var label_w := font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_fs).x + 8.0
			if label_w > sz.x - 2.0:
				badge_fs = 10
				label_w = font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, badge_fs).x + 6.0
			var pill_w := clampf(maxf(sz.x * 0.66, label_w), 36.0, sz.x - 2.0)
			var pill_h := 18.0 if badge_fs >= 12 else 16.0
			var pill_r: Rect2 = Rect2(center.x - pill_w * 0.5, sz.y - pill_h, pill_w, pill_h)
			var pill_bg: Color = Color(0.08, 0.10, 0.14, 0.92) if dimmed else (Color(0.46, 0.12, 0.08, 0.98) if urgent_interrupt else (Color(0.08, 0.26, 0.42, 0.98) if urgent_seal else Color(0.06, 0.09, 0.14, 0.96)))
			var pill_rim: Color = UITheme.CRIMSON_RIM if (not dimmed and urgent_interrupt) else (UITheme.ICE_RIM if (not dimmed and urgent_seal) else (UITheme.GOLD_MUTED if dimmed else UITheme.GOLD_RIM))
			var pill_txt_c: Color = UITheme.TEXT_MUTED if dimmed else (UITheme.LOOT_TEXT if urgent_interrupt else (UITheme.ICE_TEXT if urgent_seal else UITheme.EMERALD_TEXT))
			draw_rect(pill_r, pill_bg)
			draw_rect(pill_r, pill_rim, false, 1.3)
			draw_string(font, Vector2(pill_r.position.x + 2.0, pill_r.position.y + pill_h - 4.0), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w - 4.0, badge_fs, pill_txt_c)

		if hotkey_tag != "" and not OS.has_feature("mobile") and font != null:
			var hk_r: Rect2 = Rect2(2.0, 2.0, 15.0, 15.0)
			draw_rect(hk_r, UITheme.OBSIDIAN_DEEP)
			draw_rect(hk_r, UITheme.GOLD_RIM, false, 1.0)
			draw_string(font, Vector2(hk_r.position.x, hk_r.position.y + 11.5), hotkey_tag, HORIZONTAL_ALIGNMENT_CENTER, hk_r.size.x, 9, UITheme.LOOT_TEXT)

class StorybookLeafDecor extends Control:
	# Dark Arcane Gilded Filigree: obsidian wing chevrons, gilded brackets & astrolabe hero ring
	var mode: String = "ribbon" # "ribbon", "dock", "hero_ring"
	var ult_ready: bool = false
	var ult_ratio: float = 1.0
	var xp_ratio: float = 0.0

	func _draw_diamond(center: Vector2, rx: float, ry: float, fill: Color, rim: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(0.0, -ry),
			center + Vector2(rx, 0.0),
			center + Vector2(0.0, ry),
			center + Vector2(-rx, 0.0),
		])
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, rim, 1.2, true)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if mode == "ribbon":
			# Sleek dark-obsidian chamfered wing finials with antique gold edge & emerald rune diamond
			var tail_col := UITheme.OBSIDIAN_DEEP
			var tail_edge := UITheme.GOLD_RIM
			var l_pts := PackedVector2Array([
				Vector2(18.0, 7.0), Vector2(3.0, 14.0), Vector2(9.0, h * 0.50),
				Vector2(3.0, h - 10.0), Vector2(18.0, h - 5.0)
			])
			draw_colored_polygon(l_pts, tail_col)
			l_pts.append(l_pts[0])
			draw_polyline(l_pts, tail_edge, 1.6, true)
			var r_pts := PackedVector2Array([
				Vector2(w - 18.0, 7.0), Vector2(w - 3.0, 14.0), Vector2(w - 9.0, h * 0.50),
				Vector2(w - 3.0, h - 10.0), Vector2(w - 18.0, h - 5.0)
			])
			draw_colored_polygon(r_pts, tail_col)
			r_pts.append(r_pts[0])
			draw_polyline(r_pts, tail_edge, 1.6, true)
			_draw_diamond(Vector2(14.0, h * 0.50), 4.2, 5.2, UITheme.EMERALD_RIM, UITheme.GOLD_BRIGHT)
			_draw_diamond(Vector2(w - 14.0, h * 0.50), 4.2, 5.2, UITheme.EMERALD_RIM, UITheme.GOLD_BRIGHT)
		elif mode == "dock":
			# Fine gilded arcane corner accents along the top sheen of the floating obsidian dock
			var gold_line := Color(UITheme.GOLD_BRIGHT.r, UITheme.GOLD_BRIGHT.g, UITheme.GOLD_BRIGHT.b, 0.52)
			draw_line(Vector2(92.0, 10.0), Vector2(w - 102.0, 10.0), gold_line, 1.2, true)
			_draw_diamond(Vector2(90.0, 10.0), 3.6, 3.6, UITheme.GOLD_BRIGHT, UITheme.OBSIDIAN_DEEP)
			_draw_diamond(Vector2(w - 100.0, 10.0), 3.6, 3.6, UITheme.GOLD_BRIGHT, UITheme.OBSIDIAN_DEEP)
		elif mode == "hero_ring":
			var c := Vector2(w * 0.5, h * 0.5)
			var r := minf(w, h) * 0.45
			if ult_ready:
				var hp: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.007)
				draw_circle(c, r + 4.8 + hp * 2.2, Color(0.98, 0.82, 0.36, 0.22 + hp * 0.18))
				draw_arc(c, r + 4.2 + hp * 1.5, 0.0, TAU, 48, UITheme.GOLD_BRIGHT, 2.0, true)
			# Outer dark-obsidian + gilded astrolabe bezel
			draw_circle(c + Vector2(0.0, 2.5), r + 3.0, Color(0.01, 0.02, 0.05, 0.52))
			draw_arc(c, r + 2.4, 0.0, TAU, 48, UITheme.OBSIDIAN_DEEP, 2.4, true)
			draw_arc(c, r, 0.0, TAU, 48, UITheme.GOLD_RIM, 3.6, true)
			if ult_ratio > 0.0 and ult_ratio < 0.999:
				draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(ult_ratio, 0.0, 1.0), 40, UITheme.EMERALD_RIM, 2.8, true)
			draw_arc(c, r - 2.8, 0.0, TAU, 48, Color(0.18, 0.24, 0.34, 0.92), 1.6, true)
			if xp_ratio > 0.01:
				draw_arc(c, r - 2.8, -PI * 0.5, -PI * 0.5 + TAU * clampf(xp_ratio, 0.0, 1.0), 36, UITheme.ICE_RIM, 2.4, true)
			# Cardinal gilded astrolabe studs
			_draw_diamond(c + Vector2(0.0, -r - 0.5), 3.4, 4.4, UITheme.GOLD_BRIGHT, UITheme.OBSIDIAN_DEEP)
			_draw_diamond(c + Vector2(0.0, r + 0.5), 3.0, 3.8, UITheme.GOLD_RIM, UITheme.OBSIDIAN_DEEP)
			_draw_diamond(c + Vector2(-r - 0.5, 0.0), 3.2, 3.2, UITheme.EMERALD_RIM, UITheme.OBSIDIAN_DEEP)
			_draw_diamond(c + Vector2(r + 0.5, 0.0), 3.2, 3.2, UITheme.EMERALD_RIM, UITheme.OBSIDIAN_DEEP)

class MiniLockIcon extends Control:
	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var s: float = minf(size.x, size.y) * 0.28
		draw_arc(c + Vector2(0.0, -s * 0.7), s * 0.85, PI, TAU, 12, UITheme.GOLD_BRIGHT, 1.8, true)
		draw_line(c + Vector2(-s * 0.85, -s * 0.7), c + Vector2(-s * 0.85, -s * 0.1), UITheme.GOLD_BRIGHT, 1.8, true)
		draw_line(c + Vector2(s * 0.85, -s * 0.7), c + Vector2(s * 0.85, -s * 0.1), UITheme.GOLD_BRIGHT, 1.8, true)
		draw_rect(Rect2(c.x - s * 1.25, c.y - s * 0.2, s * 2.5, s * 1.85), UITheme.GOLD_RIM)
		draw_rect(Rect2(c.x - s * 1.25, c.y - s * 0.2, s * 2.5, s * 1.85), UITheme.GOLD_BRIGHT, false, 1.0)
		draw_circle(c + Vector2(0.0, s * 0.65), maxf(1.2, s * 0.28), UITheme.OBSIDIAN_DEEP)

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
		var cy: float = clampf(h * 0.33, 104.0, 122.0) if h < _LayoutConstants.BP_COMPACT_H else clampf(h * 0.39, 128.0, maxf(140.0, h - 196.0))
		return Vector2(x, cy)

	func get_cleared_badge_center(tier: int) -> Vector2:
		var c: Vector2 = get_node_center(tier)
		var h: float = maxf(320.0, size.y)
		if h < _LayoutConstants.BP_COMPACT_H:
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
				# Deep atmospheric top & bottom vignette so floating Obsidian HUD pops crisply
				for step_t in range(3):
					var t_h: float = h * (0.14 - float(step_t) * 0.035)
					draw_rect(Rect2(seg_r.position.x, 0.0, seg_r.size.x, t_h), Color(0.03, 0.05, 0.09, 0.12))
				for step_b in range(5):
					var b_top: float = h * (0.74 + float(step_b) * 0.05)
					draw_rect(Rect2(seg_r.position.x, b_top, seg_r.size.x, h - b_top), Color(0.03, 0.05, 0.09, 0.11))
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
			_draw_cover_art(soon_tex, fut_r, Color(0.74, 0.78, 0.88, 0.92))
			draw_rect(fut_r, Color(0.05, 0.07, 0.12, 0.34))
		else:
			draw_rect(fut_r, Color(0.08, 0.10, 0.16, 0.96))
			draw_circle(Vector2(fx + FUTURE_W * 0.55, h * 0.40), 118.0, Color(0.18, 0.24, 0.36, 0.45))

		# 3. Refined obsidian-mist vignette seams + subtle gilded meridian divider between realms
		for b in range(1, count + 1):
			var seam_x: float = float(b) * SEG_W
			var mist_col: Color = Color(0.04, 0.06, 0.10)
			for k in range(6):
				var half_w: float = 28.0 - float(k) * 4.2
				var alpha: float = 0.08 + float(k) * 0.032
				draw_rect(Rect2(seam_x - half_w, 0.0, half_w * 2.0, h), Color(mist_col.r, mist_col.g, mist_col.b, alpha))
			draw_line(Vector2(seam_x, 66.0), Vector2(seam_x, h - 18.0), Color(UITheme.GOLD_RIM.r, UITheme.GOLD_RIM.g, UITheme.GOLD_RIM.b, 0.28), 1.2)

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
		var compact_strip: bool = h < _LayoutConstants.BP_COMPACT_H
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
			# Padlock medallion on locked chapters; gilded crown / arcane endless emblem on cleared chapters
			var campaign_w: int = GameData.CAMPAIGN_WAVES
			if not unlocked and font != null:
				var lc: Vector2 = c + Vector2(0.0, 34.0 if compact_strip else 44.0)
				draw_circle(lc + Vector2(0.0, 2.5), 22.0, Color(0.01, 0.02, 0.05, 0.64))
				draw_circle(lc, 20.0, UITheme.OBSIDIAN_DEEP)
				draw_arc(lc, 20.0, 0.0, TAU, 32, UITheme.GOLD_RIM, 2.4, true)
				# Crisp vector-drawn gilded padlock (never relies on missing emoji glyph)
				draw_arc(lc + Vector2(0.0, -4.5), 5.5, PI, TAU, 16, UITheme.GOLD_BRIGHT, 2.2, true)
				draw_line(lc + Vector2(-5.5, -4.5), lc + Vector2(-5.5, -1.0), UITheme.GOLD_BRIGHT, 2.2, true)
				draw_line(lc + Vector2(5.5, -4.5), lc + Vector2(5.5, -1.0), UITheme.GOLD_BRIGHT, 2.2, true)
				draw_rect(Rect2(lc.x - 8.0, lc.y - 1.5, 16.0, 12.0), UITheme.GOLD_RIM)
				draw_rect(Rect2(lc.x - 8.0, lc.y - 1.5, 16.0, 12.0), UITheme.GOLD_BRIGHT, false, 1.2)
				draw_circle(lc + Vector2(0.0, 3.8), 2.0, UITheme.OBSIDIAN_DEEP)
				draw_line(lc + Vector2(0.0, 4.5), lc + Vector2(0.0, 7.8), UITheme.OBSIDIAN_DEEP, 1.8)
			elif GameData.is_chapter_cleared(i) and font != null:
				var cc: Vector2 = get_cleared_badge_center(i)
				var bw_m: int = int(GameData.best_waves.get(i, 0))
				if bw_m > campaign_w:
					var mpulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.004 + float(i))
					draw_arc(cc, 20.5 + mpulse * 2.5, 0.0, TAU, 32, Color(0.82, 0.54, 1.0, 0.36 + mpulse * 0.28), 2.0, true)
					draw_circle(cc + Vector2(0.0, 2.5), 18.5, Color(0.02, 0.01, 0.06, 0.66))
					draw_circle(cc, 17.0, UITheme.ARCANE_BG)
					draw_arc(cc, 17.0, 0.0, TAU, 28, UITheme.GOLD_BRIGHT, 2.4, true)
					draw_string(font, Vector2(cc.x - 14.0, cc.y + 6.0), "✦", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 17, UITheme.LOOT_TEXT)
					draw_string_outline(font, Vector2(cc.x - 26.0, cc.y + 32.0), "W%d" % bw_m, HORIZONTAL_ALIGNMENT_CENTER, 52.0, UITheme.FS_MIN, 3, UITheme.OUTLINE_DARK)
					draw_string(font, Vector2(cc.x - 26.0, cc.y + 32.0), "W%d" % bw_m, HORIZONTAL_ALIGNMENT_CENTER, 52.0, UITheme.FS_MIN, UITheme.LOOT_TEXT)
				else:
					draw_circle(cc + Vector2(0.0, 2.5), 18.0, Color(0.02, 0.02, 0.04, 0.60))
					draw_circle(cc, 16.5, UITheme.LOOT_BG)
					draw_arc(cc, 16.5, 0.0, TAU, 28, UITheme.GOLD_BRIGHT, 2.4, true)
					draw_string(font, Vector2(cc.x - 14.0, cc.y + 6.0), "★", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 17, UITheme.GOLD_BRIGHT)

		# Future continent floating badge ("Ch.N+1 · New Realm Soon")
		if font != null:
			var fc: Vector2 = Vector2(fx + FUTURE_W * 0.50, h * 0.42)
			var ft_lbl: String = I18n.tf("lobby_future_ch_fmt", [count + 1, I18n.t("lobby_future_realm")])
			var pill_r: Rect2 = Rect2(fc.x - 122.0, fc.y + 68.0, 244.0, 36.0)
			if _future_pill_sb == null:
				_future_pill_sb = UITheme.make_panel(UITheme.OBSIDIAN_PANEL, UITheme.GOLD_RIM, 12, 2, 10, 4, 8)
			draw_style_box(_future_pill_sb, pill_r)
			draw_string(font, Vector2(pill_r.position.x, pill_r.position.y + 23.0), ft_lbl, HORIZONTAL_ALIGNMENT_CENTER, pill_r.size.x, UITheme.FS_MIN, UITheme.LOOT_TEXT)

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
var _last_hud_wave: int = -1
var _last_hud_in_wave: bool = false
var _last_hud_alive: int = -1
var _last_hud_combo: int = -1
var _last_status_pill_k: String = ""
var _live_hud_acc: float = 0.0
var _hud_dirty: bool = false
var _force_live_text: bool = true
var _last_auto_wave: int = -1
var _last_auto_combat: int = -1
var _last_game_speed: float = -1.0
var _last_narrow_tog: int = -1
var _last_dps_btn_open: int = -1
var _last_anomaly_key: String = ""
var _last_safe_margins: Dictionary = {}
var _info_popover: PanelContainer = null
var _lobby_cp_lbl: Label = null
var _lobby_soul_lbl: Label = null
var _lobby_dust_lbl: Label = null
var _lobby_key_lbl: Label = null
var _lobby_cp_tag_lbl: Label = null
var _lobby_vault_btn: Button = null
var _lobby_mut_btn: Button = null
var _lobby_dock_badges: Dictionary = {}
var _lobby_built_hero: String = ""
var _lobby_built_has_am: bool = false
var _lobby_built_has_resume: bool = false
var _lobby_built_asc: int = -1
var _lobby_built_mut_cnt: int = -1
var _lobby_built_preset: int = -1
var _toast_clear_wave: int = -1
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
var hud_bounty_btn: _AstrolabeChargeButton
var hud_xp_btn: _AstrolabeChargeButton
var hud_vault_start_btn: Button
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
var scout_counter_lbl: Label
var scout_sb_bot: int = 10
var scout_wave := -1
var scout_endless := false
var gate_row: HBoxContainer
var hud_shield_lbl: Label
var hud_shield_bg: PanelContainer
var hud_shield_icon: TextureRect
var hud_auto_btn: Button
var hud_auto_combat_btn: Button
var hud_speed_btn: Button
var hud_zoom_btn: Button
var hud_hero_btn: Button
var hud_hero_lv_lbl: Label
var hud_hero_ult_fill: ColorRect
var hud_hero_cd_lbl: Label
var hud_hero_cd_mask: ColorRect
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
var _gem_compact_tab: int = 0
var _selected_gem_uid: int = 0
var _pending_confirm_key: String = ""
var _pending_confirm_until: int = 0
var _shrine_tab: int = 0
var _selected_codex_eid: String = "ghoul"
var _active_pad_dialog_idx: int = -1
var _modal_dismissible: bool = false
var _pad_dialog_gold_lbl: Label = null
var _pad_focus_lbl: Label
var _tex_cache: Dictionary = {}

# Dark Arcane Gilded Obsidian (暗黑魔导鎏金 · 黑曜石浮雕) palette aliases
const INK_DARK: Color = UITheme.TEXT_PRIMARY
const INK_MID: Color = UITheme.TEXT_SECONDARY
const INK_GREEN: Color = UITheme.EMERALD_TEXT
const INK_RED: Color = UITheme.CRIMSON_TEXT
const INK_BLUE: Color = UITheme.ICE_TEXT
const INK_PURPLE: Color = UITheme.ARCANE_TEXT
const OUTLINE_DARK: Color = UITheme.OUTLINE_DARK
const CREAM_TEXT: Color = UITheme.TEXT_PRIMARY
const GOLD_TEXT: Color = UITheme.LOOT_TEXT
const IVORY_BG: Color = UITheme.OBSIDIAN_PANEL
const IVORY_SOFT: Color = UITheme.OBSIDIAN_CARD
const GOLD_TRIM: Color = UITheme.GOLD_RIM
const OAK_FRAME_BG: Color = UITheme.OBSIDIAN_DEEP
const OAK_DOCK_BG: Color = UITheme.OBSIDIAN_PANEL
const IVY_GREEN: Color = UITheme.EMERALD_BG
const CORAL_RED: Color = UITheme.CRIMSON_BG

func _campaign_waves() -> int:
	return GameData.CAMPAIGN_WAVES

static func _clean_glyphs(s: String) -> String:
	return s.replace("⚔", "✦").replace("🔒", "").replace("💣", "●").replace("❂", "✦").replace("♛", "★").replace("☠", "▲").replace("🪙", "◆").replace("⚒", "✦").replace("🦇", "✦").replace("🔥", "✦").strip_edges()

func _ready() -> void:
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	I18n.lang_changed.connect(_on_lang_changed)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_build_root_layers()
	var stored_q: int = _SettingsStore.get_biome_quality()
	if stored_q >= 0:
		_field_quality = clampi(stored_q, 0, 2)
		_apply_field_quality()
	elif arena != null:
		_field_quality = clampi(arena.biome_quality, 0, 2)
	_show_lobby()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		var now_sm: Dictionary = _get_safe_margins()
		if not _last_safe_margins.is_empty() and now_sm != _last_safe_margins:
			_on_viewport_resized()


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
	if not GameData.ENEMIES.has(id):
		return null
	return _get_strip_icon(str(GameData.ENEMIES[id].get("sprite", "")))

func _get_safe_margins() -> Dictionary:
	return _LayoutConstants.get_safe_insets(get_viewport_rect().size, true)

func _apply_safe_margin_container(mc: MarginContainer, extra_x: int = 0, extra_y: int = 0) -> void:
	var sm: Dictionary = _get_safe_margins()
	mc.add_theme_constant_override("margin_left", int(sm["left"]) + extra_x)
	mc.add_theme_constant_override("margin_right", int(sm["right"]) + extra_x)
	mc.add_theme_constant_override("margin_top", int(sm["top"]) + extra_y)
	mc.add_theme_constant_override("margin_bottom", int(sm["bottom"]) + extra_y)

func _on_viewport_resized() -> void:
	_hide_info_popover()
	if lobby_layer != null and lobby_layer.visible:
		_rebuild_lobby_ui()
	elif battle_layer != null and battle_layer.visible:
		var sel: int = _active_pad_dialog_idx
		_rebuild_battle_hud()
		_refresh_battle_hud()
		if sel >= 0:
			_open_pad_dialog(sel)

func _on_lang_changed(_new_lang: String) -> void:
	_SettingsStore.set_lang(_new_lang, true)
	GameData.save_data()
	_hide_info_popover()
	if arena != null and not arena.is_relic_modal_open():
		arena.set_modal_pause(false)
	_clear_modals()
	if lobby_layer.visible:
		_rebuild_lobby_ui()
	elif battle_layer.visible:
		_rebuild_battle_hud()
		_refresh_battle_hud()

func _make_style(bg: Color, border: Color, radius: int = 8, bw: int = 2, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	return UITheme.make_flat(bg, border, radius, bw, pad_x, pad_y)

func _make_storybook_panel(bg: Color, border: Color, radius: int, bw: int, pad_x: int, pad_y: int, shadow_sz: int = 8) -> StyleBoxFlat:
	return UITheme.make_panel(bg, border, radius, bw, pad_x, pad_y, shadow_sz)

func _make_ivory_ribbon_style(pad_x: int = 18, pad_y: int = 6) -> StyleBoxFlat:
	return UITheme.make_ribbon(pad_x, pad_y)

func _make_ivory_dock_style(pad_x: int = 14, pad_y: int = 6) -> StyleBoxFlat:
	return UITheme.make_dock(pad_x, pad_y)

func _make_ivory_pill_style(pad_x: int = 10, pad_y: int = 4, active_green: bool = false) -> StyleBoxFlat:
	return UITheme.make_pill(pad_x, pad_y, active_green)

func _make_ivory_round_btn(txt: String, dia: float = 48.0, font_sz: int = 14) -> Button:
	var b: Button = Button.new()
	b.text = txt
	UITheme.apply_round_obsidian_btn(b, dia, font_sz)
	_attach_press_bounce(b)
	return b

func _apply_toggle_pill_style(b: Button, active: bool) -> void:
	UITheme.apply_toggle_pill(b, active)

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
	return UITheme.make_modal_frame(pad_x, pad_y)

func _make_wood_dock_style(pad_x: int = 14, pad_y: int = 10) -> StyleBox:
	return UITheme.make_panel(UITheme.OBSIDIAN_PANEL, UITheme.GOLD_RIM, 12, 2, pad_x, pad_y, 8)

func _make_wood_plaque_style(pad_x: int = 12, pad_y: int = 4) -> StyleBox:
	return UITheme.make_plaque(pad_x, pad_y)

func _make_parchment_style(gold_trim: bool = false, pad_x: int = 14, pad_y: int = 10, mod: Color = Color.WHITE) -> StyleBox:
	return UITheme.make_card(gold_trim, pad_x, pad_y, mod)

func _make_abyss_parchment_style(pad_x: int = 14, pad_y: int = 10, mod: Color = Color.WHITE) -> StyleBox:
	return UITheme.make_abyss_card(pad_x, pad_y, mod)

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

func _is_confirm_armed(key: String) -> bool:
	return _pending_confirm_key == key and Time.get_ticks_msec() < _pending_confirm_until

func _clear_pending_confirm() -> void:
	_pending_confirm_key = ""
	_pending_confirm_until = 0

func _arm_confirm(key: String, cost_str: String) -> void:
	_pending_confirm_key = key
	_pending_confirm_until = Time.get_ticks_msec() + 3500
	AudioManager.play_sfx("click", -4.0)
	_show_toast(I18n.tf("confirm_spend_fmt", [cost_str]), UITheme.LOOT_TEXT)

func _make_gem_socket_badge(gem: Dictionary, locked: bool = false, sz: float = 36.0, show_75_badge: bool = false) -> Control:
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
		bg_p.add_theme_stylebox_override("panel", _make_style(UITheme.OBSIDIAN_WELL, UITheme.GOLD_RIM, int(sz * 0.5), 2, 0, 0))
		box.add_child(bg_p)
	if locked:
		var lock_ico: MiniLockIcon = MiniLockIcon.new()
		lock_ico.size = Vector2(sz, sz)
		lock_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lock_ico)
	elif not gem.is_empty():
		var rr: int = clampi(int(gem.get("rarity", 0)), 0, 4)
		var g_tex: Texture2D = _get_gem_tex(rr)
		if g_tex != null:
			var gsz: float = round(sz * 0.74)
			var off: float = round((sz - gsz) * 0.5)
			var g_tr: TextureRect = _make_icon_rect(g_tex, Vector2(gsz, gsz))
			g_tr.position = Vector2(off, off)
			box.add_child(g_tr)
	if show_75_badge and not locked:
		var eff_pill: PanelContainer = PanelContainer.new()
		eff_pill.position = Vector2(sz - 22.0, sz - 12.0)
		eff_pill.size = Vector2(24.0, 13.0)
		eff_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eff_pill.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.09, 0.04, 0.96), UITheme.LOOT_RIM, 4, 1, 1, 0))
		var eff_l: Label = Label.new()
		eff_l.text = I18n.t("slot_eff_75_tag")
		eff_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eff_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		eff_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_outlined_label(eff_l, 8, UITheme.LOOT_TEXT, 1)
		eff_pill.add_child(eff_l)
		box.add_child(eff_pill)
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
	return UITheme.make_btn_style(base_col, border_col, radius, pad_x, pad_y, pressed)

func _pick_storybook_palette(accent: Color) -> Array[Color]:
	return UITheme.pick_semantic_palette(accent)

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
	b.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", UITheme.LOOT_TEXT)
	b.add_theme_color_override("font_disabled_color", UITheme.TEXT_MUTED)
	b.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	b.add_theme_constant_override("outline_size", 2)
	var pal: Array[Color] = _pick_storybook_palette(accent)
	var bg: Color = pal[0]
	var bd: Color = pal[1]
	var rad: int = 10
	b.add_theme_stylebox_override("normal", _make_storybook_btn_style(bg, bd, rad, 12, 6, false))
	b.add_theme_stylebox_override("hover", _make_storybook_btn_style(bg.lightened(0.11), bd.lightened(0.12), rad, 12, 6, false))
	b.add_theme_stylebox_override("pressed", _make_storybook_btn_style(bg.darkened(0.14), bd.darkened(0.10), rad, 12, 6, true))
	b.add_theme_stylebox_override("disabled", _make_storybook_btn_style(Color(0.11, 0.13, 0.18, 0.84), Color(0.32, 0.35, 0.42, 0.72), rad, 12, 6, true))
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

func _make_mini_lock_icon(sz: float = 16.0) -> Control:
	var lk_ico: MiniLockIcon = MiniLockIcon.new()
	lk_ico.custom_minimum_size = Vector2(sz, sz)
	lk_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lk_ico

func _hide_info_popover() -> void:
	if _info_popover != null and is_instance_valid(_info_popover):
		_info_popover.hide_popover()

func _set_font_color_cached(ctrl: Control, col: Color, key: String = "font_color") -> void:
	if ctrl == null:
		return
	var mk: StringName = StringName("_cc_" + key)
	if ctrl.has_meta(mk) and (ctrl.get_meta(mk) as Color).is_equal_approx(col):
		return
	ctrl.set_meta(mk, col)
	ctrl.add_theme_color_override(key, col)

func _pop_tween(ctrl: Control, peak_scale: Vector2, tint: Color = Color.WHITE, up_dur: float = 0.10, down_dur: float = 0.16, prev_tween: Tween = null) -> Tween:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return prev_tween
	if prev_tween != null and prev_tween.is_valid():
		prev_tween.kill()
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw: Tween = create_tween()
	if tint != Color.WHITE:
		tw.set_parallel(true)
		tw.tween_property(ctrl, "scale", peak_scale, up_dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ctrl, "modulate", tint, up_dur)
		tw.chain().set_parallel(true)
		tw.tween_property(ctrl, "scale", Vector2.ONE, down_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(ctrl, "modulate", Color.WHITE, down_dur)
	else:
		tw.tween_property(ctrl, "scale", peak_scale, up_dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ctrl, "scale", Vector2.ONE, down_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return tw

func _close_modal_and_resume() -> void:
	_hide_info_popover()
	if battle_layer.visible and arena != null and not arena.is_relic_modal_open():
		arena.set_modal_pause(false)
	_clear_modals()
	if lobby_layer.visible:
		_refresh_lobby_incremental()

func _apply_challenge_btn_visual(btn: Button, state: String, accent: Color) -> void:
	if btn == null:
		return
	if btn.get_meta("ch_state", "") == state:
		if state == "ready":
			var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.0065)
			btn.modulate = Color(1.0 + 0.12 * pulse, 1.0 + 0.10 * pulse, 1.0 + 0.05 * pulse, 1.0)
		return
	btn.set_meta("ch_state", state)
	var pal: Array[Color] = _pick_storybook_palette(accent)
	var base_c: Color = pal[0]
	var rim_c: Color = pal[1]
	var rad: int = 10
	if state == "ready":
		var sb := UITheme.make_btn_style(base_c.lightened(0.08), UITheme.GOLD_BRIGHT, rad, 10, 5, false, Color(rim_c.r, rim_c.g, rim_c.b, 0.42), 7)
		btn.add_theme_stylebox_override("normal", sb)
		btn.modulate = Color.WHITE
	elif state == "done":
		btn.add_theme_stylebox_override("disabled", _make_storybook_btn_style(Color(0.09, 0.24, 0.16, 0.92), UITheme.EMERALD_RIM.darkened(0.25), rad, 10, 5, true))
		_set_font_color_cached(btn, UITheme.EMERALD_TEXT, "font_disabled_color")
		btn.modulate = Color.WHITE
	elif state == "cd":
		btn.add_theme_stylebox_override("disabled", _make_storybook_btn_style(base_c.darkened(0.45), UITheme.GOLD_MUTED, rad, 10, 5, true))
		_set_font_color_cached(btn, UITheme.TEXT_SECONDARY, "font_disabled_color")
		btn.modulate = Color(0.94, 0.94, 0.96, 0.96)
	else:
		btn.add_theme_stylebox_override("disabled", _make_storybook_btn_style(Color(0.09, 0.12, 0.17, 0.84), Color(0.32, 0.36, 0.44, 0.72), rad, 10, 5, true))
		_set_font_color_cached(btn, UITheme.TEXT_MUTED, "font_disabled_color")
		btn.modulate = Color(0.88, 0.90, 0.94, 0.82)

func _set_challenge_btn(btn: Button, txt: String, tip: String, is_disabled: bool, state: String, accent: Color) -> void:
	if btn == null:
		return
	if btn.text != txt:
		btn.text = txt
	if btn.tooltip_text != tip:
		btn.tooltip_text = tip
	if btn.disabled != is_disabled:
		btn.disabled = is_disabled
	_apply_challenge_btn_visual(btn, state, accent)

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
	arena.hud_dirty.connect(_on_arena_hud_dirty)
	battle_layer.add_child(arena)

	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(modal_layer)

	_info_popover = _InfoPopover.new()
	add_child(_info_popover)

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

func _on_arena_hud_dirty() -> void:
	_hud_dirty = true

func _show_toast(msg: String, col: Color = GOLD_TEXT) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if msg == "":
		toast_box.visible = false
		_toast_clear_wave = -1
		return
	_toast_clear_wave = arena.wave if (arena != null and not arena.in_wave and arena.wave > 0 and msg.contains("+") and msg.contains("G")) else -1
	var sm_t: Dictionary = _get_safe_margins()
	var top_y: float = float(sm_t["top"]) + 58.0
	var boss_active_t: bool = (hud_boss_wrap != null and (hud_boss_wrap.visible or (battle_layer != null and battle_layer.visible and arena != null and not arena.get_active_boss().is_empty())))
	if boss_active_t:
		top_y = maxf(top_y, hud_boss_wrap.offset_bottom + 6.0)
	if hud_wave_banner != null and hud_wave_banner.visible:
		top_y = maxf(top_y, hud_wave_banner.offset_bottom + 4.0)
	if hud_aim_banner != null and hud_aim_banner.visible:
		top_y = maxf(top_y, hud_aim_banner.offset_bottom + 4.0)
	var vp_h_t: float = get_viewport_rect().size.y if get_viewport() != null else 720.0
	if vp_h_t < _LayoutConstants.BP_COMPACT_H:
		top_y = minf(top_y, vp_h_t - float(sm_t["bottom"]) - 178.0)
	toast_box.offset_top = top_y
	toast_box.offset_bottom = top_y + 52.0
	var vp_w: float = get_viewport_rect().size.x if get_viewport() != null else 1280.0
	toast_label.custom_minimum_size = Vector2(minf(maxf(240.0, vp_w - 40.0), 440.0), 40.0)
	var ts: StyleBox = _make_ribbon_style(20, 6)
	if ts is StyleBoxFlat and col != GOLD_TEXT:
		var tsf: StyleBoxFlat = (ts as StyleBoxFlat).duplicate() as StyleBoxFlat
		tsf.border_color = col.lerp(UITheme.GOLD_RIM, 0.30)
		ts = tsf
	toast_label.add_theme_stylebox_override("normal", ts)
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	toast_label.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	toast_label.add_theme_constant_override("outline_size", 2)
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
	var cw: int = _campaign_waves()
	var is_abyss: bool = is_dual or wave_num > cw
	var wb_vpad: int = 4 if _LayoutConstants.is_compact_h(get_viewport().get_visible_rect().size) else 6
	if is_abyss:
		hud_wave_banner.add_theme_stylebox_override("panel", _make_abyss_parchment_style(14, wb_vpad))
	elif boss_id != "" and not boss_id.begins_with("anom:"):
		hud_wave_banner.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.14, 0.05, 0.07, 0.96), UITheme.CRIMSON_RIM, 12, 2, 14, wb_vpad, 10))
	else:
		hud_wave_banner.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_PANEL, UITheme.GOLD_BRIGHT, 12, 2, 14, wb_vpad, 9))
	var banner_title_col: Color = UITheme.LOOT_TEXT if is_abyss else UITheme.CRIMSON_TEXT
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
		hud_wave_banner_title.text = _clean_glyphs(I18n.tf("banner_boss_fmt", [wave_num, bname]))
		var sub_k: String = "banner_boss_sub_gen"
		if is_dual:
			sub_k = "banner_boss_sub_dual"
		elif I18n.DICT.has("banner_boss_sub_" + boss_id):
			sub_k = "banner_boss_sub_" + boss_id
		elif boss_id == "lich_lord":
			sub_k = "banner_boss_sub_lich"
		elif boss_id == "abom_boss":
			sub_k = "banner_boss_sub_regen"
		elif boss_id == "frost_wyrm":
			sub_k = "banner_boss_sub_flyer"
		hud_wave_banner_sub.text = _clean_glyphs(I18n.t(sub_k))
		var btex: Texture2D = _foe_portrait(boss_id)
		if hud_wave_banner_icon != null:
			hud_wave_banner_icon.texture = btex
			hud_wave_banner_icon.visible = btex != null
	else:
		hud_wave_banner_title.text = I18n.t("banner_endless_start")
		hud_wave_banner_sub.text = I18n.t("banner_endless_sub")
		if hud_wave_banner_icon != null:
			hud_wave_banner_icon.visible = false
	var compact_wb_s: bool = _LayoutConstants.is_compact_h(get_viewport().get_visible_rect().size)
	_style_outlined_label(hud_wave_banner_title, UITheme.FS_MIN if compact_wb_s else UITheme.FS_SMALL, banner_title_col, 2)
	_style_outlined_label(hud_wave_banner_sub, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 2)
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
	_hide_info_popover()
	if arena != null:
		arena.set_modal_pause(false)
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
	pc.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_WELL, UITheme.GOLD_MUTED, 10, 1, 10, 4, 3))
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
		_style_outlined_label(sl, 14, col, 2)
		hb.add_child(sl)
	var vl: Label = Label.new()
	vl.text = val_txt
	_style_outlined_label(vl, UITheme.FS_MIN, col if col != UITheme.TEXT_PRIMARY else UITheme.TEXT_PRIMARY, 2)
	hb.add_child(vl)
	pc.set_meta("val_lbl", vl)
	return pc

func _make_lobby_dock_icon_btn(icon_path: String, caption: String, on_click: Callable, badge_count: int = 0, badge_col: Color = CORAL_RED, badge_text: String = "", compact: bool = false, tip: String = "", btn_w: float = -1.0, badge_key: String = "") -> Control:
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
	ico_circle.custom_minimum_size = Vector2(36.0, 36.0) if compact else Vector2(42.0, 42.0)
	ico_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico_circle.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_CARD, UITheme.GOLD_RIM, 12 if compact else 14, 2, 5 if compact else 6, 5 if compact else 6, 4))
	ico_wrap.add_child(ico_circle)

	var tex: Texture2D = _get_tex(icon_path)
	if tex != null:
		ico_circle.add_child(_make_icon_rect(tex, Vector2(22.0, 22.0) if compact else Vector2(26.0, 26.0)))

	var b_pill: PanelContainer = PanelContainer.new()
	b_pill.position = Vector2(w_px - 26.0, 0.0) if compact else Vector2(44.0, 0.0)
	b_pill.custom_minimum_size = Vector2(20.0, 18.0)
	b_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_pill.add_theme_stylebox_override("panel", _make_style(badge_col, UITheme.GOLD_BRIGHT, 9, 1, 4, 1))
	var b_lbl: Label = Label.new()
	b_lbl.text = badge_text if badge_text != "" else ("99+" if badge_count > 99 else str(badge_count))
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(b_lbl, 12, Color.WHITE, 2)
	b_pill.add_child(b_lbl)
	b_pill.visible = (badge_count > 0 or badge_text != "")
	box.add_child(b_pill)
	if badge_key != "":
		_lobby_dock_badges[badge_key] = {"pill": b_pill, "lbl": b_lbl}

	var lbl: Label = Label.new()
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_outlined_label(lbl, 12 if (btn_w > 0.0 and btn_w <= 54.0) else UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl)

	var hit: Button = Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tip != "":
		hit.tooltip_text = tip
	hit.add_theme_stylebox_override("hover", _make_style(Color(0.96, 0.82, 0.42, 0.12), UITheme.GOLD_BRIGHT, 12, 1, 0, 0))
	hit.add_theme_stylebox_override("pressed", _make_style(Color(0.96, 0.82, 0.42, 0.22), UITheme.GOLD_BRIGHT, 12, 1, 0, 0))
	hit.pressed.connect(on_click)
	box.add_child(hit)
	_attach_press_bounce(hit, box)
	return box

static func _asc_reward_pct(asc_lv: int) -> int:
	return Arena.get_ascension_reward_pct(asc_lv)

func _is_first_run_lobby() -> bool:
	for ch_i in range(GameData.CHAPTERS.size()):
		if int(GameData.best_waves.get(ch_i, 0)) > 0:
			return false
	return not GameData.has_battle_checkpoint()

func _compute_lobby_badges(ignore_first_run_quiet: bool = false) -> Dictionary:
	if not ignore_first_run_quiet and _is_first_run_lobby():
		return {
			"key_total": 0,
			"has_gem_over": false,
			"shrine_ready": 0,
			"patrol_ready": false,
			"signin_ready": false,
		}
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
	return {
		"key_total": key_total_l,
		"has_gem_over": has_gem_over_l,
		"shrine_ready": shrine_ready_l,
		"patrol_ready": patrol_ready_l,
		"signin_ready": signin_ready_l,
	}

func _update_lobby_badge_node(key: String, count: int, col: Color, txt: String) -> void:
	if not _lobby_dock_badges.has(key):
		return
	var entry: Dictionary = _lobby_dock_badges[key]
	var pill: PanelContainer = entry["pill"]
	var lbl: Label = entry["lbl"]
	if not is_instance_valid(pill) or not is_instance_valid(lbl):
		return
	var show_b: bool = (count > 0 or txt != "")
	pill.visible = show_b
	if show_b:
		lbl.text = txt if txt != "" else ("99+" if count > 99 else str(count))
		pill.add_theme_stylebox_override("panel", _make_style(col, UITheme.GOLD_BRIGHT, 9, 1, 4, 1))

func _refresh_lobby_incremental() -> void:
	if lobby_layer == null or not lobby_layer.visible:
		return
	var cur_has_am: bool = (GameData.selected_ascension > 0 or GameData.active_mutators.size() > 0)
	var cur_has_resume: bool = GameData.has_battle_checkpoint()
	if (
		_lobby_cp_lbl == null or not is_instance_valid(_lobby_cp_lbl)
		or GameData.selected_hero != _lobby_built_hero
		or cur_has_am != _lobby_built_has_am
		or cur_has_resume != _lobby_built_has_resume
		or GameData.selected_ascension != _lobby_built_asc
		or GameData.active_mutators.size() != _lobby_built_mut_cnt
		or GemSystem.active_preset != _lobby_built_preset
	):
		_rebuild_lobby_ui()
		return
	var cur_cp_l: int = GameData.get_combat_power()
	_lobby_cp_lbl.text = "%d" % cur_cp_l
	if is_instance_valid(_lobby_soul_lbl):
		_lobby_soul_lbl.text = str(GameData.souls)
	if is_instance_valid(_lobby_dust_lbl):
		_lobby_dust_lbl.text = str(GameData.stardust)
	if is_instance_valid(_lobby_key_lbl):
		_lobby_key_lbl.text = "%d / %d" % [GameData.silver_keys, GameData.gold_keys]
	var binfo: Dictionary = _compute_lobby_badges()
	var kt: int = int(binfo["key_total"])
	var gem_ov: bool = bool(binfo["has_gem_over"])
	_update_lobby_badge_node("forge", kt, CORAL_RED if kt > 0 else Color(0.86, 0.56, 0.12), "" if kt > 0 else ("!" if gem_ov else ""))
	_update_lobby_badge_node("shrine", int(binfo["shrine_ready"]), CORAL_RED, "")
	var pr: bool = bool(binfo["patrol_ready"])
	_update_lobby_badge_node("patrol", 1 if pr else 0, Color(0.24, 0.66, 0.30), "●" if pr else "")
	var sr_f: bool = bool(binfo["signin_ready"])
	_update_lobby_badge_node("signin", 1 if sr_f else 0, CORAL_RED, "!" if sr_f else "")
	if is_instance_valid(_lobby_cp_tag_lbl):
		var sel_meta: Dictionary = GameData.CHAPTERS[selected_chapter]
		var rec_cp_l: int = int(sel_meta["rec_cp"])
		var cp_ready: bool = cur_cp_l >= int(rec_cp_l * 0.95)
		var sel_bw: int = int(GameData.best_waves.get(selected_chapter, 0))
		var cw_card: int = _campaign_waves()
		var bw_sfx: String = ""
		if sel_bw > cw_card:
			bw_sfx = " · ✦ W%d" % sel_bw
		elif sel_bw >= cw_card:
			bw_sfx = " · ★ W%d" % cw_card
		elif sel_bw > 0:
			bw_sfx = " · ◆ W%d/%d" % [sel_bw, cw_card]
		_lobby_cp_tag_lbl.text = "%s %d (%s)%s" % [I18n.t("rec_cp"), rec_cp_l, I18n.t("lobby_cp_ready" if cp_ready else "lobby_cp_warn"), bw_sfx]
		_lobby_cp_tag_lbl.tooltip_text = _lobby_cp_tag_lbl.text
		_set_font_color_cached(_lobby_cp_tag_lbl, UITheme.EMERALD_TEXT if cp_ready else UITheme.TEXT_WARM_AMBER)
	if is_instance_valid(_lobby_vault_btn):
		var sel_unlocked: bool = GameData.is_chapter_unlocked(selected_chapter)
		_lobby_vault_btn.text = "%s %d/%d" % [I18n.t("vault_short"), GameData.vault_tickets, GameData.VAULT_DAILY_TICKETS]
		_lobby_vault_btn.disabled = (not sel_unlocked) or GameData.vault_tickets <= 0
	if is_instance_valid(_lobby_mut_btn):
		_lobby_mut_btn.text = "%s (%d)" % [I18n.t("affix_short"), GameData.active_mutators.size()]

func _rebuild_lobby_ui() -> void:
	var prev_scroll: int = lobby_world_scroll.scroll_horizontal if (lobby_world_scroll != null and is_instance_valid(lobby_world_scroll)) else -1
	for c in lobby_layer.get_children():
		lobby_layer.remove_child(c)
		c.queue_free()
	lobby_world_scroll = null
	_lobby_dock_badges.clear()
	_lobby_cp_lbl = null
	_lobby_soul_lbl = null
	_lobby_dust_lbl = null
	_lobby_key_lbl = null
	_lobby_cp_tag_lbl = null
	_lobby_vault_btn = null
	_lobby_mut_btn = null

	var sm: Dictionary = _get_safe_margins()
	_last_safe_margins = sm.duplicate()
	var sl: int = int(sm["left"])
	var sr: int = int(sm["right"])
	var st_top: int = int(sm["top"])
	var sb_bot: int = int(sm["bottom"])
	var vp_sz: Vector2 = get_viewport_rect().size
	var vp_h: float = maxf(320.0, vp_sz.y)
	var compact_h: bool = _LayoutConstants.is_compact_h(vp_sz)
	var ch_count: int = GameData.CHAPTERS.size()
	selected_chapter = clampi(selected_chapter, 0, maxi(0, ch_count - 1))
	_lobby_built_hero = GameData.selected_hero
	_lobby_built_has_am = (GameData.selected_ascension > 0 or GameData.active_mutators.size() > 0)
	_lobby_built_has_resume = GameData.has_battle_checkpoint()
	_lobby_built_asc = GameData.selected_ascension
	_lobby_built_mut_cnt = GameData.active_mutators.size()
	_lobby_built_preset = GemSystem.active_preset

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
		sub_pill.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_DEEP, UITheme.GOLD_MUTED, 10, 1, 10, 2, 3))
		tag_vb.add_child(sub_pill)

		var cw_lobby: int = _campaign_waves()
		var sub_l: Label = Label.new()
		if not unlocked:
			sub_l.text = I18n.t("lobby_locked_tip")
			sub_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		elif bw > cw_lobby:
			sub_l.text = "✦ W%d" % bw
			sub_l.add_theme_color_override("font_color", UITheme.ARCANE_TEXT)
		elif bw >= cw_lobby:
			sub_l.text = "★ W%d" % cw_lobby
			sub_l.add_theme_color_override("font_color", UITheme.LOOT_TEXT)
		else:
			sub_l.text = "◆ W%d/%d" % [bw, cw_lobby]
			sub_l.add_theme_color_override("font_color", UITheme.EMERALD_TEXT)
		sub_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
		node_btn.tooltip_text = ("%s (%s W%d)" % [node_ch_nm, I18n.t("best_wave"), bw]) if (unlocked and bw > 0) else (node_ch_nm if unlocked else I18n.t("lobby_locked_tip"))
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
				_show_toast(I18n.t("lobby_locked_tip"), Color(1.0, 0.78, 0.36))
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
	# 2. TOP BAR: Sleek Obsidian & Antique Gold Command Header
	# =========================================================================
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = float(sl)
	top_bar.offset_right = -float(sr)
	top_bar.offset_top = float(st_top + 2)
	top_bar.offset_bottom = float(st_top + 54)
	top_bar.add_theme_stylebox_override("panel", _make_ivory_ribbon_style(14, 5))
	lobby_layer.add_child(top_bar)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 4 if _LayoutConstants.is_tiny(vp_sz) else 8)
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_hb)

	var crest_tex: Texture2D = _get_tex("res://assets/ui/crest_gold.png")
	if crest_tex != null and vp_sz.x >= _LayoutConstants.BP_CREST_MIN:
		top_hb.add_child(_make_icon_rect(crest_tex, Vector2(36.0, 36.0)))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 0)
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = I18n.t("game_title")
	_style_outlined_label(title_lbl, UITheme.FS_MIN if _LayoutConstants.is_tiny(vp_sz) else (UITheme.FS_BODY if (compact_h or _LayoutConstants.is_medium(vp_sz)) else 20), UITheme.LOOT_TEXT, 2)
	if compact_h or _LayoutConstants.is_medium(vp_sz):
		title_lbl.clip_text = true
		title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "%s · %s" % [I18n.t("version_tag"), _clean_glyphs(I18n.t(GameData.highest_endless_title))]
	sub_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	sub_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	sub_lbl.clip_text = true
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub_lbl.visible = not compact_h and not _LayoutConstants.is_narrow_lobby(vp_sz)
	title_vb.add_child(sub_lbl)

	var cp_chip: PanelContainer = _make_lobby_ivory_chip("res://assets/ui/kr2_talent_atk.png", "✦", "%d" % GameData.get_combat_power(), UITheme.EMERALD_TEXT)
	cp_chip.tooltip_text = I18n.t("lobby_cp_tip")
	_lobby_cp_lbl = cp_chip.get_meta("val_lbl") as Label
	top_hb.add_child(cp_chip)
	var soul_chip: PanelContainer = _make_lobby_ivory_chip("res://assets/sprites/loot/loot_rune.png", "◈", str(GameData.souls), UITheme.ARCANE_TEXT)
	soul_chip.tooltip_text = I18n.t("lobby_souls_tip")
	_lobby_soul_lbl = soul_chip.get_meta("val_lbl") as Label
	top_hb.add_child(soul_chip)
	var dust_chip: PanelContainer = _make_lobby_ivory_chip("res://assets/ui/kr2_star_full.png", "★", str(GameData.stardust), UITheme.LOOT_TEXT)
	dust_chip.tooltip_text = I18n.t("lobby_dust_tip")
	_lobby_dust_lbl = dust_chip.get_meta("val_lbl") as Label
	top_hb.add_child(dust_chip)
	var key_chip: PanelContainer = _make_lobby_ivory_chip("res://assets/ui/chest_silver.png", "🗝", "%d / %d" % [GameData.silver_keys, GameData.gold_keys], UITheme.ICE_TEXT)
	key_chip.tooltip_text = I18n.t("lobby_keys_tip")
	_lobby_key_lbl = key_chip.get_meta("val_lbl") as Label
	top_hb.add_child(key_chip)

	var lang_b: Button = _make_ivory_round_btn(I18n.t("lang_btn"), 48.0, UITheme.FS_MIN)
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

	# Map Index Pill Track (>=48px touch hitbox per chapter dot while staying sleek visually)
	var page_pill: PanelContainer = PanelContainer.new()
	if compact_h:
		page_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
		page_pill.offset_left = -104.0
		page_pill.offset_right = 104.0
		page_pill.offset_top = float(st_top + 56)
		page_pill.offset_bottom = float(st_top + 104)
	else:
		page_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		page_pill.offset_left = -114.0
		page_pill.offset_right = 114.0
		page_pill.offset_top = -float(sb_bot + 146)
		page_pill.offset_bottom = -float(sb_bot + 92)
	page_pill.add_theme_stylebox_override("panel", _make_ivory_pill_style(8, 0, false))
	lobby_layer.add_child(page_pill)

	var page_hb: HBoxContainer = HBoxContainer.new()
	page_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	page_hb.add_theme_constant_override("separation", 2)
	page_pill.add_child(page_hb)

	var cw_dots: int = _campaign_waves()
	for tier in range(ch_count):
		var is_cur: bool = (tier == selected_chapter)
		var dot_wrap: Control = Control.new()
		dot_wrap.custom_minimum_size = Vector2(UITheme.TOUCH_MIN, UITheme.TOUCH_MIN)
		page_hb.add_child(dot_wrap)

		var dot_vis: PanelContainer = PanelContainer.new()
		var vis_sz: Vector2 = Vector2(32.0, 30.0) if compact_h else Vector2(36.0, 34.0)
		dot_vis.position = (Vector2(UITheme.TOUCH_MIN, UITheme.TOUCH_MIN) - vis_sz) * 0.5
		dot_vis.size = vis_sz
		dot_vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot_wrap.add_child(dot_vis)

		var dot_lbl: Label = Label.new()
		dot_lbl.text = str(tier + 1)
		dot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		dot_vis.add_child(dot_lbl)

		if is_cur:
			dot_lbl.add_theme_color_override("font_color", Color.WHITE)
			dot_vis.add_theme_stylebox_override("panel", _make_style(UITheme.EMERALD_BG, UITheme.GOLD_BRIGHT, 10, 2, 0, 0))
		else:
			var dot_unl: bool = GameData.is_chapter_unlocked(tier)
			var dot_bw: int = int(GameData.best_waves.get(tier, 0))
			var dot_bdr: Color = UITheme.ARCANE_RIM if dot_bw > cw_dots else (UITheme.GOLD_BRIGHT if dot_bw >= cw_dots else UITheme.GOLD_MUTED)
			var dot_bw_px: int = 2 if dot_bw >= cw_dots else 1
			dot_lbl.add_theme_color_override("font_color", UITheme.ARCANE_TEXT if dot_bw > cw_dots else UITheme.TEXT_PRIMARY)
			dot_vis.add_theme_stylebox_override("panel", _make_style(UITheme.OBSIDIAN_WELL, dot_bdr, 10, dot_bw_px, 0, 0))
			if not dot_unl:
				dot_vis.modulate.a = 0.52

		var dot_b: Button = Button.new()
		dot_b.set_anchors_preset(Control.PRESET_FULL_RECT)
		dot_b.custom_minimum_size = Vector2(UITheme.TOUCH_MIN, UITheme.TOUCH_MIN)
		dot_b.flat = true
		dot_b.focus_mode = Control.FOCUS_NONE
		dot_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var dot_ch_nm: String = I18n.pick(GameData.CHAPTERS[tier], "name")
		var dot_bw_tip: int = int(GameData.best_waves.get(tier, 0))
		dot_b.tooltip_text = "%s (%s W%d)" % [dot_ch_nm, I18n.t("best_wave"), dot_bw_tip] if dot_bw_tip > 0 else dot_ch_nm
		dot_b.add_theme_stylebox_override("hover", _make_style(Color(0.96, 0.82, 0.42, 0.14), UITheme.GOLD_RIM, 12, 1, 0, 0))
		dot_b.add_theme_stylebox_override("pressed", _make_style(Color(0.96, 0.82, 0.42, 0.24), UITheme.GOLD_BRIGHT, 12, 1, 0, 0))
		var t_idx: int = tier
		dot_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("click", -5.0)
			selected_chapter = t_idx
			_rebuild_lobby_ui()
			_scroll_lobby_world_to(t_idx, true)
		)
		dot_wrap.add_child(dot_b)

	var more_l: Label = Label.new()
	more_l.text = "···"
	more_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	more_l.add_theme_color_override("font_color", INK_MID)
	page_hb.add_child(more_l)

	# =========================================================================
	# 4. BOTTOM-LEFT: Ivy Hero Medallion + 4-Icon Floating Storybook Dock
	# =========================================================================
	var narrow_lobby: bool = compact_h or _LayoutConstants.is_narrow_lobby(vp_sz)
	var ultra_narrow_lobby: bool = _LayoutConstants.is_tiny(vp_sz)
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
	var d_pad_l: int = 34 if ultra_narrow_lobby else (38 if narrow_lobby else 44)
	var d_pad_r: int = 8 if ultra_narrow_lobby else (10 if narrow_lobby else 16)
	dock_bg.add_theme_stylebox_override("panel", UITheme.make_dock(d_pad_r, 4, d_pad_l, d_pad_r))
	bl_dock_wrap.add_child(dock_bg)

	var dock_hb: HBoxContainer = HBoxContainer.new()
	dock_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_hb.add_theme_constant_override("separation", 2)
	dock_bg.add_child(dock_hb)

	var binfo_l: Dictionary = _compute_lobby_badges()
	var key_total_l: int = int(binfo_l["key_total"])
	var has_gem_over_l: bool = bool(binfo_l["has_gem_over"])
	var shrine_ready_l: int = int(binfo_l["shrine_ready"])
	var patrol_ready_l: bool = bool(binfo_l["patrol_ready"])
	var signin_ready_l: bool = bool(binfo_l["signin_ready"])
	var dock_btn_w: float = 52.0 if ultra_narrow_lobby else -1.0
	var gem_ico_p: String = "res://assets/ui/kr2_gem_r4.png" if _get_tex("res://assets/ui/kr2_gem_r4.png") != null else "res://assets/ui/chest_gold.png"
	dock_hb.add_child(_make_lobby_dock_icon_btn(gem_ico_p, I18n.t("dock_forge"), func () -> void:
		AudioManager.play_sfx("click")
		_open_gem_workshop_modal()
	, key_total_l, CORAL_RED if key_total_l > 0 else Color(0.86, 0.56, 0.12), "" if key_total_l > 0 else ("!" if has_gem_over_l else ""), narrow_lobby, I18n.t("lobby_dock_forge_tip"), dock_btn_w, "forge"))
	dock_hb.add_child(_make_lobby_dock_icon_btn("res://assets/ui/crest_gold.png", I18n.t("dock_shrine"), func () -> void:
		AudioManager.play_sfx("click")
		_open_shrine_modal()
	, shrine_ready_l, CORAL_RED, "", narrow_lobby, I18n.t("lobby_dock_shrine_tip"), dock_btn_w, "shrine"))
	var pat_ico_p: String = "res://assets/ui/kr2_hourglass.png" if _get_tex("res://assets/ui/kr2_hourglass.png") != null else "res://assets/sprites/loot/loot_rune.png"
	dock_hb.add_child(_make_lobby_dock_icon_btn(pat_ico_p, I18n.t("dock_patrol"), func () -> void:
		AudioManager.play_sfx("click")
		_open_patrol_modal()
	, 1 if patrol_ready_l else 0, Color(0.24, 0.66, 0.30), "●" if patrol_ready_l else "", narrow_lobby, I18n.t("lobby_dock_patrol_tip"), dock_btn_w, "patrol"))
	dock_hb.add_child(_make_lobby_dock_icon_btn("res://assets/ui/chest_open.png", I18n.t("dock_signin"), func () -> void:
		AudioManager.play_sfx("click")
		_open_carnival_modal()
	, 1 if signin_ready_l else 0, CORAL_RED, "!" if signin_ready_l else "", narrow_lobby, I18n.t("lobby_dock_signin_tip"), dock_btn_w, "signin"))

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
	hero_chip.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_PANEL, UITheme.GOLD_RIM, 10, 1, 10, 4, 4))
	hero_chip.mouse_filter = Control.MOUSE_FILTER_PASS
	ready_strip.add_child(hero_chip)
	var hero_chip_l: Label = Label.new()
	var h_nm_short: String = I18n.pick(hmeta, "name")
	if narrow_lobby and h_nm_short.contains(" "):
		h_nm_short = h_nm_short.split(" ")[0]
	hero_chip_l.text = "★ %s" % h_nm_short
	if narrow_lobby:
		hero_chip_l.clip_text = true
		hero_chip_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_chip.tooltip_text = "★ %s" % I18n.pick(hmeta, "name")
	_style_outlined_label(hero_chip_l, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 2)
	hero_chip_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_chip.add_child(hero_chip_l)

	var preset_ch: String = "A" if GemSystem.active_preset == 0 else "B"
	var preset_b: Button = _make_ivory_round_btn("◆ %s" % preset_ch, 48.0, UITheme.FS_MIN)
	preset_b.custom_minimum_size = Vector2(54.0 if ultra_narrow_lobby else 64.0, 48.0)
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

	var comb_info: Dictionary = Arena.get_combined_reward_pct(GameData.selected_ascension, GameData.active_mutators)
	var comb_s_mul: float = float(comb_info.get("soul_total_mul", 1.0))
	var comb_d_mul: float = float(comb_info.get("dust_total_mul", 1.0))
	var comb_tip: String = I18n.tf("lobby_reward_mult_tip_fmt", [comb_s_mul, comb_d_mul])
	if GameData.selected_ascension > 0 or GameData.active_mutators.size() > 0:
		var am_chip: Button = Button.new()
		am_chip.custom_minimum_size = Vector2(0.0, 48.0)
		if ultra_narrow_lobby:
			am_chip.text = I18n.tf("lobby_am_chip_ultra_fmt", [GameData.selected_ascension, GameData.active_mutators.size(), comb_s_mul])
		elif narrow_lobby:
			am_chip.text = I18n.tf("lobby_am_chip_narrow_fmt", [GameData.selected_ascension, GameData.active_mutators.size(), comb_s_mul])
		else:
			am_chip.text = _clean_glyphs(I18n.tf("lobby_ready_asc_mut_fmt", [GameData.selected_ascension, GameData.active_mutators.size()])) + (" · ◈×%.1f" % comb_s_mul)
		if narrow_lobby:
			am_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			am_chip.custom_minimum_size = Vector2(96.0, 48.0)
			am_chip.clip_text = true
			am_chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		am_chip.focus_mode = Control.FOCUS_NONE
		am_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		am_chip.tooltip_text = I18n.t("lobby_mut_tip") + "\n" + comb_tip
		am_chip.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		am_chip.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
		am_chip.add_theme_color_override("font_hover_color", Color.WHITE)
		am_chip.add_theme_stylebox_override("normal", _make_style(Color(0.24, 0.07, 0.10, 0.95), UITheme.CRIMSON_RIM, 10, 2, 7 if narrow_lobby else 9, 4))
		am_chip.add_theme_stylebox_override("hover", _make_style(Color(0.32, 0.10, 0.14, 0.98), UITheme.CRIMSON_RIM, 10, 2, 7 if narrow_lobby else 9, 4))
		am_chip.add_theme_stylebox_override("pressed", _make_style(Color(0.18, 0.05, 0.08, 0.98), UITheme.CRIMSON_RIM, 10, 2, 7 if narrow_lobby else 9, 4))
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
	launch_card.offset_left = -float(sr + (292 if ultra_narrow_lobby else (344 if narrow_lobby else 412)))
	launch_card.offset_right = -float(sr)
	var lc_bot_pad: float = float(sb_bot + (6 if compact_h else 10))
	launch_card.offset_bottom = -lc_bot_pad
	launch_card.offset_top = -lc_bot_pad
	launch_card.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_DEEP, UITheme.GOLD_RIM, 14, 2, 12 if ultra_narrow_lobby else 14, 8 if compact_h else 12, 14))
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
	_style_outlined_label(ch_title, UITheme.FS_MIN if compact_h else UITheme.FS_BODY, UITheme.LOOT_TEXT, 2)
	ch_hdr.add_child(ch_title)

	if GameData.max_ascension_unlocked > 0:
		var asc_i: int = GameData.selected_ascension
		var asc_pct_v: int = _asc_reward_pct(asc_i)
		var asc_txt: String = I18n.t("asc_normal") if asc_i == 0 else I18n.tf("asc_short_fmt", [asc_i, asc_pct_v])
		var asc_h: float = 48.0
		var asc_w: float = 104.0 if ultra_narrow_lobby else (112.0 if compact_h else 132.0)
		var asc_b: Button = _make_btn(asc_txt, Vector2(asc_w, asc_h), Color(0.68, 0.20, 0.18) if asc_i > 0 else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
		asc_b.custom_minimum_size = Vector2(asc_w, asc_h)
		asc_b.clip_text = true
		asc_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		asc_b.tooltip_text = (I18n.t("asc_normal") if asc_i == 0 else I18n.tf("asc_tier_fmt", [asc_i, asc_pct_v])) + "\n" + I18n.t("lobby_asc_tip") + "\n" + comb_tip
		asc_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			GameData.selected_ascension = (GameData.selected_ascension + 1) % (GameData.max_ascension_unlocked + 1)
			GameData.save_data()
			_rebuild_lobby_ui()
		)
		ch_hdr.add_child(asc_b)
	var cur_cp_l: int = GameData.get_combat_power()
	var rec_cp_l: int = int(sel_meta["rec_cp"])
	var cp_ready: bool = cur_cp_l >= int(rec_cp_l * 0.95)
	var cp_tag: Label = Label.new()
	var cw_card: int = _campaign_waves()
	var bw_sfx: String = ""
	if sel_bw > cw_card:
		bw_sfx = " · ✦ W%d" % sel_bw
	elif sel_bw >= cw_card:
		bw_sfx = " · ★ W%d" % cw_card
	elif sel_bw > 0:
		bw_sfx = " · ◆ W%d/%d" % [sel_bw, cw_card]
	cp_tag.text = "%s %d (%s)%s" % [I18n.t("rec_cp"), rec_cp_l, I18n.t("lobby_cp_ready" if cp_ready else "lobby_cp_warn"), bw_sfx]
	cp_tag.clip_text = true
	cp_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cp_tag.mouse_filter = Control.MOUSE_FILTER_PASS
	cp_tag.tooltip_text = cp_tag.text
	cp_tag.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	cp_tag.add_theme_color_override("font_color", UITheme.EMERALD_TEXT if cp_ready else UITheme.TEXT_WARM_AMBER)
	_lobby_cp_tag_lbl = cp_tag
	lvb.add_child(cp_tag)

	# Subtitle: Biome feature tag (hidden on compact_h to keep card uncluttered)
	if not compact_h:
		var rtag_lbl: Label = Label.new()
		rtag_lbl.text = _clean_glyphs(I18n.pick(sel_meta, "ring_tag") if sel_meta.has("ring_tag") else I18n.pick(sel_meta, "desc"))
		rtag_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		rtag_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		lvb.add_child(rtag_lbl)

	# Middle Row: Featured Chapter Boss Portraits + Visual Loot Icons + Compact Vault/Affix Chips
	var mid_info: HBoxContainer = HBoxContainer.new()
	mid_info.add_theme_constant_override("separation", 10)
	mid_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_child(mid_info)

	# Chapter Boss Showcase Strip (supports all 8 independent bosses!)
	var boss_box: HBoxContainer = HBoxContainer.new()
	boss_box.add_theme_constant_override("separation", 6)
	boss_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_info.add_child(boss_box)

	var all_campaign_bosses: Array[String] = ["infernal", "abom_boss", "dreadlord", "frost_wyrm", "pit_lord", "magma_titan", "void_reaper", "lich_lord"]
	var ch_boss_ids: Array = [
		["infernal", "abom_boss", "dreadlord"],
		["frost_wyrm", "pit_lord", "magma_titan"],
		["lich_lord", "void_reaper", "magma_titan"]
	][clampi(selected_chapter, 0, 2)]
	var roster_lines: PackedStringArray = PackedStringArray()
	for r_idx in range(all_campaign_bosses.size()):
		var r_bid: String = all_campaign_bosses[r_idx]
		if GameData.ENEMIES.has(r_bid):
			roster_lines.append("W%d %s" % [(r_idx + 1) * 5, I18n.pick(GameData.ENEMIES[r_bid], "name")])
	var full_boss_tip: String = "8 BOSS (W5-W40):\n" + " · ".join(roster_lines)
	var primary_boss_id: String = str(ch_boss_ids[0])
	var boss_ico: Texture2D = _foe_portrait(primary_boss_id)
	if boss_ico == null:
		boss_ico = _get_strip_icon(str(sel_meta.get("boss_sprite", "res://assets/sprites/enemies/infernal_walk.png")))
	if boss_ico != null:
		var b_pan: PanelContainer = PanelContainer.new()
		b_pan.custom_minimum_size = Vector2(44.0, 44.0) if compact_h else Vector2(54.0, 54.0)
		b_pan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b_pan.mouse_filter = Control.MOUSE_FILTER_PASS
		b_pan.tooltip_text = "%s\n%s\n%s" % [I18n.pick(sel_meta, "boss_label"), I18n.t("codex_hint_" + primary_boss_id), full_boss_tip]
		b_pan.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.14, 0.06, 0.08, 0.96), UITheme.CRIMSON_RIM, 10, 2, 3 if compact_h else 4, 3 if compact_h else 4, 4))
		b_pan.add_child(_make_icon_rect(boss_ico, Vector2(36.0, 36.0) if compact_h else Vector2(44.0, 44.0)))
		boss_box.add_child(b_pan)

	var boss_txt_vb: VBoxContainer = VBoxContainer.new()
	boss_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	boss_txt_vb.add_theme_constant_override("separation", 3)
	boss_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_box.add_child(boss_txt_vb)

	var bl_nm: Label = Label.new()
	bl_nm.text = ("★ 8 BOSS" if ultra_narrow_lobby else ("★ " + I18n.pick(sel_meta, "boss_label")))
	bl_nm.clip_text = true
	bl_nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bl_nm.tooltip_text = "%s\n%s" % [I18n.pick(sel_meta, "boss_label"), full_boss_tip]
	bl_nm.mouse_filter = Control.MOUSE_FILTER_PASS
	bl_nm.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	bl_nm.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
	boss_txt_vb.add_child(bl_nm)

	# Mini Partner Bosses + 8-Boss Roster Pill + Visual Loot Icon Strip
	var loot_hb: HBoxContainer = HBoxContainer.new()
	loot_hb.add_theme_constant_override("separation", 4)
	boss_txt_vb.add_child(loot_hb)
	for bi_idx in range(1, ch_boss_ids.size()):
		var bid_m: String = str(ch_boss_ids[bi_idx])
		if not GameData.ENEMIES.has(bid_m):
			continue
		var bt_m: Texture2D = _foe_portrait(bid_m)
		if bt_m != null:
			var bm_slot: PanelContainer = PanelContainer.new()
			bm_slot.custom_minimum_size = Vector2(28.0, 28.0) if compact_h else Vector2(30.0, 30.0)
			bm_slot.mouse_filter = Control.MOUSE_FILTER_PASS
			bm_slot.tooltip_text = "%s\n%s" % [I18n.pick(GameData.ENEMIES[bid_m], "name"), I18n.t("codex_hint_" + bid_m)]
			bm_slot.add_theme_stylebox_override("panel", UITheme.make_well(2, 2, UITheme.CRIMSON_RIM.darkened(0.25), 7))
			var bm_tr: TextureRect = _make_icon_rect(bt_m, Vector2(22.0, 22.0) if compact_h else Vector2(24.0, 24.0))
			bm_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			bm_slot.add_child(bm_tr)
			loot_hb.add_child(bm_slot)
	var b8_pill: PanelContainer = PanelContainer.new()
	b8_pill.custom_minimum_size = Vector2(28.0, 28.0) if compact_h else Vector2(30.0, 30.0)
	b8_pill.mouse_filter = Control.MOUSE_FILTER_PASS
	b8_pill.tooltip_text = full_boss_tip
	b8_pill.add_theme_stylebox_override("panel", UITheme.make_well(2, 2, UITheme.CRIMSON_RIM, 7))
	var b8_l: Label = Label.new()
	b8_l.text = "×8"
	b8_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b8_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(b8_l, 10, UITheme.CRIMSON_TEXT, 1)
	b8_pill.add_child(b8_l)
	loot_hb.add_child(b8_pill)
	var l_icons: Array = sel_meta.get("loot_icons", ["res://assets/ui/kr2_gem_r2.png", "res://assets/ui/chest_silver.png", "res://assets/sprites/loot/loot_rune.png"])
	for lp in l_icons:
		var lp_s: String = str(lp)
		var l_slot: PanelContainer = PanelContainer.new()
		l_slot.custom_minimum_size = Vector2(30.0, 30.0)
		l_slot.mouse_filter = Control.MOUSE_FILTER_PASS
		l_slot.tooltip_text = I18n.t("lobby_loot_gem_tip" if lp_s.contains("gem") else ("lobby_loot_key_tip" if lp_s.contains("chest") else "lobby_loot_soul_tip"))
		l_slot.add_theme_stylebox_override("panel", UITheme.make_well(3, 3, UITheme.GOLD_MUTED, 7))
		var lt: Texture2D = _get_tex(lp_s)
		if lt != null:
			l_slot.add_child(_make_icon_rect(lt, Vector2(22.0, 22.0)))
		loot_hb.add_child(l_slot)

	# Compact Vault & Affix Quick Chips (right side of middle row)
	var side_pills: VBoxContainer = VBoxContainer.new()
	side_pills.alignment = BoxContainer.ALIGNMENT_CENTER
	side_pills.add_theme_constant_override("separation", 4)
	mid_info.add_child(side_pills)

	var sp_h: float = 36.0 if compact_h else 48.0
	var vault_b: Button = _make_ivory_round_btn("%s %d/%d" % [I18n.t("vault_short"), GameData.vault_tickets, GameData.VAULT_DAILY_TICKETS], sp_h, UITheme.FS_MIN)
	vault_b.icon = _get_tex("res://assets/ui/kr_coin_pouch.png")
	vault_b.expand_icon = true
	vault_b.add_theme_constant_override("icon_max_width", 18)
	vault_b.custom_minimum_size = Vector2(104.0, sp_h)
	vault_b.clip_text = true
	vault_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vault_b.tooltip_text = I18n.t("lobby_locked_tip") if not sel_unlocked else (I18n.t("lobby_vault_tip") if GameData.vault_tickets > 0 else I18n.t("lobby_vault_empty_tip"))
	vault_b.disabled = (not sel_unlocked) or GameData.vault_tickets <= 0
	vault_b.pressed.connect(func () -> void:
		if sel_unlocked and GameData.vault_tickets > 0:
			GameData.vault_tickets -= 1
			GameData.save_data()
			AudioManager.play_sfx("coin")
			_enter_battle(selected_chapter, false, true)
	)
	_attach_press_bounce(vault_b)
	_lobby_vault_btn = vault_b
	side_pills.add_child(vault_b)

	var mut_b: Button = _make_ivory_round_btn("%s (%d)" % [I18n.t("affix_short"), GameData.active_mutators.size()], sp_h, UITheme.FS_MIN)
	mut_b.icon = _get_tex("res://assets/ui/kr2_mutator_skull.png")
	mut_b.expand_icon = true
	mut_b.add_theme_constant_override("icon_max_width", 18)
	mut_b.custom_minimum_size = Vector2(104.0, sp_h)
	mut_b.clip_text = true
	mut_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mut_b.tooltip_text = I18n.t("lobby_mut_tip") + "\n" + comb_tip
	if GameData.active_mutators.size() > 0:
		mut_b.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
		mut_b.add_theme_stylebox_override("normal", _make_style(Color(0.24, 0.07, 0.10, 0.96), UITheme.CRIMSON_RIM, 12, 2, 10, 4))
		mut_b.add_theme_stylebox_override("hover", _make_style(Color(0.32, 0.10, 0.14, 0.99), UITheme.CRIMSON_RIM, 12, 2, 10, 4))
	mut_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_mutator_modal()
	)
	_attach_press_bounce(mut_b)
	_lobby_mut_btn = mut_b
	side_pills.add_child(mut_b)

	# Bottom Primary CTA Row: Prominent PLAY + CONTINUE / ENDLESS
	var cta_hb: HBoxContainer = HBoxContainer.new()
	cta_hb.add_theme_constant_override("separation", 6 if compact_h else 8)
	lvb.add_child(cta_hb)

	var play_btn_txt: String = _clean_glyphs(I18n.t("start_campaign"))
	var play_btn: Button = _make_btn(
		play_btn_txt,
		Vector2(104.0 if compact_h else 146.0, 48.0),
		Color(0.20, 0.62, 0.28) if sel_unlocked else Color(0.2, 0.2, 0.2),
		UITheme.FS_MIN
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
		var res_btn: Button = _make_btn(I18n.t("resume_battle"), Vector2(98.0 if compact_h else 128.0, 48.0), Color(0.76, 0.50, 0.14), UITheme.FS_MIN)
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
		var end_lbl: String = _clean_glyphs(I18n.t("direct_endless") if sel_cleared else I18n.t("direct_endless_locked"))
		if cw_card != 30 and end_lbl.contains("W30"):
			end_lbl = end_lbl.replace("W30", "W%d" % cw_card)
		var end_btn: Button = _make_btn(
			end_lbl,
			Vector2(104.0 if compact_h else 138.0, 48.0),
			Color(0.76, 0.20, 0.18) if sel_cleared else Color(0.2, 0.2, 0.2),
			UITheme.FS_MIN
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
	_hide_info_popover()
	_clear_modals()
	lobby_layer.visible = false
	battle_layer.visible = true
	_rebuild_battle_hud()
	arena.start_battle(tier, direct_endless, is_vault)
	_refresh_battle_hud()

func _rebuild_battle_hud() -> void:
	_cancel_held_skill()
	_hide_info_popover()
	_hud_dirty = false
	_force_live_text = true
	_live_hud_acc = 0.0
	_last_auto_wave = -1
	_last_auto_combat = -1
	_last_game_speed = -1.0
	_last_narrow_tog = -1
	_last_dps_btn_open = -1
	_last_anomaly_key = ""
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
	_last_safe_margins = sm.duplicate()
	var sl: int = int(sm["left"])
	var sr: int = int(sm["right"])
	var st_top: int = int(sm["top"])
	var sb_bot: int = int(sm["bottom"])

	# =========================================================================
	# 1. TOP-CENTER: Cozy Emerald Storybook Ivory Ribbon (Single-Row Slim HUD)
	#    Frees the entire top-left corner for maximum mobile battlefield view!
	# =========================================================================
	var vp_sz: Vector2 = get_viewport_rect().size
	var vp_w: float = vp_sz.x
	var compact_top: bool = _LayoutConstants.is_compact_top(vp_sz)
	var ultra_narrow_top: bool = _LayoutConstants.is_tiny(vp_sz)
	var top_wrap: Control = Control.new()
	if compact_top:
		top_wrap.set_anchors_preset(Control.PRESET_TOP_LEFT)
		top_wrap.offset_left = float(sl)
		top_wrap.offset_right = float(sl) + minf(548.0, vp_w - float(sl + sr) - 232.0)
	else:
		top_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
		top_wrap.offset_left = -336.0
		top_wrap.offset_right = 336.0
	top_wrap.offset_top = float(st_top)
	top_wrap.offset_bottom = float(st_top + 42)
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(top_wrap)

	var rib_decor: StorybookLeafDecor = StorybookLeafDecor.new()
	rib_decor.mode = "ribbon"
	rib_decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	rib_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_wrap.add_child(rib_decor)

	var top_ribbon: PanelContainer = PanelContainer.new()
	top_ribbon.position = Vector2(12.0 if compact_top else 16.0, 2.0)
	top_ribbon.size = Vector2((top_wrap.offset_right - top_wrap.offset_left - 24.0) if compact_top else 640.0, 42.0)
	top_ribbon.add_theme_stylebox_override("panel", _make_ivory_ribbon_style(10 if ultra_narrow_top else (12 if compact_top else 16), 3))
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
	wave_ico.add_theme_font_size_override("font_size", UITheme.FS_BODY)
	wave_ico.add_theme_color_override("font_color", INK_GREEN)
	wave_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hb.add_child(wave_ico)

	hud_wave_lbl = Label.new()
	hud_wave_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_wave_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN if ultra_narrow_top else UITheme.FS_SMALL)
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
	cap_box.custom_minimum_size = Vector2(74.0 if ultra_narrow_top else (90.0 if compact_top else 114.0), 26.0)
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
	_cap_style_ok = _make_style(Color(0.12, 0.56, 0.34), UITheme.EMERALD_RIM, 8, 1, 0, 0)
	_cap_style_warn = _make_style(Color(0.76, 0.48, 0.10), UITheme.LOOT_RIM, 8, 1, 0, 0)
	_cap_style_danger = _make_style(Color(0.72, 0.16, 0.16), UITheme.CRIMSON_RIM, 8, 1, 0, 0)
	_cap_style_stage = 0
	hud_cap_bar.add_theme_stylebox_override("background", _make_style(UITheme.OBSIDIAN_WELL, UITheme.GOLD_MUTED, 8, 1, 0, 0))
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
	_style_outlined_label(hud_cap_lbl, UITheme.FS_MIN, Color.WHITE, 3)
	cap_box.add_child(hud_cap_lbl)

	hud_holy_lbl = Label.new()
	hud_holy_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_holy_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_style_outlined_label(hud_holy_lbl, UITheme.FS_MIN, Color(0.28, 0.78, 0.72), 2)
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
	_style_outlined_label(hud_gold_lbl, UITheme.FS_MIN if ultra_narrow_top else UITheme.FS_SMALL, UITheme.LOOT_TEXT, 2)
	hud_gold_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_style_outlined_label(hud_soul_lbl, UITheme.FS_MIN, UITheme.ICE_TEXT, 2)
	hud_soul_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soul_hb.add_child(hud_soul_lbl)

	if _info_popover != null:
		var insets_cb := Callable(self, "_get_safe_margins")
		_info_popover.attach_tap(cap_box, func () -> String: return I18n.t("popover_cap_title"), func () -> String:
			var body_c: String = hud_cap_box.tooltip_text if hud_cap_box != null else ""
			if hud_holy_lbl != null and hud_holy_lbl.tooltip_text != "":
				body_c += ("\n" + hud_holy_lbl.tooltip_text) if body_c != "" else hud_holy_lbl.tooltip_text
			return body_c
		, insets_cb)
		_info_popover.attach_tap(gold_hb, func () -> String: return I18n.t("popover_gold_title"), func () -> String:
			if arena == null:
				return ""
			if arena.vault_mode:
				return "%dG (+%dG)" % [arena.gold, arena.vault_gold_earned]
			var ip_p: Dictionary = arena.get_interest_preview_info()
			return I18n.tf("hud_gold_interest_tip_fmt", [int(ip_p.get("est_gold", 0)), int(ip_p.get("cap", 35))])
		, insets_cb)
		_info_popover.attach_tap(soul_hb, func () -> String: return I18n.t("popover_souls_title"), func () -> String:
			return hud_soul_hb.tooltip_text if hud_soul_hb != null else ""
		, insets_cb)

	# Dynamic Combo / Aura / Overload / Endless Anomaly Pill (compact, translucent obsidian)
	hud_status_pill = PanelContainer.new()
	hud_status_pill.position = Vector2(float(sl), float(st_top + 60))
	hud_status_pill.set_meta("st_top", st_top)
	hud_status_pill.set_meta("sl", sl)
	hud_status_pill.add_theme_stylebox_override("panel", _make_ivory_pill_style(10, 4, false))
	hud_status_pill.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_status_pill.visible = false
	battle_layer.add_child(hud_status_pill)

	var st_vb: VBoxContainer = VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 2)
	st_vb.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_status_pill.add_child(st_vb)

	var st_fs: int = UITheme.FS_MIN
	var flat_btn_sb: StyleBoxEmpty = StyleBoxEmpty.new()

	hud_aura_lbl = Label.new()
	hud_aura_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_aura_lbl.tooltip_text = I18n.t("hud_aura_tip")
	hud_aura_lbl.add_theme_font_size_override("font_size", st_fs)
	hud_aura_lbl.add_theme_color_override("font_color", UITheme.LOOT_TEXT)
	hud_aura_lbl.visible = false
	st_vb.add_child(hud_aura_lbl)

	hud_overload_lbl = Label.new()
	hud_overload_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_overload_lbl.add_theme_font_size_override("font_size", st_fs)
	hud_overload_lbl.add_theme_color_override("font_color", UITheme.ICE_TEXT)
	hud_overload_lbl.visible = false
	st_vb.add_child(hud_overload_lbl)

	hud_combo_lbl = Label.new()
	hud_combo_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	hud_combo_lbl.add_theme_font_size_override("font_size", st_fs)
	hud_combo_lbl.add_theme_color_override("font_color", UITheme.TEXT_WARM_AMBER)
	st_vb.add_child(hud_combo_lbl)

	var st_br_hb: HBoxContainer = HBoxContainer.new()
	st_br_hb.add_theme_constant_override("separation", 6)
	st_br_hb.mouse_filter = Control.MOUSE_FILTER_PASS
	st_vb.add_child(st_br_hb)
	var st_br_parent: Control = st_br_hb

	hud_bonds_btn = Button.new()
	hud_bonds_btn.flat = true
	hud_bonds_btn.custom_minimum_size = Vector2(UITheme.TOUCH_MIN, UITheme.TOUCH_MIN)
	hud_bonds_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_bonds_btn.focus_mode = Control.FOCUS_NONE
	hud_bonds_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_bonds_btn.tooltip_text = I18n.t("hud_bonds_tip")
	hud_bonds_btn.add_theme_stylebox_override("normal", flat_btn_sb)
	hud_bonds_btn.add_theme_stylebox_override("hover", flat_btn_sb)
	hud_bonds_btn.add_theme_stylebox_override("pressed", flat_btn_sb)
	hud_bonds_btn.add_theme_font_size_override("font_size", st_fs)
	hud_bonds_btn.add_theme_color_override("font_color", UITheme.EMERALD_TEXT)
	hud_bonds_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	hud_bonds_btn.visible = false
	hud_bonds_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_open_tactical_status_modal()
	)
	st_br_parent.add_child(hud_bonds_btn)

	hud_relics_btn = Button.new()
	hud_relics_btn.flat = true
	hud_relics_btn.custom_minimum_size = Vector2(UITheme.TOUCH_MIN, UITheme.TOUCH_MIN)
	hud_relics_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud_relics_btn.focus_mode = Control.FOCUS_NONE
	hud_relics_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_relics_btn.tooltip_text = I18n.t("hud_relics_tip")
	hud_relics_btn.add_theme_stylebox_override("normal", flat_btn_sb)
	hud_relics_btn.add_theme_stylebox_override("hover", flat_btn_sb)
	hud_relics_btn.add_theme_stylebox_override("pressed", flat_btn_sb)
	hud_relics_btn.add_theme_font_size_override("font_size", st_fs)
	hud_relics_btn.add_theme_color_override("font_color", UITheme.LOOT_TEXT)
	hud_relics_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	hud_relics_btn.visible = false
	hud_relics_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_open_tactical_status_modal()
	)
	st_br_parent.add_child(hud_relics_btn)

	hud_mythic_btn = Button.new()
	hud_mythic_btn.text = I18n.t("mythic_ready_short")
	hud_mythic_btn.tooltip_text = I18n.t("mythic_ready_tip")
	hud_mythic_btn.custom_minimum_size = Vector2(UITheme.TOUCH_MIN, UITheme.TOUCH_MIN)
	hud_mythic_btn.focus_mode = Control.FOCUS_NONE
	hud_mythic_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud_mythic_btn.add_theme_font_size_override("font_size", st_fs)
	hud_mythic_btn.add_theme_color_override("font_color", UITheme.LOOT_TEXT)
	hud_mythic_btn.add_theme_stylebox_override("normal", _make_style(UITheme.LOOT_BG, UITheme.GOLD_BRIGHT, 8, 1, 8, 2))
	hud_mythic_btn.add_theme_stylebox_override("hover", _make_style(UITheme.LOOT_BG.lightened(0.12), UITheme.GOLD_BRIGHT, 8, 1, 8, 2))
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
	hud_anomaly_lbl.clip_text = true
	hud_anomaly_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_anomaly_lbl.custom_minimum_size = Vector2(154.0, UITheme.TOUCH_MIN)
	hud_anomaly_lbl.add_theme_stylebox_override("normal", flat_btn_sb)
	hud_anomaly_lbl.add_theme_stylebox_override("hover", flat_btn_sb)
	hud_anomaly_lbl.add_theme_stylebox_override("pressed", flat_btn_sb)
	hud_anomaly_lbl.add_theme_font_size_override("font_size", st_fs)
	hud_anomaly_lbl.add_theme_color_override("font_color", INK_RED)
	hud_anomaly_lbl.add_theme_color_override("font_hover_color", INK_RED.darkened(0.18))
	hud_anomaly_lbl.visible = false
	hud_anomaly_lbl.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_open_tactical_status_modal()
	)
	st_vb.add_child(hud_anomaly_lbl)

	# =========================================================================
	# 2. TOP-RIGHT: 4 Round Ivory & Gold Storybook Utility Buttons (>=48px touch)
	# =========================================================================
	var tr_hb: HBoxContainer = HBoxContainer.new()
	tr_hb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_hb.offset_left = -float(sr + 228)
	tr_hb.offset_right = -float(sr)
	tr_hb.offset_top = float(st_top + 4)
	tr_hb.offset_bottom = float(st_top + 54)
	tr_hb.alignment = BoxContainer.ALIGNMENT_END
	tr_hb.add_theme_constant_override("separation", 6)
	battle_layer.add_child(tr_hb)

	hud_zoom_btn = _make_ivory_round_btn("⊕\n%d%%" % int(round(arena.get_default_zoom() * 100.0)), UITheme.TOUCH_MIN, 12)
	hud_zoom_btn.tooltip_text = I18n.t("zoom_camera_controls")
	hud_zoom_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		arena.cycle_zoom_preset()
		_refresh_live_counters()
	)
	tr_hb.add_child(hud_zoom_btn)

	hud_dps_btn = _make_ivory_round_btn("DPS", UITheme.TOUCH_MIN, UITheme.FS_MIN)
	hud_dps_btn.tooltip_text = I18n.t("dps_meter_tip")
	hud_dps_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		dps_panel_open = not dps_panel_open
		dps_panel.visible = dps_panel_open
		_refresh_battle_hud()
		if dps_panel_open and arena != null:
			dps_panel.refresh(arena, true)
	)
	tr_hb.add_child(hud_dps_btn)

	hud_speed_btn = _make_ivory_round_btn("⏩\n1.0x", UITheme.TOUCH_MIN, 12)
	hud_speed_btn.tooltip_text = I18n.t("speed_btn_tip")
	hud_speed_btn.pressed.connect(_cycle_battle_speed)
	tr_hb.add_child(hud_speed_btn)

	var menu_b: Button = _make_ivory_round_btn("⚙", UITheme.TOUCH_MIN, 19)
	menu_b.tooltip_text = I18n.t("pause_btn_tip")
	menu_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		_open_pause_modal()
	)
	tr_hb.add_child(menu_b)

	# Top-Center Boss HP Crimson Crisis Bar (armored obsidian-crimson frame below top bar)
	hud_boss_wrap = PanelContainer.new()
	hud_boss_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	var narrow_boss: bool = _LayoutConstants.is_narrow_boss(vp_sz)
	var bw_hw: float = minf(222.0, vp_w * 0.5 - 20.0)
	hud_boss_wrap.offset_left = -bw_hw
	hud_boss_wrap.offset_right = bw_hw
	hud_boss_wrap.offset_top = float(st_top + (46 if narrow_boss else 43))
	hud_boss_wrap.offset_bottom = float(st_top + (74 if narrow_boss else 70))
	_boss_wrap_normal_sb = UITheme.make_panel(Color(0.11, 0.04, 0.06, 0.96), UITheme.CRIMSON_RIM, 8, 2, 6, 3, 8)
	_boss_wrap_warn_sb = UITheme.make_mutable(UITheme.make_panel(Color(0.16, 0.04, 0.05, 0.98), UITheme.GOLD_BRIGHT, 8, 3, 6, 3, 10))
	_boss_badge_warn_sb = _make_style(Color(0.46, 0.09, 0.07, 0.98), UITheme.GOLD_BRIGHT, 7, 2, 6, 1)
	_boss_badge_delay_sb = _make_style(UITheme.EMERALD_BG, UITheme.EMERALD_RIM, 7, 2, 6, 1)
	hud_boss_wrap.add_theme_stylebox_override("panel", _boss_wrap_normal_sb)
	hud_boss_wrap.visible = false
	battle_layer.add_child(hud_boss_wrap)

	var boss_inner: Control = Control.new()
	hud_boss_wrap.add_child(boss_inner)

	_boss_prog_fill_crimson = _make_style(Color(0.76, 0.16, 0.16), UITheme.CRIMSON_RIM, 8, 1, 0, 0)
	_boss_prog_fill_xp = _make_style(Color(0.14, 0.54, 0.78), UITheme.ICE_RIM, 8, 1, 0, 0)
	_boss_prog_fill_bounty = _make_style(Color(0.76, 0.50, 0.10), UITheme.LOOT_RIM, 8, 1, 0, 0)
	_boss_prog_fill_kind = "crimson"
	_boss_trail_ratio = 100.0
	_boss_trail_id = ""

	hud_boss_trail_prog = ProgressBar.new()
	hud_boss_trail_prog.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_trail_prog.max_value = 100.0
	hud_boss_trail_prog.value = 100.0
	hud_boss_trail_prog.show_percentage = false
	hud_boss_trail_prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_boss_trail_prog.add_theme_stylebox_override("background", _make_style(UITheme.OBSIDIAN_WELL, UITheme.GOLD_MUTED, 8, 1, 0, 0))
	hud_boss_trail_prog.add_theme_stylebox_override("fill", _make_style(Color(1.0, 0.88, 0.58, 0.88), UITheme.GOLD_BRIGHT, 8, 1, 0, 0))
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
	hud_boss_btn.add_theme_constant_override("icon_max_width", 20)
	hud_boss_btn.add_theme_font_size_override("font_size", 13)
	hud_boss_btn.add_theme_color_override("font_color", Color.WHITE)
	hud_boss_btn.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	hud_boss_btn.add_theme_constant_override("outline_size", 2)
	hud_boss_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		arena.focus_active_boss()
	)
	boss_inner.add_child(hud_boss_btn)
	_attach_press_bounce(hud_boss_btn, hud_boss_wrap)
	if _info_popover != null:
		_info_popover.attach_long_press(hud_boss_btn, func () -> String: return I18n.t("popover_boss_title"), func () -> String:
			return hud_boss_btn.tooltip_text if hud_boss_btn != null else ""
		, 0.42, Callable(self, "_get_safe_margins"))

	hud_boss_cast_badge = Label.new()
	hud_boss_cast_badge.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	hud_boss_cast_badge.offset_left = -114.0
	hud_boss_cast_badge.offset_right = -6.0
	hud_boss_cast_badge.offset_top = -10.0
	hud_boss_cast_badge.offset_bottom = 10.0
	hud_boss_cast_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_boss_cast_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_boss_cast_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(hud_boss_cast_badge, UITheme.FS_MIN, Color(1.0, 0.92, 0.42), 3)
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
	var compact_wb: bool = _LayoutConstants.is_compact_h(hud_vp)
	hud_wave_banner.offset_top = float(st_top + (76 if compact_wb else 74))
	hud_wave_banner.offset_bottom = float(st_top + (118 if compact_wb else 120))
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
	hud_wave_banner_title.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	hud_wave_banner_title.clip_text = true
	hud_wave_banner_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_wave_banner_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wb_vb.add_child(hud_wave_banner_title)
	hud_wave_banner_sub = Label.new()
	hud_wave_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_wave_banner_sub.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
	hud_aim_banner.add_theme_font_size_override("font_size", UITheme.FS_MIN if compact_wb else UITheme.FS_SMALL)
	hud_aim_banner.add_theme_color_override("font_color", INK_DARK)
	hud_aim_banner.add_theme_stylebox_override("normal", _make_ivory_ribbon_style(12 if compact_wb else 20, 4 if compact_wb else 6))
	hud_aim_banner.visible = false
	battle_layer.add_child(hud_aim_banner)

	# Top-Right Collapsible Storybook DPS Card (Pre-allocated 8-row reusable DpsPanel!)
	dps_panel = _DpsPanel.new()
	dps_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dps_panel.set_meta("st_top", st_top)
	dps_panel.set_meta("sb_bot", sb_bot)
	dps_panel.set_meta("sr", sr)
	dps_panel.setup(self, _dps_top3_only)
	dps_panel.update_bounds(st_top, sb_bot, hud_vp, false)
	dps_panel.visible = dps_panel_open
	battle_layer.add_child(dps_panel)

	# =========================================================================
	# 3. BOTTOM-CENTER FLOATING STORYBOOK DOCK (Plan E Signature Layout!)
	#    Leaves bottom-left & bottom-right battlefield edges open and airy.
	# =========================================================================
	var compact_dock: bool = _LayoutConstants.is_compact_dock(vp_sz)
	var dock_shift_x: float = -66.0 if ultra_narrow_top else (-54.0 if compact_dock else (-46.0 if vp_w < _LayoutConstants.BP_WIDE else 0.0))
	var dock_wrap: Control = Control.new()
	dock_wrap.name = "BattleBottomDock"
	dock_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock_wrap.offset_left = (-236.0 if compact_dock else -258.0) + dock_shift_x
	dock_wrap.offset_right = (214.0 if compact_dock else 258.0) + dock_shift_x
	dock_wrap.offset_top = -float(sb_bot + (84 if compact_dock else 90))
	dock_wrap.offset_bottom = -float(sb_bot + 2)
	dock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(dock_wrap)

	# Ivory capsule dock backdrop (symmetrical between hero medallion & next-wave orb)
	var dock_capsule: PanelContainer = PanelContainer.new()
	dock_capsule.position = Vector2(14.0 if compact_dock else 18.0, 9.0)
	dock_capsule.size = Vector2(416.0 if compact_dock else 466.0, 68.0 if compact_dock else 74.0)
	dock_capsule.add_theme_stylebox_override("panel", _make_ivory_dock_style(12 if compact_dock else 14, 6))
	dock_capsule.mouse_filter = Control.MOUSE_FILTER_PASS
	dock_wrap.add_child(dock_capsule)

	# Hand-painted emerald ivy vine accents hugging the dock
	var dock_vines: StorybookLeafDecor = StorybookLeafDecor.new()
	dock_vines.mode = "dock"
	dock_vines.set_anchors_preset(Control.PRESET_FULL_RECT)
	dock_vines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_wrap.add_child(dock_vines)

	# (A) Circular Ivy-Framed Hero Medallion (projects gracefully above left end)
	var hero_dim: float = 74.0 if compact_dock else 84.0
	var hero_box: Control = Control.new()
	hero_box.position = Vector2(2.0, 4.0 if compact_dock else 2.0)
	hero_box.size = Vector2(hero_dim, hero_dim)
	dock_wrap.add_child(hero_box)

	var hero_clip: PanelContainer = PanelContainer.new()
	hud_hero_clip = hero_clip
	hero_clip.position = Vector2(5.0, 5.0) if compact_dock else Vector2(6.0, 6.0)
	hero_clip.size = Vector2(64.0, 64.0) if compact_dock else Vector2(72.0, 72.0)
	hero_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	hero_clip.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.26, 0.16, 0.98), Color(0, 0, 0, 0), 32 if compact_dock else 36, 0, 0, 0))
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

	hud_hero_cd_mask = ColorRect.new()
	hud_hero_cd_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_hero_cd_mask.color = Color(0.08, 0.06, 0.04, 0.58)
	hud_hero_cd_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_hero_cd_mask.visible = false
	hero_clip.add_child(hud_hero_cd_mask)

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
	hud_hero_lv_lbl.size = Vector2(54.0, 22.0)
	_style_outlined_label(hud_hero_lv_lbl, UITheme.FS_MIN, GOLD_TEXT, 4)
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
	hud_hero_overload_badge.size = Vector2(46.0, 20.0)
	hud_hero_overload_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_hero_overload_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(hud_hero_overload_badge, UITheme.FS_MIN, Color(0.52, 0.96, 1.0), 3)
	hud_hero_overload_badge.visible = false
	hero_box.add_child(hud_hero_overload_badge)
	if not OS.has_feature("mobile"):
		var hero_hk_bg: PanelContainer = PanelContainer.new()
		hero_hk_bg.position = Vector2(4.0, 50.0)
		hero_hk_bg.size = Vector2(16.0, 16.0)
		hero_hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero_hk_bg.add_theme_stylebox_override("panel", _make_style(UITheme.OBSIDIAN_DEEP, UITheme.GOLD_RIM, 3, 1, 0, 0))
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
	hud_blizzard_orb.position = Vector2(80.0, 14.0) if compact_dock else Vector2(94.0, 12.0)
	hud_blizzard_orb.size = Vector2(58.0, 58.0) if compact_dock else Vector2(68.0, 68.0)
	hud_blizzard_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_blizzard.png")
	hud_blizzard_orb.hotkey_tag = "1"
	hud_blizzard_orb.tooltip_text = I18n.t("skill_blizzard_tip")
	hud_blizzard_orb.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "blizzard")
	)
	dock_wrap.add_child(hud_blizzard_orb)

	hud_thunder_orb = SpellOrbWidget.new()
	hud_thunder_orb.position = Vector2(144.0, 14.0) if compact_dock else Vector2(170.0, 12.0)
	hud_thunder_orb.size = Vector2(58.0, 58.0) if compact_dock else Vector2(68.0, 68.0)
	hud_thunder_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_thunder.png")
	hud_thunder_orb.hotkey_tag = "2"
	hud_thunder_orb.tooltip_text = I18n.t("skill_thunder_tip")
	hud_thunder_orb.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "thunder")
	)
	dock_wrap.add_child(hud_thunder_orb)

	hud_overdrive_orb = SpellOrbWidget.new()
	hud_overdrive_orb.position = Vector2(208.0, 16.0) if compact_dock else Vector2(246.0, 15.0)
	hud_overdrive_orb.size = Vector2(54.0, 54.0) if compact_dock else Vector2(62.0, 62.0)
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
	if _info_popover != null:
		var orb_insets_cb := Callable(self, "_get_safe_margins")
		_info_popover.attach_long_press(hud_blizzard_orb, func () -> String: return I18n.t("popover_skill_title"), func () -> String:
			_cancel_held_skill()
			return hud_blizzard_orb.tooltip_text if hud_blizzard_orb != null else ""
		, 0.45, orb_insets_cb)
		_info_popover.attach_long_press(hud_thunder_orb, func () -> String: return I18n.t("popover_skill_title"), func () -> String:
			_cancel_held_skill()
			return hud_thunder_orb.tooltip_text if hud_thunder_orb != null else ""
		, 0.45, orb_insets_cb)
		_info_popover.attach_long_press(hud_overdrive_orb, func () -> String: return I18n.t("popover_skill_title"), func () -> String:
			return hud_overdrive_orb.tooltip_text if hud_overdrive_orb != null else ""
		, 0.42, orb_insets_cb)

	# Delicate gold vertical divider between spells & tactical actions
	var dock_sep: ColorRect = ColorRect.new()
	dock_sep.position = Vector2(268.0 if compact_dock else 317.0, 20.0 if compact_dock else 22.0)
	dock_sep.size = Vector2(2.0, 44.0 if compact_dock else 46.0)
	dock_sep.color = Color(0.76, 0.58, 0.28, 0.42)
	dock_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_wrap.add_child(dock_sep)

	# (C) Glossy Emerald Action Quick-Upgrade Medallion
	var upg_box: Control = Control.new()
	upg_box.position = Vector2(276.0 if compact_dock else 328.0, 11.0 if compact_dock else 10.0)
	upg_box.size = Vector2(64.0, 64.0) if compact_dock else Vector2(72.0, 72.0)
	dock_wrap.add_child(upg_box)

	var upg_bg: PanelContainer = PanelContainer.new()
	upg_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	upg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_bg.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	upg_bg.add_theme_stylebox_override("panel", _make_storybook_panel(UITheme.EMERALD_BG, UITheme.GOLD_BRIGHT, 36, 3, 0, 0, 6))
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
		upg_hk_bg.add_theme_stylebox_override("panel", _make_style(UITheme.OBSIDIAN_DEEP, UITheme.GOLD_RIM, 5, 1, 2, 0))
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
	shield_box.position = Vector2(348.0 if compact_dock else 410.0, 3.0 if compact_dock else 0.0)
	shield_box.size = Vector2(78.0, 78.0) if compact_dock else Vector2(88.0, 88.0)
	dock_wrap.add_child(shield_box)

	var sh_bg: PanelContainer = PanelContainer.new()
	hud_shield_bg = sh_bg
	sh_bg.position = Vector2(2.0, 2.0)
	sh_bg.size = Vector2(74.0, 74.0) if compact_dock else Vector2(84.0, 84.0)
	sh_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh_bg.add_theme_stylebox_override("panel", _make_storybook_panel(UITheme.CRIMSON_BG, UITheme.GOLD_BRIGHT, 37 if compact_dock else 42, 3, 0, 0, 8))
	shield_box.add_child(sh_bg)

	hud_early_bar = ColorRect.new()
	hud_early_bar.position = Vector2(14.0, 68.0) if compact_dock else Vector2(18.0, 78.0)
	hud_early_bar.size = Vector2(50.0, 4.0) if compact_dock else Vector2(52.0, 4.0)
	hud_early_bar.color = GOLD_TEXT
	hud_early_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_early_bar.visible = false
	shield_box.add_child(hud_early_bar)

	hud_shield_icon = null
	var sh_tex: Texture2D = _get_tex("res://assets/ui/kr_shield_wave.png")
	if sh_tex != null:
		var sh_tr: TextureRect = _make_icon_rect(sh_tex, Vector2(48.0, 48.0) if compact_dock else Vector2(56.0, 56.0))
		sh_tr.position = Vector2(15.0, 3.0) if compact_dock else Vector2(16.0, 4.0)
		hud_shield_icon = sh_tr
		shield_box.add_child(sh_tr)

	hud_shield_lbl = Label.new()
	hud_shield_lbl.position = Vector2(3.0, 44.0) if compact_dock else Vector2(4.0, 50.0)
	hud_shield_lbl.size = Vector2(72.0, 30.0) if compact_dock else Vector2(80.0, 32.0)
	hud_shield_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_shield_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_shield_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_outlined_label(hud_shield_lbl, 11 if compact_dock else 12, Color(1.0, 0.97, 0.86), 4)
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
		wv_hk_bg.position = Vector2(52.0 if compact_dock else 62.0, 2.0)
		wv_hk_bg.size = Vector2(24.0, 16.0)
		wv_hk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wv_hk_bg.add_theme_stylebox_override("panel", _make_style(UITheme.OBSIDIAN_DEEP, UITheme.GOLD_RIM, 5, 1, 2, 0))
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
	# Wave Enemy Forecast Translucent Obsidian Capsule (above left-center of dock, <= 352px wide)
	scout_panel = PanelContainer.new()
	scout_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	scout_panel.offset_left = (-236.0 if compact_dock else -254.0) + dock_shift_x
	scout_panel.offset_right = (68.0 if compact_dock else 98.0) + dock_shift_x
	scout_sb_bot = sb_bot
	scout_panel.offset_top = -float(sb_bot + 144)
	scout_panel.offset_bottom = -float(sb_bot + 94)
	scout_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	scout_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_GLASS, UITheme.GOLD_RIM, 12, 2, 8, 2, 6))
	battle_layer.add_child(scout_panel)

	var scout_vb: VBoxContainer = VBoxContainer.new()
	scout_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scout_vb.add_theme_constant_override("separation", 1)
	scout_panel.add_child(scout_vb)

	scout_row = HBoxContainer.new()
	scout_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scout_row.add_theme_constant_override("separation", 2)
	scout_row.alignment = BoxContainer.ALIGNMENT_CENTER
	scout_vb.add_child(scout_row)

	scout_counter_lbl = Label.new()
	scout_counter_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scout_counter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scout_counter_lbl.clip_text = true
	scout_counter_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	scout_counter_lbl.visible = false
	_style_outlined_label(scout_counter_lbl, 11, Color(1.0, 0.84, 0.48), 2)
	scout_vb.add_child(scout_counter_lbl)
	scout_wave = -1

	# Quick-Upgrade Target Pill (above emerald upgrade button, clear of scout_panel)
	hud_quick_target = Label.new()
	hud_quick_target.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud_quick_target.offset_left = (74.0 if compact_dock else 104.0) + dock_shift_x
	hud_quick_target.offset_right = (224.0 if compact_dock else 264.0) + dock_shift_x
	hud_quick_target.offset_top = -float(sb_bot + 128)
	hud_quick_target.offset_bottom = -float(sb_bot + 96)
	hud_quick_target.clip_text = true
	hud_quick_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_quick_target.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_quick_target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(hud_quick_target, 10 if compact_dock else 13, CREAM_TEXT, 2)
	hud_quick_target.add_theme_stylebox_override("normal", _make_ivory_pill_style(4, 2, true))
	battle_layer.add_child(hud_quick_target)

	# Bottom-Left Prep-Only Frost Gate Planning Row (hides during active waves)
	var narrow_gate: bool = _LayoutConstants.is_narrow(hud_vp)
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

	# Bottom-Right Compact Toggle Pills (Auto AI, Auto Wave) + Astrolabe Circular Charge Orbs (XP Sage, Bounty King)
	var narrow_br: bool = _LayoutConstants.is_narrow(hud_vp)
	var br_w: float = 64.0 if ultra_narrow_top else (68.0 if narrow_br else 82.0)
	var orb_w: float = 64.0 if ultra_narrow_top else (68.0 if narrow_br else 76.0)
	var orb_h: float = orb_w + 2.0
	var br_pills: Container
	if narrow_br:
		var br_grid: GridContainer = GridContainer.new()
		br_grid.name = "BattleRightPills"
		br_grid.columns = 2
		br_grid.add_theme_constant_override("h_separation", 4 if ultra_narrow_top else 6)
		br_grid.add_theme_constant_override("v_separation", 4)
		br_grid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		br_grid.offset_left = -float(sr + (132 if ultra_narrow_top else 142))
		br_grid.offset_right = -float(sr)
		br_grid.offset_top = -float(sb_bot + (112 if ultra_narrow_top else 116))
		br_grid.offset_bottom = -float(sb_bot + 2)
		br_pills = br_grid
	else:
		var br_hb: HBoxContainer = HBoxContainer.new()
		br_hb.name = "BattleRightPills"
		br_hb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		br_hb.offset_left = -float(sr + 424)
		br_hb.offset_right = -float(sr)
		br_hb.offset_top = -float(sb_bot + 84)
		br_hb.offset_bottom = -float(sb_bot + 4)
		br_hb.alignment = BoxContainer.ALIGNMENT_END
		br_hb.add_theme_constant_override("separation", 8)
		br_pills = br_hb
	br_pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(br_pills)

	var br_fs: int = 12 if ultra_narrow_top else UITheme.FS_MIN
	var toggle_h: float = 40.0 if narrow_br else 48.0
	hud_auto_combat_btn = _make_btn(I18n.t("auto_combat_short_on"), Vector2(br_w if narrow_br else 112.0, toggle_h), Color(0.22, 0.62, 0.28), br_fs)
	hud_auto_combat_btn.clip_text = true
	hud_auto_combat_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_auto_combat_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	hud_auto_combat_btn.tooltip_text = I18n.t("auto_combat_btn_tip")
	hud_auto_combat_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.auto_combat = not arena.auto_combat
		_show_toast(I18n.t("auto_combat_toast_on" if arena.auto_combat else "auto_combat_toast_off"))
		_refresh_battle_hud()
	)
	br_pills.add_child(hud_auto_combat_btn)

	hud_auto_btn = _make_btn(I18n.t("auto_wave_short_off"), Vector2(br_w if narrow_br else 116.0, toggle_h), Color(0.20, 0.22, 0.28), br_fs)
	hud_auto_btn.clip_text = true
	hud_auto_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hud_auto_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	hud_auto_btn.tooltip_text = I18n.t("auto_wave_btn_tip")
	hud_auto_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.auto_wave = not arena.auto_wave
		arena.sync_wave1_auto_state()
		if arena.auto_wave and arena.frost_gate >= 0:
			arena.frost_gate = -1
			_show_toast(I18n.t("ward_clear"))
		_refresh_battle_hud()
	)
	br_pills.add_child(hud_auto_btn)

	hud_xp_btn = _AstrolabeChargeButton.new()
	hud_xp_btn.icon_kind = "xp"
	hud_xp_btn.custom_minimum_size = Vector2(orb_w, orb_h)
	hud_xp_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	hud_xp_btn.pressed.connect(func () -> void:
		if arena.allows_optional_bosses():
			arena.summon_xp_boss()
	)
	br_pills.add_child(hud_xp_btn)

	hud_bounty_btn = _AstrolabeChargeButton.new()
	hud_bounty_btn.icon_kind = "bounty"
	hud_bounty_btn.custom_minimum_size = Vector2(orb_w, orb_h)
	hud_bounty_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	hud_bounty_btn.pressed.connect(func () -> void:
		if arena.vault_mode:
			if arena.get_vault_prep_timer() > 0.0:
				arena.start_vault_now()
			else:
				arena.settle_vault_now()
		elif arena.allows_optional_bosses():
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
		_pop_tween(q_wrap, Vector2(1.08, 1.08), Color.WHITE, 0.09, 0.09)
	hud_quick_target.visible = not q.is_empty()
	if q.is_empty():
		hud_quick_label.text = I18n.t("plaque_upgrade")
		hud_quick_btn.tooltip_text = I18n.t("quick_up_none_tip")
		return
	var p := arena.pads[q.pad]
	var meta: Dictionary = GameData.TOWERS[p.tower_id] if p.mythic_id == "" else GameData.MYTHIC_TOWERS[p.mythic_id]
	var tower := I18n.pick(meta, "name")
	# Keep the distinct mythic name and full star level on a small HUD.
	if p.mythic_id != "":
		tower = I18n.shorten_mythic_name(tower)
	var tier: String = ("★+%d" if q.kind == "star" else "Lv.%d") % q.goal
	var offer := "%s → %s" % [tower, tier] if q.kind != "choice" else "%s · %s" % [tower, tier]
	var font := hud_quick_target.get_theme_font("font")
	var best_sz: int = 10
	for sz in [15, 14, 13, 12, 11, 10]:
		best_sz = sz
		if font.get_string_size(offer, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= 148:
			break
	if int(hud_quick_target.get_meta("_q_fs", -1)) != best_sz:
		hud_quick_target.set_meta("_q_fs", best_sz)
		hud_quick_target.add_theme_font_size_override("font_size", best_sz)
	hud_quick_target.text = offer
	var q_style_k: int = 2 if (active and q.kind == "choice") else (1 if active else 0)
	if int(hud_quick_target.get_meta("_q_st", -1)) != q_style_k:
		hud_quick_target.set_meta("_q_st", q_style_k)
		if q_style_k == 2:
			hud_quick_target.add_theme_stylebox_override("normal", _make_style(Color(0.56, 0.32, 0.08, 0.96), Color(1.0, 0.84, 0.34), 10, 2, 4, 2))
		else:
			hud_quick_target.add_theme_stylebox_override("normal", _make_ivory_pill_style(4, 2, active))
		if active:
			_set_font_color_cached(hud_quick_target, CREAM_TEXT)
			hud_quick_target.add_theme_color_override("font_outline_color", OUTLINE_DARK)
			hud_quick_target.add_theme_constant_override("outline_size", 2)
		else:
			_set_font_color_cached(hud_quick_target, INK_MID)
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
		if _info_popover != null and _info_popover.visible:
			_info_popover.hide_popover()
			get_viewport().set_input_as_handled()
			return
		if _dragging_skill != "":
			_cancel_held_skill()
			get_viewport().set_input_as_handled()
			return
		if _active_pad_dialog_idx >= 0:
			_close_pad_dialog()
			get_viewport().set_input_as_handled()
			return
		if modal_layer != null and modal_layer.get_child_count() > 0:
			if _modal_dismissible and (arena == null or not arena.is_relic_modal_open()):
				AudioManager.play_sfx("click", -6.0)
				_close_modal_and_resume()
				get_viewport().set_input_as_handled()
			return
		if battle_layer.visible:
			_open_pause_modal()
			get_viewport().set_input_as_handled()
		return
	if arena != null and arena.is_relic_modal_open() and _relic_modal_ids.size() > 0:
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
			if dps_panel_open and dps_panel != null and arena != null:
				dps_panel.refresh(arena, true)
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
	elif arena.game_speed < 2.8:
		arena.game_speed = 3.0
	else:
		arena.game_speed = 1.0
	AudioManager.combat_speed_scale = arena.game_speed
	_refresh_battle_hud()

func _process(delta: float) -> void:
	if not battle_layer.visible or arena == null:
		return
	if _hud_dirty:
		_hud_dirty = false
		_refresh_battle_hud()
	# Layer 1: Lightweight per-frame visuals (progress bars, damage trail, pulses, skill orbs)
	_refresh_live_visuals(delta)
	# Layer 2: Strict 10Hz text & tooltip refresh (no per-frame bypass from enemies.size()/gold in combat)
	_live_hud_acc += delta
	var wave_changed: bool = (arena.wave != _last_hud_wave or arena.in_wave != _last_hud_in_wave)
	var prep_gold_changed: bool = (not arena.in_wave and arena.gold != _quick_gold)
	if _force_live_text or _live_hud_acc >= 0.1 or wave_changed or prep_gold_changed or _dragging_skill != "":
		_live_hud_acc = 0.0
		_force_live_text = false
		if arena.wave != _last_hud_wave and arena.in_wave and _toast_clear_wave >= 0 and _toast_clear_wave < arena.wave and toast_box != null and toast_box.visible:
			if _toast_tween != null and _toast_tween.is_valid():
				_toast_tween.kill()
			toast_box.visible = false
			toast_box.modulate.a = 1.0
			_toast_clear_wave = -1
		_last_hud_wave = arena.wave
		_last_hud_in_wave = arena.in_wave
		_last_hud_alive = arena.enemies.size()
		_last_hud_combo = arena.combo_count
		_refresh_live_text_and_tips()
	if dps_panel != null and dps_panel.visible:
		dps_panel.refresh(arena, false)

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
	var narrow_gb: bool = _LayoutConstants.is_narrow(get_viewport_rect().size)
	_style_outlined_label(title, 12 if narrow_gb else UITheme.FS_MIN, Color("a8edff"), 3)
	gate_row.add_child(title)
	var names := [["gate_only"], ["gate_west", "gate_east"], ["gate_west", "gate_mid", "gate_boss"]]
	for gate: int in forecast.gates:
		var text := I18n.t(names[arena.chapter_tier][gate]) + "\n×" + str(forecast.gates[gate])
		var button := _make_btn(text, Vector2(54, 48) if narrow_gb else Vector2(64, 52), Color("317fad"), 12 if narrow_gb else UITheme.FS_MIN)
		if narrow_gb:
			var pal_g: Array[Color] = _pick_storybook_palette(Color("317fad"))
			button.add_theme_stylebox_override("normal", _make_storybook_btn_style(pal_g[0], pal_g[1], 10, 6, 4, false))
			button.add_theme_stylebox_override("hover", _make_storybook_btn_style(pal_g[0].lightened(0.11), pal_g[1].lightened(0.12), 10, 6, 4, false))
			button.add_theme_stylebox_override("pressed", _make_storybook_btn_style(pal_g[0].darkened(0.14), pal_g[1].darkened(0.10), 10, 6, 4, true))
			button.add_theme_stylebox_override("disabled", _make_storybook_btn_style(Color(0.11, 0.13, 0.18, 0.84), Color(0.32, 0.35, 0.42, 0.72), 10, 6, 4, true))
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
		scout_panel.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.14, 0.05, 0.07, 0.92), UITheme.CRIMSON_RIM, 12, 2, 8, 2, 6))
		var sc_b_tip: String = I18n.tf("scout_boss_tip_fmt", [I18n.pick(GameData.ENEMIES[boss_id_sc], "name"), I18n.t("codex_hint_" + boss_id_sc)])
		if bool(forecast.get("dual_affix", false)):
			sc_b_tip += "\n" + I18n.t("boss_dual_affix_tag")
		scout_panel.tooltip_text = sc_b_tip
	else:
		scout_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_GLASS, UITheme.GOLD_RIM, 12, 2, 8, 2, 6))
		var roster_parts: PackedStringArray = PackedStringArray()
		for r_id in forecast.counts:
			if GameData.ENEMIES.has(r_id):
				roster_parts.append("%s ×%d" % [I18n.pick(GameData.ENEMIES[r_id], "name"), int(forecast.counts[r_id])])
		scout_panel.tooltip_text = I18n.tf("scout_wave_tip_fmt", [int(forecast.wave), " · ".join(roster_parts)])
	var has_air_sc: bool = int(forecast.get("air", 0)) > 0
	var has_armor_sc: bool = false
	var has_evade_sc: bool = false
	var has_regen_sc: bool = false
	for cid_sc in forecast.counts:
		if not GameData.ENEMIES.has(cid_sc):
			continue
		var cmeta_sc: Dictionary = GameData.ENEMIES[cid_sc]
		if bool(cmeta_sc.get("flying", false)):
			has_air_sc = true
		if float(cmeta_sc.get("armor", 0.0)) >= 8.0 or cid_sc in ["knight", "abomination", "infernal", "pit_lord", "magma_titan"]:
			has_armor_sc = true
		if float(cmeta_sc.get("evasion", 0.0)) > 0.0 or cid_sc in ["shade", "dreadlord", "void_reaper"]:
			has_evade_sc = true
		if float(cmeta_sc.get("regen", 0.0)) > 0.0 or cid_sc in ["troll", "abom_boss", "abomination"]:
			has_regen_sc = true
	var ctr_tags: PackedStringArray = PackedStringArray()
	var ctr_col: Color = Color(1.0, 0.82, 0.46)
	if has_air_sc:
		ctr_tags.append(I18n.t("scout_tip_air"))
		ctr_col = Color(0.54, 0.92, 1.0)
	if int(forecast.get("vanguard", 0)) > 0:
		ctr_tags.append(I18n.t("scout_tip_vanguard"))
	if has_armor_sc:
		ctr_tags.append(I18n.t("scout_tip_armor"))
		if not has_air_sc:
			ctr_col = Color(1.0, 0.80, 0.44)
	if has_evade_sc:
		ctr_tags.append(I18n.t("scout_tip_evade"))
		if not has_air_sc and not has_armor_sc:
			ctr_col = Color(0.84, 0.68, 1.0)
	if has_regen_sc:
		ctr_tags.append(I18n.t("scout_tip_regen"))
		if ctr_tags.size() == 1:
			ctr_col = Color(0.56, 0.96, 0.62)
	var show_ctr: bool = not ctr_tags.is_empty()
	if show_ctr:
		scout_panel.tooltip_text += "\n" + I18n.t("scout_counter_prefix") + " · ".join(ctr_tags)
	if scout_counter_lbl != null:
		scout_counter_lbl.visible = show_ctr
		if show_ctr:
			var inline_tags: PackedStringArray = ctr_tags.slice(0, mini(2, ctr_tags.size()))
			scout_counter_lbl.text = I18n.t("scout_counter_prefix") + " · ".join(inline_tags)
			scout_counter_lbl.add_theme_color_override("font_color", ctr_col)
	scout_panel.offset_top = -float(scout_sb_bot + (152 if show_ctr else 144))
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sc_pfx: String = "♛ " if boss_id_sc != "" else ""
	label.text = sc_pfx + I18n.tf("scout_fmt", [forecast.wave, forecast.total]) + "\n" + I18n.tf("scout_traits", [forecast.air, forecast.elite])
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var many_foes: bool = forecast.counts.size() >= 7
	var sc_fs: int = 12 if (many_foes or _LayoutConstants.is_medium(get_viewport_rect().size) or I18n.is_latin()) else UITheme.FS_MIN
	label.add_theme_font_size_override("font_size", sc_fs)
	label.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT if boss_id_sc != "" else UITheme.TEXT_PRIMARY)
	scout_row.add_child(label)
	var p_w: float = 25.0 if many_foes else 28.0
	var p_h: float = 36.0 if show_ctr else 46.0
	for id in forecast.counts:
		var meta: Dictionary = GameData.ENEMIES[id]
		var portrait := _make_icon_rect(_foe_portrait(id), Vector2(p_w, p_h))
		if BOSS_CAMEO.has(id) or bool(meta.get("boss", false)):
			portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		portrait.mouse_filter = Control.MOUSE_FILTER_PASS
		portrait.tooltip_text = I18n.tf("scout_foe_tip_fmt", [I18n.pick(meta, "name"), int(forecast.counts[id]), I18n.t("codex_hint_" + id)])
		scout_row.add_child(portrait)
		var count := Label.new()
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.position = Vector2(0, 18 if show_ctr else 24)
		count.size = Vector2(p_w, 18 if show_ctr else 20)
		var tint := UITheme.CRIMSON_TEXT if meta.get("boss", false) else (UITheme.ICE_TEXT if meta.get("flying", false) else UITheme.TEXT_PRIMARY)
		_style_outlined_label(count, 12 if many_foes else UITheme.FS_MIN, tint, 3)
		count.text = ("★" if meta.get("boss", false) else "") + str(forecast.counts[id])
		portrait.add_child(count)
		if bool(meta.get("boss", false)) or bool(meta.get("flying", false)):
			var pip := Label.new()
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip.position = Vector2(p_w - 12.0, 0.0)
			pip.size = Vector2(12.0, 12.0)
			pip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pip.text = "♛" if bool(meta.get("boss", false)) else "▲"
			_style_outlined_label(pip, 10, Color(1.0, 0.78, 0.32) if bool(meta.get("boss", false)) else Color(0.54, 0.90, 1.0), 2)
			portrait.add_child(pip)

func _refresh_spell_orb(orb: SpellOrbWidget, skill_id: String) -> void:
	if orb == null:
		return
	var new_cd: float = float(arena.skill_cds[skill_id])
	var new_cd_max: float = float(arena.skill_max_cds[skill_id])
	var new_dimmed: bool = new_cd <= 0.0 and not arena.has_skill_target(skill_id)
	var has_sealed_pad: bool = false
	var has_boss_windup: bool = false
	if skill_id == "thunder":
		for sp_p in arena.pads:
			if int(sp_p.get("ice_seal_hp", 0)) > 0:
				has_sealed_pad = true
				break
	if (skill_id == "thunder" or skill_id == "blizzard") and new_cd <= 0.0:
		var ab_th: Dictionary = arena.get_active_boss()
		if not ab_th.is_empty() and arena.has_threat_boss_cast(ab_th):
			var b_ccd: float = float(ab_th.get("cast_cd", 99.0))
			if b_ccd > 0.0 and b_ccd < 2.5:
				has_boss_windup = true
	var new_aiming: bool = (_dragging_skill == skill_id)
	var new_badge: String = "" if new_cd > 0.0 else I18n.t("skill_empty" if new_dimmed else "skill_ready")
	var anim_active: bool = (new_cd > 0.0 or new_aiming or has_sealed_pad or has_boss_windup or (orb.pulse_ready and not new_dimmed))
	var changed: bool = (
		not is_equal_approx(orb.cd_rem, new_cd)
		or not is_equal_approx(orb.cd_max, new_cd_max)
		or orb.dimmed != new_dimmed
		or orb.urgent_seal != has_sealed_pad
		or orb.urgent_interrupt != has_boss_windup
		or orb.aiming != new_aiming
		or orb.badge_txt != new_badge
	)
	orb.cd_rem = new_cd
	orb.cd_max = new_cd_max
	orb.dimmed = new_dimmed
	orb.urgent_seal = has_sealed_pad
	orb.urgent_interrupt = has_boss_windup
	orb.aiming = new_aiming
	orb.badge_txt = new_badge
	if changed or anim_active:
		orb.queue_redraw()

func _apply_boss_cast_style(active: bool, border_col: Color = Color.WHITE) -> void:
	if hud_boss_wrap == null:
		return
	if active:
		if _boss_wrap_warn_sb != null:
			_boss_wrap_warn_sb.border_color = border_col
			if not bool(hud_boss_wrap.get_meta("cast_warn", false)):
				hud_boss_wrap.add_theme_stylebox_override("panel", _boss_wrap_warn_sb)
				hud_boss_wrap.set_meta("cast_warn", true)
	elif bool(hud_boss_wrap.get_meta("cast_warn", false)):
		if _boss_wrap_normal_sb != null:
			hud_boss_wrap.add_theme_stylebox_override("panel", _boss_wrap_normal_sb)
		hud_boss_wrap.set_meta("cast_warn", false)

func _refresh_live_counters() -> void:
	if hud_wave_lbl == null or arena == null:
		return
	_refresh_live_text_and_tips()
	_refresh_live_visuals(maxf(0.016, get_process_delta_time()))

func _sync_optional_boss_buttons() -> void:
	var summons: bool = arena.allows_optional_bosses()
	if hud_xp_btn != null and hud_xp_btn.visible != summons:
		hud_xp_btn.visible = summons
		if not summons:
			hud_xp_btn.disabled = true
			hud_xp_btn.tooltip_text = ""
		_force_live_text = true
	var show_bounty: bool = summons or arena.vault_mode
	if hud_bounty_btn != null and hud_bounty_btn.visible != show_bounty:
		hud_bounty_btn.visible = show_bounty
		if not show_bounty:
			hud_bounty_btn.disabled = true
			hud_bounty_btn.tooltip_text = ""
		_force_live_text = true

func _refresh_live_visuals(delta: float) -> void:
	if hud_wave_lbl == null or arena == null:
		return
	var dt_v: float = maxf(0.016, delta)
	var now_ms: int = Time.get_ticks_msec()
	var alive: int = arena.enemies.size()
	var cap: int = maxi(1, arena.get_monster_cap())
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
				_cap_pop_tween = _pop_tween(hud_cap_box, Vector2(1.12, 1.12), Color.WHITE, 0.08, 0.14)
	var danger_pulse: float = 0.5 + 0.5 * sin(float(now_ms) * 0.0085)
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
		elif hud_skull_icon.scale != Vector2.ONE:
			hud_skull_icon.scale = Vector2.ONE

	var boss: Dictionary = arena.get_active_boss()
	if not boss.is_empty():
		if not hud_boss_wrap.visible:
			hud_boss_wrap.visible = true
			_force_live_text = true
		var ratio: float = clampf(100.0 * float(boss["hp"]) / maxf(1.0, float(boss["max_hp"])), 0.0, 100.0)
		hud_boss_prog.value = ratio
		var boss_key: String = "%s:%d" % [str(boss["id"]), int(round(float(boss["max_hp"])))]
		if boss_key != _boss_trail_id or ratio > _boss_trail_ratio:
			_boss_trail_id = boss_key
			_boss_trail_ratio = ratio
		else:
			_boss_trail_ratio = maxf(ratio, _boss_trail_ratio - maxf(18.0, (_boss_trail_ratio - ratio) * 3.8) * dt_v)
		if hud_boss_trail_prog != null:
			hud_boss_trail_prog.value = _boss_trail_ratio
		var is_bounty_boss: bool = bool(boss.get("bounty_boss", false))
		var cast_cd: float = float(boss.get("cast_cd", 999.0))
		var can_threat_cast: bool = arena.has_threat_boss_cast(boss)
		var casting_soon: bool = (cast_cd > 0.0 and cast_cd < 2.5 and can_threat_cast)
		var interrupt_flash: bool = now_ms < _boss_interrupt_flash_until
		var esc_rem: float = float(boss.get("escape_timer", 0.0)) if is_bounty_boss else 0.0
		var bounty_timer_on: bool = (is_bounty_boss and esc_rem > 0.0)
		if hud_boss_cast_badge != null and hud_boss_cast_badge.visible:
			if interrupt_flash:
				hud_boss_cast_badge.modulate = Color.WHITE
			elif bounty_timer_on:
				var esc_a: float = (0.68 + 0.32 * sin(float(now_ms) * 0.024)) if esc_rem <= 5.0 else 1.0
				hud_boss_cast_badge.modulate = Color(1.0, 1.0, 1.0, esc_a)
			elif casting_soon:
				var urg_a: float = (0.78 + 0.22 * sin(float(now_ms) * 0.024)) if cast_cd < 1.0 else 1.0
				hud_boss_cast_badge.modulate = Color(1.0, 1.0, 1.0, urg_a)
		if hud_boss_shield_bar != null:
			var shield: float = float(boss.get("shield", 0.0))
			var sh_taps: int = int(boss.get("shield_taps", 0))
			hud_boss_shield_bar.visible = shield > 0.0 or sh_taps > 0
			if hud_boss_shield_bar.visible:
				var sh_p: Control = hud_boss_shield_bar.get_parent() as Control
				var sh_max_w: float = maxf(0.0, (sh_p.size.x if sh_p != null else 300.0) - 8.0)
				var sh_frac: float = shield / maxf(shield, float(boss.get("max_shield", 0.0))) if shield > 0.0 else clampf(float(sh_taps) / 4.0, 0.15, 1.0)
				hud_boss_shield_bar.offset_right = 4.0 + sh_max_w * sh_frac
		if hud_boss_cast_bar != null:
			var bi_p: Control = hud_boss_cast_bar.get_parent() as Control
			var bar_max_w: float = maxf(0.0, (bi_p.size.x if bi_p != null else 300.0) - 8.0)
			if interrupt_flash:
				hud_boss_cast_bar.visible = true
				hud_boss_cast_bar.offset_right = 4.0 + bar_max_w
				hud_boss_cast_bar.color = Color(0.42, 0.96, 0.56, 0.95)
			elif bounty_timer_on:
				hud_boss_cast_bar.visible = true
				var esc_max: float = maxf(1.0, float(boss.get("escape_duration", arena.get_bounty_escape_time())))
				var esc_frac: float = clampf(esc_rem / esc_max, 0.0, 1.0)
				hud_boss_cast_bar.offset_right = 4.0 + bar_max_w * esc_frac
				if esc_rem <= 5.0:
					var ep_c: float = 0.5 + 0.5 * sin(float(now_ms) * 0.026)
					hud_boss_cast_bar.color = Color(1.0, 0.56, 0.16, 0.96).lerp(Color(1.0, 0.20, 0.18, 0.98), ep_c)
				else:
					hud_boss_cast_bar.color = Color(1.0, 0.82, 0.26, 0.96)
			elif casting_soon:
				hud_boss_cast_bar.visible = true
				var wind_r: float = clampf(1.0 - cast_cd / 2.5, 0.0, 1.0)
				hud_boss_cast_bar.offset_right = 4.0 + bar_max_w * wind_r
				if cast_cd < 1.0:
					var bp_c: float = 0.5 + 0.5 * sin(float(now_ms) * 0.024)
					hud_boss_cast_bar.color = Color(1.0, 0.68, 0.20, 0.95).lerp(Color(1.0, 0.24, 0.20, 0.98), bp_c)
				else:
					hud_boss_cast_bar.color = Color(1.0, 0.80, 0.24, 0.92)
			else:
				hud_boss_cast_bar.visible = false
		if interrupt_flash:
			_apply_boss_cast_style(true, Color(0.42, 0.94, 0.56))
		elif bounty_timer_on and esc_rem <= 5.0:
			var epulse: float = 0.5 + 0.5 * sin(float(now_ms) * 0.024)
			_apply_boss_cast_style(true, Color(1.0, 0.72, 0.16).lerp(Color(0.95, 0.22, 0.18), epulse))
		elif casting_soon:
			var bpulse: float = 0.5 + 0.5 * sin(float(now_ms) * (0.024 if cast_cd < 1.0 else 0.016))
			_apply_boss_cast_style(true, Color(1.0, 0.72, 0.16).lerp(Color(0.95, 0.22, 0.18), bpulse))
		else:
			_apply_boss_cast_style(false)
	else:
		if hud_boss_wrap.visible:
			hud_boss_wrap.visible = false
			hud_boss_wrap.scale = Vector2.ONE
			_boss_trail_id = ""
			_boss_trail_ratio = 100.0
			_apply_boss_cast_style(false)
			if hud_boss_shield_bar != null:
				hud_boss_shield_bar.visible = false
			if hud_boss_cast_badge != null:
				hud_boss_cast_badge.visible = false
			if hud_boss_cast_bar != null:
				hud_boss_cast_bar.visible = false
			_force_live_text = true

	var ucd: float = float(arena.hero["ult_cd"])
	var umax: float = maxf(1.0, float(arena.hero["ult_max_cd"]))
	var uratio: float = clampf(1.0 - ucd / umax, 0.0, 1.0)
	var hero_ready_live: bool = (ucd <= 0.0 and not arena.enemies.is_empty())
	if hud_hero_ult_fill != null:
		hud_hero_ult_fill.size = Vector2(50.0 * uratio, 5.0)
		hud_hero_ult_fill.color = Color(1.0, 0.84, 0.26, 0.98) if uratio >= 0.999 else Color(0.32, 0.90, 0.28, 0.98)
	if hud_hero_ring != null and is_instance_valid(hud_hero_ring):
		var h_xp_r: float = float(arena.get_hero_xp_progress().get("ratio", 0.0))
		var ring_changed: bool = (hud_hero_ring.ult_ready != hero_ready_live) or absf(hud_hero_ring.ult_ratio - uratio) > 0.002 or absf(hud_hero_ring.xp_ratio - h_xp_r) > 0.002
		hud_hero_ring.ult_ready = hero_ready_live
		hud_hero_ring.ult_ratio = uratio
		hud_hero_ring.xp_ratio = h_xp_r
		if ring_changed or hero_ready_live:
			hud_hero_ring.queue_redraw()
	if hud_hero_clip != null and is_instance_valid(hud_hero_clip):
		var clip_mod: Color = Color(0.76, 0.74, 0.70, 0.95) if (ucd <= 0.0 and arena.enemies.is_empty()) else Color.WHITE
		if hud_hero_clip.modulate != clip_mod:
			hud_hero_clip.modulate = clip_mod
	if hud_hero_cd_mask != null and is_instance_valid(hud_hero_cd_mask):
		hud_hero_cd_mask.visible = ucd > 0.0
	if hud_hero_btn != null:
		var h_wrap: Control = hud_hero_btn.get_parent() as Control
		if h_wrap != null:
			if hero_ready_live:
				var upulse: float = 0.5 + 0.5 * sin(float(now_ms) * 0.0065)
				h_wrap.modulate = Color(1.0 + 0.14 * upulse, 1.0 + 0.10 * upulse, 1.0 - 0.04 * upulse, 1.0)
			elif h_wrap.modulate != Color.WHITE:
				h_wrap.modulate = Color.WHITE

	_refresh_spell_orb(hud_blizzard_orb, "blizzard")
	_refresh_spell_orb(hud_thunder_orb, "thunder")
	if hud_overdrive_orb != null:
		var od_t: float = arena.soul_overdrive_timer
		var od_max: float = 24.0 if od_t > 12.0 else 12.0
		var od_cr: float = clampf(float(arena.run_souls) / 3.0, 0.0, 1.0) if od_t <= 0.0 else -1.0
		var od_dim: bool = (arena.run_souls < 3 and od_t <= 0.0)
		var od_changed: bool = absf(hud_overdrive_orb.active_rem - od_t) > 0.01 or absf(hud_overdrive_orb.charge_ratio - od_cr) > 0.005 or hud_overdrive_orb.dimmed != od_dim
		hud_overdrive_orb.active_rem = od_t
		hud_overdrive_orb.active_max = od_max
		hud_overdrive_orb.charge_ratio = od_cr
		hud_overdrive_orb.dimmed = od_dim
		if od_changed or od_t > 0.0:
			hud_overdrive_orb.queue_redraw()

	_sync_optional_boss_buttons()
	if hud_xp_btn != null and hud_xp_btn.visible:
		var xp_locked_live: bool = arena.wave < arena.get_xp_unlock_wave()
		var xp_ch_live: int = arena.get_xp_charges()
		var xp_mx_live: int = arena.get_xp_max_charges()
		var xp_cd_max_live: float = maxf(0.01, arena.get_xp_boss_cd_duration())
		var xp_ratio_live: float = 0.0 if xp_locked_live else (1.0 if xp_ch_live >= xp_mx_live else clampf(1.0 - arena.xp_boss_cd / xp_cd_max_live, 0.0, 1.0))
		var xp_pulse_live: bool = (hud_xp_btn.visual_state == "ready" and not hud_xp_btn.disabled) or (not xp_locked_live and xp_ch_live < xp_mx_live and arena.in_wave)
		hud_xp_btn.update_live_progress(arena.xp_boss_cd, xp_cd_max_live, xp_ratio_live, xp_pulse_live)

	if hud_bounty_btn != null and hud_bounty_btn.visible:
		if arena.vault_mode:
			var v_prep_live: float = arena.get_vault_prep_timer()
			var v_ratio_live: float = clampf(1.0 - v_prep_live / 10.0, 0.0, 1.0) if v_prep_live > 0.0 else 1.0
			hud_bounty_btn.update_live_progress(v_prep_live, 10.0, v_ratio_live, true)
		else:
			var b_locked_live: bool = arena.wave < arena.get_bounty_unlock_wave()
			var b_ch_live: int = arena.get_bounty_charges()
			var b_mx_live: int = arena.get_bounty_max_charges()
			var b_cd_max_live: float = maxf(0.01, arena.get_bounty_cd_duration())
			var b_ratio_live: float = 0.0 if b_locked_live else (1.0 if b_ch_live >= b_mx_live else clampf(1.0 - arena.bounty_cd / b_cd_max_live, 0.0, 1.0))
			var b_pulse_live: bool = (hud_bounty_btn.visual_state == "ready" and not hud_bounty_btn.disabled) or (not b_locked_live and b_ch_live < b_mx_live and arena.in_wave)
			hud_bounty_btn.update_live_progress(arena.bounty_cd, b_cd_max_live, b_ratio_live, b_pulse_live)

	if hud_early_bar != null and hud_next_wave_btn != null:
		var show_eb: bool = (not arena.vault_mode and arena.in_wave and arena.spawn_queue.is_empty() and arena.wave % 5 != 0 and arena.can_call_next_wave())
		var show_w1_auto: bool = arena.is_wave1_auto_countdown_active()
		var w1_auto_paused: bool = show_w1_auto and arena.is_wave1_auto_paused()
		hud_early_bar.visible = show_eb or show_w1_auto
		var ec_urgent_v: bool = show_eb and (maxi(1, int(ceil(arena.wave_overtime))) <= 8)
		if show_eb:
			var eb_max: float = maxf(1.0, arena.get_overtime_duration(arena.wave))
			hud_early_bar.size.x = maxf(4.0, 52.0 * clampf(arena.wave_overtime / eb_max, 0.0, 1.0))
			hud_early_bar.color = Color(1.0, 0.45, 0.36) if ec_urgent_v else GOLD_TEXT
		elif show_w1_auto:
			var w1_frac: float = clampf(arena.get_wave1_auto_timer() / Arena.WAVE1_AUTO_DELAY, 0.0, 1.0)
			hud_early_bar.size.x = maxf(4.0, 52.0 * w1_frac)
			hud_early_bar.color = Color(0.86, 0.78, 0.56) if w1_auto_paused else Color(0.48, 0.96, 0.64)
		if hud_next_wave_btn.get_parent() is Control:
			var nw_p: Control = hud_next_wave_btn.get_parent() as Control
			if hud_next_wave_btn.disabled:
				if nw_p.modulate != Color.WHITE:
					nw_p.modulate = Color.WHITE
				if hud_shield_bg != null:
					hud_shield_bg.modulate = Color(0.64, 0.58, 0.56)
				if hud_shield_icon != null:
					hud_shield_icon.modulate = Color(0.68, 0.64, 0.62)
			elif arena.in_wave and arena.can_call_next_wave():
				if hud_shield_bg != null:
					hud_shield_bg.modulate = Color.WHITE
				if hud_shield_icon != null:
					hud_shield_icon.modulate = Color.WHITE
				var ep_freq: float = 0.016 if ec_urgent_v else 0.008
				var ep: float = 0.5 + 0.5 * sin(float(now_ms) * ep_freq)
				var ep_base: Color = Color(1.0, 0.55, 0.45) if ec_urgent_v else Color(1.0, 0.94, 0.74)
				nw_p.modulate = ep_base.lerp(Color.WHITE, ep)
			elif show_w1_auto and not w1_auto_paused:
				if hud_shield_bg != null:
					hud_shield_bg.modulate = Color.WHITE
				if hud_shield_icon != null:
					hud_shield_icon.modulate = Color.WHITE
				var wp: float = 0.5 + 0.5 * sin(float(now_ms) * 0.010)
				nw_p.modulate = Color(0.82, 1.0, 0.88).lerp(Color.WHITE, wp)
			else:
				if hud_shield_bg != null:
					hud_shield_bg.modulate = Color.WHITE
				if hud_shield_icon != null:
					hud_shield_icon.modulate = Color.WHITE
				if nw_p.modulate != Color.WHITE:
					nw_p.modulate = Color.WHITE

func _refresh_live_text_and_tips() -> void:
	if hud_wave_lbl == null or arena == null:
		return
	var vp_sz: Vector2 = get_viewport_rect().size
	_refresh_scout()
	_refresh_gates()
	if arena.gold != _quick_gold:
		_refresh_quick_offer()
		_refresh_mythic_ready_pad()
	var cw_live: int = _campaign_waves()
	if arena.vault_mode:
		var v_prep_t: float = arena.get_vault_prep_timer()
		if v_prep_t > 0.0:
			hud_wave_lbl.text = _clean_glyphs(I18n.tf("vault_prep_fmt", [maxi(1, int(ceil(v_prep_t)))]))
		else:
			hud_wave_lbl.text = I18n.tf("vault_timer_fmt", [int(ceil(arena.vault_timer))])
	elif arena.endless_mode:
		hud_wave_lbl.text = I18n.tf("wave_endless_fmt", [maxi(cw_live, arena.wave)])
	else:
		var wf_str: String = I18n.tf("wave_fmt", [arena.wave])
		if cw_live != 30 and wf_str.contains("/ 30"):
			wf_str = wf_str.replace("/ 30", "/ %d" % cw_live)
		hud_wave_lbl.text = wf_str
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
	_set_font_color_cached(hud_cap_lbl, Color(1.0, 0.56, 0.48) if cap_ratio >= 0.78 else Color.WHITE)

	if arena.vault_mode:
		hud_gold_lbl.text = "%dG (+%d)" % [arena.gold, arena.vault_gold_earned]
		hud_gold_lbl.tooltip_text = ""
	else:
		hud_gold_lbl.text = str(arena.gold)
		if arena.gold != _last_hud_gold:
			var ip_info: Dictionary = arena.get_interest_preview_info()
			hud_gold_lbl.tooltip_text = I18n.tf("hud_gold_interest_tip_fmt", [int(ip_info.get("est_gold", 0)), int(ip_info.get("cap", 35))])
	if _last_hud_gold >= 0 and arena.gold - _last_hud_gold >= 25 and hud_gold_lbl != null and is_inside_tree():
		_gold_pop_tween = _pop_tween(hud_gold_lbl, Vector2(1.22, 1.22), Color(1.0, 0.94, 0.56), 0.10, 0.16)
	_last_hud_gold = arena.gold

	var hm_tag: String = I18n.t("hammer_unit_short")
	if hud_soul_lbl != null:
		var ultra_narrow_live: bool = _LayoutConstants.is_tiny(vp_sz)
		hud_soul_lbl.text = ("%d·%s%d" if ultra_narrow_live else "%d  ·  %s%d") % [arena.run_souls, hm_tag, arena.hammers]
		var sh_tip_k: String = "%d:%d" % [arena.run_souls, arena.hammers]
		if hud_soul_hb != null and is_instance_valid(hud_soul_hb) and sh_tip_k != _last_hud_soul_tip_k:
			_last_hud_soul_tip_k = sh_tip_k
			hud_soul_hb.tooltip_text = I18n.tf("hud_soul_hammer_tip_fmt", [arena.run_souls, arena.hammers])
		var soul_up: bool = _last_hud_souls >= 0 and arena.run_souls > _last_hud_souls
		var ham_up: bool = _last_hud_hammers >= 0 and arena.hammers > _last_hud_hammers
		if (soul_up or ham_up) and is_inside_tree():
			_soul_pop_tween = _pop_tween(hud_soul_lbl, Vector2(1.24, 1.24), Color(0.55, 0.96, 1.0) if soul_up else Color(1.0, 0.88, 0.36), 0.10, 0.18)
	_last_hud_souls = arena.run_souls
	_last_hud_hammers = arena.hammers

	if _pad_dialog_gold_lbl != null and is_instance_valid(_pad_dialog_gold_lbl):
		_pad_dialog_gold_lbl.text = "◆ %dG   %s%d" % [arena.gold, hm_tag, arena.hammers]

	_refresh_pad_focus()
	hud_holy_lbl.text = "🛡"
	hud_holy_lbl.modulate.a = 1.0 if arena.holy_grace_ready else 0.35
	if arena.holy_grace_ready:
		hud_holy_lbl.tooltip_text = I18n.t("holy_ready_tip")
	elif arena.endless_mode:
		hud_holy_lbl.tooltip_text = I18n.tf("holy_recharge_fmt", [arena.get_next_holy_recharge_wave()])
	else:
		hud_holy_lbl.tooltip_text = I18n.t("holy_used_tip")

	var h_lv_now: int = maxi(1, int(arena.hero.get("lv", 1)))
	var summons: bool = arena.allows_optional_bosses()
	var xp_ov_now: int = clampi(int(arena.relics_owned.get("xp_overdrive", 0)), 0, Arena.XP_OVERDRIVE_MAX_STACKS)
	var xp_ov_pct: float = arena.get_xp_overdrive_damage_bonus() * 100.0
	var xp_stack_pct: float = Arena.XP_OVERDRIVE_DMG_PER_STACK * 100.0
	var has_aura: bool = h_lv_now >= 2
	var has_ov: bool = xp_ov_now > 0
	if hud_aura_lbl != null:
		hud_aura_lbl.visible = has_aura
		if has_aura:
			var dmg_pct: float = float(h_lv_now - 1) * Arena.HERO_TOWER_DMG_PER_LV * 100.0 + xp_ov_pct
			var spd_pct: float = float(h_lv_now - 1) * Arena.HERO_TOWER_SPD_PER_LV * 100.0
			hud_aura_lbl.text = I18n.tf("hero_aura_hud_fmt", [dmg_pct, spd_pct])
	if hud_overload_lbl != null:
		hud_overload_lbl.visible = has_ov
		if has_ov:
			hud_overload_lbl.text = I18n.tf("xp_overload_hud_fmt", [xp_ov_now, xp_ov_pct])
			hud_overload_lbl.tooltip_text = I18n.tf("hud_overload_tip", [xp_stack_pct, Arena.XP_OVERDRIVE_MAX_STACKS]) if summons else I18n.tf("hud_overload_active_tip_fmt", [xp_ov_pct])
	if hud_hero_overload_badge != null:
		hud_hero_overload_badge.visible = has_ov
		if has_ov:
			hud_hero_overload_badge.text = "★×%d" % xp_ov_now
	var has_combo: bool = arena.combo_count >= 15
	var blood_frenzy_on: bool = arena.is_blood_frenzy_active()
	var has_anom: bool = arena.active_anomaly != ""
	if has_combo:
		var bonus_p: int = 15 if arena.combo_count >= 50 else (10 if arena.combo_count >= 30 else 5)
		hud_combo_lbl.text = I18n.tf("combo_fmt", [arena.combo_count, bonus_p]) + (" 🩸+12%" if blood_frenzy_on else "")
		hud_combo_lbl.tooltip_text = I18n.t("bloodlust_combo_tip") if blood_frenzy_on else ""
		_set_font_color_cached(hud_combo_lbl, UITheme.CRIMSON_TEXT if blood_frenzy_on else UITheme.TEXT_WARM_AMBER)
		hud_combo_lbl.visible = true
	elif blood_frenzy_on:
		hud_combo_lbl.text = I18n.t("bloodlust_boss_short")
		hud_combo_lbl.tooltip_text = I18n.t("bloodlust_combo_tip")
		_set_font_color_cached(hud_combo_lbl, UITheme.CRIMSON_TEXT)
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
		var anom_col: Color = UITheme.ICE_TEXT if arena.active_anomaly == "rift" else (UITheme.ARCANE_TEXT if arena.active_anomaly == "soul" else UITheme.CRIMSON_TEXT)
		_set_font_color_cached(hud_anomaly_lbl, anom_col)
		_set_font_color_cached(hud_anomaly_lbl, Color.WHITE, "font_hover_color")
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
		var st_vis: bool = has_aura or has_ov or has_combo or blood_frenzy_on or has_anom or has_bonds or has_relics_h or has_mythic_r
		hud_status_pill.visible = st_vis
		if st_vis:
			var st_k: String = "%s|%s|%s|%s|%s|%s|%s" % [
				hud_aura_lbl.text if has_aura else "",
				hud_overload_lbl.text if has_ov else "",
				hud_combo_lbl.text if (has_combo or blood_frenzy_on) else "",
				hud_bonds_btn.text if has_bonds else "",
				hud_relics_btn.text if has_relics_h else "",
				hud_mythic_btn.text if has_mythic_r else "",
				hud_anomaly_lbl.text if has_anom else ""
			]
			if st_k != _last_status_pill_k:
				_last_status_pill_k = st_k
				hud_status_pill.reset_size()
		else:
			_last_status_pill_k = ""

	var boss: Dictionary = arena.get_active_boss()
	var shown_escape: float = INF
	if not boss.is_empty():
		hud_boss_wrap.visible = true
		if toast_box != null and toast_box.visible and toast_box.offset_top < hud_boss_wrap.offset_bottom + 4.0:
			var push_y: float = hud_boss_wrap.offset_bottom + 6.0
			toast_box.offset_top = push_y
			toast_box.offset_bottom = push_y + 52.0
		var b_id: String = str(boss["id"])
		var bmeta: Dictionary = GameData.ENEMIES[b_id]
		var ratio: float = clampf(100.0 * float(boss["hp"]) / maxf(1.0, float(boss["max_hp"])), 0.0, 100.0)
		var is_bounty_boss: bool = bool(boss.get("bounty_boss", false))
		var fill_kind: String = "xp" if bool(boss.get("xp_boss", false)) else ("bounty" if is_bounty_boss else "crimson")
		if fill_kind != _boss_prog_fill_kind:
			_boss_prog_fill_kind = fill_kind
			hud_boss_prog.add_theme_stylebox_override("fill", _boss_prog_fill_xp if fill_kind == "xp" else (_boss_prog_fill_bounty if fill_kind == "bounty" else _boss_prog_fill_crimson))
		if str(hud_boss_btn.get_meta("_boss_ico_id", "")) != b_id:
			hud_boss_btn.set_meta("_boss_ico_id", b_id)
			hud_boss_btn.icon = _foe_portrait(b_id)
		var cast_cd: float = float(boss.get("cast_cd", 999.0))
		var can_threat_cast: bool = arena.has_threat_boss_cast(boss)
		var casting_soon: bool = (cast_cd > 0.0 and cast_cd < 2.5 and can_threat_cast)
		var interrupt_flash: bool = Time.get_ticks_msec() < _boss_interrupt_flash_until
		var esc_rem: float = float(boss.get("escape_timer", 0.0)) if is_bounty_boss else 0.0
		var bounty_timer_on: bool = (is_bounty_boss and esc_rem > 0.0)
		var badge_on: bool = casting_soon or interrupt_flash or bounty_timer_on
		var sh_taps: int = int(boss.get("shield_taps", 0))
		var sh_hp: int = ceili(float(boss.get("shield", 0.0)))
		var sh_value: int = sh_hp if sh_hp > 0 else sh_taps
		var sh_tag: String = ("🛡%s " % _fmt_compact_num(sh_hp)) if sh_hp > 0 else (("🛡×%d " % sh_taps) if sh_taps > 0 else "")
		var db_shock: float = float(boss.get("shock_timer", 0.0))
		var db_sunder: float = float(boss.get("sunder_timer", 0.0))
		var db_anti: float = float(boss.get("anti_heal_timer", 0.0))
		var db_hex: float = float(boss.get("hex_timer", 0.0))
		var db_glyphs: String = ("⚡" if db_shock > 0.0 else "") + ("▼" if db_sunder > 0.0 else "") + ("✕" if db_anti > 0.0 else "") + ("✦" if db_hex > 0.0 else "")
		var db_tag: String = ("[%s] " % db_glyphs) if db_glyphs != "" else ""
		hud_boss_btn.offset_right = -116.0 if badge_on else 0.0
		hud_boss_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT if badge_on else HORIZONTAL_ALIGNMENT_CENTER
		if badge_on:
			hud_boss_btn.text = "%s%s%s %d%% (%s)" % [sh_tag, db_tag, I18n.pick(bmeta, "name"), int(round(ratio)), _fmt_compact_num(float(boss["hp"]))]
		else:
			hud_boss_btn.text = "%s%s%s  %d%% (%s / %s)" % [sh_tag, db_tag, I18n.pick(bmeta, "name"), int(round(ratio)), _fmt_compact_num(float(boss["hp"])), _fmt_compact_num(float(boss["max_hp"]))]
		var b_shred_i: int = int(round(float(boss.get("armor_shred", 0.0))))
		var b_arm_live: int = int(round(maxf(0.0, float(boss.get("armor", 0.0)) - float(boss.get("armor_shred", 0.0)))))
		var b_tip_k: String = "%s|%d|%d|%d|%d|%d|%d|%d|%d|%s" % [b_id, b_arm_live, b_shred_i, sh_value, int(ceil(db_shock)), int(ceil(db_sunder)), int(ceil(db_anti)), int(ceil(db_hex)), int(ceil(esc_rem)), I18n.lang]
		if b_tip_k != _last_boss_tip_k:
			_last_boss_tip_k = b_tip_k
			var arm_stat: String = I18n.tf("boss_bar_live_stat_fmt", [b_arm_live, sh_value]) + ((" (-%d)" % b_shred_i) if b_shred_i > 0 else "")
			var db_parts: PackedStringArray = PackedStringArray()
			if bounty_timer_on:
				db_parts.append(I18n.tf("bounty_escape_hud_fmt", [esc_rem]))
			if db_shock > 0.0:
				db_parts.append("⚡%s %.0fs" % [I18n.t("boss_debuff_shock"), ceil(db_shock)])
			if db_sunder > 0.0:
				db_parts.append("▼%s %.0fs" % [I18n.t("boss_debuff_sunder"), ceil(db_sunder)])
			if db_anti > 0.0:
				db_parts.append("✕%s %.0fs" % [I18n.t("boss_debuff_anti_heal"), ceil(db_anti)])
			if db_hex > 0.0:
				db_parts.append("✦%s %.0fs" % [I18n.t("boss_debuff_hex"), ceil(db_hex)])
			var db_line: String = ("\n" + " · ".join(db_parts)) if not db_parts.is_empty() else ""
			hud_boss_btn.tooltip_text = "%s · %s%s\n%s\n%s" % [I18n.pick(bmeta, "name"), arm_stat, db_line, I18n.t("codex_hint_" + b_id), I18n.t("boss_bar_tip")]
		if hud_boss_cast_badge != null:
			hud_boss_cast_badge.visible = badge_on
			if interrupt_flash:
				hud_boss_cast_badge.text = I18n.t("boss_delay_callout")
				if str(hud_boss_cast_badge.get_meta("badge_mode", "")) != "delay":
					hud_boss_cast_badge.add_theme_stylebox_override("normal", _boss_badge_delay_sb)
					_set_font_color_cached(hud_boss_cast_badge, Color(0.84, 1.0, 0.72))
					hud_boss_cast_badge.set_meta("badge_mode", "delay")
			elif bounty_timer_on:
				shown_escape = esc_rem
				var esc_urgent: bool = esc_rem <= 5.0
				hud_boss_cast_badge.text = I18n.tf("bounty_escape_hud_fmt", [esc_rem])
				var b_mode: String = "bounty_urg" if esc_urgent else "bounty"
				if str(hud_boss_cast_badge.get_meta("badge_mode", "")) != b_mode:
					hud_boss_cast_badge.add_theme_stylebox_override("normal", _boss_badge_warn_sb if esc_urgent else _make_style(Color(0.32, 0.20, 0.04, 0.96), UITheme.LOOT_RIM, 7, 2, 6, 1))
					_set_font_color_cached(hud_boss_cast_badge, Color(1.0, 0.42, 0.36) if esc_urgent else UITheme.LOOT_TEXT)
					hud_boss_cast_badge.set_meta("badge_mode", b_mode)
			elif casting_soon:
				hud_boss_cast_badge.text = I18n.tf("boss_cast_warn_fmt", [cast_cd])
				if str(hud_boss_cast_badge.get_meta("badge_mode", "")) != "warn":
					hud_boss_cast_badge.add_theme_stylebox_override("normal", _boss_badge_warn_sb)
					_set_font_color_cached(hud_boss_cast_badge, Color(1.0, 0.92, 0.42))
					hud_boss_cast_badge.set_meta("badge_mode", "warn")
	else:
		hud_boss_wrap.visible = false
		hud_boss_wrap.scale = Vector2.ONE
		_boss_trail_id = ""
		_boss_trail_ratio = 100.0
		_apply_boss_cast_style(false)
		if hud_boss_shield_bar != null:
			hud_boss_shield_bar.visible = false
		if hud_boss_cast_badge != null:
			hud_boss_cast_badge.visible = false
		if hud_boss_cast_bar != null:
			hud_boss_cast_bar.visible = false

	if hud_status_pill != null and is_instance_valid(hud_status_pill):
		var sp_st: int = int(hud_status_pill.get_meta("st_top", 8))
		var sp_sl: int = int(hud_status_pill.get_meta("sl", 8))
		if not _LayoutConstants.is_compact_top(vp_sz):
			hud_status_pill.position = Vector2(float(sp_sl), float(sp_st + 4))
		else:
			hud_status_pill.position = Vector2(float(sp_sl), float(sp_st + (88 if (hud_boss_wrap.visible and _LayoutConstants.is_status_stack(vp_sz)) else 50)))
	if dps_panel != null and is_instance_valid(dps_panel):
		dps_panel.update_bounds(int(dps_panel.get_meta("st_top", 8)), int(dps_panel.get_meta("sb_bot", 8)), vp_sz, hud_boss_wrap.visible)

	var ucd: float = float(arena.hero["ult_cd"])
	var h_xp_info: Dictionary = arena.get_hero_xp_progress()
	if hud_hero_lv_lbl != null:
		var lv_s: String = "Lv.%d" % int(arena.hero["lv"])
		if hud_hero_lv_lbl.text != lv_s:
			hud_hero_lv_lbl.text = lv_s
	if hud_hero_cd_lbl != null:
		var cd_s: String = ("%ds" % maxi(1, int(ceil(ucd)))) if ucd > 0.0 else ""
		if hud_hero_cd_lbl.text != cd_s:
			hud_hero_cd_lbl.text = cd_s
	if hud_hero_btn != null:
		var h_id_hud: String = str(arena.hero.get("id", GameData.selected_hero))
		var h_lv_cur: int = int(h_xp_info.get("lv", 1))
		var h_lv_max: int = int(h_xp_info.get("max_lv", 15))
		var h_tip_k: String = "%s|%d|%d|%d|%d|%d|%s" % [h_id_hud, int(ceil(ucd)), h_lv_cur, h_lv_max, int(h_xp_info.get("xp", 0)), int(summons), I18n.lang]
		if h_tip_k != _last_hero_tip_k:
			_last_hero_tip_k = h_tip_k
			var h_nm_hud: String = I18n.pick(GameData.HEROES.get(h_id_hud, GameData.HEROES["blademaster"]), "name")
			var h_ult_tip: String = I18n.tf("hero_ult_tip_cd_fmt", [h_nm_hud, ucd]) if ucd > 0.0 else I18n.tf("hero_ult_tip_ready_fmt", [h_nm_hud])
			var h_xp_line: String
			if h_lv_cur < h_lv_max:
				h_xp_line = I18n.tf("hero_xp_tip_fmt", [h_lv_cur, h_lv_max, int(h_xp_info.get("xp", 0)), int(h_xp_info.get("need", 100))])
			elif summons:
				h_xp_line = I18n.tf("hero_xp_max_tip_fmt", [h_lv_cur, h_lv_max, Arena.XP_OVERDRIVE_MAX_STACKS, xp_stack_pct])
			else:
				h_xp_line = I18n.tf("hero_xp_max_plain_tip_fmt", [h_lv_cur, h_lv_max])
			hud_hero_btn.tooltip_text = "%s\n%s" % [h_ult_tip, h_xp_line]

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
		var prev_od_badge: String = hud_overdrive_orb.badge_txt
		if od_t > 0.0:
			var od_sec_i: int = int(ceil(od_t))
			hud_overdrive_orb.badge_txt = I18n.t("overdrive_cd_cut_short" if od_t >= 23.0 else "overdrive_ext_short") if arena.run_souls >= 3 else ""
			hud_overdrive_orb.tooltip_text = I18n.tf("overdrive_rem_fmt", [od_sec_i])
		elif arena.run_souls < 3:
			hud_overdrive_orb.badge_txt = "%d/3◈" % arena.run_souls
			hud_overdrive_orb.tooltip_text = I18n.tf("overdrive_need_souls_fmt", [arena.run_souls, 3]) + "\n" + I18n.t("overdrive_tip")
		else:
			hud_overdrive_orb.badge_txt = "3◈"
			hud_overdrive_orb.tooltip_text = I18n.t("overdrive_tip")
		if hud_overdrive_orb.badge_txt != prev_od_badge:
			hud_overdrive_orb.queue_redraw()

	if hud_zoom_btn != null:
		var zm_txt: String = "⊕\n%d%%" % int(round(arena.cam_zoom * 100.0))
		if hud_zoom_btn.text != zm_txt:
			hud_zoom_btn.text = zm_txt

	if hud_xp_btn != null and summons:
		var xp_unlock_w: int = arena.get_xp_unlock_wave()
		var xp_locked_w: bool = arena.wave < xp_unlock_w
		var xp_ch: int = arena.get_xp_charges()
		var xp_mx: int = arena.get_xp_max_charges()
		var xp_cd_max: float = maxf(0.01, arena.get_xp_boss_cd_duration())
		var xp_cd_i: int = int(ceil(arena.xp_boss_cd))
		var xp_ratio: float = 0.0 if xp_locked_w else (1.0 if xp_ch >= xp_mx else clampf(1.0 - arena.xp_boss_cd / xp_cd_max, 0.0, 1.0))
		var xp_tip_base: String
		if xp_locked_w:
			xp_tip_base = I18n.tf("xp_locked_wave_fmt", [xp_unlock_w])
		elif xp_ov_now >= Arena.XP_OVERDRIVE_MAX_STACKS and int(h_xp_info.get("lv", 1)) >= int(h_xp_info.get("max_lv", 15)):
			xp_tip_base = I18n.tf("xp_tip_capped_fmt", [xp_ch, xp_mx])
		else:
			xp_tip_base = I18n.tf("xp_tip_charge_fmt", [xp_ch, xp_mx, Arena.XP_OVERDRIVE_MAX_STACKS, xp_stack_pct])
		if not xp_locked_w and xp_ch > 0 and xp_ch < xp_mx and xp_cd_i > 0:
			xp_tip_base += "\n" + I18n.tf("boss_btn_next_cd_tip_fmt", [xp_cd_i])
		var xp_can: bool = arena.can_summon_xp_boss()
		var xp_nm: String = I18n.t("xp_orb_name")
		var xp_pill: String = ("%s W%d" % [xp_nm, xp_unlock_w]) if xp_locked_w else ("%s %d/%d" % [xp_nm, xp_ch, xp_mx])
		var xp_corner_cd: String = ("%ds" % xp_cd_i) if (not xp_locked_w and xp_ch > 0 and xp_ch < xp_mx and xp_cd_i > 0) else ""
		if xp_locked_w:
			hud_xp_btn.set_charge_state("xp", "locked", xp_ch, xp_mx, 0.0, xp_cd_max, 0.0, xp_pill, "W%d" % xp_unlock_w, "", "", true, xp_tip_base, true)
		elif xp_ch <= 0:
			var xp_wait_cd: int = maxi(1, xp_cd_i)
			hud_xp_btn.set_charge_state("xp", "cd", xp_ch, xp_mx, arena.xp_boss_cd, xp_cd_max, xp_ratio, xp_pill, "%ds" % xp_wait_cd, "", "", true, I18n.tf("boss_btn_cd_tip_fmt", [xp_wait_cd]) + "\n" + xp_tip_base, true)
		elif not arena.in_wave or not xp_can:
			hud_xp_btn.set_charge_state("xp", "idle", xp_ch, xp_mx, arena.xp_boss_cd, xp_cd_max, xp_ratio, xp_pill, "", xp_corner_cd, "", true, (I18n.t("boss_btn_wait_wave_tip") + "\n" if not arena.in_wave else "") + xp_tip_base, true)
		else:
			hud_xp_btn.set_charge_state("xp", "ready", xp_ch, xp_mx, arena.xp_boss_cd, xp_cd_max, xp_ratio, xp_pill, "", xp_corner_cd, "", true, xp_tip_base, false)

	if hud_bounty_btn != null:
		if arena.vault_mode:
			var v_prep_b: float = arena.get_vault_prep_timer()
			if v_prep_b > 0.0:
				var v_sec: int = maxi(1, int(ceil(v_prep_b)))
				var v_r: float = clampf(1.0 - v_prep_b / 10.0, 0.0, 1.0)
				hud_bounty_btn.set_charge_state("vault_start", "ready", 1, 1, v_prep_b, 10.0, v_r, _clean_glyphs(I18n.t("vault_start_now")), "%ds" % v_sec, "", "", true, _clean_glyphs(I18n.tf("vault_prep_fmt", [v_sec])), false)
			else:
				hud_bounty_btn.set_charge_state("vault_settle", "ready", 1, 1, 0.0, 1.0, 1.0, _clean_glyphs(I18n.t("early_settle")), "", "", "", true, I18n.t("vault_early_settle_tip"), false)
		elif summons:
			var b_unlock_w: int = arena.get_bounty_unlock_wave()
			var b_locked_w: bool = arena.wave < b_unlock_w
			var b_ch: int = arena.get_bounty_charges()
			var b_mx: int = arena.get_bounty_max_charges()
			var b_dep: int = arena.get_bounty_deposit()
			var b_cd_max: float = maxf(0.01, arena.get_bounty_cd_duration())
			var b_cd_i: int = int(ceil(arena.bounty_cd))
			var b_ratio: float = 0.0 if b_locked_w else (1.0 if b_ch >= b_mx else clampf(1.0 - arena.bounty_cd / b_cd_max, 0.0, 1.0))
			var b_duration: int = int(arena.get_bounty_escape_time())
			var b_tip_base: String
			if b_locked_w:
				b_tip_base = I18n.tf("bounty_locked_wave_fmt", [b_unlock_w])
			else:
				b_tip_base = I18n.tf("bounty_tip_bet_fmt", [b_dep, b_ch, b_mx, b_duration, Arena.BOUNTY_DEPOSIT_RETURN])
				b_tip_base += "\n" + I18n.t("bounty_hammer_claimed" if arena.bounty_hammer_claimed else "bounty_hammer_available")
				if b_ch > 0 and b_ch < b_mx and b_cd_i > 0:
					b_tip_base += "\n" + I18n.tf("boss_btn_next_cd_tip_fmt", [b_cd_i])
			var b_can: bool = arena.can_summon_bounty()
			var b_nm: String = I18n.t("bounty_orb_name")
			# Keep the nearest escape visible even when another boss owns the top bar.
			if not b_locked_w and not boss.is_empty():
				var nearest_escape: float = shown_escape
				for en in arena.enemies:
					if not bool(en.get("bounty_boss", false)) or float(en["hp"]) <= 0.0:
						continue
					var remaining: float = float(en.get("escape_timer", 0.0))
					if remaining > 0.0:
						nearest_escape = minf(nearest_escape, remaining)
				if nearest_escape < shown_escape:
					b_nm = I18n.tf("bounty_escape_pill_fmt", [ceili(nearest_escape)])
					b_tip_base = I18n.tf("bounty_escape_hud_fmt", [nearest_escape]) + "\n" + b_tip_base
			var b_pill: String = ("%s W%d" % [b_nm, b_unlock_w]) if b_locked_w else ("%s %d/%d" % [b_nm, b_ch, b_mx])
			var b_cost_txt: String = "" if b_locked_w else ("%dG" % b_dep)
			var b_afford: bool = (arena.gold >= b_dep)
			var b_corner_cd: String = ("%ds" % b_cd_i) if (not b_locked_w and b_ch > 0 and b_ch < b_mx and b_cd_i > 0) else ""
			if b_locked_w:
				hud_bounty_btn.set_charge_state("bounty", "locked", b_ch, b_mx, 0.0, b_cd_max, 0.0, b_pill, "W%d" % b_unlock_w, "", "", true, b_tip_base, true)
			elif b_ch <= 0:
				var b_wait_cd: int = maxi(1, b_cd_i)
				hud_bounty_btn.set_charge_state("bounty", "cd", b_ch, b_mx, arena.bounty_cd, b_cd_max, b_ratio, b_pill, "%ds" % b_wait_cd, "", b_cost_txt, b_afford, I18n.tf("boss_btn_cd_tip_fmt", [b_wait_cd]) + "\n" + b_tip_base, true)
			elif not arena.in_wave or not b_can:
				var b_extra: String = ""
				if not arena.in_wave:
					b_extra = I18n.t("boss_btn_wait_wave_tip") + "\n"
				elif b_ch > 0 and arena.gold < b_dep:
					b_extra = I18n.tf("shortfall_gold_fmt", [b_dep - arena.gold]) + "\n"
				hud_bounty_btn.set_charge_state("bounty", "idle", b_ch, b_mx, arena.bounty_cd, b_cd_max, b_ratio, b_pill, "", b_corner_cd, b_cost_txt, b_afford, b_extra + b_tip_base, true)
			else:
				hud_bounty_btn.set_charge_state("bounty", "ready", b_ch, b_mx, arena.bounty_cd, b_cd_max, b_ratio, b_pill, "", b_corner_cd, b_cost_txt, b_afford, b_tip_base, false)

	if hud_shield_lbl != null and hud_next_wave_btn != null:
		var ec_urgent: bool = false
		var w1_auto_lbl_col: Color = Color.TRANSPARENT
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
		elif arena.is_wave1_auto_countdown_active():
			var w1_t: float = maxf(0.1, arena.get_wave1_auto_timer())
			var w1_paused: bool = arena.is_wave1_auto_paused()
			hud_shield_lbl.text = I18n.tf("shield_auto_w1_fmt", [w1_t])
			hud_next_wave_btn.tooltip_text = I18n.t("shield_auto_w1_paused_tip" if w1_paused else "shield_auto_w1_tip")
			hud_next_wave_btn.disabled = not arena.can_call_next_wave()
			w1_auto_lbl_col = Color(0.92, 0.86, 0.68) if w1_paused else Color(0.62, 1.0, 0.74)
		else:
			hud_shield_lbl.text = I18n.t("shield_next")
			hud_next_wave_btn.tooltip_text = I18n.t("next_wave_tip")
			hud_next_wave_btn.disabled = not arena.can_call_next_wave()
		var sh_col: Color = w1_auto_lbl_col if w1_auto_lbl_col.a > 0.0 else (Color(1.0, 0.72, 0.56) if ec_urgent else (Color(1.0, 0.96, 0.86) if hud_next_wave_btn.disabled else GOLD_TEXT))
		_set_font_color_cached(hud_shield_lbl, sh_col)

func _refresh_battle_hud() -> void:
	if not battle_layer.visible or hud_speed_btn == null or arena == null:
		return
	_sync_optional_boss_buttons()
	_force_live_text = true
	_live_hud_acc = 0.0
	_refresh_quick_offer()
	if not is_equal_approx(arena.game_speed, _last_game_speed):
		_last_game_speed = arena.game_speed
		hud_speed_btn.text = "⏩\n%.1fx" % arena.game_speed
		if arena.game_speed >= 2.8:
			_set_font_color_cached(hud_speed_btn, UITheme.ARCANE_TEXT)
		elif arena.game_speed >= 1.9:
			_set_font_color_cached(hud_speed_btn, UITheme.EMERALD_TEXT)
		elif arena.game_speed >= 1.4:
			_set_font_color_cached(hud_speed_btn, UITheme.LOOT_TEXT)
		else:
			_set_font_color_cached(hud_speed_btn, UITheme.TEXT_PRIMARY)
	if hud_zoom_btn != null:
		var z_txt: String = "⊕\n%d%%" % int(round(arena.cam_zoom * 100.0))
		if hud_zoom_btn.text != z_txt:
			hud_zoom_btn.text = z_txt
	var narrow_tog: bool = _LayoutConstants.is_narrow(get_viewport_rect().size)
	var narrow_i: int = 1 if narrow_tog else 0
	var aw_i: int = 1 if arena.auto_wave else 0
	var ac_i: int = 1 if arena.auto_combat else 0
	if hud_auto_btn != null and (aw_i != _last_auto_wave or narrow_i != _last_narrow_tog):
		_last_auto_wave = aw_i
		if narrow_tog:
			hud_auto_btn.text = I18n.t("auto_wave_narrow_on" if arena.auto_wave else "auto_wave_narrow_off")
		else:
			hud_auto_btn.text = I18n.t("auto_wave_short_on" if arena.auto_wave else "auto_wave_short_off")
		hud_auto_btn.tooltip_text = "%s\n%s" % [I18n.t("auto_wave_on" if arena.auto_wave else "auto_wave_off"), I18n.t("auto_wave_btn_tip")]
		_apply_toggle_pill_style(hud_auto_btn, arena.auto_wave)
	if hud_auto_combat_btn != null and (ac_i != _last_auto_combat or narrow_i != _last_narrow_tog):
		_last_auto_combat = ac_i
		if narrow_tog:
			hud_auto_combat_btn.text = I18n.t("auto_combat_narrow_on" if arena.auto_combat else "auto_combat_narrow_off")
		else:
			hud_auto_combat_btn.text = I18n.t("auto_combat_short_on" if arena.auto_combat else "auto_combat_short_off")
		hud_auto_combat_btn.tooltip_text = "%s\n%s" % [I18n.t("auto_combat_on" if arena.auto_combat else "auto_combat_off"), I18n.t("auto_combat_btn_tip")]
		_apply_toggle_pill_style(hud_auto_combat_btn, arena.auto_combat)
	_last_narrow_tog = narrow_i
	var anom_k: String = "%s|%d|%d" % [arena.active_anomaly, int(arena.endless_mode), arena.wave]
	if anom_k != _last_anomaly_key:
		_last_anomaly_key = anom_k
		if arena.active_anomaly != "":
			var full_anom: String = I18n.t("anom_" + arena.active_anomaly)
			var anom_short: String = I18n.t("anom_" + arena.active_anomaly + "_short").trim_suffix(" ▸")
			var anom_txt: String = anom_short
			var anom_tip: String = full_anom
			if arena.endless_mode:
				var na: Dictionary = arena.get_next_abyss_anomaly_info()
				anom_txt += " (%dW)" % int(na["waves_left"])
				anom_tip += "\n" + I18n.tf("anom_next_fmt", [int(na["waves_left"]), int(na["next_wave"]), I18n.t("anom_" + str(na["next_id"]))])
			anom_txt += " ▸"
			hud_anomaly_lbl.text = anom_txt
			hud_anomaly_lbl.tooltip_text = anom_tip
		else:
			hud_anomaly_lbl.text = ""
			hud_anomaly_lbl.tooltip_text = ""
	_refresh_mythic_ready_pad()
	var dps_i: int = 1 if dps_panel_open else 0
	if dps_i != _last_dps_btn_open:
		_last_dps_btn_open = dps_i
		if hud_dps_btn != null:
			hud_dps_btn.modulate = Color(0.82, 1.0, 0.86) if dps_panel_open else Color.WHITE
		if dps_panel != null:
			dps_panel.visible = dps_panel_open
	if dps_panel != null and dps_panel.visible:
		dps_panel.refresh(arena, false)

func _on_boss_interrupted(_boss_id: String, _delay_sec: float) -> void:
	_boss_interrupt_flash_until = Time.get_ticks_msec() + 650
	AudioManager.play_boss_interrupt_sfx()
	if hud_boss_wrap != null and hud_boss_wrap.visible and is_inside_tree():
		_boss_interrupt_tween = _pop_tween(hud_boss_wrap, Vector2(1.06, 1.08), Color.WHITE, 0.10, 0.22)
	_hud_dirty = true
	_force_live_text = true

func _fmt_compact_num(v: float) -> String:
	if v >= 1000000000.0:
		return "%.1fB" % (v / 1000000000.0)
	if v >= 1000000.0:
		return "%.1fM" % (v / 1000000.0)
	if v >= 10000.0:
		return "%.1fK" % (v / 1000.0)
	return "%d" % int(round(v))

func _rebuild_dps_bars() -> void:
	if dps_panel != null and arena != null:
		dps_panel.refresh(arena, true)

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
		arena.sync_wave1_auto_state()
		arena.queue_redraw()
		_refresh_quick_offer()
	_clear_modals()

func _open_pad_dialog(pad_idx: int, animate: bool = true) -> void:
	if pad_idx < 0 or pad_idx >= arena.pads.size():
		return
	_active_pad_dialog_idx = pad_idx
	arena.selected_pad = pad_idx
	arena.sync_wave1_auto_state()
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
	var vp_b0: Vector2 = get_viewport().get_visible_rect().size
	var narrow_b0: bool = _LayoutConstants.is_tiny(vp_b0)
	var title: String = I18n.t("build_tower")
	if bool(p["vip"]):
		title += (" · ★VIP" if narrow_b0 else ("  ·  " + I18n.t("vip_pad_bonus")))
	elif bool(p["econ_zone"]):
		title += (" · ◆+22%" if narrow_b0 else ("  ·  " + I18n.t("econ_zone_bonus")))
	var vb: VBoxContainer = _create_modal_card(title, Vector2(950.0, 448.0), true)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer

	_pad_dialog_gold_lbl = Label.new()
	_pad_dialog_gold_lbl.text = "◆ %dG   %s%d" % [arena.gold, I18n.t("hammer_unit_short"), arena.hammers]
	_style_outlined_label(_pad_dialog_gold_lbl, UITheme.FS_SMALL, GOLD_TEXT, 2)
	hdr.add_child(_pad_dialog_gold_lbl)

	var cb: Button = _make_btn("✕ " + I18n.t("close"), Vector2(88.0, 48.0), Color(0.68, 0.20, 0.18), UITheme.FS_MIN)
	cb.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_close_pad_dialog()
	)
	hdr.add_child(cb)

	var vp_b: Vector2 = get_viewport().get_visible_rect().size
	var compact_build: bool = _LayoutConstants.is_compact_h(vp_b) or _LayoutConstants.is_medium(vp_b)
	var tip_l: Label = Label.new()
	tip_l.text = I18n.t("tap_outside_tip")
	tip_l.visible = not compact_build
	tip_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	tip_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	vb.add_child(tip_l)
	var b_scroll: ScrollContainer = ScrollContainer.new()
	b_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	b_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(b_scroll)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2 if compact_build else 3
	grid.add_theme_constant_override("h_separation", 8 if compact_build else 10)
	grid.add_theme_constant_override("v_separation", 8 if compact_build else 10)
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
			card.custom_minimum_size = Vector2(0.0, 114.0 if syn_txt != "" else 102.0)
		var p_mod: Color = Color.WHITE if can_afford else Color(0.68, 0.70, 0.76, 0.86)
		var card_sb: StyleBoxFlat = UITheme.make_card(syn_txt != "" and can_afford, 0, 0, p_mod, UITheme.EMERALD_RIM if (syn_txt != "" and can_afford) else Color(0.0, 0.0, 0.0, -1.0))
		card.add_theme_stylebox_override("panel", card_sb)
		grid.add_child(card)

		var stack: Control = Control.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(stack)

		var inner_mc: MarginContainer = MarginContainer.new()
		inner_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner_mc.add_theme_constant_override("margin_left", 10 if compact_build else 12)
		inner_mc.add_theme_constant_override("margin_right", 10 if compact_build else 12)
		inner_mc.add_theme_constant_override("margin_top", 8 if compact_build else 10)
		inner_mc.add_theme_constant_override("margin_bottom", 8 if compact_build else 10)
		inner_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(inner_mc)

		var face := VBoxContainer.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_theme_constant_override("separation", 3)
		inner_mc.add_child(face)
		var chb := HBoxContainer.new()
		chb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		chb.add_theme_constant_override("separation", 8)
		chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(chb)
		if not compact_build:
			face.add_child(_armory_preview(bt))

		var ico_center: CenterContainer = CenterContainer.new()
		ico_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(ico_center)
		var tr := _armory_icon(bt, "", 46.0 if compact_build else 54.0)
		tr.modulate = Color.WHITE if can_afford else Color(0.58, 0.56, 0.54)
		ico_center.add_child(tr)

		var rvb: VBoxContainer = VBoxContainer.new()
		rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvb.add_theme_constant_override("separation", 3)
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
		nm_l.add_theme_font_size_override("font_size", 15)
		nm_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY if can_afford else UITheme.TEXT_MUTED)
		top_row.add_child(nm_l)

		var cost_l: Label = Label.new()
		cost_l.text = "%dG" % cost
		cost_l.add_theme_font_size_override("font_size", 15)
		cost_l.add_theme_color_override("font_color", UITheme.LOOT_TEXT if can_afford else UITheme.CRIMSON_TEXT)
		top_row.add_child(cost_l)

		var role_l: Label = Label.new()
		role_l.text = _clean_glyphs(I18n.t("cap_tag_" + bt) + I18n.t("role_" + bt))
		role_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role_l.add_theme_constant_override("line_spacing", -2)
		role_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
		st_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		st_l.add_theme_color_override("font_color", INK_BLUE)
		rvb.add_child(st_l)

		if syn_txt != "":
			var syn_l: Label = Label.new()
			syn_l.text = syn_txt
			syn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			syn_l.add_theme_constant_override("line_spacing", -3)
			syn_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
			bt_tip += "\n" + syn_txt
		if not can_afford:
			bt_tip += "\n" + I18n.tf("shortfall_gold_fmt", [cost - arena.gold])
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
		text = "%s · %s HP (%d%%)" % [I18n.pick(GameData.ENEMIES[target.id], "name"), _fmt_compact_num(target.hp), hp]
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
	var vb: VBoxContainer = _create_modal_card(hdr_title, Vector2(840.0, 476.0), true, animate)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer

	_pad_dialog_gold_lbl = Label.new()
	_pad_dialog_gold_lbl.text = "◆ %dG   %s%d" % [arena.gold, I18n.t("hammer_unit_short"), arena.hammers]
	_style_outlined_label(_pad_dialog_gold_lbl, UITheme.FS_SMALL, GOLD_TEXT, 2)
	hdr.add_child(_pad_dialog_gold_lbl)

	var cb: Button = _make_btn("✕ " + I18n.t("close"), Vector2(88.0, 48.0), Color(0.68, 0.20, 0.18), UITheme.FS_MIN)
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
	body_hb.add_theme_constant_override("separation", 12)
	body_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_sc.add_child(body_hb)

	var vp_insp: Vector2 = get_viewport_rect().size
	var compact_insp: bool = _LayoutConstants.is_compact_h(vp_insp) or _LayoutConstants.is_narrow_lobby(vp_insp)
	var narrow_insp: bool = vp_insp.x < _LayoutConstants.BP_CREST_MIN
	# Left Obsidian Dossier Card: Tower Art & Live Tactical Stats
	var left_card: PanelContainer = PanelContainer.new()
	left_card.custom_minimum_size = Vector2(184.0 if narrow_insp else (244.0 if compact_insp else 318.0), 0.0)
	left_card.add_theme_stylebox_override("panel", _make_parchment_style(is_mythic, 8 if narrow_insp else (10 if compact_insp else 12), 6 if compact_insp else 8))
	body_hb.add_child(left_card)

	var lvb: VBoxContainer = VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 5 if compact_insp else 6)
	left_card.add_child(lvb)

	var top_profile: HBoxContainer = HBoxContainer.new()
	top_profile.add_theme_constant_override("separation", 8 if compact_insp else 10)
	lvb.add_child(top_profile)

	top_profile.add_child(_armory_icon(mid if is_mythic else tid, p.branch, 48.0 if compact_insp else 54.0))

	var p_meta_vb: VBoxContainer = VBoxContainer.new()
	p_meta_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_meta_vb.add_theme_constant_override("separation", 4)
	top_profile.add_child(p_meta_vb)

	var role_txt: String = I18n.pick(tmeta, "desc") if is_mythic else I18n.t("role_" + tid)
	var role_lbl: Label = Label.new()
	role_lbl.text = role_txt
	role_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	role_lbl.add_theme_color_override("font_color", INK_DARK)
	p_meta_vb.add_child(role_lbl)

	if bool(p["vip"]):
		var vip_l: Label = Label.new()
		vip_l.text = I18n.t("vip_pad_bonus")
		vip_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		vip_l.add_theme_color_override("font_color", INK_RED)
		p_meta_vb.add_child(vip_l)

	if not is_mythic and str(p["branch"]) != "":
		for br in GameData.TOWERS[tid]["branches"]:
			var bd: Dictionary = br
			if str(bd["id"]) == str(p["branch"]):
				var br_l: Label = Label.new()
				br_l.text = "✦ %s: %s" % [I18n.pick(bd, "name"), I18n.pick(bd, "desc")]
				br_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				br_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
				br_l.add_theme_color_override("font_color", INK_GREEN)
				p_meta_vb.add_child(br_l)

	var st: Dictionary = arena.get_pad_tower_stats(pad_idx)
	var cur_dmg: int = int(round(float(st.get("dmg", 0.0))))
	var nxt_dmg: int = int(round(float(st.get("next_dmg", 0.0))))
	var dmg_str: String = "%d → %d" % [cur_dmg, nxt_dmg] if nxt_dmg > cur_dmg else str(cur_dmg)

	var stats_box: PanelContainer = PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", UITheme.make_well(9, 6, UITheme.GOLD_MUTED, 8))
	lvb.add_child(stats_box)

	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = 2
	s_grid.add_theme_constant_override("h_separation", 10)
	s_grid.add_theme_constant_override("v_separation", 3)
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
		kl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
		vl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
			var b_str_v: float = arena.get_bond_strength(bid)
			matching_bonds.append({"name": I18n.pick(b_meta, "name"), "desc": I18n.pick(b_meta, "desc"), "strength": b_str_v})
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
		b_hdr_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		b_hdr_l.add_theme_color_override("font_color", INK_MID)
		b_chips_hb.add_child(b_hdr_l)
		for bm_d in matching_bonds:
			var b_str_m: float = float(bm_d.get("strength", 1.0))
			var is_full_b: bool = b_str_m >= 0.99
			var is_mid_b: bool = (not is_full_b) and b_str_m >= 0.65
			var b_badge_k: String = "bond_full_badge" if is_full_b else ("bond_mid_badge" if is_mid_b else "bond_half_badge")
			var b_pc: PanelContainer = PanelContainer.new()
			if is_full_b:
				b_pc.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.44, 0.24), UITheme.EMERALD_RIM, 6, 1, 6, 1))
			elif is_mid_b:
				b_pc.add_theme_stylebox_override("panel", _make_style(Color(0.16, 0.34, 0.50), UITheme.ICE_RIM, 6, 1, 6, 1))
			else:
				b_pc.add_theme_stylebox_override("panel", _make_style(Color(0.42, 0.28, 0.08), UITheme.LOOT_RIM, 6, 1, 6, 1))
			b_pc.tooltip_text = "%s [%s]\n%s" % [str(bm_d["name"]), I18n.t(b_badge_k), str(bm_d["desc"])]
			b_chips_hb.add_child(b_pc)
			var b_lb: Label = Label.new()
			b_lb.text = "✦ %s (%d%%)" % [str(bm_d["name"]), int(round(b_str_m * 100.0))]
			_style_outlined_label(b_lb, UITheme.FS_MIN, Color.WHITE if is_full_b else (UITheme.ICE_TEXT if is_mid_b else UITheme.LOOT_TEXT), 2)
			b_pc.add_child(b_lb)
		for nb_d in near_bonds:
			var nb_pc: PanelContainer = PanelContainer.new()
			nb_pc.add_theme_stylebox_override("panel", _make_style(Color(0.58, 0.42, 0.16, 0.82), Color(0.94, 0.78, 0.36), 6, 1, 6, 1))
			nb_pc.tooltip_text = str(nb_d["desc"])
			b_chips_hb.add_child(nb_pc)
			var nb_lb: Label = Label.new()
			nb_lb.text = I18n.tf("inspector_bond_near_fmt", [str(nb_d["name"])])
			_style_outlined_label(nb_lb, UITheme.FS_MIN, Color(1.0, 0.94, 0.76), 2)
			nb_pc.add_child(nb_lb)

	var pd_gems: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
	var g_slots: Array = pd_gems.get(tid, [0, 0])
	var slot2_open: bool = GemSystem.is_second_slot_unlocked()
	var gem_box: PanelContainer = PanelContainer.new()
	gem_box.add_theme_stylebox_override("panel", UITheme.make_well(8, 5, UITheme.GOLD_MUTED, 8))
	lvb.add_child(gem_box)

	var gem_vb: VBoxContainer = VBoxContainer.new()
	gem_vb.add_theme_constant_override("separation", 3)
	gem_box.add_child(gem_vb)

	var r_text_cols: Array[Color] = [UITheme.TEXT_SECONDARY, UITheme.ICE_TEXT, UITheme.ARCANE_TEXT, UITheme.LOOT_TEXT, UITheme.CRIMSON_TEXT]
	for si in range(2):
		var is_lck_slot: bool = (si == 1 and not slot2_open)
		var gd: Dictionary = GemSystem.get_gem_by_uid(int(g_slots[si])) if (not is_lck_slot and si < g_slots.size()) else {}
		var s_hb: HBoxContainer = HBoxContainer.new()
		s_hb.add_theme_constant_override("separation", 8)
		gem_vb.add_child(s_hb)
		s_hb.add_child(_make_gem_socket_badge(gd, is_lck_slot, 26.0, si == 1 and slot2_open))

		var gl: Label = Label.new()
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.clip_text = true
		gl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		gl.mouse_filter = Control.MOUSE_FILTER_PASS
		gl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		if is_lck_slot:
			gl.text = _clean_glyphs(I18n.t("locked_slot2"))
			gl.add_theme_color_override("font_color", INK_MID)
		elif gd.is_empty():
			var st_insp: String = I18n.t("gem_slot_mech_tag") if si == 0 else ("%s %s" % [I18n.t("gem_slot_univ_tag"), I18n.t("slot_eff_75_tag")])
			gl.text = "%s (%s)" % [I18n.t("empty_slot"), st_insp]
			gl.add_theme_color_override("font_color", INK_MID)
		else:
			var gr: int = clampi(int(gd.get("rarity", 0)), 0, 4)
			var eff_sfx: String = (" [%s]" % I18n.t("slot_eff_75_tag")) if si == 1 else ""
			gl.text = "[%s] %s%s" % [GemSystem.get_rarity_name(gr), GemSystem.format_gem_desc(gd), eff_sfx]
			gl.tooltip_text = gl.text
			gl.add_theme_color_override("font_color", r_text_cols[gr])
		s_hb.add_child(gl)

	# Right Column: Upgrades, Specialization Branches, Mythic Fusion & Controls
	var rvb: VBoxContainer = VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 5 if compact_insp else 8)
	body_hb.add_child(rvb)

	if not is_mythic and lv == 4 and str(p["branch"]) == "":
		var b_hdr: Label = Label.new()
		b_hdr.text = "✦ " + I18n.t("branch_pick_title")
		_style_outlined_label(b_hdr, UITheme.FS_MIN if compact_insp else UITheme.FS_BODY, GOLD_TEXT, 3)
		rvb.add_child(b_hdr)

		var bhb: HBoxContainer = HBoxContainer.new()
		bhb.add_theme_constant_override("separation", 8 if compact_insp else 12)
		bhb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		rvb.add_child(bhb)

		for br in GameData.TOWERS[tid]["branches"]:
			var bd: Dictionary = br
			var bc: PanelContainer = PanelContainer.new()
			bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bc.add_theme_stylebox_override("panel", _make_parchment_style(true, 8 if compact_insp else 10, 5 if compact_insp else 6))
			bhb.add_child(bc)

			var bvb: VBoxContainer = VBoxContainer.new()
			bvb.add_theme_constant_override("separation", 2 if compact_insp else 3)
			bc.add_child(bvb)
			bvb.add_child(_armory_icon(tid, bd.id, 34.0 if compact_insp else 44.0))

			var bnl: Label = Label.new()
			bnl.text = I18n.pick(bd, "name")
			bnl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bnl.clip_text = true
			bnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			bnl.add_theme_font_size_override("font_size", UITheme.FS_MIN if compact_insp else UITheme.FS_BODY)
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
				pill_hb.add_theme_constant_override("v_separation", 2)
				bvb.add_child(pill_hb)
				var t_arr: Array = trait_cols[br_id_p]
				for ti_p in range(t_arr.size()):
					var t_pc: PanelContainer = PanelContainer.new()
					var t_col: Color = t_arr[ti_p]
					t_pc.add_theme_stylebox_override("panel", _make_style(t_col, t_col.lightened(0.32), 5, 1, 5, 1))
					pill_hb.add_child(t_pc)
					var t_lb: Label = Label.new()
					t_lb.text = I18n.t("branch_trait_%s_%d" % [br_id_p, ti_p + 1])
					_style_outlined_label(t_lb, 12 if compact_insp else UITheme.FS_MIN, Color.WHITE, 2)
					t_pc.add_child(t_lb)
			var bdl: Label = Label.new()
			bdl.text = I18n.pick(bd, "desc")
			bdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bdl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bdl.add_theme_constant_override("line_spacing", -2 if compact_insp else 0)
			bdl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			bdl.add_theme_color_override("font_color", INK_MID)
			var inset := MarginContainer.new()
			inset.add_theme_constant_override("margin_left", 4 if compact_insp else 8)
			inset.add_theme_constant_override("margin_right", 4 if compact_insp else 8)
			inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
			inset.add_child(bdl)
			bvb.add_child(inset)

			var bid: String = str(bd["id"])
			var pick_b: Button = _make_btn(I18n.t("confirm"), Vector2(0.0 if compact_insp else 120.0, 48.0), Color(0.2, 0.56, 0.28), UITheme.FS_MIN)
			pick_b.pressed.connect(func () -> void:
				arena.choose_branch(pad_idx, bid)
				_refresh_quick_offer()
				_hud_dirty = true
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
				var hm_b: Button = _make_btn("%s (%d)" % [_clean_glyphs(I18n.t("hammer_up")), arena.hammers], Vector2(0.0 if compact_insp else 240.0, 48.0 if compact_insp else 50.0), Color(0.62, 0.42, 0.12), 14 if compact_insp else 15, _get_tex("res://assets/sprites/loot/loot_hammer.png"))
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
				f_sub.add_theme_font_size_override("font_size", UITheme.FS_MIN)
				f_sub.add_theme_color_override("font_color", UITheme.TEXT_WARM_AMBER)
				f_info_vb.add_child(f_sub)

				var fdl: Label = Label.new()
				fdl.text = I18n.pick(fm, "desc")
				fdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				fdl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
			rec_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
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
						hl.add_theme_color_override("font_color", UITheme.TEXT_WARM_AMBER)
					else:
						hl.text = I18n.tf("fusion_too_far_fmt", [pnm])
						hl.add_theme_color_override("font_color", INK_RED)
					hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					hl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
					rec_vb.add_child(hl)

		var cur_star_i: int = int(arena.pads[pad_idx].get("star_lv", 0))
		if arena.can_star_break(pad_idx):
			var sp_lbl: Label = Label.new()
			var sb_step_info: Dictionary = Arena.get_star_break_step_pct(cur_star_i + 1)
			var sp_pct: String = str(sb_step_info.get("dmg_pct", 11 if cur_star_i < 10 else 8))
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
			_style_outlined_label(sp_lbl, UITheme.FS_MIN, GOLD_TEXT, 2)
			rvb.add_child(sp_lbl)

			var sb_row: HBoxContainer = HBoxContainer.new()
			sb_row.add_theme_constant_override("separation", 6)
			rvb.add_child(sb_row)

			var scost: int = arena.star_break_cost(pad_idx)
			var hcost: int = arena.star_break_hammer_cost(pad_idx)
			var h_gcost: int = arena.star_break_hammer_gold_cost(pad_idx)
			var use_h: bool = arena.hammers >= hcost
			var batch_plan: Dictionary = arena.preview_star_break_batch(pad_idx, 5, use_h)
			var b_steps: int = int(batch_plan.get("steps", 0))
			var sb_lbl_head: String = I18n.t("star_break_short") if (compact_insp or b_steps >= 2) else I18n.t("star_break")
			var hm_t_s: String = I18n.t("hammer_unit_short")
			var h_cost_str: String = ("%s%d+%dG" % [hm_t_s, hcost, h_gcost]) if h_gcost > 0 else ("%s%d" % [hm_t_s, hcost])
			var sb_full: String = ("%s +1 (%s)" % [I18n.t("star_break"), h_cost_str] if use_h else "%s +1 (%dG)" % [I18n.t("star_break"), scost]) + (" +%d" % dps_delta if dps_delta > 0 else "")
			var sb_dps_sfx: String = (" +%d" % dps_delta) if (dps_delta > 0 and not (compact_insp and b_steps >= 2)) else ""
			var sb_txt: String = ("%s +1 (%s)" % [sb_lbl_head, h_cost_str] if use_h else "%s +1 (%dG)" % [sb_lbl_head, scost]) + sb_dps_sfx
			var sb_btn: Button = _make_btn(sb_txt, Vector2(116.0 if compact_insp else 128.0, 50.0), Color(0.22, 0.56, 0.30) if use_h else Color(0.62, 0.42, 0.12), UITheme.FS_MIN)
			sb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sb_btn.clip_text = true
			sb_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var need_gold_sb: int = h_gcost if use_h else scost
			sb_btn.disabled = arena.gold < need_gold_sb
			sb_btn.tooltip_text = I18n.tf("shortfall_gold_fmt", [need_gold_sb - arena.gold]) if sb_btn.disabled else sb_full
			sb_btn.pressed.connect(func () -> void:
				if arena.star_break_tower(pad_idx, use_h):
					_open_pad_dialog(pad_idx, false)
			)
			sb_row.add_child(sb_btn)

			if b_steps >= 2:
				var b_hcost: int = int(batch_plan.get("hammer_cost", 0))
				var b_gcost: int = int(batch_plan.get("gold_cost", 0))
				var b_txt: String = ""
				if use_h:
					if b_gcost > 0:
						b_txt = I18n.tf("star_batch_hammer_gold_fmt", [b_steps, b_hcost, b_gcost])
					else:
						b_txt = I18n.tf("star_batch_hammer_fmt", [b_steps, b_hcost])
				else:
					b_txt = I18n.tf("star_batch_gold_fmt", [b_steps, b_gcost])
				var sb_batch: Button = _make_btn(b_txt, Vector2(96.0 if compact_insp else 110.0, 50.0), Color(0.16, 0.46, 0.24) if use_h else Color(0.52, 0.32, 0.08), UITheme.FS_MIN)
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
			_style_outlined_label(sm_lbl, UITheme.FS_MIN, Color(0.66, 1.0, 0.72), 2)
			rvb.add_child(sm_lbl)
		elif is_mythic and not arena.endless_mode:
			var me_lbl: Label = Label.new()
			me_lbl.text = I18n.t("mythic_endless_star_hint")
			me_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			me_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_style_outlined_label(me_lbl, UITheme.FS_MIN, CREAM_TEXT, 2)
			rvb.add_child(me_lbl)

		# In-Battle Soul Hammer Forging (only exposed for Lv.3+ / Mythic / Star-Break to prevent rookie trap; 2-step confirm)
		var show_soul_hammer: bool = is_mythic or lv >= 3 or arena.can_star_break(pad_idx)
		if show_soul_hammer and not arena.vault_mode:
			var sh_max: int = arena.get_soul_hammer_max()
			var sh_bought: int = arena.get_soul_hammers_bought()
			var sh_left: int = maxi(0, sh_max - sh_bought)
			if sh_left > 0:
				var sh_cost: int = arena.get_soul_hammer_cost()
				var sh_can: bool = arena.can_buy_hammer_with_souls()
				var sh_armed: bool = _is_confirm_armed("soul_hammer")
				var sh_txt: String = ""
				if sh_armed:
					sh_txt = I18n.tf("confirm_spend_fmt", ["%d◈" % sh_cost])
				elif compact_insp:
					sh_txt = I18n.tf("soul_hammer_btn_compact_fmt", [sh_cost, sh_left])
				else:
					sh_txt = _clean_glyphs(I18n.tf("soul_hammer_btn_fmt", [sh_cost, sh_left]))
				var sh_btn: Button = _make_btn(sh_txt, Vector2(0.0 if compact_insp else 220.0, 48.0), Color(0.74, 0.18, 0.18) if sh_armed else (Color(0.46, 0.22, 0.68) if sh_can else Color(0.18, 0.20, 0.26)), UITheme.FS_MIN, _get_tex("res://assets/sprites/loot/loot_hammer.png"))
				sh_btn.clip_text = true
				sh_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				sh_btn.disabled = not sh_can
				sh_btn.tooltip_text = sh_txt if sh_can else ("%s (%d/%d)" % [I18n.t("not_enough_souls_toast"), arena.run_souls, sh_cost])
				sh_btn.pressed.connect(func () -> void:
					if not _is_confirm_armed("soul_hammer"):
						_arm_confirm("soul_hammer", "%d◈" % sh_cost)
						_open_pad_dialog(pad_idx, false)
						return
					_clear_pending_confirm()
					if arena.buy_hammer_with_souls():
						AudioManager.play_sfx("upgrade")
						_open_pad_dialog(pad_idx, false)
						_refresh_live_counters()
				)
				rvb.add_child(sh_btn)

		var spacer_r: Control = Control.new()
		spacer_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(spacer_r)

	_pad_focus_lbl = Label.new()
	_style_outlined_label(_pad_focus_lbl, UITheme.FS_MIN, GOLD_TEXT, 3)
	_pad_focus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pad_focus_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pad_focus_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rvb.add_child(_pad_focus_lbl)
	_refresh_pad_focus()

	# All orders are visible at once. Show the selected order with both a
	# check and a contrasting wax colour; don't hide air priority in a cycle.
	var bot_wrap: VBoxContainer = VBoxContainer.new()
	bot_wrap.add_theme_constant_override("separation", 4)
	vb.add_child(bot_wrap)
	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 4 if narrow_insp else 6)
	bot_wrap.add_child(bot_row)
	for mode in Arena.PRIO_ORDER:
		if mode == "air" and not arena.can_target_air(p):
			continue
		var selected: bool = p.prio == mode
		var title := ("✓ " if selected else "") + I18n.t("prio_" + mode)
		var accent := Color(0.20, 0.56, 0.28) if selected else Color(0.18, 0.20, 0.24)
		var prio_b := _make_btn(title, Vector2(0.0 if compact_insp else 72.0, 36.0 if narrow_insp else (44.0 if compact_insp else 46.0)), accent, 10 if narrow_insp else (12 if compact_insp else 13))
		prio_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prio_b.clip_text = true
		prio_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		prio_b.tooltip_text = title
		prio_b.pressed.connect(func () -> void:
			arena.set_tower_prio(pad_idx, mode)
			_open_pad_dialog(pad_idx, false)
		)
		bot_row.add_child(prio_b)

	var sell_ratio: float = arena.get_sell_refund_ratio(pad_idx)
	var is_full_refund: bool = sell_ratio >= 0.99
	var refund: int = int(round(float(p["spent"]) * sell_ratio))
	var is_confirm: bool = (arena.pending_sell_pad == pad_idx)
	var sell_txt: String = ""
	if is_confirm:
		sell_txt = "%s (+%dG)" % [I18n.t("confirm_sell"), refund]
	elif is_full_refund:
		sell_txt = I18n.tf("sell_refund_full_btn_fmt", [refund])
	else:
		sell_txt = "%s (+%dG)" % [I18n.t("sell"), refund]
	var sell_col: Color = Color(0.74, 0.16, 0.16) if is_confirm else (Color(0.14, 0.50, 0.48) if is_full_refund else Color(0.52, 0.36, 0.12))
	var sell_b: Button = _make_btn(sell_txt, Vector2(0.0 if compact_insp else 132.0, 38.0 if narrow_insp else (44.0 if compact_insp else 46.0)), sell_col, 11 if narrow_insp else (12 if compact_insp else 13))
	sell_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_b.size_flags_stretch_ratio = 1.55
	sell_b.clip_text = true
	sell_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sell_b.tooltip_text = sell_txt + "\n" + I18n.tf("sell_refund_tip_fmt", [int(round(sell_ratio * 100.0)), int(p.get("spent", 0))])
	sell_b.pressed.connect(func () -> void:
		if arena.sell_tower(pad_idx):
			_close_pad_dialog()
		else:
			_open_pad_dialog(pad_idx, false)
	)
	if narrow_insp:
		bot_wrap.add_child(sell_b)
	else:
		bot_row.add_child(sell_b)

func _clear_modals() -> void:
	_hide_info_popover()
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
	var target_dim_a: float = 0.38 if (_active_pad_dialog_idx >= 0) else 0.62
	dim.color = Color(0.02, 0.03, 0.06, target_dim_a)
	if dismiss_on_outside:
		dim.gui_input.connect(func (ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
					AudioManager.play_sfx("click", -6.0)
					if _active_pad_dialog_idx >= 0:
						_close_pad_dialog()
					else:
						_close_modal_and_resume()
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

	var compact_card: bool = _LayoutConstants.is_compact_h(vp_sz)
	# Dark Arcane Gilded Obsidian Modal Frame
	var card: PanelContainer = PanelContainer.new()
	var fin_sz: Vector2 = Vector2(minf(card_sz.x, max_w), minf(card_sz.y, max_h))
	card.custom_minimum_size = fin_sz
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _make_wood_panel_style(12 if compact_card else 18, 10 if compact_card else 14))
	center.add_child(card)
	if animate:
		dim.color.a = 0.0
		var dim_tw: Tween = dim.create_tween()
		dim_tw.tween_property(dim, "color:a", target_dim_a, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		card.pivot_offset = fin_sz * 0.5
		card.scale = Vector2(0.95, 0.95)
		var card_tw: Tween = card.create_tween()
		card_tw.tween_property(card, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6 if compact_card else 10)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8 if compact_card else 10)
	vb.add_child(hdr)

	var rib: PanelContainer = PanelContainer.new()
	rib.custom_minimum_size = Vector2(0.0, 42.0 if compact_card else 46.0)
	rib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rib.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_CARD, UITheme.GOLD_RIM, 10, 2, 16 if compact_card else 22, 5, 5))
	hdr.add_child(rib)

	var tl: Label = Label.new()
	tl.text = title_txt
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_outlined_label(tl, UITheme.FS_BODY if compact_card else UITheme.FS_SUBTITLE, UITheme.LOOT_TEXT, 2)
	rib.add_child(tl)

	return vb

func _add_close_header_btn(vb: VBoxContainer) -> void:
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	var cb: Button = _make_btn("✕ " + I18n.t("close"), Vector2(102.0, 48.0), Color(0.68, 0.22, 0.18), UITheme.FS_MIN)
	cb.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_close_modal_and_resume()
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
func _relic_category_theme(rid: String) -> Dictionary:
	match rid:
		"sharp_blades", "haste_drums":
			return {"key": "relic_cat_offense", "disc_bg": Color(0.30, 0.10, 0.08, 0.90), "rim": Color(0.95, 0.44, 0.26), "tint": Color(1.0, 0.82, 0.70), "text": Color(1.0, 0.76, 0.62)}
		"eagle_lens":
			return {"key": "relic_cat_crit", "disc_bg": Color(0.08, 0.24, 0.16, 0.90), "rim": Color(0.32, 0.86, 0.56), "tint": Color(0.76, 1.0, 0.86), "text": Color(0.66, 0.98, 0.78)}
		"giant_slayer":
			return {"key": "relic_cat_pierce", "disc_bg": Color(0.28, 0.16, 0.06, 0.90), "rim": Color(0.94, 0.64, 0.22), "tint": Color(1.0, 0.90, 0.66), "text": Color(1.0, 0.84, 0.54)}
		"goblin_ledger":
			return {"key": "relic_cat_economy", "disc_bg": Color(0.25, 0.19, 0.05, 0.90), "rim": Color(1.0, 0.84, 0.26), "tint": Color(1.0, 0.96, 0.70), "text": Color(1.0, 0.90, 0.50)}
		"frost_heart":
			return {"key": "relic_cat_control", "disc_bg": Color(0.07, 0.18, 0.28, 0.90), "rim": Color(0.36, 0.82, 1.0), "tint": Color(0.74, 0.94, 1.0), "text": Color(0.68, 0.90, 1.0)}
		"arcane_tome":
			return {"key": "relic_cat_arcane", "disc_bg": Color(0.18, 0.09, 0.28, 0.90), "rim": Color(0.74, 0.46, 1.0), "tint": Color(0.90, 0.78, 1.0), "text": Color(0.86, 0.72, 1.0)}
		"mythic_crown":
			return {"key": "relic_cat_mythic", "disc_bg": Color(0.26, 0.10, 0.18, 0.90), "rim": Color(1.0, 0.72, 0.36), "tint": Color(1.0, 0.88, 0.74), "text": Color(1.0, 0.80, 0.56)}
		_:
			return {"key": "relic_blessing_sub", "disc_bg": Color(0.18, 0.14, 0.06, 0.86), "rim": UITheme.GOLD_BRIGHT, "tint": Color.WHITE, "text": INK_PURPLE}

func _open_relic_modal(options: Array) -> void:
	_active_pad_dialog_idx = -1
	var vb: VBoxContainer = _create_modal_card(I18n.t("relic_pick_title"), Vector2(1020.0, 496.0), false)
	_relic_modal_ids.clear()
	var compact_rel: bool = _LayoutConstants.is_compact_h(get_viewport().get_visible_rect().size)
	var has_normal_opt: bool = false
	for opt_chk in options:
		if not bool((opt_chk as Dictionary).get("abyss", false)):
			has_normal_opt = true
			break
	if has_normal_opt:
		var rule_pill: PanelContainer = PanelContainer.new()
		rule_pill.add_theme_stylebox_override("panel", UITheme.make_well(10, 3 if compact_rel else 4, UITheme.GOLD_MUTED, 8))
		vb.add_child(rule_pill)
		var rule_l: Label = Label.new()
		rule_l.text = I18n.t("relic_rule_banner")
		rule_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rule_l.clip_text = true
		rule_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rule_l.mouse_filter = Control.MOUSE_FILTER_PASS
		rule_l.tooltip_text = rule_l.text
		_style_outlined_label(rule_l, UITheme.FS_MIN, Color(0.95, 0.88, 0.68), 2)
		rule_pill.add_child(rule_l)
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

		var rid_cat_id: String = str(rd.get("id", ""))
		var cat_theme: Dictionary = _relic_category_theme(rid_cat_id)
		var sub_pill: PanelContainer = PanelContainer.new()
		var sub_py: int = 2 if compact_rel else 4
		if is_ab:
			sub_pill.add_theme_stylebox_override("panel", _make_style(Color(0.28, 0.07, 0.14, 0.88), UITheme.CRIMSON_RIM, 8, 1, 10, sub_py))
		else:
			sub_pill.add_theme_stylebox_override("panel", _make_style(cat_theme["disc_bg"], cat_theme["rim"], 8, 1, 10, sub_py))
		cvb.add_child(sub_pill)

		var sub_l: Label = Label.new()
		sub_l.text = I18n.t("relic_abyss_sub" if is_ab else str(cat_theme["key"]))
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_l.clip_text = true
		sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_l.mouse_filter = Control.MOUSE_FILTER_PASS
		sub_l.tooltip_text = sub_l.text
		var sub_fs: int = UITheme.FS_MIN
		if is_ab:
			_style_outlined_label(sub_l, sub_fs, Color(1.0, 0.66, 0.56), 3)
		else:
			_style_outlined_label(sub_l, sub_fs, cat_theme["text"], 2)
		sub_pill.add_child(sub_l)

		var med_center: CenterContainer = CenterContainer.new()
		cvb.add_child(med_center)

		var disc_sz: float = 42.0 if compact_rel else 92.0
		var disc_rad: int = 21 if compact_rel else 46
		var aura_disc: PanelContainer = PanelContainer.new()
		aura_disc.custom_minimum_size = Vector2(disc_sz, disc_sz)
		if is_ab:
			aura_disc.add_theme_stylebox_override("panel", _make_style(Color(0.28, 0.06, 0.14, 0.86), UITheme.CRIMSON_RIM, disc_rad, 2, 4, 4))
		else:
			aura_disc.add_theme_stylebox_override("panel", _make_style(cat_theme["disc_bg"], cat_theme["rim"], disc_rad, 2, 4, 4))
		med_center.add_child(aura_disc)

		var r_tex_path: String = "res://assets/ui/kr2_relic_abyss.png" if is_ab else "res://assets/ui/kr2_relic_blessing.png"
		var r_tex: Texture2D = _get_tex(r_tex_path)
		if r_tex == null:
			r_tex = _get_tex("res://assets/ui/crest_gold.png")
		if r_tex != null:
			var ic_wrap: CenterContainer = CenterContainer.new()
			var ic_sz: float = 34.0 if compact_rel else 80.0
			var ic_rect: TextureRect = _make_icon_rect(r_tex, Vector2(ic_sz, ic_sz))
			if not is_ab:
				ic_rect.modulate = cat_theme["tint"]
			ic_wrap.add_child(ic_rect)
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
			var gl_cur_lv: int = int(arena.relics_owned.get("goblin_ledger", 0))
			var gl_add: int = (12 if gl_cur_lv <= 0 else 6) + (maxi(0, arena.wave - _campaign_waves()) * 2 if arena.endless_mode else 0)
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
			syn_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			syn_l.add_theme_color_override("font_color", UITheme.TEXT_WARM_AMBER if syn_warn else (UITheme.LOOT_TEXT if is_ab else UITheme.EMERALD_TEXT))
			cvb.add_child(syn_l)

		var eff_box: PanelContainer = PanelContainer.new()
		eff_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var eff_py: int = 4 if compact_rel else 8
		if is_ab:
			eff_box.add_theme_stylebox_override("panel", _make_style(UITheme.ABYSS_WELL, UITheme.CRIMSON_RIM, 8, 1, 10 if compact_rel else 12, eff_py))
		else:
			eff_box.add_theme_stylebox_override("panel", UITheme.make_well(10 if compact_rel else 12, eff_py, UITheme.GOLD_MUTED, 8))
		cvb.add_child(eff_box)

		var dl: Label = Label.new()
		dl.text = I18n.pick(rd, "desc")
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var dl_fs: int = UITheme.FS_MIN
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
		var rb: Button = _make_btn(btn_txt, Vector2(0.0 if compact_rel else 160.0, 48.0 if compact_rel else 50.0), btn_col, UITheme.FS_MIN if compact_rel else UITheme.FS_SMALL)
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
	if arena != null:
		arena.set_biome_quality(_field_quality)

func _cycle_field_quality() -> void:
	_field_quality = (_field_quality + 1) % 3
	_apply_field_quality()
	_SettingsStore.set_biome_quality(_field_quality, true, true)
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
		arena.set_modal_pause(true)
	var vb: VBoxContainer = _create_modal_card(I18n.t("pause_btn"), Vector2(640.0, 520.0), true, animate)
	_add_close_header_btn(vb)

	var vp_p: Vector2 = get_viewport().get_visible_rect().size
	var compact_p: bool = _LayoutConstants.is_compact_h(vp_p)
	var p_sc: ScrollContainer = ScrollContainer.new()
	p_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(p_sc)
	if not animate and _pause_scroll_y > 0:
		p_sc.call_deferred("set_v_scroll", _pause_scroll_y)
	var p_body: VBoxContainer = VBoxContainer.new()
	p_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_body.add_theme_constant_override("separation", 6 if compact_p else 8)
	p_sc.add_child(p_body)

	# 2-Column Core Settings Switch Grid (placed near top so BiomeQuality stays 100% visible even at 640x360!)
	var sw_grid: GridContainer = GridContainer.new()
	sw_grid.columns = 2
	sw_grid.add_theme_constant_override("h_separation", 8 if compact_p else 10)
	sw_grid.add_theme_constant_override("v_separation", 6 if compact_p else 8)
	p_body.add_child(sw_grid)

	var bgm_on: bool = AudioManager.bgm_enabled
	var bgm_b: Button = _make_btn("%s: %s" % [I18n.t("bgm_toggle"), I18n.t("state_on" if bgm_on else "state_off")], Vector2(220.0, 48.0), Color(0.22, 0.56, 0.28) if bgm_on else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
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
	var sfx_b: Button = _make_btn("%s: %s" % [I18n.t("sfx_toggle"), I18n.t("state_on" if sfx_on else "state_off")], Vector2(220.0, 48.0), Color(0.22, 0.56, 0.28) if sfx_on else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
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

	var vib_on: bool = AudioManager.vibration_enabled
	var vib_b: Button = _make_btn(I18n.t("vibration_on" if vib_on else "vibration_off"), Vector2(220.0, 48.0), Color(0.22, 0.56, 0.28) if vib_on else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
	vib_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vib_b.clip_text = true
	vib_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vib_b.tooltip_text = I18n.t("pause_vibration_tip")
	vib_b.pressed.connect(func () -> void:
		_pause_scroll_y = p_sc.scroll_vertical
		var next_v: bool = not AudioManager.vibration_enabled
		AudioManager.set_vibration_enabled(next_v, true)
		if next_v:
			AudioManager.vibrate(25)
		AudioManager.play_sfx("click", -4.0)
		_open_pause_modal(false)
	)
	sw_grid.add_child(vib_b)

	var cur_q: int = clampi(arena.biome_quality if arena != null else _field_quality, 0, 2)
	_field_quality = cur_q
	var quality_key: String = ["field_fx_off", "field_fx_light", "field_fx_high"][_field_quality]
	var quality_b: Button = _make_btn(I18n.tf("field_fx_level", [I18n.t(quality_key)]), Vector2(220.0, 48.0), Color(0.25, 0.42, 0.63), UITheme.FS_MIN)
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
	sw_grid.add_child(quality_b)

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(220.0, 48.0), Color(0.62, 0.42, 0.12), UITheme.FS_MIN)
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
	var ac_b: Button = _make_btn("%s: %s" % [I18n.t("auto_combat_toggle"), I18n.t("state_on" if ac_on else "state_off")], Vector2(220.0, 48.0), Color(0.22, 0.56, 0.28) if ac_on else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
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

	# BGM & SFX Volume Sliders Panel
	var vol_card: PanelContainer = PanelContainer.new()
	vol_card.add_theme_stylebox_override("panel", _make_parchment_style(false, 14, 8))
	p_body.add_child(vol_card)

	var vol_vb: VBoxContainer = VBoxContainer.new()
	vol_vb.add_theme_constant_override("separation", 6)
	vol_card.add_child(vol_vb)

	var bgm_row: HBoxContainer = HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 10)
	vol_vb.add_child(bgm_row)
	var bgm_vol_lbl: Label = Label.new()
	bgm_vol_lbl.custom_minimum_size = Vector2(148.0, 0.0)
	bgm_vol_lbl.text = I18n.tf("bgm_volume_fmt", [int(round(AudioManager.bgm_volume * 100.0))])
	bgm_vol_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	bgm_vol_lbl.add_theme_color_override("font_color", INK_DARK)
	bgm_row.add_child(bgm_vol_lbl)
	var bgm_slider: HSlider = HSlider.new()
	bgm_slider.name = "BgmVolumeSlider"
	bgm_slider.min_value = 0.0
	bgm_slider.max_value = 100.0
	bgm_slider.step = 5.0
	bgm_slider.value = round(AudioManager.bgm_volume * 100.0)
	bgm_slider.custom_minimum_size = Vector2(0.0, UITheme.TOUCH_MIN)
	bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_slider.tooltip_text = I18n.t("pause_bgm_vol_tip")
	bgm_slider.value_changed.connect(func (val: float) -> void:
		bgm_vol_lbl.text = I18n.tf("bgm_volume_fmt", [int(round(val))])
		AudioManager.set_bgm_volume(val / 100.0, false)
	)
	bgm_slider.drag_ended.connect(func (_changed: bool) -> void:
		AudioManager.set_bgm_volume(bgm_slider.value / 100.0, true)
	)
	bgm_row.add_child(bgm_slider)

	var sfx_row: HBoxContainer = HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 10)
	vol_vb.add_child(sfx_row)
	var sfx_vol_lbl: Label = Label.new()
	sfx_vol_lbl.custom_minimum_size = Vector2(148.0, 0.0)
	sfx_vol_lbl.text = I18n.tf("sfx_volume_fmt", [int(round(AudioManager.sfx_volume * 100.0))])
	sfx_vol_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	sfx_vol_lbl.add_theme_color_override("font_color", INK_DARK)
	sfx_row.add_child(sfx_vol_lbl)
	var sfx_slider: HSlider = HSlider.new()
	sfx_slider.name = "SfxVolumeSlider"
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 100.0
	sfx_slider.step = 5.0
	sfx_slider.value = round(AudioManager.sfx_volume * 100.0)
	sfx_slider.custom_minimum_size = Vector2(0.0, UITheme.TOUCH_MIN)
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_slider.tooltip_text = I18n.t("pause_sfx_vol_tip")
	sfx_slider.value_changed.connect(func (val: float) -> void:
		sfx_vol_lbl.text = I18n.tf("sfx_volume_fmt", [int(round(val))])
		AudioManager.set_sfx_volume(val / 100.0, false)
	)
	sfx_slider.drag_ended.connect(func (_changed: bool) -> void:
		AudioManager.set_sfx_volume(sfx_slider.value / 100.0, true)
		AudioManager.play_sfx("click", -4.0)
	)
	sfx_row.add_child(sfx_slider)

	# 3-Button Tactical Camera Zoom Bar
	var zoom_pct: int = int(round((arena.cam_zoom if arena != null else 1.15) * 100.0))
	var z_row: HBoxContainer = HBoxContainer.new()
	z_row.add_theme_constant_override("separation", 10)
	p_body.add_child(z_row)

	var z_out: Button = _make_btn("⊕ －", Vector2(140.0, 48.0), Color(0.20, 0.22, 0.28), UITheme.FS_SMALL)
	z_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_out.tooltip_text = I18n.t("pause_zoom_out_tip")
	z_out.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_pause_scroll_y = p_sc.scroll_vertical
		arena.step_zoom(-0.18)
		_open_pause_modal(false)
	)
	z_row.add_child(z_out)

	var z_cur: Button = _make_btn("⊕ %d%%" % zoom_pct, Vector2(160.0, 48.0), Color(0.22, 0.46, 0.72), UITheme.FS_SMALL)
	z_cur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_cur.tooltip_text = I18n.t("pause_zoom_cycle_tip")
	z_cur.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_pause_scroll_y = p_sc.scroll_vertical
		arena.cycle_zoom_preset()
		_open_pause_modal(false)
	)
	z_row.add_child(z_cur)

	var z_in: Button = _make_btn("⊕ ＋", Vector2(140.0, 48.0), Color(0.20, 0.22, 0.28), UITheme.FS_SMALL)
	z_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_in.tooltip_text = I18n.t("pause_zoom_in_tip")
	z_in.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		_pause_scroll_y = p_sc.scroll_vertical
		arena.step_zoom(0.18)
		_open_pause_modal(false)
	)
	z_row.add_child(z_in)

	# Battlefield Situation Parchment Box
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
	ch_lbl.add_theme_font_size_override("font_size", UITheme.FS_BODY)
	ch_lbl.add_theme_color_override("font_color", INK_DARK)
	sit_vb.add_child(ch_lbl)

	var wave_str: String = "W1"
	if arena != null:
		var cw_pause: int = _campaign_waves()
		if arena.vault_mode:
			wave_str = I18n.tf("vault_timer_fmt", [int(ceil(arena.vault_timer))])
		elif arena.endless_mode:
			wave_str = I18n.tf("wave_endless_fmt", [maxi(cw_pause, arena.wave)])
		else:
			wave_str = I18n.tf("wave_fmt", [arena.wave])
			if cw_pause != 30 and wave_str.contains("/ 30"):
				wave_str = wave_str.replace("/ 30", "/ %d" % cw_pause)

	var relic_cnt: int = _count_battle_relics()
	var mut_cnt: int = arena.run_mutators.size() if arena != null else GameData.active_mutators.size()

	var info_grid: GridContainer = GridContainer.new()
	info_grid.columns = 2
	info_grid.add_theme_constant_override("h_separation", 16)
	info_grid.add_theme_constant_override("v_separation", 6)
	sit_vb.add_child(info_grid)

	var sit_items: Array = [
		["✦ " + I18n.t("pause_wave_lbl"), wave_str, INK_RED],
		["⊕ " + I18n.t("pause_zoom_lbl"), "%d%%" % zoom_pct, INK_BLUE],
		["✦ " + I18n.t("pause_relics_lbl"), str(relic_cnt), INK_PURPLE],
		["▲ " + I18n.t("pause_mutators_lbl"), "%d / 3" % mut_cnt, INK_GREEN if mut_cnt == 0 else INK_RED]
	]
	for s_it in sit_items:
		var cell_p: PanelContainer = PanelContainer.new()
		cell_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell_p.add_theme_stylebox_override("panel", UITheme.make_well(10, 4, UITheme.GOLD_MUTED, 6))
		info_grid.add_child(cell_p)

		var chb: HBoxContainer = HBoxContainer.new()
		cell_p.add_child(chb)

		var kl: Label = Label.new()
		kl.text = str(s_it[0])
		kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		kl.add_theme_color_override("font_color", INK_MID)
		chb.add_child(kl)

		var vl: Label = Label.new()
		vl.text = str(s_it[1])
		vl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		vl.add_theme_color_override("font_color", s_it[2])
		chb.add_child(vl)

	var hk_strip: PanelContainer = PanelContainer.new()
	hk_strip.add_theme_stylebox_override("panel", UITheme.make_well(10, 5, UITheme.GOLD_MUTED, 6))
	p_body.add_child(hk_strip)
	var hk_lbl: Label = Label.new()
	hk_lbl.text = I18n.t("pause_hotkeys_hint")
	hk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hk_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	hk_lbl.add_theme_color_override("font_color", INK_DARK)
	hk_strip.add_child(hk_lbl)

	# Bottom Wide Action Row
	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 12)
	vb.add_child(bot_hb)

	var res_b: Button = _make_btn(I18n.t("resume_game"), Vector2(220.0, 52.0), Color(0.22, 0.58, 0.28), UITheme.FS_SMALL)
	res_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_b.clip_text = true
	res_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	res_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_close_modal_and_resume()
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
	var exit_b: Button = _make_btn(exit_label, Vector2(220.0, 52.0), Color(0.68, 0.22, 0.18), UITheme.FS_SMALL)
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
# Extracted Modal Delegates (scripts/ui/modal_*.gd)
# =============================================================================
func _open_settlement_modal(kind: String, summary: Dictionary) -> void:
	_ModalSettlement.open(self, kind, summary)

func _open_gem_workshop_modal(animate: bool = true) -> void:
	_ModalGemWorkshop.open(self, animate)

func _open_gacha_result_modal(items: Array[Dictionary], is_gold_pull: bool = true) -> void:
	_ModalGemWorkshop.open_gacha_result(self, items, is_gold_pull)

func _open_shrine_modal(animate: bool = true) -> void:
	_ModalShrine.open(self, animate)

func _open_patrol_modal() -> void:
	_ModalLobbyEvents.open_patrol(self)

func _open_carnival_modal(animate: bool = true) -> void:
	_ModalLobbyEvents.open_carnival(self, animate)

func _open_mutator_modal(animate: bool = true) -> void:
	_ModalLobbyEvents.open_mutator(self, animate)

func _open_tactical_status_modal() -> void:
	if arena == null:
		return
	var compact_ts: bool = _LayoutConstants.is_compact_h(get_viewport_rect().size)
	var vb: VBoxContainer = _create_modal_card(I18n.t("tactical_bonds_title"), Vector2(820.0, 500.0), true)
	_add_close_header_btn(vb)

	var anom_box: PanelContainer = null
	if arena.active_anomaly != "":
		var anom_col: Color = Color(0.14, 0.44, 0.72) if arena.active_anomaly == "rift" else (Color(0.52, 0.18, 0.68) if arena.active_anomaly == "soul" else Color(0.68, 0.22, 0.16))
		anom_box = PanelContainer.new()
		anom_box.add_theme_stylebox_override("panel", _make_style(UITheme.OBSIDIAN_WELL, anom_col, 10, 2, 12, 8))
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
			_style_outlined_label(anom_next_l, UITheme.FS_MIN, GOLD_TEXT, 2)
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
			rtl.add_theme_color_override("font_color", UITheme.LOOT_TEXT)
			rcvb.add_child(rtl)
			var rdl: Label = Label.new()
			rdl.text = I18n.pick(rmeta_ts, "desc")
			rdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rdl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			rdl.add_theme_color_override("font_color", CREAM_TEXT if is_ab_ts else INK_DARK)
			rcvb.add_child(rdl)

	var active_bond_n: int = 0
	for b_cnt in GameData.BONDS:
		if arena.active_bonds.has(str(b_cnt["id"])):
			active_bond_n += 1
	var b_hdr: Label = Label.new()
	b_hdr.text = "%s (%d/%d)" % [I18n.t("tactical_bonds_hdr"), active_bond_n, GameData.BONDS.size()]
	_style_outlined_label(b_hdr, UITheme.FS_MIN, GOLD_TEXT, 3)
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
		var b_str_ts: float = arena.get_bond_strength(bid) if is_on else 0.0
		var is_full_ts: bool = is_on and b_str_ts >= 0.99
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_parchment_style(is_on, 8 if compact_ts else 12, 6 if compact_ts else 8))
		if not is_on:
			card.modulate.a = 0.70
		b_grid.add_child(card)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2 if compact_ts else 3)
		card.add_child(cvb)

		var b_hdr_row: HBoxContainer = HBoxContainer.new()
		b_hdr_row.add_theme_constant_override("separation", 6)
		cvb.add_child(b_hdr_row)

		var title_l: Label = Label.new()
		title_l.text = ("✓ " if is_full_ts else ("◐ " if is_on else "○ ")) + I18n.pick(b, "name")
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.clip_text = true
		title_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title_l.mouse_filter = Control.MOUSE_FILTER_PASS
		title_l.tooltip_text = title_l.text
		title_l.add_theme_font_size_override("font_size", UITheme.FS_MIN if compact_ts else UITheme.FS_SMALL)
		title_l.add_theme_color_override("font_color", UITheme.EMERALD_TEXT if is_full_ts else (UITheme.LOOT_TEXT if is_on else UITheme.TEXT_SECONDARY))
		b_hdr_row.add_child(title_l)

		if is_on:
			var is_mid_ts: bool = (not is_full_ts) and b_str_ts >= 0.65
			var eff_ts_k: String = "bond_full_badge" if is_full_ts else ("bond_mid_badge" if is_mid_ts else "bond_half_badge")
			var eff_badge: PanelContainer = PanelContainer.new()
			if is_full_ts:
				eff_badge.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.36, 0.20), UITheme.EMERALD_RIM, 6, 1, 6, 1))
			elif is_mid_ts:
				eff_badge.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.30, 0.46), UITheme.ICE_RIM, 6, 1, 6, 1))
			else:
				eff_badge.add_theme_stylebox_override("panel", _make_style(Color(0.40, 0.26, 0.06), UITheme.LOOT_RIM, 6, 1, 6, 1))
			var eff_bl: Label = Label.new()
			eff_bl.text = I18n.t(eff_ts_k)
			_style_outlined_label(eff_bl, UITheme.FS_MIN, Color.WHITE if is_full_ts else (UITheme.ICE_TEXT if is_mid_ts else UITheme.LOOT_TEXT), 1)
			eff_badge.add_child(eff_bl)
			b_hdr_row.add_child(eff_badge)

		var desc_l: Label = Label.new()
		desc_l.text = I18n.pick(b, "desc")
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		desc_l.add_theme_color_override("font_color", INK_DARK if is_on else INK_MID)
		cvb.add_child(desc_l)

		var req_names: PackedStringArray = PackedStringArray()
		for r_tid in b["req"]:
			var has_r: bool = is_on or owned_tw.has(str(r_tid))
			req_names.append(("✓" if has_r else "○") + I18n.pick(GameData.TOWERS[str(r_tid)], "name"))
		var req_l: Label = Label.new()
		req_l.text = I18n.tf("bond_req_fmt", [req_names[0], req_names[1]]) if req_names.size() >= 2 else " + ".join(req_names)
		req_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		req_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		req_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		cvb.add_child(req_l)

