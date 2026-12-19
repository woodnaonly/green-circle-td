extends "res://tests/balance_diagnostics.gd"

# Standalone order-of-impact diagnostic. No enemy ticks, DoT ticks, or boss cleanses.
func _ready() -> void:
	AudioManager.set_sfx_enabled(false)
	AudioManager.set_bgm_enabled(false)
	_reset_meta_zero()
	a = Arena.new()
	add_child(a)
	a.size = Vector2(1280, 720)
	a.set_process(false)
	await get_tree().process_frame
	for tower in ["cannon", "poison", "frost"]:
		for branch in GameData.TOWERS[tower].branches:
			if branch.id == "siege_breaker":
				continue
			var strong_first := _ordered_hits(tower, branch.id, true)
			var weak_first := _ordered_hits(tower, branch.id, false)
			print("SHRED | %s | siege x4 then weak: %.1f -> %.1f, hit %.3f -> %.3f | weak then siege x4: %.1f -> %.1f, hit %.3f -> %.3f" % [
				branch.id, strong_first.x, strong_first.y, strong_first.z, strong_first.w,
				weak_first.x, weak_first.y, weak_first.z, weak_first.w])
			if strong_first.y < strong_first.x or strong_first.w < strong_first.z:
				_warn("An allied hit reduced active shred: " + str(branch.id))
	print("armor_shred_probe: seed=%d, %d fixture checks, %d failures, %d anomalies" % [SIM_SEED, checks, failures, warnings])
	get_tree().quit(1 if failures > 0 or (warnings > 0 and "--strict" in OS.get_cmdline_user_args()) else 0)

func _ordered_hits(tower: String, branch: String, strong_first: bool) -> Vector4:
	var pair := _setup_pair("cannon", tower)
	_upgrade(pair[0], 4, "siege_breaker")
	_upgrade(pair[1], 4, branch)
	var en := _target(a.pads[pair[0]].pos.lerp(a.pads[pair[1]].pos, 0.5))
	_check(en.armor == 20.0 and en.armor_shred == 0.0, "Unexpected starting armor")
	var result := Vector4.ZERO
	for strong in [strong_first, not strong_first]:
		for i in range(4 if strong else 1):
			_fire(pair[0] if strong else pair[1])
		var shred := float(en.armor_shred)
		_check(shred > 0.0 and (not strong or is_equal_approx(shred, 12.0)), "Shred stack not applied")
		# Use the same 100 raw, no-penetration physical hit after each group of live projectiles.
		var hp := float(en.hp)
		a._apply_damage(en, 100.0, "archer", false)
		var hit := hp - float(en.hp)
		_check(hit > 0.0 and en.hp > 0.0 and en.armor_shred == shred, "Invalid follow-up damage")
		if strong == strong_first:
			result.x = shred
			result.z = hit
		else:
			result.y = shred
			result.w = hit
	return result
