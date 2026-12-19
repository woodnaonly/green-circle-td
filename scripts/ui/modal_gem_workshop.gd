class_name ModalGemWorkshop
extends RefCounted

const UITheme = preload("res://scripts/ui_theme.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")


static func open(host, animate: bool = true) -> void:
	var vb: VBoxContainer = host._create_modal_card(I18n.t("gem_workshop"), Vector2(1180.0, 660.0), true, animate)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	hdr.add_child(host._make_res_chip("res://assets/ui/kr2_star_full.png", "★", str(GameData.stardust), UITheme.LOOT_TEXT))
	hdr.add_child(host._make_res_chip("res://assets/ui/chest_silver.png", "🗝", str(GameData.silver_keys), Color(0.92, 0.95, 1.0)))
	hdr.add_child(host._make_res_chip("res://assets/ui/chest_gold.png", "🗝", str(GameData.gold_keys), Color(1.0, 0.84, 0.34)))
	host._add_close_header_btn(vb)

	var filtered: Array[Dictionary] = []
	for g in GemSystem.inventory:
		if host._gem_filter_tower == "all" or str(g.get("tower", "")) == host._gem_filter_tower:
			filtered.append(g)
	filtered.sort_custom(func (a: Dictionary, b: Dictionary) -> bool:
		var ra: int = int(a.get("rarity", 0))
		var rb_r: int = int(b.get("rarity", 0))
		if ra != rb_r:
			return ra > rb_r
		return int(a.get("uid", 0)) < int(b.get("uid", 0))
	)
	var vp_gem: Vector2 = host.get_viewport_rect().size
	var vp_w_gem: float = vp_gem.x
	var compact_gw: bool = _LayoutConstants.is_medium(vp_gem) or _LayoutConstants.is_compact_h(vp_gem)
	var per_page: int = 6 if compact_gw else 9
	var total_pages: int = maxi(1, int(ceil(float(filtered.size()) / float(per_page))))
	host._gem_page = clampi(host._gem_page, 0, total_pages - 1)

	if host._selected_gem_uid <= 0 or GemSystem.get_gem_by_uid(host._selected_gem_uid).is_empty():
		if not filtered.is_empty():
			host._selected_gem_uid = int(filtered[0].get("uid", 0))
		elif not GemSystem.inventory.is_empty():
			host._selected_gem_uid = int(GemSystem.inventory[0].get("uid", 0))
		else:
			host._selected_gem_uid = 0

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
		cap_bar.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.OBSIDIAN_WELL, UITheme.LOOT_RIM, 8, 2, 10, 4))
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
		host._style_outlined_label(cap_l, UITheme.FS_MIN, Color(1.0, 0.88, 0.48), 2)
		cap_hb.add_child(cap_l)
		if over_affix_k != "":
			var fix_cap_b: Button = host._make_btn(I18n.t("gem_cap_fix_btn"), Vector2(88.0 if compact_gw else 118.0, 48.0), Color(0.76, 0.44, 0.10), UITheme.FS_MIN)
			fix_cap_b.clip_text = true
			fix_cap_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			fix_cap_b.tooltip_text = fix_cap_b.text
			fix_cap_b.pressed.connect(func () -> void:
				var rep: Dictionary = GemSystem.replace_overflow_gem(over_affix_k)
				if bool(rep.get("replaced", false)):
					host._gem_filter_tower = str(rep.get("tower", "all"))
					host._selected_gem_uid = int(rep.get("new_uid", 0))
					var af_nm: String = I18n.pick(GemSystem.get_affix_meta(str(rep.get("affix", over_affix_k))), "name")
					AudioManager.play_sfx("upgrade")
					host._show_toast(I18n.tf("gem_cap_auto_fixed_fmt", [af_nm]), UITheme.LOOT_TEXT)
					open(host, false)
					return
				if int(rep.get("old_uid", 0)) > 0:
					host._gem_filter_tower = str(rep.get("tower", "all"))
					host._selected_gem_uid = int(rep.get("old_uid", 0))
					AudioManager.play_sfx("click")
					open(host, false)
			)
			cap_hb.add_child(fix_cap_b)

	if compact_gw:
		var gw_sub_hb: HBoxContainer = HBoxContainer.new()
		gw_sub_hb.add_theme_constant_override("separation", 6)
		vb.add_child(gw_sub_hb)
		var t0_lbl: String = I18n.t("gw_tab_altar")
		var t1_lbl: String = I18n.tf("gw_tab_vault_fmt", [filtered.size()])
		for gti in [0, 1]:
			var g_tb: Button = host._make_btn(t0_lbl if gti == 0 else t1_lbl, Vector2(0.0, 48.0), Color(0.22, 0.56, 0.28) if host._gem_compact_tab == gti else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
			g_tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_tb.clip_text = true
			g_tb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var gti_cap: int = gti
			g_tb.pressed.connect(func () -> void:
				AudioManager.play_sfx("click")
				host._gem_compact_tab = gti_cap
				open(host, false)
			)
			gw_sub_hb.add_child(g_tb)

	var wings_hb: HBoxContainer = HBoxContainer.new()
	wings_hb.add_theme_constant_override("separation", 10)
	wings_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wings_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _LayoutConstants.is_compact_h(vp_gem):
		var gw_sc: ScrollContainer = ScrollContainer.new()
		gw_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gw_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gw_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		vb.add_child(gw_sc)
		gw_sc.add_child(wings_hb)
	else:
		vb.add_child(wings_hb)

	# LEFT WING: Preset Bar + 2x3 Tower Socket Altar + Treasure Chests
	var left_vb: VBoxContainer = VBoxContainer.new()
	if compact_gw:
		left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_vb.visible = (host._gem_compact_tab == 0)
	else:
		left_vb.custom_minimum_size = Vector2(clampf(vp_w_gem * 0.40, 360.0, 444.0), 0.0)
	left_vb.add_theme_constant_override("separation", 6 if compact_gw else 8)
	if not compact_gw or host._gem_compact_tab == 0:
		wings_hb.add_child(left_vb)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4 if compact_gw else 6)
	left_vb.add_child(preset_row)

	var gw_btn_h: float = 48.0
	var gw_btn_fs: int = UITheme.FS_MIN
	for pi in [0, 1]:
		var is_act_p: bool = (GemSystem.active_preset == pi)
		var pb: Button = host._make_btn(
			("✓ " if is_act_p else "") + I18n.t("preset_a" if pi == 0 else "preset_b"),
			Vector2(0.0 if compact_gw else 76.0, gw_btn_h),
			Color(0.22, 0.56, 0.28) if is_act_p else Color(0.20, 0.22, 0.28),
			gw_btn_fs
		)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.clip_text = true
		pb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pb.tooltip_text = I18n.t("lobby_preset_tip")
		var p_cap: int = pi
		pb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			var prev_cp: int = GemSystem.get_gem_combat_power()
			GemSystem.switch_preset(p_cap)
			var next_cp: int = GemSystem.get_gem_combat_power()
			var d_cp: int = next_cp - prev_cp
			var d_str: String = ("+%d" % d_cp) if d_cp > 0 else str(d_cp)
			open(host, false)
			host._show_toast(I18n.tf("gw_preset_swapped_fmt", ["A" if p_cap == 0 else "B", next_cp, d_str]), UITheme.LOOT_TEXT)
		)
		preset_row.add_child(pb)

	var auto_b: Button = host._make_btn(I18n.t("auto_equip"), Vector2(0.0 if compact_gw else 108.0, gw_btn_h), Color(0.20, 0.46, 0.74), gw_btn_fs)
	auto_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_b.size_flags_stretch_ratio = 1.15
	auto_b.clip_text = true
	auto_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	auto_b.tooltip_text = I18n.t("gw_auto_equip_tip")
	auto_b.pressed.connect(func () -> void:
		var chg_n: int = GemSystem.auto_equip_best()
		if chg_n > 0:
			AudioManager.play_sfx("upgrade")
			host._show_toast(I18n.tf("auto_equip_done_fmt", [chg_n]), UITheme.LOOT_TEXT)
		else:
			AudioManager.play_sfx("click")
			host._show_toast(I18n.t("auto_equip_same_toast"))
		open(host, false)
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
	var mrg_b: Button = host._make_btn(mrg_lbl, Vector2(0.0 if compact_gw else 128.0, gw_btn_h), Color(0.66, 0.44, 0.12) if merge_ready > 0 else Color(0.20, 0.22, 0.28), gw_btn_fs)
	mrg_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrg_b.size_flags_stretch_ratio = 1.35
	mrg_b.clip_text = true
	mrg_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	mrg_b.tooltip_text = I18n.tf("gw_merge_ready_tip_fmt", [merge_ready]) if merge_ready > 0 else I18n.t("gw_merge_none_tip")
	mrg_b.pressed.connect(func () -> void:
		var merged_n: int = GemSystem.merge_three_in_one()
		if merged_n > 0:
			AudioManager.play_sfx("bond")
			host._show_toast(I18n.tf("merge_toast_fmt", [merged_n]))
		else:
			AudioManager.play_sfx("click")
			host._show_toast(I18n.t("merge_none_toast"))
		open(host, false)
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
	var r_cols: Array[Color] = [UITheme.TEXT_SECONDARY, UITheme.ICE_TEXT, UITheme.ARCANE_TEXT, UITheme.LOOT_TEXT, UITheme.CRIMSON_TEXT]

	for tid in GameData.TOWER_ORDER:
		var tmeta: Dictionary = GameData.TOWERS[tid]
		var is_flt: bool = (host._gem_filter_tower == tid)
		var arr: Array = pd.get(tid, [0, 0])
		var g0: Dictionary = GemSystem.get_gem_by_uid(int(arr[0])) if arr.size() > 0 else {}
		var g1: Dictionary = GemSystem.get_gem_by_uid(int(arr[1])) if (slot2_ok and arr.size() > 1) else {}

		var t_card: PanelContainer = PanelContainer.new()
		t_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if compact_gw:
			t_card.custom_minimum_size = Vector2(0.0, 102.0)
		t_card.add_theme_stylebox_override("panel", host._make_parchment_style(is_flt, 0, 0))
		altar_grid.add_child(t_card)

		var t_stack: Control = Control.new()
		t_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		t_card.add_child(t_stack)

		var t_mc: MarginContainer = MarginContainer.new()
		t_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
		t_mc.add_theme_constant_override("margin_left", 10)
		t_mc.add_theme_constant_override("margin_right", 10)
		t_mc.add_theme_constant_override("margin_top", 6)
		t_mc.add_theme_constant_override("margin_bottom", 6)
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

		var t_ico: Texture2D = host._get_tex(str(tmeta["sprite"]))
		if t_ico != null:
			th_hb.add_child(host._make_icon_rect(t_ico, Vector2(28.0, 30.0)))

		var tnl: Label = Label.new()
		tnl.text = I18n.pick(tmeta, "name")
		tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tnl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tnl.clip_text = true
		tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tnl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		tnl.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT if is_flt else UITheme.TEXT_PRIMARY)
		th_hb.add_child(tnl)

		for si in range(2):
			var s_row: HBoxContainer = HBoxContainer.new()
			s_row.add_theme_constant_override("separation", 5)
			s_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			svb.add_child(s_row)
			var eq_g: Dictionary = g0 if si == 0 else g1
			var is_s2_lck: bool = (si == 1 and not slot2_ok)
			s_row.add_child(host._make_gem_socket_badge(eq_g, is_s2_lck, 24.0, si == 1 and slot2_ok))
			var sl_lbl: Label = Label.new()
			sl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sl_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			sl_lbl.clip_text = true
			sl_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if is_s2_lck:
				sl_lbl.text = host._clean_glyphs(I18n.t("locked_slot2"))
				sl_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
			elif eq_g.is_empty():
				var stype_tag: String = I18n.t("gem_slot_mech_tag") if si == 0 else ("%s %s" % [I18n.t("gem_slot_univ_tag"), I18n.t("slot_eff_75_tag")])
				sl_lbl.text = "· %s (%s)" % [I18n.t("empty_slot"), stype_tag]
				sl_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
			else:
				var rr: int = clampi(int(eq_g.get("rarity", 0)), 0, 4)
				var eq_stat: String = str(eq_g.get("affix", ""))
				var is_c_eq: bool = cap_status.has(eq_stat) and bool((cap_status[eq_stat] as Dictionary).get("capped", false))
				var s2_tag: String = (" [%s]" % I18n.t("slot_eff_75_tag")) if si == 1 else ""
				sl_lbl.text = "◆ " + GemSystem.format_gem_desc(eq_g) + s2_tag + (" " + I18n.t("gem_cap_max_tag") if is_c_eq else "")
				sl_lbl.add_theme_color_override("font_color", Color(0.95, 0.56, 0.14) if is_c_eq else r_cols[rr])
			s_row.add_child(sl_lbl)

		var card_hit: Button = Button.new()
		card_hit.set_anchors_preset(Control.PRESET_FULL_RECT)
		card_hit.flat = true
		card_hit.focus_mode = Control.FOCUS_NONE
		card_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card_hit.tooltip_text = "%s — %s\n%s" % [I18n.pick(tmeta, "name"), I18n.t("gem_card_filter_tip"), I18n.t("gw_slot2_open_tip" if slot2_ok else "gw_slot2_locked_tip")]
		card_hit.add_theme_stylebox_override("hover", UITheme.make_flat(Color(1.0, 0.9, 0.35, 0.14), Color(0.84, 0.56, 0.12), 10, 2, 0, 0))
		card_hit.add_theme_stylebox_override("pressed", UITheme.make_flat(Color(0.9, 0.72, 0.24, 0.22), Color(0.84, 0.56, 0.12), 10, 2, 0, 0))
		var tid_cap: String = tid
		var g0_uid: int = int(g0.get("uid", 0))
		card_hit.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			host._gem_filter_tower = "all" if host._gem_filter_tower == tid_cap else tid_cap
			host._gem_page = 0
			if g0_uid > 0:
				host._selected_gem_uid = g0_uid
			open(host, false)
		)
		t_stack.add_child(card_hit)

	# Bottom Treasure Chest + Stardust Key Exchange Dock
	var chest_dock: PanelContainer = PanelContainer.new()
	chest_dock.add_theme_stylebox_override("panel", host._make_wood_dock_style(8, 6))
	left_vb.add_child(chest_dock)

	var dock_v: VBoxContainer = VBoxContainer.new()
	dock_v.add_theme_constant_override("separation", 5)
	chest_dock.add_child(dock_v)

	var chest_hb: HBoxContainer = HBoxContainer.new()
	chest_hb.add_theme_constant_override("separation", 6)
	dock_v.add_child(chest_hb)

	var ch_btn_h: float = 48.0
	var sv_b: Button = host._make_btn(I18n.t("open_silver"), Vector2(0.0 if compact_gw else 112.0, ch_btn_h), Color(0.22, 0.46, 0.72), gw_btn_fs, host._get_tex("res://assets/ui/chest_silver.png"))
	sv_b.add_theme_constant_override("icon_max_width", 20 if compact_gw else 24)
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
			open_gacha_result(host, res, false)
	)
	chest_hb.add_child(sv_b)

	var gd_b: Button = host._make_btn(I18n.t("open_gold"), Vector2(0.0 if compact_gw else 112.0, ch_btn_h), Color(0.62, 0.42, 0.12), gw_btn_fs, host._get_tex("res://assets/ui/chest_gold.png"))
	gd_b.add_theme_constant_override("icon_max_width", 20 if compact_gw else 24)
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
			open_gacha_result(host, res, true)
	)
	chest_hb.add_child(gd_b)

	var gd10_b: Button = host._make_btn(I18n.t("open_gold_10"), Vector2(0.0 if compact_gw else 124.0, ch_btn_h), Color(0.68, 0.22, 0.18), gw_btn_fs, host._get_tex("res://assets/ui/chest_gold.png"))
	gd10_b.add_theme_constant_override("icon_max_width", 20 if compact_gw else 24)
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
			open_gacha_result(host, res, true)
	)
	chest_hb.add_child(gd10_b)

	var ex_sep: ColorRect = ColorRect.new()
	ex_sep.custom_minimum_size = Vector2(0.0, 1.0)
	ex_sep.color = UITheme.GOLD_HAIRLINE
	dock_v.add_child(ex_sep)

	var ex_lbl: Label = Label.new()
	ex_lbl.text = "★ " + I18n.t("exchange_dust_title")
	ex_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ex_lbl.visible = not compact_gw
	host._style_outlined_label(ex_lbl, UITheme.FS_MIN, UITheme.LOOT_TEXT, 2)
	dock_v.add_child(ex_lbl)

	var ex_hb: HBoxContainer = HBoxContainer.new()
	ex_hb.add_theme_constant_override("separation", 6)
	ex_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_v.add_child(ex_hb)

	var can_ex_sv: bool = GameData.can_exchange_stardust_for_key(false)
	var sv_armed: bool = host._is_confirm_armed("ex_silver")
	var ex_sv_txt: String = I18n.tf("confirm_spend_fmt", ["%d★" % GameData.EXCHANGE_SILVER_DUST_COST]) if sv_armed else I18n.tf("exchange_silver_btn_fmt", [GameData.EXCHANGE_SILVER_DUST_COST])
	var ex_sv_b: Button = host._make_btn(ex_sv_txt, Vector2(0.0 if compact_gw else 140.0, 48.0), Color(0.74, 0.18, 0.18) if sv_armed else (Color(0.18, 0.46, 0.72) if can_ex_sv else Color(0.18, 0.20, 0.26)), UITheme.FS_MIN, host._get_tex("res://assets/ui/chest_silver.png"))
	ex_sv_b.add_theme_constant_override("icon_max_width", 20)
	ex_sv_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_sv_b.clip_text = true
	ex_sv_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ex_sv_b.disabled = not can_ex_sv
	ex_sv_b.tooltip_text = ex_sv_txt if can_ex_sv else ("%s (%d/%d)" % [I18n.t("exchange_not_enough_dust"), GameData.stardust, GameData.EXCHANGE_SILVER_DUST_COST])
	ex_sv_b.pressed.connect(func () -> void:
		if not host._is_confirm_armed("ex_silver"):
			host._arm_confirm("ex_silver", "%d★" % GameData.EXCHANGE_SILVER_DUST_COST)
			open(host, false)
			return
		host._clear_pending_confirm()
		if GameData.exchange_stardust_for_key(false):
			AudioManager.play_sfx("coin")
			host._show_toast(I18n.t("exchange_silver_ok"), UITheme.ICE_TEXT)
			if host.lobby_layer != null and host.lobby_layer.visible:
				host._refresh_lobby_incremental()
			open(host, false)
		else:
			AudioManager.play_sfx("click", -8.0)
			host._show_toast(I18n.t("exchange_not_enough_dust"), UITheme.CRIMSON_BG)
	)
	ex_hb.add_child(ex_sv_b)

	var can_ex_gd: bool = GameData.can_exchange_stardust_for_key(true)
	var gd_armed: bool = host._is_confirm_armed("ex_gold")
	var ex_gd_txt: String = I18n.tf("confirm_spend_fmt", ["%d★" % GameData.EXCHANGE_GOLD_DUST_COST]) if gd_armed else I18n.tf("exchange_gold_btn_fmt", [GameData.EXCHANGE_GOLD_DUST_COST])
	var ex_gd_b: Button = host._make_btn(ex_gd_txt, Vector2(0.0 if compact_gw else 140.0, 48.0), Color(0.74, 0.18, 0.18) if gd_armed else (Color(0.64, 0.44, 0.12) if can_ex_gd else Color(0.18, 0.20, 0.26)), UITheme.FS_MIN, host._get_tex("res://assets/ui/chest_gold.png"))
	ex_gd_b.add_theme_constant_override("icon_max_width", 20)
	ex_gd_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ex_gd_b.clip_text = true
	ex_gd_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ex_gd_b.disabled = not can_ex_gd
	ex_gd_b.tooltip_text = ex_gd_txt if can_ex_gd else ("%s (%d/%d)" % [I18n.t("exchange_not_enough_dust"), GameData.stardust, GameData.EXCHANGE_GOLD_DUST_COST])
	ex_gd_b.pressed.connect(func () -> void:
		if not host._is_confirm_armed("ex_gold"):
			host._arm_confirm("ex_gold", "%d★" % GameData.EXCHANGE_GOLD_DUST_COST)
			open(host, false)
			return
		host._clear_pending_confirm()
		if GameData.exchange_stardust_for_key(true):
			AudioManager.play_sfx("upgrade")
			host._show_toast(I18n.t("exchange_gold_ok"), UITheme.LOOT_TEXT)
			if host.lobby_layer != null and host.lobby_layer.visible:
				host._refresh_lobby_incremental()
			open(host, false)
		else:
			AudioManager.play_sfx("click", -8.0)
			host._show_toast(I18n.t("exchange_not_enough_dust"), UITheme.CRIMSON_BG)
	)
	ex_hb.add_child(ex_gd_b)

	# RIGHT WING: Filter + Pagination + Gem Vault + Anvil
	var right_vb: VBoxContainer = VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 6 if compact_gw else 8)
	if not compact_gw or host._gem_compact_tab == 1:
		wings_hb.add_child(right_vb)

	var filter_hb: HBoxContainer = HBoxContainer.new()
	filter_hb.add_theme_constant_override("separation", 3 if compact_gw else 5)
	right_vb.add_child(filter_hb)

	var filters: Array[String] = ["all", "archer", "frost", "poison", "cannon", "lightning", "aura"]
	for ft in filters:
		var fnm: String = I18n.t("all_filter") if ft == "all" else I18n.t("short_" + ft)
		var is_af: bool = (host._gem_filter_tower == ft)
		var fb: Button = host._make_btn(fnm, Vector2(0.0 if compact_gw else 56.0, gw_btn_h), Color(0.22, 0.56, 0.28) if is_af else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.clip_text = true
		fb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fb.tooltip_text = fnm
		var ft_cap: String = ft
		fb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			host._gem_filter_tower = ft_cap
			host._gem_page = 0
			open(host, false)
		)
		filter_hb.add_child(fb)

	var prev_b: Button = host._make_btn("◀", Vector2(48.0, gw_btn_h), Color(0.46, 0.30, 0.16), UITheme.FS_MIN, null, true)
	prev_b.disabled = host._gem_page <= 0
	prev_b.tooltip_text = I18n.t("page_prev_tip")
	prev_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		host._gem_page = maxi(0, host._gem_page - 1)
		open(host, false)
	)
	filter_hb.add_child(prev_b)

	var pg_plaque: PanelContainer = PanelContainer.new()
	pg_plaque.add_theme_stylebox_override("panel", host._make_wood_plaque_style(5 if compact_gw else 8, 4))
	filter_hb.add_child(pg_plaque)

	var pg_lbl: Label = Label.new()
	pg_lbl.text = "%d/%d (%d)" % [host._gem_page + 1, total_pages, filtered.size()]
	pg_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host._style_outlined_label(pg_lbl, UITheme.FS_MIN, UITheme.LOOT_TEXT, 3)
	pg_plaque.add_child(pg_lbl)

	var next_b: Button = host._make_btn("▶", Vector2(48.0, gw_btn_h), Color(0.46, 0.30, 0.16), UITheme.FS_MIN, null, true)
	next_b.disabled = host._gem_page >= total_pages - 1
	next_b.tooltip_text = I18n.t("page_next_tip")
	next_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		host._gem_page = mini(total_pages - 1, host._gem_page + 1)
		open(host, false)
	)
	filter_hb.add_child(next_b)

	var vault_grid: GridContainer = GridContainer.new()
	vault_grid.columns = 2 if compact_gw else 3
	vault_grid.add_theme_constant_override("h_separation", 6 if compact_gw else 8)
	vault_grid.add_theme_constant_override("v_separation", 6 if compact_gw else 8)
	vault_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vault_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(vault_grid)

	var start_i: int = host._gem_page * per_page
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
			var is_sel_g: bool = (host._selected_gem_uid == uid)

			var g_card: PanelContainer = PanelContainer.new()
			g_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			g_card.add_theme_stylebox_override("panel", host._make_parchment_style(is_sel_g or eq, 0, 0))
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
				rare_rim.add_theme_stylebox_override("panel", UITheme.make_flat(Color(rcol_rim.r, rcol_rim.g, rcol_rim.b, 0.06), Color(rcol_rim.r, rcol_rim.g, rcol_rim.b, 0.78), 10, 2, 0, 0))
				g_stack.add_child(rare_rim)

			if is_sel_g:
				var sel_ring: PanelContainer = PanelContainer.new()
				sel_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
				sel_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sel_ring.add_theme_stylebox_override("panel", UITheme.make_flat(Color(1.0, 0.88, 0.32, 0.08), Color(0.92, 0.42, 0.12, 0.92), 10, 2, 0, 0))
				g_stack.add_child(sel_ring)

			var g_mc: MarginContainer = MarginContainer.new()
			g_mc.set_anchors_preset(Control.PRESET_FULL_RECT)
			g_mc.add_theme_constant_override("margin_left", 8 if compact_gw else 14)
			g_mc.add_theme_constant_override("margin_right", 8 if compact_gw else 14)
			g_mc.add_theme_constant_override("margin_top", 6 if compact_gw else 10)
			g_mc.add_theme_constant_override("margin_bottom", 6 if compact_gw else 10)
			g_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_stack.add_child(g_mc)

			var card_vb: VBoxContainer = VBoxContainer.new()
			card_vb.add_theme_constant_override("separation", 3 if compact_gw else 4)
			card_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_mc.add_child(card_vb)

			var top_g_hb: HBoxContainer = HBoxContainer.new()
			top_g_hb.add_theme_constant_override("separation", 6 if compact_gw else 8)
			top_g_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_vb.add_child(top_g_hb)

			top_g_hb.add_child(host._make_gem_socket_badge(g, false, 36.0 if compact_gw else 46.0))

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
			r_pill.add_theme_stylebox_override("panel", UITheme.make_flat(r_pill_bg[r], GemSystem.RARITY_COLORS[r], 6, 1, 6, 1))
			badge_hb.add_child(r_pill)

			var r_lbl: Label = Label.new()
			r_lbl.text = GemSystem.get_rarity_name(r)
			host._style_outlined_label(r_lbl, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 2)
			r_pill.add_child(r_lbl)

			var g_req_slot: int = GemSystem.get_required_slot_for_gem(g)
			var st_pill: PanelContainer = PanelContainer.new()
			st_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			st_pill.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.14, 0.28, 0.20, 0.90) if g_req_slot == 0 else Color(0.18, 0.24, 0.36, 0.90), UITheme.EMERALD_RIM if g_req_slot == 0 else UITheme.ICE_RIM, 5, 1, 5, 1))
			var st_pl: Label = Label.new()
			st_pl.text = I18n.t("gem_slot_mech_tag" if g_req_slot == 0 else "gem_slot_univ_tag")
			host._style_outlined_label(st_pl, 11, UITheme.EMERALD_TEXT if g_req_slot == 0 else UITheme.ICE_TEXT, 1)
			st_pill.add_child(st_pl)
			badge_hb.add_child(st_pill)

			if lck:
				var lk_ico: Control = host._make_mini_lock_icon(16.0)
				badge_hb.add_child(lk_ico)

			var b_spacer: Control = Control.new()
			b_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_hb.add_child(b_spacer)

			var g_af_cap: Dictionary = cap_status.get(str(g.get("affix", "")), {})
			if bool(g_af_cap.get("over", false)) or bool(g_af_cap.get("capped", false)):
				var is_ov_p: bool = bool(g_af_cap.get("over", false))
				var cp_pill: PanelContainer = PanelContainer.new()
				cp_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cp_pill.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.68, 0.22, 0.10) if is_ov_p else Color(0.56, 0.40, 0.10), UITheme.GOLD_RIM, 5, 1, 5, 1))
				var cp_pl: Label = Label.new()
				cp_pl.text = I18n.t("gem_cap_over_short") if is_ov_p else I18n.t("gem_cap_max_tag")
				host._style_outlined_label(cp_pl, 12, UITheme.TEXT_PRIMARY, 2)
				cp_pill.add_child(cp_pl)
				badge_hb.add_child(cp_pill)
			if eq:
				badge_hb.add_child(host._make_wax_seal_stamp(false, I18n.t("gem_equipped_tag"), 20.0, 12, UITheme.EMERALD_TEXT))

			var tw_hb: HBoxContainer = HBoxContainer.new()
			tw_hb.add_theme_constant_override("separation", 4)
			tw_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_vb.add_child(tw_hb)

			var tw_tex: Texture2D = host._get_tex(str(GameData.TOWERS[g_tid]["sprite"]))
			if tw_tex != null:
				tw_hb.add_child(host._make_icon_rect(tw_tex, Vector2(18.0, 20.0)))

			var tw_l: Label = Label.new()
			tw_l.text = I18n.pick(GameData.TOWERS[g_tid], "name")
			tw_l.clip_text = true
			tw_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tw_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tw_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			tw_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			tw_hb.add_child(tw_l)

			var af_box: PanelContainer = PanelContainer.new()
			af_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
			af_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			af_box.add_theme_stylebox_override("panel", UITheme.make_well(6, 3, UITheme.GOLD_MUTED, 6))
			card_vb.add_child(af_box)

			var af_l: Label = Label.new()
			af_l.text = GemSystem.format_gem_desc(g)
			af_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			af_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			af_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			af_l.add_theme_color_override("font_color", r_cols[r] if r >= 1 else UITheme.TEXT_PRIMARY)
			af_box.add_child(af_l)

			var g_hit: Button = Button.new()
			g_hit.set_anchors_preset(Control.PRESET_FULL_RECT)
			g_hit.flat = true
			g_hit.focus_mode = Control.FOCUS_NONE
			g_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			g_hit.tooltip_text = "[%s] %s · %s\n%s" % [GemSystem.get_rarity_name(r), I18n.pick(GameData.TOWERS[g_tid], "name"), GemSystem.format_gem_desc(g), I18n.t("gem_bag_socket_tip")]
			g_hit.add_theme_stylebox_override("hover", UITheme.make_flat(Color(1.0, 0.92, 0.4, 0.15), Color(0.86, 0.58, 0.14), 10, 2, 0, 0))
			g_hit.add_theme_stylebox_override("pressed", UITheme.make_flat(Color(0.92, 0.74, 0.24, 0.24), Color(0.86, 0.58, 0.14), 10, 2, 0, 0))
			var uid_cap: int = uid
			var g_tid_cap: String = g_tid
			g_hit.pressed.connect(func () -> void:
				if host._selected_gem_uid == uid_cap and not GemSystem.is_gem_equipped_in_preset(uid_cap, GemSystem.active_preset):
					var sel_chk: Dictionary = GemSystem.get_gem_by_uid(uid_cap)
					if GemSystem.equip_gem(uid_cap, g_tid_cap):
						AudioManager.play_sfx("upgrade")
					elif not GemSystem.can_equip_gem_now(sel_chk):
						AudioManager.play_sfx("click", -6.0)
						host._show_toast(I18n.t("gem_slot2_locked_toast"), UITheme.TEXT_WARM_AMBER)
				else:
					host._selected_gem_uid = uid_cap
					AudioManager.play_sfx("click")
				open(host, false)
			)
			g_stack.add_child(g_hit)
		else:
			var emp_card: PanelContainer = PanelContainer.new()
			emp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			emp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			emp_card.add_theme_stylebox_override("panel", UITheme.make_well(8, 8, UITheme.GOLD_MUTED, 10))
			vault_grid.add_child(emp_card)

			var emp_c: CenterContainer = CenterContainer.new()
			emp_card.add_child(emp_c)
			if slot_i == 4 and filtered.is_empty():
				var emp_l: Label = Label.new()
				emp_l.text = "❖"
				host._style_outlined_label(emp_l, UITheme.FS_TITLE, Color(0.75, 0.62, 0.44, 0.6), 2)
				emp_c.add_child(emp_l)
			else:
				var sk_tr: Control = host._make_gem_socket_badge({}, false, 36.0)
				sk_tr.modulate = Color(1.0, 1.0, 1.0, 0.36)
				emp_c.add_child(sk_tr)

	# Bottom Dwarven Starlight Anvil Dock
	var anvil_dock: PanelContainer = PanelContainer.new()
	anvil_dock.custom_minimum_size = Vector2(0.0, 70.0)
	anvil_dock.add_theme_stylebox_override("panel", host._make_wood_dock_style(12, 8))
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

	var anvil_tex: Texture2D = host._get_tex("res://assets/ui/kr2_forge_anvil.png")
	if anvil_tex == null:
		anvil_tex = host._get_tex("res://assets/sprites/loot/loot_hammer.png")
	if anvil_tex != null and not compact_gw:
		anvil_hb.add_child(host._make_icon_rect(anvil_tex, Vector2(52.0, 52.0)))

	var sel_g: Dictionary = GemSystem.get_gem_by_uid(host._selected_gem_uid)
	if not sel_g.is_empty():
		var sr: int = clampi(int(sel_g.get("rarity", 0)), 0, 4)
		var st_id: String = str(sel_g.get("tower", "archer"))
		var is_lck: bool = bool(sel_g.get("locked", false))
		var is_eq: bool = GemSystem.is_gem_equipped_in_preset(host._selected_gem_uid, GemSystem.active_preset)

		anvil_hb.add_child(host._make_gem_socket_badge(sel_g, false, 44.0))

		var sel_info_vb: VBoxContainer = VBoxContainer.new()
		sel_info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		sel_info_vb.add_theme_constant_override("separation", 2)
		anvil_hb.add_child(sel_info_vb)

		var sel_hdr: Label = Label.new()
		sel_hdr.text = "[%s] %s%s" % [
			GemSystem.get_rarity_name(sr),
			I18n.pick(GameData.TOWERS[st_id], "name"),
			" · " + I18n.t("gem_equipped_tag") if is_eq else ""
		]
		sel_hdr.clip_text = true
		sel_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sel_hdr.tooltip_text = sel_hdr.text
		sel_hdr.mouse_filter = Control.MOUSE_FILTER_PASS
		host._style_outlined_label(sel_hdr, UITheme.FS_MIN, UITheme.LOOT_TEXT, 3)
		sel_info_vb.add_child(sel_hdr)

		var sel_desc: Label = Label.new()
		sel_desc.text = GemSystem.format_gem_desc(sel_g)
		sel_desc.clip_text = true
		sel_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sel_desc.tooltip_text = sel_desc.text
		sel_desc.mouse_filter = Control.MOUSE_FILTER_PASS
		host._style_outlined_label(sel_desc, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 3)
		sel_info_vb.add_child(sel_desc)

		var can_eq_now: bool = GemSystem.can_equip_gem_now(sel_g)
		if not is_eq:
			var p_cur: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
			var sl_cur: Array = p_cur.get(st_id, [0, 0])
			var tgt_si: int = GemSystem.get_required_slot_for_gem(sel_g)
			var prev_txt: String = ""
			var prev_col: Color = UITheme.TEXT_WARM_AMBER
			if not can_eq_now:
				prev_txt = I18n.t("gem_slot2_locked_toast")
			else:
				var rep_g: Dictionary = GemSystem.get_gem_by_uid(int(sl_cur[tgt_si])) if tgt_si < sl_cur.size() else {}
				var eff_tgt: float = GemSystem.get_slot_efficacy(tgt_si)
				var slot_eff_sfx: String = (" [%s]" % I18n.t("slot_eff_75_tag")) if eff_tgt < 0.99 else ""
				prev_txt = (I18n.tf("gem_preview_empty_fmt", [tgt_si + 1]) if rep_g.is_empty() else I18n.tf("gem_preview_replace_fmt", [GemSystem.get_rarity_name(int(rep_g.get("rarity", 0))), GemSystem.format_gem_desc(rep_g)])) + slot_eff_sfx
				var cp_delta: int = GemSystem.preview_equip_cp_delta(host._selected_gem_uid, st_id, tgt_si)
				if cp_delta != 0:
					prev_txt += " (%s%d CP)" % ["+" if cp_delta > 0 else "", cp_delta]
				prev_col = Color(0.52, 0.96, 0.62) if (rep_g.is_empty() or cp_delta > 0) else (Color(1.0, 0.56, 0.46) if cp_delta < 0 else Color(1.0, 0.86, 0.44))
				var sel_af: String = str(sel_g.get("affix", ""))
				if GemSystem.BONUS_CAPS.has(sel_af):
					var cur_r: float = float(cap_status.get(sel_af, {}).get("raw", 0.0))
					var rep_v: float = (float(rep_g.get("val", 0.0)) * eff_tgt) if (not rep_g.is_empty() and str(rep_g.get("affix", "")) == sel_af) else 0.0
					var proj_v: float = cur_r + float(sel_g.get("val", 0.0)) * eff_tgt - rep_v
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
			host._style_outlined_label(prev_l, UITheme.FS_MIN, prev_col, 2)
			sel_info_vb.add_child(prev_l)

		var anv_h: float = 48.0
		var anv_fs: int = UITheme.FS_MIN
		if is_eq:
			var ueq_b: Button = host._make_btn(I18n.t("unequip_btn"), Vector2(0.0 if compact_gw else 84.0, anv_h), Color(0.42, 0.28, 0.16), anv_fs)
			ueq_b.clip_text = true
			ueq_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ueq_b.tooltip_text = ueq_b.text
			if compact_gw:
				ueq_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ueq_b.pressed.connect(func () -> void:
				var p_dict: Dictionary = GemSystem.presets.get(GemSystem.active_preset, {})
				var t_slots: Array = p_dict.get(st_id, [0, 0])
				for s_idx in range(t_slots.size()):
					if int(t_slots[s_idx]) == host._selected_gem_uid:
						GemSystem.unequip_slot(st_id, s_idx)
				AudioManager.play_sfx("click")
				open(host, false)
			)
			anvil_actions_hb.add_child(ueq_b)
		else:
			var eq_b: Button = host._make_btn(I18n.t("gem_equip_btn"), Vector2(0.0 if compact_gw else 84.0, anv_h), Color(0.20, 0.56, 0.28) if can_eq_now else Color(0.20, 0.22, 0.28), anv_fs)
			eq_b.clip_text = true
			eq_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			eq_b.disabled = not can_eq_now
			eq_b.tooltip_text = eq_b.text if can_eq_now else I18n.t("gem_slot2_locked_toast")
			if compact_gw:
				eq_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eq_b.pressed.connect(func () -> void:
				if GemSystem.equip_gem(host._selected_gem_uid, st_id):
					AudioManager.play_sfx("upgrade")
				open(host, false)
			)
			anvil_actions_hb.add_child(eq_b)

		var lb: Button = host._make_btn(I18n.t("unlock_btn" if is_lck else "lock_btn"), Vector2(0.0 if compact_gw else 90.0, anv_h), Color(0.62, 0.42, 0.12), anv_fs)
		lb.clip_text = true
		lb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lb.tooltip_text = lb.text
		if compact_gw:
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			GemSystem.toggle_lock(host._selected_gem_uid)
			open(host, false)
		)
		anvil_actions_hb.add_child(lb)

		var rf_g: Dictionary = GemSystem.get_gem_by_uid(host._selected_gem_uid)
		var rf_rarity: int = int(rf_g.get("rarity", 0))
		var rf_cost: int = GemSystem.get_reforge_cost(rf_rarity)
		var rf_b: Button = host._make_btn("%s (%d★)" % [I18n.t("reforge_gem"), rf_cost], Vector2(0.0 if compact_gw else 152.0, anv_h), Color(0.22, 0.46, 0.74), anv_fs)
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
			if GemSystem.reforge_gem(host._selected_gem_uid):
				AudioManager.play_gem_reforge_sfx(rf_rarity)
				open(host, false)
		)
		anvil_actions_hb.add_child(rf_b)
		if not is_lck and not is_eq:
			var sv_dust: int = GemSystem.get_salvage_value(rf_rarity)
			var salv_btn: Button = host._make_btn(I18n.tf("gem_salvage_fmt", [sv_dust]), Vector2(0.0 if compact_gw else 118.0, anv_h), Color(0.56, 0.22, 0.16), anv_fs)
			salv_btn.clip_text = true
			salv_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			salv_btn.tooltip_text = salv_btn.text
			if compact_gw:
				salv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			salv_btn.pressed.connect(func () -> void:
				var gained_d: int = GemSystem.salvage_gem(host._selected_gem_uid)
				if gained_d > 0:
					host._selected_gem_uid = 0
					AudioManager.play_sfx("sell")
					host._show_toast(I18n.tf("gem_salvaged_toast_fmt", [gained_d]), UITheme.LOOT_TEXT)
					open(host, false)
			)
			anvil_actions_hb.add_child(salv_btn)
	else:
		var tip_vb: VBoxContainer = VBoxContainer.new()
		tip_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		anvil_hb.add_child(tip_vb)

		var anv_t: Label = Label.new()
		anv_t.text = I18n.t("forge_anvil_title")
		host._style_outlined_label(anv_t, UITheme.FS_MIN, UITheme.LOOT_TEXT, 3)
		tip_vb.add_child(anv_t)

		var anv_d: Label = Label.new()
		anv_d.text = I18n.t("gem_vault_empty" if filtered.is_empty() else "forge_select_tip")
		host._style_outlined_label(anv_d, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 2)
		tip_vb.add_child(anv_d)


static func open_gacha_result(host, items: Array[Dictionary], is_gold_pull: bool = true) -> void:
	var vb: VBoxContainer = host._create_modal_card(I18n.t("gacha_reveal_title"), Vector2(980.0, 560.0), false)
	var hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
	hdr.add_child(host._make_res_chip("res://assets/ui/chest_silver.png", "🗝", str(GameData.silver_keys), Color(0.92, 0.95, 1.0)))
	hdr.add_child(host._make_res_chip("res://assets/ui/chest_gold.png", "🗝", str(GameData.gold_keys), Color(1.0, 0.84, 0.34)))

	var r_pill_bg: Array[Color] = [
		Color(0.34, 0.32, 0.30, 0.90),
		Color(0.14, 0.38, 0.68, 0.92),
		Color(0.46, 0.18, 0.68, 0.92),
		Color(0.76, 0.44, 0.08, 0.94),
		Color(0.80, 0.16, 0.20, 0.96)
	]
	var r_text_cols: Array[Color] = [UITheme.TEXT_PRIMARY, UITheme.ICE_TEXT, UITheme.ARCANE_TEXT, UITheme.LOOT_TEXT, UITheme.CRIMSON_TEXT]

	var compact_g: bool = _LayoutConstants.is_compact_h(host.get_viewport_rect().size)
	var gacha_sc: ScrollContainer = ScrollContainer.new()
	gacha_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gacha_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gacha_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(gacha_sc)

	if items.size() <= 1:
		var stage_c: CenterContainer = CenterContainer.new()
		stage_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gacha_sc.add_child(stage_c)

		var showcase_hb: HBoxContainer = HBoxContainer.new()
		showcase_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		showcase_hb.add_theme_constant_override("separation", 14 if compact_g else 26)
		stage_c.add_child(showcase_hb)

		var open_tex: Texture2D = host._get_tex("res://assets/ui/chest_open.png")
		if open_tex != null:
			var left_ch: CenterContainer = CenterContainer.new()
			var ch_sz: float = 64.0 if compact_g else 96.0
			left_ch.add_child(host._make_icon_rect(open_tex, Vector2(ch_sz, ch_sz)))
			showcase_hb.add_child(left_ch)

		if not items.is_empty():
			var g1: Dictionary = items[0]
			var r1: int = clampi(int(g1.get("rarity", 0)), 0, 4)
			var t1: String = str(g1.get("tower", "archer"))
			var gcol1: Color = GemSystem.RARITY_COLORS[r1]

			var ped: PanelContainer = PanelContainer.new()
			ped.custom_minimum_size = Vector2(280.0, 178.0) if compact_g else Vector2(330.0, 336.0)
			ped.add_theme_stylebox_override("panel", host._make_parchment_style(r1 >= 2, 12 if compact_g else 20, 8 if compact_g else 16))
			showcase_hb.add_child(ped)

			var pvb: VBoxContainer = VBoxContainer.new()
			pvb.alignment = BoxContainer.ALIGNMENT_CENTER
			pvb.add_theme_constant_override("separation", 4 if compact_g else 10)
			ped.add_child(pvb)

			var rp1: PanelContainer = PanelContainer.new()
			rp1.add_theme_stylebox_override("panel", UITheme.make_flat(r_pill_bg[r1], gcol1, 8, 2, 10 if compact_g else 14, 3 if compact_g else 4))
			pvb.add_child(rp1)

			var rl1: Label = Label.new()
			rl1.text = "✦ %s ✦" % GemSystem.get_rarity_name(r1)
			rl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			host._style_outlined_label(rl1, UITheme.FS_MIN if compact_g else UITheme.FS_BODY, UITheme.LOOT_TEXT if r1 >= 3 else UITheme.TEXT_PRIMARY, 3)
			rp1.add_child(rl1)

			var glow_c: CenterContainer = CenterContainer.new()
			pvb.add_child(glow_c)

			var gd_sz: float = 64.0 if compact_g else 96.0
			var glow_disc: PanelContainer = PanelContainer.new()
			glow_disc.custom_minimum_size = Vector2(gd_sz, gd_sz)
			glow_disc.add_theme_stylebox_override("panel", UITheme.make_flat(Color(gcol1.r, gcol1.g, gcol1.b, 0.28), gcol1, int(gd_sz * 0.5), 2, 6 if compact_g else 12, 6 if compact_g else 12))
			glow_c.add_child(glow_disc)
			if r1 >= 3:
				var g1_tw: Tween = glow_disc.create_tween().set_loops()
				g1_tw.tween_property(glow_disc, "modulate", Color(1.22, 1.18, 1.05), 0.75).set_trans(Tween.TRANS_SINE)
				g1_tw.tween_property(glow_disc, "modulate", Color.WHITE, 0.75).set_trans(Tween.TRANS_SINE)

			var gt1: Texture2D = host._get_gem_tex(r1)
			if gt1 != null:
				var gic: CenterContainer = CenterContainer.new()
				var gi_sz: float = 50.0 if compact_g else 72.0
				gic.add_child(host._make_icon_rect(gt1, Vector2(gi_sz, gi_sz)))
				glow_disc.add_child(gic)

			var tw_row1: HBoxContainer = HBoxContainer.new()
			tw_row1.alignment = BoxContainer.ALIGNMENT_CENTER
			tw_row1.add_theme_constant_override("separation", 8)
			pvb.add_child(tw_row1)

			var tw_ico1: Texture2D = host._get_tex(str(GameData.TOWERS[t1]["sprite"]))
			if tw_ico1 != null:
				tw_row1.add_child(host._make_icon_rect(tw_ico1, Vector2(22.0, 24.0) if compact_g else Vector2(32.0, 36.0)))

			var tnl1: Label = Label.new()
			tnl1.text = I18n.pick(GameData.TOWERS[t1], "name")
			tnl1.add_theme_font_size_override("font_size", UITheme.FS_MIN if compact_g else 17)
			tnl1.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			tw_row1.add_child(tnl1)

			var af_box1: PanelContainer = PanelContainer.new()
			af_box1.add_theme_stylebox_override("panel", UITheme.make_well(8 if compact_g else 12, 4 if compact_g else 8, UITheme.GOLD_MUTED, 8))
			pvb.add_child(af_box1)

			var afl1: Label = Label.new()
			afl1.text = GemSystem.format_gem_desc(g1)
			afl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			afl1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			afl1.add_theme_font_size_override("font_size", UITheme.FS_MIN if compact_g else UITheme.FS_BODY)
			afl1.add_theme_color_override("font_color", r_text_cols[r1])
			af_box1.add_child(afl1)
	else:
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
			tally_pill.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.24, 0.14, 0.07, 0.90), UITheme.GOLD_RIM, 8, 1, 10, 3))
			g10_vb.add_child(tally_pill)
			var tally_l: Label = Label.new()
			tally_l.text = I18n.tf("gacha_rarity_tally_fmt", ["  ·  ".join(tally_parts)])
			tally_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tally_l.clip_text = true
			tally_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			host._style_outlined_label(tally_l, UITheme.FS_MIN, UITheme.LOOT_TEXT, 2)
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
			ped_card.add_theme_stylebox_override("panel", host._make_parchment_style(r >= 2, 10, 8))
			grid.add_child(ped_card)

			var cvb: VBoxContainer = VBoxContainer.new()
			cvb.alignment = BoxContainer.ALIGNMENT_CENTER
			cvb.add_theme_constant_override("separation", 5)
			ped_card.add_child(cvb)

			var r_pill: PanelContainer = PanelContainer.new()
			r_pill.add_theme_stylebox_override("panel", UITheme.make_flat(r_pill_bg[r], gcol, 6, 1, 6, 2))
			cvb.add_child(r_pill)

			var r_lbl: Label = Label.new()
			r_lbl.text = GemSystem.get_rarity_name(r)
			r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			host._style_outlined_label(r_lbl, UITheme.FS_MIN, UITheme.LOOT_TEXT if r >= 3 else UITheme.TEXT_PRIMARY, 2)
			r_pill.add_child(r_lbl)

			var g_center: CenterContainer = CenterContainer.new()
			cvb.add_child(g_center)

			var d10_sz: float = 44.0 if compact_g else 68.0
			var disc: PanelContainer = PanelContainer.new()
			disc.custom_minimum_size = Vector2(d10_sz, d10_sz)
			disc.add_theme_stylebox_override("panel", UITheme.make_flat(Color(gcol.r, gcol.g, gcol.b, 0.26), gcol, int(d10_sz * 0.5), 2, 4 if compact_g else 6, 4 if compact_g else 6))
			g_center.add_child(disc)
			if r >= 3:
				var d_tw: Tween = disc.create_tween().set_loops()
				d_tw.tween_property(disc, "modulate", Color(1.22, 1.18, 1.05), 0.75).set_trans(Tween.TRANS_SINE)
				d_tw.tween_property(disc, "modulate", Color.WHITE, 0.75).set_trans(Tween.TRANS_SINE)

			var g_tex: Texture2D = host._get_gem_tex(r)
			if g_tex != null:
				var gc_in: CenterContainer = CenterContainer.new()
				var gt10_sz: float = 36.0 if compact_g else 56.0
				gc_in.add_child(host._make_icon_rect(g_tex, Vector2(gt10_sz, gt10_sz)))
				disc.add_child(gc_in)

			var tw_hb: HBoxContainer = HBoxContainer.new()
			tw_hb.alignment = BoxContainer.ALIGNMENT_CENTER
			tw_hb.add_theme_constant_override("separation", 4)
			cvb.add_child(tw_hb)

			var t_tex: Texture2D = host._get_tex(str(GameData.TOWERS[t_id]["sprite"]))
			if t_tex != null:
				tw_hb.add_child(host._make_icon_rect(t_tex, Vector2(16.0, 18.0) if compact_g else Vector2(20.0, 22.0)))

			var tnl: Label = Label.new()
			tnl.text = I18n.pick(GameData.TOWERS[t_id], "name")
			tnl.clip_text = true
			tnl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tnl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			tnl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			tw_hb.add_child(tnl)

			var afl: Label = Label.new()
			afl.text = GemSystem.format_gem_desc(g)
			afl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			afl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			afl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			afl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			afl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			afl.add_theme_color_override("font_color", r_text_cols[r])
			cvb.add_child(afl)

	# Bottom Action Bar
	var bot_hb: HBoxContainer = HBoxContainer.new()
	bot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_hb.add_theme_constant_override("separation", 16)
	vb.add_child(bot_hb)

	var g_btn_h: float = 48.0 if compact_g else 52.0
	var ok_b: Button = host._make_btn(I18n.t("gacha_collect"), Vector2(180.0 if compact_g else 210.0, g_btn_h), Color(0.22, 0.58, 0.28), UITheme.FS_MIN if compact_g else UITheme.FS_BODY)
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
			host._selected_gem_uid = int(best_g.get("uid", host._selected_gem_uid))
		open(host, false)
	)
	bot_hb.add_child(ok_b)

	if items.size() == 1:
		if is_gold_pull and GameData.gold_keys >= 1:
			var ag1_b: Button = host._make_btn(I18n.t("gacha_again_1"), Vector2(170.0 if compact_g else 190.0, g_btn_h), Color(0.62, 0.42, 0.12), UITheme.FS_MIN if compact_g else UITheme.FS_SMALL, host._get_tex("res://assets/ui/chest_gold.png"))
			ag1_b.clip_text = true
			ag1_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ag1_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [I18n.t("gacha_again_1"), GameData.gold_keys, 1])
			ag1_b.pressed.connect(func () -> void:
				if GameData.gold_keys > 0:
					GameData.gold_keys -= 1
					var res: Array[Dictionary] = GemSystem.open_chest(true, 1)
					AudioManager.play_sfx("chest_open")
					open_gacha_result(host, res, true)
			)
			bot_hb.add_child(ag1_b)
		elif (not is_gold_pull) and GameData.silver_keys >= 1:
			var ags_b: Button = host._make_btn(I18n.t("gacha_again_1"), Vector2(170.0 if compact_g else 190.0, g_btn_h), Color(0.22, 0.46, 0.72), UITheme.FS_MIN if compact_g else UITheme.FS_SMALL, host._get_tex("res://assets/ui/chest_silver.png"))
			ags_b.clip_text = true
			ags_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ags_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [I18n.t("gacha_again_1"), GameData.silver_keys, 1])
			ags_b.pressed.connect(func () -> void:
				if GameData.silver_keys > 0:
					GameData.silver_keys -= 1
					var res: Array[Dictionary] = GemSystem.open_chest(false, 1)
					AudioManager.play_sfx("chest_open")
					open_gacha_result(host, res, false)
			)
			bot_hb.add_child(ags_b)

	if GameData.gold_keys >= 10:
		var ag10_b: Button = host._make_btn(I18n.t("gacha_again_10"), Vector2(190.0 if compact_g else 220.0, g_btn_h), Color(0.68, 0.22, 0.18), UITheme.FS_MIN if compact_g else UITheme.FS_BODY, host._get_tex("res://assets/ui/chest_gold.png"))
		ag10_b.clip_text = true
		ag10_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ag10_b.tooltip_text = I18n.tf("gw_chest_keys_tip_fmt", [I18n.t("gacha_again_10"), GameData.gold_keys, 10])
		ag10_b.pressed.connect(func () -> void:
			if GameData.gold_keys >= 10:
				GameData.gold_keys -= 10
				var res: Array[Dictionary] = GemSystem.open_chest(true, 10)
				AudioManager.play_sfx("gacha_legend")
				open_gacha_result(host, res, true)
		)
		bot_hb.add_child(ag10_b)
