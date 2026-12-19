class_name SettingsStore
extends RefCounted

# Centralized ConfigFile-backed user settings store (no autoload required).
# Persists audio, haptics, graphics quality, and language preference in user://settings.cfg,
# with one-time transparent migration from legacy user://visuals.cfg.

const SETTINGS_PATH: String = "user://settings.cfg"
const LEGACY_VISUALS_PATH: String = "user://visuals.cfg"

const SEC_AUDIO: String = "audio"
const SEC_GRAPHICS: String = "graphics"
const SEC_GENERAL: String = "general"

const VALID_LANGS: Array[String] = ["zh_cn", "zh_tw", "en"]

static var settings_path: String = SETTINGS_PATH
static var legacy_visuals_path: String = LEGACY_VISUALS_PATH

static var _loaded: bool = false
static var _data: Dictionary = {}


static func _defaults() -> Dictionary:
	return {
		"bgm_enabled": true,
		"sfx_enabled": true,
		"bgm_volume": 1.0,
		"sfx_volume": 1.0,
		"vibration_enabled": true,
		"biome_quality": -1,
		"biome_quality_user_set": false,
		"lang": "",
	}


static func _ensure_loaded() -> void:
	if not _loaded:
		load_settings()


static func clear_cache() -> void:
	_loaded = false
	_data.clear()


static func reset_defaults(save_now: bool = false) -> void:
	_data = _defaults()
	_loaded = true
	if save_now:
		save_settings()


static func load_settings(path: String = "", legacy_path: String = "") -> Dictionary:
	var cfg_path: String = settings_path if path == "" else path
	var leg_path: String = legacy_visuals_path if legacy_path == "" else legacy_path
	_data = _defaults()
	_loaded = true

	var cfg := ConfigFile.new()
	if FileAccess.file_exists(cfg_path) and cfg.load(cfg_path) == OK:
		_data["bgm_enabled"] = bool(cfg.get_value(SEC_AUDIO, "bgm_enabled", true))
		_data["sfx_enabled"] = bool(cfg.get_value(SEC_AUDIO, "sfx_enabled", true))
		_data["bgm_volume"] = clampf(float(cfg.get_value(SEC_AUDIO, "bgm_volume", 1.0)), 0.0, 1.0)
		_data["sfx_volume"] = clampf(float(cfg.get_value(SEC_AUDIO, "sfx_volume", 1.0)), 0.0, 1.0)
		_data["vibration_enabled"] = bool(cfg.get_value(SEC_AUDIO, "vibration_enabled", true))

		var raw_q: int = int(cfg.get_value(SEC_GRAPHICS, "biome_quality", -1))
		if raw_q < 0:
			_data["biome_quality"] = -1
			_data["biome_quality_user_set"] = false
		else:
			_data["biome_quality"] = clampi(raw_q, 0, 2)
			_data["biome_quality_user_set"] = bool(cfg.get_value(SEC_GRAPHICS, "biome_quality_user_set", true))

		var raw_lang: String = str(cfg.get_value(SEC_GENERAL, "lang", "")).strip_edges()
		_data["lang"] = raw_lang if VALID_LANGS.has(raw_lang) else ""
		return _data.duplicate()

	# First load without settings.cfg: migrate legacy visuals.cfg quality if present.
	if FileAccess.file_exists(leg_path):
		var leg_cfg := ConfigFile.new()
		if leg_cfg.load(leg_path) == OK and leg_cfg.has_section_key("field", "quality"):
			var q: int = clampi(int(leg_cfg.get_value("field", "quality", 1)), 0, 2)
			_data["biome_quality"] = q
			_data["biome_quality_user_set"] = true
			save_settings(cfg_path)

	return _data.duplicate()


static func save_settings(path: String = "") -> Error:
	_ensure_loaded()
	var cfg_path: String = settings_path if path == "" else path
	var cfg := ConfigFile.new()
	cfg.set_value(SEC_AUDIO, "bgm_enabled", bool(_data["bgm_enabled"]))
	cfg.set_value(SEC_AUDIO, "sfx_enabled", bool(_data["sfx_enabled"]))
	cfg.set_value(SEC_AUDIO, "bgm_volume", clampf(float(_data["bgm_volume"]), 0.0, 1.0))
	cfg.set_value(SEC_AUDIO, "sfx_volume", clampf(float(_data["sfx_volume"]), 0.0, 1.0))
	cfg.set_value(SEC_AUDIO, "vibration_enabled", bool(_data["vibration_enabled"]))

	var q: int = int(_data["biome_quality"])
	cfg.set_value(SEC_GRAPHICS, "biome_quality", -1 if q < 0 else clampi(q, 0, 2))
	cfg.set_value(SEC_GRAPHICS, "biome_quality_user_set", bool(_data["biome_quality_user_set"]) and q >= 0)

	cfg.set_value(SEC_GENERAL, "lang", str(_data["lang"]))

	var err: Error = cfg.save(cfg_path)
	if err != OK:
		push_warning("SettingsStore: failed to save '%s' (err=%d)" % [cfg_path, int(err)])
	return err


static func get_all() -> Dictionary:
	_ensure_loaded()
	return _data.duplicate()


static func get_bgm_enabled() -> bool:
	_ensure_loaded()
	return bool(_data["bgm_enabled"])


static func set_bgm_enabled(enabled: bool, auto_save: bool = true) -> void:
	_ensure_loaded()
	if bool(_data["bgm_enabled"]) == enabled:
		return
	_data["bgm_enabled"] = enabled
	if auto_save:
		save_settings()


static func get_sfx_enabled() -> bool:
	_ensure_loaded()
	return bool(_data["sfx_enabled"])


static func set_sfx_enabled(enabled: bool, auto_save: bool = true) -> void:
	_ensure_loaded()
	if bool(_data["sfx_enabled"]) == enabled:
		return
	_data["sfx_enabled"] = enabled
	if auto_save:
		save_settings()


static func get_bgm_volume() -> float:
	_ensure_loaded()
	return float(_data["bgm_volume"])


static func set_bgm_volume(vol: float, auto_save: bool = true) -> void:
	_ensure_loaded()
	var clamped: float = clampf(vol, 0.0, 1.0)
	if is_equal_approx(float(_data["bgm_volume"]), clamped):
		return
	_data["bgm_volume"] = clamped
	if auto_save:
		save_settings()


static func get_sfx_volume() -> float:
	_ensure_loaded()
	return float(_data["sfx_volume"])


static func set_sfx_volume(vol: float, auto_save: bool = true) -> void:
	_ensure_loaded()
	var clamped: float = clampf(vol, 0.0, 1.0)
	if is_equal_approx(float(_data["sfx_volume"]), clamped):
		return
	_data["sfx_volume"] = clamped
	if auto_save:
		save_settings()


static func get_vibration_enabled() -> bool:
	_ensure_loaded()
	return bool(_data["vibration_enabled"])


static func set_vibration_enabled(enabled: bool, auto_save: bool = true) -> void:
	_ensure_loaded()
	if bool(_data["vibration_enabled"]) == enabled:
		return
	_data["vibration_enabled"] = enabled
	if auto_save:
		save_settings()


static func get_biome_quality() -> int:
	_ensure_loaded()
	return int(_data["biome_quality"])


static func is_biome_quality_user_set() -> bool:
	_ensure_loaded()
	return bool(_data["biome_quality_user_set"])


static func set_biome_quality(quality: int, user_set: bool = true, auto_save: bool = true) -> void:
	_ensure_loaded()
	var norm_q: int = -1 if quality < 0 else clampi(quality, 0, 2)
	var norm_user: bool = user_set and norm_q >= 0
	if int(_data["biome_quality"]) == norm_q and bool(_data["biome_quality_user_set"]) == norm_user:
		return
	_data["biome_quality"] = norm_q
	_data["biome_quality_user_set"] = norm_user
	if auto_save:
		save_settings()


static func get_lang() -> String:
	_ensure_loaded()
	return str(_data["lang"])


static func set_lang(new_lang: String, auto_save: bool = true) -> void:
	_ensure_loaded()
	var clean: String = new_lang.strip_edges()
	var norm: String = clean if VALID_LANGS.has(clean) else ""
	if str(_data["lang"]) == norm:
		return
	_data["lang"] = norm
	if auto_save:
		save_settings()
