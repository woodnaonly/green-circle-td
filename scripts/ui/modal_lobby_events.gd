class_name ModalLobbyEvents
extends RefCounted

const UITheme = preload("res://scripts/ui_theme.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")


static func open_patrol(host) -> void:
	var vb: VBoxContainer = host._create_modal_card(I18n.t("patrol_btn"), Vector2(820.0, 500.0), true)
	host._add_close_header_btn(vb)

	var is_short_p: bool = _LayoutConstants.is_compact_h(host.get_viewport_rect().size)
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
	banner_frame.add_theme_stylebox_override("panel", UITheme.make_flat(UITheme.OBSIDIAN_DEEP, UITheme.GOLD_RIM, 12, 2, 0, 0))
	patrol_body.add_child(banner_frame)

	var dio_stage: Control = Control.new()
	dio_stage.custom_minimum_size = Vector2(0.0, ban_h)
	banner_frame.add_child(dio_stage)

	var camp_tex: Texture2D = host._get_tex("res://assets/ui/kr2_campfire_banner.png")
	if camp_tex == null:
		camp_tex = host._get_tex("res://assets/maps/tile_grass.png")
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
	var h_anim: Texture2D = host._get_strip_icon(str(hmeta["anim"]))
	if h_anim != null:
		var hc: CenterContainer = CenterContainer.new()
		var h_sz_p: float = 68.0 if is_short_p else 92.0
		hc.add_child(host._make_icon_rect(h_anim, Vector2(h_sz_p, h_sz_p)))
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
	host._style_outlined_label(cap_title, UITheme.FS_SMALL if is_short_p else 19, UITheme.LOOT_TEXT, 4)
	cap_vb.add_child(cap_title)

	var cap_sub: Label = Label.new()
	cap_sub.text = I18n.t("patrol_desc")
	cap_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._style_outlined_label(cap_sub, UITheme.FS_MIN, UITheme.TEXT_PRIMARY, 3)
	cap_vb.add_child(cap_sub)

	var pat_prev: Dictionary = GameData.preview_patrol_rewards()
	var sec_p: int = int(pat_prev.get("sec", GameData.get_patrol_elapsed_sec()))
	var mins: int = sec_p / 60
	var ch_prog_p: int = int(pat_prev.get("ch_prog", 0))
	var est_souls: int = int(pat_prev.get("souls", 0))
	var est_dust: int = int(pat_prev.get("dust", 0))
	var est_silver: int = int(pat_prev.get("silver", 0))
	var est_gem_r: int = int(pat_prev.get("gem_rarity", -1)) if bool(pat_prev.get("has_gem", false)) else -1

	var mid_hb: HBoxContainer = HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 12)
	mid_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	patrol_body.add_child(mid_hb)

	var hg_card: PanelContainer = PanelContainer.new()
	hg_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hg_card.size_flags_stretch_ratio = 1.25
	hg_card.add_theme_stylebox_override("panel", host._make_parchment_style(true, 16, 12))
	mid_hb.add_child(hg_card)

	var hg_vb: VBoxContainer = VBoxContainer.new()
	hg_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hg_vb.add_theme_constant_override("separation", 8)
	hg_card.add_child(hg_vb)

	var hg_top: HBoxContainer = HBoxContainer.new()
	hg_top.add_theme_constant_override("separation", 12)
	hg_vb.add_child(hg_top)

	var hg_tex: Texture2D = host._get_tex("res://assets/ui/kr2_hourglass.png")
	if hg_tex != null:
		var hg_sz: float = 38.0 if is_short_p else 54.0
		hg_top.add_child(host._make_icon_rect(hg_tex, Vector2(hg_sz, hg_sz)))

	var hg_txt_vb: VBoxContainer = VBoxContainer.new()
	hg_txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hg_txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hg_top.add_child(hg_txt_vb)

	var h_tl: Label = Label.new()
	h_tl.text = I18n.t("patrol_time_title")
	h_tl.clip_text = true
	h_tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h_tl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	h_tl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	hg_txt_vb.add_child(h_tl)

	var h_vl: Label = Label.new()
	h_vl.text = I18n.tf("patrol_mins_fmt", [mins])
	h_vl.clip_text = true
	h_vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h_vl.add_theme_font_size_override("font_size", 17 if is_short_p else UITheme.FS_TITLE)
	h_vl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	hg_txt_vb.add_child(h_vl)

	var bar_frame: PanelContainer = PanelContainer.new()
	bar_frame.custom_minimum_size = Vector2(0.0, 22.0)
	bar_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	bar_frame.tooltip_text = I18n.tf("patrol_bar_tip_fmt", [mini(720, mins), int(round(clampf(float(mins) * 100.0 / 720.0, 0.0, 100.0)))])
	bar_frame.add_theme_stylebox_override("panel", UITheme.make_well(3, 3, UITheme.GOLD_RIM, 8))
	hg_vb.add_child(bar_frame)

	var hg_bar: ProgressBar = ProgressBar.new()
	hg_bar.custom_minimum_size = Vector2(0.0, 16.0)
	hg_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hg_bar.max_value = 720.0
	hg_bar.value = clampf(float(mins), 0.0, 720.0)
	hg_bar.show_percentage = false
	hg_bar.add_theme_stylebox_override("background", UITheme.make_well(0, 0, UITheme.GOLD_MUTED, 6))
	hg_bar.add_theme_stylebox_override("fill", UITheme.make_flat(Color(0.92, 0.68, 0.16, 0.96), Color(1.0, 0.92, 0.48), 6, 1, 0, 0))
	bar_frame.add_child(hg_bar)

	var rate_l: Label = Label.new()
	rate_l.text = I18n.t("patrol_rate_tip")
	rate_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rate_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	rate_l.add_theme_color_override("font_color", UITheme.EMERALD_TEXT)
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
		bonus_prev_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		bonus_prev_l.add_theme_color_override("font_color", UITheme.ARCANE_TEXT)
		hg_vb.add_child(bonus_prev_l)
	var next_m_min: int = -1
	var next_m_txt: String = ""
	if mins < 15:
		next_m_min = 15 - mins
		next_m_txt = "❖ " + GemSystem.get_rarity_name(0)
	elif mins < 90:
		next_m_min = 90 - mins
		next_m_txt = "❖ %s" % GemSystem.get_rarity_name(1)
	elif mins < 180:
		next_m_min = 180 - mins
		next_m_txt = ("❖ %s · 🗝 +1" % GemSystem.get_rarity_name(2)) if ch_prog_p >= 2 else "🗝 +1"
	elif mins < 360:
		next_m_min = 360 - mins
		next_m_txt = ("❖ %s · 🗝 +2" % GemSystem.get_rarity_name(2)) if ch_prog_p < 2 else "🗝 +2"
	elif ch_prog_p >= 3 and mins < 660:
		next_m_min = 660 - mins
		next_m_txt = "❖ " + GemSystem.get_rarity_name(3)
	if next_m_min > 0:
		var next_m_l: Label = Label.new()
		next_m_l.text = I18n.tf("patrol_next_milestone_fmt", [next_m_min, next_m_txt])
		next_m_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_m_l.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		next_m_l.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		hg_vb.add_child(next_m_l)

	var crates_hb: HBoxContainer = HBoxContainer.new()
	crates_hb.add_theme_constant_override("separation", 10)
	crates_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crates_hb.size_flags_stretch_ratio = 1.05
	mid_hb.add_child(crates_hb)

	var crate_specs: Array = [
		["res://assets/sprites/loot/loot_rune.png", I18n.t("loot_souls_name"), "◈ +%d" % est_souls, UITheme.ARCANE_TEXT],
		["res://assets/ui/kr2_star_full.png", I18n.t("loot_dust_name"), "★ +%d" % est_dust, UITheme.LOOT_TEXT]
	]
	for cs in crate_specs:
		var cc: PanelContainer = PanelContainer.new()
		cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cc.mouse_filter = Control.MOUSE_FILTER_PASS
		cc.tooltip_text = "%s: %s" % [str(cs[1]), str(cs[2])]
		if sec_p < 300:
			cc.modulate.a = 0.62
		cc.add_theme_stylebox_override("panel", host._make_parchment_style(false, 12, 10))
		crates_hb.add_child(cc)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 6)
		cc.add_child(cvb)

		var c_tex: Texture2D = host._get_tex(str(cs[0]))
		if c_tex != null:
			var ic_c: CenterContainer = CenterContainer.new()
			var cr_sz: float = 34.0 if is_short_p else 48.0
			ic_c.add_child(host._make_icon_rect(c_tex, Vector2(cr_sz, cr_sz)))
			cvb.add_child(ic_c)

		var c_nm: Label = Label.new()
		c_nm.text = str(cs[1])
		c_nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_nm.clip_text = true
		c_nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		c_nm.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		c_nm.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		cvb.add_child(c_nm)

		var c_val: Label = Label.new()
		c_val.text = str(cs[2])
		c_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_val.clip_text = true
		c_val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		c_val.add_theme_font_size_override("font_size", 20)
		c_val.add_theme_color_override("font_color", cs[3])
		cvb.add_child(c_val)

	var bot_c: CenterContainer = CenterContainer.new()
	vb.add_child(bot_c)

	var cb: Button = host._make_btn(I18n.t("patrol_claim_btn"), Vector2(240.0, 48.0) if is_short_p else Vector2(280.0, 52.0), Color(0.22, 0.58, 0.28), UITheme.FS_MIN if is_short_p else UITheme.FS_BODY)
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
			host._show_toast("+%d◈  +%d★%s%s" % [int(r["souls"]), int(r["dust"]), k_s, g_s])
			host._close_modal_and_resume()
	)
	bot_c.add_child(cb)


static func open_carnival(host, animate: bool = true) -> void:
	var vb: VBoxContainer = host._create_modal_card(I18n.t("carnival_btn"), Vector2(1080.0, 470.0), true, animate)
	host._add_close_header_btn(vb)

	var vp_c: Vector2 = host.get_viewport_rect().size
	var is_compact_c: bool = _LayoutConstants.is_medium(vp_c) or _LayoutConstants.is_compact_h(vp_c)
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

	var silver_tex: Texture2D = host._get_tex("res://assets/ui/chest_silver.png")
	var gold_tex: Texture2D = host._get_tex("res://assets/ui/chest_gold.png")
	var open_tex: Texture2D = host._get_tex("res://assets/ui/chest_open.png")

	for d in range(1, 8):
		var clm: bool = GameData.carnival_claimed_days.has(d)
		var avail: bool = (d == GameData.carnival_day and not clm)
		var is_grand: bool = (d == 7)

		var dc: PanelContainer = PanelContainer.new()
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dc.size_flags_stretch_ratio = 1.45 if is_grand else 1.0
		if is_compact_c:
			dc.custom_minimum_size = Vector2(156.0 if is_grand else 120.0, 0.0)
		dc.add_theme_stylebox_override("panel", host._make_parchment_style(avail or is_grand, 8, 5 if is_compact_c else 10))
		hb.add_child(dc)

		var dvb: VBoxContainer = VBoxContainer.new()
		dvb.add_theme_constant_override("separation", 3 if is_compact_c else 6)
		dc.add_child(dvb)

		var day_pill: PanelContainer = PanelContainer.new()
		if is_grand:
			day_pill.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.68, 0.22, 0.16, 0.94), Color(0.98, 0.80, 0.30), 7, 1, 6, 4))
		elif avail:
			day_pill.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.20, 0.56, 0.26, 0.94), Color(0.92, 0.82, 0.34), 7, 1, 6, 4))
		else:
			day_pill.add_theme_stylebox_override("panel", UITheme.make_well(6, 4, UITheme.GOLD_RIM, 7))
		dvb.add_child(day_pill)

		var dl: Label = Label.new()
		dl.text = I18n.t("carnival_day7_title") if is_grand else I18n.tf("carnival_day_fmt", [d])
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.clip_text = true
		dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dl.mouse_filter = Control.MOUSE_FILTER_PASS
		dl.tooltip_text = dl.text
		host._style_outlined_label(dl, UITheme.FS_MIN, UITheme.LOOT_TEXT if (is_grand or avail) else UITheme.TEXT_PRIMARY, 3)
		day_pill.add_child(dl)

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
				art_hb.add_child(host._make_icon_rect(open_tex, Vector2(64.0, 64.0) * c_sc))
			var g3: Texture2D = host._get_gem_tex(3)
			if g3 != null:
				art_hb.add_child(host._make_icon_rect(g3, Vector2(42.0, 42.0) * c_sc))
		elif d == 3:
			if silver_tex != null:
				art_hb.add_child(host._make_icon_rect(silver_tex, Vector2(50.0, 50.0) * c_sc))
			var g2: Texture2D = host._get_gem_tex(2)
			if g2 != null:
				art_hb.add_child(host._make_icon_rect(g2, Vector2(30.0, 30.0) * c_sc))
		elif d <= 2:
			if silver_tex != null:
				art_hb.add_child(host._make_icon_rect(silver_tex, Vector2(54.0, 54.0) * c_sc))
		else:
			if gold_tex != null:
				art_hb.add_child(host._make_icon_rect(gold_tex, Vector2(56.0, 56.0) * c_sc))

		var rw_box: PanelContainer = PanelContainer.new()
		rw_box.add_theme_stylebox_override("panel", UITheme.make_well(6, 6, UITheme.GOLD_MUTED, 7))
		dvb.add_child(rw_box)

		var rw_vb: VBoxContainer = VBoxContainer.new()
		rw_vb.add_theme_constant_override("separation", 2)
		rw_box.add_child(rw_vb)

		var rwl: Label = Label.new()
		rwl.text = "◈ +%d\n★ +%d\n🗝 ×%d" % [25 + d * 12, 40 + d * 15, 2 if is_grand else 1]
		rwl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rwl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
		rwl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		rw_vb.add_child(rwl)

		if d == 3 or is_grand:
			var g_tag: Label = Label.new()
			g_tag.text = I18n.t("carnival_legend_gem" if is_grand else "carnival_epic_gem")
			g_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			g_tag.clip_text = true
			g_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			g_tag.mouse_filter = Control.MOUSE_FILTER_PASS
			g_tag.tooltip_text = g_tag.text
			g_tag.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			g_tag.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT if is_grand else UITheme.ARCANE_TEXT)
			rw_vb.add_child(g_tag)

		if clm:
			var seal_wrap: CenterContainer = CenterContainer.new()
			seal_wrap.custom_minimum_size = Vector2(0.0, 48.0)
			seal_wrap.add_child(host._make_wax_seal_stamp(false, I18n.t("claimed"), 34.0, UITheme.FS_MIN, UITheme.EMERALD_TEXT))
			dvb.add_child(seal_wrap)
		else:
			var btn_txt: String = I18n.t("claim") if avail else I18n.t("carnival_upcoming")
			var db: Button = host._make_btn(btn_txt, Vector2(84.0, 48.0), Color(0.22, 0.58, 0.28) if avail else Color(0.20, 0.22, 0.28), UITheme.FS_MIN)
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
					host._show_toast("+%d◈  +%d★  +%d🗝%s" % [int(res_c["souls"]), int(res_c["dust"]), int(res_c["gold_keys"]), g_cs])
					if host.lobby_layer != null and host.lobby_layer.visible:
						host._refresh_lobby_incremental()
					open_carnival(host, false)
			)
			dvb.add_child(db)


static func open_mutator(host, animate: bool = true) -> void:
	var vb: VBoxContainer = host._create_modal_card(I18n.t("mutator_btn"), Vector2(940.0, 480.0), true, animate)
	if not GameData.active_mutators.is_empty():
		var m_hdr: HBoxContainer = vb.get_child(0) as HBoxContainer
		if m_hdr != null:
			var clr_b: Button = host._make_btn(I18n.t("mutator_clear_all"), Vector2(124.0, 48.0), Color(0.46, 0.28, 0.16), UITheme.FS_MIN)
			clr_b.clip_text = true
			clr_b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			clr_b.tooltip_text = I18n.t("mutator_clear_all_tip")
			clr_b.pressed.connect(func () -> void:
				AudioManager.play_sfx("click")
				GameData.active_mutators.clear()
				GameData.save_data()
				open_mutator(host, false)
			)
			m_hdr.add_child(clr_b)
	host._add_close_header_btn(vb)

	var sum_dock: PanelContainer = PanelContainer.new()
	sum_dock.add_theme_stylebox_override("panel", host._make_wood_dock_style(14, 8))
	vb.add_child(sum_dock)

	var sum_vb: VBoxContainer = VBoxContainer.new()
	sum_vb.add_theme_constant_override("separation", 3)
	sum_dock.add_child(sum_vb)

	var sum_l: Label = Label.new()
	sum_l.text = I18n.tf("mutator_summary_fmt", [GameData.active_mutators.size()])
	sum_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sum_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host._style_outlined_label(sum_l, UITheme.FS_MIN, UITheme.LOOT_TEXT if GameData.active_mutators.size() > 0 else UITheme.TEXT_PRIMARY, 3)
	sum_vb.add_child(sum_l)

	if not GameData.active_mutators.is_empty():
		var m_comb: Dictionary = Arena.get_combined_reward_pct(GameData.selected_ascension, GameData.active_mutators)
		var b_parts: PackedStringArray = PackedStringArray()
		if GameData.active_mutators.has("greed_rush"):
			b_parts.append(I18n.t("mut_bonus_bounty"))
		var s_pct: int = int(m_comb.get("soul_mut_pct", 0))
		if s_pct > 0:
			b_parts.append(I18n.tf("mut_bonus_souls_fmt", [s_pct]))
		var d_pct: int = int(m_comb.get("dust_mut_pct", 0))
		if d_pct > 0:
			b_parts.append(I18n.tf("mut_bonus_dust_keys_fmt", [d_pct]))
		var bonus_l: Label = Label.new()
		var m_s_tot: float = float(m_comb.get("soul_total_mul", 1.0))
		var m_d_tot: float = float(m_comb.get("dust_total_mul", 1.0))
		bonus_l.text = I18n.tf("mutator_active_bonuses_fmt", [GameData.active_mutators.size(), "  ·  ".join(b_parts)]) + "  |  " + I18n.tf("lobby_reward_mult_tip_fmt", [m_s_tot, m_d_tot])
		bonus_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bonus_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		host._style_outlined_label(bonus_l, UITheme.FS_MIN, Color(0.68, 0.96, 0.52), 2)
		sum_vb.add_child(bonus_l)

	var vp_m: Vector2 = host.get_viewport_rect().size
	var compact_m: bool = _LayoutConstants.is_compact_h(vp_m) or _LayoutConstants.is_narrow_lobby(vp_m)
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

	var skull_tex: Texture2D = host._get_tex("res://assets/ui/kr2_mutator_skull.png")
	if skull_tex == null:
		skull_tex = host._get_tex("res://assets/ui/kr_skull_badge.png")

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
			sc_card.add_theme_stylebox_override("panel", host._make_abyss_parchment_style(m_px, m_py))
		else:
			sc_card.add_theme_stylebox_override("panel", host._make_parchment_style(false, m_px, m_py))
		scrolls_hb.add_child(sc_card)

		var svb: VBoxContainer = VBoxContainer.new()
		svb.add_theme_constant_override("separation", 5 if compact_m else 8)
		sc_card.add_child(svb)

		var art_hb: HBoxContainer = HBoxContainer.new()
		art_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		art_hb.add_theme_constant_override("separation", 6 if compact_m else 10)
		svb.add_child(art_hb)

		if skull_tex != null:
			var sk_sz: float = 40.0 if compact_m else 64.0
			art_hb.add_child(host._make_icon_rect(skull_tex, Vector2(sk_sz, sk_sz)))

		if on:
			art_hb.add_child(host._make_wax_seal_stamp(true, I18n.t("mutator_active_stamp"), 32.0 if compact_m else 44.0, UITheme.FS_MIN, UITheme.LOOT_TEXT))

		var nl: Label = Label.new()
		nl.text = I18n.pick(m, "name")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if on:
			host._style_outlined_label(nl, UITheme.FS_SMALL if compact_m else 19, UITheme.LOOT_TEXT, 3)
		else:
			nl.add_theme_font_size_override("font_size", UITheme.FS_SMALL if compact_m else 19)
			nl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		svb.add_child(nl)

		var split_vb: VBoxContainer = VBoxContainer.new()
		split_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split_vb.add_theme_constant_override("separation", 4 if compact_m else 6)
		svb.add_child(split_vb)

		var risk_box: PanelContainer = PanelContainer.new()
		risk_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if on:
			risk_box.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.24, 0.06, 0.09, 0.88), UITheme.CRIMSON_RIM, 8, 1, 8 if compact_m else 10, 4 if compact_m else 6))
		else:
			risk_box.add_theme_stylebox_override("panel", UITheme.make_well(8 if compact_m else 10, 4 if compact_m else 6, UITheme.CRIMSON_RIM.darkened(0.35), 8))
		split_vb.add_child(risk_box)

		var r_lbl: Label = Label.new()
		r_lbl.text = "%s\n%s" % [I18n.t("mutator_risk_hdr"), I18n.t("mut_risk_" + mid)]
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if on:
			host._style_outlined_label(r_lbl, UITheme.FS_MIN, Color(1.0, 0.68, 0.64), 3)
		else:
			r_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			r_lbl.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
		risk_box.add_child(r_lbl)

		var rew_box: PanelContainer = PanelContainer.new()
		rew_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if on:
			rew_box.add_theme_stylebox_override("panel", UITheme.make_flat(Color(0.08, 0.20, 0.14, 0.88), UITheme.EMERALD_RIM, 8, 1, 8 if compact_m else 10, 4 if compact_m else 6))
		else:
			rew_box.add_theme_stylebox_override("panel", UITheme.make_well(8 if compact_m else 10, 4 if compact_m else 6, UITheme.EMERALD_RIM.darkened(0.25), 8))
		split_vb.add_child(rew_box)

		var w_lbl: Label = Label.new()
		w_lbl.text = "%s\n%s" % [I18n.t("mutator_rew_hdr"), I18n.t("mut_rew_" + mid)]
		w_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		w_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if on:
			host._style_outlined_label(w_lbl, UITheme.FS_MIN, Color(0.66, 1.0, 0.74), 3)
		else:
			w_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
			w_lbl.add_theme_color_override("font_color", UITheme.EMERALD_TEXT)
		rew_box.add_child(w_lbl)

		var mb: Button = host._make_btn(
			I18n.t("mutator_unsign" if on else "mutator_sign"),
			Vector2(0.0 if compact_m else 160.0, 48.0),
			Color(0.22, 0.46, 0.72) if on else Color(0.68, 0.22, 0.18),
			UITheme.FS_MIN if compact_m else UITheme.FS_SMALL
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
			open_mutator(host, false)
		)
		svb.add_child(mb)
