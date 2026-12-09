extends Control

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
var hud_gold_lbl: Label
var hud_holy_lbl: Label
var hud_anomaly_lbl: Label
var hud_combo_lbl: Label
var hud_boss_wrap: Control
var hud_boss_prog: ProgressBar
var hud_boss_btn: Button
var hud_bounty_btn: Button
var hud_next_wave_btn: Button
var hud_auto_btn: Button
var hud_auto_combat_btn: Button
var hud_speed_btn: Button
var hud_zoom_btn: Button
var hud_hero_btn: Button
var hud_blizzard_btn: Button
var hud_thunder_btn: Button
var hud_aim_banner: Label

var _dragging_skill: String = ""
var _gem_filter_tower: String = "all"
var _selected_gem_uid: int = 0
var _shrine_tab: int = 0
var _active_pad_dialog_idx: int = -1
var _pad_dialog_gold_lbl: Label = null
var _tex_cache: Dictionary = {}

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
	var left: int = 24
	var right: int = 24
	var top: int = 12
	var bottom: int = 12
	if win_sz.x > 0 and win_sz.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
		var sx: float = vp_sz.x / float(win_sz.x)
		var sy: float = vp_sz.y / float(win_sz.y)
		var cut_l: int = int(round(float(maxi(0, safe_r.position.x)) * sx))
		var cut_r: int = int(round(float(maxi(0, win_sz.x - (safe_r.position.x + safe_r.size.x))) * sx))
		var cut_t: int = int(round(float(maxi(0, safe_r.position.y)) * sy))
		var cut_b: int = int(round(float(maxi(0, win_sz.y - (safe_r.position.y + safe_r.size.y))) * sy))
		left = maxi(24, mini(76, cut_l + 14))
		right = maxi(24, mini(76, cut_r + 14))
		top = maxi(10, mini(36, cut_t + 8))
		bottom = maxi(10, mini(36, cut_b + 8))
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

func _make_btn(txt: String, min_sz: Vector2 = Vector2(116.0, 48.0), accent: Color = Color(0.2, 0.34, 0.26), font_sz: int = 15, icon_tex: Texture2D = null) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(maxf(48.0, min_sz.x), maxf(48.0, min_sz.y))
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(0.96, 0.95, 0.9))
	b.add_theme_color_override("font_disabled_color", Color(0.56, 0.6, 0.64))
	b.add_theme_stylebox_override("normal", _make_style(accent, accent.lightened(0.3), 9, 2, 10, 6))
	b.add_theme_stylebox_override("hover", _make_style(accent.lightened(0.1), Color(1.0, 0.86, 0.36), 9, 2, 10, 6))
	b.add_theme_stylebox_override("pressed", _make_style(accent.darkened(0.15), Color(1.0, 0.86, 0.36), 9, 2, 10, 6))
	b.add_theme_stylebox_override("disabled", _make_style(Color(0.16, 0.19, 0.22), Color(0.3, 0.34, 0.38), 9, 1, 10, 6))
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

func _make_res_chip(icon_path: String, fallback_sym: String, val_txt: String, col: Color) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	var tex: Texture2D = _get_tex(icon_path)
	if tex != null:
		hb.add_child(_make_icon_rect(tex, Vector2(22.0, 22.0)))
	elif fallback_sym != "":
		var sl: Label = Label.new()
		sl.text = fallback_sym
		sl.add_theme_font_size_override("font_size", 15)
		sl.add_theme_color_override("font_color", col)
		hb.add_child(sl)
	var vl: Label = Label.new()
	vl.text = val_txt
	vl.add_theme_font_size_override("font_size", 15)
	vl.add_theme_color_override("font_color", col)
	hb.add_child(vl)
	return hb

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
	toast_box.offset_top = 66.0
	toast_box.offset_bottom = 116.0
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.visible = false
	add_child(toast_box)

	toast_label = Label.new()
	toast_label.custom_minimum_size = Vector2(520.0, 42.0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 17)
	toast_label.add_theme_stylebox_override("normal", _make_style(Color(0.07, 0.1, 0.14, 0.94), Color(1.0, 0.84, 0.3), 10, 2, 18, 6))
	toast_box.add_child(toast_label)

func _show_toast(msg: String, col: Color = Color(1.0, 0.92, 0.42)) -> void:
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", col)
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

	var bg_dim: ColorRect = ColorRect.new()
	bg_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_dim.color = Color(0.05, 0.08, 0.11, 0.86)
	lobby_layer.add_child(bg_dim)

	var root_mc: MarginContainer = MarginContainer.new()
	root_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_safe_margin_container(root_mc)
	lobby_layer.add_child(root_mc)

	var main_vb: VBoxContainer = VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 12)
	root_mc.add_child(main_vb)


	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.custom_minimum_size = Vector2(0.0, 62.0)
	top_bar.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.13, 0.17, 0.96), Color(0.84, 0.68, 0.28), 12, 2, 14, 8))
	main_vb.add_child(top_bar)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	top_bar.add_child(top_hb)

	var crest_tex: Texture2D = _get_tex("res://assets/ui/crest_gold.png")
	if crest_tex != null:
		top_hb.add_child(_make_icon_rect(crest_tex, Vector2(38.0, 38.0)))

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(title_vb)

	var title_lbl: Label = Label.new()
	title_lbl.text = I18n.t("game_title")
	title_lbl.add_theme_font_size_override("font_size", 19)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	title_vb.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "%s  ·  %s" % [I18n.t("version_tag"), I18n.t(GameData.highest_endless_title)]
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 0.94))
	title_vb.add_child(sub_lbl)

	top_hb.add_child(_make_res_chip("", "⚔", "%s %d" % [I18n.t("cp_label"), GameData.get_combat_power()], Color(0.58, 0.95, 0.72)))
	top_hb.add_child(_make_res_chip("res://assets/sprites/loot/loot_rune.png", "◈", str(GameData.souls), Color(0.76, 0.7, 1.0)))
	top_hb.add_child(_make_res_chip("", "★", str(GameData.stardust), Color(1.0, 0.86, 0.38)))
	top_hb.add_child(_make_res_chip("res://assets/ui/chest_silver.png", "🗝", str(GameData.silver_keys), Color(0.84, 0.9, 0.96)))
	top_hb.add_child(_make_res_chip("res://assets/ui/chest_gold.png", "★", str(GameData.gold_keys), Color(1.0, 0.8, 0.28)))

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(98.0, 48.0), Color(0.18, 0.28, 0.42), 14)
	lang_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		I18n.cycle_lang()
	)
	top_hb.add_child(lang_b)


	var cards_hb: HBoxContainer = HBoxContainer.new()
	cards_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_hb.add_theme_constant_override("separation", 16)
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
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var border_c: Color = Color(1.0, 0.84, 0.26) if is_sel else Color(0.3, 0.42, 0.48)
		card.add_theme_stylebox_override("panel", _make_style(Color(0.1, 0.15, 0.19, 0.96), border_c, 14, 3 if is_sel else 2, 14, 12))
		cards_hb.add_child(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		card.add_child(vb)

		var banner: PanelContainer = PanelContainer.new()
		banner.custom_minimum_size = Vector2(0.0, 68.0)
		banner.clip_contents = true
		banner.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.12), border_c.darkened(0.25), 10, 1, 0, 0))
		vb.add_child(banner)

		var b_layer: Control = Control.new()
		b_layer.custom_minimum_size = Vector2(0.0, 68.0)
		banner.add_child(b_layer)

		var b_tex: TextureRect = TextureRect.new()
		b_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_tex.texture = _get_tex(biome_tiles[tier])
		b_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		b_tex.stretch_mode = TextureRect.STRETCH_TILE
		b_layer.add_child(b_tex)

		var b_shade: ColorRect = ColorRect.new()
		b_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_shade.color = Color(0.04, 0.06, 0.09, 0.48)
		b_layer.add_child(b_shade)

		var b_hb: HBoxContainer = HBoxContainer.new()
		b_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		b_hb.offset_left = 12.0
		b_hb.offset_right = -12.0
		b_hb.add_theme_constant_override("separation", 10)
		b_layer.add_child(b_hb)

		var cname: Label = Label.new()
		cname.text = I18n.pick(cmeta, "name")
		cname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cname.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cname.add_theme_font_size_override("font_size", 18)
		cname.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4) if is_sel else Color(0.94, 0.96, 0.98))
		b_hb.add_child(cname)

		var boss_ico: Texture2D = _get_strip_icon(chapter_boss_icons[tier])
		if boss_ico != null:
			b_hb.add_child(_make_icon_rect(boss_ico, Vector2(54.0, 54.0)))

		var cdesc: Label = Label.new()
		cdesc.text = I18n.pick(cmeta, "desc")
		cdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cdesc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cdesc.add_theme_font_size_override("font_size", 13)
		cdesc.add_theme_color_override("font_color", Color(0.78, 0.85, 0.9))
		vb.add_child(cdesc)

		var stats_l: Label = Label.new()
		var bw: int = int(GameData.best_waves.get(tier, 0))
		stats_l.text = "%s: %d   ·   %s: W%d" % [I18n.t("rec_cp"), int(cmeta["rec_cp"]), I18n.t("best_wave"), bw]
		stats_l.add_theme_font_size_override("font_size", 14)
		stats_l.add_theme_color_override("font_color", Color(0.56, 0.94, 0.68))
		vb.add_child(stats_l)

		var sel_btn: Button = _make_btn(
			("✓ " if is_sel else "") + I18n.t("start_campaign"),
			Vector2(140.0, 48.0),
			Color(0.18, 0.46, 0.28) if unlocked else Color(0.2, 0.22, 0.25)
		)
		sel_btn.disabled = not unlocked
		var t_capture: int = tier
		sel_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			selected_chapter = t_capture
			_enter_battle(t_capture, false, false)
		)
		vb.add_child(sel_btn)

		var cleared: bool = GameData.is_chapter_cleared(tier)
		var end_btn: Button = _make_btn(
			I18n.t("direct_endless") if cleared else I18n.t("direct_endless_locked"),
			Vector2(140.0, 48.0),
			Color(0.5, 0.2, 0.16) if cleared else Color(0.18, 0.2, 0.23),
			14
		)
		end_btn.disabled = not cleared
		end_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("horn")
			selected_chapter = t_capture
			_enter_battle(t_capture, true, false)
		)
		vb.add_child(end_btn)


	var mid_bar: PanelContainer = PanelContainer.new()
	mid_bar.custom_minimum_size = Vector2(0.0, 76.0)
	mid_bar.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.14, 0.18, 0.96), Color(0.4, 0.56, 0.66), 12, 2, 14, 8))
	main_vb.add_child(mid_bar)

	var mid_hb: HBoxContainer = HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 14)
	mid_bar.add_child(mid_hb)

	var hmeta: Dictionary = GameData.HEROES[GameData.selected_hero]
	var h_port: Texture2D = _get_tex(str(hmeta["portrait"]))
	if h_port != null:
		mid_hb.add_child(_make_icon_rect(h_port, Vector2(54.0, 56.0)))

	var h_stars: int = int(GameData.hero_stars.get(GameData.selected_hero, 1))
	var hero_info: Label = Label.new()
	hero_info.text = "%s  %s\n%s" % [
		I18n.pick(hmeta, "name"),
		"★".repeat(h_stars),
		I18n.pick(hmeta, "role")
	]
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hero_info.add_theme_font_size_override("font_size", 15)
	hero_info.add_theme_color_override("font_color", Color(0.95, 0.94, 0.88))
	mid_hb.add_child(hero_info)

	if GameData.max_ascension_unlocked > 0:
		var asc_txt: String = I18n.t("asc_normal") if GameData.selected_ascension == 0 else I18n.tf("asc_tier_fmt", [GameData.selected_ascension, GameData.selected_ascension * 18])
		var asc_btn: Button = _make_btn("❂ " + asc_txt, Vector2(186.0, 50.0), Color(0.44, 0.22, 0.34))
		asc_btn.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			GameData.selected_ascension = (GameData.selected_ascension + 1) % (GameData.max_ascension_unlocked + 1)
			GameData.save_data()
			_rebuild_lobby_ui()
		)
		mid_hb.add_child(asc_btn)

	var mut_btn: Button = _make_btn("%s (%d)" % [I18n.t("mutator_btn"), GameData.active_mutators.size()], Vector2(154.0, 50.0), Color(0.34, 0.22, 0.42))
	mut_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_mutator_modal()
	)
	mid_hb.add_child(mut_btn)

	var vault_btn: Button = _make_btn("%s (%d/2)" % [I18n.t("goblin_vault"), GameData.vault_tickets], Vector2(176.0, 50.0), Color(0.48, 0.34, 0.12), 15, _get_tex("res://assets/sprites/loot/loot_gold.png"))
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
		var res_btn: Button = _make_btn(I18n.t("resume_battle"), Vector2(162.0, 50.0), Color(0.16, 0.44, 0.48))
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


	var nav_hb: HBoxContainer = HBoxContainer.new()
	nav_hb.custom_minimum_size = Vector2(0.0, 64.0)
	nav_hb.add_theme_constant_override("separation", 16)
	main_vb.add_child(nav_hb)

	var gem_b: Button = _make_btn(I18n.t("gem_workshop"), Vector2(180.0, 62.0), Color(0.18, 0.34, 0.52), 16, _get_tex("res://assets/ui/chest_gold.png"))
	gem_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gem_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_gem_workshop_modal()
	)
	nav_hb.add_child(gem_b)

	var shrine_b: Button = _make_btn(I18n.t("shrine_btn"), Vector2(180.0, 62.0), Color(0.36, 0.24, 0.48), 16, _get_tex("res://assets/ui/crest_gold.png"))
	shrine_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shrine_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_shrine_modal()
	)
	nav_hb.add_child(shrine_b)

	var patrol_b: Button = _make_btn(I18n.t("patrol_btn"), Vector2(180.0, 62.0), Color(0.18, 0.42, 0.34), 16, _get_tex("res://assets/sprites/loot/loot_rune.png"))
	patrol_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	patrol_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_open_patrol_modal()
	)
	nav_hb.add_child(patrol_b)

	var carn_b: Button = _make_btn(I18n.t("carnival_btn"), Vector2(180.0, 62.0), Color(0.48, 0.28, 0.16), 16, _get_tex("res://assets/ui/chest_open.png"))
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


	var top_mc: MarginContainer = MarginContainer.new()
	top_mc.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_mc.offset_bottom = 64.0
	top_mc.add_theme_constant_override("margin_left", sl)
	top_mc.add_theme_constant_override("margin_right", sr)
	top_mc.add_theme_constant_override("margin_top", 8)
	top_mc.mouse_filter = Control.MOUSE_FILTER_PASS
	battle_layer.add_child(top_mc)

	var top_p: PanelContainer = PanelContainer.new()
	top_p.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.1, 0.14, 0.92), Color(0.76, 0.62, 0.26), 10, 2, 12, 4))
	top_mc.add_child(top_p)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 8)
	top_p.add_child(thb)

	hud_wave_lbl = Label.new()
	hud_wave_lbl.add_theme_font_size_override("font_size", 16)
	hud_wave_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	thb.add_child(hud_wave_lbl)

	hud_cap_lbl = Label.new()
	hud_cap_lbl.add_theme_font_size_override("font_size", 15)
	thb.add_child(hud_cap_lbl)

	hud_gold_lbl = Label.new()
	hud_gold_lbl.add_theme_font_size_override("font_size", 15)
	hud_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.42))
	thb.add_child(hud_gold_lbl)

	hud_holy_lbl = Label.new()
	hud_holy_lbl.add_theme_font_size_override("font_size", 14)
	thb.add_child(hud_holy_lbl)

	hud_anomaly_lbl = Label.new()
	hud_anomaly_lbl.add_theme_font_size_override("font_size", 13)
	hud_anomaly_lbl.add_theme_color_override("font_color", Color(1.0, 0.58, 0.46))
	hud_anomaly_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_anomaly_lbl.clip_text = true
	thb.add_child(hud_anomaly_lbl)

	hud_combo_lbl = Label.new()
	hud_combo_lbl.add_theme_font_size_override("font_size", 14)
	hud_combo_lbl.add_theme_color_override("font_color", Color(1.0, 0.76, 0.26))
	thb.add_child(hud_combo_lbl)

	var z_box: HBoxContainer = HBoxContainer.new()
	z_box.add_theme_constant_override("separation", 4)
	thb.add_child(z_box)

	var z_out_b: Button = _make_btn("－", Vector2(48.0, 48.0), Color(0.18, 0.28, 0.36), 16)
	z_out_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		arena.step_zoom(-0.18)
		_refresh_live_counters()
	)
	z_box.add_child(z_out_b)

	hud_zoom_btn = _make_btn("🔍 88%", Vector2(84.0, 48.0), Color(0.2, 0.34, 0.44), 13)
	hud_zoom_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -5.0)
		arena.cycle_zoom_preset()
		_refresh_live_counters()
	)
	z_box.add_child(hud_zoom_btn)

	var z_in_b: Button = _make_btn("＋", Vector2(48.0, 48.0), Color(0.18, 0.28, 0.36), 16)
	z_in_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		arena.step_zoom(0.18)
		_refresh_live_counters()
	)
	z_box.add_child(z_in_b)

	var dps_b: Button = _make_btn(I18n.t("dps_meter"), Vector2(84.0, 48.0), Color(0.18, 0.3, 0.44), 14)
	dps_b.pressed.connect(func () -> void:
		dps_panel_open = not dps_panel_open
		dps_panel.visible = dps_panel_open
		_refresh_battle_hud()
	)
	thb.add_child(dps_b)

	hud_speed_btn = _make_btn("⏩ 1.0x", Vector2(88.0, 48.0), Color(0.22, 0.34, 0.28), 14)
	hud_speed_btn.pressed.connect(func () -> void:
		if arena.game_speed < 1.4:
			arena.game_speed = 1.5
		elif arena.game_speed < 1.9:
			arena.game_speed = 2.0
		else:
			arena.game_speed = 1.0
		_refresh_battle_hud()
	)
	thb.add_child(hud_speed_btn)

	var menu_b: Button = _make_btn(I18n.t("pause_btn"), Vector2(90.0, 48.0), Color(0.34, 0.24, 0.22), 14)
	menu_b.pressed.connect(_open_pause_modal)
	thb.add_child(menu_b)


	hud_boss_wrap = Control.new()
	hud_boss_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_boss_wrap.offset_left = -220.0
	hud_boss_wrap.offset_right = 220.0
	hud_boss_wrap.offset_top = 68.0
	hud_boss_wrap.offset_bottom = 116.0
	hud_boss_wrap.visible = false
	battle_layer.add_child(hud_boss_wrap)

	hud_boss_prog = ProgressBar.new()
	hud_boss_prog.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_prog.max_value = 100.0
	hud_boss_prog.value = 100.0
	hud_boss_prog.show_percentage = false
	hud_boss_prog.add_theme_stylebox_override("background", _make_style(Color(0.1, 0.06, 0.08, 0.94), Color(0.95, 0.72, 0.26), 9, 2, 0, 0))
	hud_boss_prog.add_theme_stylebox_override("fill", _make_style(Color(0.76, 0.16, 0.18, 0.95), Color(1.0, 0.8, 0.32), 9, 1, 0, 0))
	hud_boss_wrap.add_child(hud_boss_prog)

	hud_boss_btn = Button.new()
	hud_boss_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_boss_btn.flat = true
	hud_boss_btn.add_theme_font_size_override("font_size", 15)
	hud_boss_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	hud_boss_btn.pressed.connect(func () -> void:
		arena.focus_active_boss()
	)
	hud_boss_wrap.add_child(hud_boss_btn)


	hud_aim_banner = Label.new()
	hud_aim_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hud_aim_banner.offset_left = -230.0
	hud_aim_banner.offset_right = 230.0
	hud_aim_banner.offset_top = 122.0
	hud_aim_banner.offset_bottom = 160.0
	hud_aim_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_aim_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_aim_banner.text = I18n.t("bullet_time_tip")
	hud_aim_banner.add_theme_font_size_override("font_size", 17)
	hud_aim_banner.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	hud_aim_banner.add_theme_stylebox_override("normal", _make_style(Color(0.06, 0.12, 0.18, 0.9), Color(0.45, 0.88, 1.0), 8, 1, 10, 4))
	hud_aim_banner.visible = false
	battle_layer.add_child(hud_aim_banner)


	dps_panel = PanelContainer.new()
	dps_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dps_panel.offset_left = -float(sr + 268)
	dps_panel.offset_right = -float(sr)
	dps_panel.offset_top = 70.0
	dps_panel.offset_bottom = 294.0
	dps_panel.visible = dps_panel_open
	dps_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.1, 0.14, 0.93), Color(0.46, 0.62, 0.78), 10, 2, 10, 8))
	battle_layer.add_child(dps_panel)


	var bot_mc: MarginContainer = MarginContainer.new()
	bot_mc.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_mc.offset_top = -66.0
	bot_mc.add_theme_constant_override("margin_left", sl)
	bot_mc.add_theme_constant_override("margin_right", sr)
	bot_mc.add_theme_constant_override("margin_bottom", 8)
	bot_mc.mouse_filter = Control.MOUSE_FILTER_PASS
	battle_layer.add_child(bot_mc)

	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 8)
	bot_mc.add_child(bot_hb)

	var h_port: Texture2D = _get_tex(str(GameData.HEROES[GameData.selected_hero]["portrait"]))
	hud_hero_btn = _make_btn("", Vector2(156.0, 50.0), Color(0.42, 0.24, 0.16), 14, h_port)
	hud_hero_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_hero_btn.pressed.connect(func () -> void:
		arena.cast_hero_ultimate()
	)
	bot_hb.add_child(hud_hero_btn)

	hud_blizzard_btn = _make_btn(I18n.t("skill_blizzard"), Vector2(112.0, 50.0), Color(0.16, 0.38, 0.56), 14)
	hud_blizzard_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_blizzard_btn.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "blizzard")
	)
	bot_hb.add_child(hud_blizzard_btn)

	hud_thunder_btn = _make_btn(I18n.t("skill_thunder"), Vector2(106.0, 50.0), Color(0.46, 0.34, 0.14), 14)
	hud_thunder_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_thunder_btn.gui_input.connect(func (ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "thunder")
	)
	bot_hb.add_child(hud_thunder_btn)

	hud_auto_combat_btn = _make_btn(I18n.t("auto_combat_on"), Vector2(98.0, 50.0), Color(0.16, 0.44, 0.34), 14)
	hud_auto_combat_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_auto_combat_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		arena.auto_combat = not arena.auto_combat
		_show_toast(I18n.t("auto_combat_toast_on" if arena.auto_combat else "auto_combat_toast_off"), Color(0.55, 0.98, 0.72) if arena.auto_combat else Color(0.88, 0.84, 0.72))
		_refresh_battle_hud()
	)
	bot_hb.add_child(hud_auto_combat_btn)

	var q_up: Button = _make_btn(I18n.t("quick_upgrade"), Vector2(108.0, 50.0), Color(0.18, 0.42, 0.28), 14)
	q_up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_up.pressed.connect(func () -> void:
		arena.quick_upgrade_cheapest()
	)
	bot_hb.add_child(q_up)

	var od_btn: Button = _make_btn(I18n.t("soul_overdrive"), Vector2(124.0, 50.0), Color(0.38, 0.2, 0.48), 14)
	od_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	od_btn.pressed.connect(func () -> void:
		arena.trigger_soul_overdrive()
	)
	bot_hb.add_child(od_btn)

	hud_bounty_btn = _make_btn(I18n.t("early_settle" if arena.vault_mode else "summon_bounty"), Vector2(118.0, 50.0), Color(0.48, 0.28, 0.14), 14)
	hud_bounty_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_bounty_btn.pressed.connect(func () -> void:
		if arena.vault_mode:
			arena.settle_vault_now()
		else:
			arena.summon_bounty_boss()
	)
	bot_hb.add_child(hud_bounty_btn)

	hud_auto_btn = _make_btn(I18n.t("auto_wave_off"), Vector2(106.0, 50.0), Color(0.22, 0.32, 0.38), 14)
	hud_auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_auto_btn.pressed.connect(func () -> void:
		arena.auto_wave = not arena.auto_wave
		_refresh_battle_hud()
	)
	bot_hb.add_child(hud_auto_btn)

	hud_next_wave_btn = _make_btn(I18n.t("next_wave"), Vector2(132.0, 50.0), Color(0.2, 0.48, 0.24), 14)
	hud_next_wave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_next_wave_btn.pressed.connect(func () -> void:
		arena.launch_next_wave()
	)
	bot_hb.add_child(hud_next_wave_btn)

func _on_skill_btn_input(ev: InputEvent, skill_id: String) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var wpos: Vector2 = arena.screen_to_world(get_global_mouse_position())
				if arena.begin_skill_aim(skill_id, wpos):
					_dragging_skill = skill_id
					hud_aim_banner.visible = true
			elif _dragging_skill == skill_id:
				_dragging_skill = ""
				hud_aim_banner.visible = false
				var drop_screen: Vector2 = get_global_mouse_position()
				var vp_h: float = get_viewport_rect().size.y
				var cast_wpos: Vector2 = arena.hero["pos"] if drop_screen.y > vp_h - 82.0 else arena.screen_to_world(drop_screen)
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
	var cap: int = arena.get_monster_cap()
	hud_cap_lbl.text = I18n.tf("alive_cap_fmt", [alive, cap])
	hud_cap_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.34) if alive >= int(float(cap) * 0.78) else Color(0.66, 0.96, 0.74))
	if arena.vault_mode:
		hud_gold_lbl.text = "🪙 %dG   ·   %s" % [arena.gold, I18n.tf("vault_score_fmt", [arena.vault_gold_earned])]
	else:
		hud_gold_lbl.text = "🪙 %dG   ◈ %d   ⚒ %d" % [arena.gold, arena.run_souls, arena.hammers]
	if _pad_dialog_gold_lbl != null and is_instance_valid(_pad_dialog_gold_lbl):
		_pad_dialog_gold_lbl.text = "🪙 %dG   ⚒ %d" % [arena.gold, arena.hammers]
	hud_holy_lbl.text = I18n.t("holy_ready") if arena.holy_grace_ready else I18n.t("holy_used")
	hud_holy_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.85) if arena.holy_grace_ready else Color(0.58, 0.6, 0.64))
	if arena.combo_count >= 15:
		var bonus_p: int = 15 if arena.combo_count >= 50 else (10 if arena.combo_count >= 30 else 5)
		hud_combo_lbl.text = I18n.tf("combo_fmt", [arena.combo_count, bonus_p])
	else:
		hud_combo_lbl.text = ""
	var boss: Dictionary = arena.get_active_boss()
	if not boss.is_empty():
		hud_boss_wrap.visible = true
		var bmeta: Dictionary = GameData.ENEMIES[str(boss["id"])]
		var ratio: float = clampf(100.0 * float(boss["hp"]) / maxf(1.0, float(boss["max_hp"])), 0.0, 100.0)
		hud_boss_prog.value = ratio
		hud_boss_btn.text = "♛ %s  %d%% (%d / %d)" % [I18n.pick(bmeta, "name"), int(round(ratio)), int(boss["hp"]), int(boss["max_hp"])]
	else:
		hud_boss_wrap.visible = false
	var hmeta: Dictionary = GameData.HEROES[str(arena.hero["id"])]
	var ucd: float = float(arena.hero["ult_cd"])
	hud_hero_btn.text = "Lv.%d %s %s" % [
		int(arena.hero["lv"]),
		I18n.pick(hmeta, "ult_name"),
		("(%.0fs)" % ucd) if ucd > 0.0 else "⚡"
	]
	var bcd: float = float(arena.skill_cds["blizzard"])
	hud_blizzard_btn.text = "%s%s" % [I18n.t("skill_blizzard"), (" %.0fs" % bcd) if bcd > 0.0 else ""]
	var tcd: float = float(arena.skill_cds["thunder"])
	hud_thunder_btn.text = "%s%s" % [I18n.t("skill_thunder"), (" %.0fs" % tcd) if tcd > 0.0 else ""]

	if hud_zoom_btn != null:
		hud_zoom_btn.text = "🔍 %d%%" % int(round(arena.cam_zoom * 100.0))

	if hud_bounty_btn != null:
		if arena.vault_mode:
			hud_bounty_btn.text = I18n.t("early_settle")
			hud_bounty_btn.disabled = false
		elif arena.bounty_used_this_wave:
			hud_bounty_btn.text = I18n.t("bounty_used_wave")
			hud_bounty_btn.disabled = true
		elif not arena.in_wave:
			hud_bounty_btn.text = I18n.t("bounty_wait_wave")
			hud_bounty_btn.disabled = true
		elif arena.bounty_cd > 0.0:
			hud_bounty_btn.text = "%s (%.0fs)" % [I18n.t("summon_bounty"), arena.bounty_cd]
			hud_bounty_btn.disabled = true
		else:
			hud_bounty_btn.text = I18n.t("summon_bounty")
			hud_bounty_btn.disabled = false

	if arena.vault_mode:
		hud_next_wave_btn.text = I18n.t("next_wave")
		hud_next_wave_btn.disabled = true
	elif arena.in_wave and arena.spawn_queue.size() > 0:
		hud_next_wave_btn.text = I18n.tf("spawning_fmt", [arena.spawn_queue.size()])
		hud_next_wave_btn.disabled = true
	elif arena.in_wave and not arena.enemies.is_empty() and (arena.endless_mode or arena.wave < 30):
		hud_next_wave_btn.text = "%s (%ds)" % [I18n.tf("early_wave_fmt", [25]), maxi(1, int(ceil(arena.wave_overtime)))]
		hud_next_wave_btn.disabled = false
	else:
		hud_next_wave_btn.text = I18n.t("next_wave")
		hud_next_wave_btn.disabled = not arena.can_call_next_wave()

func _refresh_battle_hud() -> void:
	if not battle_layer.visible or hud_speed_btn == null:
		return
	hud_speed_btn.text = "⏩ %.1fx" % arena.game_speed
	if hud_zoom_btn != null:
		hud_zoom_btn.text = "🔍 %d%%" % int(round(arena.cam_zoom * 100.0))
	hud_auto_btn.text = I18n.t("auto_wave_on") if arena.auto_wave else I18n.t("auto_wave_off")
	if hud_auto_combat_btn != null:
		hud_auto_combat_btn.text = I18n.t("auto_combat_on" if arena.auto_combat else "auto_combat_off")
		var ac_col: Color = Color(0.16, 0.46, 0.34) if arena.auto_combat else Color(0.24, 0.28, 0.32)
		hud_auto_combat_btn.add_theme_stylebox_override("normal", _make_style(ac_col, ac_col.lightened(0.32), 9, 2, 10, 6))
	if arena.active_anomaly != "":
		hud_anomaly_lbl.text = I18n.t("anom_" + arena.active_anomaly)
	else:
		hud_anomaly_lbl.text = ""
	if dps_panel != null and dps_panel.visible:
		_rebuild_dps_bars()

func _rebuild_dps_bars() -> void:
	for c in dps_panel.get_children():
		c.queue_free()
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	dps_panel.add_child(vb)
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
			Color(1.0, 0.72, 0.24) if k == "hero" else Color(0.45, 0.88, 1.0)
		)
		var row: Control = Control.new()
		row.custom_minimum_size = Vector2(244.0, 20.0)
		vb.add_child(row)

		var pb: ProgressBar = ProgressBar.new()
		pb.set_anchors_preset(Control.PRESET_FULL_RECT)
		pb.max_value = 100.0
		pb.value = pct
		pb.show_percentage = false
		pb.add_theme_stylebox_override("background", _make_style(Color(0.12, 0.16, 0.2, 0.85), Color(0.24, 0.3, 0.36), 4, 1, 0, 0))
		pb.add_theme_stylebox_override("fill", _make_style(bar_col.darkened(0.32), bar_col, 4, 1, 0, 0))
		row.add_child(pb)

		var l: Label = Label.new()
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.offset_left = 6.0
		l.offset_right = -6.0
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text = "%s  %d (%d%%)" % [nm, int(val), int(round(pct))]
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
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
		title += "   ·   " + I18n.t("vip_pad_bonus")
	elif bool(p["econ_zone"]):
		title += "   ·   " + I18n.t("econ_zone_bonus")
	var vb: VBoxContainer = _create_modal_card(title, Vector2(980.0, 500.0), true)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer

	_pad_dialog_gold_lbl = Label.new()
	_pad_dialog_gold_lbl.text = "🪙 %dG   ⚒ %d" % [arena.gold, arena.hammers]
	_pad_dialog_gold_lbl.add_theme_font_size_override("font_size", 16)
	_pad_dialog_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.42))
	hdr.add_child(_pad_dialog_gold_lbl)

	var cb: Button = _make_btn(I18n.t("close"), Vector2(96.0, 48.0), Color(0.36, 0.22, 0.22), 14)
	cb.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_close_pad_dialog()
	)
	hdr.add_child(cb)

	var tip_l: Label = Label.new()
	tip_l.text = I18n.t("tap_outside_tip")
	tip_l.add_theme_font_size_override("font_size", 13)
	tip_l.add_theme_color_override("font_color", Color(0.7, 0.82, 0.9))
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
		var elem_col: Color = tmeta["color"]
		var syn_txt: String = arena.get_build_synergy_hint(pad_idx, bt)

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var bdr_c: Color = (Color(1.0, 0.86, 0.3) if syn_txt != "" else elem_col.lightened(0.15)) if can_afford else Color(0.26, 0.3, 0.34)
		var bg_c: Color = Color(0.12, 0.18, 0.22, 0.98) if can_afford else Color(0.1, 0.12, 0.15, 0.92)
		card.add_theme_stylebox_override("panel", _make_style(bg_c, bdr_c, 12, 2, 0, 0))
		grid.add_child(card)

		var stack: Control = Control.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(stack)

		var inner_mc: MarginContainer = MarginContainer.new()
		inner_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner_mc.add_theme_constant_override("margin_left", 12)
		inner_mc.add_theme_constant_override("margin_right", 12)
		inner_mc.add_theme_constant_override("margin_top", 10)
		inner_mc.add_theme_constant_override("margin_bottom", 10)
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
			var tr: TextureRect = _make_icon_rect(t_tex, Vector2(64.0, 72.0))
			tr.modulate = Color.WHITE if can_afford else Color(0.55, 0.58, 0.62)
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
		nm_l.add_theme_color_override("font_color", elem_col.lightened(0.28) if can_afford else Color(0.62, 0.66, 0.7))
		top_row.add_child(nm_l)

		var cost_l: Label = Label.new()
		cost_l.text = "🪙 %dG" % cost
		cost_l.add_theme_font_size_override("font_size", 16)
		cost_l.add_theme_color_override("font_color", Color(0.48, 0.98, 0.62) if can_afford else Color(1.0, 0.44, 0.42))
		top_row.add_child(cost_l)

		var role_l: Label = Label.new()
		role_l.text = I18n.t("role_" + bt)
		role_l.add_theme_font_size_override("font_size", 12)
		role_l.add_theme_color_override("font_color", Color(0.8, 0.88, 0.94))
		rvb.add_child(role_l)

		var st_l: Label = Label.new()
		st_l.text = "%s %d  ·  %.2fs  ·  %s %d" % [
			I18n.t("stat_dmg"), int(tmeta["dmg"]),
			float(tmeta["rate"]),
			I18n.t("stat_range"), int(tmeta["range"])
		]
		st_l.add_theme_font_size_override("font_size", 12)
		st_l.add_theme_color_override("font_color", Color(0.68, 0.78, 0.86))
		rvb.add_child(st_l)

		if syn_txt != "":
			var syn_l: Label = Label.new()
			syn_l.text = syn_txt
			syn_l.clip_text = true
			syn_l.add_theme_font_size_override("font_size", 12)
			syn_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
			rvb.add_child(syn_l)

		var hit_btn: Button = Button.new()
		hit_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit_btn.flat = true
		hit_btn.disabled = not can_afford
		hit_btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.92, 0.45, 0.08), Color(1.0, 0.88, 0.34), 12, 2, 0, 0))
		hit_btn.add_theme_stylebox_override("pressed", _make_style(Color(1.0, 0.92, 0.45, 0.16), Color(1.0, 0.88, 0.34), 12, 2, 0, 0))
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
	var elem_col: Color = tmeta["color"]
	var lv: int = int(p["level"])
	var star_lv: int = int(p["star_lv"])

	var hdr_title: String = "%s   %s%s" % [
		I18n.pick(tmeta, "name"),
		"❂ Mythic" if is_mythic else ("Lv.%d / 5" % lv),
		("   ★+%d" % star_lv) if star_lv > 0 else ""
	]
	var vb: VBoxContainer = _create_modal_card(hdr_title, Vector2(920.0, 490.0), true)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer

	_pad_dialog_gold_lbl = Label.new()
	_pad_dialog_gold_lbl.text = "🪙 %dG   ⚒ %d" % [arena.gold, arena.hammers]
	_pad_dialog_gold_lbl.add_theme_font_size_override("font_size", 16)
	_pad_dialog_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.42))
	hdr.add_child(_pad_dialog_gold_lbl)

	var cb: Button = _make_btn(I18n.t("close"), Vector2(96.0, 48.0), Color(0.36, 0.22, 0.22), 14)
	cb.pressed.connect(func () -> void:
		AudioManager.play_sfx("click")
		_close_pad_dialog()
	)
	hdr.add_child(cb)

	var body_hb: HBoxContainer = HBoxContainer.new()
	body_hb.add_theme_constant_override("separation", 16)
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body_hb)


	var left_card: PanelContainer = PanelContainer.new()
	left_card.custom_minimum_size = Vector2(340.0, 0.0)
	left_card.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.16, 0.21), elem_col.darkened(0.15), 12, 2, 14, 12))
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
	role_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	p_meta_vb.add_child(role_lbl)

	if bool(p["vip"]):
		var vip_l: Label = Label.new()
		vip_l.text = I18n.t("vip_pad_bonus")
		vip_l.add_theme_font_size_override("font_size", 12)
		vip_l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
		p_meta_vb.add_child(vip_l)

	if not is_mythic and str(p["branch"]) != "":
		for br in GameData.TOWERS[tid]["branches"]:
			var bd: Dictionary = br
			if str(bd["id"]) == str(p["branch"]):
				var br_l: Label = Label.new()
				br_l.text = "✦ %s: %s" % [I18n.pick(bd, "name"), I18n.pick(bd, "desc")]
				br_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				br_l.add_theme_font_size_override("font_size", 12)
				br_l.add_theme_color_override("font_color", Color(0.56, 0.94, 0.82))
				p_meta_vb.add_child(br_l)

	var st: Dictionary = arena.get_pad_tower_stats(pad_idx)
	var cur_dmg: int = int(round(float(st.get("dmg", 0.0))))
	var nxt_dmg: int = int(round(float(st.get("next_dmg", 0.0))))
	var dmg_str: String = "%d → %d" % [cur_dmg, nxt_dmg] if nxt_dmg > cur_dmg else str(cur_dmg)

	var stats_box: PanelContainer = PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.11, 0.15), Color(0.24, 0.34, 0.42), 9, 1, 10, 8))
	lvb.add_child(stats_box)

	var s_grid: GridContainer = GridContainer.new()
	s_grid.columns = 2
	s_grid.add_theme_constant_override("h_separation", 12)
	s_grid.add_theme_constant_override("v_separation", 6)
	stats_box.add_child(s_grid)

	var stat_rows: Array = [
		[I18n.t("stat_dmg"), dmg_str, Color(0.55, 0.98, 0.66) if nxt_dmg > cur_dmg else Color(0.95, 0.96, 0.98)],
		[I18n.t("stat_rate"), "%.2fs" % float(st.get("rate", 0.5)), Color(0.88, 0.94, 0.98)],
		[I18n.t("stat_range"), "%d" % int(round(float(st.get("range", 220.0)))), Color(0.88, 0.94, 0.98)],
		[I18n.t("stat_dealt"), "%d  (%s %d)" % [int(round(float(st.get("dealt", 0.0)))), I18n.t("stat_kills"), int(st.get("kills", 0))], Color(1.0, 0.86, 0.42)]
	]
	for sr in stat_rows:
		var kl: Label = Label.new()
		kl.text = str(sr[0])
		kl.add_theme_font_size_override("font_size", 13)
		kl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.86))
		s_grid.add_child(kl)

		var vl: Label = Label.new()
		vl.text = str(sr[1])
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.add_theme_font_size_override("font_size", 13)
		vl.add_theme_color_override("font_color", sr[2])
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
		gl.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0))
		lvb.add_child(gl)


	var rvb: VBoxContainer = VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 10)
	body_hb.add_child(rvb)

	if not is_mythic and lv == 4 and str(p["branch"]) == "":
		var b_hdr: Label = Label.new()
		b_hdr.text = "✦ " + I18n.t("branch_pick_title")
		b_hdr.add_theme_font_size_override("font_size", 16)
		b_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
		rvb.add_child(b_hdr)

		var bhb: HBoxContainer = HBoxContainer.new()
		bhb.add_theme_constant_override("separation", 12)
		bhb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rvb.add_child(bhb)

		for br in GameData.TOWERS[tid]["branches"]:
			var bd: Dictionary = br
			var bc: PanelContainer = PanelContainer.new()
			bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bc.add_theme_stylebox_override("panel", _make_style(Color(0.13, 0.2, 0.23), Color(0.46, 0.78, 0.64), 11, 2, 12, 10))
			bhb.add_child(bc)

			var bvb: VBoxContainer = VBoxContainer.new()
			bvb.add_theme_constant_override("separation", 6)
			bc.add_child(bvb)

			var bnl: Label = Label.new()
			bnl.text = I18n.pick(bd, "name")
			bnl.add_theme_font_size_override("font_size", 16)
			bnl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.38))
			bvb.add_child(bnl)

			var bdl: Label = Label.new()
			bdl.text = I18n.pick(bd, "desc")
			bdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bdl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			bdl.add_theme_font_size_override("font_size", 13)
			bdl.add_theme_color_override("font_color", Color(0.84, 0.9, 0.94))
			bvb.add_child(bdl)

			var bid: String = str(bd["id"])
			var pick_b: Button = _make_btn(I18n.t("confirm"), Vector2(120.0, 48.0), Color(0.18, 0.46, 0.3), 14)
			pick_b.pressed.connect(func () -> void:
				arena.choose_branch(pad_idx, bid)
				_open_pad_dialog(pad_idx)
			)
			bvb.add_child(pick_b)
	else:
		if not is_mythic and lv < 5:
			var ucost: int = arena.get_upgrade_cost(pad_idx)
			var up_b: Button = _make_btn(I18n.tf("upgrade_to_fmt", [lv + 1, ucost]), Vector2(240.0, 58.0), Color(0.18, 0.46, 0.28), 17)
			up_b.disabled = arena.gold < ucost
			up_b.pressed.connect(func () -> void:
				if arena.upgrade_tower(pad_idx, false, false):
					_open_pad_dialog(pad_idx)
			)
			rvb.add_child(up_b)

			if arena.hammers > 0:
				var hm_b: Button = _make_btn("%s (%d)" % [I18n.t("hammer_up"), arena.hammers], Vector2(240.0, 50.0), Color(0.48, 0.32, 0.14), 15, _get_tex("res://assets/sprites/loot/loot_hammer.png"))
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
				f_card.add_theme_stylebox_override("panel", _make_style(Color(0.2, 0.13, 0.12), Color(1.0, 0.76, 0.28), 11, 2, 12, 8))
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
				fnl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
				f_info_vb.add_child(fnl)

				var fdl: Label = Label.new()
				fdl.text = I18n.pick(fm, "desc")
				fdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				fdl.add_theme_font_size_override("font_size", 12)
				fdl.add_theme_color_override("font_color", Color(0.88, 0.9, 0.94))
				f_info_vb.add_child(fdl)

				var fb: Button = _make_btn(I18n.t("fuse_mythic"), Vector2(124.0, 50.0), Color(0.56, 0.24, 0.16), 14)
				fb.disabled = arena.gold < fcost
				fb.pressed.connect(func () -> void:
					if arena.fuse_mythic(pad_idx, pidx, fmid):
						_open_pad_dialog(pad_idx)
				)
				fhb.add_child(fb)
		elif not is_mythic:
			var rec_panel: PanelContainer = PanelContainer.new()
			rec_panel.add_theme_stylebox_override("panel", _make_style(Color(0.1, 0.15, 0.19), Color(0.32, 0.46, 0.56), 9, 1, 12, 8))
			rvb.add_child(rec_panel)
			var rec_l: Label = Label.new()
			rec_l.text = (I18n.t("max_lv_ready") + "\n" if lv >= 5 else "") + I18n.tf("recipe_hint_fmt", [str(st.get("partners", ""))])
			rec_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rec_l.add_theme_font_size_override("font_size", 13)
			rec_l.add_theme_color_override("font_color", Color(0.76, 0.88, 0.96))
			rec_panel.add_child(rec_l)

		if arena.can_star_break(pad_idx):
			var scost: int = arena.star_break_cost(pad_idx)
			var sb_btn: Button = _make_btn("%s +1  (%dG)" % [I18n.t("star_break"), scost], Vector2(240.0, 54.0), Color(0.44, 0.26, 0.54), 16)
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
	var prio_b: Button = _make_btn(I18n.tf("target_prio_fmt", [I18n.t("prio_" + cur_prio)]), Vector2(180.0, 48.0), Color(0.2, 0.34, 0.46), 14)
	prio_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prio_b.pressed.connect(func () -> void:
		arena.cycle_tower_prio(pad_idx)
		_open_pad_dialog(pad_idx)
	)
	bot_row.add_child(prio_b)

	var refund: int = int(round(float(p["spent"]) * arena.get_sell_refund_ratio()))
	var is_confirm: bool = (arena.pending_sell_pad == pad_idx)
	var sell_txt: String = "%s (+%dG)" % [I18n.t("confirm_sell" if is_confirm else "sell"), refund]
	var sell_b: Button = _make_btn(sell_txt, Vector2(180.0, 48.0), Color(0.58, 0.16, 0.16) if is_confirm else Color(0.38, 0.2, 0.2), 14)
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
	dim.color = Color(0.02, 0.04, 0.06, 0.74)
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

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(card_sz.x, max_w), minf(card_sz.y, max_h))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.13, 0.18, 0.98), Color(0.92, 0.76, 0.28), 14, 2, 18, 14))
	center.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)

	var tl: Label = Label.new()
	tl.text = title_txt
	tl.add_theme_font_size_override("font_size", 19)
	tl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(tl)

	return vb

func _add_close_header_btn(vb: VBoxContainer) -> void:
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	var cb: Button = _make_btn(I18n.t("close"), Vector2(100.0, 48.0), Color(0.36, 0.22, 0.22), 14)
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
	var vb: VBoxContainer = _create_modal_card(I18n.t("relic_pick_title"), Vector2(960.0, 340.0), false)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)

	for opt in options:
		var rd: Dictionary = opt
		var is_ab: bool = bool(rd.get("abyss", false))
		var bdr: Color = Color(0.95, 0.46, 0.38) if is_ab else Color(0.46, 0.68, 0.9)
		var p_card: PanelContainer = PanelContainer.new()
		p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_card.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.14, 0.2) if is_ab else Color(0.12, 0.17, 0.23), bdr, 12, 2, 14, 12))
		hb.add_child(p_card)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 8)
		p_card.add_child(cvb)

		var nl: Label = Label.new()
		nl.text = I18n.pick(rd, "name")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_font_size_override("font_size", 17)
		nl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42) if is_ab else Color(0.72, 0.92, 1.0))
		cvb.add_child(nl)

		var dl: Label = Label.new()
		dl.text = I18n.pick(rd, "desc")
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dl.add_theme_font_size_override("font_size", 14)
		dl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.95))
		cvb.add_child(dl)

		var rid: String = str(rd["id"])
		var rb: Button = _make_btn(I18n.t("confirm"), Vector2(130.0, 48.0), Color(0.48, 0.2, 0.22) if is_ab else Color(0.2, 0.36, 0.5))
		rb.pressed.connect(func () -> void:
			_clear_modals()
			arena.apply_relic_choice(rid)
		)
		cvb.add_child(rb)

func _open_pause_modal() -> void:
	_active_pad_dialog_idx = -1
	if arena != null:
		arena.battle_paused_by_modal = true
	var vb: VBoxContainer = _create_modal_card(I18n.t("pause_btn"), Vector2(520.0, 410.0), true)
	_add_close_header_btn(vb)

	var bgm_b: Button = _make_btn("%s: %s" % [I18n.t("bgm_toggle"), "ON" if AudioManager.bgm_enabled else "OFF"], Vector2(240.0, 50.0), Color(0.2, 0.34, 0.44))
	bgm_b.pressed.connect(func () -> void:
		AudioManager.set_bgm_enabled(not AudioManager.bgm_enabled)
		GameData.save_data()
		_open_pause_modal()
	)
	vb.add_child(bgm_b)

	var sfx_b: Button = _make_btn("%s: %s" % [I18n.t("sfx_toggle"), "ON" if AudioManager.sfx_enabled else "OFF"], Vector2(240.0, 50.0), Color(0.2, 0.34, 0.44))
	sfx_b.pressed.connect(func () -> void:
		AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
		GameData.save_data()
		_open_pause_modal()
	)
	vb.add_child(sfx_b)

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(240.0, 50.0), Color(0.26, 0.32, 0.46))
	lang_b.pressed.connect(func () -> void:
		I18n.cycle_lang()
		_open_pause_modal()
	)
	vb.add_child(lang_b)

	var res_b: Button = _make_btn(I18n.t("resume_game"), Vector2(240.0, 52.0), Color(0.2, 0.44, 0.28))
	res_b.pressed.connect(func () -> void:
		if arena != null and not arena._relic_modal_open:
			arena.battle_paused_by_modal = false
		_clear_modals()
	)
	vb.add_child(res_b)

	var exit_b: Button = _make_btn(I18n.t("save_and_exit"), Vector2(240.0, 52.0), Color(0.46, 0.24, 0.2))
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
	var vb: VBoxContainer = _create_modal_card(I18n.t(title_key), Vector2(720.0, 410.0), false)

	var body: Label = Label.new()
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 18)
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
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)

	if kind == "victory":
		var end_b: Button = _make_btn(I18n.t("enter_endless"), Vector2(220.0, 52.0), Color(0.52, 0.22, 0.16))
		end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_b.pressed.connect(func () -> void:
			_clear_modals()
			arena.continue_endless()
		)
		hb.add_child(end_b)
	elif kind == "defeat":
		var ret_b: Button = _make_btn(I18n.t("retry_battle"), Vector2(200.0, 52.0), Color(0.22, 0.44, 0.28))
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.pressed.connect(func () -> void:
			_enter_battle(arena.chapter_tier, false, false)
		)
		hb.add_child(ret_b)

	var lob_b: Button = _make_btn(I18n.t("back_lobby"), Vector2(200.0, 52.0), Color(0.24, 0.34, 0.48))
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
	var vb: VBoxContainer = _create_modal_card(hdr_txt, Vector2(1140.0, 636.0), true)
	_add_close_header_btn(vb)

	var top_ops: HBoxContainer = HBoxContainer.new()
	top_ops.add_theme_constant_override("separation", 8)
	vb.add_child(top_ops)

	for pi in [0, 1]:
		var pb: Button = _make_btn(I18n.t("preset_a" if pi == 0 else "preset_b"), Vector2(96.0, 48.0), Color(0.22, 0.46, 0.34) if GemSystem.active_preset == pi else Color(0.2, 0.26, 0.32), 14)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var p_cap: int = pi
		pb.pressed.connect(func () -> void:
			GemSystem.switch_preset(p_cap)
			_open_gem_workshop_modal()
		)
		top_ops.add_child(pb)

	var auto_b: Button = _make_btn(I18n.t("auto_equip"), Vector2(120.0, 48.0), Color(0.2, 0.38, 0.52), 14)
	auto_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_b.pressed.connect(func () -> void:
		GemSystem.auto_equip_best()
		AudioManager.play_sfx("upgrade")
		_open_gem_workshop_modal()
	)
	top_ops.add_child(auto_b)

	var mrg_b: Button = _make_btn(I18n.t("merge_3"), Vector2(124.0, 48.0), Color(0.36, 0.24, 0.48), 14)
	mrg_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrg_b.pressed.connect(func () -> void:
		GemSystem.merge_three_in_one()
		AudioManager.play_sfx("bond")
		_open_gem_workshop_modal()
	)
	top_ops.add_child(mrg_b)

	var sv_b: Button = _make_btn(I18n.t("open_silver"), Vector2(118.0, 48.0), Color(0.28, 0.36, 0.44), 14, _get_tex("res://assets/ui/chest_silver.png"))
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

	var gd_b: Button = _make_btn(I18n.t("open_gold"), Vector2(118.0, 48.0), Color(0.48, 0.34, 0.14), 14, _get_tex("res://assets/ui/chest_gold.png"))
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

	var gd10_b: Button = _make_btn(I18n.t("open_gold_10"), Vector2(124.0, 48.0), Color(0.56, 0.26, 0.14), 14, _get_tex("res://assets/ui/chest_gold.png"))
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
		sp_card.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.17, 0.22), Color(0.32, 0.44, 0.54), 9, 1, 8, 6))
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
		tnl.add_theme_color_override("font_color", Color(0.95, 0.9, 0.65))
		th.add_child(tnl)

		var arr: Array = pd.get(tid, [0, 0])
		for si in range(2):
			var sl_lbl: Label = Label.new()
			sl_lbl.add_theme_font_size_override("font_size", 11)
			sl_lbl.clip_text = true
			if si == 1 and not slot2_ok:
				sl_lbl.text = I18n.t("locked_slot2")
				sl_lbl.add_theme_color_override("font_color", Color(0.5, 0.55, 0.6))
			else:
				var eq_g: Dictionary = GemSystem.get_gem_by_uid(int(arr[si])) if si < arr.size() else {}
				if eq_g.is_empty():
					sl_lbl.text = "· " + I18n.t("empty_slot")
					sl_lbl.add_theme_color_override("font_color", Color(0.56, 0.62, 0.68))
				else:
					var rr: int = clampi(int(eq_g["rarity"]), 0, 4)
					sl_lbl.text = "◆ " + GemSystem.format_gem_desc(eq_g)
					sl_lbl.add_theme_color_override("font_color", GemSystem.RARITY_COLORS[rr].lightened(0.2))
			svb.add_child(sl_lbl)

	var filter_hb: HBoxContainer = HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 8)
	vb.add_child(filter_hb)

	var filters: Array[String] = ["all", "archer", "frost", "poison", "cannon", "lightning", "aura"]
	for ft in filters:
		var fnm: String = I18n.t("all_filter") if ft == "all" else I18n.pick(GameData.TOWERS[ft], "name")
		var fb: Button = _make_btn(fnm, Vector2(100.0, 48.0), Color(0.24, 0.44, 0.36) if _gem_filter_tower == ft else Color(0.16, 0.21, 0.27), 13)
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
		var gb: Button = _make_btn(txt, Vector2(180.0, 62.0), GemSystem.RARITY_COLORS[r].darkened(0.56), 13)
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
			var lb: Button = _make_btn(I18n.t("unlock_btn" if is_lck else "lock_btn"), Vector2(150.0, 48.0), Color(0.32, 0.3, 0.22), 14)
			lb.pressed.connect(func () -> void:
				GemSystem.toggle_lock(_selected_gem_uid)
				_open_gem_workshop_modal()
			)
			bot_op.add_child(lb)

			var rf_b: Button = _make_btn(I18n.t("reforge_gem"), Vector2(200.0, 48.0), Color(0.24, 0.38, 0.48), 14)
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
	for g in items:
		var r: int = clampi(int(g["rarity"]), 0, 4)
		var t_id: String = str(g["tower"])
		var lbl: Button = _make_btn("[%s] %s — %s" % [
			GemSystem.get_rarity_name(r),
			I18n.pick(GameData.TOWERS[t_id], "name"),
			GemSystem.format_gem_desc(g)
		], Vector2(320.0, 52.0), GemSystem.RARITY_COLORS[r].darkened(0.52), 14, _get_tex(str(GameData.TOWERS[t_id]["sprite"])))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(lbl)
	var ok_b: Button = _make_btn(I18n.t("confirm"), Vector2(180.0, 50.0), Color(0.22, 0.44, 0.28))
	ok_b.pressed.connect(_open_gem_workshop_modal)
	vb.add_child(ok_b)

func _open_shrine_modal() -> void:
	var vb: VBoxContainer = _create_modal_card("%s   (◈ %d)" % [I18n.t("shrine_btn"), GameData.souls], Vector2(1080.0, 600.0), true)
	_add_close_header_btn(vb)

	var tabs_hb: HBoxContainer = HBoxContainer.new()
	tabs_hb.add_theme_constant_override("separation", 12)
	vb.add_child(tabs_hb)
	var tab_keys: Array[String] = ["tab_heroes", "tab_talents", "tab_codex", "tab_ach"]
	for ti in range(4):
		var tb: Button = _make_btn(I18n.t(tab_keys[ti]), Vector2(180.0, 48.0), Color(0.36, 0.26, 0.5) if _shrine_tab == ti else Color(0.18, 0.22, 0.28), 15)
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
			p_card.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.17, 0.22), Color(1.0, 0.84, 0.28) if dep else Color(0.42, 0.5, 0.58), 12, 2, 14, 12))
			h_hb.add_child(p_card)

			var hvb: VBoxContainer = VBoxContainer.new()
			hvb.add_theme_constant_override("separation", 8)
			p_card.add_child(hvb)

			var port_center: CenterContainer = CenterContainer.new()
			port_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
			hvb.add_child(port_center)
			var ptex: Texture2D = _get_tex(str(hm["portrait"]))
			if ptex != null:
				port_center.add_child(_make_icon_rect(ptex, Vector2(118.0, 128.0)))

			var nl: Label = Label.new()
			nl.text = "%s\n%s" % [I18n.pick(hm, "name"), "★".repeat(star) + "☆".repeat(maxi(0, 5 - star))]
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.add_theme_font_size_override("font_size", 17)
			nl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.38))
			hvb.add_child(nl)

			var rl: Label = Label.new()
			rl.text = "%s\n⚡ %s" % [I18n.pick(hm, "role"), I18n.pick(hm, "ult_name")]
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.add_theme_font_size_override("font_size", 13)
			rl.add_theme_color_override("font_color", Color(0.8, 0.88, 0.94))
			hvb.add_child(rl)

			var db: Button = _make_btn(I18n.t("deploy_hero" if dep else "select_hero"), Vector2(160.0, 48.0), Color(0.2, 0.46, 0.28) if dep else Color(0.22, 0.32, 0.44))
			var hid_c: String = hid
			db.pressed.connect(func () -> void:
				GameData.selected_hero = hid_c
				GameData.save_data()
				AudioManager.play_hero_voice(hid_c)
				_open_shrine_modal()
			)
			hvb.add_child(db)

			var up_cost: int = 45 * star
			var sb: Button = _make_btn("%s (%d◈)" % [I18n.t("star_up_hero"), up_cost], Vector2(160.0, 48.0), Color(0.46, 0.3, 0.16))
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
			tc.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.17, 0.22), Color(0.4, 0.56, 0.68), 12, 2, 14, 12))
			t_grid.add_child(tc)

			var tvb: VBoxContainer = VBoxContainer.new()
			tvb.add_theme_constant_override("separation", 8)
			tc.add_child(tvb)

			var tnl: Label = Label.new()
			tnl.text = "%s   (Lv.%d / %d)" % [I18n.pick(tm, "name"), lv, mx]
			tnl.add_theme_font_size_override("font_size", 17)
			tnl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
			tvb.add_child(tnl)

			var tdl: Label = Label.new()
			tdl.text = I18n.pick(tm, "desc")
			tdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tdl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			tdl.add_theme_font_size_override("font_size", 14)
			tdl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
			tvb.add_child(tdl)

			var tb_btn: Button = _make_btn("%s (%d◈)" % [I18n.t("upgrade"), cost], Vector2(180.0, 48.0), Color(0.22, 0.42, 0.32))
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
		var ca_btn: Button = _make_btn(I18n.t("claim_all"), Vector2(190.0, 48.0), Color(0.48, 0.32, 0.14))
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
			var cb: Button = _make_btn("%s\n%s" % [I18n.pick(em, "name") if seen else "???", st_txt], Vector2(190.0, 76.0), Color(0.18, 0.32, 0.36) if seen else Color(0.15, 0.17, 0.2), 13, m_ico)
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
			], Vector2(360.0, 82.0), Color(0.22, 0.44, 0.28) if (unl and not clm) else Color(0.18, 0.22, 0.26), 13, _get_tex("res://assets/ui/crest_gold.png"))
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
	var vb: VBoxContainer = _create_modal_card(I18n.t("patrol_btn"), Vector2(680.0, 360.0), true)
	_add_close_header_btn(vb)

	var desc_l: Label = Label.new()
	desc_l.text = I18n.t("patrol_desc")
	desc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_font_size_override("font_size", 14)
	desc_l.add_theme_color_override("font_color", Color(0.78, 0.86, 0.92))
	vb.add_child(desc_l)

	var stage_card: PanelContainer = PanelContainer.new()
	stage_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_card.add_theme_stylebox_override("panel", _make_style(Color(0.12, 0.17, 0.22), Color(0.44, 0.62, 0.54), 12, 2, 16, 12))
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
	lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.42))
	shb.add_child(lbl)

	var cb: Button = _make_btn(I18n.t("claim"), Vector2(220.0, 52.0), Color(0.2, 0.46, 0.28))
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
	var vb: VBoxContainer = _create_modal_card(I18n.t("carnival_btn"), Vector2(980.0, 390.0), true)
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
		var bdr: Color = Color(1.0, 0.84, 0.28) if avail else Color(0.3, 0.36, 0.42)
		dc.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.15, 0.12) if avail else Color(0.12, 0.15, 0.19), bdr, 10, 2 if avail else 1, 8, 10))
		hb.add_child(dc)

		var dvb: VBoxContainer = VBoxContainer.new()
		dvb.add_theme_constant_override("separation", 6)
		dc.add_child(dvb)

		var dl: Label = Label.new()
		dl.text = "Day %d" % d
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.add_theme_font_size_override("font_size", 16)
		dl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36) if avail else Color(0.84, 0.88, 0.92))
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
		rwl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
		dvb.add_child(rwl)

		var db: Button = _make_btn(I18n.t("claimed" if clm else "claim"), Vector2(88.0, 48.0), Color(0.48, 0.3, 0.16) if avail else Color(0.2, 0.24, 0.28), 13)
		db.disabled = not avail
		db.pressed.connect(func () -> void:
			if not GameData.claim_carnival_today().is_empty():
				AudioManager.play_sfx("gacha_legend")
				_open_carnival_modal()
		)
		dvb.add_child(db)

func _open_mutator_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("mutator_btn"), Vector2(780.0, 390.0), true)
	_add_close_header_btn(vb)
	for m in GameData.MUTATORS:
		var mid: String = str(m["id"])
		var on: bool = GameData.active_mutators.has(mid)
		var mb: Button = _make_btn("%s  %s — %s" % ["[✓]" if on else "[  ]", I18n.pick(m, "name"), I18n.pick(m, "desc")], Vector2(640.0, 68.0), Color(0.42, 0.22, 0.34) if on else Color(0.18, 0.24, 0.3), 15)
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
