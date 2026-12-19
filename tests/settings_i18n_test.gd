extends Node

# Unit & static verification suite for:
# 1) I18n tri-lingual key parity & format placeholder consistency (zh_cn / zh_tw / en)
# 2) Zero remaining `I18n.lang ==` / `!=` hardcoded copy bypasses in scripts/main.gd
# 3) SettingsStore persistence & legacy visuals.cfg migration
# 4) AudioManager Master/BGM/SFX buses, volume setters, and vibration_enabled toggle
# 5) UITheme StyleBox caching, immutability via make_mutable, and cache-bound leak guard

const UITheme = preload("res://scripts/ui_theme.gd")
const _SettingsStore = preload("res://scripts/settings_store.gd")
const _LayoutConstants = preload("res://scripts/ui/layout_constants.gd")
const _InfoPopover = preload("res://scripts/ui/info_popover.gd")

var failures := 0
var checks := 0

func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("settings_i18n_test: " + msg)

func _extract_placeholders(text: String) -> Array[String]:
	# Strip escaped literal "%%" first so we only capture real GDScript format specifiers
	# (e.g. %s, %d, %+d, %.1f) without falsely matching English prose like "50% slow".
	var stripped := text.replace("%%", "")
	var rx := RegEx.new()
	rx.compile("%[-+0]*\\d*(?:\\.\\d+)?[sdifoxXeEgGc]")
	var out: Array[String] = []
	for m in rx.search_all(stripped):
		out.append(m.get_string())
	return out

func _test_i18n_parity() -> void:
	var dict: Dictionary = I18n.DICT
	_check(dict.size() > 100, "I18n.DICT unexpectedly small: %d" % dict.size())
	var langs: Array[String] = ["zh_cn", "zh_tw", "en"]
	var missing_keys := 0
	var placeholder_mismatches := 0
	var empty_vals := 0

	for k_v in dict.keys():
		var k: String = str(k_v)
		var entry: Variant = dict[k_v]
		if typeof(entry) != TYPE_DICTIONARY:
			_check(false, "I18n key '%s' is not a Dictionary" % k)
			continue
		var ed: Dictionary = entry
		var ref_ph: Array[String] = []
		var have_ref := false
		for lg in langs:
			if not ed.has(lg):
				missing_keys += 1
				_check(false, "I18n key '%s' missing locale '%s'" % [k, lg])
				continue
			var val: String = str(ed[lg])
			if val.strip_edges() == "":
				empty_vals += 1
				_check(false, "I18n key '%s' empty for locale '%s'" % [k, lg])
			var ph := _extract_placeholders(val)
			if not have_ref:
				ref_ph = ph
				have_ref = true
			elif ph != ref_ph:
				placeholder_mismatches += 1
				_check(false, "I18n placeholder mismatch on key '%s' (%s): %s vs %s" % [k, lg, str(ph), str(ref_ph)])

	_check(missing_keys == 0, "I18n missing locale entries: %d" % missing_keys)
	_check(placeholder_mismatches == 0, "I18n placeholder mismatches: %d" % placeholder_mismatches)
	_check(empty_vals == 0, "I18n empty locale strings: %d" % empty_vals)

	# Verify detect_default_lang() if available
	if I18n.has_method("detect_default_lang"):
		var detected: String = str(I18n.call("detect_default_lang"))
		_check(langs.has(detected), "detect_default_lang returned invalid locale: " + detected)

func _test_main_gd_no_lang_bypass() -> void:
	var f := FileAccess.open("res://scripts/main.gd", FileAccess.READ)
	_check(f != null, "Cannot read res://scripts/main.gd")
	if f == null:
		return
	var rx := RegEx.new()
	rx.compile("\\bI18n\\.lang\\s*[!=]=")
	var line_no := 0
	var hits: Array[String] = []
	while not f.eof_reached():
		var raw_line := f.get_line()
		line_no += 1
		var code_part := raw_line.split("#")[0]
		if rx.search(code_part) != null:
			hits.append("L%d: %s" % [line_no, raw_line.strip_edges()])
	f.close()
	_check(hits.is_empty(), "Found %d hardcoded I18n.lang comparison(s) in scripts/main.gd: %s" % [hits.size(), "; ".join(hits.slice(0, 5))])

func _test_settings_store() -> void:
	var orig_settings_path: String = _SettingsStore.settings_path
	var orig_legacy_path: String = _SettingsStore.legacy_visuals_path

	var tmp_settings := "user://__unit_test_settings.cfg"
	var tmp_legacy := "user://__unit_test_visuals.cfg"
	_remove_user_file(tmp_settings)
	_remove_user_file(tmp_legacy)

	_SettingsStore.settings_path = tmp_settings
	_SettingsStore.legacy_visuals_path = tmp_legacy
	_SettingsStore.clear_cache()

	# 1) Fresh defaults
	var def_data: Dictionary = _SettingsStore.load_settings()
	_check(bool(def_data.get("bgm_enabled", false)) == true, "default bgm_enabled should be true")
	_check(bool(def_data.get("sfx_enabled", false)) == true, "default sfx_enabled should be true")
	_check(is_equal_approx(float(def_data.get("bgm_volume", -1.0)), 1.0), "default bgm_volume should be 1.0")
	_check(is_equal_approx(float(def_data.get("sfx_volume", -1.0)), 1.0), "default sfx_volume should be 1.0")
	_check(bool(def_data.get("vibration_enabled", false)) == true, "default vibration_enabled should be true")
	_check(int(def_data.get("biome_quality", 99)) == -1, "default biome_quality should be -1")
	_check(bool(def_data.get("biome_quality_user_set", true)) == false, "default biome_quality_user_set should be false")

	# 2) Legacy visuals.cfg migration when settings.cfg does not exist
	var leg := ConfigFile.new()
	leg.set_value("field", "quality", 2)
	_check(leg.save(tmp_legacy) == OK, "save temp legacy visuals.cfg")
	_SettingsStore.clear_cache()
	var mig_data: Dictionary = _SettingsStore.load_settings()
	_check(int(mig_data.get("biome_quality", -1)) == 2, "legacy visuals.cfg quality=2 should migrate")
	_check(bool(mig_data.get("biome_quality_user_set", false)) == true, "migrated quality should set user_set=true")
	_check(FileAccess.file_exists(tmp_settings), "migration should persist settings.cfg")

	# 3) Write/read roundtrip & clamping
	_SettingsStore.set_bgm_enabled(false)
	_SettingsStore.set_sfx_enabled(false)
	_SettingsStore.set_bgm_volume(0.35)
	_SettingsStore.set_sfx_volume(1.75) # clamps to 1.0
	_SettingsStore.set_vibration_enabled(false)
	_SettingsStore.set_biome_quality(0, true)
	_SettingsStore.set_lang("zh_tw")

	_SettingsStore.clear_cache()
	var reloaded: Dictionary = _SettingsStore.load_settings()
	_check(bool(reloaded.get("bgm_enabled", true)) == false, "roundtrip bgm_enabled=false")
	_check(bool(reloaded.get("sfx_enabled", true)) == false, "roundtrip sfx_enabled=false")
	_check(is_equal_approx(float(reloaded.get("bgm_volume", -1.0)), 0.35), "roundtrip bgm_volume=0.35")
	_check(is_equal_approx(float(reloaded.get("sfx_volume", -1.0)), 1.0), "roundtrip sfx_volume clamped to 1.0")
	_check(bool(reloaded.get("vibration_enabled", true)) == false, "roundtrip vibration_enabled=false")
	_check(int(reloaded.get("biome_quality", -1)) == 0, "roundtrip biome_quality=0")
	_check(str(reloaded.get("lang", "")) == "zh_tw", "roundtrip lang=zh_tw")

	# Cleanup & restore
	_remove_user_file(tmp_settings)
	_remove_user_file(tmp_legacy)
	_SettingsStore.settings_path = orig_settings_path
	_SettingsStore.legacy_visuals_path = orig_legacy_path
	_SettingsStore.clear_cache()

func _remove_user_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))

func _test_audio_manager() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	var bgm_idx := AudioServer.get_bus_index("BGM")
	var sfx_idx := AudioServer.get_bus_index("SFX")
	_check(master_idx >= 0, "Master audio bus missing")
	_check(bgm_idx >= 0, "BGM audio bus missing")
	_check(sfx_idx >= 0, "SFX audio bus missing")

	if bgm_idx >= 0:
		_check(String(AudioManager.bgm_player.bus) == "BGM", "bgm_player not routed to BGM bus: " + String(AudioManager.bgm_player.bus))
	if sfx_idx >= 0 and not AudioManager.sfx_pool.is_empty():
		var all_sfx_routed := true
		for p in AudioManager.sfx_pool:
			if String(p.bus) != "SFX":
				all_sfx_routed = false
				break
		_check(all_sfx_routed, "Not all sfx_pool players are routed to SFX bus")

	_check(AudioManager.has_method("set_bgm_volume"), "AudioManager missing set_bgm_volume")
	_check(AudioManager.has_method("set_sfx_volume"), "AudioManager missing set_sfx_volume")
	_check(AudioManager.has_method("set_vibration_enabled"), "AudioManager missing set_vibration_enabled")

	if AudioManager.has_method("set_bgm_volume") and bgm_idx >= 0:
		var prev_bgm_vol: float = float(AudioManager.get("bgm_volume"))
		AudioManager.call("set_bgm_volume", 0.5)
		var bus_lin := db_to_linear(AudioServer.get_bus_volume_db(bgm_idx))
		_check(is_equal_approx(float(AudioManager.get("bgm_volume")), 0.5), "AudioManager.bgm_volume did not update to 0.5")
		_check(absf(bus_lin - 0.5) < 0.05, "BGM bus linear volume mismatch: got %.3f expected 0.5" % bus_lin)
		AudioManager.call("set_bgm_volume", 0.0)
		_check(AudioServer.is_bus_mute(bgm_idx) or AudioServer.get_bus_volume_db(bgm_idx) <= -50.0, "BGM bus should be muted or <= -50dB at volume 0.0")
		AudioManager.call("set_bgm_volume", prev_bgm_vol)

	if AudioManager.has_method("set_sfx_volume") and sfx_idx >= 0:
		var prev_sfx_vol: float = float(AudioManager.get("sfx_volume"))
		AudioManager.call("set_sfx_volume", 0.25)
		var bus_lin2 := db_to_linear(AudioServer.get_bus_volume_db(sfx_idx))
		_check(is_equal_approx(float(AudioManager.get("sfx_volume")), 0.25), "AudioManager.sfx_volume did not update to 0.25")
		_check(absf(bus_lin2 - 0.25) < 0.05, "SFX bus linear volume mismatch: got %.3f expected 0.25" % bus_lin2)
		AudioManager.call("set_sfx_volume", prev_sfx_vol)

	if AudioManager.has_method("set_vibration_enabled"):
		var prev_vib: bool = bool(AudioManager.get("vibration_enabled"))
		AudioManager.call("set_vibration_enabled", false)
		_check(bool(AudioManager.get("vibration_enabled")) == false, "vibration_enabled did not turn off")
		if AudioManager.has_method("vibrate"):
			AudioManager.call("vibrate", 10)
		AudioManager.call("set_vibration_enabled", true)
		_check(bool(AudioManager.get("vibration_enabled")) == true, "vibration_enabled did not turn on")
		AudioManager.call("set_vibration_enabled", prev_vib)

func _test_ui_theme_cache() -> void:
	_check(UITheme.FS_MIN == 14, "UITheme.FS_MIN should be 14")
	_check(UITheme.TOUCH_MIN == 48, "UITheme.TOUCH_MIN should be 48")

	UITheme.clear_cache()

	var sb1: StyleBoxFlat = UITheme.make_panel(UITheme.OBSIDIAN_PANEL, UITheme.GOLD_RIM, 12, 2, 14, 10, 14)
	var sb2: StyleBoxFlat = UITheme.make_panel(UITheme.OBSIDIAN_PANEL, UITheme.GOLD_RIM, 12, 2, 14, 10, 14)
	_check(sb1 != null and sb1 == sb2 and sb1.get_instance_id() == sb2.get_instance_id(), "UITheme.make_panel cache miss on identical params")

	var sb3: StyleBoxFlat = UITheme.make_panel(UITheme.OBSIDIAN_DEEP, UITheme.EMERALD_RIM, 12, 2, 14, 10, 14)
	_check(sb3 != null and sb3.get_instance_id() != sb1.get_instance_id(), "UITheme.make_panel returned same object for different params")

	var mut_sb: StyleBoxFlat = UITheme.make_mutable(sb1)
	_check(mut_sb != null and mut_sb.get_instance_id() != sb1.get_instance_id(), "make_mutable should return a distinct duplicate")
	mut_sb.border_color = Color.RED
	_check(sb1.border_color != Color.RED, "mutating make_mutable copy corrupted cached StyleBox")

	# Toggle pill reuse test
	var b1 := Button.new()
	var b2 := Button.new()
	UITheme.apply_toggle_pill(b1, true)
	UITheme.apply_toggle_pill(b2, true)
	var s_b1 := b1.get_theme_stylebox("normal")
	var s_b2 := b2.get_theme_stylebox("normal")
	_check(s_b1 != null and s_b1 == s_b2, "apply_toggle_pill should reuse cached StyleBox")
	b1.free()
	b2.free()

	# Cache growth bound / leak guard test
	for i in range(600):
		var c := Color(float(i % 250) / 255.0, float(int(i / 250)) / 10.0, 0.25, 1.0)
		UITheme.make_panel(c, UITheme.GOLD_RIM, 8, 1, 6, 4, 0)
	var sz: int = UITheme.get_cache_size()
	_check(sz <= UITheme.MAX_STYLE_CACHE, "UITheme cache exceeded bound: %d > %d" % [sz, UITheme.MAX_STYLE_CACHE])
	UITheme.clear_cache()

func _test_layout_and_popover() -> void:
	# Left notch vs right notch should yield identical symmetric horizontal insets
	var left_notch: Dictionary = _LayoutConstants.compute_safe_insets(Vector2(1280, 720), Vector2i(2400, 1080), Rect2i(120, 0, 2280, 1080), true)
	var right_notch: Dictionary = _LayoutConstants.compute_safe_insets(Vector2(1280, 720), Vector2i(2400, 1080), Rect2i(0, 0, 2280, 1080), true)
	_check(int(left_notch["left"]) == int(left_notch["right"]), "Symmetric safe insets left != right")
	_check(int(left_notch["left"]) == int(right_notch["left"]), "180-deg landscape flip safe inset mismatch")

	var vp := Rect2(Vector2.ZERO, Vector2(800, 360))
	var insets := {"left": 32, "right": 32, "top": 12, "bottom": 12}
	var pos: Vector2 = _InfoPopover.compute_popover_position(Rect2(740, 320, 50, 36), Vector2(240, 90), vp, insets, 8.0)
	_check(pos.x >= 32.0 and pos.x + 240.0 <= 800.0 - 32.0, "InfoPopover X escaped safe rect: " + str(pos))
	_check(pos.y >= 12.0 and pos.y + 90.0 <= 360.0 - 12.0, "InfoPopover Y escaped safe rect: " + str(pos))

func _ready() -> void:
	_test_i18n_parity()
	_test_main_gd_no_lang_bypass()
	_test_settings_store()
	_test_audio_manager()
	_test_ui_theme_cache()
	_test_layout_and_popover()
	print("settings_i18n_test: %d checks; %d failures" % [checks, failures])
	get_window().close_requested.emit()
