extends RefCounted

# =============================================================================
# Dark Arcane Gilded Obsidian (暗黑魔导鎏金 · 黑曜石浮雕) Design System
# =============================================================================

# --- Core Surfaces (Deep Obsidian / Dark Indigo-Slate) ---
const OBSIDIAN_DEEP: Color = Color(0.055, 0.075, 0.115, 0.96)
const OBSIDIAN_PANEL: Color = Color(0.085, 0.112, 0.165, 0.95)
const OBSIDIAN_CARD: Color = Color(0.115, 0.148, 0.212, 0.95)
const OBSIDIAN_ELEVATED: Color = Color(0.145, 0.185, 0.258, 0.96)
const OBSIDIAN_WELL: Color = Color(0.045, 0.062, 0.095, 0.92)
const OBSIDIAN_GLASS: Color = Color(0.070, 0.095, 0.145, 0.88)
const ABYSS_BG: Color = Color(0.110, 0.062, 0.165, 0.96)
const ABYSS_WELL: Color = Color(0.070, 0.038, 0.110, 0.92)

# --- Antique Bronze & Gilded Trim ---
const GOLD_RIM: Color = Color(0.76, 0.60, 0.30, 0.94)
const GOLD_BRIGHT: Color = Color(0.97, 0.83, 0.44, 0.98)
const GOLD_MUTED: Color = Color(0.46, 0.38, 0.24, 0.78)
const GOLD_HAIRLINE: Color = Color(0.68, 0.54, 0.28, 0.42)
const SHADOW_DEEP: Color = Color(0.015, 0.022, 0.045, 0.62)

# --- Functional Accent Palette ---
# 1. Emerald Action (行动 / 出征 / 升级 / 激活)
const EMERALD_BG: Color = Color(0.095, 0.435, 0.275, 0.98)
const EMERALD_RIM: Color = Color(0.42, 0.90, 0.58, 0.96)
const EMERALD_TEXT: Color = Color(0.46, 0.96, 0.64)

# 2. Ice-Crystal Arcane / Control (魔导 / 控制 / 信息 / 魂晶)
const ICE_BG: Color = Color(0.095, 0.295, 0.475, 0.98)
const ICE_RIM: Color = Color(0.44, 0.82, 0.99, 0.96)
const ICE_TEXT: Color = Color(0.54, 0.89, 1.0)

# 3. Burnished Gold Loot / Economy (战利品 / 金币 / 锻造 / 续局)
const LOOT_BG: Color = Color(0.465, 0.315, 0.095, 0.98)
const LOOT_RIM: Color = Color(0.98, 0.82, 0.40, 0.98)
const LOOT_TEXT: Color = Color(1.0, 0.88, 0.44)

# 4. Crimson Boss Crisis / Danger (首领危机 / 警示 / 无尽 / 危险)
const CRIMSON_BG: Color = Color(0.515, 0.125, 0.145, 0.98)
const CRIMSON_RIM: Color = Color(0.98, 0.44, 0.36, 0.96)
const CRIMSON_TEXT: Color = Color(1.0, 0.50, 0.45)

# 5. Void Arcane Violet (深渊 / 羁绊 / 史诗)
const ARCANE_BG: Color = Color(0.245, 0.135, 0.395, 0.98)
const ARCANE_RIM: Color = Color(0.76, 0.56, 0.99, 0.94)
const ARCANE_TEXT: Color = Color(0.84, 0.68, 1.0)

# 6. Neutral Obsidian Slate (次级操作 / 开关未激活)
const SLATE_BG: Color = Color(0.135, 0.172, 0.238, 0.96)
const SLATE_RIM: Color = Color(0.60, 0.49, 0.28, 0.88)

# --- Typography Hierarchy (High-Contrast on Obsidian) ---
const TEXT_PRIMARY: Color = Color(0.95, 0.93, 0.88)
const TEXT_SECONDARY: Color = Color(0.69, 0.74, 0.81)
const TEXT_MUTED: Color = Color(0.49, 0.54, 0.62)
const TEXT_WARM_AMBER: Color = Color(1.0, 0.78, 0.38)
const OUTLINE_DARK: Color = Color(0.025, 0.035, 0.065, 0.96)

# --- Mobile Typography & Touch Target Constants ---
const FS_MIN: int = 14
const FS_SMALL: int = 15
const FS_BODY: int = 16
const FS_SUBTITLE: int = 18
const FS_TITLE: int = 22
const TOUCH_MIN: int = 48

# --- Shared Read-Only StyleBoxFlat Cache ---
# Returned StyleBoxFlat instances from make_* are shared and MUST be treated as read-only.
# If a caller needs to mutate properties (e.g., animated border_color), call make_mutable(sb).
const MAX_STYLE_CACHE: int = 512
static var _style_cache: Dictionary = {}
static var _toggle_active_styles: Array[StyleBoxFlat] = []
static var _toggle_inactive_styles: Array[StyleBoxFlat] = []


static func _color_key(c: Color) -> int:
	return c.to_rgba64()


static func _cache_get(key: String) -> StyleBoxFlat:
	var cached: Variant = _style_cache.get(key, null)
	return cached as StyleBoxFlat if cached != null else null


static func _cache_put(key: String, sb: StyleBoxFlat) -> StyleBoxFlat:
	if _style_cache.size() >= MAX_STYLE_CACHE:
		_style_cache.clear()
	_style_cache[key] = sb
	return sb


static func clear_cache() -> void:
	_style_cache.clear()
	_toggle_active_styles.clear()
	_toggle_inactive_styles.clear()


static func get_cache_size() -> int:
	return _style_cache.size()


static func make_mutable(sb: StyleBoxFlat) -> StyleBoxFlat:
	if sb == null:
		return StyleBoxFlat.new()
	return sb.duplicate() as StyleBoxFlat


static func _build_flat(bg: Color, border: Color, radius: int, bw: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	return sb


static func _build_panel(bg: Color, border: Color, radius: int, bw: int, pad_x: int, pad_y: int, shadow_sz: int) -> StyleBoxFlat:
	var sb := _build_flat(bg, border, radius, bw, pad_x, pad_y)
	if bw >= 2:
		sb.border_width_bottom = bw + 1
	sb.shadow_color = SHADOW_DEEP
	sb.shadow_size = shadow_sz
	sb.shadow_offset = Vector2(0.0, 3.0 if shadow_sz >= 5 else 2.0)
	return sb


static func make_flat(bg: Color, border: Color, radius: int = 8, bw: int = 2, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var key := "f|%d|%d|%d|%d|%d|%d" % [_color_key(bg), _color_key(border), radius, bw, pad_x, pad_y]
	var hit := _cache_get(key)
	if hit != null:
		return hit
	return _cache_put(key, _build_flat(bg, border, radius, bw, pad_x, pad_y))


static func make_panel(bg: Color, border: Color, radius: int = 10, bw: int = 2, pad_x: int = 12, pad_y: int = 8, shadow_sz: int = 8) -> StyleBoxFlat:
	var key := "p|%d|%d|%d|%d|%d|%d|%d" % [_color_key(bg), _color_key(border), radius, bw, pad_x, pad_y, shadow_sz]
	var hit := _cache_get(key)
	if hit != null:
		return hit
	return _cache_put(key, _build_panel(bg, border, radius, bw, pad_x, pad_y, shadow_sz))


static func make_modal_frame(pad_x: int = 18, pad_y: int = 14) -> StyleBoxFlat:
	var key := "mf|%d|%d" % [pad_x, pad_y]
	var hit := _cache_get(key)
	if hit != null:
		return hit
	var sb := _build_panel(OBSIDIAN_DEEP, GOLD_RIM, 12, 2, pad_x, pad_y, 16)
	sb.border_width_top = 2
	sb.border_width_bottom = 3
	sb.shadow_color = Color(0.0, 0.0, 0.02, 0.74)
	sb.shadow_offset = Vector2(0.0, 6.0)
	return _cache_put(key, sb)


static func make_ribbon(pad_x: int = 18, pad_y: int = 6) -> StyleBoxFlat:
	var key := "rb|%d|%d" % [pad_x, pad_y]
	var hit := _cache_get(key)
	if hit != null:
		return hit
	var sb := _build_panel(OBSIDIAN_PANEL, GOLD_RIM, 12, 2, pad_x, pad_y, 8)
	sb.border_width_top = 2
	sb.border_width_bottom = 3
	return _cache_put(key, sb)


static func make_dock(pad_x: int = 14, pad_y: int = 6, pad_left: int = -1, pad_right: int = -1) -> StyleBoxFlat:
	var pl: int = pad_x if pad_left < 0 else pad_left
	var pr: int = pad_x if pad_right < 0 else pad_right
	var key := "dk|%d|%d|%d" % [pl, pr, pad_y]
	var hit := _cache_get(key)
	if hit != null:
		return hit
	var sb := _build_panel(OBSIDIAN_DEEP, GOLD_RIM, 22, 2, pad_x, pad_y, 12)
	sb.content_margin_left = pl
	sb.content_margin_right = pr
	sb.border_width_top = 2
	sb.border_width_bottom = 3
	return _cache_put(key, sb)


static func make_pill(pad_x: int = 10, pad_y: int = 4, active_emerald: bool = false) -> StyleBoxFlat:
	if active_emerald:
		return make_panel(EMERALD_BG, EMERALD_RIM, 12, 2, pad_x, pad_y, 5)
	return make_panel(OBSIDIAN_GLASS, GOLD_RIM, 12, 1, pad_x, pad_y, 4)


static func make_card(highlighted: bool = false, pad_x: int = 14, pad_y: int = 10, mod: Color = Color.WHITE, border_override: Color = Color(0.0, 0.0, 0.0, -1.0)) -> StyleBoxFlat:
	var bg: Color = OBSIDIAN_ELEVATED if highlighted else OBSIDIAN_CARD
	var bd: Color = GOLD_BRIGHT if highlighted else GOLD_MUTED
	if mod != Color.WHITE:
		bg = Color(bg.r * mod.r, bg.g * mod.g, bg.b * mod.b, bg.a * mod.a)
		bd = Color(bd.r * mod.r, bd.g * mod.g, bd.b * mod.b, bd.a * mod.a)
	if border_override.a >= 0.0:
		bd = border_override
	var key := "cd|%d|%d|%d|%d|%d" % [1 if highlighted else 0, pad_x, pad_y, _color_key(bg), _color_key(bd)]
	var hit := _cache_get(key)
	if hit != null:
		return hit
	var sb := _build_panel(bg, bd, 10, 2 if highlighted else 1, pad_x, pad_y, 6 if highlighted else 4)
	if highlighted:
		sb.border_width_top = 2
	return _cache_put(key, sb)


static func make_abyss_card(pad_x: int = 14, pad_y: int = 10, mod: Color = Color.WHITE) -> StyleBoxFlat:
	var bg := ABYSS_BG
	var bd := CRIMSON_RIM
	if mod != Color.WHITE:
		bg = Color(bg.r * mod.r, bg.g * mod.g, bg.b * mod.b, bg.a * mod.a)
		bd = Color(bd.r * mod.r, bd.g * mod.g, bd.b * mod.b, bd.a * mod.a)
	return make_panel(bg, bd, 10, 2, pad_x, pad_y, 7)


static func make_well(pad_x: int = 10, pad_y: int = 6, border: Color = GOLD_MUTED, radius: int = 8) -> StyleBoxFlat:
	return make_flat(OBSIDIAN_WELL, border, radius, 1, pad_x, pad_y)


static func make_plaque(pad_x: int = 10, pad_y: int = 4) -> StyleBoxFlat:
	return make_panel(OBSIDIAN_WELL, GOLD_MUTED, 10, 1, pad_x, pad_y, 3)


static func make_btn_style(base_col: Color, border_col: Color, radius: int, pad_x: int, pad_y: int, pressed: bool = false, shadow_col: Color = SHADOW_DEEP, shadow_sz_override: int = -1) -> StyleBoxFlat:
	var sh_sz: int = (2 if pressed else 6) if shadow_sz_override < 0 else shadow_sz_override
	var key := "bt|%d|%d|%d|%d|%d|%d|%d|%d" % [_color_key(base_col), _color_key(border_col), radius, pad_x, pad_y, 1 if pressed else 0, _color_key(shadow_col), sh_sz]
	var hit := _cache_get(key)
	if hit != null:
		return hit
	var sb := _build_panel(base_col, border_col, radius, 2, pad_x, pad_y + (1 if pressed else 0), sh_sz)
	sb.shadow_color = shadow_col
	sb.border_width_top = 2 if not pressed else 1
	sb.border_width_bottom = 2 if pressed else 3
	return _cache_put(key, sb)


static func pick_semantic_palette(accent: Color) -> Array[Color]:
	var r: float = accent.r
	var g: float = accent.g
	var b: float = accent.b
	var mx: float = maxf(r, maxf(g, b))
	# Neutral / disabled dark slate
	if mx <= 0.30:
		return [SLATE_BG, SLATE_RIM]
	# Emerald Action (green dominant)
	if g > r * 1.12 and g >= b * 0.95:
		return [EMERALD_BG, EMERALD_RIM]
	# Burnished Gold / Amber Loot (checked BEFORE red so 0.62,0.42,0.12 maps to GOLD!)
	if r > 0.44 and g > 0.25 and b < 0.26 and (g / maxf(0.01, r)) >= 0.48:
		return [LOOT_BG, LOOT_RIM]
	# Crimson Crisis / Danger (bright red dominant, low green; excludes muted neutral browns)
	if r > 0.50 and r > g * 1.38 and r > b * 1.25:
		return [CRIMSON_BG, CRIMSON_RIM]
	# Arcane Violet (red + blue high, green low)
	if r > 0.35 and b > 0.45 and g < minf(r, b) * 0.72:
		return [ARCANE_BG, ARCANE_RIM]
	# Ice-Crystal Arcane / Control (blue dominant)
	if b > r * 1.10 and b >= g * 0.90:
		return [ICE_BG, ICE_RIM]
	# Default sleek Obsidian Slate with antique bronze trim
	return [SLATE_BG, GOLD_RIM]


static func apply_round_obsidian_btn(b: Button, dia: float = 48.0, font_sz: int = FS_MIN) -> void:
	b.custom_minimum_size = Vector2(dia, dia)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", TEXT_PRIMARY)
	b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", LOOT_TEXT)
	b.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	b.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	b.add_theme_constant_override("outline_size", 2)
	var rad: int = int(ceil(dia * 0.5))
	b.add_theme_stylebox_override("normal", make_panel(OBSIDIAN_PANEL, GOLD_RIM, rad, 2, 4, 2, 6))
	b.add_theme_stylebox_override("hover", make_panel(OBSIDIAN_ELEVATED, GOLD_BRIGHT, rad, 2, 4, 2, 8))
	b.add_theme_stylebox_override("pressed", make_panel(OBSIDIAN_WELL, GOLD_RIM.darkened(0.15), rad, 2, 4, 3, 2))
	b.add_theme_stylebox_override("disabled", make_panel(Color(0.08, 0.10, 0.14, 0.78), Color(0.32, 0.34, 0.40, 0.68), rad, 1, 4, 2, 2))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func _ensure_toggle_styles() -> void:
	if _toggle_active_styles.is_empty():
		_toggle_active_styles = [
			make_btn_style(EMERALD_BG, EMERALD_RIM, 12, 10, 4, false),
			make_btn_style(EMERALD_BG.lightened(0.09), EMERALD_RIM.lightened(0.08), 12, 10, 4, false),
			make_btn_style(EMERALD_BG.darkened(0.12), EMERALD_RIM.darkened(0.10), 12, 10, 4, true),
		]
	if _toggle_inactive_styles.is_empty():
		_toggle_inactive_styles = [
			make_btn_style(OBSIDIAN_PANEL, GOLD_MUTED, 12, 10, 4, false),
			make_btn_style(OBSIDIAN_ELEVATED, GOLD_RIM, 12, 10, 4, false),
			make_btn_style(OBSIDIAN_WELL, GOLD_MUTED, 12, 10, 4, true),
		]


static func apply_toggle_pill(b: Button, active: bool, force: bool = false) -> void:
	var state_val: int = 1 if active else 0
	if not force and int(b.get_meta(&"_ui_toggle_active", -1)) == state_val:
		return
	b.set_meta(&"_ui_toggle_active", state_val)
	_ensure_toggle_styles()
	if active:
		b.add_theme_color_override("font_color", Color(0.98, 1.0, 0.96))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", OUTLINE_DARK)
		b.add_theme_constant_override("outline_size", 2)
		b.add_theme_stylebox_override("normal", _toggle_active_styles[0])
		b.add_theme_stylebox_override("hover", _toggle_active_styles[1])
		b.add_theme_stylebox_override("pressed", _toggle_active_styles[2])
	else:
		b.add_theme_color_override("font_color", TEXT_SECONDARY)
		b.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
		b.add_theme_color_override("font_outline_color", OUTLINE_DARK)
		b.add_theme_constant_override("outline_size", 2)
		b.add_theme_stylebox_override("normal", _toggle_inactive_styles[0])
		b.add_theme_stylebox_override("hover", _toggle_inactive_styles[1])
		b.add_theme_stylebox_override("pressed", _toggle_inactive_styles[2])
