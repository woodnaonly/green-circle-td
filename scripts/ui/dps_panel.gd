class_name DpsPanel
extends PanelContainer

const UITheme = preload("res://scripts/ui_theme.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")

const SOURCE_KEYS: Array[String] = ["archer", "frost", "poison", "cannon", "lightning", "aura", "hero", "skills"]
const REFRESH_INTERVAL_MS: int = 220

var _host = null
var _top3_only: bool = false
var _last_refresh_ms: int = 0
var _last_total_txt: String = ""
var _last_top3_state: int = -1
var _last_narrow: int = -1
var _scroll_y: int = 0

var _hdr_lbl: Label
var _tot_lbl: Label
var _top_btn: Button
var _cls_btn: Button
var _rows_sc: ScrollContainer
var _emp_lbl: Label
var _rows: Array[Dictionary] = []


func setup(host, top3_only: bool = false) -> void:
	_host = host
	_top3_only = top3_only
	add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.OBSIDIAN_PANEL, UITheme.GOLD_RIM, 18, 3, 10, 8, 8))
	_build_tree()


func is_top3_only() -> bool:
	return _top3_only


func set_top3_only(val: bool) -> void:
	_top3_only = val
	_scroll_y = 0
	if _rows_sc != null:
		_rows_sc.scroll_vertical = 0
	_update_top3_button()


func update_bounds(st_top: int, sb_bot: int, vp: Vector2, boss_visible: bool) -> void:
	var narrow_stack: bool = _LayoutConstants.is_status_stack(vp)
	var dps_w: float = 256.0 if narrow_stack else 312.0
	var sr: float = float(get_meta("sr", 18))
	offset_left = -(sr + dps_w)
	offset_right = -sr
	var top_y: float = float(st_top + (88 if (boss_visible and narrow_stack) else 54))
	offset_top = top_y
	var max_h: float = 152.0 if _top3_only else 296.0
	var bot_pad: int = 108 if _LayoutConstants.is_narrow(vp) else 64
	offset_bottom = maxf(top_y + 118.0, minf(top_y + max_h, vp.y - float(sb_bot + bot_pad)))
	var narrow_i: int = 1 if narrow_stack else 0
	if narrow_i != _last_narrow:
		_last_narrow = narrow_i
		var row_w: float = 178.0 if narrow_stack else 228.0
		for r in _rows:
			var rc: Control = r["row"]
			rc.custom_minimum_size = Vector2(row_w, 24.0)


func refresh_locale() -> void:
	if _hdr_lbl != null:
		_hdr_lbl.text = I18n.t("dps_scroll_title")
		_hdr_lbl.tooltip_text = _hdr_lbl.text
	if _emp_lbl != null:
		_emp_lbl.text = I18n.t("dps_empty_hint")
	if _cls_btn != null:
		_cls_btn.tooltip_text = I18n.t("close")
	_last_top3_state = -1
	_update_top3_button()
	for r in _rows:
		r["key"] = ""
		r["name_txt"] = ""
		r["val_txt"] = ""
		r["tip_txt"] = ""
	_last_refresh_ms = 0


func refresh(arena: Arena, force: bool = false) -> void:
	if not visible or arena == null or _rows.is_empty():
		return
	var now_ms: int = Time.get_ticks_msec()
	if not force and _last_refresh_ms > 0 and (now_ms - _last_refresh_ms) < REFRESH_INTERVAL_MS:
		return
	_last_refresh_ms = now_ms

	var stats: Dictionary = arena.damage_stats
	var keys: Array[String] = SOURCE_KEYS.duplicate()
	var total: float = 0.0
	var top_val: float = 0.0
	for k in keys:
		var dv: float = float(stats.get(k, 0.0))
		total += dv
		if dv > top_val:
			top_val = dv
	var denom: float = maxf(1.0, total)
	keys.sort_custom(func (a: String, b: String) -> bool:
		return float(stats.get(a, 0.0)) > float(stats.get(b, 0.0))
	)

	var tot_txt: String = "✦ %s" % _fmt_num(total)
	if tot_txt != _last_total_txt:
		_last_total_txt = tot_txt
		_tot_lbl.text = tot_txt
		_tot_lbl.tooltip_text = "%s: %s" % [I18n.t("dps_title"), _fmt_num(total)]

	var is_empty: bool = total <= 0.0
	if _emp_lbl.visible != is_empty:
		_emp_lbl.visible = is_empty

	var rank_i: int = 0
	var max_rows: int = 3 if _top3_only else _rows.size()
	var cur_hid: String = str(arena.hero.get("id", GameData.selected_hero))

	for k in keys:
		if is_empty or rank_i >= max_rows:
			break
		var val: float = float(stats.get(k, 0.0))
		if val <= 0.0:
			continue
		var pct: float = val * 100.0 / denom
		var rel_pct: float = val * 100.0 / maxf(1.0, top_val)
		var is_mvp: bool = (rank_i == 0)
		var slot: Dictionary = _rows[rank_i]
		rank_i += 1

		var hb: HBoxContainer = slot["hbox"]
		if not bool(slot["visible"]):
			slot["visible"] = true
			hb.visible = true

		var key_sig: String = k + (":" + cur_hid if k == "hero" else "")
		if str(slot["key"]) != key_sig:
			slot["key"] = key_sig
			var bar_col: Color = GameData.TOWERS[k]["color"] if GameData.TOWERS.has(k) else (
				Color(0.95, 0.62, 0.16) if k == "hero" else Color(0.28, 0.68, 0.92)
			)
			var pb_f: ProgressBar = slot["pb"]
			pb_f.add_theme_stylebox_override("fill", UITheme.make_flat(bar_col.darkened(0.22), bar_col.lightened(0.18), 5, 1, 0, 0))
			var ico_tr: TextureRect = slot["icon"]
			var ico_tex: Texture2D = _resolve_icon(k, cur_hid)
			ico_tr.texture = ico_tex
			ico_tr.visible = ico_tex != null

		if int(slot["mvp_state"]) != (1 if is_mvp else 0):
			slot["mvp_state"] = 1 if is_mvp else 0
			var pb_bg: ProgressBar = slot["pb"]
			pb_bg.add_theme_stylebox_override("background", UITheme.make_flat(
				UITheme.OBSIDIAN_WELL,
				UITheme.GOLD_BRIGHT if is_mvp else UITheme.GOLD_MUTED,
				5, 2 if is_mvp else 1, 0, 0
			))
			var txt_col: Color = UITheme.LOOT_TEXT if is_mvp else Color.WHITE
			(slot["name_lbl"] as Label).add_theme_color_override("font_color", txt_col)
			(slot["val_lbl"] as Label).add_theme_color_override("font_color", txt_col)

		var pb: ProgressBar = slot["pb"]
		if absf(pb.value - rel_pct) > 0.05:
			pb.value = rel_pct

		var nm: String = I18n.pick(GameData.TOWERS[k], "name") if GameData.TOWERS.has(k) else (
			I18n.t("dps_hero") if k == "hero" else I18n.t("dps_skills")
		)
		var name_txt: String = "%s%s" % ["♛ " if is_mvp else "", nm]
		if str(slot["name_txt"]) != name_txt:
			slot["name_txt"] = name_txt
			(slot["name_lbl"] as Label).text = name_txt

		var val_txt: String = "%s (%d%%)" % [_fmt_num(val), int(round(pct))]
		if str(slot["val_txt"]) != val_txt:
			slot["val_txt"] = val_txt
			(slot["val_lbl"] as Label).text = val_txt

		var tip_txt: String = "%s  %s" % [name_txt, val_txt]
		if str(slot["tip_txt"]) != tip_txt:
			slot["tip_txt"] = tip_txt
			(slot["row"] as Control).tooltip_text = tip_txt

	for i in range(rank_i, _rows.size()):
		var unused: Dictionary = _rows[i]
		if bool(unused["visible"]):
			unused["visible"] = false
			(unused["hbox"] as HBoxContainer).visible = false


func _build_tree() -> void:
	var p_inner: PanelContainer = PanelContainer.new()
	p_inner.add_theme_stylebox_override("panel", UITheme.make_card(true, 10, 8))
	add_child(p_inner)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p_inner.add_child(vb)

	var hdr_hb: HBoxContainer = HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 6)
	vb.add_child(hdr_hb)

	_hdr_lbl = Label.new()
	_hdr_lbl.text = I18n.t("dps_scroll_title")
	_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_lbl.clip_text = true
	_hdr_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hdr_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_hdr_lbl.tooltip_text = _hdr_lbl.text
	_hdr_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	_hdr_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	hdr_hb.add_child(_hdr_lbl)

	_tot_lbl = Label.new()
	_tot_lbl.text = "✦ 0"
	_tot_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_tot_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	_tot_lbl.add_theme_color_override("font_color", UITheme.CRIMSON_TEXT)
	hdr_hb.add_child(_tot_lbl)

	_top_btn = _host._make_btn(I18n.t("dps_all_short" if _top3_only else "dps_top3_short"), Vector2(48.0, 48.0), Color(0.24, 0.44, 0.30) if _top3_only else Color(0.42, 0.32, 0.20), UITheme.FS_MIN)
	_top_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		set_top3_only(not _top3_only)
		if _host != null:
			_host._dps_top3_only = _top3_only
			_host._refresh_battle_hud()
			if _host.arena != null:
				refresh(_host.arena, true)
	)
	hdr_hb.add_child(_top_btn)
	_update_top3_button()

	_cls_btn = _host._make_btn("✕", Vector2(48.0, 48.0), Color(0.56, 0.24, 0.16), UITheme.FS_MIN)
	_cls_btn.tooltip_text = I18n.t("close")
	_cls_btn.pressed.connect(func () -> void:
		AudioManager.play_sfx("click", -6.0)
		visible = false
		if _host != null:
			_host.dps_panel_open = false
			_host._refresh_battle_hud()
	)
	hdr_hb.add_child(_cls_btn)

	_rows_sc = ScrollContainer.new()
	_rows_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows_sc.get_v_scroll_bar().value_changed.connect(func (v: float) -> void: _scroll_y = int(v))
	vb.add_child(_rows_sc)

	var rows_vb: VBoxContainer = VBoxContainer.new()
	rows_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_vb.add_theme_constant_override("separation", 4)
	_rows_sc.add_child(rows_vb)

	_emp_lbl = Label.new()
	_emp_lbl.text = I18n.t("dps_empty_hint")
	_emp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_emp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_emp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_emp_lbl.custom_minimum_size = Vector2(0.0, 72.0)
	_emp_lbl.add_theme_font_size_override("font_size", UITheme.FS_MIN)
	_emp_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	rows_vb.add_child(_emp_lbl)

	_rows.clear()
	for _i in range(SOURCE_KEYS.size()):
		var r_hb: HBoxContainer = HBoxContainer.new()
		r_hb.add_theme_constant_override("separation", 5)
		r_hb.visible = false
		rows_vb.add_child(r_hb)

		var ico_tr: TextureRect = TextureRect.new()
		ico_tr.custom_minimum_size = Vector2(22.0, 22.0)
		ico_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_hb.add_child(ico_tr)

		var row: Control = Control.new()
		row.custom_minimum_size = Vector2(216.0, 24.0)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		r_hb.add_child(row)

		var pb: ProgressBar = ProgressBar.new()
		pb.set_anchors_preset(Control.PRESET_FULL_RECT)
		pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.max_value = 100.0
		pb.value = 0.0
		pb.show_percentage = false
		row.add_child(pb)

		var txt_hb: HBoxContainer = HBoxContainer.new()
		txt_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		txt_hb.offset_left = 6.0
		txt_hb.offset_right = -6.0
		txt_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_hb.add_theme_constant_override("separation", 4)
		row.add_child(txt_hb)

		var name_lbl: Label = Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host._style_outlined_label(name_lbl, UITheme.FS_MIN, Color.WHITE, 2)
		txt_hb.add_child(name_lbl)

		var val_lbl: Label = Label.new()
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_host._style_outlined_label(val_lbl, UITheme.FS_MIN, Color.WHITE, 2)
		txt_hb.add_child(val_lbl)

		_rows.append({
			"hbox": r_hb,
			"icon": ico_tr,
			"row": row,
			"pb": pb,
			"name_lbl": name_lbl,
			"val_lbl": val_lbl,
			"key": "",
			"mvp_state": -1,
			"name_txt": "",
			"val_txt": "",
			"tip_txt": "",
			"visible": false
		})


func _update_top3_button() -> void:
	if _top_btn == null:
		return
	var st: int = 1 if _top3_only else 0
	if st == _last_top3_state:
		return
	_last_top3_state = st
	_top_btn.text = I18n.t("dps_all_short" if _top3_only else "dps_top3_short")
	_top_btn.tooltip_text = I18n.t("dps_toggle_all_tip" if _top3_only else "dps_toggle_top3_tip")
	var accent: Color = Color(0.24, 0.44, 0.30) if _top3_only else Color(0.42, 0.32, 0.20)
	var pal: Array[Color] = UITheme.pick_semantic_palette(accent)
	_top_btn.add_theme_stylebox_override("normal", UITheme.make_btn_style(pal[0], pal[1], 10, 12, 6, false))
	_top_btn.add_theme_stylebox_override("hover", UITheme.make_btn_style(pal[0].lightened(0.11), pal[1].lightened(0.12), 10, 12, 6, false))
	_top_btn.add_theme_stylebox_override("pressed", UITheme.make_btn_style(pal[0].darkened(0.14), pal[1].darkened(0.10), 10, 12, 6, true))


func _resolve_icon(k: String, cur_hid: String) -> Texture2D:
	if _host == null:
		return null
	if GameData.TOWERS.has(k):
		return _host._get_tex(str(GameData.TOWERS[k]["sprite"]))
	if k == "hero":
		return _host._get_tex(str(GameData.HEROES.get(cur_hid, GameData.HEROES["blademaster"])["portrait"]))
	return _host._get_tex("res://assets/ui/kr_orb_thunder.png")


func _fmt_num(v: float) -> String:
	if _host != null:
		return _host._fmt_compact_num(v)
	return "%d" % int(round(v))
