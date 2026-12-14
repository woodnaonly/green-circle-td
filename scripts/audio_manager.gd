extends Node

var bgm_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var current_bgm_key: String = ""
var bgm_enabled: bool = true
var sfx_enabled: bool = true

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

var _stream_cache: Dictionary = {}
var _sfx_idx: int = 0
var _last_play_ms: Dictionary = {}
var _closing := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Desktop window close and Android Back should let the mixer release playback.
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	get_window().close_requested.connect(_request_quit)
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = -7.5
	bgm_player.finished.connect(_on_bgm_finished)
	add_child(bgm_player)
	for i in range(12):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		sfx_pool.append(p)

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
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	bgm_player.stream = st
	bgm_player.volume_db = -6.5 if key == "boss" else -8.0
	bgm_player.play()

func set_bgm_enabled(enabled: bool) -> void:
	bgm_enabled = enabled
	if not bgm_enabled:
		bgm_player.stop()
	elif current_bgm_key != "":
		var k: String = current_bgm_key
		current_bgm_key = ""
		play_bgm(k)

func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled

func play_sfx(key: String, vol_db: float = -4.0, pitch: float = 1.0) -> void:
	if _closing or not sfx_enabled:
		return
	if not SFX_PATHS.has(key):
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_play_ms.get(key, 0))
	if now_ms - prev_ms < 42:
		return
	_last_play_ms[key] = now_ms
	var st: AudioStream = _load_stream(str(SFX_PATHS[key]))
	if st == null or sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = sfx_pool[_sfx_idx % sfx_pool.size()]
	_sfx_idx += 1
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = clampf(pitch, 0.65, 1.55)
	p.play()

func play_combo_sfx(combo: int) -> void:
	var pitch: float = clampf(1.0 + float(combo) * 0.012, 1.0, 1.48)
	play_sfx("coin", -5.5, pitch)

func play_boss_interrupt_sfx() -> void:
	play_sfx("shield_break", -2.5, 1.18)
	play_sfx("thunder", -6.5, 1.32)
	vibrate(35)

func play_star_break_sfx(new_star: int, is_batch: bool = false) -> void:
	var pitch: float = clampf(0.96 + float(clampi(new_star, 1, 5)) * 0.08, 1.0, 1.38)
	play_sfx("bond", -2.8 if is_batch else -3.5, pitch)
	play_sfx("upgrade", -5.0, clampf(pitch + 0.08, 1.04, 1.44))
	vibrate(32 if is_batch else 20)

func play_claim_sfx(count: int = 1) -> void:
	var pitch: float = clampf(1.0 + float(mini(maxi(count, 1), 6)) * 0.04, 1.0, 1.24)
	play_sfx("pickup", -3.0, pitch)
	play_sfx("coin", -5.2, clampf(pitch + 0.08, 1.04, 1.32))

func play_hero_voice(hero_id: String, vol_db: float = -3.0) -> void:
	if hero_id == "blademaster":
		play_sfx("hero_bm", vol_db, 1.0)
	elif hero_id == "archmage":
		play_sfx("hero_am", vol_db, 1.0)
	else:
		play_sfx("hero_sh", vol_db, 1.0)

func vibrate(duration_ms: int = 25) -> void:
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		Input.vibrate_handheld(clampi(duration_ms, 10, 180))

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
