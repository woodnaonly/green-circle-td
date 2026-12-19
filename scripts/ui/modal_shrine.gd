class_name ModalShrine
extends RefCounted

const UITheme = preload("res://scripts/ui_theme.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")


static func open(host, animate: bool = true) -> void:
	if animate:
		host._codex_scroll_y = 0
		host._honor_scroll_y = 0
	var vb: VBoxContainer = host._create_modal_card(I18n.t("shrine_btn"), Vector2(1140.0, 660.0), true, animate)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	hdr.add_child(host._make_res_chip("res://assets/sprites/loot/loot_rune.png", "◈", str(GameData.souls), Color(0.86, 0.78, 1.0)))
	hdr.add_child(host._make_res_chip("res://assets/ui/kr2_star_full.png", "★", str(GameData.stardust), UITheme.LOOT_TEXT))
	hdr.add_child(host._make_res_chip("res://assets/ui/chest_gold.png", "🗝", str(GameData.gold_keys), Color(1.0, 0.84, 0.34)))
	host._add_close_header_btn(vb)

	var ready_codex: int = 0
	for eid in GameData.ENEMIES.keys():
		if bool(GameData.codex_seen.get(eid, false)) and not bool(GameData.codex_claimed.get(eid, false)):
			ready_codex += 1
	var ready_ach: int = 0
	for am in GameData.ACHIEVEMENTS:
		var aid_chk: String = str(am["id"])
		if GameData.is_achievement_unlocked(aid_chk) and not bool(GameData.ach_claimed.get(aid_chk, false)):
			ready_ach += 1

	var vp_sh: Vector2 = host.get_viewport().get_visible_rect().size
	var compact_sh: bool = _LayoutConstants.is_compact_h(vp_sh) or _LayoutConstants.is_medium(vp_sh)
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

	var narrow_sh_tabs: bool = _LayoutConstants.is_tiny(vp_sh)
	for ti in range(4):
		var t_txt: String = I18n.t(tab_keys[ti])
		if tab_badges[ti] > 0:
			t_txt += " (%d)" % tab_badges[ti]
		var tb_ico: Texture2D = null if narrow_sh_tabs else host._get_tex(tab_icons[ti])
		var tb: Button = host._make_btn(
			t_txt,
			Vector2(0.0, 48.0) if compact_sh else Vector2(180.0, 48.0),
			Color(0.22, 0.56, 0.28) if host._shrine_tab == ti else Color(0.20, 0.22, 0.28),
			UITheme.FS_MIN if compact_sh else UITheme.FS_SMALL,
			tb_ico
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
				hb_dot.add_theme_font_size_override("font_size", 12)
				hb_dot.add_theme_color_override("font_color", Color.WHITE)
				hb_dot.add_theme_stylebox_override("normal", UITheme.make_flat(UITheme.CRIMSON_BG, UITheme.GOLD_RIM, 9, 1, 2, 0))
				tb.add_child(hb_dot)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t_cap: int = ti
		tb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			host._shrine_tab = t_cap
			open(host, false)
		)
		tabs_hb.add_child(tb)

	if host._shrine_tab == 0:
		_build_heroes_tab(host, vb)
	elif host._shrine_tab == 1:
		_build_talents_tab(host, vb)
	elif host._shrine_tab == 2:
		_build_codex_tab(host, vb, ready_codex)
	else:
		_build_honor_tab(host, vb, ready_ach)

	# Persistent Endgame Soul Sink Bar
	var eg_unlocked: bool = GameData.is_endgame_shrine_unlocked()
	var eg_bar: PanelContainer = PanelContainer.new()
	eg_bar.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_WELL if not eg_unlocked else UITheme.OBSIDIAN_PANEL, UITheme.GOLD_MUTED if not eg_unlocked else UITheme.GOLD_RIM, 10, 2, 10 if compact_sh else 14, 5 if compact_sh else 7, 6))
	vb.add_child(eg_bar)

	if not eg_unlocked:
		var tot_tlv: int = GameData.get_total_talent_levels()
		var lock_l: Label = Label.new()
		lock_l.text = I18n.tf("shrine_endgame_locked_fmt", [tot_tlv])
		lock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		lock_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		eg_bar.add_child(lock_l)
	else:
		var eg_hb: HBoxContainer = HBoxContainer.new()
		eg_hb.add_theme_constant_override("separation", 8 if compact_sh else 12)
		eg_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		eg_bar.add_child(eg_hb)

		var eg_title_vb: VBoxContainer = VBoxContainer.new()
		eg_title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		eg_title_vb.add_theme_constant_override("separation", 1)
		eg_title_vb.visible = not compact_sh
		eg_hb.add_child(eg_title_vb)

		var eg_ttl: Label = Label.new()
		eg_ttl.text = "✦ " + I18n.t("shrine_endgame_title")
		host._style_outlined_label(eg_ttl, UITheme.FS_MIN, UITheme.LOOT_TEXT, 2)
		eg_title_vb.add_child(eg_ttl)

		var eg_cp: Label = Label.new()
		eg_cp.text = "%s %d  ·  Lv.%d/%d" % [I18n.t("cp_label"), GameData.get_combat_power(), GameData.paragon_lv, GameData.PARAGON_MAX_LV]
		eg_cp.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		eg_cp.add_theme_color_override("font_color", UITheme.EMERALD_TEXT)
		eg_title_vb.add_child(eg_cp)

		var pg_lv: int = GameData.paragon_lv
		var pg_pct: float = float(pg_lv) * 0.5
		var pg_spd: float = float(pg_lv) * 0.3
		var pg_cdmg: float = float(pg_lv) * 0.5
		var pg_max: bool = pg_lv >= GameData.PARAGON_MAX_LV
		var pg_cost: int = GameData.get_paragon_cost()
		var can_pg: bool = GameData.can_upgrade_paragon()
		var pg_armed: bool = host._is_confirm_armed("paragon_up")
		var pg_txt: String = ""
		if pg_max:
			pg_txt = I18n.tf("paragon_max_fmt", [pg_lv, pg_pct])
		elif pg_armed:
			pg_txt = I18n.tf("confirm_spend_fmt", ["%d◈" % pg_cost])
		elif compact_sh:
			pg_txt = I18n.tf("paragon_btn_short_fmt", [pg_lv, pg_cost])
		else:
			pg_txt = I18n.tf("paragon_btn_fmt", [pg_lv, pg_pct, pg_cost])
		var pg_btn: Button = host._make_btn(pg_txt, Vector2(0.0 if compact_sh else 260.0, 48.0), Color(0.74, 0.18, 0.18) if pg_armed else (Color(0.46, 0.22, 0.68) if can_pg else Color(0.18, 0.20, 0.26)), UITheme.FS_MIN, host._get_tex("res://assets/sprites/loot/loot_rune.png"))
		pg_btn.add_theme_constant_override("icon_max_width", 20 if compact_sh else 24)
		pg_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pg_btn.clip_text = true
		pg_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pg_btn.disabled = not can_pg
		var pg_compound_tip: String = I18n.tf("paragon_compound_tip_fmt", [pg_lv, GameData.PARAGON_MAX_LV, pg_pct, pg_spd, pg_cdmg])
		pg_btn.tooltip_text = pg_compound_tip if (pg_max or can_pg) else ("%s (%d/%d)\n%s" % [I18n.t("not_enough_souls_toast"), GameData.souls, pg_cost, pg_compound_tip])
		pg_btn.pressed.connect(func () -> void:
			if not host._is_confirm_armed("paragon_up"):
				host._arm_confirm("paragon_up", "%d◈" % pg_cost)
				open(host, false)
				return
			host._clear_pending_confirm()
			if GameData.upgrade_paragon():
				AudioManager.play_sfx("bond")
				host._show_toast(I18n.tf("paragon_up_ok_fmt", [GameData.paragon_lv, float(GameData.paragon_lv) * 0.5]), UITheme.ARCANE_TEXT)
				if host.lobby_layer != null and host.lobby_layer.visible:
					host._refresh_lobby_incremental()
				open(host, false)
			else:
				AudioManager.play_sfx("click", -8.0)
				host._show_toast(I18n.t("not_enough_souls_toast"), UITheme.CRIMSON_BG)
		)
		eg_hb.add_child(pg_btn)

		var can_sk: bool = GameData.can_exchange_souls_for_gold_key()
		var sk_armed: bool = host._is_confirm_armed("soul_gold_key")
		var sk_txt: String = ""
		if sk_armed:
			sk_txt = I18n.tf("confirm_spend_fmt", ["%d◈" % GameData.EXCHANGE_SOUL_GOLD_KEY_COST])
		elif compact_sh:
			sk_txt = I18n.tf("soul_gold_key_btn_compact_fmt", [GameData.EXCHANGE_SOUL_GOLD_KEY_COST])
		else:
			sk_txt = I18n.tf("soul_gold_key_btn_fmt", [GameData.EXCHANGE_SOUL_GOLD_KEY_COST])
		var sk_btn: Button = host._make_btn(sk_txt, Vector2(0.0 if compact_sh else 220.0, 48.0), Color(0.74, 0.18, 0.18) if sk_armed else (Color(0.64, 0.44, 0.12) if can_sk else Color(0.18, 0.20, 0.26)), UITheme.FS_MIN, host._get_tex("res://assets/ui/chest_gold.png"))
		sk_btn.add_theme_constant_override("icon_max_width", 20 if compact_sh else 24)
		sk_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sk_btn.clip_text = true
		sk_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sk_btn.disabled = not can_sk
		sk_btn.tooltip_text = I18n.tf("soul_gold_key_btn_fmt", [GameData.EXCHANGE_SOUL_GOLD_KEY_COST]) if can_sk else ("%s (%d/%d)" % [I18n.t("not_enough_souls_toast"), GameData.souls, GameData.EXCHANGE_SOUL_GOLD_KEY_COST])
		sk_btn.pressed.connect(func () -> void:
			if not host._is_confirm_armed("soul_gold_key"):
				host._arm_confirm("soul_gold_key", "%d◈" % GameData.EXCHANGE_SOUL_GOLD_KEY_COST)
				open(host, false)
				return
			host._clear_pending_confirm()
			if GameData.exchange_souls_for_gold_key():
				AudioManager.play_sfx("upgrade")
				host._show_toast(I18n.t("soul_gold_key_ok"), UITheme.LOOT_TEXT)
				if host.lobby_layer != null and host.lobby_layer.visible:
					host._refresh_lobby_incremental()
				open(host, false)
			else:
				AudioManager.play_sfx("click", -8.0)
				host._show_toast(I18n.t("not_enough_souls_toast"), UITheme.CRIMSON_BG)
		)
		eg_hb.add_child(sk_btn)


static func _build_heroes_tab(host, vb: VBoxContainer) -> void:
	var vp_sh: Vector2 = host.get_viewport_rect().size
	var compact_sh: bool = _LayoutConstants.is_medium(vp_sh) or _LayoutConstants.is_compact_h(vp_sh)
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
		var star_mul: float = 1.0 + float(star - 1) * 0.12

		var p_card: PanelContainer = PanelContainer.new()
		p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p_card.add_theme_stylebox_override("panel", host._make_parchment_style(dep, 8 if compact_sh else 14, 6 if compact_sh else 8))
		h_hb.add_child(p_card)

		var hvb: VBoxContainer = VBoxContainer.new()
		hvb.add_theme_constant_override("separation", 4 if compact_sh else 4)
		p_card.add_child(hvb)

		var stage_hb: HBoxContainer = HBoxContainer.new()
		stage_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		stage_hb.add_theme_constant_override("separation", 6 if compact_sh else 10)
		hvb.add_child(stage_hb)

		var frame_box: Control = Control.new()
		var f_dim: float = 72.0 if compact_sh else 96.0
		var f_sc: float = f_dim / 112.0
		frame_box.custom_minimum_size = Vector2(f_dim, f_dim)
		stage_hb.add_child(frame_box)

		var well: ColorRect = ColorRect.new()
		well.position = Vector2(12.0, 12.0) * f_sc
		well.size = Vector2(88.0, 86.0) * f_sc
		well.color = Color(0.11, 0.07, 0.04, 0.96)
		frame_box.add_child(well)

		var ptex: Texture2D = host._get_tex(str(hm["portrait"]))
		if ptex != null:
			var ptr: TextureRect = host._make_icon_rect(ptex, Vector2(86.0, 84.0) * f_sc)
			ptr.position = Vector2(13.0, 13.0) * f_sc
			frame_box.add_child(ptr)

		var ftex: Texture2D = host._get_tex("res://assets/ui/kr_hero_frame.png")
		if ftex != null:
			frame_box.add_child(host._make_icon_rect(ftex, Vector2(f_dim, f_dim)))

		var side_vb: VBoxContainer = VBoxContainer.new()
		side_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		side_vb.add_theme_constant_override("separation", 4)
		stage_hb.add_child(side_vb)

		if dep:
			var seal_tex: Texture2D = host._get_tex("res://assets/ui/kr2_wax_seal_green.png")
			var seal_hb: HBoxContainer = HBoxContainer.new()
			seal_hb.alignment = BoxContainer.ALIGNMENT_CENTER
			seal_hb.add_theme_constant_override("separation", 4)
			side_vb.add_child(seal_hb)
			if seal_tex != null:
				seal_hb.add_child(host._make_icon_rect(seal_tex, Vector2(24.0, 24.0) if compact_sh else Vector2(30.0, 30.0)))
			var dep_l: Label = Label.new()
			dep_l.text = I18n.t("deploy_stamp")
			dep_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			dep_l.add_theme_color_override("font_color", UITheme.EMERALD_TEXT)
			if compact_sh:
				dep_l.clip_text = true
				dep_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			seal_hb.add_child(dep_l)

		var anim_ped: PanelContainer = PanelContainer.new()
		anim_ped.add_theme_stylebox_override("panel", UITheme.make_well(6, 4, UITheme.GOLD_RIM, 10))
		side_vb.add_child(anim_ped)

		var anim_tex: Texture2D = host._get_strip_icon(str(hm["anim"]))
		if anim_tex != null:
			anim_ped.add_child(host._make_icon_rect(anim_tex, Vector2(40.0, 40.0) if compact_sh else Vector2(48.0, 48.0)))

		var stars_c: CenterContainer = CenterContainer.new()
		var act_star_a: int = int(GameData.hero_stars.get(GameData.selected_hero, 1))
		var bench_stars_a: int = 0
		for _bh_k in GameData.HEROES.keys():
			if str(_bh_k) != GameData.selected_hero:
				bench_stars_a += maxi(0, int(GameData.hero_stars.get(_bh_k, 1)) - 1)
		var bench_pct_a: float = minf(12.0, float(bench_stars_a) * 1.5)
		var bench_pct_s: String = ("%.1f" % bench_pct_a) if fmod(bench_pct_a, 1.0) > 0.05 else ("%d" % int(round(bench_pct_a)))
		stars_c.mouse_filter = Control.MOUSE_FILTER_PASS
		stars_c.tooltip_text = I18n.tf("hero_star_aura_tip_fmt", [(act_star_a - 1) * 3, bench_pct_s])
		stars_c.add_child(host._make_star_row(star, 5, 16.0 if compact_sh else 20.0, 3 if compact_sh else 4))
		hvb.add_child(stars_c)

		var nl: Label = Label.new()
		nl.text = I18n.pick(hm, "name")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.mouse_filter = Control.MOUSE_FILTER_PASS
		nl.tooltip_text = nl.text
		nl.add_theme_font_size_override("font_size", UITheme.FS_MIN if _LayoutConstants.is_tiny(vp_sh) else (UITheme.FS_SMALL if compact_sh else UITheme.FS_SUBTITLE))
		nl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		hvb.add_child(nl)

		var role_pill: PanelContainer = PanelContainer.new()
		role_pill.add_theme_stylebox_override("panel", UITheme.make_well(8, 3, UITheme.GOLD_MUTED, 8))
		hvb.add_child(role_pill)

		var rl: Label = Label.new()
		rl.text = I18n.pick(hm, "role")
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.mouse_filter = Control.MOUSE_FILTER_PASS
		rl.tooltip_text = rl.text
		rl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		rl.add_theme_color_override("font_color", UITheme.ARCANE_TEXT)
		role_pill.add_child(rl)

		var scaled_dmg: int = int(round(float(hm["dmg"]) * star_mul))
		var scaled_aps: float = (1.0 / maxf(0.1, float(hm["rate"]))) * (1.0 + float(star - 1) * 0.06)
		var scaled_rng: int = int(round(float(hm["range"]) * (1.0 + float(star - 1) * 0.06)))
		var nxt_dmg: int = int(round(float(hm["dmg"]) * (1.0 + float(star) * 0.12)))
		var nxt_aps: float = (1.0 / maxf(0.1, float(hm["rate"]))) * (1.0 + float(star) * 0.06)
		var nxt_rng: int = int(round(float(hm["range"]) * (1.0 + float(star) * 0.06)))

		var stat_specs: Array = [
			[I18n.t("hero_stat_atk"), ("%d→%d" % [scaled_dmg, nxt_dmg]) if star < 5 else str(scaled_dmg), clampf(float(scaled_dmg) / 115.0 * 100.0, 12.0, 100.0), Color(0.86, 0.28, 0.20)],
			[I18n.t("hero_stat_spd"), ("%.2f→%.2f/s" % [scaled_aps, nxt_aps]) if star < 5 else ("%.2f/s" % scaled_aps), clampf(scaled_aps / 3.2 * 100.0, 12.0, 100.0), Color(0.24, 0.68, 0.34)],
			[I18n.t("hero_stat_rng"), ("%d→%d" % [scaled_rng, nxt_rng]) if star < 5 else str(scaled_rng), clampf(float(scaled_rng) / 310.0 * 100.0, 12.0, 100.0), Color(0.24, 0.56, 0.88)]
		]
		var bars_vb: VBoxContainer = VBoxContainer.new()
		bars_vb.add_theme_constant_override("separation", 3)
		hvb.add_child(bars_vb)

		for sp in stat_specs:
			var s_row: HBoxContainer = HBoxContainer.new()
			s_row.add_theme_constant_override("separation", 6)
			bars_vb.add_child(s_row)

			var skl: Label = Label.new()
			skl.text = str(sp[0])
			skl.custom_minimum_size = Vector2(64.0 if compact_sh else 74.0, 0.0)
			skl.clip_text = true
			skl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			skl.mouse_filter = Control.MOUSE_FILTER_PASS
			skl.tooltip_text = "%s: %s" % [str(sp[0]), str(sp[1])]
			skl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			skl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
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
			pb.add_theme_stylebox_override("background", UITheme.make_well(0, 0, UITheme.GOLD_MUTED, 5))
			pb.add_theme_stylebox_override("fill", UITheme.make_flat(fcol.darkened(0.18), fcol.lightened(0.22), 5, 1, 0, 0))
			b_ctrl.add_child(pb)

			var svl: Label = Label.new()
			svl.set_anchors_preset(Control.PRESET_FULL_RECT)
			svl.offset_right = -6.0
			svl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			svl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			svl.text = str(sp[1])
			host._style_outlined_label(svl, UITheme.FS_MIN, Color.WHITE, 2)
			b_ctrl.add_child(svl)

		var ult_box: PanelContainer = PanelContainer.new()
		ult_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ult_box.add_theme_stylebox_override("panel", UITheme.make_well(10, 4, UITheme.GOLD_MUTED, 8))
		hvb.add_child(ult_box)

		var uvb: VBoxContainer = VBoxContainer.new()
		uvb.add_theme_constant_override("separation", 2)
		ult_box.add_child(uvb)

		var utl: Label = Label.new()
		utl.text = "⚡ " + I18n.pick(hm, "ult_name")
		utl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		utl.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
		uvb.add_child(utl)

		var udl: Label = Label.new()
		udl.text = I18n.t("ult_desc_" + hid)
		udl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		udl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		udl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		uvb.add_child(udl)

		var btn_hb: HBoxContainer = HBoxContainer.new()
		btn_hb.add_theme_constant_override("separation", 5 if compact_sh else 8)
		hvb.add_child(btn_hb)

		var db_lbl_h: String = ("✓" if dep else I18n.t("select_hero")) if _LayoutConstants.is_tiny(vp_sh) else I18n.t("deploy_hero" if dep else "select_hero")
		var db: Button = host._make_btn(
			db_lbl_h,
			Vector2(0.0, 48.0) if compact_sh else Vector2(118.0, 48.0),
			Color(0.22, 0.56, 0.28) if dep else Color(0.22, 0.46, 0.72),
			UITheme.FS_MIN
		)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.tooltip_text = I18n.t("deploy_hero" if dep else "select_hero")
		if compact_sh:
			db.clip_text = true
			db.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var hid_c: String = hid
		db.pressed.connect(func () -> void:
			GameData.selected_hero = hid_c
			GameData.save_data()
			AudioManager.play_hero_voice(hid_c)
			open(host, false)
		)
		btn_hb.add_child(db)

		var up_cost: int = 60 * star
		var can_star_up: bool = star < 5 and GameData.souls >= up_cost
		var sb_txt: String = ""
		if star >= 5:
			sb_txt = I18n.t("hero_max_star")
		elif compact_sh:
			sb_txt = "★ %d◈" % up_cost
		else:
			sb_txt = "%s%s (%d◈)" % ["▲ " if can_star_up else "", I18n.t("star_up_hero"), up_cost]
		var sb: Button = host._make_btn(sb_txt, Vector2(0.0, 48.0) if compact_sh else Vector2(138.0, 48.0), Color(0.24, 0.56, 0.24) if can_star_up else Color(0.62, 0.42, 0.12), UITheme.FS_MIN)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.size_flags_stretch_ratio = 1.3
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
				open(host, false)
		)
		btn_hb.add_child(sb)


static func _build_talents_tab(host, vb: VBoxContainer) -> void:
	var vp: Vector2 = host.get_viewport_rect().size
	var compact_t: bool = _LayoutConstants.is_compact_h(vp) or _LayoutConstants.is_medium(vp)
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
		tc.add_theme_stylebox_override("panel", host._make_parchment_style(is_max, 10 if compact_t else 16, 8 if compact_t else 12))
		t_grid.add_child(tc)

		var thb: HBoxContainer = HBoxContainer.new()
		thb.add_theme_constant_override("separation", 8 if compact_t else 14)
		tc.add_child(thb)

		var left_col: VBoxContainer = VBoxContainer.new()
		left_col.alignment = BoxContainer.ALIGNMENT_CENTER
		left_col.add_theme_constant_override("separation", 4 if compact_t else 6)
		thb.add_child(left_col)

		var med_sz: float = 60.0 if compact_t else 88.0
		var ico_sz: float = 50.0 if compact_t else 76.0
		var med_frame: PanelContainer = PanelContainer.new()
		med_frame.custom_minimum_size = Vector2(med_sz, med_sz)
		med_frame.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.OBSIDIAN_WELL, UITheme.GOLD_RIM, 12 if compact_t else 14, 2, 4 if compact_t else 6, 4 if compact_t else 6))
		left_col.add_child(med_frame)

		var t_tex: Texture2D = host._get_tex(str(talent_icons.get(tid, "")))
		if t_tex == null:
			t_tex = host._get_tex("res://assets/ui/crest_gold.png")
		if t_tex != null:
			var mc: CenterContainer = CenterContainer.new()
			mc.add_child(host._make_icon_rect(t_tex, Vector2(ico_sz, ico_sz)))
			med_frame.add_child(mc)

		var lv_plaque: PanelContainer = PanelContainer.new()
		lv_plaque.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.OBSIDIAN_WELL, UITheme.GOLD_RIM, 7, 1, 6 if compact_t else 8, 2))
		left_col.add_child(lv_plaque)

		var lv_lbl: Label = Label.new()
		lv_lbl.text = "Lv.%d / %d" % [lv, mx]
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		host._style_outlined_label(lv_lbl, UITheme.FS_MIN, UITheme.LOOT_TEXT, 3)
		lv_plaque.add_child(lv_lbl)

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
		tnl.add_theme_font_size_override("font_size", UITheme.FS_SMALL if compact_t else 19)
		tnl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		rvb.add_child(tnl)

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
				pip.add_theme_stylebox_override("panel", UITheme.make_flat(p_fill, Color(1.0, 0.92, 0.50), 4, 1, 0, 0))
			else:
				pip.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.OBSIDIAN_WELL, UITheme.GOLD_MUTED, 4, 1, 0, 0))
			pip_hb.add_child(pip)

		var tdl: Label = Label.new()
		tdl.text = I18n.pick(tm, "desc")
		tdl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tdl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tdl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		tdl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		rvb.add_child(tdl)

		var cur_sum_t: String = ""
		var nxt_sum_t: String = ""
		if tid == "atk_mastery":
			cur_sum_t = "+%.1f%% / +%.1f" % [float(lv) * 3.0, float(lv) * 0.3]
			nxt_sum_t = "+%.1f%% / +%.1f" % [float(lv + 1) * 3.0, float(lv + 1) * 0.3]
		elif tid == "econ_mastery":
			cur_sum_t = "+%dG / +%d%% / +%dG / +%d%%" % [lv * 15, lv * 3, lv * 4, lv * 1]
			nxt_sum_t = "+%dG / +%d%% / +%dG / +%d%%" % [(lv + 1) * 15, (lv + 1) * 3, (lv + 1) * 4, (lv + 1) * 1]
		elif tid == "mythic_mastery":
			cur_sum_t = "+%.1f%% / +%d%%" % [float(lv) * 2.5, lv * 1]
			nxt_sum_t = "+%.1f%% / +%d%%" % [float(lv + 1) * 2.5, (lv + 1) * 1]
		else:
			cur_sum_t = "+%d / +%.1f%%" % [int(round(float(lv) * 1.5)), float(lv) * 1.5]
			nxt_sum_t = "+%d / +%.1f%%" % [int(round(float(lv + 1) * 1.5)), float(lv + 1) * 1.5]
		var t_cum: Label = Label.new()
		t_cum.text = I18n.tf("talent_cumul_max_fmt", [cur_sum_t]) if is_max else I18n.tf("talent_cumul_fmt", [cur_sum_t, nxt_sum_t])
		t_cum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_cum.mouse_filter = Control.MOUSE_FILTER_PASS
		t_cum.tooltip_text = t_cum.text
		t_cum.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		t_cum.add_theme_color_override("font_color", UITheme.EMERALD_TEXT if is_max else UITheme.ICE_TEXT)
		rvb.add_child(t_cum)

		if is_max:
			var max_hb: HBoxContainer = HBoxContainer.new()
			max_hb.alignment = BoxContainer.ALIGNMENT_END
			max_hb.add_child(host._make_wax_seal_stamp(false, I18n.t("talent_maxed"), 34.0 if compact_t else 42.0, UITheme.FS_MIN if compact_t else UITheme.FS_BODY, UITheme.EMERALD_TEXT))
			rvb.add_child(max_hb)
		else:
			var tb_btn: Button = host._make_btn(host._clean_glyphs(I18n.tf("talent_research_fmt", [cost])), Vector2(140.0 if compact_t else 200.0, 48.0), Color(0.22, 0.56, 0.28), UITheme.FS_MIN if compact_t else UITheme.FS_SMALL)
			tb_btn.clip_text = true
			tb_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tb_btn.disabled = GameData.souls < cost
			tb_btn.tooltip_text = I18n.tf("shortfall_souls_fmt", [cost - GameData.souls]) if tb_btn.disabled else tb_btn.text
			var tid_cap: String = tid
			tb_btn.pressed.connect(func () -> void:
				if GameData.upgrade_talent(tid_cap):
					AudioManager.play_sfx("upgrade")
					open(host, false)
			)
			rvb.add_child(tb_btn)


static func _build_codex_tab(host, vb: VBoxContainer, ready_codex: int) -> void:
	if not GameData.ENEMIES.has(host._selected_codex_eid):
		host._selected_codex_eid = "ghoul"

	var split_hb: HBoxContainer = HBoxContainer.new()
	split_hb.add_theme_constant_override("separation", 14)
	split_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(split_hb)

	var vp_cx: Vector2 = host.get_viewport().get_visible_rect().size
	var compact_cx: bool = _LayoutConstants.is_compact_h(vp_cx) or _LayoutConstants.is_medium(vp_cx)
	var c_scroll: ScrollContainer = ScrollContainer.new()
	c_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	c_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c_scroll.size_flags_stretch_ratio = 1.45
	split_hb.add_child(c_scroll)
	c_scroll.get_v_scroll_bar().value_changed.connect(func (v: float) -> void:
		host._codex_scroll_y = int(v)
	)
	if host._codex_scroll_y > 0:
		c_scroll.set_deferred("scroll_vertical", host._codex_scroll_y)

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
		var is_sel: bool = (host._selected_codex_eid == eid)
		var is_boss: bool = bool(em.get("boss", false))

		var tile: PanelContainer = PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(0.0, 92.0 if compact_cx else 112.0)
		tile.add_theme_stylebox_override("panel", host._make_parchment_style(is_sel, 0, 0))
		c_grid.add_child(tile)

		var t_stack: Control = Control.new()
		t_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.add_child(t_stack)

		var t_mc: MarginContainer = MarginContainer.new()
		t_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		t_mc.add_theme_constant_override("margin_left", 6 if compact_cx else 10)
		t_mc.add_theme_constant_override("margin_right", 6 if compact_cx else 10)
		t_mc.add_theme_constant_override("margin_top", 4 if compact_cx else 8)
		t_mc.add_theme_constant_override("margin_bottom", 6 if compact_cx else 10)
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
		cr_lbl.add_theme_font_size_override("font_size", 12 if glyph_s.length() > 1 else UITheme.FS_MIN)
		cr_lbl.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT if is_boss else UITheme.TEXT_SECONDARY)
		top_bar.add_child(cr_lbl)

		var t_sp: Control = Control.new()
		t_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.add_child(t_sp)

		if seen and not clm:
			var rseal: Texture2D = host._get_tex("res://assets/ui/kr2_wax_seal_red.png")
			if rseal != null:
				top_bar.add_child(host._make_icon_rect(rseal, Vector2(20.0, 20.0)))
		elif clm:
			var gseal: Texture2D = host._get_tex("res://assets/ui/kr2_wax_seal_green.png")
			if gseal != null:
				top_bar.add_child(host._make_icon_rect(gseal, Vector2(20.0, 20.0)))

		var sp_center: CenterContainer = CenterContainer.new()
		sp_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvb.add_child(sp_center)

		var m_tex: Texture2D = host._foe_portrait(eid)
		if m_tex != null:
			var m_tr: TextureRect = host._make_icon_rect(m_tex, Vector2(36.0, 36.0) if compact_cx else Vector2(44.0, 44.0))
			if not seen:
				m_tr.modulate = Color(0.12, 0.09, 0.07, 0.92)
			sp_center.add_child(m_tr)

		var m_nm: Label = Label.new()
		m_nm.text = I18n.pick(em, "name") if seen else "???"
		m_nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m_nm.clip_text = true
		m_nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		m_nm.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		m_nm.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT if is_sel else (UITheme.TEXT_PRIMARY if seen else UITheme.TEXT_SECONDARY))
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
		hit.add_theme_stylebox_override("hover", UITheme.make_flat(Color(1.0, 0.9, 0.35, 0.14), Color(0.84, 0.56, 0.12), 10, 2, 0, 0))
		var eid_cap: String = eid
		hit.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			host._selected_codex_eid = eid_cap
			open(host, false)
		)
		t_stack.add_child(hit)

	# RIGHT PAGE: Detailed Bestiary Dossier Scroll
	var dossier: PanelContainer = PanelContainer.new()
	dossier.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dossier.size_flags_stretch_ratio = 1.0
	dossier.add_theme_stylebox_override("panel", host._make_parchment_style(true, 16, 12))
	split_hb.add_child(dossier)

	var dvb: VBoxContainer = VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	dossier.add_child(dvb)

	var sel_em: Dictionary = GameData.ENEMIES[host._selected_codex_eid]
	var sel_seen: bool = bool(GameData.codex_seen.get(host._selected_codex_eid, false))
	var sel_clm: bool = bool(GameData.codex_claimed.get(host._selected_codex_eid, false))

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
	vig.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.14, 0.09, 0.06, 0.94), Color(0.76, 0.54, 0.20), 12, 2, 4, 4))
	prof_hb.add_child(vig)

	var big_m_tex: Texture2D = host._get_strip_icon(str(sel_em["sprite"]))
	if big_m_tex != null:
		var vc: CenterContainer = CenterContainer.new()
		var big_tr: TextureRect = host._make_icon_rect(big_m_tex, Vector2(64.0, 64.0) if compact_cx else Vector2(104.0, 104.0))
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
	d_title.add_theme_font_size_override("font_size", UITheme.FS_SMALL if compact_cx else UITheme.FS_SUBTITLE)
	d_title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	p_info_vb.add_child(d_title)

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
		tp.add_theme_stylebox_override("panel", UITheme.make_flat(tr_pair[1], Color(0.96, 0.84, 0.48), 6, 1, 7, 2))
		tags_flow.add_child(tp)
		var tl_tag: Label = Label.new()
		tl_tag.text = str(tr_pair[0]) if sel_seen else "???"
		host._style_outlined_label(tl_tag, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 2)
		tp.add_child(tl_tag)

	var st_grid: GridContainer = GridContainer.new()
	st_grid.columns = 1 if _LayoutConstants.is_tiny(vp_cx) else 2
	st_grid.add_theme_constant_override("h_separation", 8)
	st_grid.add_theme_constant_override("v_separation", 4 if _LayoutConstants.is_tiny(vp_cx) else 6)
	d_body.add_child(st_grid)

	var sel_arm_i: int = int(sel_em["armor"])
	var arm_mit_pct: int = int(round(100.0 * float(sel_arm_i) / (float(sel_arm_i) + 16.0))) if sel_arm_i > 0 else 0
	var arm_val_txt: String = (("%d (-%d%%)" % [sel_arm_i, arm_mit_pct]) if sel_arm_i > 0 else "0") if sel_seen else "???"
	var arm_tip_txt: String = I18n.tf("codex_armor_tip_fmt", [sel_arm_i, arm_mit_pct]) if (sel_seen and sel_arm_i > 0) else ""
	var gold_val_txt := "%dG" % int(sel_em["gold"])
	if bool(sel_em.get("bounty_boss", false)):
		gold_val_txt = I18n.t("codex_gold_stake")
	elif bool(sel_em.get("xp_boss", false)):
		gold_val_txt = I18n.t("codex_gold_wave")
	var c_stats: Array = [
		[I18n.t("codex_hp"), str(int(sel_em["hp"])) if sel_seen else "???", UITheme.CRIMSON_TEXT, ""],
		[I18n.t("codex_spd"), str(int(sel_em["spd"])) if sel_seen else "???", UITheme.ICE_TEXT, ""],
		[I18n.t("codex_arm"), arm_val_txt, UITheme.TEXT_PRIMARY, arm_tip_txt],
		[I18n.t("codex_gold"), gold_val_txt if sel_seen else "???", UITheme.LOOT_TEXT, ""]
	]
	for cs in c_stats:
		var sp_box: PanelContainer = PanelContainer.new()
		sp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_box.mouse_filter = Control.MOUSE_FILTER_PASS
		sp_box.tooltip_text = str(cs[3]) if str(cs[3]) != "" else ("%s: %s" % [str(cs[0]), str(cs[1])])
		sp_box.add_theme_stylebox_override("panel", UITheme.make_well(10, 5, UITheme.GOLD_MUTED, 6))
		st_grid.add_child(sp_box)

		var shb_s: HBoxContainer = HBoxContainer.new()
		sp_box.add_child(shb_s)

		var skl_s: Label = Label.new()
		skl_s.text = str(cs[0])
		skl_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skl_s.clip_text = true
		skl_s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		skl_s.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		skl_s.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		shb_s.add_child(skl_s)

		var svl_s: Label = Label.new()
		svl_s.text = str(cs[1])
		svl_s.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		svl_s.add_theme_color_override("font_color", cs[2])
		shb_s.add_child(svl_s)

	var hint_box: PanelContainer = PanelContainer.new()
	hint_box.add_theme_stylebox_override("panel", UITheme.make_well(12, 8, UITheme.GOLD_MUTED, 8))
	d_body.add_child(hint_box)

	var hint_vb: VBoxContainer = VBoxContainer.new()
	hint_vb.add_theme_constant_override("separation", 5)
	hint_box.add_child(hint_vb)

	var hh_l: Label = Label.new()
	hh_l.text = I18n.t("codex_counter_hdr")
	hh_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	hh_l.add_theme_color_override("font_color", UITheme.ARCANE_TEXT)
	hint_vb.add_child(hh_l)

	var counter_flow: HFlowContainer = HFlowContainer.new()
	counter_flow.add_theme_constant_override("h_separation", 5)
	counter_flow.add_theme_constant_override("v_separation", 4)
	hint_vb.add_child(counter_flow)
	var c_pills: Array = []
	if not sel_seen:
		c_pills.append(["???", UITheme.TEXT_SECONDARY])
	else:
		if bool(sel_em.get("ice_seal", false)):
			c_pills.append([I18n.t("counter_thunder_interrupt"), Color(0.74, 0.48, 0.08)])
			c_pills.append([I18n.t("counter_shield_break"), UITheme.ICE_TEXT])
		elif bool(sel_em.get("boss", false)) and not bool(sel_em.get("bounty_boss", false)) and not bool(sel_em.get("xp_boss", false)):
			c_pills.append([I18n.t("counter_boss_interrupt"), Color(0.74, 0.48, 0.08)])
		if float(sel_em.get("regen", 0.0)) > 0.0:
			c_pills.append([I18n.t("counter_anti_heal"), UITheme.EMERALD_TEXT])
		if float(sel_em.get("armor", 0.0)) >= 6.0:
			c_pills.append([I18n.t("counter_armor_pen"), UITheme.CRIMSON_TEXT])
		if bool(sel_em.get("flying", false)):
			c_pills.append([I18n.t("counter_anti_air"), UITheme.ICE_TEXT])
		if float(sel_em.get("evasion", 0.0)) > 0.0:
			c_pills.append([I18n.t("counter_freeze_lock"), Color(0.14, 0.52, 0.68)])
		if bool(sel_em.get("bounty_boss", false)) or bool(sel_em.get("xp_boss", false)):
			c_pills.append([I18n.t("counter_burst"), Color(0.70, 0.38, 0.04)])
		if c_pills.is_empty():
			c_pills.append([I18n.t("counter_aoe_splash"), UITheme.TEXT_SECONDARY])
	for cp in c_pills.slice(0, 3):
		var cp_box: PanelContainer = PanelContainer.new()
		cp_box.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.OBSIDIAN_DEEP, cp[1], 7, 1, 8, 2))
		var cp_l: Label = Label.new()
		cp_l.text = str(cp[0])
		cp_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		cp_l.add_theme_color_override("font_color", cp[1])
		cp_box.add_child(cp_l)
		counter_flow.add_child(cp_box)

	var hd_l: Label = Label.new()
	hd_l.text = I18n.t("codex_hint_" + host._selected_codex_eid) if sel_seen else I18n.t("codex_unseen_hint")
	hd_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hd_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	hd_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	hint_vb.add_child(hd_l)

	var c_btns_hb: HBoxContainer = HBoxContainer.new()
	c_btns_hb.add_theme_constant_override("separation", 8)
	dvb.add_child(c_btns_hb)

	var single_full_txt: String = I18n.t("codex_claimed_single") if sel_clm else (I18n.t("codex_claim_single") if sel_seen else I18n.t("codex_locked_btn"))
	var single_txt: String = ("+15◈+25★" if (compact_cx and sel_seen and not sel_clm) else single_full_txt)
	var single_b: Button = host._make_btn(single_txt, Vector2(0.0, 48.0), Color(0.22, 0.56, 0.28) if (sel_seen and not sel_clm) else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
	single_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	single_b.clip_text = true
	single_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	single_b.tooltip_text = single_full_txt
	single_b.disabled = (not sel_seen) or sel_clm
	var sel_eid_cap: String = host._selected_codex_eid
	single_b.pressed.connect(func () -> void:
		if bool(GameData.codex_seen.get(sel_eid_cap, false)) and not bool(GameData.codex_claimed.get(sel_eid_cap, false)):
			GameData.codex_claimed[sel_eid_cap] = true
			GameData.souls += 15
			GameData.stardust += 25
			GameData.save_data()
			AudioManager.play_claim_sfx(1)
			open(host, false)
	)
	c_btns_hb.add_child(single_b)

	var ca_lbl: String = (I18n.t("claim") if _LayoutConstants.is_tiny(vp_cx) else I18n.t("claim_all"))
	var ca_btn: Button = host._make_btn(ca_lbl, Vector2(0.0, 48.0), Color(0.62, 0.42, 0.12), UITheme.FS_MIN)
	ca_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ca_btn.clip_text = true
	ca_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ca_btn.tooltip_text = ("%s (%d)" % [I18n.t("claim_all"), ready_codex]) if ready_codex > 0 else I18n.t("claim_all")
	ca_btn.disabled = ready_codex <= 0
	ca_btn.pressed.connect(func () -> void:
		var cl_cnt: int = GameData.claim_all_codex()
		if cl_cnt > 0:
			AudioManager.play_claim_sfx(cl_cnt)
			open(host, false)
	)
	c_btns_hb.add_child(ca_btn)


static func _build_honor_tab(host, vb: VBoxContainer, ready_ach: int = 0) -> void:
	var vp_h: Vector2 = host.get_viewport().get_visible_rect().size
	var compact_h: bool = _LayoutConstants.is_compact_h(vp_h) or _LayoutConstants.is_medium(vp_h)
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
	host._style_outlined_label(h_prog, UITheme.FS_MIN if compact_h else UITheme.FS_SMALL, UITheme.LOOT_TEXT, 3)
	h_hdr.add_child(h_prog)
	if ready_ach > 0:
		var claim_all_btn: Button = host._make_btn(
			"%s (%d)" % [I18n.t("claim_all"), ready_ach],
			Vector2(156.0, 48.0) if compact_h else Vector2(184.0, 48.0),
			Color(0.20, 0.56, 0.24),
			UITheme.FS_MIN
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
				if host.lobby_layer != null and host.lobby_layer.visible:
					host._refresh_lobby_incremental()
				open(host, false)
		)
		h_hdr.add_child(claim_all_btn)

	var a_scroll: ScrollContainer = ScrollContainer.new()
	a_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	a_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(a_scroll)
	a_scroll.get_v_scroll_bar().value_changed.connect(func (v: float) -> void:
		host._honor_scroll_y = int(v)
	)
	if host._honor_scroll_y > 0:
		a_scroll.set_deferred("scroll_vertical", host._honor_scroll_y)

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
		plaque.add_theme_stylebox_override("panel", host._make_parchment_style(unl, 10 if compact_h else 14, 8 if compact_h else 12))
		a_grid.add_child(plaque)

		var pvb: VBoxContainer = VBoxContainer.new()
		pvb.add_theme_constant_override("separation", 8)
		plaque.add_child(pvb)

		var top_hb: HBoxContainer = HBoxContainer.new()
		top_hb.add_theme_constant_override("separation", 12)
		top_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pvb.add_child(top_hb)

		var medal_path: String = "res://assets/ui/kr2_medal_gold.png" if unl else "res://assets/ui/kr2_medal_locked.png"
		var medal_tex: Texture2D = host._get_tex(medal_path)
		if medal_tex == null:
			medal_tex = host._get_tex("res://assets/ui/crest_gold.png")
		if medal_tex != null:
			var mc: CenterContainer = CenterContainer.new()
			var mtr: TextureRect = host._make_icon_rect(medal_tex, Vector2(44.0, 44.0) if compact_h else Vector2(64.0, 64.0))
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
		anl.add_theme_font_size_override("font_size", UITheme.FS_MIN if compact_h else UITheme.FS_BODY)
		anl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY if unl else UITheme.TEXT_SECONDARY)
		txt_vb.add_child(anl)

		var adl: Label = Label.new()
		adl.text = I18n.pick(am, "desc")
		adl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		adl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		adl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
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
			apb.add_theme_stylebox_override("background", UITheme.make_well(0, 0, UITheme.GOLD_MUTED, 4))
			apb.add_theme_stylebox_override("fill", UITheme.make_flat(Color(0.24, 0.62, 0.34), Color(0.56, 0.90, 0.62), 4, 1, 0, 0))
			prog_hb.add_child(apb)
			var apl: Label = Label.new()
			apl.text = "%d / %d" % [ach_p.x, ach_p.y]
			apl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			apl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
			prog_hb.add_child(apl)

		var bot_hb: HBoxContainer = HBoxContainer.new()
		bot_hb.add_theme_constant_override("separation", 8)
		pvb.add_child(bot_hb)

		var sc_chip: PanelContainer = host._make_res_chip("res://assets/sprites/loot/loot_rune.png", "◈", "+%d" % int(am["reward_souls"]), Color(0.88, 0.80, 1.0))
		sc_chip.mouse_filter = Control.MOUSE_FILTER_PASS
		sc_chip.tooltip_text = "%s +%d" % [I18n.t("loot_souls_name"), int(am["reward_souls"])]
		bot_hb.add_child(sc_chip)
		var kc_chip: PanelContainer = host._make_res_chip("res://assets/ui/chest_gold.png", "🗝", "+%d" % int(am["reward_keys"]), UITheme.LOOT_TEXT)
		kc_chip.mouse_filter = Control.MOUSE_FILTER_PASS
		kc_chip.tooltip_text = "%s +%d" % [I18n.t("loot_gold_name"), int(am["reward_keys"])]
		bot_hb.add_child(kc_chip)

		var b_sp: Control = Control.new()
		b_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_hb.add_child(b_sp)

		if clm:
			bot_hb.add_child(host._make_wax_seal_stamp(false, I18n.t("claimed"), 36.0, UITheme.FS_MIN, UITheme.EMERALD_TEXT))
		else:
			var ab: Button = host._make_btn(
				I18n.t("claim") if unl else I18n.t("ach_locked_short"),
				Vector2(78.0, 48.0) if compact_h else Vector2(108.0, 48.0),
				Color(0.22, 0.56, 0.28) if unl else Color(0.20, 0.22, 0.28),
				UITheme.FS_MIN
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
					if host.lobby_layer != null and host.lobby_layer.visible:
						host._refresh_lobby_incremental()
					open(host, false)
			)
			bot_hb.add_child(ab)
