class_name ModalSettlement
extends RefCounted

const UITheme = preload("res://scripts/ui_theme.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")


static func open(host, kind: String, summary: Dictionary) -> void:
	host._active_pad_dialog_idx = -1
	var is_defeat: bool = (kind == "defeat")
	var title_key: String = "victory_title"
	if is_defeat:
		title_key = "defeat_title"
	elif kind == "endless_over":
		title_key = "endless_settle_title"
	elif kind == "vault_done":
		title_key = "vault_settle_title"
	var vb: VBoxContainer = host._create_modal_card(I18n.t(title_key), Vector2(880.0, 616.0), false)
	var vp_settle: Vector2 = host.get_viewport().get_visible_rect().size
	var compact_settle: bool = _LayoutConstants.is_compact_h(vp_settle) or _LayoutConstants.is_narrow_lobby(vp_settle)

	if kind == "victory":
		var v_grade_cur: String = str(summary.get("grade", ""))
		if v_grade_cur == "" or v_grade_cur in ["C", "B", "A"]:
			summary["grade"] = "S"
		var v_tkey_cur: String = str(summary.get("title_key", ""))
		if v_tkey_cur == "" or v_tkey_cur in ["rank_c", "rank_a"]:
			summary["title_key"] = "rank_s"

	# Top Heraldic Crest Showcase Plaque
	var crest_stage: PanelContainer = PanelContainer.new()
	crest_stage.custom_minimum_size = Vector2(0.0, 92.0 if compact_settle else 112.0)
	if is_defeat:
		crest_stage.add_theme_stylebox_override("panel", host._make_abyss_parchment_style(18, 10))
	else:
		crest_stage.add_theme_stylebox_override("panel", host._make_wood_dock_style(18, 10))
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
		host._style_outlined_label(grade_lbl, 30, UITheme.LOOT_TEXT, 4)
		left_wing.add_child(grade_lbl)

		var rtitle_lbl: Label = Label.new()
		rtitle_lbl.text = I18n.t(str(summary.get("title_key", "rank_a")))
		rtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		host._style_outlined_label(rtitle_lbl, UITheme.FS_SMALL, UITheme.TEXT_PRIMARY, 3)
		left_wing.add_child(rtitle_lbl)
	elif kind == "vault_done":
		var v_gold: int = int(summary.get("vault_gold", 0))
		var v_rk: Dictionary = Arena.get_vault_rank_info(v_gold, host.arena.chapter_tier if host.arena != null else 0)
		var v_grade: String = str(summary.get("grade", v_rk.get("grade", "A")))
		var v_tkey: String = str(summary.get("title_key", v_rk.get("title_key", "rank_a")))
		var v_col: Color = v_rk.get("color", UITheme.LOOT_TEXT)
		var vg_lbl: Label = Label.new()
		vg_lbl.text = "[ %s ]  +%dG" % [v_grade, v_gold]
		vg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		host._style_outlined_label(vg_lbl, 22 if compact_settle else 26, v_col, 4)
		left_wing.add_child(vg_lbl)
		var vt_lbl: Label = Label.new()
		vt_lbl.text = I18n.t(v_tkey)
		vt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		host._style_outlined_label(vt_lbl, UITheme.FS_MIN if compact_settle else UITheme.FS_SMALL, UITheme.TEXT_PRIMARY, 3)
		left_wing.add_child(vt_lbl)
	elif is_defeat:
		var sk_tex: Texture2D = host._get_tex("res://assets/ui/kr2_mutator_skull.png")
		if sk_tex != null:
			var sk_c: CenterContainer = CenterContainer.new()
			sk_c.add_child(host._make_icon_rect(sk_tex, Vector2(56.0, 56.0)))
			left_wing.add_child(sk_c)
	else:
		var star_c: CenterContainer = CenterContainer.new()
		star_c.add_child(host._make_star_row(3, 3, 30.0 if compact_settle else 34.0, 5))
		left_wing.add_child(star_c)
		var v_rank_lbl: Label = Label.new()
		v_rank_lbl.text = I18n.tf("settle_victory_grade_fmt", [str(summary.get("grade", "S")), I18n.t(str(summary.get("title_key", "rank_s")))])
		v_rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		host._style_outlined_label(v_rank_lbl, UITheme.FS_MIN, UITheme.LOOT_TEXT, 2)
		left_wing.add_child(v_rank_lbl)

	# Centerpiece Heraldic Crest
	var crest_path: String = "res://assets/ui/kr2_defeat_crest.png" if is_defeat else "res://assets/ui/kr2_victory_crest.png"
	var main_crest_tex: Texture2D = host._get_tex(crest_path)
	if main_crest_tex == null:
		main_crest_tex = host._get_tex("res://assets/ui/crest_gold.png")
	if main_crest_tex != null:
		var c_wrap: CenterContainer = CenterContainer.new()
		c_wrap.add_child(host._make_icon_rect(main_crest_tex, Vector2(104.0, 62.0) if compact_settle else Vector2(168.0, 100.0)))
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
	host._style_outlined_label(stg_lbl, UITheme.FS_MIN if compact_settle else UITheme.FS_BODY, UITheme.LOOT_TEXT if not is_defeat else UITheme.TEXT_PRIMARY, 3)
	right_wing.add_child(stg_lbl)

	var commander_id: String = str(host.arena.hero.get("id", GameData.selected_hero)) if host.arena != null else GameData.selected_hero
	var commander: Dictionary = GameData.HEROES.get(commander_id, GameData.HEROES.blademaster)
	var commander_tex: Texture2D = host._get_tex(str(commander.get("portrait", "")))
	if commander_tex != null:
		var portrait_holder: CenterContainer = CenterContainer.new()
		portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var commander_icon: TextureRect = host._make_icon_rect(commander_tex, Vector2(40.0, 40.0) if compact_settle else Vector2(48.0, 48.0))
		commander_icon.name = "SettlementPortrait"
		commander_icon.tooltip_text = I18n.pick(commander, "name")
		portrait_holder.add_child(commander_icon)
		right_wing.add_child(portrait_holder)

	if kind == "vault_done":
		var vd_lbl: Label = Label.new()
		vd_lbl.text = I18n.tf("vault_score_fmt", [int(summary.get("vault_gold", 0))])
		vd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vd_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		host._style_outlined_label(vd_lbl, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 3)
		right_wing.add_child(vd_lbl)
	elif not is_defeat:
		var cp_now: Label = Label.new()
		cp_now.text = "✦ %s %d" % [I18n.t("cp_label"), GameData.get_combat_power()]
		cp_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		host._style_outlined_label(cp_now, UITheme.FS_MIN, Color(0.66, 1.0, 0.70), 3)
		right_wing.add_child(cp_now)
	else:
		var ch_idx_d: int = clampi(host.arena.chapter_tier if host.arena != null else host.selected_chapter, 0, GameData.CHAPTERS.size() - 1)
		var rec_cp_d: int = int(GameData.CHAPTERS[ch_idx_d].get("rec_cp", 1200))
		var cur_cp_d: int = GameData.get_combat_power()
		var dcp_lbl: Label = Label.new()
		dcp_lbl.text = I18n.tf("settle_defeat_cp_fmt", [cur_cp_d, rec_cp_d])
		dcp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dcp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dcp_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		dcp_lbl.tooltip_text = I18n.t("settle_defeat_tip")
		host._style_outlined_label(dcp_lbl, UITheme.FS_MIN, Color(1.0, 0.78, 0.44) if cur_cp_d < rec_cp_d else Color(0.66, 1.0, 0.70), 3)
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
		["res://assets/sprites/loot/loot_rune.png", I18n.t("loot_souls_name"), "◈ +%d" % int(summary.get("souls", 0)), UITheme.ARCANE_TEXT, int(summary.get("souls", 0))],
		["res://assets/ui/kr2_star_full.png", I18n.t("loot_dust_name"), "★ +%d" % int(summary.get("dust", 0)), UITheme.LOOT_TEXT, int(summary.get("dust", 0))],
		["res://assets/ui/chest_silver.png", I18n.t("loot_silver_name"), "+%d" % int(summary.get("silver_keys", 0)), UITheme.ICE_TEXT, int(summary.get("silver_keys", 0))],
		["res://assets/ui/chest_gold.png", I18n.t("loot_gold_name"), "+%d" % int(summary.get("gold_keys", 0)), UITheme.CRIMSON_TEXT, int(summary.get("gold_keys", 0))]
	]
	for sd in spoil_defs:
		var sp_card: PanelContainer = PanelContainer.new()
		sp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sp_card.mouse_filter = Control.MOUSE_FILTER_PASS
		sp_card.tooltip_text = "%s: %s" % [str(sd[1]), str(sd[2])]
		sp_card.add_theme_stylebox_override("panel", host._make_parchment_style(not is_defeat, 8 if compact_settle else 10, 6 if compact_settle else 7))
		if int(sd[4]) <= 0:
			sp_card.modulate.a = 0.56
		spoils_hb.add_child(sp_card)

		var svb: VBoxContainer = VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 3 if compact_settle else 4)
		sp_card.add_child(svb)

		var s_tex: Texture2D = host._get_tex(str(sd[0]))
		if s_tex != null:
			var sc: CenterContainer = CenterContainer.new()
			sc.add_child(host._make_icon_rect(s_tex, Vector2(30.0, 30.0) if compact_settle else Vector2(38.0, 38.0)))
			svb.add_child(sc)

		var snl: Label = Label.new()
		snl.text = str(sd[1])
		snl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		snl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		snl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		svb.add_child(snl)

		var svl: Label = Label.new()
		svl.text = str(sd[2])
		svl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		svl.add_theme_font_size_override("font_size", UITheme.FS_BODY if compact_settle else 20)
		svl.add_theme_color_override("font_color", sd[3])
		svb.add_child(svl)

	if kind == "endless_over" and summary.has("new_waves") and int(summary.get("new_waves", 1)) <= 0:
		var zp_pill: PanelContainer = PanelContainer.new()
		zp_pill.add_theme_stylebox_override("panel", UITheme.make_well(10, 5, UITheme.LOOT_RIM, 8))
		set_body.add_child(zp_pill)
		var zp_l: Label = Label.new()
		zp_l.text = I18n.t("endless_zero_progress_tip")
		zp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		zp_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		host._style_outlined_label(zp_l, UITheme.FS_MIN, UITheme.TEXT_WARM_AMBER, 2)
		zp_pill.add_child(zp_l)

	var s_asc: int = int(summary.get("asc_lv", 0))
	var s_mut: int = int(summary.get("mutator_count", 0))
	if s_asc > 0 or s_mut > 0:
		var mod_parts: PackedStringArray = PackedStringArray()
		if s_asc > 0:
			mod_parts.append(I18n.tf("settle_mod_asc_fmt", [s_asc, Arena.get_ascension_reward_pct(s_asc)]))
		if s_mut > 0:
			mod_parts.append(I18n.tf("settle_mod_mut_fmt", [s_mut, int(summary.get("souls_mul_pct", 0)), int(summary.get("dust_mul_pct", 0))]))
		var mod_pill: PanelContainer = PanelContainer.new()
		mod_pill.add_theme_stylebox_override("panel", UITheme.make_well(10, 4, UITheme.GOLD_RIM, 8))
		set_body.add_child(mod_pill)
		var mod_l: Label = Label.new()
		mod_l.text = "  ·  ".join(mod_parts)
		mod_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mod_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		host._style_outlined_label(mod_l, UITheme.FS_MIN, UITheme.LOOT_TEXT, 2)
		mod_pill.add_child(mod_l)

	# Run-Context Summary Pill (Mythics / Bonds / Relics / Anomaly)
	var s_myth: int = int(summary.get("mythic_count", 0))
	var s_bond: int = int(summary.get("bond_count", 0))
	var s_rel: int = int(summary.get("relic_count", 0))
	var rel_unique: int = 0
	var rel_extra: int = 0
	var rel_abyss: int = 0
	if host.arena != null and not host.arena.relics_owned.is_empty():
		for rk_s in host.arena.relics_owned.keys():
			var rk_str: String = str(rk_s)
			if rk_str == "xp_overdrive":
				continue
			var rlv_s: int = int(host.arena.relics_owned[rk_s])
			if rlv_s <= 0:
				continue
			if rk_str.begins_with("abyss_"):
				rel_abyss += rlv_s
			else:
				rel_unique += 1
				rel_extra += maxi(0, rlv_s - 1)
	var rel_disp: String = str(s_rel)
	if rel_unique > 0 or rel_abyss > 0:
		if rel_extra > 0 and rel_abyss > 0:
			rel_disp = I18n.tf("settle_relic_upg_abyss_fmt", [rel_unique, rel_extra, rel_abyss])
		elif rel_extra > 0:
			rel_disp = I18n.tf("settle_relic_upg_fmt", [rel_unique, rel_extra])
		elif rel_abyss > 0:
			rel_disp = I18n.tf("settle_relic_abyss_only_fmt", [rel_unique, rel_abyss])
		else:
			rel_disp = "%d/5" % rel_unique
	var s_anom: String = str(summary.get("active_anomaly", ""))
	var s_top_star: int = int(summary.get("top_star_lv", 0))
	var s_top_id: String = str(summary.get("top_star_id", ""))
	var s_top_m: bool = bool(summary.get("top_star_mythic", false))
	if s_myth > 0 or s_bond > 0 or s_rel > 0 or s_anom != "" or s_top_star > 0:
		var ctx_parts: PackedStringArray = PackedStringArray()
		ctx_parts.append(I18n.tf("settle_build_summary_ext_fmt", [s_myth, s_bond, rel_disp]))
		if s_top_star > 0 and s_top_id != "":
			var ts_nm: String = I18n.pick(GameData.MYTHIC_TOWERS[s_top_id], "name") if (s_top_m and GameData.MYTHIC_TOWERS.has(s_top_id)) else (I18n.pick(GameData.TOWERS[s_top_id], "name") if GameData.TOWERS.has(s_top_id) else s_top_id)
			ctx_parts.append(I18n.tf("settle_top_star_fmt", [s_top_star, ts_nm]))
		if s_anom in ["blood", "rift", "soul"]:
			var anom_lbl: String = I18n.t("anom_" + s_anom + "_short").replace(" ▸", "").strip_edges()
			ctx_parts.append(I18n.tf("settle_anom_fmt", [anom_lbl]))
		var ctx_pill: PanelContainer = PanelContainer.new()
		ctx_pill.mouse_filter = Control.MOUSE_FILTER_PASS
		ctx_pill.add_theme_stylebox_override("panel", UITheme.make_well(10, 4, UITheme.GOLD_MUTED, 8))
		set_body.add_child(ctx_pill)
		var ctx_l: Label = Label.new()
		ctx_l.text = "  ·  ".join(ctx_parts)
		ctx_pill.tooltip_text = ctx_l.text
		ctx_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ctx_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		host._style_outlined_label(ctx_l, UITheme.FS_MIN, Color(0.92, 0.88, 0.78), 2)
		ctx_pill.add_child(ctx_l)

	# Damage Contribution Breakdown Bar
	var total_dmg: float = float(summary.get("total_dmg", 0.0))
	var dmg_list: Array = summary.get("damage_breakdown", [])
	if total_dmg > 0.0 and not dmg_list.is_empty():
		var dmg_card: PanelContainer = PanelContainer.new()
		dmg_card.add_theme_stylebox_override("panel", host._make_parchment_style(false, 12, 8))
		set_body.add_child(dmg_card)
		var dvb_s: VBoxContainer = VBoxContainer.new()
		dvb_s.add_theme_constant_override("separation", 6)
		dmg_card.add_child(dvb_s)
		var dhdr: HBoxContainer = HBoxContainer.new()
		dhdr.add_theme_constant_override("separation", 10)
		dvb_s.add_child(dhdr)
		var dhl: Label = Label.new()
		dhl.text = I18n.t("settle_dmg_hdr")
		dhl.size_flags_horizontal = Control.SIZE_EXPAND_FILL if compact_settle else Control.SIZE_SHRINK_BEGIN
		dhl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		dhl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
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
		mvp_pill.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.LOOT_BG, UITheme.GOLD_RIM, 7, 1, 10, 2))
		var mvp_l: Label = Label.new()
		if mvp_spent > 0:
			mvp_l.text = I18n.tf("settle_mvp_eff_fmt", [mvp_disp, host._fmt_compact_num(mvp_dmg / float(mvp_spent))])
		else:
			mvp_l.text = I18n.tf("settle_mvp_share_fmt", [mvp_disp, int(round(clampf(mvp_dmg / total_dmg, 0.0, 1.0) * 100.0))])
		mvp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mvp_l.clip_text = true
		mvp_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mvp_pill.mouse_filter = Control.MOUSE_FILTER_PASS
		mvp_pill.tooltip_text = mvp_l.text
		host._style_outlined_label(mvp_l, UITheme.FS_MIN, UITheme.LOOT_TEXT, 2)
		mvp_pill.add_child(mvp_l)
		mvp_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if compact_settle:
			dvb_s.add_child(mvp_pill)
		else:
			mvp_pill.custom_minimum_size = Vector2(220.0, 0.0)
			dhdr.add_child(mvp_pill)
		var dtot_s: String = host._fmt_compact_num(total_dmg)
		var dtr: Label = Label.new()
		dtr.text = "✦ %s" % dtot_s
		dtr.size_flags_horizontal = Control.SIZE_SHRINK_END
		dtr.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		dtr.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
		dhdr.add_child(dtr)
		var bar_trough: PanelContainer = PanelContainer.new()
		bar_trough.custom_minimum_size = Vector2(0.0, 14.0)
		bar_trough.add_theme_stylebox_override("panel", UITheme.make_well(2, 2, UITheme.GOLD_MUTED, 6))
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
			var dval_s: String = host._fmt_compact_num(dval)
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
			leg_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			leg_l.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			leg_hb.add_child(leg_l)
			leg_flow.add_child(leg_hb)

	# Highlighted Bonus Gem Banner (if dropped)
	var bonus_gem_str: String = str(summary.get("bonus_gem", ""))
	if bonus_gem_str != "":
		var bg_card: PanelContainer = PanelContainer.new()
		bg_card.add_theme_stylebox_override("panel", host._make_parchment_style(true, 16, 8))
		set_body.add_child(bg_card)

		var bg_hb: HBoxContainer = HBoxContainer.new()
		bg_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		bg_hb.add_theme_constant_override("separation", 10)
		bg_card.add_child(bg_hb)

		var g3_tex: Texture2D = host._get_gem_tex(clampi(int(summary.get("bonus_gem_rarity", 3)), 1, 4))
		if g3_tex != null:
			bg_hb.add_child(host._make_icon_rect(g3_tex, Vector2(34.0, 34.0)))

		var bg_lbl: Label = Label.new()
		bg_lbl.text = I18n.tf("settle_bonus_gem_fmt", [bonus_gem_str])
		bg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bg_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN if compact_settle else UITheme.FS_SMALL)
		bg_lbl.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
		bg_hb.add_child(bg_lbl)

	# Bottom Big Glossy Action Buttons
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8 if compact_settle else 16)
	vb.add_child(hb)

	var set_btn_h: float = 48.0 if compact_settle else 52.0
	var set_btn_w: float = 0.0 if compact_settle else 210.0
	var set_btn_fs: int = UITheme.FS_MIN if compact_settle else UITheme.FS_BODY
	var advise_camp_first: bool = false
	if kind == "victory":
		var end_b: Button = host._make_btn(I18n.t("enter_endless"), Vector2(set_btn_w, set_btn_h), Color(0.68, 0.22, 0.18), set_btn_fs)
		end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end_b.clip_text = true
		end_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		end_b.tooltip_text = end_b.text
		end_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("horn")
			host._clear_modals()
			host.arena.continue_endless()
		)
		hb.add_child(end_b)
		var next_ch: int = host.arena.chapter_tier + 1
		if next_ch < GameData.CHAPTERS.size() and GameData.is_chapter_unlocked(next_ch):
			var cur_cp_s: int = GameData.get_combat_power()
			var next_rec_cp: int = int(GameData.CHAPTERS[next_ch].get("rec_cp", 2000))
			var binfo_s: Dictionary = host._compute_lobby_badges(true)
			var has_camp_upgrades: bool = (
				int(binfo_s.get("key_total", 0)) > 0
				or int(binfo_s.get("shrine_ready", 0)) > 0
				or bool(binfo_s.get("signin_ready", false))
				or bool(binfo_s.get("patrol_ready", false))
			)
			advise_camp_first = (cur_cp_s < int(next_rec_cp * 0.95)) and has_camp_upgrades
			var nxt_txt: String = I18n.tf("next_chapter_rec_fmt", [next_rec_cp]) if advise_camp_first else I18n.t("next_chapter_btn")
			var nxt_col: Color = Color(0.32, 0.36, 0.44) if advise_camp_first else Color(0.22, 0.58, 0.28)
			var nxt_b: Button = host._make_btn(nxt_txt, Vector2(set_btn_w, set_btn_h), nxt_col, UITheme.FS_SMALL if (advise_camp_first and not compact_settle) else set_btn_fs)
			nxt_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nxt_b.clip_text = true
			nxt_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nxt_b.tooltip_text = I18n.tf("next_chapter_rec_tip_fmt", [next_rec_cp, cur_cp_s]) if advise_camp_first else nxt_b.text
			nxt_b.pressed.connect(func () -> void:
				AudioManager.play_sfx("horn")
				host.selected_chapter = next_ch
				host._enter_battle(next_ch, false, false)
			)
			hb.add_child(nxt_b)
	elif kind == "endless_over":
		var re_end_b: Button = host._make_btn(I18n.t("retry_endless_btn"), Vector2(set_btn_w, set_btn_h), Color(0.68, 0.22, 0.18), set_btn_fs)
		re_end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		re_end_b.clip_text = true
		re_end_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		re_end_b.tooltip_text = re_end_b.text
		re_end_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("horn")
			host._enter_battle(host.arena.chapter_tier, true, false)
		)
		hb.add_child(re_end_b)
	elif kind == "vault_done" and GameData.vault_tickets > 0:
		var v_again_b: Button = host._make_btn(I18n.tf("vault_again_fmt", [GameData.vault_tickets]), Vector2(set_btn_w, set_btn_h), Color(0.72, 0.48, 0.14), set_btn_fs)
		v_again_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_again_b.clip_text = true
		v_again_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v_again_b.tooltip_text = v_again_b.text
		v_again_b.pressed.connect(func () -> void:
			if GameData.vault_tickets > 0:
				GameData.vault_tickets -= 1
				GameData.save_data()
				AudioManager.play_sfx("coin")
				host._enter_battle(host.arena.chapter_tier, false, true)
		)
		hb.add_child(v_again_b)
	elif is_defeat:
		var ret_b: Button = host._make_btn(I18n.t("retry_battle"), Vector2(set_btn_w, set_btn_h), Color(0.22, 0.58, 0.28), set_btn_fs)
		ret_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_b.clip_text = true
		ret_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ret_b.tooltip_text = ret_b.text
		ret_b.pressed.connect(func () -> void:
			AudioManager.play_sfx("click")
			host._enter_battle(host.arena.chapter_tier, false, false)
		)
		hb.add_child(ret_b)

	var lob_key: String = "back_lobby" if is_defeat else ("back_lobby_upgrade" if advise_camp_first else "back_lobby_win")
	var lob_col: Color = Color(0.20, 0.62, 0.30) if advise_camp_first else Color(0.22, 0.46, 0.74)
	var lob_b: Button = host._make_btn(I18n.t(lob_key), Vector2(set_btn_w, set_btn_h), lob_col, UITheme.FS_SMALL if (advise_camp_first and not compact_settle) else set_btn_fs)
	lob_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lob_b.clip_text = true
	lob_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lob_b.tooltip_text = lob_b.text
	lob_b.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -4.0)
		host._show_lobby()
	)
	hb.add_child(lob_b)
