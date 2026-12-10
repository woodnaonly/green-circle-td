extends Control

class SpellOrbWidget extends Control:
	var orb_tex: Texture2D = null
	var cd_rem: float = 0.0
	var cd_max: float = 14.0
	var badge_txt: String = ""
	var dimmed: bool = false
	var pulse_ready: bool = true

	func _draw() -> void:
		var sz: Vector2 = size
		var center: Vector2 = sz * 0.5
		var rad: float = minf(sz.x, sz.y) * 0.45
		if pulse_ready and cd_rem <= 0.0 and not dimmed:
			draw_circle(center, rad + 3.0, Color(1.0, 0.9, 0.38, 0.24))
		if orb_tex != null:
			var mod: Color = Color(0.56, 0.54, 0.52, 0.94) if dimmed else Color.WHITE
			draw_texture_rect(orb_tex, Rect2(Vector2.ZERO, sz), false, mod)
		else:
			draw_circle(center, rad, Color(0.24, 0.52, 0.86))

		var font: Font = I18n.main_font if I18n.main_font != null else ThemeDB.fallback_font
		if cd_rem > 0.0 and cd_max > 0.0:
			var ratio: float = clampf(cd_rem / maxf(0.01, cd_max), 0.0, 1.0)
			var inner_r: float = minf(sz.x, sz.y) * 0.38
			var steps: int = maxi(6, int(ceil(ratio * 32.0)))
			var pts: PackedVector2Array = PackedVector2Array()
			pts.append(center)
			for i in range(steps + 1):
				var ang: float = -PI * 0.5 + (ratio * TAU) * (float(i) / float(steps))
				pts.append(center + Vector2(cos(ang), sin(ang)) * inner_r)
			if pts.size() >= 3:
				draw_colored_polygon(pts, Color(0.08, 0.05, 0.03, 0.72))
			if font != null:
				var stxt: String = "%ds" % maxi(1, int(ceil(cd_rem)))
				var ty: float = center.y + 6.0
				draw_string_outline(font, Vector2(0.0, ty), stxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 17, 4, Color(0.14, 0.07, 0.02, 0.98))
				draw_string(font, Vector2(0.0, ty), stxt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 17, Color(1.0, 0.95, 0.78))

		if badge_txt != "" and font != null:
			var pill_w: float = maxf(38.0, sz.x * 0.68)
			var pill_r: Rect2 = Rect2(center.x - pill_w * 0.5, sz.y - 18.0, pill_w, 17.0)
			draw_rect(pill_r, Color(0.24, 0.13, 0.06, 0.94))
			draw_rect(pill_r, Color(0.92, 0.72, 0.26, 0.92), false, 1.4)
			draw_string_outline(font, Vector2(pill_r.position.x + 2.0, pill_r.position.y + 13.0), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w - 4.0, 11, 3, Color(0.14, 0.07, 0.02, 0.98))
			draw_string(font, Vector2(pill_r.position.x + 2.0, pill_r.position.y + 13.0), badge_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w - 4.0, 11, Color(1.0, 0.92, 0.48))

var lobby_layer: Control
var battle_layer: Control
var modal_layer: Control
var toast_box: CenterContainer
var toast_label: Label
var arena: Arena

var selected_chapter: int = 0
var dps_panel_open: bool = false
var dps_panel: PanelContainer

var hud_wave_lbl: Label
var hud_cap_lbl: Label
var hud_cap_bar: ProgressBar
var hud_gold_lbl: Label
var hud_soul_lbl: Label
var hud_holy_lbl: Label
var hud_anomaly_lbl: Label
var hud_combo_lbl: Label
var hud_status_pill: PanelContainer
var hud_boss_wrap: Control
var hud_boss_prog: ProgressBar
var hud_boss_btn: Button
var hud_bounty_btn: Button
var hud_next_wave_btn: Button
var hud_shield_lbl: Label
var hud_auto_btn: Button
var hud_auto_combat_btn: Button
var hud_speed_btn: Button
var hud_zoom_btn: Button
var hud_hero_btn: Button
var hud_hero_lv_lbl: Label
var hud_hero_ult_fill: ColorRect
var hud_hero_cd_lbl: Label
var hud_blizzard_orb: SpellOrbWidget
var hud_thunder_orb: SpellOrbWidget
var hud_overdrive_orb: SpellOrbWidget
var hud_aim_banner: Label

var _dragging_skill: String = ""
var _skill_press_pos: Vector2 = Vector2.ZERO
var _gem_filter_tower: String = "all"
var _selected_gem_uid: int = 0
var _shrine_tab: int = 0
var _active_pad_dialog_idx: int = -1
var _pad_dialog_gold_lbl: Label = null
var _tex_cache: Dictionary = {}

const INK_DARK: Color = Color(0.22, 0.12, 0.05)
const INK_MID: Color = Color(0.38, 0.23, 0.11)
const INK_GREEN: Color = Color(0.11, 0.44, 0.16)
const INK_RED: Color = Color(0.68, 0.15, 0.12)
const INK_BLUE: Color = Color(0.12, 0.34, 0.56)
const INK_PURPLE: Color = Color(0.42, 0.16, 0.58)
const OUTLINE_DARK: Color = Color(0.16, 0.08, 0.03, 0.96)
const CREAM_TEXT: Color = Color(0.99, 0.95, 0.84)
const GOLD_TEXT: Color = Color(1.0, 0.88, 0.38)

func _ready() -> void:
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	I18n.lang_changed.connect(_on_lang_changed)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_build_root_layers()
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

func _make_tex_style(tex_path: String, slice_px: int, pad_x: int, pad_y: int, mod: Color = Color.WHITE) -> StyleBox:
	var tex: Texture2D = _get_tex(tex_path)
	if tex == null:
		return _make_style(Color(0.38, 0.24, 0.12), Color(0.18, 0.09, 0.04), 12, 3, pad_x, pad_y)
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
	return _make_tex_style("res://assets/ui/kr_wood_panel.png", 44, pad_x, pad_y)

func _make_wood_dock_style(pad_x: int = 14, pad_y: int = 10) -> StyleBox:
	return _make_tex_style("res://assets/ui/kr_wood_dock.png", 34, pad_x, pad_y)

func _make_wood_plaque_style(pad_x: int = 12, pad_y: int = 4) -> StyleBox:
	return _make_tex_style("res://assets/ui/kr_wood_plaque.png", 12, pad_x, pad_y)

func _make_parchment_style(gold_trim: bool = false, pad_x: int = 14, pad_y: int = 10, mod: Color = Color.WHITE) -> StyleBox:
	var p: String = "res://assets/ui/kr_parchment_gold.png" if gold_trim else "res://assets/ui/kr_parchment_card.png"
	return _make_tex_style(p, 26, pad_x, pad_y, mod)

func _make_ribbon_style(pad_x: int = 28, pad_y: int = 8) -> StyleBox:
	var tex: Texture2D = _get_tex("res://assets/ui/kr_parchment_ribbon.png")
	if tex == null:
		return _make_parchment_style(true, pad_x, pad_y)
	var sbt: StyleBoxTexture = StyleBoxTexture.new()
	sbt.texture = tex
	sbt.texture_margin_left = 52
	sbt.texture_margin_right = 52
	sbt.texture_margin_top = 10
	sbt.texture_margin_bottom = 14
	sbt.content_margin_left = pad_x
	sbt.content_margin_right = pad_x
	sbt.content_margin_top = pad_y
	sbt.content_margin_bottom = pad_y + 3
	return sbt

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

func _make_btn(txt: String, min_sz: Vector2 = Vector2(116.0, 48.0), accent: Color = Color(0.2, 0.46, 0.26), font_sz: int = 15, icon_tex: Texture2D = null, square_wood: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(maxf(48.0, min_sz.x), maxf(48.0, min_sz.y))
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96))
	b.add_theme_color_override("font_pressed_color", Color(0.96, 0.9, 0.74))
	b.add_theme_color_override("font_disabled_color", Color(0.76, 0.72, 0.66))
	b.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	b.add_theme_constant_override("outline_size", 3)
	var tpath: String = "res://assets/ui/kr_btn_wood_sq.png" if square_wood else _pick_btn_tex_by_color(accent)
	var slc: int = 0 if square_wood else 24
	var px: int = 6 if square_wood else 12
	var py: int = 4 if square_wood else 7
	b.add_theme_stylebox_override("normal", _make_tex_style(tpath, slc, px, py, Color.WHITE))
	b.add_theme_stylebox_override("hover", _make_tex_style(tpath, slc, px, py, Color(1.08, 1.08, 1.04)))
	b.add_theme_stylebox_override("pressed", _make_tex_style(tpath, slc, px, py + 2, Color(0.88, 0.84, 0.78)))
	b.add_theme_stylebox_override("disabled", _make_tex_style("res://assets/ui/kr_btn_wood.png", 24, px, py, Color(0.68, 0.66, 0.64, 0.9)))
	if icon_tex != null:
		b.icon = icon_tex
		b.expand_icon = true
	return b

func _make_icon_rect(tex: Texture2D, sz: Vector2) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = tex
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
	arena.hud_dirty.connect(_refresh_battle_hud)
	battle_layer.add_child(arena)

	modal_layer = Control.new()
	modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(modal_layer)

	toast_box = CenterContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_box.offset_top = 18.0
	toast_box.offset_bottom = 72.0
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.visible = false
	add_child(toast_box)

	toast_label = Label.new()
	toast_label.custom_minimum_size = Vector2(440.0, 48.0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 16)
	toast_label.add_theme_color_override("font_color", INK_DARK)
	toast_label.add_theme_stylebox_override("normal", _make_ribbon_style(28, 8))
	toast_box.add_child(toast_label)

func _show_toast(msg: String, _col: Color = GOLD_TEXT) -> void:
	if msg == "":
		toast_box.visible = false
		return
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", INK_DARK)
	toast_box.visible = true
	var tw: Tween = create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(func () -> void:
		toast_box.visible = false
	)

func _show_lobby() -> void:
	if arena != null:
		arena.battle_paused_by_modal = false
	_clear_modals()
	battle_layer.visible = false
	lobby_layer.visible = true
	AudioManager.play_bgm("lobby")
	_rebuild_lobby_ui()

func _rebuild_lobby_ui() -> void:
	for c in lobby_layer.get_children():
		c.queue_free()

	var bg_tile: TextureRect = TextureRect.new()
	bg_tile.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tile.texture = _get_tex("res://assets/maps/tile_grass.png")
	bg_tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tile.stretch_mode = TextureRect.STRETCH_TILE
	lobby_layer.add_child(bg_tile)

	# Warm sunlit storybook meadow tint instead of cold dark blue
	var bg_dim: ColorRect = ColorRect.new()
	bg_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_dim.color = Color(0.14, 0.17, 0.08, 0.52)
	lobby_layer.add_child(bg_dim)

	var root_mc: MarginContainer = MarginContainer.new()
	root_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_safe_margin_container(root_mc)
	lobby_layer.add_child(root_mc)

	var main_vb: VBoxContainer = VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 10)
	root_mc.add_child(main_vb)

	# Top Riveted Oak Signboard Header
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.custom_minimum_size = Vector2(0.0, 68.0)
	top_bar.add_theme_stylebox_override("panel", _make_wood_dock_style(16, 8))
	main_vb.add_child(top_bar)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_hb)

	var crest_tex: Texture2D = _get_tex("res://assets/ui/crest_gold.png")
	if crest_tex != null:
		top_hb.add_child(_make_icon_rect(crest_tex, Vector2(42.0, 42.0)))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = I18n.t("game_title")
	_style_outlined_label(title_lbl, 22, GOLD_TEXT, 4)
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "%s  ·  %s" % [I18n.t("version_tag"), I18n.t(GameData.highest_endless_title)]
	_style_outlined_label(sub_lbl, 12, CREAM_TEXT, 2)
	title_vb.add_child(sub_lbl)

	top_hb.add_child(_make_res_chip("", "⚔", "%s %d" % [I18n.t("cp_label"), GameData.get_combat_power()], Color(0.62, 1.0, 0.64)))
	top_hb.add_child(_make_res_chip("res://assets/sprites/loot/loot_rune.png", "◈", str(GameData.souls), Color(0.86, 0.78, 1.0)))
	top_hb.add_child(_make_res_chip("", "★", str(GameData.stardust), GOLD_TEXT))
	top_hb.add_child(_make_res_chip("res://assets/ui/chest_silver.png", "🗝", str(GameData.silver_keys), Color(0.92, 0.95, 1.0)))
	top_hb.add_child(_make_res_chip("res://assets/ui/chest_gold.png", "★", str(GameData.gold_keys), Color(1.0, 0.84, 0.34)))

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(94.0, 48.0), Color(0.24, 0.44, 0.68), 14)
	lang_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		I18n.cycle_lang()
	)
	top_hb.add_child(lang_b)

	# 3 Hand-Aged Parchment Chapter Scrolls mounted on Oak Frames
	var cards_hb: HBoxContainer = HBoxContainer.new()
	cards_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_hb.add_theme_constant_override("separation", 14)
	main_vb.add_child(cards_hb)

	var biome_tiles: Array[String] = [
		"res://assets/maps/tile_grass.png",
		"res://assets/maps/tile_snow.png",
		"res://assets/maps/tile_lava.png"
	]
	var chapter_boss_icons: Array[String] = [
		"res://assets/sprites/enemies/infernal_walk.png",
		"res://assets/sprites/enemies/boss_frost_wyrm_walk.png",
		"res://assets/sprites/enemies/boss_lich_lord_walk.png"
	]

	for tier in range(3):
		var cmeta: Dictionary = GameData.CHAPTERS[tier]
		var unlocked: bool = GameData.is_chapter_unlocked(tier)
		var is_sel: bool = (selected_chapter == tier)

		var outer_wood: PanelContainer = PanelContainer.new()
		outer_wood.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		outer_wood.size_flags_vertical = Control.SIZE_EXPAND_FILL
		outer_wood.add_theme_stylebox_override("panel", _make_wood_panel_style(10, 10))
		cards_hb.add_child(outer_wood)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_parchment_style(is_sel, 14, 10))
		outer_wood.add_child(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 7)
		card.add_child(vb)

		var banner: PanelContainer = PanelContainer.new()
		banner.custom_minimum_size = Vector2(0.0, 128.0)
		banner.clip_contents = true
		banner.add_theme_stylebox_override("panel", _make_style(Color(0.2, 0.12, 0.06), Color(0.68, 0.46, 0.18), 12, 3, 0, 0))
		vb.add_child(banner)

		var b_layer: Control = Control.new()
		b_layer.custom_minimum_size = Vector2(0.0, 128.0)
		banner.add_child(b_layer)

		var b_tex: TextureRect = TextureRect.new()
		b_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_tex.texture = _get_tex(biome_tiles[tier])
		b_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_tex.stretch_mode = TextureRect.STRETCH_TILE
		b_layer.add_child(b_tex)

		var b_shade: ColorRect = ColorRect.new()
		b_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_shade.color = Color(0.11, 0.06, 0.02, 0.38)
		b_layer.add_child(b_shade)

		var b_hb: HBoxContainer = HBoxContainer.new()
		b_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_hb.offset_left = 14.0
		b_hb.offset_right = -14.0
		b_hb.add_theme_constant_override("separation", 10)
		b_layer.add_child(b_hb)

		var b_title_vb: VBoxContainer = VBoxContainer.new()
		b_title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		b_title_vb.add_theme_constant_override("separation", 6)
		b_hb.add_child(b_title_vb)

		var cname: Label = Label.new()
		cname.text = I18n.pick(cmeta, "name")
		_style_outlined_label(cname, 20, GOLD_TEXT if is_sel else CREAM_TEXT, 4)
		b_title_vb.add_child(cname)

		var ring_tags: Array[String] = [
			"⚔ 24 塔基  ·  ★ 4 黄金高台",
			"❄ 8字双环互通  ·  ❖ 解锁双宝石槽",
			"❂ 三环熔岩大回环  ·  ♛ 苦痛 1-10 阶"
		]
		var EN_RING_TAGS: Array[String] = [
			"⚔ 24 Pads  ·  ★ 4 VIP Highgrounds",
			"❄ Dual-Loop Path  ·  ❖ 2nd Gem Slot",
			"❂ Triple Lava Loop  ·  ♛ Torment 1-10"
		]
		var rtag_l: Label = Label.new()
		rtag_l.text = EN_RING_TAGS[tier] if I18n.lang == "en" else ring_tags[tier]
		_style_outlined_label(rtag_l, 13, Color(0.98, 0.92, 0.72), 3)
		b_title_vb.add_child(rtag_l)

		var boss_ico: Texture2D = _get_strip_icon(chapter_boss_icons[tier])
		if boss_ico != null:
			var b_center: CenterContainer = CenterContainer.new()
			b_center.add_child(_make_icon_rect(boss_ico, Vector2(82.0, 82.0)))
			b_hb.add_child(b_center)

		var cdesc: Label = Label.new()
		cdesc.text = I18n.pick(cmeta, "desc")
		cdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cdesc.add_theme_font_size_override("font_size", 14)
		cdesc.add_theme_color_override("font_color", INK_DARK)
		vb.add_child(cdesc)

		# Storybook Chapter Feature & Spoils Parchment Inset (eliminates empty beige void!)
		var lore_box: PanelContainer = PanelContainer.new()
		lore_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lore_box.add_theme_stylebox_override("panel", _make_style(Color(0.86, 0.77, 0.58, 0.52), Color(0.62, 0.43, 0.20, 0.72), 8, 1, 12, 8))
		vb.add_child(lore_box)

		var lore_vb: VBoxContainer = VBoxContainer.new()
		lore_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		lore_vb.add_theme_constant_override("separation", 5)
		lore_box.add_child(lore_vb)

		var boss_names_zh: Array[String] = ["♛ 守关首领: 炼狱炎魔 / 恐惧魔王", "♛ 守关首领: 冰霜骨龙 / 巫妖冰封", "♛ 守关首领: 巫妖之王 / 熔核领主"]
		var boss_names_en: Array[String] = ["♛ Bosses: Infernal & Dreadlord", "♛ Bosses: Frost Wyrm & Ice Seal", "♛ Bosses: Lich Lord & Magma Core"]
		var drop_zh: Array[String] = [
			"❖ 战利品: 精良/稀有宝石 · 银钥匙 · 灵魂水晶",
			"❖ 战利品: 史诗宝石图纸 · 金钥匙 · 星辉粉尘",
			"❖ 战利品: 传世神话宝石 · 苦痛徽章 · 双倍魂晶"
		]
		var drop_en: Array[String] = [
			"❖ Spoils: Fine/Rare Gems · Silver Keys · Souls",
			"❖ Spoils: Epic Gems · Gold Keys · Stardust",
			"❖ Spoils: Mythic Gems · Torment Crest · 2x Souls"
		]
		var lb1: Label = Label.new()
		lb1.text = boss_names_en[tier] if I18n.lang == "en" else boss_names_zh[tier]
		lb1.add_theme_font_size_override("font_size", 13)
		lb1.add_theme_color_override("font_color", INK_RED)
		lore_vb.add_child(lb1)

		var lb2: Label = Label.new()
		lb2.text = drop_en[tier] if I18n.lang == "en" else drop_zh[tier]
		lb2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb2.add_theme_font_size_override("font_size", 12)
		lb2.add_theme_color_override("font_color", INK_PURPLE)
		lore_vb.add_child(lb2)

		var stats_l: Label = Label.new()
		var bw: int = int(GameData.best_waves.get(tier, 0))
		stats_l.text = "%s: %d   ·   %s: W%d" % [I18n.t("rec_cp"), int(cmeta["rec_cp"]), I18n.t("best_wave"), bw]
		stats_l.add_theme_font_size_override("font_size", 14)
		stats_l.add_theme_color_override("font_color", INK_GREEN)
		vb.add_child(stats_l)

		var btn_row: HBoxContainer = HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 8)
		vb.add_child(btn_row)

		var sel_btn: Button = _make_btn(
			("✓ " if is_sel else "") + I18n.t("start_campaign"),
			Vector2(130.0, 48.0),
			Color(0.22, 0.56, 0.28) if unlocked else Color(0.2, 0.2, 0.2),
			14
		)
		sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_btn.disabled = not unlocked
		var t_capture: int = tier
		sel_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			selected_chapter = t_capture
			_enter_battle(t_capture, false, false)
		)
		btn_row.add_child(sel_btn)

		var cleared: bool = GameData.is_chapter_cleared(tier)
		var end_btn: Button = _make_btn(
			I18n.t("direct_endless") if cleared else I18n.t("direct_endless_locked"),
			Vector2(130.0, 48.0),
			Color(0.68, 0.22, 0.18) if cleared else Color(0.2, 0.2, 0.2),
			13
		)
		end_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_btn.disabled = not cleared
		end_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("horn")
			selected_chapter = t_capture
			_enter_battle(t_capture, true, false)
		)
		btn_row.add_child(end_btn)

	# Commander & Mode Wooden Signboard
	var mid_bar: PanelContainer = PanelContainer.new()
	mid_bar.custom_minimum_size = Vector2(0.0, 72.0)
	mid_bar.add_theme_stylebox_override("panel", _make_wood_dock_style(16, 8))
	main_vb.add_child(mid_bar)

	var mid_hb: HBoxContainer = HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 12)
	mid_bar.add_child(mid_hb)

	var hmeta: Dictionary = GameData.HEROES[GameData.selected_hero]
	var h_port: Texture2D = _get_tex(str(hmeta["portrait"]))
	if h_port != null:
		var h_frame: Control = Control.new()
		h_frame.custom_minimum_size = Vector2(58.0, 58.0)
		var h_bg: ColorRect = ColorRect.new()
		h_bg.position = Vector2(6.0, 6.0)
		h_bg.size = Vector2(46.0, 44.0)
		h_bg.color = Color(0.11, 0.07, 0.04, 0.96)
		h_frame.add_child(h_bg)
		var hp_ico: TextureRect = _make_icon_rect(h_port, Vector2(44.0, 42.0))
		hp_ico.position = Vector2(7.0, 7.0)
		h_frame.add_child(hp_ico)
		var hf_ico: TextureRect = _make_icon_rect(_get_tex("res://assets/ui/kr_hero_frame.png"), Vector2(58.0, 58.0))
		h_frame.add_child(hf_ico)
		mid_hb.add_child(h_frame)

	var h_stars: int = int(GameData.hero_stars.get(GameData.selected_hero, 1))
	var hero_info: Label = Label.new()
	hero_info.text = "%s  %s\n%s" % [
		I18n.pick(hmeta, "name"),
		"★".repeat(h_stars),
		I18n.pick(hmeta, "role")
	]
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hero_info, 15, CREAM_TEXT, 3)
	mid_hb.add_child(hero_info)

	if GameData.max_ascension_unlocked > 0:
		var asc_txt: String = I18n.t("asc_normal") if GameData.selected_ascension == 0 else I18n.tf("asc_tier_fmt", [GameData.selected_ascension, GameData.selected_ascension * 18])
		var asc_btn: Button = _make_btn("❂ " + asc_txt, Vector2(180.0, 50.0), Color(0.64, 0.22, 0.2))
		asc_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			GameData.selected_ascension = (GameData.selected_ascension + 1) % (GameData.max_ascension_unlocked + 1)
			GameData.save_data()
			_rebuild_lobby_ui()
		)
		mid_hb.add_child(asc_btn)

	var mut_btn: Button = _make_btn("%s (%d)" % [I18n.t("mutator_btn"), GameData.active_mutators.size()], Vector2(148.0, 50.0), Color(0.62, 0.24, 0.22))
	mut_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_mutator_modal()
	)
	mid_hb.add_child(mut_btn)

	var vault_btn: Button = _make_btn("%s (%d/2)" % [I18n.t("goblin_vault"), GameData.vault_tickets], Vector2(174.0, 50.0), Color(0.62, 0.42, 0.12), 15, _get_tex("res://assets/ui/kr_coin_pouch.png"))
	vault_btn.disabled = GameData.vault_tickets <= 0
	vault_btn.pressed.connect(func () -> void:
		if GameData.vault_tickets > 0:
			GameData.vault_tickets -= 1
			GameData.save_data()
			AudioManager.play_sfx("coin")
			_enter_battle(selected_chapter, false, true)
	)
	mid_hb.add_child(vault_btn)

	if GameData.has_battle_checkpoint():
		var res_btn: Button = _make_btn(I18n.t("resume_battle"), Vector2(156.0, 50.0), Color(0.2, 0.56, 0.28))
		res_btn.pressed.connect(func () -> void:
			var st: Dictionary = GameData.load_battle_checkpoint()
			if not st.is_empty():
				lobby_layer.visible = false
				battle_layer.visible = true
				_rebuild_battle_hud()
				arena.restore_battle(st)
				_refresh_battle_hud()
		)
		mid_hb.add_child(res_btn)

	# Bottom 4 Chunky Glossy 3D Storybook Buttons
	var nav_hb: HBoxContainer = HBoxContainer.new()
	nav_hb.custom_minimum_size = Vector2(0.0, 60.0)
	nav_hb.add_theme_constant_override("separation", 14)
	main_vb.add_child(nav_hb)

	var gem_b: Button = _make_btn(I18n.t("gem_workshop"), Vector2(176.0, 58.0), Color(0.2, 0.46, 0.74), 16, _get_tex("res://assets/ui/chest_gold.png"))
	gem_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gem_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_gem_workshop_modal()
	)
	nav_hb.add_child(gem_b)

	var shrine_b: Button = _make_btn(I18n.t("shrine_btn"), Vector2(176.0, 58.0), Color(0.62, 0.42, 0.12), 16, _get_tex("res://assets/ui/crest_gold.png"))
	shrine_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shrine_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_shrine_modal()
	)
	nav_hb.add_child(shrine_b)

	var patrol_b: Button = _make_btn(I18n.t("patrol_btn"), Vector2(176.0, 58.0), Color(0.22, 0.56, 0.3), 16, _get_tex("res://assets/sprites/loot/loot_rune.png"))
	patrol_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	patrol_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_patrol_modal()
	)
	nav_hb.add_child(patrol_b)

	var carn_b: Button = _make_btn(I18n.t("carnival_btn"), Vector2(176.0, 58.0), Color(0.68, 0.24, 0.18), 16, _get_tex("res://assets/ui/chest_open.png"))
	carn_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carn_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_carnival_modal()
	)
	nav_hb.add_child(carn_b)

func _enter_battle(tier: int, direct_endless: bool, is_vault: bool) -> void:
	_clear_modals()
	lobby_layer.visible = false
	battle_layer.visible = true
	_rebuild_battle_hud()
	arena.start_battle(tier, direct_endless, is_vault)
	_refresh_battle_hud()

func _rebuild_battle_hud() -> void:
	for c in battle_layer.get_children():
		if c != arena:
			c.queue_free()

	var sm: Dictionary = _get_safe_margins()
	var sl: int = int(sm["left"])
	var sr: int = int(sm["right"])
	var st_top: int = int(sm["top"])
	var sb_bot: int = int(sm["bottom"])

	# =========================================================================
	# 1. TOP-LEFT: Hanging Iron-Chained Oak & Curled Parchment Wave Signpost
	#    + Skull Overflow Red Gauge + Coin Pouch Plaque + Soul/Hammer Plaque
	# =========================================================================
	var tl_root: Control = Control.new()
	tl_root.position = Vector2(float(sl), 0.0)
	tl_root.size = Vector2(236.0, 210.0)
	tl_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(tl_root)

	var chain_tex: Texture2D = _get_tex("res://assets/ui/kr_chain.png")
	if chain_tex != null:
		for cx_off in [34.0, 178.0]:
			var ch_tr: TextureRect = _make_icon_rect(chain_tex, Vector2(14.0, float(st_top + 16)))
			ch_tr.position = Vector2(cx_off, 0.0)
			tl_root.add_child(ch_tr)

	var sign_vb: VBoxContainer = VBoxContainer.new()
	sign_vb.position = Vector2(0.0, float(st_top + 6))
	sign_vb.add_theme_constant_override("separation", 5)
	sign_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_root.add_child(sign_vb)

	# Riveted Oak Wave Board with Curled Parchment Ribbon
	var wave_board: PanelContainer = PanelContainer.new()
	wave_board.custom_minimum_size = Vector2(236.0, 62.0)
	wave_board.add_theme_stylebox_override("panel", _make_wood_dock_style(8, 6))
	wave_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_vb.add_child(wave_board)

	var wave_ribbon: PanelContainer = PanelContainer.new()
	wave_ribbon.custom_minimum_size = Vector2(0.0, 48.0)
	wave_ribbon.add_theme_stylebox_override("panel", _make_ribbon_style(16, 5))
	wave_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_board.add_child(wave_ribbon)

	hud_wave_lbl = Label.new()
	hud_wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_wave_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_wave_lbl.add_theme_font_size_override("font_size", 17)
	hud_wave_lbl.add_theme_color_override("font_color", INK_DARK)
	wave_ribbon.add_child(hud_wave_lbl)

	# Skull Monster-Cap Red Progress Plaque
	var cap_row: Control = Control.new()
	cap_row.custom_minimum_size = Vector2(212.0, 34.0)
	cap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_vb.add_child(cap_row)

	var cap_frame: PanelContainer = PanelContainer.new()
	cap_frame.position = Vector2(16.0, 2.0)
	cap_frame.size = Vector2(190.0, 30.0)
	cap_frame.add_theme_stylebox_override("panel", _make_wood_plaque_style(5, 4))
	cap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_row.add_child(cap_frame)

	hud_cap_bar = ProgressBar.new()
	hud_cap_bar.max_value = 100.0
	hud_cap_bar.value = 0.0
	hud_cap_bar.show_percentage = false
	hud_cap_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_cap_bar.add_theme_stylebox_override("background", _make_style(Color(0.16, 0.08, 0.05, 0.92), Color(0.28, 0.15, 0.08), 7, 1, 0, 0))
	hud_cap_bar.add_theme_stylebox_override("fill", _make_style(Color(0.84, 0.2, 0.16, 0.96), Color(1.0, 0.56, 0.42), 7, 1, 0, 0))
	cap_frame.add_child(hud_cap_bar)

	hud_cap_lbl = Label.new()
	hud_cap_lbl.position = Vector2(34.0, 2.0)
	hud_cap_lbl.size = Vector2(142.0, 30.0)
	hud_cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_cap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hud_cap_lbl, 14, Color.WHITE, 3)
	cap_row.add_child(hud_cap_lbl)

	hud_holy_lbl = Label.new()
	hud_holy_lbl.position = Vector2(180.0, 2.0)
	hud_holy_lbl.size = Vector2(28.0, 30.0)
	hud_holy_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_holy_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hud_holy_lbl, 14, Color(0.55, 0.98, 0.92), 3)
	cap_row.add_child(hud_holy_lbl)

	var skull_tex: Texture2D = _get_tex("res://assets/ui/kr_skull_badge.png")
	if skull_tex != null:
		var sk_ico: TextureRect = _make_icon_rect(skull_tex, Vector2(36.0, 36.0))
		sk_ico.position = Vector2(0.0, -1.0)
		cap_row.add_child(sk_ico)

	# Plump Coin Pouch Gold Plaque
	var gold_row: Control = Control.new()
	gold_row.custom_minimum_size = Vector2(196.0, 34.0)
	gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_vb.add_child(gold_row)

	var gold_plaque: PanelContainer = PanelContainer.new()
	gold_plaque.position = Vector2(16.0, 1.0)
	gold_plaque.size = Vector2(174.0, 32.0)
	gold_plaque.add_theme_stylebox_override("panel", _make_wood_plaque_style(24, 3))
	gold_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_row.add_child(gold_plaque)

	hud_gold_lbl = Label.new()
	hud_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hud_gold_lbl, 15, GOLD_TEXT, 3)
	gold_plaque.add_child(hud_gold_lbl)

	var pouch_tex: Texture2D = _get_tex("res://assets/ui/kr_coin_pouch.png")
	if pouch_tex != null:
		var pc_ico: TextureRect = _make_icon_rect(pouch_tex, Vector2(36.0, 36.0))
		pc_ico.position = Vector2(0.0, -2.0)
		gold_row.add_child(pc_ico)

	# Crystal Soul & Hammer Plaque
	var soul_row: Control = Control.new()
	soul_row.custom_minimum_size = Vector2(196.0, 32.0)
	soul_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_vb.add_child(soul_row)

	var soul_plaque: PanelContainer = PanelContainer.new()
	soul_plaque.position = Vector2(16.0, 1.0)
	soul_plaque.size = Vector2(174.0, 32.0)
	soul_plaque.add_theme_stylebox_override("panel", _make_wood_plaque_style(22, 3))
	soul_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soul_row.add_child(soul_plaque)

	hud_soul_lbl = Label.new()
	hud_soul_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_soul_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hud_soul_lbl, 14, Color(0.68, 0.94, 1.0), 3)
	soul_plaque.add_child(hud_soul_lbl)

	var rune_tex: Texture2D = _get_tex("res://assets/sprites/loot/loot_rune.png")
	if rune_tex != null:
		var rn_ico: TextureRect = _make_icon_rect(rune_tex, Vector2(30.0, 30.0))
		rn_ico.position = Vector2(3.0, 1.0)
		soul_row.add_child(rn_ico)

	# Dynamic Combo / Endless Anomaly Pill (visible only when active)
	hud_status_pill = PanelContainer.new()
	hud_status_pill.add_theme_stylebox_override("panel", _make_wood_plaque_style(10, 4))
	hud_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_status_pill.visible = false
	sign_vb.add_child(hud_status_pill)

	var st_vb: VBoxContainer = VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 2)
	st_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_status_pill.add_child(st_vb)

	hud_combo_lbl = Label.new()
	_style_outlined_label(hud_combo_lbl, 13, Color(1.0, 0.84, 0.3), 3)
	st_vb.add_child(hud_combo_lbl)

	hud_anomaly_lbl = Label.new()
	_style_outlined_label(hud_anomaly_lbl, 12, Color(1.0, 0.66, 0.52), 3)
	st_vb.add_child(hud_anomaly_lbl)

	# =========================================================================
	# 2. TOP-RIGHT: 4 Chunky Iron-Riveted Oak Square Tactical Buttons
	# =========================================================================
	var tr_hb: HBoxContainer = HBoxContainer.new()
	tr_hb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_hb.offset_left = -float(sr + 256)
	tr_hb.offset_right = -float(sr)
	tr_hb.offset_top = float(st_top + 4)
	tr_hb.offset_bottom = float(st_top + 62)
	tr_hb.alignment = BoxContainer.ALIGNMENT_END
	tr_hb.add_theme_constant_override("separation", 8)
	battle_layer.add_child(tr_hb)

	hud_zoom_btn = _make_btn("🔍\n88%", Vector2(58.0, 58.0), Color.WHITE, 12, null, true)
	hud_zoom_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		arena.cycle_zoom_preset()
		_refresh_live_counters()
	)
	tr_hb.add_child(hud_zoom_btn)

	var dps_b: Button = _make_btn("📊", Vector2(58.0, 58.0), Color.WHITE, 20, null, true)
	dps_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		dps_panel_open = not dps_panel_open
		dps_panel.visible = dps_panel_open
		_refresh_battle_hud()
	)
	tr_hb.add_child(dps_b)

	hud_speed_btn = _make_btn("⏩\n1.0x", Vector2(58.0, 58.0), Color.WHITE, 13, null, true)
	hud_speed_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		if arena.game_speed < 1.4:
			arena.game_speed = 1.5
		elif arena.game_speed < 1.9:
			arena.game_speed = 2.0
		else:
			arena.game_speed = 1.0
		_refresh_battle_hud()
	)
	tr_hb.add_child(hud_speed_btn)

	var menu_b: Button = _make_btn("⚙", Vector2(58.0, 58.0), Color.WHITE, 22, null, true)
	menu_b.pressed.connect(_open_pause_modal)
	tr_hb.add_child(menu_b)

	# Top-Center Boss HP Heraldic Crimson Bar (only visible when a Boss is active)
	hud_boss_wrap = PanelContainer.new()
	hud_boss_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_boss_wrap.offset_left = -210.0
	hud_boss_wrap.offset_right = 210.0
	hud_boss_wrap.offset_top = float(st_top + 6)
	hud_boss_wrap.offset_bottom = float(st_top + 52)
	hud_boss_wrap.add_theme_stylebox_override("panel", _make_wood_dock_style(8, 6))
	hud_boss_wrap.visible = false
	battle_layer.add_child(hud_boss_wrap)

	var boss_inner: Control = Control.new()
	hud_boss_wrap.add_child(boss_inner)

	hud_boss_prog = ProgressBar.new()
	hud_boss_prog.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_prog.max_value = 100.0
	hud_boss_prog.value = 100.0
	hud_boss_prog.show_percentage = false
	hud_boss_prog.add_theme_stylebox_override("background", _make_style(Color(0.16, 0.08, 0.05, 0.95), Color(0.42, 0.24, 0.1), 7, 1, 0, 0))
	hud_boss_prog.add_theme_stylebox_override("fill", _make_style(Color(0.84, 0.18, 0.16, 0.96), Color(1.0, 0.78, 0.32), 7, 1, 0, 0))
	boss_inner.add_child(hud_boss_prog)

	hud_boss_btn = Button.new()
	hud_boss_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_btn.flat = true
	hud_boss_btn.add_theme_font_size_override("font_size", 14)
	hud_boss_btn.add_theme_color_override("font_color", Color.WHITE)
	hud_boss_btn.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	hud_boss_btn.add_theme_constant_override("outline_size", 3)
	hud_boss_btn.pressed.connect(func () -> void:
		arena.focus_active_boss()
	)
	boss_inner.add_child(hud_boss_btn)

	# Aiming Parchment Banner
	hud_aim_banner = Label.new()
	hud_aim_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_aim_banner.offset_left = -220.0
	hud_aim_banner.offset_right = 220.0
	hud_aim_banner.offset_top = float(st_top + 58)
	hud_aim_banner.offset_bottom = float(st_top + 102)
	hud_aim_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_aim_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_aim_banner.text = I18n.t("bullet_time_tip")
	hud_aim_banner.add_theme_font_size_override("font_size", 16)
	hud_aim_banner.add_theme_color_override("font_color", INK_DARK)
	hud_aim_banner.add_theme_stylebox_override("normal", _make_ribbon_style(22, 6))
	hud_aim_banner.visible = false
	battle_layer.add_child(hud_aim_banner)

	# Top-Right Collapsible Wood & Parchment DPS Scroll
	dps_panel = PanelContainer.new()
	dps_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dps_panel.offset_left = -float(sr + 272)
	dps_panel.offset_right = -float(sr)
	dps_panel.offset_top = float(st_top + 68)
	dps_panel.offset_bottom = float(st_top + 298)
	dps_panel.visible = dps_panel_open
	dps_panel.add_theme_stylebox_override("panel", _make_wood_panel_style(14, 12))
	battle_layer.add_child(dps_panel)

	# =========================================================================
	# 3. BOTTOM-LEFT: Riveted Oak Hero Portrait + Glossy Spell Orbs + AUTO Gem
	# =========================================================================
	var bl_wrap: Control = Control.new()
	bl_wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_wrap.offset_left = float(sl)
	bl_wrap.offset_right = float(sl + 448)
	bl_wrap.offset_top = -float(sb_bot + 100)
	bl_wrap.offset_bottom = -float(sb_bot)
	bl_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(bl_wrap)

	# Oak Wood Plank Backing behind Hero & Spell Orbs (exact 方案二 bottom-left ledge!)
	var bl_plank: PanelContainer = PanelContainer.new()
	bl_plank.position = Vector2(0.0, 26.0)
	bl_plank.size = Vector2(436.0, 74.0)
	bl_plank.add_theme_stylebox_override("panel", _make_wood_dock_style(10, 6))
	bl_plank.mouse_filter = Control.MOUSE_FILTER_PASS
	bl_wrap.add_child(bl_plank)

	# Riveted Oak Hero Portrait Frame (projects slightly above plank!)
	var hero_box: Control = Control.new()
	hero_box.position = Vector2(8.0, 4.0)
	hero_box.size = Vector2(90.0, 90.0)
	bl_wrap.add_child(hero_box)

	var hp_well: ColorRect = ColorRect.new()
	hp_well.position = Vector2(10.0, 9.0)
	hp_well.size = Vector2(70.0, 66.0)
	hp_well.color = Color(0.11, 0.07, 0.04, 0.96)
	hp_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(hp_well)

	var h_port_tex: Texture2D = _get_tex(str(GameData.HEROES[GameData.selected_hero]["portrait"]))
	if h_port_tex != null:
		var hp_tr: TextureRect = _make_icon_rect(h_port_tex, Vector2(68.0, 64.0))
		hp_tr.position = Vector2(11.0, 10.0)
		hero_box.add_child(hp_tr)

	var hf_tex: Texture2D = _get_tex("res://assets/ui/kr_hero_frame.png")
	if hf_tex != null:
		var hf_tr: TextureRect = _make_icon_rect(hf_tex, Vector2(90.0, 90.0))
		hero_box.add_child(hf_tr)

	var ult_track: ColorRect = ColorRect.new()
	ult_track.position = Vector2(14.0, 75.0)
	ult_track.size = Vector2(62.0, 8.0)
	ult_track.color = Color(0.12, 0.07, 0.03, 0.96)
	ult_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(ult_track)

	hud_hero_ult_fill = ColorRect.new()
	hud_hero_ult_fill.position = Vector2(15.0, 76.0)
	hud_hero_ult_fill.size = Vector2(60.0, 6.0)
	hud_hero_ult_fill.color = Color(0.32, 0.90, 0.28, 0.98)
	hud_hero_ult_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(hud_hero_ult_fill)

	hud_hero_lv_lbl = Label.new()
	hud_hero_lv_lbl.position = Vector2(6.0, 4.0)
	hud_hero_lv_lbl.size = Vector2(54.0, 22.0)
	_style_outlined_label(hud_hero_lv_lbl, 13, GOLD_TEXT, 4)
	hero_box.add_child(hud_hero_lv_lbl)

	hud_hero_cd_lbl = Label.new()
	hud_hero_cd_lbl.position = Vector2(10.0, 30.0)
	hud_hero_cd_lbl.size = Vector2(70.0, 28.0)
	hud_hero_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_hero_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_outlined_label(hud_hero_cd_lbl, 16, Color(1.0, 0.95, 0.72), 4)
	hero_box.add_child(hud_hero_cd_lbl)

	hud_hero_btn = Button.new()
	hud_hero_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_hero_btn.flat = true
	hud_hero_btn.pressed.connect(func () -> void:
		arena.cast_hero_ultimate()
	)
	hero_box.add_child(hud_hero_btn)

	# Circular Sapphire Blizzard Spell Orb (drag-to-aim OR 1-tap smart cast)
	hud_blizzard_orb = SpellOrbWidget.new()
	hud_blizzard_orb.position = Vector2(108.0, 18.0)
	hud_blizzard_orb.size = Vector2(74.0, 74.0)
	hud_blizzard_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_blizzard.png")
	hud_blizzard_orb.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "blizzard")
	)
	bl_wrap.add_child(hud_blizzard_orb)

	# Circular Golden Thunder Spell Orb
	hud_thunder_orb = SpellOrbWidget.new()
	hud_thunder_orb.position = Vector2(188.0, 18.0)
	hud_thunder_orb.size = Vector2(74.0, 74.0)
	hud_thunder_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_thunder.png")
	hud_thunder_orb.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "thunder")
	)
	bl_wrap.add_child(hud_thunder_orb)

	# Circular Violet Soul Overdrive Orb (3◈)
	hud_overdrive_orb = SpellOrbWidget.new()
	hud_overdrive_orb.position = Vector2(268.0, 26.0)
	hud_overdrive_orb.size = Vector2(62.0, 62.0)
	hud_overdrive_orb.orb_tex = _get_tex("res://assets/ui/kr_orb_overdrive.png")
	hud_overdrive_orb.badge_txt = "3◈"
	hud_overdrive_orb.gui_input.connect(func (ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				arena.trigger_soul_overdrive()
	)
	bl_wrap.add_child(hud_overdrive_orb)

	# Glossy Emerald Gem AUTO Pill Toggle (exact 方案二 AUTO switch!)
	hud_auto_combat_btn = _make_btn("AUTO ●", Vector2(92.0, 48.0), Color(0.22, 0.62, 0.28), 13)
	hud_auto_combat_btn.position = Vector2(336.0, 39.0)
	hud_auto_combat_btn.size = Vector2(92.0, 48.0)
	hud_auto_combat_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.auto_combat = not arena.auto_combat
		_show_toast(I18n.t("auto_combat_toast_on" if arena.auto_combat else "auto_combat_toast_off"))
		_refresh_battle_hud()
	)
	bl_wrap.add_child(hud_auto_combat_btn)

	# =========================================================================
	# 4. BOTTOM-RIGHT: Bounty/Auto Badges + Crimson Crossed-Swords Wave Shield
	#    + Emerald Warhammer Quick-Upgrade Plaque (exact 方案二 cluster!)
	# =========================================================================
	var br_wrap: Control = Control.new()
	br_wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_wrap.offset_left = -float(sr + 366)
	br_wrap.offset_right = -float(sr)
	br_wrap.offset_top = -float(sb_bot + 114)
	br_wrap.offset_bottom = -float(sb_bot)
	br_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_layer.add_child(br_wrap)

	var br_plank: PanelContainer = PanelContainer.new()
	br_plank.position = Vector2(0.0, 40.0)
	br_plank.size = Vector2(366.0, 74.0)
	br_plank.add_theme_stylebox_override("panel", _make_wood_dock_style(10, 6))
	br_plank.mouse_filter = Control.MOUSE_FILTER_PASS
	br_wrap.add_child(br_plank)

	# Bounty Boss / Vault Early Settle Button
	hud_bounty_btn = _make_btn(I18n.t("bounty_short"), Vector2(70.0, 50.0), Color(0.62, 0.42, 0.12), 13)
	hud_bounty_btn.position = Vector2(10.0, 52.0)
	hud_bounty_btn.size = Vector2(72.0, 50.0)
	hud_bounty_btn.pressed.connect(func () -> void:
		if arena.vault_mode:
			arena.settle_vault_now()
		else:
			arena.summon_bounty_boss()
	)
	br_wrap.add_child(hud_bounty_btn)

	# Auto-Wave Toggle Button
	hud_auto_btn = _make_btn(I18n.t("auto_wave_short_off"), Vector2(68.0, 50.0), Color(0.32, 0.24, 0.16), 13)
	hud_auto_btn.position = Vector2(86.0, 52.0)
	hud_auto_btn.size = Vector2(68.0, 50.0)
	hud_auto_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.auto_wave = not arena.auto_wave
		_refresh_battle_hud()
	)
	br_wrap.add_child(hud_auto_btn)

	# Heroic Crimson & Gold Crossed-Swords Shield (NEXT WAVE)
	var shield_box: Control = Control.new()
	shield_box.position = Vector2(158.0, 4.0)
	shield_box.size = Vector2(108.0, 108.0)
	br_wrap.add_child(shield_box)

	var sh_tex: Texture2D = _get_tex("res://assets/ui/kr_shield_wave.png")
	var sh_tr: TextureRect = _make_icon_rect(sh_tex, Vector2(108.0, 108.0))
	shield_box.add_child(sh_tr)

	hud_shield_lbl = Label.new()
	hud_shield_lbl.position = Vector2(6.0, 62.0)
	hud_shield_lbl.size = Vector2(96.0, 34.0)
	hud_shield_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_shield_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_shield_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_outlined_label(hud_shield_lbl, 13, Color(1.0, 0.96, 0.82), 4)
	shield_box.add_child(hud_shield_lbl)

	hud_next_wave_btn = Button.new()
	hud_next_wave_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_next_wave_btn.flat = true
	hud_next_wave_btn.pressed.connect(func () -> void:
		arena.launch_next_wave()
	)
	shield_box.add_child(hud_next_wave_btn)

	# Gold-Framed Glossy Emerald Warhammer Plaque (QUICK UPGRADE)
	var upg_box: Control = Control.new()
	upg_box.position = Vector2(268.0, 14.0)
	upg_box.size = Vector2(92.0, 96.0)
	br_wrap.add_child(upg_box)

	var up_tex: Texture2D = _get_tex("res://assets/ui/kr_upgrade_plaque.png")
	var up_tr: TextureRect = _make_icon_rect(up_tex, Vector2(92.0, 96.0))
	upg_box.add_child(up_tr)

	var up_lbl: Label = Label.new()
	up_lbl.position = Vector2(6.0, 62.0)
	up_lbl.size = Vector2(80.0, 26.0)
	up_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	up_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	up_lbl.text = I18n.t("plaque_upgrade")
	_style_outlined_label(up_lbl, 13, Color(1.0, 0.98, 0.88), 4)
	upg_box.add_child(up_lbl)

	var q_up_btn: Button = Button.new()
	q_up_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	q_up_btn.flat = true
	q_up_btn.pressed.connect(func () -> void:
		arena.quick_upgrade_cheapest()
	)
	upg_box.add_child(q_up_btn)

func _on_skill_btn_input(ev: InputEvent, skill_id: String) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_skill_press_pos = get_global_mouse_position()
				var wpos: Vector2 = arena.screen_to_world(_skill_press_pos)
				if arena.begin_skill_aim(skill_id, wpos):
					_dragging_skill = skill_id
					hud_aim_banner.visible = true
			elif _dragging_skill == skill_id:
				_dragging_skill = ""
				hud_aim_banner.visible = false
				var drop_screen: Vector2 = get_global_mouse_position()
				var vp_h: float = get_viewport_rect().size.y
				var cast_wpos: Vector2 = arena.hero["pos"]
				if drop_screen.y <= vp_h - 104.0 and drop_screen.distance_to(_skill_press_pos) > 20.0:
					cast_wpos = arena.screen_to_world(drop_screen)
				else:
					var best_c: Dictionary = arena._find_best_cluster_pos(Vector2.ZERO, -1.0, 185.0 if skill_id == "blizzard" else 165.0, skill_id == "thunder")
					if bool(best_c["ok"]):
						cast_wpos = best_c["pos"]
				arena.cast_skill_at(skill_id, cast_wpos)
	elif ev is InputEventMouseMotion and _dragging_skill == skill_id:
		arena.update_skill_aim(arena.screen_to_world(get_global_mouse_position()))

func _process(_delta: float) -> void:
	if battle_layer.visible:
		_refresh_live_counters()

func _refresh_live_counters() -> void:
	if hud_wave_lbl == null:
		return
	if arena.vault_mode:
		hud_wave_lbl.text = I18n.tf("vault_timer_fmt", [int(ceil(arena.vault_timer))])
	elif arena.endless_mode:
		hud_wave_lbl.text = I18n.tf("wave_endless_fmt", [maxi(30, arena.wave)])
	else:
		hud_wave_lbl.text = I18n.tf("wave_fmt", [arena.wave])

	var alive: int = arena.enemies.size()
	var cap: int = maxi(1, arena.get_monster_cap())
	hud_cap_lbl.text = "%d / %d" % [alive, cap]
	if hud_cap_bar != null:
		hud_cap_bar.max_value = float(cap)
		hud_cap_bar.value = float(alive)
	hud_cap_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.48) if alive >= int(float(cap) * 0.78) else Color.WHITE)

	if arena.vault_mode:
		hud_gold_lbl.text = "%dG (+%d)" % [arena.gold, arena.vault_gold_earned]
	else:
		hud_gold_lbl.text = str(arena.gold)
	if hud_soul_lbl != null:
		hud_soul_lbl.text = "%d   ·   ⚒ %d" % [arena.run_souls, arena.hammers]

	if _pad_dialog_gold_lbl != null and is_instance_valid(_pad_dialog_gold_lbl):
		_pad_dialog_gold_lbl.text = "🪙 %dG   ⚒ %d" % [arena.gold, arena.hammers]

	hud_holy_lbl.text = "🛡" if arena.holy_grace_ready else ""

	var has_combo: bool = arena.combo_count >= 15
	var has_anom: bool = arena.active_anomaly != ""
	if has_combo:
		var bonus_p: int = 15 if arena.combo_count >= 50 else (10 if arena.combo_count >= 30 else 5)
		hud_combo_lbl.text = I18n.tf("combo_fmt", [arena.combo_count, bonus_p])
		hud_combo_lbl.visible = true
	else:
		hud_combo_lbl.text = ""
		hud_combo_lbl.visible = false
	hud_anomaly_lbl.visible = has_anom
	if hud_status_pill != null:
		hud_status_pill.visible = has_combo or has_anom

	var boss: Dictionary = arena.get_active_boss()
	if not boss.is_empty():
		hud_boss_wrap.visible = true
		var bmeta: Dictionary = GameData.ENEMIES[str(boss["id"])]
		var ratio: float = clampf(100.0 * float(boss["hp"]) / maxf(1.0, float(boss["max_hp"])), 0.0, 100.0)
		hud_boss_prog.value = ratio
		hud_boss_btn.text = "♛ %s  %d%% (%d / %d)" % [I18n.pick(bmeta, "name"), int(round(ratio)), int(boss["hp"]), int(boss["max_hp"])]
	else:
		hud_boss_wrap.visible = false

	var ucd: float = float(arena.hero["ult_cd"])
	var umax: float = maxf(1.0, float(arena.hero["ult_max_cd"]))
	if hud_hero_lv_lbl != null:
		hud_hero_lv_lbl.text = "Lv.%d" % int(arena.hero["lv"])
	if hud_hero_ult_fill != null:
		var uratio: float = clampf(1.0 - ucd / umax, 0.0, 1.0)
		hud_hero_ult_fill.size = Vector2(60.0 * uratio, 6.0)
		hud_hero_ult_fill.color = Color(1.0, 0.84, 0.26, 0.98) if uratio >= 0.999 else Color(0.32, 0.90, 0.28, 0.98)
	if hud_hero_cd_lbl != null:
		hud_hero_cd_lbl.text = ("%ds" % maxi(1, int(ceil(ucd)))) if ucd > 0.0 else ""

	if hud_blizzard_orb != null:
		hud_blizzard_orb.cd_rem = float(arena.skill_cds["blizzard"])
		hud_blizzard_orb.cd_max = float(arena.skill_max_cds["blizzard"])
		hud_blizzard_orb.queue_redraw()
	if hud_thunder_orb != null:
		hud_thunder_orb.cd_rem = float(arena.skill_cds["thunder"])
		hud_thunder_orb.cd_max = float(arena.skill_max_cds["thunder"])
		hud_thunder_orb.queue_redraw()
	if hud_overdrive_orb != null:
		hud_overdrive_orb.dimmed = (arena.run_souls < 3 and arena.soul_overdrive_timer <= 0.0)
		hud_overdrive_orb.badge_txt = ("⚡%ds" % int(ceil(arena.soul_overdrive_timer))) if arena.soul_overdrive_timer > 0.0 else "3◈"
		hud_overdrive_orb.queue_redraw()

	if hud_zoom_btn != null:
		hud_zoom_btn.text = "🔍\n%d%%" % int(round(arena.cam_zoom * 100.0))

	if hud_bounty_btn != null:
		if arena.vault_mode:
			hud_bounty_btn.text = I18n.t("early_settle")
			hud_bounty_btn.disabled = false
		elif arena.bounty_used_this_wave:
			hud_bounty_btn.text = I18n.t("bounty_done_short")
			hud_bounty_btn.disabled = true
		elif not arena.in_wave:
			hud_bounty_btn.text = I18n.t("bounty_short")
			hud_bounty_btn.disabled = true
		elif arena.bounty_cd > 0.0:
			hud_bounty_btn.text = "♛ %ds" % int(ceil(arena.bounty_cd))
			hud_bounty_btn.disabled = true
		else:
			hud_bounty_btn.text = I18n.t("bounty_short")
			hud_bounty_btn.disabled = false

	if hud_shield_lbl != null and hud_next_wave_btn != null:
		if arena.vault_mode:
			hud_shield_lbl.text = I18n.t("shield_next")
			hud_next_wave_btn.disabled = true
		elif arena.in_wave and arena.spawn_queue.size() > 0:
			hud_shield_lbl.text = I18n.tf("shield_spawn_fmt", [arena.spawn_queue.size()])
			hud_next_wave_btn.disabled = true
		elif arena.in_wave and not arena.enemies.is_empty() and (arena.endless_mode or arena.wave < 30):
			hud_shield_lbl.text = I18n.tf("shield_early_fmt", [25, maxi(1, int(ceil(arena.wave_overtime)))])
			hud_next_wave_btn.disabled = false
		else:
			hud_shield_lbl.text = I18n.t("shield_next")
			hud_next_wave_btn.disabled = not arena.can_call_next_wave()
		if hud_next_wave_btn.get_parent() is Control:
			(hud_next_wave_btn.get_parent() as Control).modulate = Color(0.72, 0.68, 0.65) if hud_next_wave_btn.disabled else Color.WHITE

func _refresh_battle_hud() -> void:
	if not battle_layer.visible or hud_speed_btn == null:
		return
	hud_speed_btn.text = "⏩\n%.1fx" % arena.game_speed
	if hud_zoom_btn != null:
		hud_zoom_btn.text = "🔍\n%d%%" % int(round(arena.cam_zoom * 100.0))
	if hud_auto_btn != null:
		hud_auto_btn.text = I18n.t("auto_wave_short_on" if arena.auto_wave else "auto_wave_short_off")
		var aw_tex: String = "res://assets/ui/kr_btn_green.png" if arena.auto_wave else "res://assets/ui/kr_btn_wood.png"
		hud_auto_btn.add_theme_stylebox_override("normal", _make_tex_style(aw_tex, 24, 6, 5))
		hud_auto_btn.add_theme_stylebox_override("hover", _make_tex_style(aw_tex, 24, 6, 5, Color(1.08, 1.08, 1.04)))
	if hud_auto_combat_btn != null:
		hud_auto_combat_btn.text = "AUTO ●" if arena.auto_combat else "AUTO ○"
		var ac_tex: String = "res://assets/ui/kr_btn_green.png" if arena.auto_combat else "res://assets/ui/kr_btn_wood.png"
		hud_auto_combat_btn.add_theme_stylebox_override("normal", _make_tex_style(ac_tex, 24, 10, 6))
		hud_auto_combat_btn.add_theme_stylebox_override("hover", _make_tex_style(ac_tex, 24, 10, 6, Color(1.08, 1.08, 1.04)))
	if arena.active_anomaly != "":
		hud_anomaly_lbl.text = I18n.t("anom_" + arena.active_anomaly)
	else:
		hud_anomaly_lbl.text = ""
	if dps_panel != null and dps_panel.visible:
		_rebuild_dps_bars()

func _rebuild_dps_bars() -> void:
	for c in dps_panel.get_children():
		c.queue_free()
	var p_inner: PanelContainer = PanelContainer.new()
	p_inner.add_theme_stylebox_override("panel", _make_parchment_style(false, 10, 8))
	dps_panel.add_child(p_inner)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	p_inner.add_child(vb)
	var keys: Array[String] = ["archer", "frost", "poison", "cannon", "lightning", "aura", "hero", "skills"]
	var total: float = 0.0
	for k in keys:
		total += float(arena.damage_stats.get(k, 0.0))
	var denom: float = maxf(1.0, total)
	for k in keys:
		var val: float = float(arena.damage_stats.get(k, 0.0))
		var pct: float = (val * 100.0 / denom) if total > 0.0 else 0.0
		var nm: String = I18n.pick(GameData.TOWERS[k], "name") if GameData.TOWERS.has(k) else (
			I18n.t("dps_hero") if k == "hero" else I18n.t("dps_skills")
		)
		var bar_col: Color = GameData.TOWERS[k]["color"] if GameData.TOWERS.has(k) else (
			Color(0.95, 0.62, 0.16) if k == "hero" else Color(0.28, 0.68, 0.92)
		)
		var row: Control = Control.new()
		row.custom_minimum_size = Vector2(228.0, 20.0)
		vb.add_child(row)

		var pb: ProgressBar = ProgressBar.new()
		pb.set_anchors_preset(Control.PRESET_FULL_RECT)
		pb.max_value = 100.0
		pb.value = pct
		pb.show_percentage = false
		pb.add_theme_stylebox_override("background", _make_style(Color(0.32, 0.2, 0.1, 0.88), Color(0.2, 0.11, 0.05), 4, 1, 0, 0))
		pb.add_theme_stylebox_override("fill", _make_style(bar_col.darkened(0.25), bar_col, 4, 1, 0, 0))
		row.add_child(pb)

		var l: Label = Label.new()
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.offset_left = 6.0
		l.offset_right = -6.0
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text = "%s  %d (%d%%)" % [nm, int(val), int(round(pct))]
		_style_outlined_label(l, 12, Color.WHITE, 3)
		row.add_child(l)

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

func _open_pad_dialog(pad_idx: int) -> void:
	if pad_idx < 0 or pad_idx >= arena.pads.size():
		return
	_active_pad_dialog_idx = pad_idx
	arena.selected_pad = pad_idx
	var p: Dictionary = arena.pads[pad_idx]
	var tid: String = str(p["tower_id"])
	if tid == "":
		_build_empty_pad_dialog(pad_idx, p)
	else:
		_build_tower_inspector_dialog(pad_idx, p)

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

	var tip_l: Label = Label.new()
	tip_l.text = I18n.t("tap_outside_tip")
	_style_outlined_label(tip_l, 13, CREAM_TEXT, 2)
	vb.add_child(tip_l)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)

	for bt in GameData.TOWER_ORDER:
		var tmeta: Dictionary = GameData.TOWERS[bt]
		var cost: int = int(tmeta["cost"])
		var can_afford: bool = arena.gold >= cost
		var syn_txt: String = arena.get_build_synergy_hint(pad_idx, bt)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var p_mod: Color = Color.WHITE if can_afford else Color(0.76, 0.72, 0.68, 0.92)
		card.add_theme_stylebox_override("panel", _make_parchment_style(syn_txt != "" and can_afford, 0, 0, p_mod))
		grid.add_child(card)

		var stack: Control = Control.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(stack)

		var inner_mc: MarginContainer = MarginContainer.new()
		inner_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner_mc.add_theme_constant_override("margin_left", 20)
		inner_mc.add_theme_constant_override("margin_right", 22)
		inner_mc.add_theme_constant_override("margin_top", 16)
		inner_mc.add_theme_constant_override("margin_bottom", 16)
		inner_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(inner_mc)

		var chb: HBoxContainer = HBoxContainer.new()
		chb.add_theme_constant_override("separation", 10)
		chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_mc.add_child(chb)

		var ico_center: CenterContainer = CenterContainer.new()
		ico_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(ico_center)
		var t_tex: Texture2D = _get_tex(str(tmeta["sprite"]))
		if t_tex != null:
			var tr: TextureRect = _make_icon_rect(t_tex, Vector2(64.0, 74.0))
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
		nm_l.add_theme_font_size_override("font_size", 17)
		nm_l.add_theme_color_override("font_color", INK_DARK if can_afford else INK_MID)
		top_row.add_child(nm_l)

		var cost_l: Label = Label.new()
		cost_l.text = "🪙 %dG" % cost
		cost_l.add_theme_font_size_override("font_size", 16)
		cost_l.add_theme_color_override("font_color", INK_GREEN if can_afford else INK_RED)
		top_row.add_child(cost_l)

		var role_l: Label = Label.new()
		role_l.text = I18n.t("role_" + bt)
		role_l.add_theme_font_size_override("font_size", 12)
		role_l.add_theme_color_override("font_color", INK_MID)
		rvb.add_child(role_l)

		var st_l: Label = Label.new()
		st_l.text = "%s %d  ·  %.2fs  ·  %s %d" % [
			I18n.t("stat_dmg"), int(tmeta["dmg"]),
			float(tmeta["rate"]),
			I18n.t("stat_range"), int(tmeta["range"])
		]
		st_l.add_theme_font_size_override("font_size", 12)
		st_l.add_theme_color_override("font_color", INK_BLUE)
		rvb.add_child(st_l)

		if syn_txt != "":
			var syn_l: Label = Label.new()
			syn_l.text = syn_txt
			syn_l.clip_text = true
			syn_l.add_theme_font_size_override("font_size", 12)
			syn_l.add_theme_color_override("font_color", INK_PURPLE)
			rvb.add_child(syn_l)

		var hit_btn: Button = Button.new()
		hit_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit_btn.flat = true
		hit_btn.disabled = not can_afford
		hit_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.9, 0.35, 0.14), Color(0.84, 0.56, 0.12), 12, 2, 0, 0))
		hit_btn.add_theme_stylebox_override("pressed", _make_style(Color(0.9, 0.72, 0.24, 0.24), Color(0.84, 0.56, 0.12), 12, 2, 0, 0))
		var bt_cap: String = bt
		hit_btn.pressed.connect(func () -> void:
			if arena.build_tower(pad_idx, bt_cap):
				_close_pad_dialog()
		)
		stack.add_child(hit_btn)

func _build_tower_inspector_dialog(pad_idx: int, p: Dictionary) -> void:
	var tid: String = str(p["tower_id"])
	var mid: String = str(p["mythic_id"])
	var is_mythic: bool = mid != ""
	var tmeta: Dictionary = GameData.MYTHIC_TOWERS[mid] if is_mythic else GameData.TOWERS[tid]
	var lv: int = int(p["level"])
	var star_lv: int = int(p["star_lv"])

	var hdr_title: String = "%s   %s%s" % [
		I18n.pick(tmeta, "name"),
		"❂ Mythic" if is_mythic else ("Lv.%d / 5" % lv),
		("   ★+%d" % star_lv) if star_lv > 0 else ""
	]
	var vb: VBoxContainer = _create_modal_card(hdr_title, Vector2(920.0, 500.0), true)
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

	var body_hb: HBoxContainer = HBoxContainer.new()
	body_hb.add_theme_constant_override("separation", 14)
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body_hb)

	# Left Parchment Scroll: Tower Art & Live Tactical Stats
	var left_card: PanelContainer = PanelContainer.new()
	left_card.custom_minimum_size = Vector2(344.0, 0.0)
	left_card.add_theme_stylebox_override("panel", _make_parchment_style(is_mythic, 14, 12))
	body_hb.add_child(left_card)

	var lvb: VBoxContainer = VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 8)
	left_card.add_child(lvb)

	var top_profile: HBoxContainer = HBoxContainer.new()
	top_profile.add_theme_constant_override("separation", 12)
	lvb.add_child(top_profile)

	var t_tex: Texture2D = _get_tex(str(tmeta["sprite"]))
	if t_tex != null:
		top_profile.add_child(_make_icon_rect(t_tex, Vector2(84.0, 94.0)))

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

	var stat_rows: Array = [
		[I18n.t("stat_dmg"), dmg_str, INK_GREEN if nxt_dmg > cur_dmg else INK_DARK],
		[I18n.t("stat_rate"), "%.2fs" % float(st.get("rate", 0.5)), INK_DARK],
		[I18n.t("stat_range"), "%d" % int(round(float(st.get("range", 220.0)))), INK_DARK],
		[I18n.t("stat_dealt"), "%d  (%s %d)" % [int(round(float(st.get("dealt", 0.0)))), I18n.t("stat_kills"), int(st.get("kills", 0))], INK_RED]
	]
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
		vl.add_theme_font_size_override("font_size", 13)
		vl.add_theme_color_override("font_color", sr_row[2])
		s_grid.add_child(vl)

	var pd_gems: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
	var g_slots: Array = pd_gems.get(tid, [0, 0])
	var gem_lines: Array[String] = []
	for g_uid in g_slots:
		var gd: Dictionary = GemSystem.get_gem_by_uid(int(g_uid))
		if not gd.is_empty():
			gem_lines.append("❖ [%s] %s" % [GemSystem.get_rarity_name(int(gd["rarity"])), GemSystem.format_gem_desc(gd)])
	if not gem_lines.is_empty():
		var gl: Label = Label.new()
		gl.text = "\n".join(gem_lines)
		gl.add_theme_font_size_override("font_size", 12)
		gl.add_theme_color_override("font_color", INK_PURPLE)
		lvb.add_child(gl)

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
		bhb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(bhb)

		for br in GameData.TOWERS[tid]["branches"]:
			var bd: Dictionary = br
			var bc: PanelContainer = PanelContainer.new()
			bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bc.add_theme_stylebox_override("panel", _make_parchment_style(true, 12, 10))
			bhb.add_child(bc)

			var bvb: VBoxContainer = VBoxContainer.new()
			bvb.add_theme_constant_override("separation", 6)
			bc.add_child(bvb)

			var bnl: Label = Label.new()
			bnl.text = I18n.pick(bd, "name")
			bnl.add_theme_font_size_override("font_size", 16)
			bnl.add_theme_color_override("font_color", INK_DARK)
			bvb.add_child(bnl)

			var bdl: Label = Label.new()
			bdl.text = I18n.pick(bd, "desc")
			bdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bdl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			bdl.add_theme_font_size_override("font_size", 13)
			bdl.add_theme_color_override("font_color", INK_MID)
			bvb.add_child(bdl)

			var bid: String = str(bd["id"])
			var pick_b: Button = _make_btn(I18n.t("confirm"), Vector2(120.0, 48.0), Color(0.2, 0.56, 0.28), 14)
			pick_b.pressed.connect(func () -> void:
				arena.choose_branch(pad_idx, bid)
				_open_pad_dialog(pad_idx)
			)
			bvb.add_child(pick_b)
	else:
		if not is_mythic and lv < 5:
			var ucost: int = arena.get_upgrade_cost(pad_idx)
			var up_b: Button = _make_btn(I18n.tf("upgrade_to_fmt", [lv + 1, ucost]), Vector2(240.0, 58.0), Color(0.22, 0.58, 0.28), 17)
			up_b.disabled = arena.gold < ucost
			up_b.pressed.connect(func () -> void:
				if arena.upgrade_tower(pad_idx, false, false):
					_open_pad_dialog(pad_idx)
			)
			rvb.add_child(up_b)

			if arena.hammers > 0:
				var hm_b: Button = _make_btn("%s (%d)" % [I18n.t("hammer_up"), arena.hammers], Vector2(240.0, 50.0), Color(0.62, 0.42, 0.12), 15, _get_tex("res://assets/sprites/loot/loot_hammer.png"))
				hm_b.pressed.connect(func () -> void:
					if arena.upgrade_tower(pad_idx, true, false):
						_open_pad_dialog(pad_idx)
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
				fnl.add_theme_font_size_override("font_size", 15)
				fnl.add_theme_color_override("font_color", INK_RED)
				f_info_vb.add_child(fnl)

				var fdl: Label = Label.new()
				fdl.text = I18n.pick(fm, "desc")
				fdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				fdl.add_theme_font_size_override("font_size", 12)
				fdl.add_theme_color_override("font_color", INK_DARK)
				f_info_vb.add_child(fdl)

				var fb: Button = _make_btn(I18n.t("fuse_mythic"), Vector2(124.0, 50.0), Color(0.68, 0.24, 0.18), 14)
				fb.disabled = arena.gold < fcost
				fb.pressed.connect(func () -> void:
					if arena.fuse_mythic(pad_idx, pidx, fmid):
						_open_pad_dialog(pad_idx)
				)
				fhb.add_child(fb)
		elif not is_mythic:
			var rec_panel: PanelContainer = PanelContainer.new()
			rec_panel.add_theme_stylebox_override("panel", _make_parchment_style(false, 12, 8))
			rvb.add_child(rec_panel)
			var rec_l: Label = Label.new()
			rec_l.text = (I18n.t("max_lv_ready") + "\n" if lv >= 5 else "") + I18n.tf("recipe_hint_fmt", [str(st.get("partners", ""))])
			rec_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rec_l.add_theme_font_size_override("font_size", 13)
			rec_l.add_theme_color_override("font_color", INK_DARK)
			rec_panel.add_child(rec_l)

		if arena.can_star_break(pad_idx):
			var scost: int = arena.star_break_cost(pad_idx)
			var sb_btn: Button = _make_btn("%s +1  (%dG)" % [I18n.t("star_break"), scost], Vector2(240.0, 54.0), Color(0.62, 0.42, 0.12), 16)
			sb_btn.disabled = arena.gold < scost
			sb_btn.pressed.connect(func () -> void:
				if arena.star_break_tower(pad_idx):
					_open_pad_dialog(pad_idx)
			)
			rvb.add_child(sb_btn)

		var spacer_r: Control = Control.new()
		spacer_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(spacer_r)

	var bot_row: HBoxContainer = HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 10)
	rvb.add_child(bot_row)

	var cur_prio: String = str(st.get("prio", "first"))
	var prio_b: Button = _make_btn(I18n.tf("target_prio_fmt", [I18n.t("prio_" + cur_prio)]), Vector2(180.0, 48.0), Color(0.22, 0.46, 0.72), 14)
	prio_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prio_b.pressed.connect(func () -> void:
		arena.cycle_tower_prio(pad_idx)
		_open_pad_dialog(pad_idx)
	)
	bot_row.add_child(prio_b)

	var refund: int = int(round(float(p["spent"]) * arena.get_sell_refund_ratio()))
	var is_confirm: bool = (arena.pending_sell_pad == pad_idx)
	var sell_txt: String = "%s (+%dG)" % [I18n.t("confirm_sell" if is_confirm else "sell"), refund]
	var sell_b: Button = _make_btn(sell_txt, Vector2(180.0, 48.0), Color(0.74, 0.2, 0.18) if is_confirm else Color(0.46, 0.28, 0.16), 14)
	sell_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_b.pressed.connect(func () -> void:
		if arena.sell_tower(pad_idx):
			_close_pad_dialog()
		else:
			_open_pad_dialog(pad_idx)
	)
	bot_row.add_child(sell_b)

func _clear_modals() -> void:
	_pad_dialog_gold_lbl = null
	for c in modal_layer.get_children():
		c.queue_free()
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _create_modal_card(title_txt: String, card_sz: Vector2 = Vector2(980.0, 560.0), dismiss_on_outside: bool = false) -> VBoxContainer:
	if arena != null:
		arena.reset_touch_gestures()
	_clear_modals()
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.05, 0.02, 0.68)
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

	# Heavy Iron-Riveted Oak Wood Modal Board
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(card_sz.x, max_w), minf(card_sz.y, max_h))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _make_wood_panel_style(22, 18))
	center.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)

	var rib: PanelContainer = PanelContainer.new()
	rib.custom_minimum_size = Vector2(0.0, 52.0)
	rib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rib.add_theme_stylebox_override("panel", _make_ribbon_style(26, 7))
	hdr.add_child(rib)

	var tl: Label = Label.new()
	tl.text = title_txt
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.add_theme_font_size_override("font_size", 18)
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

func _open_relic_modal(options: Array) -> void:
	_active_pad_dialog_idx = -1
	var vb: VBoxContainer = _create_modal_card(I18n.t("relic_pick_title"), Vector2(960.0, 360.0), false)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)

	for opt in options:
		var rd: Dictionary = opt
		var is_ab: bool = bool(rd.get("abyss", false))
		var p_card: PanelContainer = PanelContainer.new()
		p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_card.add_theme_stylebox_override("panel", _make_parchment_style(is_ab, 16, 14))
		hb.add_child(p_card)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 8)
		p_card.add_child(cvb)

		var nl: Label = Label.new()
		nl.text = I18n.pick(rd, "name")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_font_size_override("font_size", 17)
		nl.add_theme_color_override("font_color", INK_RED if is_ab else INK_DARK)
		cvb.add_child(nl)

		var dl: Label = Label.new()
		dl.text = I18n.pick(rd, "desc")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dl.add_theme_font_size_override("font_size", 14)
		dl.add_theme_color_override("font_color", INK_MID)
		cvb.add_child(dl)

		var rid: String = str(rd["id"])
		var rb: Button = _make_btn(I18n.t("confirm"), Vector2(130.0, 48.0), Color(0.68, 0.22, 0.18) if is_ab else Color(0.22, 0.56, 0.28))
		rb.pressed.connect(func () -> void:
			_clear_modals()
			arena.apply_relic_choice(rid)
		)
		cvb.add_child(rb)

func _open_pause_modal() -> void:
	_active_pad_dialog_idx = -1
	if arena != null:
		arena.battle_paused_by_modal = true
	var vb: VBoxContainer = _create_modal_card(I18n.t("pause_btn"), Vector2(540.0, 460.0), true)
	_add_close_header_btn(vb)

	# Convenient Zoom - / Preset / + Row inside Pause Modal too
	var z_row: HBoxContainer = HBoxContainer.new()
	z_row.add_theme_constant_override("separation", 10)
	vb.add_child(z_row)

	var z_out: Button = _make_btn("🔍 －", Vector2(110.0, 48.0), Color(0.46, 0.3, 0.16))
	z_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_out.pressed.connect(func () -> void:
		arena.step_zoom(-0.18)
		_open_pause_modal()
	)
	z_row.add_child(z_out)

	var z_cur: Button = _make_btn("🔍 %d%%" % int(round(arena.cam_zoom * 100.0)), Vector2(120.0, 48.0), Color(0.22, 0.46, 0.72))
	z_cur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_cur.pressed.connect(func () -> void:
		arena.cycle_zoom_preset()
		_open_pause_modal()
	)
	z_row.add_child(z_cur)

	var z_in: Button = _make_btn("🔍 ＋", Vector2(110.0, 48.0), Color(0.46, 0.3, 0.16))
	z_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_in.pressed.connect(func () -> void:
		arena.step_zoom(0.18)
		_open_pause_modal()
	)
	z_row.add_child(z_in)

	var bgm_b: Button = _make_btn("%s: %s" % [I18n.t("bgm_toggle"), "ON" if AudioManager.bgm_enabled else "OFF"], Vector2(240.0, 48.0), Color(0.22, 0.46, 0.72))
	bgm_b.pressed.connect(func () -> void:
		AudioManager.set_bgm_enabled(not AudioManager.bgm_enabled)
		GameData.save_data()
		_open_pause_modal()
	)
	vb.add_child(bgm_b)

	var sfx_b: Button = _make_btn("%s: %s" % [I18n.t("sfx_toggle"), "ON" if AudioManager.sfx_enabled else "OFF"], Vector2(240.0, 48.0), Color(0.22, 0.46, 0.72))
	sfx_b.pressed.connect(func () -> void:
		AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
		GameData.save_data()
		_open_pause_modal()
	)
	vb.add_child(sfx_b)

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(240.0, 48.0), Color(0.62, 0.42, 0.12))
	lang_b.pressed.connect(func () -> void:
		I18n.cycle_lang()
		_open_pause_modal()
	)
	vb.add_child(lang_b)

	var res_b: Button = _make_btn(I18n.t("resume_game"), Vector2(240.0, 50.0), Color(0.22, 0.58, 0.28))
	res_b.pressed.connect(func () -> void:
		if arena != null and not arena._relic_modal_open:
			arena.battle_paused_by_modal = false
		_clear_modals()
	)
	vb.add_child(res_b)

	var exit_b: Button = _make_btn(I18n.t("save_and_exit"), Vector2(240.0, 50.0), Color(0.68, 0.22, 0.18))
	exit_b.pressed.connect(func () -> void:
		if not arena.vault_mode:
			GameData.save_battle_checkpoint(arena.serialize_battle())
		_show_lobby()
	)
	vb.add_child(exit_b)

func _open_settlement_modal(kind: String, summary: Dictionary) -> void:
	_active_pad_dialog_idx = -1
	var title_key: String = "victory_title"
	if kind == "defeat":
		title_key = "defeat_title"
	elif kind == "endless_over":
		title_key = "endless_settle_title"
	elif kind == "vault_done":
		title_key = "vault_settle_title"
	var vb: VBoxContainer = _create_modal_card(I18n.t(title_key), Vector2(740.0, 420.0), false)

	var scroll_card: PanelContainer = PanelContainer.new()
	scroll_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_card.add_theme_stylebox_override("panel", _make_parchment_style(kind != "defeat", 18, 14))
	vb.add_child(scroll_card)

	var body: Label = Label.new()
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 18)
	body.add_theme_color_override("font_color", INK_DARK)
	var rank_line: String = ""
	if kind == "endless_over":
		rank_line = "[ %s · %s ]\n\n" % [str(summary.get("grade", "A")), I18n.t(str(summary.get("title_key", "rank_a")))]
	elif kind == "vault_done":
		rank_line = "%s\n\n" % I18n.tf("vault_score_fmt", [int(summary.get("vault_gold", 0))])
	var wave_tag: String = "90s" if kind == "vault_done" else ("W%d" % int(summary.get("wave", 0)))
	var bonus_line: String = ("\n\n❖ " + str(summary.get("bonus_gem", ""))) if str(summary.get("bonus_gem", "")) != "" else ""
	body.text = "%s%s   |   ◈ +%d   ★ +%d   🗝 +%d   🪙 +%d%s" % [
		rank_line,
		wave_tag,
		int(summary.get("souls", 0)),
		int(summary.get("dust", 0)),
		int(summary.get("silver_keys", 0)),
		int(summary.get("gold_keys", 0)),
		bonus_line
	]
	scroll_card.add_child(body)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)

	if kind == "victory":
		var end_b: Button = _make_btn(I18n.t("enter_endless"), Vector2(220.0, 52.0), Color(0.68, 0.22, 0.18))
		end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_b.pressed.connect(func () -> void:
			_clear_modals()
			arena.continue_endless()
		)
		hb.add_child(end_b)
	elif kind == "defeat":
		var ret_b: Button = _make_btn(I18n.t("retry_battle"), Vector2(200.0, 52.0), Color(0.22, 0.58, 0.28))
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.pressed.connect(func () -> void:
			_enter_battle(arena.chapter_tier, false, false)
		)
		hb.add_child(ret_b)

	var lob_b: Button = _make_btn(I18n.t("back_lobby"), Vector2(200.0, 52.0), Color(0.22, 0.46, 0.74))
	lob_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lob_b.pressed.connect(_show_lobby)
	hb.add_child(lob_b)

func _open_gem_workshop_modal() -> void:
	var hdr_txt: String = "%s   (★ %d   ·   %s %d   ·   %s %d)" % [
		I18n.t("gem_workshop"),
		GameData.stardust,
		I18n.t("open_silver").split(" ")[0], GameData.silver_keys,
		I18n.t("open_gold").split(" ")[0], GameData.gold_keys
	]
	var vb: VBoxContainer = _create_modal_card(hdr_txt, Vector2(1140.0, 640.0), true)
	_add_close_header_btn(vb)

	var top_ops: HBoxContainer = HBoxContainer.new()
	top_ops.add_theme_constant_override("separation", 8)
	vb.add_child(top_ops)

	for pi in [0, 1]:
		var pb: Button = _make_btn(I18n.t("preset_a" if pi == 0 else "preset_b"), Vector2(96.0, 48.0), Color(0.22, 0.56, 0.28) if GemSystem.active_preset == pi else Color(0.36, 0.26, 0.16), 14)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var p_cap: int = pi
		pb.pressed.connect(func () -> void:
			GemSystem.switch_preset(p_cap)
			_open_gem_workshop_modal()
		)
		top_ops.add_child(pb)

	var auto_b: Button = _make_btn(I18n.t("auto_equip"), Vector2(120.0, 48.0), Color(0.2, 0.46, 0.74), 14)
	auto_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_b.pressed.connect(func () -> void:
		GemSystem.auto_equip_best()
		AudioManager.play_sfx("upgrade")
		_open_gem_workshop_modal()
	)
	top_ops.add_child(auto_b)

	var mrg_b: Button = _make_btn(I18n.t("merge_3"), Vector2(124.0, 48.0), Color(0.62, 0.42, 0.12), 14)
	mrg_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrg_b.pressed.connect(func () -> void:
		GemSystem.merge_three_in_one()
		AudioManager.play_sfx("bond")
		_open_gem_workshop_modal()
	)
	top_ops.add_child(mrg_b)

	var sv_b: Button = _make_btn(I18n.t("open_silver"), Vector2(118.0, 48.0), Color(0.22, 0.46, 0.72), 14, _get_tex("res://assets/ui/chest_silver.png"))
	sv_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv_b.disabled = GameData.silver_keys <= 0
	sv_b.pressed.connect(func () -> void:
		if GameData.silver_keys > 0:
			GameData.silver_keys -= 1
			var res: Array[Dictionary] = GemSystem.open_chest(false, 1)
			AudioManager.play_sfx("chest_open")
			_open_gacha_result_modal(res)
	)
	top_ops.add_child(sv_b)

	var gd_b: Button = _make_btn(I18n.t("open_gold"), Vector2(118.0, 48.0), Color(0.62, 0.42, 0.12), 14, _get_tex("res://assets/ui/chest_gold.png"))
	gd_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gd_b.disabled = GameData.gold_keys <= 0
	gd_b.pressed.connect(func () -> void:
		if GameData.gold_keys > 0:
			GameData.gold_keys -= 1
			var res: Array[Dictionary] = GemSystem.open_chest(true, 1)
			AudioManager.play_sfx("chest_open")
			_open_gacha_result_modal(res)
	)
	top_ops.add_child(gd_b)

	var gd10_b: Button = _make_btn(I18n.t("open_gold_10"), Vector2(124.0, 48.0), Color(0.68, 0.22, 0.18), 14, _get_tex("res://assets/ui/chest_gold.png"))
	gd10_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gd10_b.disabled = GameData.gold_keys < 10
	gd10_b.pressed.connect(func () -> void:
		if GameData.gold_keys >= 10:
			GameData.gold_keys -= 10
			var res: Array[Dictionary] = GemSystem.open_chest(true, 10)
			AudioManager.play_sfx("gacha_legend")
			_open_gacha_result_modal(res)
	)
	top_ops.add_child(gd10_b)

	var slots_hb: HBoxContainer = HBoxContainer.new()
	slots_hb.add_theme_constant_override("separation", 8)
	vb.add_child(slots_hb)
	var pd: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
	var slot2_ok: bool = GemSystem.is_second_slot_unlocked()
	for tid in GameData.TOWER_ORDER:
		var tmeta: Dictionary = GameData.TOWERS[tid]
		var sp_card: PanelContainer = PanelContainer.new()
		sp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_card.add_theme_stylebox_override("panel", _make_parchment_style(false, 10, 8))
		slots_hb.add_child(sp_card)

		var svb: VBoxContainer = VBoxContainer.new()
		svb.add_theme_constant_override("separation", 3)
		sp_card.add_child(svb)

		var th: HBoxContainer = HBoxContainer.new()
		th.add_theme_constant_override("separation", 5)
		svb.add_child(th)
		var t_ico: Texture2D = _get_tex(str(tmeta["sprite"]))
		if t_ico != null:
			th.add_child(_make_icon_rect(t_ico, Vector2(24.0, 26.0)))
		var tnl: Label = Label.new()
		tnl.text = I18n.pick(tmeta, "name")
		tnl.add_theme_font_size_override("font_size", 13)
		tnl.add_theme_color_override("font_color", INK_DARK)
		th.add_child(tnl)

		var arr: Array = pd.get(tid, [0, 0])
		for si in range(2):
			var sl_lbl: Label = Label.new()
			sl_lbl.add_theme_font_size_override("font_size", 11)
			sl_lbl.clip_text = true
			if si == 1 and not slot2_ok:
				sl_lbl.text = I18n.t("locked_slot2")
				sl_lbl.add_theme_color_override("font_color", INK_MID)
			else:
				var eq_g: Dictionary = GemSystem.get_gem_by_uid(int(arr[si])) if si < arr.size() else {}
				if eq_g.is_empty():
					sl_lbl.text = "· " + I18n.t("empty_slot")
					sl_lbl.add_theme_color_override("font_color", INK_MID)
				else:
					var rr: int = clampi(int(eq_g["rarity"]), 0, 4)
					sl_lbl.text = "◆ " + GemSystem.format_gem_desc(eq_g)
					var r_cols: Array[Color] = [INK_MID, INK_BLUE, INK_PURPLE, Color(0.66, 0.34, 0.04), INK_RED]
					sl_lbl.add_theme_color_override("font_color", r_cols[rr])
			svb.add_child(sl_lbl)

	var filter_hb: HBoxContainer = HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 8)
	vb.add_child(filter_hb)

	var filters: Array[String] = ["all", "archer", "frost", "poison", "cannon", "lightning", "aura"]
	for ft in filters:
		var fnm: String = I18n.t("all_filter") if ft == "all" else I18n.pick(GameData.TOWERS[ft], "name")
		var fb: Button = _make_btn(fnm, Vector2(100.0, 48.0), Color(0.22, 0.56, 0.28) if _gem_filter_tower == ft else Color(0.36, 0.24, 0.14), 13)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ft_cap: String = ft
		fb.pressed.connect(func () -> void:
			_gem_filter_tower = ft_cap
			_open_gem_workshop_modal()
		)
		filter_hb.add_child(fb)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)

	var shown: int = 0
	var r_btn_cols: Array[Color] = [
		Color(0.36, 0.24, 0.14),
		Color(0.2, 0.46, 0.74),
		Color(0.22, 0.56, 0.28),
		Color(0.62, 0.42, 0.12),
		Color(0.68, 0.22, 0.18)
	]
	for g in GemSystem.inventory:
		if _gem_filter_tower != "all" and str(g["tower"]) != _gem_filter_tower:
			continue
		if shown >= 12:
			break
		shown += 1
		var uid: int = int(g["uid"])
		var r: int = clampi(int(g["rarity"]), 0, 4)
		var eq: bool = GemSystem.is_gem_equipped_in_preset(uid, GemSystem.active_preset)
		var lck: bool = bool(g.get("locked", false))
		var tnm: String = I18n.pick(GameData.TOWERS[str(g["tower"])], "name")
		var txt: String = "%s[%s] %s%s\n%s" % [
			"🔒 " if lck else "",
			GemSystem.get_rarity_name(r),
			tnm,
			" [✓]" if eq else "",
			GemSystem.format_gem_desc(g)
		]
		var gb: Button = _make_btn(txt, Vector2(180.0, 62.0), r_btn_cols[r], 13)
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gb.pressed.connect(func () -> void:
			_selected_gem_uid = uid
			GemSystem.equip_gem(uid, str(g["tower"]))
			_open_gem_workshop_modal()
		)
		grid.add_child(gb)

	while shown < 4:
		var empty_slot_p: Control = Control.new()
		empty_slot_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(empty_slot_p)
		shown += 1

	if _selected_gem_uid > 0:
		var sel_g: Dictionary = GemSystem.get_gem_by_uid(_selected_gem_uid)
		if not sel_g.is_empty():
			var bot_op: HBoxContainer = HBoxContainer.new()
			bot_op.add_theme_constant_override("separation", 12)
			vb.add_child(bot_op)
			var is_lck: bool = bool(sel_g.get("locked", false))
			var lb: Button = _make_btn(I18n.t("unlock_btn" if is_lck else "lock_btn"), Vector2(150.0, 48.0), Color(0.62, 0.42, 0.12), 14)
			lb.pressed.connect(func () -> void:
				GemSystem.toggle_lock(_selected_gem_uid)
				_open_gem_workshop_modal()
			)
			bot_op.add_child(lb)

			var rf_b: Button = _make_btn(I18n.t("reforge_gem"), Vector2(200.0, 48.0), Color(0.22, 0.46, 0.74), 14)
			rf_b.disabled = is_lck or GameData.stardust < 40
			rf_b.pressed.connect(func () -> void:
				if GemSystem.reforge_gem(_selected_gem_uid):
					AudioManager.play_sfx("upgrade")
					_open_gem_workshop_modal()
			)
			bot_op.add_child(rf_b)

func _open_gacha_result_modal(items: Array[Dictionary]) -> void:
	var vb: VBoxContainer = _create_modal_card("✦ " + I18n.t("gem_workshop"), Vector2(860.0, 460.0), false)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)
	var r_btn_cols: Array[Color] = [
		Color(0.36, 0.24, 0.14),
		Color(0.2, 0.46, 0.74),
		Color(0.22, 0.56, 0.28),
		Color(0.62, 0.42, 0.12),
		Color(0.68, 0.22, 0.18)
	]
	for g in items:
		var r: int = clampi(int(g["rarity"]), 0, 4)
		var t_id: String = str(g["tower"])
		var lbl: Button = _make_btn("[%s] %s — %s" % [
			GemSystem.get_rarity_name(r),
			I18n.pick(GameData.TOWERS[t_id], "name"),
			GemSystem.format_gem_desc(g)
		], Vector2(320.0, 52.0), r_btn_cols[r], 14, _get_tex(str(GameData.TOWERS[t_id]["sprite"])))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(lbl)
	var ok_b: Button = _make_btn(I18n.t("confirm"), Vector2(180.0, 50.0), Color(0.22, 0.58, 0.28))
	ok_b.pressed.connect(_open_gem_workshop_modal)
	vb.add_child(ok_b)

func _open_shrine_modal() -> void:
	var vb: VBoxContainer = _create_modal_card("%s   (◈ %d)" % [I18n.t("shrine_btn"), GameData.souls], Vector2(1080.0, 610.0), true)
	_add_close_header_btn(vb)

	var tabs_hb: HBoxContainer = HBoxContainer.new()
	tabs_hb.add_theme_constant_override("separation", 12)
	vb.add_child(tabs_hb)
	var tab_keys: Array[String] = ["tab_heroes", "tab_talents", "tab_codex", "tab_ach"]
	for ti in range(4):
		var tb: Button = _make_btn(I18n.t(tab_keys[ti]), Vector2(180.0, 48.0), Color(0.22, 0.56, 0.28) if _shrine_tab == ti else Color(0.36, 0.24, 0.14), 15)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t_cap: int = ti
		tb.pressed.connect(func () -> void:
			_shrine_tab = t_cap
			_open_shrine_modal()
		)
		tabs_hb.add_child(tb)

	if _shrine_tab == 0:
		var h_hb: HBoxContainer = HBoxContainer.new()
		h_hb.add_theme_constant_override("separation", 14)
		h_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(h_hb)
		for hid in ["blademaster", "archmage", "shadow_hunter"]:
			var hm: Dictionary = GameData.HEROES[hid]
			var star: int = int(GameData.hero_stars.get(hid, 1))
			var dep: bool = (GameData.selected_hero == hid)
			var p_card: PanelContainer = PanelContainer.new()
			p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_card.add_theme_stylebox_override("panel", _make_parchment_style(dep, 14, 12))
			h_hb.add_child(p_card)

			var hvb: VBoxContainer = VBoxContainer.new()
			hvb.add_theme_constant_override("separation", 8)
			p_card.add_child(hvb)

			var port_center: CenterContainer = CenterContainer.new()
			port_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
			hvb.add_child(port_center)
			var ptex: Texture2D = _get_tex(str(hm["portrait"]))
			if ptex != null:
				var pf: PanelContainer = PanelContainer.new()
				pf.add_theme_stylebox_override("panel", _make_tex_style("res://assets/ui/kr_hero_frame.png", 18, 10, 10))
				pf.add_child(_make_icon_rect(ptex, Vector2(96.0, 96.0)))
				port_center.add_child(pf)

			var nl: Label = Label.new()
			nl.text = "%s\n%s" % [I18n.pick(hm, "name"), "★".repeat(star) + "☆".repeat(maxi(0, 5 - star))]
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.add_theme_font_size_override("font_size", 17)
			nl.add_theme_color_override("font_color", INK_DARK)
			hvb.add_child(nl)

			var rl: Label = Label.new()
			rl.text = "%s\n⚡ %s" % [I18n.pick(hm, "role"), I18n.pick(hm, "ult_name")]
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.add_theme_font_size_override("font_size", 13)
			rl.add_theme_color_override("font_color", INK_MID)
			hvb.add_child(rl)

			var db: Button = _make_btn(I18n.t("deploy_hero" if dep else "select_hero"), Vector2(160.0, 48.0), Color(0.22, 0.56, 0.28) if dep else Color(0.22, 0.46, 0.72))
			var hid_c: String = hid
			db.pressed.connect(func () -> void:
				GameData.selected_hero = hid_c
				GameData.save_data()
				AudioManager.play_hero_voice(hid_c)
				_open_shrine_modal()
			)
			hvb.add_child(db)

			var up_cost: int = 45 * star
			var sb: Button = _make_btn("%s (%d◈)" % [I18n.t("star_up_hero"), up_cost], Vector2(160.0, 48.0), Color(0.62, 0.42, 0.12))
			sb.disabled = star >= 5 or GameData.souls < up_cost
			sb.pressed.connect(func () -> void:
				if GameData.upgrade_hero_star(hid_c):
					AudioManager.play_sfx("upgrade")
					_open_shrine_modal()
			)
			hvb.add_child(sb)
	elif _shrine_tab == 1:
		var t_grid: GridContainer = GridContainer.new()
		t_grid.columns = 2
		t_grid.add_theme_constant_override("h_separation", 14)
		t_grid.add_theme_constant_override("v_separation", 14)
		t_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(t_grid)
		for tm in GameData.TALENTS:
			var tid: String = str(tm["id"])
			var lv: int = GameData.get_talent_level(tid)
			var mx: int = int(tm["max"])
			var cost: int = int(tm["base_cost"]) + lv * int(tm["step_cost"])
			var tc: PanelContainer = PanelContainer.new()
			tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tc.add_theme_stylebox_override("panel", _make_parchment_style(lv >= mx, 14, 12))
			t_grid.add_child(tc)

			var tvb: VBoxContainer = VBoxContainer.new()
			tvb.add_theme_constant_override("separation", 8)
			tc.add_child(tvb)

			var tnl: Label = Label.new()
			tnl.text = "%s   (Lv.%d / %d)" % [I18n.pick(tm, "name"), lv, mx]
			tnl.add_theme_font_size_override("font_size", 17)
			tnl.add_theme_color_override("font_color", INK_DARK)
			tvb.add_child(tnl)

			var tdl: Label = Label.new()
			tdl.text = I18n.pick(tm, "desc")
			tdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tdl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tdl.add_theme_font_size_override("font_size", 14)
			tdl.add_theme_color_override("font_color", INK_MID)
			tvb.add_child(tdl)

			var tb_btn: Button = _make_btn("%s (%d◈)" % [I18n.t("upgrade"), cost], Vector2(180.0, 48.0), Color(0.22, 0.56, 0.28))
			tb_btn.disabled = lv >= mx or GameData.souls < cost
			tb_btn.pressed.connect(func () -> void:
				if GameData.upgrade_talent(tid):
					AudioManager.play_sfx("upgrade")
					_open_shrine_modal()
			)
			tvb.add_child(tb_btn)
	elif _shrine_tab == 2:
		var act_hb: HBoxContainer = HBoxContainer.new()
		vb.add_child(act_hb)
		var spacer: Control = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_hb.add_child(spacer)
		var ca_btn: Button = _make_btn(I18n.t("claim_all"), Vector2(190.0, 48.0), Color(0.62, 0.42, 0.12))
		ca_btn.pressed.connect(func () -> void:
			if GameData.claim_all_codex() > 0:
				AudioManager.play_sfx("coin")
				_open_shrine_modal()
		)
		act_hb.add_child(ca_btn)

		var c_grid: GridContainer = GridContainer.new()
		c_grid.columns = 4
		c_grid.add_theme_constant_override("h_separation", 10)
		c_grid.add_theme_constant_override("v_separation", 10)
		c_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(c_grid)
		for eid in GameData.ENEMIES.keys():
			var em: Dictionary = GameData.ENEMIES[eid]
			var seen: bool = bool(GameData.codex_seen.get(eid, false))
			var clm: bool = bool(GameData.codex_claimed.get(eid, false))
			var st_txt: String = "✓" if clm else ("+15◈ +25★" if seen else "???")
			var m_ico: Texture2D = _get_strip_icon(str(em["sprite"])) if seen else null
			var cb: Button = _make_btn("%s\n%s" % [I18n.pick(em, "name") if seen else "???", st_txt], Vector2(190.0, 76.0), Color(0.22, 0.56, 0.28) if (seen and not clm) else Color(0.36, 0.24, 0.14), 13, m_ico)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.size_flags_vertical = Control.SIZE_EXPAND_FILL
			c_grid.add_child(cb)
	else:
		var a_grid: GridContainer = GridContainer.new()
		a_grid.columns = 2
		a_grid.add_theme_constant_override("h_separation", 12)
		a_grid.add_theme_constant_override("v_separation", 10)
		a_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(a_grid)
		for am in GameData.ACHIEVEMENTS:
			var aid: String = str(am["id"])
			var unl: bool = GameData.is_achievement_unlocked(aid)
			var clm: bool = bool(GameData.ach_claimed.get(aid, false))
			var ab: Button = _make_btn("%s — %s\n+%d◈ +%d🪙 (%s)" % [
				I18n.pick(am, "name"), I18n.pick(am, "desc"),
				int(am["reward_souls"]), int(am["reward_keys"]),
				I18n.t("claimed" if clm else "claim")
			], Vector2(360.0, 82.0), Color(0.22, 0.56, 0.28) if (unl and not clm) else Color(0.36, 0.24, 0.14), 13, _get_tex("res://assets/ui/crest_gold.png"))
			ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ab.size_flags_vertical = Control.SIZE_EXPAND_FILL
			ab.disabled = (not unl) or clm
			ab.pressed.connect(func () -> void:
				if GameData.claim_achievement(aid):
					AudioManager.play_sfx("coin")
					_open_shrine_modal()
			)
			a_grid.add_child(ab)

func _open_patrol_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("patrol_btn"), Vector2(680.0, 380.0), true)
	_add_close_header_btn(vb)

	var desc_l: Label = Label.new()
	desc_l.text = I18n.t("patrol_desc")
	desc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_outlined_label(desc_l, 14, CREAM_TEXT, 3)
	vb.add_child(desc_l)

	var stage_card: PanelContainer = PanelContainer.new()
	stage_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_card.add_theme_stylebox_override("panel", _make_parchment_style(true, 18, 14))
	vb.add_child(stage_card)

	var shb: HBoxContainer = HBoxContainer.new()
	shb.add_theme_constant_override("separation", 18)
	stage_card.add_child(shb)

	var chest_ico: Texture2D = _get_tex("res://assets/ui/chest_open.png")
	if chest_ico != null:
		shb.add_child(_make_icon_rect(chest_ico, Vector2(84.0, 84.0)))

	var mins: int = GameData.get_patrol_elapsed_sec() / 60
	var est_souls: int = 0 if mins < 1 else maxi(4, int(round(float(mins) * 0.45)))
	var est_dust: int = 0 if mins < 1 else maxi(10, int(round(float(mins) * 1.1)))
	var lbl: Label = Label.new()
	lbl.text = "⏳ %d / 720 min\n◈ +%d     ★ +%d" % [mins, est_souls, est_dust]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", INK_DARK)
	shb.add_child(lbl)

	var cb: Button = _make_btn(I18n.t("claim"), Vector2(220.0, 52.0), Color(0.22, 0.58, 0.28))
	cb.disabled = mins < 1
	cb.pressed.connect(func () -> void:
		var r: Dictionary = GameData.claim_patrol_rewards()
		if not r.is_empty():
			AudioManager.play_sfx("coin")
			_show_toast("+%d◈ +%d★" % [int(r["souls"]), int(r["dust"])])
			_clear_modals()
			_rebuild_lobby_ui()
	)
	vb.add_child(cb)

func _open_carnival_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("carnival_btn"), Vector2(980.0, 410.0), true)
	_add_close_header_btn(vb)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)

	var gold_chest_tex: Texture2D = _get_tex("res://assets/ui/chest_gold.png")
	for d in range(1, 8):
		var clm: bool = GameData.carnival_claimed_days.has(d)
		var avail: bool = (d == GameData.carnival_day and not clm)
		var dc: PanelContainer = PanelContainer.new()
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dc.add_theme_stylebox_override("panel", _make_parchment_style(avail, 8, 10))
		hb.add_child(dc)

		var dvb: VBoxContainer = VBoxContainer.new()
		dvb.add_theme_constant_override("separation", 6)
		dc.add_child(dvb)

		var dl: Label = Label.new()
		dl.text = "Day %d" % d
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.add_theme_font_size_override("font_size", 16)
		dl.add_theme_color_override("font_color", INK_RED if avail else INK_DARK)
		dvb.add_child(dl)

		var ic_c: CenterContainer = CenterContainer.new()
		ic_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dvb.add_child(ic_c)
		if gold_chest_tex != null:
			ic_c.add_child(_make_icon_rect(gold_chest_tex, Vector2(52.0, 52.0)))

		var rwl: Label = Label.new()
		rwl.text = "+%d◈\n+%d★\n+%d🪙" % [25 + d * 12, 40 + d * 15, 2 if d == 7 else 1]
		rwl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rwl.add_theme_font_size_override("font_size", 13)
		rwl.add_theme_color_override("font_color", INK_MID)
		dvb.add_child(rwl)

		var db: Button = _make_btn(I18n.t("claimed" if clm else "claim"), Vector2(88.0, 48.0), Color(0.22, 0.56, 0.28) if avail else Color(0.36, 0.24, 0.14), 13)
		db.disabled = not avail
		db.pressed.connect(func () -> void:
			if not GameData.claim_carnival_today().is_empty():
				AudioManager.play_sfx("gacha_legend")
				_open_carnival_modal()
		)
		dvb.add_child(db)

func _open_mutator_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("mutator_btn"), Vector2(780.0, 400.0), true)
	_add_close_header_btn(vb)
	for m in GameData.MUTATORS:
		var mid: String = str(m["id"])
		var on: bool = GameData.active_mutators.has(mid)
		var mb: Button = _make_btn("%s  %s — %s" % ["[✓]" if on else "[  ]", I18n.pick(m, "name"), I18n.pick(m, "desc")], Vector2(640.0, 68.0), Color(0.68, 0.22, 0.18) if on else Color(0.36, 0.24, 0.14), 15)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.pressed.connect(func () -> void:
			if GameData.active_mutators.has(mid):
				GameData.active_mutators.erase(mid)
			else:
				GameData.active_mutators.append(mid)
			GameData.save_data()
			_open_mutator_modal()
		)
		vb.add_child(mb)
