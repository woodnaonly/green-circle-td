extends Control

var lobby_layer: Control
var battle_layer: Control
var modal_layer: Control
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
var hud_boss_bar: Button
var hud_next_wave_btn: Button
var hud_auto_btn: Button
var hud_speed_btn: Button
var hud_hero_btn: Button
var hud_blizzard_btn: Button
var hud_thunder_btn: Button
var hud_aim_banner: Label
var pad_drawer: PanelContainer

var _dragging_skill: String = ""
var _gem_filter_tower: String = "all"
var _selected_gem_uid: int = 0
var _shrine_tab: int = 0

func _ready() -> void:
	I18n.lang_changed.connect(_on_lang_changed)
	_build_root_layers()
	_show_lobby()

func _on_lang_changed(_new_lang: String) -> void:
	GameData.save_data()
	_clear_modals()
	if lobby_layer.visible:
		_rebuild_lobby_ui()
	elif battle_layer.visible:
		_rebuild_battle_hud()
		_refresh_battle_hud()

func _make_style(bg: Color, border: Color, radius: int = 10, bw: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _make_btn(txt: String, min_sz: Vector2 = Vector2(124.0, 50.0), accent: Color = Color(0.22, 0.34, 0.26)) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(maxf(48.0, min_sz.x), maxf(48.0, min_sz.y))
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color(0.96, 0.95, 0.90))
	b.add_theme_stylebox_override("normal", _make_style(accent, accent.lightened(0.32), 9, 2))
	b.add_theme_stylebox_override("hover", _make_style(accent.lightened(0.12), Color(1.0, 0.86, 0.36), 9, 2))
	b.add_theme_stylebox_override("pressed", _make_style(accent.darkened(0.15), Color(1.0, 0.86, 0.36), 9, 2))
	b.add_theme_stylebox_override("disabled", _make_style(Color(0.18, 0.20, 0.22), Color(0.32, 0.34, 0.36), 9, 1))
	return b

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

	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.position = Vector2(-320.0, 68.0)
	toast_label.custom_minimum_size = Vector2(640.0, 42.0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 18)
	toast_label.add_theme_stylebox_override("normal", _make_style(Color(0.08, 0.11, 0.14, 0.92), Color(1.0, 0.84, 0.30), 10, 2))
	toast_label.visible = false
	add_child(toast_label)

func _show_toast(msg: String, col: Color = Color(1.0, 0.92, 0.42)) -> void:
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", col)
	toast_label.visible = true
	var tw: Tween = create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(func() -> void:
		toast_label.visible = false
	)

func _show_lobby() -> void:
	_clear_modals()
	battle_layer.visible = false
	lobby_layer.visible = true
	AudioManager.play_bgm("lobby")
	_rebuild_lobby_ui()

func _rebuild_lobby_ui() -> void:
	for c in lobby_layer.get_children():
		c.queue_free()
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.07, 0.10, 0.12)
	lobby_layer.add_child(bg)

	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.position = Vector2(18.0, 14.0)
	top_bar.size = Vector2(1244.0, 68.0)
	top_bar.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.14, 0.17, 0.96), Color(0.82, 0.68, 0.28), 12, 2))
	lobby_layer.add_child(top_bar)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 14)
	top_bar.add_child(top_hb)

	var title_lbl: Label = Label.new()
	title_lbl.text = "%s  [%s]" % [I18n.t("game_title"), I18n.t("version_tag")]
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(title_lbl)

	var res_lbl: Label = Label.new()
	res_lbl.text = "⚔ %s: %d   |   🔮 %d   ★ %d   🗝 %d   🔑 %d   %s" % [
		I18n.t("cp_label"), GameData.get_combat_power(),
		GameData.souls, GameData.stardust, GameData.silver_keys, GameData.gold_keys,
		I18n.t(GameData.highest_endless_title)
	]
	res_lbl.add_theme_font_size_override("font_size", 15)
	res_lbl.add_theme_color_override("font_color", Color(0.90, 0.95, 0.98))
	top_hb.add_child(res_lbl)

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(104.0, 48.0), Color(0.18, 0.28, 0.40))
	lang_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		I18n.cycle_lang()
	)
	top_hb.add_child(lang_b)

	var cards_hb: HBoxContainer = HBoxContainer.new()
	cards_hb.position = Vector2(18.0, 96.0)
	cards_hb.size = Vector2(1244.0, 356.0)
	cards_hb.add_theme_constant_override("separation", 16)
	lobby_layer.add_child(cards_hb)

	for tier in range(3):
		var cmeta: Dictionary = GameData.CHAPTERS[tier]
		var unlocked: bool = GameData.is_chapter_unlocked(tier)
		var is_sel: bool = (selected_chapter == tier)
		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border_c: Color = Color(1.0, 0.84, 0.26) if is_sel else Color(0.32, 0.42, 0.46)
		card.add_theme_stylebox_override("panel", _make_style(Color(0.11, 0.16, 0.19, 0.96), border_c, 14, 3 if is_sel else 2))
		cards_hb.add_child(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		card.add_child(vb)

		var cname: Label = Label.new()
		cname.text = I18n.pick(cmeta, "name")
		cname.add_theme_font_size_override("font_size", 20)
		cname.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36) if is_sel else Color(0.88, 0.92, 0.96))
		vb.add_child(cname)

		var cdesc: Label = Label.new()
		cdesc.text = I18n.pick(cmeta, "desc")
		cdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cdesc.custom_minimum_size = Vector2(0.0, 52.0)
		cdesc.add_theme_font_size_override("font_size", 14)
		cdesc.add_theme_color_override("font_color", Color(0.76, 0.84, 0.88))
		vb.add_child(cdesc)

		var stats_l: Label = Label.new()
		var bw: int = int(GameData.best_waves.get(tier, 0))
		stats_l.text = "%s: %d   |   %s: W%d" % [I18n.t("rec_cp"), int(cmeta["rec_cp"]), I18n.t("best_wave"), bw]
		stats_l.add_theme_font_size_override("font_size", 15)
		stats_l.add_theme_color_override("font_color", Color(0.56, 0.94, 0.66))
		vb.add_child(stats_l)

		var spacer: Control = Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(spacer)

		var sel_btn: Button = _make_btn(
			"✓ " + I18n.t("start_campaign") if is_sel else I18n.t("start_campaign"),
			Vector2(180.0, 50.0),
			Color(0.20, 0.46, 0.28) if unlocked else Color(0.22, 0.24, 0.26)
		)
		sel_btn.disabled = not unlocked
		var t_capture: int = tier
		sel_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("click")
			selected_chapter = t_capture
			_enter_battle(t_capture, false, false)
		)
		vb.add_child(sel_btn)

		var cleared: bool = GameData.is_chapter_cleared(tier)
		var end_btn: Button = _make_btn(
			I18n.t("direct_endless") if cleared else I18n.t("direct_endless_locked"),
			Vector2(180.0, 50.0),
			Color(0.52, 0.20, 0.16) if cleared else Color(0.20, 0.22, 0.24)
		)
		end_btn.disabled = not cleared
		end_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("horn")
			selected_chapter = t_capture
			_enter_battle(t_capture, true, false)
		)
		vb.add_child(end_btn)

	var mid_bar: PanelContainer = PanelContainer.new()
	mid_bar.position = Vector2(18.0, 466.0)
	mid_bar.size = Vector2(1244.0, 110.0)
	mid_bar.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.14, 0.18, 0.96), Color(0.42, 0.56, 0.64), 12, 2))
	lobby_layer.add_child(mid_bar)

	var mid_hb: HBoxContainer = HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 14)
	mid_bar.add_child(mid_hb)

	var hmeta: Dictionary = GameData.HEROES[GameData.selected_hero]
	var hero_info: Label = Label.new()
	hero_info.text = "👑 %s (★%d)\n%s" % [
		I18n.pick(hmeta, "name"),
		int(GameData.hero_stars.get(GameData.selected_hero, 1)),
		I18n.pick(hmeta, "role")
	]
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_info.add_theme_font_size_override("font_size", 16)
	mid_hb.add_child(hero_info)

	if GameData.max_ascension_unlocked > 0:
		var asc_txt: String = I18n.t("asc_normal") if GameData.selected_ascension == 0 else I18n.tf("asc_tier_fmt", [GameData.selected_ascension])
		var asc_btn: Button = _make_btn("🔥 " + asc_txt, Vector2(170.0, 52.0), Color(0.44, 0.22, 0.34))
		asc_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("click")
			GameData.selected_ascension = (GameData.selected_ascension + 1) % (GameData.max_ascension_unlocked + 1)
			GameData.save_data()
			_rebuild_lobby_ui()
		)
		mid_hb.add_child(asc_btn)

	var mut_btn: Button = _make_btn("%s (%d)" % [I18n.t("mutator_btn"), GameData.active_mutators.size()], Vector2(160.0, 52.0), Color(0.36, 0.24, 0.42))
	mut_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		_open_mutator_modal()
	)
	mid_hb.add_child(mut_btn)

	var vault_btn: Button = _make_btn("%s (%d/2)" % [I18n.t("goblin_vault"), GameData.vault_tickets], Vector2(186.0, 52.0), Color(0.48, 0.36, 0.12))
	vault_btn.disabled = GameData.vault_tickets <= 0
	vault_btn.pressed.connect(func() -> void:
		if GameData.vault_tickets > 0:
			GameData.vault_tickets -= 1
			GameData.save_data()
			AudioManager.play_sfx("coin")
			_enter_battle(selected_chapter, false, true)
	)
	mid_hb.add_child(vault_btn)

	if GameData.has_battle_checkpoint():
		var res_btn: Button = _make_btn(I18n.t("resume_battle"), Vector2(176.0, 52.0), Color(0.16, 0.44, 0.48))
		res_btn.pressed.connect(func() -> void:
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
	nav_hb.position = Vector2(18.0, 592.0)
	nav_hb.size = Vector2(1244.0, 108.0)
	nav_hb.add_theme_constant_override("separation", 16)
	lobby_layer.add_child(nav_hb)

	var gem_b: Button = _make_btn(I18n.t("gem_workshop"), Vector2(240.0, 74.0), Color(0.20, 0.34, 0.52))
	gem_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gem_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		_open_gem_workshop_modal()
	)
	nav_hb.add_child(gem_b)

	var shrine_b: Button = _make_btn(I18n.t("shrine_btn"), Vector2(240.0, 74.0), Color(0.36, 0.24, 0.48))
	shrine_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shrine_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		_open_shrine_modal()
	)
	nav_hb.add_child(shrine_b)

	var patrol_b: Button = _make_btn(I18n.t("patrol_btn"), Vector2(240.0, 74.0), Color(0.20, 0.42, 0.34))
	patrol_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	patrol_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		_open_patrol_modal()
	)
	nav_hb.add_child(patrol_b)

	var carn_b: Button = _make_btn(I18n.t("carnival_btn"), Vector2(240.0, 74.0), Color(0.48, 0.28, 0.18))
	carn_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carn_b.pressed.connect(func() -> void:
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

	var top_p: PanelContainer = PanelContainer.new()
	top_p.position = Vector2(12.0, 10.0)
	top_p.size = Vector2(1256.0, 56.0)
	top_p.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.11, 0.14, 0.90), Color(0.72, 0.60, 0.26), 10, 2))
	battle_layer.add_child(top_p)

	var thb: HBoxContainer = HBoxContainer.new()
	thb.add_theme_constant_override("separation", 12)
	top_p.add_child(thb)

	hud_wave_lbl = Label.new()
	hud_wave_lbl.add_theme_font_size_override("font_size", 17)
	hud_wave_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	thb.add_child(hud_wave_lbl)

	hud_cap_lbl = Label.new()
	hud_cap_lbl.add_theme_font_size_override("font_size", 16)
	thb.add_child(hud_cap_lbl)

	hud_gold_lbl = Label.new()
	hud_gold_lbl.add_theme_font_size_override("font_size", 16)
	hud_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	thb.add_child(hud_gold_lbl)

	hud_holy_lbl = Label.new()
	hud_holy_lbl.add_theme_font_size_override("font_size", 14)
	thb.add_child(hud_holy_lbl)

	hud_anomaly_lbl = Label.new()
	hud_anomaly_lbl.add_theme_font_size_override("font_size", 14)
	hud_anomaly_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.46))
	hud_anomaly_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thb.add_child(hud_anomaly_lbl)

	hud_combo_lbl = Label.new()
	hud_combo_lbl.add_theme_font_size_override("font_size", 15)
	hud_combo_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	thb.add_child(hud_combo_lbl)

	var dps_b: Button = _make_btn(I18n.t("dps_meter"), Vector2(96.0, 48.0), Color(0.20, 0.30, 0.44))
	dps_b.pressed.connect(func() -> void:
		dps_panel_open = not dps_panel_open
		dps_panel.visible = dps_panel_open
		_refresh_battle_hud()
	)
	thb.add_child(dps_b)

	hud_speed_btn = _make_btn("⏩ 1.0x", Vector2(92.0, 48.0), Color(0.24, 0.34, 0.28))
	hud_speed_btn.pressed.connect(func() -> void:
		if arena.game_speed < 1.4:
			arena.game_speed = 1.5
		elif arena.game_speed < 1.9:
			arena.game_speed = 2.0
		else:
			arena.game_speed = 1.0
		_refresh_battle_hud()
	)
	thb.add_child(hud_speed_btn)

	var menu_b: Button = _make_btn(I18n.t("pause_btn"), Vector2(96.0, 48.0), Color(0.32, 0.26, 0.24))
	menu_b.pressed.connect(_open_pause_modal)
	thb.add_child(menu_b)

	hud_boss_bar = _make_btn("", Vector2(420.0, 48.0), Color(0.46, 0.14, 0.16))
	hud_boss_bar.position = Vector2(430.0, 72.0)
	hud_boss_bar.visible = false
	hud_boss_bar.pressed.connect(func() -> void:
		arena.focus_active_boss()
	)
	battle_layer.add_child(hud_boss_bar)

	hud_aim_banner = Label.new()
	hud_aim_banner.position = Vector2(420.0, 124.0)
	hud_aim_banner.size = Vector2(440.0, 40.0)
	hud_aim_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_aim_banner.text = I18n.t("bullet_time_tip")
	hud_aim_banner.add_theme_font_size_override("font_size", 18)
	hud_aim_banner.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	hud_aim_banner.visible = false
	battle_layer.add_child(hud_aim_banner)

	dps_panel = PanelContainer.new()
	dps_panel.position = Vector2(990.0, 74.0)
	dps_panel.size = Vector2(276.0, 232.0)
	dps_panel.visible = dps_panel_open
	dps_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.11, 0.15, 0.92), Color(0.46, 0.62, 0.78), 10, 2))
	battle_layer.add_child(dps_panel)

	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.position = Vector2(12.0, 650.0)
	bot_hb.size = Vector2(1256.0, 58.0)
	bot_hb.add_theme_constant_override("separation", 10)
	battle_layer.add_child(bot_hb)

	hud_hero_btn = _make_btn("", Vector2(190.0, 54.0), Color(0.44, 0.24, 0.16))
	hud_hero_btn.pressed.connect(func() -> void:
		arena.cast_hero_ultimate()
	)
	bot_hb.add_child(hud_hero_btn)

	hud_blizzard_btn = _make_btn(I18n.t("skill_blizzard"), Vector2(138.0, 54.0), Color(0.16, 0.38, 0.56))
	hud_blizzard_btn.gui_input.connect(func(ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "blizzard")
	)
	bot_hb.add_child(hud_blizzard_btn)

	hud_thunder_btn = _make_btn(I18n.t("skill_thunder"), Vector2(138.0, 54.0), Color(0.46, 0.34, 0.14))
	hud_thunder_btn.gui_input.connect(func(ev: InputEvent) -> void:
		_on_skill_btn_input(ev, "thunder")
	)
	bot_hb.add_child(hud_thunder_btn)

	var q_up: Button = _make_btn(I18n.t("quick_upgrade"), Vector2(132.0, 54.0), Color(0.20, 0.42, 0.28))
	q_up.pressed.connect(func() -> void:
		arena.quick_upgrade_cheapest()
	)
	bot_hb.add_child(q_up)

	var od_btn: Button = _make_btn(I18n.t("soul_overdrive"), Vector2(146.0, 54.0), Color(0.38, 0.20, 0.48))
	od_btn.pressed.connect(func() -> void:
		arena.trigger_soul_overdrive()
	)
	bot_hb.add_child(od_btn)

	var bty_btn: Button = _make_btn(I18n.t("summon_bounty"), Vector2(138.0, 54.0), Color(0.48, 0.28, 0.14))
	bty_btn.pressed.connect(func() -> void:
		if arena.vault_mode:
			arena.settle_vault_now()
		else:
			arena.summon_bounty_boss()
	)
	if arena.vault_mode:
		bty_btn.text = I18n.t("early_settle")
	bot_hb.add_child(bty_btn)

	hud_auto_btn = _make_btn(I18n.t("auto_wave_off"), Vector2(126.0, 54.0), Color(0.22, 0.32, 0.38))
	hud_auto_btn.pressed.connect(func() -> void:
		arena.auto_wave = not arena.auto_wave
		_refresh_battle_hud()
	)
	bot_hb.add_child(hud_auto_btn)

	hud_next_wave_btn = _make_btn(I18n.t("next_wave"), Vector2(150.0, 54.0), Color(0.22, 0.48, 0.24))
	hud_next_wave_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_next_wave_btn.pressed.connect(func() -> void:
		arena.launch_next_wave()
	)
	bot_hb.add_child(hud_next_wave_btn)

	pad_drawer = PanelContainer.new()
	pad_drawer.position = Vector2(20.0, 512.0)
	pad_drawer.size = Vector2(1240.0, 128.0)
	pad_drawer.visible = false
	pad_drawer.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.13, 0.17, 0.96), Color(0.95, 0.80, 0.28), 12, 2))
	battle_layer.add_child(pad_drawer)

func _on_skill_btn_input(ev: InputEvent, skill_id: String) -> void:
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var wpos: Vector2 = get_global_mouse_position() + Vector2(arena.cam_x, 0.0)
				if arena.begin_skill_aim(skill_id, wpos):
					_dragging_skill = skill_id
					hud_aim_banner.visible = true
			elif _dragging_skill == skill_id:
				_dragging_skill = ""
				hud_aim_banner.visible = false
				var drop_pos: Vector2 = get_global_mouse_position()
				if drop_pos.y > 625.0:
					drop_pos = arena.hero["pos"] - Vector2(arena.cam_x, 0.0)
				arena.cast_skill_at(skill_id, drop_pos + Vector2(arena.cam_x, 0.0))
	elif ev is InputEventMouseMotion and _dragging_skill == skill_id:
		arena.update_skill_aim(get_global_mouse_position() + Vector2(arena.cam_x, 0.0))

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
	hud_gold_lbl.text = "🪙 %dG   🔮 %d   🔨 %d" % [arena.gold, arena.run_souls, arena.hammers]
	hud_holy_lbl.text = I18n.t("holy_ready") if arena.holy_grace_ready else I18n.t("holy_used")
	hud_holy_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.85) if arena.holy_grace_ready else Color(0.58, 0.60, 0.64))
	if arena.combo_count >= 15:
		var bonus_p: int = 15 if arena.combo_count >= 50 else (10 if arena.combo_count >= 30 else 5)
		hud_combo_lbl.text = I18n.tf("combo_fmt", [arena.combo_count, bonus_p])
	else:
		hud_combo_lbl.text = ""
	var boss: Dictionary = arena.get_active_boss()
	if not boss.is_empty():
		hud_boss_bar.visible = true
		var bmeta: Dictionary = GameData.ENEMIES[str(boss["id"])]
		var pct: int = int(round(100.0 * float(boss["hp"]) / maxf(1.0, float(boss["max_hp"]))))
		hud_boss_bar.text = "👹 %s  %d%% (%d / %d)" % [I18n.pick(bmeta, "name"), pct, int(boss["hp"]), int(boss["max_hp"])]
	else:
		hud_boss_bar.visible = false
	var hmeta: Dictionary = GameData.HEROES[str(arena.hero["id"])]
	var ucd: float = float(arena.hero["ult_cd"])
	hud_hero_btn.text = "👑 Lv.%d %s %s" % [
		int(arena.hero["lv"]),
		I18n.pick(hmeta, "ult_name"),
		("(%.0fs)" % ucd) if ucd > 0.0 else "⚡"
	]
	var bcd: float = float(arena.skill_cds["blizzard"])
	hud_blizzard_btn.text = "%s%s" % [I18n.t("skill_blizzard"), (" %.0fs" % bcd) if bcd > 0.0 else ""]
	var tcd: float = float(arena.skill_cds["thunder"])
	hud_thunder_btn.text = "%s%s" % [I18n.t("skill_thunder"), (" %.0fs" % tcd) if tcd > 0.0 else ""]

func _refresh_battle_hud() -> void:
	if not battle_layer.visible or hud_speed_btn == null:
		return
	hud_speed_btn.text = "⏩ %.1fx" % arena.game_speed
	hud_auto_btn.text = I18n.t("auto_wave_on") if arena.auto_wave else I18n.t("auto_wave_off")
	if arena.active_anomaly != "":
		hud_anomaly_lbl.text = I18n.t("anom_" + arena.active_anomaly)
	else:
		hud_anomaly_lbl.text = ""
	if dps_panel != null and dps_panel.visible:
		_rebuild_dps_bars()
	if pad_drawer != null and pad_drawer.visible and arena.selected_pad >= 0:
		_rebuild_pad_drawer(arena.selected_pad)

func _rebuild_dps_bars() -> void:
	for c in dps_panel.get_children():
		c.queue_free()
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	dps_panel.add_child(vb)
	var keys: Array[String] = ["archer", "frost", "poison", "cannon", "lightning", "aura", "hero", "skills"]
	var total: float = 1.0
	for k in keys:
		total += float(arena.damage_stats.get(k, 0.0))
	for k in keys:
		var val: float = float(arena.damage_stats.get(k, 0.0))
		var pct: int = int(round(val * 100.0 / total))
		var nm: String = I18n.pick(GameData.TOWERS[k], "name") if GameData.TOWERS.has(k) else (
			"👑 Hero" if k == "hero" else "⚡ Skills"
		)
		var l: Label = Label.new()
		l.text = "%s: %d (%d%%)" % [nm, int(val), pct]
		l.add_theme_font_size_override("font_size", 13)
		vb.add_child(l)

func _on_pad_selected(pad_idx: int) -> void:
	if pad_drawer == null:
		return
	if pad_idx < 0 or pad_idx >= arena.pads.size():
		pad_drawer.visible = false
		return
	pad_drawer.visible = true
	_rebuild_pad_drawer(pad_idx)

func _rebuild_pad_drawer(pad_idx: int) -> void:
	for c in pad_drawer.get_children():
		c.queue_free()
	var p: Dictionary = arena.pads[pad_idx]
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pad_drawer.add_child(vb)

	var info_lbl: Label = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 15)
	info_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	vb.add_child(info_lbl)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)

	var tid: String = str(p["tower_id"])
	if tid == "":
		var tags: String = I18n.t("build_tower")
		if bool(p["vip"]):
			tags += "  " + I18n.t("vip_pad_bonus")
		if bool(p["econ_zone"]):
			tags += "  " + I18n.t("econ_zone_bonus")
		info_lbl.text = tags
		for bt in GameData.TOWER_ORDER:
			var tmeta: Dictionary = GameData.TOWERS[bt]
			var cost: int = int(tmeta["cost"])
			var b: Button = _make_btn("%s (%dG)" % [I18n.pick(tmeta, "name"), cost], Vector2(178.0, 56.0), Color(0.18, 0.34, 0.28))
			b.disabled = arena.gold < cost
			var bt_cap: String = bt
			b.pressed.connect(func() -> void:
				if arena.build_tower(pad_idx, bt_cap):
					_rebuild_pad_drawer(pad_idx)
			)
			hb.add_child(b)
	else:
		var mid: String = str(p["mythic_id"])
		if mid != "":
			var mmeta: Dictionary = GameData.MYTHIC_TOWERS[mid]
			info_lbl.text = "🔥 %s (★%d) — %s" % [I18n.pick(mmeta, "name"), int(p["star_lv"]), I18n.pick(mmeta, "desc")]
		else:
			var tm: Dictionary = GameData.TOWERS[tid]
			info_lbl.text = "%s Lv.%d %s" % [
				I18n.pick(tm, "name"),
				int(p["level"]),
				("(★%d)" % int(p["star_lv"])) if int(p["star_lv"]) > 0 else ""
			]
			if int(p["level"]) < 5:
				var ucost: int = arena.get_upgrade_cost(pad_idx)
				var up_b: Button = _make_btn("%s (%dG)" % [I18n.t("upgrade"), ucost], Vector2(170.0, 56.0), Color(0.20, 0.44, 0.26))
				up_b.disabled = arena.gold < ucost
				up_b.pressed.connect(func() -> void:
					arena.upgrade_tower(pad_idx, false)
					_rebuild_pad_drawer(pad_idx)
				)
				hb.add_child(up_b)
				if arena.hammers > 0:
					var hm_b: Button = _make_btn("%s (%d)" % [I18n.t("hammer_up"), arena.hammers], Vector2(165.0, 56.0), Color(0.46, 0.32, 0.14))
					hm_b.pressed.connect(func() -> void:
						arena.upgrade_tower(pad_idx, true)
						_rebuild_pad_drawer(pad_idx)
					)
					hb.add_child(hm_b)
			var f_cands: Array[Dictionary] = arena.get_fusion_candidates(pad_idx)
			for fc in f_cands:
				var fmid: String = str(fc["mythic_id"])
				var fm: Dictionary = GameData.MYTHIC_TOWERS[fmid]
				var fcost: int = int(fc["cost"])
				var pidx: int = int(fc["partner_idx"])
				var fb: Button = _make_btn("🔥 %s (%dG)" % [I18n.pick(fm, "name"), fcost], Vector2(230.0, 56.0), Color(0.52, 0.24, 0.16))
				fb.disabled = arena.gold < fcost
				fb.pressed.connect(func() -> void:
					arena.fuse_mythic(pad_idx, pidx, fmid)
					_rebuild_pad_drawer(pad_idx)
				)
				hb.add_child(fb)

		if arena.can_star_break(pad_idx):
			var scost: int = arena.star_break_cost(pad_idx)
			var sb_btn: Button = _make_btn("%s +1 (%dG)" % [I18n.t("star_break"), scost], Vector2(200.0, 56.0), Color(0.44, 0.26, 0.52))
			sb_btn.disabled = arena.gold < scost
			sb_btn.pressed.connect(func() -> void:
				arena.star_break_tower(pad_idx)
				_rebuild_pad_drawer(pad_idx)
			)
			hb.add_child(sb_btn)

		var refund: int = int(round(float(p["spent"]) * 0.78))
		var is_confirm: bool = (arena.pending_sell_pad == pad_idx)
		var sell_txt: String = "%s (+%dG)" % [I18n.t("confirm_sell" if is_confirm else "sell"), refund]
		var sell_b: Button = _make_btn(sell_txt, Vector2(175.0, 56.0), Color(0.56, 0.16, 0.16) if is_confirm else Color(0.38, 0.20, 0.20))
		sell_b.pressed.connect(func() -> void:
			if arena.sell_tower(pad_idx):
				pad_drawer.visible = false
			else:
				_rebuild_pad_drawer(pad_idx)
		)
		hb.add_child(sell_b)

	var cls_b: Button = _make_btn(I18n.t("close"), Vector2(96.0, 56.0), Color(0.24, 0.26, 0.30))
	cls_b.pressed.connect(func() -> void:
		arena.selected_pad = -1
		pad_drawer.visible = false
	)
	hb.add_child(cls_b)

func _clear_modals() -> void:
	for c in modal_layer.get_children():
		c.queue_free()
	modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _create_modal_card(title_txt: String, card_sz: Vector2 = Vector2(980.0, 560.0)) -> VBoxContainer:
	_clear_modals()
	modal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.06, 0.76)
	modal_layer.add_child(dim)

	var card: PanelContainer = PanelContainer.new()
	card.position = (Vector2(1280.0, 720.0) - card_sz) * 0.5
	card.size = card_sz
	card.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.14, 0.18, 0.98), Color(0.92, 0.76, 0.28), 14, 2))
	modal_layer.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)

	var tl: Label = Label.new()
	tl.text = title_txt
	tl.add_theme_font_size_override("font_size", 22)
	tl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tl)

	return vb

func _add_close_header_btn(vb: VBoxContainer) -> void:
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	var cb: Button = _make_btn(I18n.t("close"), Vector2(104.0, 48.0), Color(0.36, 0.22, 0.22))
	cb.pressed.connect(func() -> void:
		AudioManager.play_sfx("click")
		_clear_modals()
		if lobby_layer.visible:
			_rebuild_lobby_ui()
	)
	hdr.add_child(cb)

func _open_branch_modal(pad_idx: int, tower_id: String) -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("branch_pick_title"), Vector2(760.0, 340.0))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)

	var branches: Array = GameData.TOWERS[tower_id]["branches"]
	for br in branches:
		var bd: Dictionary = br
		var b_btn: Button = _make_btn("%s\n\n%s" % [I18n.pick(bd, "name"), I18n.pick(bd, "desc")], Vector2(340.0, 220.0), Color(0.18, 0.36, 0.32))
		b_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bid: String = str(bd["id"])
		b_btn.pressed.connect(func() -> void:
			arena.choose_branch(pad_idx, bid)
			_clear_modals()
		)
		hb.add_child(b_btn)

func _open_relic_modal(options: Array) -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("relic_pick_title"), Vector2(960.0, 380.0))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)

	for opt in options:
		var rd: Dictionary = opt
		var is_ab: bool = bool(rd.get("abyss", false))
		var col: Color = Color(0.46, 0.18, 0.22) if is_ab else Color(0.20, 0.32, 0.46)
		var rb: Button = _make_btn("%s\n\n%s" % [I18n.pick(rd, "name"), I18n.pick(rd, "desc")], Vector2(280.0, 240.0), col)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rid: String = str(rd["id"])
		rb.pressed.connect(func() -> void:
			arena.apply_relic_choice(rid)
			_clear_modals()
		)
		hb.add_child(rb)

func _open_pause_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("pause_btn"), Vector2(560.0, 400.0))
	_add_close_header_btn(vb)

	var bgm_b: Button = _make_btn("%s: %s" % [I18n.t("bgm_toggle"), "ON" if AudioManager.bgm_enabled else "OFF"], Vector2(240.0, 52.0), Color(0.22, 0.34, 0.44))
	bgm_b.pressed.connect(func() -> void:
		AudioManager.set_bgm_enabled(not AudioManager.bgm_enabled)
		GameData.save_data()
		_open_pause_modal()
	)
	vb.add_child(bgm_b)

	var sfx_b: Button = _make_btn("%s: %s" % [I18n.t("sfx_toggle"), "ON" if AudioManager.sfx_enabled else "OFF"], Vector2(240.0, 52.0), Color(0.22, 0.34, 0.44))
	sfx_b.pressed.connect(func() -> void:
		AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
		GameData.save_data()
		_open_pause_modal()
	)
	vb.add_child(sfx_b)

	var lang_b: Button = _make_btn(I18n.t("lang_btn"), Vector2(240.0, 52.0), Color(0.26, 0.32, 0.46))
	lang_b.pressed.connect(func() -> void:
		I18n.cycle_lang()
	)
	vb.add_child(lang_b)

	var res_b: Button = _make_btn(I18n.t("resume_game"), Vector2(240.0, 54.0), Color(0.20, 0.44, 0.28))
	res_b.pressed.connect(_clear_modals)
	vb.add_child(res_b)

	var exit_b: Button = _make_btn(I18n.t("save_and_exit"), Vector2(240.0, 54.0), Color(0.46, 0.24, 0.20))
	exit_b.pressed.connect(func() -> void:
		if not arena.vault_mode:
			GameData.save_battle_checkpoint(arena.serialize_battle())
		_show_lobby()
	)
	vb.add_child(exit_b)

func _open_settlement_modal(kind: String, summary: Dictionary) -> void:
	var title_key: String = "victory_title"
	if kind == "defeat":
		title_key = "defeat_title"
	elif kind == "endless_over":
		title_key = "endless_settle_title"
	elif kind == "vault_done":
		title_key = "vault_settle_title"
	var vb: VBoxContainer = _create_modal_card(I18n.t(title_key), Vector2(740.0, 420.0))

	var body: Label = Label.new()
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 19)
	var rank_line: String = ""
	if kind == "endless_over":
		rank_line = "[ %s · %s ]\n\n" % [str(summary.get("grade", "A")), I18n.t(str(summary.get("title_key", "rank_a")))]
	body.text = "%sW%d   |   🔮 +%d   ★ +%d   🗝 +%d   🔑 +%d" % [
		rank_line,
		int(summary.get("wave", 0)),
		int(summary.get("souls", 0)),
		int(summary.get("dust", 0)),
		int(summary.get("silver_keys", 0)),
		int(summary.get("gold_keys", 0))
	]
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	vb.add_child(hb)

	if kind == "victory":
		var end_b: Button = _make_btn(I18n.t("enter_endless"), Vector2(240.0, 56.0), Color(0.52, 0.22, 0.16))
		end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_b.pressed.connect(func() -> void:
			_clear_modals()
			arena.continue_endless()
		)
		hb.add_child(end_b)
	elif kind == "defeat":
		var ret_b: Button = _make_btn(I18n.t("retry_battle"), Vector2(220.0, 56.0), Color(0.22, 0.44, 0.28))
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.pressed.connect(func() -> void:
			_enter_battle(arena.chapter_tier, false, false)
		)
		hb.add_child(ret_b)

	var lob_b: Button = _make_btn(I18n.t("back_lobby"), Vector2(220.0, 56.0), Color(0.24, 0.34, 0.48))
	lob_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lob_b.pressed.connect(_show_lobby)
	hb.add_child(lob_b)

func _open_gem_workshop_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("gem_workshop") + "  (★%d  🗝%d  🔑%d)" % [GameData.stardust, GameData.silver_keys, GameData.gold_keys], Vector2(1140.0, 620.0))
	_add_close_header_btn(vb)

	var top_ops: HBoxContainer = HBoxContainer.new()
	top_ops.add_theme_constant_override("separation", 10)
	vb.add_child(top_ops)

	for pi in [0, 1]:
		var pb: Button = _make_btn(I18n.t("preset_a" if pi == 0 else "preset_b"), Vector2(115.0, 48.0), Color(0.22, 0.46, 0.34) if GemSystem.active_preset == pi else Color(0.20, 0.26, 0.32))
		var p_cap: int = pi
		pb.pressed.connect(func() -> void:
			GemSystem.switch_preset(p_cap)
			_open_gem_workshop_modal()
		)
		top_ops.add_child(pb)

	var auto_b: Button = _make_btn(I18n.t("auto_equip"), Vector2(138.0, 48.0), Color(0.20, 0.38, 0.52))
	auto_b.pressed.connect(func() -> void:
		GemSystem.auto_equip_best()
		AudioManager.play_sfx("upgrade")
		_open_gem_workshop_modal()
	)
	top_ops.add_child(auto_b)

	var mrg_b: Button = _make_btn(I18n.t("merge_3"), Vector2(146.0, 48.0), Color(0.36, 0.24, 0.48))
	mrg_b.pressed.connect(func() -> void:
		GemSystem.merge_three_in_one()
		AudioManager.play_sfx("bond")
		_open_gem_workshop_modal()
	)
	top_ops.add_child(mrg_b)

	var sv_b: Button = _make_btn(I18n.t("open_silver"), Vector2(132.0, 48.0), Color(0.28, 0.36, 0.44))
	sv_b.disabled = GameData.silver_keys <= 0
	sv_b.pressed.connect(func() -> void:
		if GameData.silver_keys > 0:
			GameData.silver_keys -= 1
			var res: Array[Dictionary] = GemSystem.open_chest(false, 1)
			AudioManager.play_sfx("chest_open")
			_open_gacha_result_modal(res)
	)
	top_ops.add_child(sv_b)

	var gd_b: Button = _make_btn(I18n.t("open_gold"), Vector2(132.0, 48.0), Color(0.48, 0.34, 0.14))
	gd_b.disabled = GameData.gold_keys <= 0
	gd_b.pressed.connect(func() -> void:
		if GameData.gold_keys > 0:
			GameData.gold_keys -= 1
			var res: Array[Dictionary] = GemSystem.open_chest(true, 1)
			AudioManager.play_sfx("chest_open")
			_open_gacha_result_modal(res)
	)
	top_ops.add_child(gd_b)

	var gd10_b: Button = _make_btn(I18n.t("open_gold_10"), Vector2(142.0, 48.0), Color(0.56, 0.26, 0.14))
	gd10_b.disabled = GameData.gold_keys < 10
	gd10_b.pressed.connect(func() -> void:
		if GameData.gold_keys >= 10:
			GameData.gold_keys -= 10
			var res: Array[Dictionary] = GemSystem.open_chest(true, 10)
			AudioManager.play_sfx("gacha_legend")
			_open_gacha_result_modal(res)
	)
	top_ops.add_child(gd10_b)

	var filter_hb: HBoxContainer = HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 8)
	vb.add_child(filter_hb)

	var filters: Array[String] = ["all", "archer", "frost", "poison", "cannon", "lightning", "aura"]
	for ft in filters:
		var fnm: String = I18n.t("all_filter") if ft == "all" else I18n.pick(GameData.TOWERS[ft], "name")
		var fb: Button = _make_btn(fnm, Vector2(120.0, 48.0), Color(0.26, 0.44, 0.36) if _gem_filter_tower == ft else Color(0.18, 0.22, 0.28))
		var ft_cap: String = ft
		fb.pressed.connect(func() -> void:
			_gem_filter_tower = ft_cap
			_open_gem_workshop_modal()
		)
		filter_hb.add_child(fb)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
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
			" [E]" if eq else "",
			GemSystem.format_gem_desc(g)
		]
		var gb: Button = _make_btn(txt, Vector2(250.0, 68.0), GemSystem.RARITY_COLORS[r].darkened(0.55))
		gb.pressed.connect(func() -> void:
			_selected_gem_uid = uid
			GemSystem.equip_gem(uid, str(g["tower"]))
			_open_gem_workshop_modal()
		)
		grid.add_child(gb)

	if _selected_gem_uid > 0:
		var sel_g: Dictionary = GemSystem.get_gem_by_uid(_selected_gem_uid)
		if not sel_g.is_empty():
			var bot_op: HBoxContainer = HBoxContainer.new()
			bot_op.add_theme_constant_override("separation", 14)
			vb.add_child(bot_op)
			var is_lck: bool = bool(sel_g.get("locked", false))
			var lb: Button = _make_btn("🔓 Unlock" if is_lck else "🔒 Lock", Vector2(150.0, 48.0), Color(0.32, 0.30, 0.22))
			lb.pressed.connect(func() -> void:
				GemSystem.toggle_lock(_selected_gem_uid)
				_open_gem_workshop_modal()
			)
			bot_op.add_child(lb)

			var rf_b: Button = _make_btn(I18n.t("reforge_gem"), Vector2(200.0, 48.0), Color(0.24, 0.38, 0.48))
			rf_b.disabled = is_lck or GameData.stardust < 40
			rf_b.pressed.connect(func() -> void:
				if GemSystem.reforge_gem(_selected_gem_uid):
					AudioManager.play_sfx("upgrade")
					_open_gem_workshop_modal()
			)
			bot_op.add_child(rf_b)

func _open_gacha_result_modal(items: Array[Dictionary]) -> void:
	var vb: VBoxContainer = _create_modal_card("✨ " + I18n.t("gem_workshop"), Vector2(880.0, 480.0))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)
	for g in items:
		var r: int = clampi(int(g["rarity"]), 0, 4)
		var lbl: Button = _make_btn("[%s] %s — %s" % [
			GemSystem.get_rarity_name(r),
			I18n.pick(GameData.TOWERS[str(g["tower"])], "name"),
			GemSystem.format_gem_desc(g)
		], Vector2(390.0, 52.0), GemSystem.RARITY_COLORS[r].darkened(0.52))
		grid.add_child(lbl)
	var ok_b: Button = _make_btn(I18n.t("confirm"), Vector2(180.0, 52.0), Color(0.22, 0.44, 0.28))
	ok_b.pressed.connect(_open_gem_workshop_modal)
	vb.add_child(ok_b)

func _open_shrine_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("shrine_btn") + "  (🔮 %d)" % GameData.souls, Vector2(1060.0, 590.0))
	_add_close_header_btn(vb)

	var tabs_hb: HBoxContainer = HBoxContainer.new()
	tabs_hb.add_theme_constant_override("separation", 12)
	vb.add_child(tabs_hb)
	var tab_keys: Array[String] = ["tab_heroes", "tab_talents", "tab_codex", "tab_ach"]
	for ti in range(4):
		var tb: Button = _make_btn(I18n.t(tab_keys[ti]), Vector2(210.0, 50.0), Color(0.36, 0.26, 0.50) if _shrine_tab == ti else Color(0.18, 0.22, 0.28))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t_cap: int = ti
		tb.pressed.connect(func() -> void:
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
			var p_card: PanelContainer = PanelContainer.new()
			p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_card.add_theme_stylebox_override("panel", _make_style(Color(0.13, 0.17, 0.22), Color(0.62, 0.52, 0.28), 12, 2))
			h_hb.add_child(p_card)
			var hvb: VBoxContainer = VBoxContainer.new()
			hvb.add_theme_constant_override("separation", 10)
			p_card.add_child(hvb)
			var nl: Label = Label.new()
			nl.text = "%s (★%d)\n%s" % [I18n.pick(hm, "name"), star, I18n.pick(hm, "role")]
			nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			hvb.add_child(nl)
			var dep: bool = (GameData.selected_hero == hid)
			var db: Button = _make_btn(I18n.t("deploy_hero" if dep else "select_hero"), Vector2(180.0, 50.0), Color(0.20, 0.46, 0.28) if dep else Color(0.22, 0.32, 0.44))
			var hid_c: String = hid
			db.pressed.connect(func() -> void:
				GameData.selected_hero = hid_c
				GameData.save_data()
				AudioManager.play_hero_voice(hid_c)
				_open_shrine_modal()
			)
			hvb.add_child(db)
			var up_cost: int = 45 * star
			var sb: Button = _make_btn("%s (%d🔮)" % [I18n.t("star_up_hero"), up_cost], Vector2(180.0, 50.0), Color(0.46, 0.30, 0.16))
			sb.disabled = star >= 5 or GameData.souls < up_cost
			sb.pressed.connect(func() -> void:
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
		vb.add_child(t_grid)
		for tm in GameData.TALENTS:
			var tid: String = str(tm["id"])
			var lv: int = GameData.get_talent_level(tid)
			var mx: int = int(tm["max"])
			var cost: int = int(tm["base_cost"]) + lv * int(tm["step_cost"])
			var tb_btn: Button = _make_btn("%s (Lv.%d/%d)\n%s — %d🔮" % [I18n.pick(tm, "name"), lv, mx, I18n.pick(tm, "desc"), cost], Vector2(460.0, 100.0), Color(0.22, 0.34, 0.42))
			tb_btn.disabled = lv >= mx or GameData.souls < cost
			tb_btn.pressed.connect(func() -> void:
				if GameData.upgrade_talent(tid):
					AudioManager.play_sfx("upgrade")
					_open_shrine_modal()
			)
			t_grid.add_child(tb_btn)
	elif _shrine_tab == 2:
		var ca_btn: Button = _make_btn(I18n.t("claim_all"), Vector2(200.0, 50.0), Color(0.48, 0.32, 0.14))
		ca_btn.pressed.connect(func() -> void:
			if GameData.claim_all_codex() > 0:
				AudioManager.play_sfx("coin")
				_open_shrine_modal()
		)
		vb.add_child(ca_btn)
		var c_grid: GridContainer = GridContainer.new()
		c_grid.columns = 4
		c_grid.add_theme_constant_override("h_separation", 10)
		c_grid.add_theme_constant_override("v_separation", 10)
		vb.add_child(c_grid)
		for eid in GameData.ENEMIES.keys():
			var em: Dictionary = GameData.ENEMIES[eid]
			var seen: bool = bool(GameData.codex_seen.get(eid, false))
			var clm: bool = bool(GameData.codex_claimed.get(eid, false))
			var st_txt: String = "✓" if clm else ("🎁+15🔮" if seen else "???")
			var cb: Button = _make_btn("%s\n%s" % [I18n.pick(em, "name") if seen else "???", st_txt], Vector2(235.0, 74.0), Color(0.20, 0.32, 0.36) if seen else Color(0.16, 0.18, 0.20))
			c_grid.add_child(cb)
	else:
		var a_grid: GridContainer = GridContainer.new()
		a_grid.columns = 2
		a_grid.add_theme_constant_override("h_separation", 12)
		a_grid.add_theme_constant_override("v_separation", 12)
		vb.add_child(a_grid)
		for am in GameData.ACHIEVEMENTS:
			var aid: String = str(am["id"])
			var unl: bool = GameData.is_achievement_unlocked(aid)
			var clm: bool = bool(GameData.ach_claimed.get(aid, false))
			var ab: Button = _make_btn("%s — %s\n+%d🔮 +%d🔑 (%s)" % [
				I18n.pick(am, "name"), I18n.pick(am, "desc"),
				int(am["reward_souls"]), int(am["reward_keys"]),
				I18n.t("claimed" if clm else "claim")
			], Vector2(470.0, 88.0), Color(0.24, 0.44, 0.28) if (unl and not clm) else Color(0.20, 0.24, 0.28))
			ab.disabled = (not unl) or clm
			ab.pressed.connect(func() -> void:
				if GameData.claim_achievement(aid):
					AudioManager.play_sfx("coin")
					_open_shrine_modal()
			)
			a_grid.add_child(ab)

func _open_patrol_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("patrol_btn"), Vector2(680.0, 340.0))
	_add_close_header_btn(vb)
	var mins: int = GameData.get_patrol_elapsed_sec() / 60
	var lbl: Label = Label.new()
	lbl.text = "⏳ %d min  (Max 720 min)" % mins
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(lbl)
	var cb: Button = _make_btn(I18n.t("claim"), Vector2(240.0, 56.0), Color(0.22, 0.46, 0.28))
	cb.disabled = mins < 1
	cb.pressed.connect(func() -> void:
		var r: Dictionary = GameData.claim_patrol_rewards()
		if not r.is_empty():
			AudioManager.play_sfx("coin")
			_show_toast("+%d🔮 +%d★" % [int(r["souls"]), int(r["dust"])])
			_clear_modals()
			_rebuild_lobby_ui()
	)
	vb.add_child(cb)

func _open_carnival_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("carnival_btn"), Vector2(920.0, 380.0))
	_add_close_header_btn(vb)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(hb)
	for d in range(1, 8):
		var clm: bool = GameData.carnival_claimed_days.has(d)
		var avail: bool = (d == GameData.carnival_day and not clm)
		var db: Button = _make_btn("Day %d\n+%d🔮\n+%d🔑\n%s" % [
			d, 25 + d * 12, 2 if d == 7 else 1,
			I18n.t("claimed" if clm else "claim")
		], Vector2(112.0, 190.0), Color(0.48, 0.30, 0.16) if avail else Color(0.20, 0.24, 0.28))
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.disabled = not avail
		db.pressed.connect(func() -> void:
			if not GameData.claim_carnival_today().is_empty():
				AudioManager.play_sfx("gacha_legend")
				_open_carnival_modal()
		)
		hb.add_child(db)

func _open_mutator_modal() -> void:
	var vb: VBoxContainer = _create_modal_card(I18n.t("mutator_btn"), Vector2(780.0, 400.0))
	_add_close_header_btn(vb)
	for m in GameData.MUTATORS:
		var mid: String = str(m["id"])
		var on: bool = GameData.active_mutators.has(mid)
		var mb: Button = _make_btn("%s %s — %s" % ["[✓]" if on else "[ ]", I18n.pick(m, "name"), I18n.pick(m, "desc")], Vector2(680.0, 68.0), Color(0.42, 0.22, 0.34) if on else Color(0.20, 0.24, 0.30))
		mb.pressed.connect(func() -> void:
			if GameData.active_mutators.has(mid):
				GameData.active_mutators.erase(mid)
			else:
				GameData.active_mutators.append(mid)
			GameData.save_data()
			_open_mutator_modal()
		)
		vb.add_child(mb)
