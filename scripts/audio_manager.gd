extends Node

var bgm_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var current_bgm_key: String = ""
var bgm_enabled: bool = true
var sfx_enabled: bool = true
var bgm_volume: float = 1.0
var sfx_volume: float = 1.0
var vibration_enabled: bool = true

const _SettingsStore = preload("res://scripts/settings_store.gd")

const BUS_MASTER: StringName = &"Master"
const BUS_BGM: StringName = &"BGM"
const BUS_SFX: StringName = &"SFX"
const WARMUP_SFX_KEYS: Array[String] = [
	"click", "build", "upgrade", "coin", "pickup",
	"arrow", "frost", "poison", "cannon", "lightning", "aura", "bond"
]

const BGM_PATHS: Dictionary = {
	"lobby": "res://assets/audio/bgm_lobby.wav",
	"battle": "res://assets/audio/bgm_battle.ogg",
	"boss": "res://assets/audio/bgm_boss.wav"
}

const SFX_PATHS: Dictionary = {
	"click": "res://assets/audio/sfx_ui_click.wav",
	"build": "res://assets/audio/sfx_build.wav",
	"upgrade": "res://assets/audio/sfx_upgrade.wav",
	"sell": "res://assets/audio/sfx_sell.wav",
	"coin": "res://assets/audio/sfx_coin.wav",
	"pickup": "res://assets/audio/sfx_pickup.wav",
	"arrow": "res://assets/audio/sfx_arrow.wav",
	"frost": "res://assets/audio/sfx_frost.wav",
	"poison": "res://assets/audio/sfx_poison.wav",
	"cannon": "res://assets/audio/sfx_cannon.wav",
	"lightning": "res://assets/audio/sfx_lightning.wav",
	"aura": "res://assets/audio/sfx_aura.wav",
	"bond": "res://assets/audio/sfx_bond.wav",
	"mythic": "res://assets/audio/sfx_mythic.wav",
	"blizzard": "res://assets/audio/sfx_skill_blizzard.wav",
	"thunder": "res://assets/audio/sfx_skill_thunder.wav",
	"horn": "res://assets/audio/sfx_horn.wav",
	"boss": "res://assets/audio/sfx_boss.wav",
	"boss_warn": "res://assets/audio/sfx_boss_warn.wav",
	"bounty": "res://assets/audio/sfx_bounty.wav",
	"shield_break": "res://assets/audio/sfx_shield_break.wav",
	"hero_move": "res://assets/audio/sfx_hero_move.wav",
	"chest_open": "res://assets/audio/sfx_chest_open.wav",
	"gacha_legend": "res://assets/audio/sfx_gacha_legend.wav",
	"victory": "res://assets/audio/sfx_victory.wav",
	"defeat": "res://assets/audio/sfx_defeat.wav",
	"hero_bm": "res://assets/audio/sfx_hero_bm.wav",
	"hero_am": "res://assets/audio/sfx_hero_am.wav",
	"hero_sh": "res://assets/audio/sfx_hero_sh.wav"
}

const COMBAT_SFX_KEYS: Dictionary = {"arrow": true, "frost": true, "poison": true, "cannon": true, "lightning": true, "mythic": true, "aura": true}

var _stream_cache: Dictionary = {}
var _sfx_idx: int = 0
var _ui_sfx_idx: int = 0
var _last_play_ms: Dictionary = {}
var _last_combat_sfx_ms: int = 0
var combat_speed_scale: float = 1.0
var _closing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Desktop window close and Android Back should let the mixer release playback.
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	get_window().close_requested.connect(_request_quit)
	_ensure_audio_buses()
	bgm_player = AudioStreamPlayer.new()
	bgm_player.bus = BUS_BGM
	bgm_player.volume_db = -7.5
	bgm_player.finished.connect(_on_bgm_finished)
	add_child(bgm_player)
	for i in range(14):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = BUS_SFX
		add_child(p)
		sfx_pool.append(p)
	_init_settings_on_ready()
	call_deferred("_warm_common_sfx")

func _init_settings_on_ready() -> void:
	# GameData autoload runs before AudioManager and may populate bgm_enabled/sfx_enabled
	# from a legacy save file before user://settings.cfg exists.
	var has_cfg: bool = FileAccess.file_exists(_SettingsStore.settings_path)
	var pre_bgm: bool = bgm_enabled
	var pre_sfx: bool = sfx_enabled
	reload_settings()
	if not has_cfg:
		bgm_enabled = pre_bgm
		sfx_enabled = pre_sfx
		if not bgm_enabled or not sfx_enabled:
			_SettingsStore.set_bgm_enabled(bgm_enabled, false)
			_SettingsStore.set_sfx_enabled(sfx_enabled, false)
			_SettingsStore.save_settings()
		_apply_bgm_bus()
		_apply_sfx_bus()

func reload_settings() -> void:
	bgm_enabled = _SettingsStore.get_bgm_enabled()
	sfx_enabled = _SettingsStore.get_sfx_enabled()
	bgm_volume = clampf(_SettingsStore.get_bgm_volume(), 0.0, 1.0)
	sfx_volume = clampf(_SettingsStore.get_sfx_volume(), 0.0, 1.0)
	vibration_enabled = _SettingsStore.get_vibration_enabled()
	_apply_bgm_bus()
	_apply_sfx_bus()

func _ensure_audio_buses() -> void:
	if AudioServer.get_bus_index(BUS_BGM) == -1:
		var bgm_idx: int = AudioServer.bus_count
		AudioServer.add_bus(bgm_idx)
		AudioServer.set_bus_name(bgm_idx, BUS_BGM)
		AudioServer.set_bus_send(bgm_idx, BUS_MASTER)
	if AudioServer.get_bus_index(BUS_SFX) == -1:
		var sfx_idx: int = AudioServer.bus_count
		AudioServer.add_bus(sfx_idx)
		AudioServer.set_bus_name(sfx_idx, BUS_SFX)
		AudioServer.set_bus_send(sfx_idx, BUS_MASTER)

func _apply_bgm_bus() -> void:
	var idx: int = AudioServer.get_bus_index(BUS_BGM)
	if idx == -1:
		return
	var eff: float = clampf(bgm_volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(eff, 0.0001)))
	AudioServer.set_bus_mute(idx, (not bgm_enabled) or eff <= 0.001)

func _apply_sfx_bus() -> void:
	var idx: int = AudioServer.get_bus_index(BUS_SFX)
	if idx == -1:
		return
	var eff: float = clampf(sfx_volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(eff, 0.0001)))
	AudioServer.set_bus_mute(idx, (not sfx_enabled) or eff <= 0.001)

func _warm_common_sfx() -> void:
	if _closing:
		return
	for k: String in WARMUP_SFX_KEYS:
		if SFX_PATHS.has(k):
			_load_stream(str(SFX_PATHS[k]))

func _configure_bgm_loop(st: AudioStream) -> void:
	if st is AudioStreamWAV:
		var wav: AudioStreamWAV = st as AudioStreamWAV
		var sample_frames: int = int(round(wav.get_length() * float(wav.mix_rate)))
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		if sample_frames > 0:
			wav.loop_end = sample_frames
	elif st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true

func _load_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	if ResourceLoader.exists(path):
		var st: AudioStream = load(path) as AudioStream
		if st != null:
			_stream_cache[path] = st
			return st
	return null

func _on_bgm_finished() -> void:
	if bgm_enabled and current_bgm_key != "" and bgm_player.stream != null:
		bgm_player.play()

func play_bgm(key: String) -> void:
	if _closing or (key == current_bgm_key and bgm_player.playing):
		return
	current_bgm_key = key
	if not bgm_enabled:
		bgm_player.stop()
		return
	if not BGM_PATHS.has(key):
		return
	var path: String = str(BGM_PATHS[key])
	var st: AudioStream = _load_stream(path)
	if st == null:
		return
	_configure_bgm_loop(st)
	bgm_player.stream = st
	bgm_player.volume_db = -6.5 if key == "boss" else -8.0
	bgm_player.play()

func set_bgm_enabled(enabled: bool) -> void:
	bgm_enabled = enabled
	_SettingsStore.set_bgm_enabled(bgm_enabled)
	_apply_bgm_bus()
	if not bgm_enabled:
		bgm_player.stop()
	elif current_bgm_key != "":
		var k: String = current_bgm_key
		current_bgm_key = ""
		play_bgm(k)

func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled
	_SettingsStore.set_sfx_enabled(sfx_enabled)
	_apply_sfx_bus()

func set_bgm_volume(vol: float, persist: bool = true) -> void:
	bgm_volume = clampf(vol, 0.0, 1.0)
	_apply_bgm_bus()
	if persist:
		_SettingsStore.set_bgm_volume(bgm_volume)

func set_sfx_volume(vol: float, persist: bool = true) -> void:
	sfx_volume = clampf(vol, 0.0, 1.0)
	_apply_sfx_bus()
	if persist:
		_SettingsStore.set_sfx_volume(sfx_volume)

func set_vibration_enabled(enabled: bool, persist: bool = true) -> void:
	vibration_enabled = enabled
	if persist:
		_SettingsStore.set_vibration_enabled(vibration_enabled)

func play_sfx(key: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if _closing or not sfx_enabled or sfx_volume <= 0.001:
		return
	if not SFX_PATHS.has(key):
		return
	var is_combat: bool = COMBAT_SFX_KEYS.has(key)
	var now_ms: int = Time.get_ticks_msec()
	var min_gap_ms: int = int(110.0 * clampf(combat_speed_scale, 1.0, 2.0)) if is_combat else 48
	var prev_ms: int = int(_last_play_ms.get(key, 0))
	if now_ms - prev_ms < min_gap_ms:
		return
	if is_combat:
		var global_gap_ms: int = int(58.0 * clampf(combat_speed_scale, 1.0, 1.6))
		if now_ms - _last_combat_sfx_ms < global_gap_ms:
			return
		var active_combat: int = 0
		var combat_slots: int = mini(6, sfx_pool.size())
		for ci in range(combat_slots):
			if sfx_pool[ci].playing:
				active_combat += 1
		if active_combat >= 5:
			return
		if active_combat >= 3:
			vol_db -= 3.0
		elif active_combat >= 2:
			vol_db -= 1.5
		_last_combat_sfx_ms = now_ms
	_last_play_ms[key] = now_ms
	var st: AudioStream = _load_stream(str(SFX_PATHS[key]))
	if st == null or sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer
	if sfx_pool.size() >= 14:
		if is_combat:
			p = sfx_pool[_sfx_idx % 6]
			_sfx_idx += 1
		else:
			p = sfx_pool[6 + (_ui_sfx_idx % 8)]
			_ui_sfx_idx += 1
	else:
		p = sfx_pool[_sfx_idx % sfx_pool.size()]
		_sfx_idx += 1
	var jitter: float = randf_range(-0.035, 0.035) if is_combat else 0.0
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = clampf(pitch + jitter, 0.65, 1.55)
	p.play()

func play_combo_sfx(combo: int) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - int(_last_play_ms.get("coin", 0)) < 180:
		return
	var pitch: float = clampf(1.0 + float(combo) * 0.012, 1.0, 1.38)
	play_sfx("coin", -7.5, pitch)

func play_boss_interrupt_sfx() -> void:
	play_sfx("shield_break", -2.5, 1.18)
	play_sfx("thunder", -6.5, 1.32)
	vibrate(35)

func play_star_break_sfx(new_star: int, is_batch: bool = false, hit_milestone: bool = false) -> void:
	var clamped_star: int = clampi(new_star, 1, 25)
	var pitch: float = clampf(0.94 + float(clamped_star - 1) * 0.022, 0.94, 1.47)
	play_sfx("bond", -2.6 if is_batch else -3.4, pitch)
	play_sfx("upgrade", -4.8, clampf(pitch + 0.08, 1.02, 1.52))
	if hit_milestone or clamped_star % 5 == 0:
		play_sfx("gacha_legend", -4.4 if clamped_star >= 20 else -4.8, clampf(1.00 + 0.045 * float(clamped_star / 5), 1.02, 1.24))
		vibrate(46 if clamped_star >= 20 else 40)
	else:
		vibrate(32 if is_batch else 20)

func play_branch_choice_sfx(tower_id: String) -> void:
	var accent_key: String = tower_id if SFX_PATHS.has(tower_id) else "upgrade"
	play_sfx("bond", -2.8, 1.10)
	play_sfx(accent_key, -4.6, 1.16)
	vibrate(24)

func play_frost_ward_cast_sfx() -> void:
	play_sfx("frost", -2.8, 1.16)
	play_sfx("bond", -5.2, 1.26)
	vibrate(22)

func play_mythic_ascension_sfx() -> void:
	play_sfx("gacha_legend", -4.2, 1.06)
	play_sfx("bond", -3.2, 1.18)
	play_sfx("mythic", -1.5, 0.92)
	vibrate(50)

func play_mythic_attack_sfx(mid: String, is_crit: bool = false) -> void:
	# Keep sfx_mythic.wav (0.7s ascension fanfare) & sfx_bond.wav (0.3s chord)
	# reserved for milestone/ascension events; use crisp weapon SFX for attacks.
	var cp: float = 0.05 if is_crit else 0.0
	match mid:
		"lunar_temple":
			play_sfx("arrow", -9.2, 1.16 + cp)
		"storm_shrine":
			play_sfx("lightning", -9.4, 1.12 + cp)
		"frost_dragon":
			play_sfx("frost", -9.4, 0.94 + cp)
		"plague_doom":
			play_sfx("poison", -9.4, 0.88 + cp)
		"cryo_fortress":
			play_sfx("cannon", -9.2, 1.04 + cp)
		"wither_altar":
			play_sfx("aura", -10.0, 0.90 + cp)
		_:
			play_sfx("arrow", -9.5, 1.0 + cp)

func play_tower_attack_sfx(tid: String, br: String = "", is_crit: bool = false) -> void:
	var cp: float = 0.05 if is_crit else 0.0
	match tid:
		"archer":
			var p: float = 0.86 if br == "sniper" else (1.14 if br == "multishot" else 1.0)
			play_sfx("arrow", -7.8 if br == "sniper" else -8.5, p + cp)
		"frost":
			var p: float = 1.18 if br == "ice_lance" else (0.88 if br == "blizzard_spire" else 1.0)
			play_sfx("frost", -8.2 if br != "" else -8.5, p + cp)
		"poison":
			var p: float = 1.12 if br == "venom_lord" else (0.84 if br == "plague_cloud" else 1.0)
			play_sfx("poison", -8.5, p + cp)
		"cannon":
			var p: float = 0.82 if br == "siege_breaker" else (1.12 if br == "cluster_bomb" else 1.0)
			play_sfx("cannon", -6.8 if br == "siege_breaker" else -7.6, p + cp)
		"lightning":
			var p: float = 0.86 if br == "thunder_orb" else (1.16 if br == "chain_storm" else 1.0)
			play_sfx("lightning", -7.6 if br == "thunder_orb" else -8.0, p + cp)
		"aura":
			if br == "war_drum":
				play_sfx("aura", -10.2, 0.88)
			elif br == "gold_totem":
				play_sfx("aura", -10.5, 1.14)
			else:
				play_sfx("aura", -10.5, 1.0)
		_:
			play_sfx(tid, -8.5, 1.0)

func play_boss_arrive_sfx(boss_id: String, dual_affix: bool = false) -> void:
	match boss_id:
		"frost_wyrm":
			play_sfx("frost", -4.2, 0.72)
			play_sfx("boss_warn", -4.8, 0.94)
		"abom_boss":
			play_sfx("poison", -4.5, 0.70)
			play_sfx("boss_warn", -4.6, 0.84)
		"infernal":
			play_sfx("cannon", -4.6, 0.66)
			play_sfx("boss_warn", -4.2, 0.82)
		"dreadlord":
			play_sfx("poison", -4.2, 0.84)
			play_sfx("aura", -5.2, 0.72)
			play_sfx("boss_warn", -4.4, 0.92)
		"pit_lord":
			play_sfx("cannon", -3.8, 0.58)
			play_sfx("shield_break", -5.8, 0.72)
			play_sfx("boss_warn", -4.0, 0.76)
		"magma_titan":
			play_sfx("cannon", -3.2, 0.54)
			play_sfx("thunder", -6.2, 0.68)
			play_sfx("boss_warn", -3.8, 0.72)
		"void_reaper":
			play_sfx("lightning", -4.0, 0.78)
			play_sfx("mythic", -6.0, 0.86)
			play_sfx("boss_warn", -4.2, 0.96)
		"lich_lord":
			play_sfx("frost", -4.0, 0.78)
			play_sfx("shield_break", -6.2, 0.74)
			play_sfx("boss_warn", -4.4, 0.86)
		_:
			play_sfx("boss_warn", -4.5, 0.90)
	if dual_affix:
		play_sfx("mythic", -6.5, 0.78)
	vibrate(35)

func play_active_skill_sfx(skill_id: String, hit_count: int = 0, had_shatter: bool = false) -> void:
	match skill_id:
		"blizzard":
			play_sfx("blizzard", -2.6, 0.94 if hit_count >= 4 else 1.02)
			play_sfx("aura", -8.2, 1.18)
		"thunder":
			play_sfx("thunder", -2.4, 1.04)
			play_sfx("cannon", -7.2, 0.82)
			if had_shatter:
				play_sfx("shield_break", -5.2, 1.16)
		_:
			play_sfx("aura", -4.0, 1.0)
	vibrate(24 if skill_id == "thunder" else 18)

func play_boss_defeat_sfx(is_major: bool = false) -> void:
	play_sfx("bounty", -2.0, 0.96 if is_major else 1.0)
	play_sfx("shield_break", -3.5, 0.78 if is_major else 0.84)
	if is_major:
		play_sfx("gacha_legend", -4.8, 0.98)
	vibrate(72 if is_major else 55)

func play_tower_sell_sfx(refund: int = 0) -> void:
	play_sfx("sell", -3.5, 0.96 if refund >= 180 else 1.02)
	if refund > 0:
		play_sfx("coin", -7.2, 1.08 if refund >= 180 else 1.14)
	vibrate(14 if refund >= 180 else 10)

func play_battle_end_sfx(kind: String) -> void:
	if kind == "victory" or kind == "vault_done" or kind == "endless_over":
		play_sfx("victory", -2.5, 1.0)
		if kind == "victory":
			play_sfx("gacha_legend", -5.8, 1.04)
		vibrate(45)
	else:
		play_sfx("defeat", -2.5, 0.96)
		vibrate(65)

func play_ice_seal_shatter_sfx() -> void:
	play_sfx("shield_break", -3.0, 1.24)
	play_sfx("frost", -4.5, 1.32)
	vibrate(25)

func play_ice_seal_thaw_sfx() -> void:
	play_sfx("frost", -6.4, 1.36)
	play_sfx("pickup", -9.2, 1.28)

var _last_ice_lock_ms: int = -1000

func play_ice_seal_lock_sfx() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_ice_lock_ms < 200:
		return
	_last_ice_lock_ms = now_ms
	play_sfx("frost", -4.0, 0.76)
	play_sfx("shield_break", -7.4, 0.72)
	vibrate(18)

func play_gem_reforge_sfx(rarity: int = 0) -> void:
	play_sfx("build", -4.8, 1.16)
	play_sfx("bond", -5.8, clampf(1.06 + float(rarity) * 0.05, 1.06, 1.30))
	vibrate(18)

var _last_ward_sfx_ms: int = -1000
var _last_serpent_shot_ms: int = -1000
var _last_bond_sfx_ms: int = -1000
var _last_elite_kill_ms: int = -1000
var _last_proc_sfx_ms: Dictionary = {}

func play_elite_kill_sfx() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_elite_kill_ms < 220:
		return
	_last_elite_kill_ms = now_ms
	play_sfx("bounty", -7.8, 1.22)
	play_sfx("coin", -8.5, 1.16)
	vibrate(12)

func play_status_proc_sfx(kind: String) -> void:
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_proc_sfx_ms.get(kind, -1000))
	if now_ms - prev_ms < 240:
		return
	_last_proc_sfx_ms[kind] = now_ms
	match kind:
		"shatter":
			play_sfx("frost", -8.2, 1.36)
			play_sfx("bond", -12.5, 1.40)
		"contagion":
			play_sfx("poison", -7.8, 0.78)
		"evade":
			play_sfx("hero_move", -10.5, 1.38)
		"smite":
			play_sfx("lightning", -6.4, 1.24)
			play_sfx("bond", -10.2, 1.32)
		"stun":
			play_sfx("cannon", -8.8, 0.72)
			play_sfx("shield_break", -11.5, 0.88)
		"venom_bite":
			play_sfx("poison", -8.0, 1.26)
			play_sfx("arrow", -12.0, 1.32)

func play_loot_pickup_sfx(kind: String) -> void:
	match kind:
		"gold":
			play_sfx("coin", -5.8, 1.06)
		"hammer":
			play_sfx("build", -5.6, 1.18)
			play_sfx("pickup", -5.0, 1.12)
		"rune":
			play_sfx("pickup", -4.6, 1.24)
			play_sfx("bond", -9.5, 1.16)
		_:
			play_sfx("pickup", -5.0, 1.0)

func play_claim_sfx(count: int = 1) -> void:
	var pitch: float = clampf(1.0 + float(mini(maxi(count, 1), 6)) * 0.04, 1.0, 1.24)
	play_sfx("pickup", -3.0, pitch)
	play_sfx("coin", -5.2, clampf(pitch + 0.08, 1.04, 1.32))

func play_frost_ward_arm_sfx(armed: bool) -> void:
	if armed:
		play_sfx("frost", -4.8, 1.22)
		play_sfx("pickup", -6.2, 1.15)
		vibrate(16)
	else:
		play_sfx("click", -4.0, 0.88)

func play_frost_ward_trigger_sfx(boss_stripped: bool = false) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if not boss_stripped and now_ms - _last_ward_sfx_ms < 350:
		return
	_last_ward_sfx_ms = now_ms
	if boss_stripped:
		play_sfx("shield_break", -3.8, 1.14)
		play_sfx("frost", -4.2, 1.04)
		vibrate(28)
	else:
		play_sfx("frost", -5.6, 1.18)

func play_holy_grace_recharge_sfx() -> void:
	play_sfx("bond", -3.5, 1.14)
	play_sfx("pickup", -4.0, 1.24)
	vibrate(30)

func play_rune_overflow_sfx() -> void:
	play_sfx("pickup", -4.2, 1.28)
	play_sfx("bond", -6.2, 1.22)

func play_hero_voice(hero_id: String, vol_db: float = -3.0) -> void:
	if hero_id == "blademaster":
		play_sfx("hero_bm", vol_db, 1.0)
	elif hero_id == "archmage":
		play_sfx("hero_am", vol_db, 1.0)
	else:
		play_sfx("hero_sh", vol_db, 1.0)

func vibrate(duration_ms: int = 25) -> void:
	if _closing or not vibration_enabled:
		return
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		Input.vibrate_handheld(clampi(duration_ms, 10, 180))

func play_hero_level_up_sfx(new_lv: int, is_milestone: bool = false) -> void:
	var pitch: float = clampf(0.98 + float(mini(new_lv, 25)) * 0.014, 0.98, 1.34)
	play_sfx("upgrade", -3.2, pitch)
	play_sfx("bond", -4.8, clampf(pitch + 0.08, 1.04, 1.42))
	if is_milestone:
		play_sfx("gacha_legend", -4.5, 1.06)
		vibrate(34)
	else:
		vibrate(18)

func play_shield_chip_sfx(shattered: bool) -> void:
	if shattered:
		play_sfx("shield_break", -2.2, 1.12)
		play_sfx("bounty", -6.5, 1.26)
		vibrate(36)
	else:
		play_sfx("shield_break", -4.6, 1.34)
		vibrate(14)

func play_wave_horn_sfx(is_early: bool, is_boss_wave: bool = false) -> void:
	if is_boss_wave:
		play_sfx("horn", -2.4, 0.86)
	elif is_early:
		play_sfx("horn", -2.8, 1.12)
		play_sfx("coin", -4.2, 1.22)
		vibrate(18)
	else:
		play_sfx("horn", -3.0, 1.0)

func play_holy_redemption_sfx() -> void:
	play_sfx("gacha_legend", -3.2, 1.04)
	play_sfx("bond", -2.8, 1.12)
	play_sfx("shield_break", -3.5, 0.92)
	vibrate(65)

func play_hero_dash_sfx(hero_id: String) -> void:
	var p_hi: float = 1.14 if hero_id == "blademaster" else (1.22 if hero_id == "archmage" else 1.06)
	play_sfx("hero_move", -3.8, p_hi)
	play_sfx("arrow" if hero_id != "archmage" else "frost", -7.5, p_hi * 1.08)
	vibrate(14)

func play_hero_dash_ready_sfx(hero_id: String) -> void:
	var p_rdy: float = 1.24 if hero_id == "archmage" else (1.16 if hero_id == "blademaster" else 1.12)
	play_sfx("hero_move", -10.2, p_rdy)
	play_sfx("pickup", -12.0, p_rdy + 0.08)

func play_hero_dash_land_sfx(hero_id: String, hit_count: int = 0) -> void:
	var boost_db: float = 0.8 if hit_count >= 3 else 0.0
	if hero_id == "blademaster":
		play_sfx("cannon", -4.6 + boost_db, 1.08)
		play_sfx("thunder", -6.2 + boost_db, 1.16)
	elif hero_id == "archmage":
		play_sfx("frost", -4.2 + boost_db, 1.12)
		play_sfx("lightning", -6.0 + boost_db, 1.18)
	else:
		play_sfx("poison", -4.4 + boost_db, 0.94)
		play_sfx("aura", -5.8 + boost_db, 1.10)
	vibrate(24 if hit_count > 0 else 14)

func play_soul_overdrive_sfx() -> void:
	play_sfx("bond", -2.2, 1.10)
	play_sfx("aura", -3.8, 1.18)
	vibrate(35)

func play_overdrive_urgent_sfx() -> void:
	play_sfx("bond", -7.2, 1.38)
	play_sfx("aura", -9.6, 1.28)
	vibrate(14)

func play_overdrive_end_sfx() -> void:
	play_sfx("aura", -6.8, 0.76)
	play_sfx("bond", -9.4, 0.82)
	vibrate(10)

func play_blood_frenzy_sfx() -> void:
	play_sfx("horn", -6.0, 1.18)
	play_sfx("cannon", -9.2, 0.74)
	play_sfx("aura", -8.4, 0.86)
	vibrate(22)

func play_active_skill_ready_sfx(skill_id: String) -> void:
	if skill_id == "blizzard":
		play_sfx("frost", -8.2, 1.34)
		play_sfx("bond", -10.5, 1.30)
	else:
		play_sfx("lightning", -8.4, 1.28)
		play_sfx("bond", -10.2, 1.36)

func play_special_boss_summon_sfx(is_xp: bool) -> void:
	if is_xp:
		play_sfx("aura", -2.2, 1.16)
		play_sfx("bond", -5.0, 1.24)
	else:
		play_sfx("bounty", -2.4, 1.05)
		play_sfx("coin", -4.8, 1.18)
	vibrate(22)

func play_anomaly_shift_sfx(anomaly_id: String) -> void:
	var pitch: float = 0.88 if anomaly_id == "blood" else (1.16 if anomaly_id == "rift" else 1.02)
	play_sfx("horn", -3.6, pitch)
	play_sfx("aura", -4.8, pitch * 1.12)

func play_boss_cast_sfx(boss_id: String, dampened: bool = false) -> void:
	var db_off: float = -2.6 if dampened else 0.0
	var p_mul: float = 0.86 if dampened else 1.0
	if boss_id == "infernal":
		play_sfx("cannon", -3.2 + db_off, 0.78 * p_mul)
		play_sfx("boss_warn", -6.5 + db_off, 0.92 * p_mul)
		vibrate(16 if dampened else 28)
	elif boss_id == "abom_boss":
		play_sfx("poison", -2.8 + db_off, 0.76 * p_mul)
		play_sfx("boss", -6.0 + db_off, 0.88 * p_mul)
		vibrate(14 if dampened else 24)
	elif boss_id == "frost_wyrm" or boss_id == "lich_lord":
		play_sfx("frost", -2.5 + db_off, (0.86 if boss_id == "frost_wyrm" else 1.02) * p_mul)
		play_sfx("shield_break", -6.2 + db_off, 1.12 * p_mul)
		vibrate(14 if dampened else 24)
	elif boss_id == "dreadlord":
		play_sfx("poison", -3.0 + db_off, 0.94 * p_mul)
		play_sfx("aura", -5.0 + db_off, 0.74 * p_mul)
		vibrate(14 if dampened else 22)
	elif boss_id == "pit_lord":
		play_sfx("cannon", -2.6 + db_off, 0.68 * p_mul)
		play_sfx("boss_warn", -5.8 + db_off, 0.80 * p_mul)
		vibrate(16 if dampened else 28)
	elif boss_id == "magma_titan":
		play_sfx("cannon", -2.2 + db_off, 0.62 * p_mul)
		play_sfx("thunder", -5.6 + db_off, 0.76 * p_mul)
		vibrate(18 if dampened else 30)
	elif boss_id == "void_reaper":
		play_sfx("lightning", -2.6 + db_off, 0.84 * p_mul)
		play_sfx("shield_break", -5.8 + db_off, 1.18 * p_mul)
		vibrate(16 if dampened else 26)
	else:
		play_sfx("bounty" if boss_id == "goblin_bounty" else "aura", -4.2 + db_off, 1.14 * p_mul)
	if dampened:
		play_sfx("bond", -9.5, 0.74)

func play_boss_overtime_sfx(ticks: int) -> void:
	var p: float = clampf(0.94 + float(mini(ticks, 5) - 1) * 0.06, 0.94, 1.18)
	play_sfx("boss_warn", -3.2, p)
	play_sfx("horn", -5.4, clampf(p * 0.84, 0.76, 1.02))
	vibrate(32)

func play_tower_upgrade_sfx(new_lv: int, use_hammer: bool = false) -> void:
	var pitch: float = clampf(0.96 + float(maxi(0, new_lv - 2)) * 0.06, 0.96, 1.20)
	play_sfx("upgrade", -3.2, pitch)
	if use_hammer:
		play_sfx("build", -5.2, clampf(pitch + 0.12, 1.04, 1.32))
	if new_lv == 4:
		play_sfx("pickup", -6.2, 1.24)
		vibrate(16)
	elif new_lv >= 5:
		play_sfx("bond", -4.0, 1.14)
		vibrate(24)

func play_wave_clear_sfx(is_milestone: bool = false) -> void:
	play_sfx("coin", -3.6, 1.12 if is_milestone else 1.04)
	play_sfx("pickup", -4.8, 1.18 if is_milestone else 1.08)
	if is_milestone:
		play_sfx("bond", -4.4, 1.10)
		vibrate(22)

func play_hero_ult_sfx(hero_id: String) -> void:
	play_hero_voice(hero_id, -2.0)
	if hero_id == "blademaster":
		play_sfx("cannon", -5.2, 1.08)
	elif hero_id == "archmage":
		play_sfx("blizzard", -5.4, 1.14)
	else:
		play_sfx("poison", -5.0, 0.96)
		play_sfx("aura", -6.2, 1.12)
	vibrate(35)

func play_hero_ult_ready_sfx(hero_id: String) -> void:
	if hero_id == "blademaster":
		play_sfx("bond", -6.8, 1.24)
		play_sfx("arrow", -12.0, 1.18)
	elif hero_id == "archmage":
		play_sfx("bond", -6.8, 1.36)
		play_sfx("frost", -11.5, 1.32)
	else:
		play_sfx("bond", -6.8, 1.28)
		play_sfx("aura", -11.5, 1.26)
	vibrate(14)

func play_bladestorm_tick_sfx(is_crit: bool = false) -> void:
	play_sfx("arrow", -7.2 if is_crit else -8.4, 0.82 if is_crit else 0.90)
	if is_crit:
		play_sfx("cannon", -11.5, 1.28)

func play_archmage_aftershock_sfx(hit_count: int = 1) -> void:
	var p_up: float = minf(0.14, float(maxi(0, hit_count - 1)) * 0.02)
	play_sfx("frost", -8.2, 1.18 + p_up)
	play_sfx("lightning", -11.4, 1.24 + p_up)

func play_relic_pick_sfx(is_abyss: bool = false) -> void:
	play_sfx("bond", -2.8, 1.14 if is_abyss else 1.06)
	if is_abyss:
		play_sfx("gacha_legend", -4.4, 1.08)
		vibrate(30)
	else:
		play_sfx("pickup", -3.6, 1.18)
		vibrate(18)

func play_bond_activate_sfx() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_bond_sfx_ms < 400:
		return
	_last_bond_sfx_ms = now_ms
	play_sfx("bond", -3.0, 1.16)
	play_sfx("aura", -5.8, 1.24)
	vibrate(16)

func play_serpent_ward_shot_sfx() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_serpent_shot_ms < 260:
		return
	_last_serpent_shot_ms = now_ms
	play_sfx("poison", -9.2, 1.22)
	play_sfx("aura", -12.5, 1.32)

func play_serpent_ward_expire_sfx() -> void:
	play_sfx("poison", -9.8, 0.78)
	play_sfx("aura", -12.8, 0.80)

func play_tower_build_sfx(tower_id: String) -> void:
	match tower_id:
		"archer":
			play_sfx("build", -3.5, 1.08)
		"frost":
			play_sfx("build", -3.8, 1.14)
			play_sfx("frost", -10.5, 1.22)
		"poison":
			play_sfx("build", -3.8, 0.94)
			play_sfx("poison", -10.5, 1.10)
		"cannon":
			play_sfx("build", -3.0, 0.86)
		"lightning":
			play_sfx("build", -3.8, 1.12)
			play_sfx("lightning", -11.0, 1.24)
		"aura":
			play_sfx("build", -3.8, 1.04)
			play_sfx("aura", -9.5, 1.18)
		_:
			play_sfx("build", -3.5, 1.0)

func play_sell_confirm_sfx() -> void:
	play_sfx("click", -3.2, 0.78)
	vibrate(14)

func play_hero_attack_sfx(hero_id: String, is_crit: bool = false) -> void:
	if hero_id == "blademaster":
		play_sfx("arrow", -7.4 if is_crit else -8.2, 0.82 if is_crit else 0.95)
	elif hero_id == "archmage":
		play_sfx("frost", -8.2 if is_crit else -8.8, 1.34 if is_crit else 1.26)
	else:
		play_sfx("lightning", -8.2 if is_crit else -8.8, 1.28 if is_crit else 1.20)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_request_quit()

func _request_quit() -> void:
	if _closing:
		return
	_closing = true
	get_tree().paused = true
	bgm_player.stop()
	bgm_player.stream = null
	for player in sfx_pool:
		player.stop()
		player.stream = null
	_stream_cache.clear()
	# stop() hands playback to the mix thread. Keep the main loop alive briefly
	# so it can consume the stop and release WAV/Ogg references before teardown.
	await get_tree().create_timer(0.18, true, false, true).timeout
	get_tree().quit()
