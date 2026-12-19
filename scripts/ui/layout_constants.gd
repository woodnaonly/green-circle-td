class_name LayoutConstants
extends RefCounted

# =============================================================================
# Responsive Breakpoints & Symmetric Safe-Area Layout Helpers
# =============================================================================

# --- Horizontal Viewport Width Breakpoints ---
const BP_WIDE: float = 1380.0
const BP_NARROW: float = 1180.0
const BP_COMPACT_TOP: float = 1100.0
const BP_STATUS_STACK: float = 1060.0
const BP_NARROW_BOSS: float = 1000.0
const BP_MEDIUM: float = 960.0
const BP_COMPACT_DOCK: float = 920.0
const BP_NARROW_LOBBY: float = 860.0
const BP_TINY: float = 760.0
const BP_CREST_MIN: float = 720.0

# --- Vertical Viewport Height Breakpoints ---
const BP_COMPACT_H: float = 480.0

# --- Safe-Area Clamping Constants ---
const SAFE_H_MIN: int = 16
const SAFE_H_MAX: int = 68
const SAFE_H_PAD: int = 10
const SAFE_V_MIN: int = 8
const SAFE_V_MAX: int = 32
const SAFE_V_PAD: int = 6

const DEFAULT_SAFE_LEFT: int = 18
const DEFAULT_SAFE_RIGHT: int = 18
const DEFAULT_SAFE_TOP: int = 10
const DEFAULT_SAFE_BOTTOM: int = 10


static func is_compact_h(vp_size: Vector2) -> bool:
	return vp_size.y < BP_COMPACT_H


static func is_tiny(vp_size: Vector2) -> bool:
	return vp_size.x < BP_TINY


static func is_narrow_lobby(vp_size: Vector2) -> bool:
	return vp_size.y < BP_COMPACT_H or vp_size.x < BP_NARROW_LOBBY


static func is_compact_dock(vp_size: Vector2) -> bool:
	return vp_size.x < BP_COMPACT_DOCK


static func is_medium(vp_size: Vector2) -> bool:
	return vp_size.x < BP_MEDIUM


static func is_narrow_boss(vp_size: Vector2) -> bool:
	return vp_size.x < BP_NARROW_BOSS


static func is_status_stack(vp_size: Vector2) -> bool:
	return vp_size.x < BP_STATUS_STACK


static func is_compact_top(vp_size: Vector2) -> bool:
	return vp_size.x < BP_COMPACT_TOP


static func is_narrow(vp_size: Vector2) -> bool:
	return vp_size.x < BP_NARROW


# Pure safe-inset calculator.
# When symmetric_horizontal is true (default), horizontal insets take max(cut_l, cut_r)
# so a 180-degree landscape rotation on notched mobile devices never drops a cutout
# onto an unpadded edge.
static func compute_safe_insets(
	vp_size: Vector2,
	win_size: Vector2i,
	safe_rect: Rect2i,
	symmetric_horizontal: bool = true
) -> Dictionary:
	var left: int = DEFAULT_SAFE_LEFT
	var right: int = DEFAULT_SAFE_RIGHT
	var top: int = DEFAULT_SAFE_TOP
	var bottom: int = DEFAULT_SAFE_BOTTOM

	if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0 and vp_size.x > 0.0 and vp_size.y > 0.0:
		var sx: float = vp_size.x / float(win_size.x)
		var sy: float = vp_size.y / float(win_size.y)
		var cut_l: int = int(round(float(maxi(0, safe_rect.position.x)) * sx))
		var cut_r: int = int(round(float(maxi(0, win_size.x - (safe_rect.position.x + safe_rect.size.x))) * sx))
		var cut_t: int = int(round(float(maxi(0, safe_rect.position.y)) * sy))
		var cut_b: int = int(round(float(maxi(0, win_size.y - (safe_rect.position.y + safe_rect.size.y))) * sy))

		if symmetric_horizontal:
			var cut_h: int = maxi(cut_l, cut_r)
			var h_inset: int = clampi(cut_h + SAFE_H_PAD, SAFE_H_MIN, SAFE_H_MAX)
			left = h_inset
			right = h_inset
		else:
			left = clampi(cut_l + SAFE_H_PAD, SAFE_H_MIN, SAFE_H_MAX)
			right = clampi(cut_r + SAFE_H_PAD, SAFE_H_MIN, SAFE_H_MAX)

		top = clampi(cut_t + SAFE_V_PAD, SAFE_V_MIN, SAFE_V_MAX)
		bottom = clampi(cut_b + SAFE_V_PAD, SAFE_V_MIN, SAFE_V_MAX)

	return {
		"left": left,
		"right": right,
		"top": top,
		"bottom": bottom,
	}


static func get_safe_insets(vp_size: Vector2, symmetric_horizontal: bool = true) -> Dictionary:
	return compute_safe_insets(
		vp_size,
		DisplayServer.window_get_size(),
		DisplayServer.get_display_safe_area(),
		symmetric_horizontal
	)


static func get_safe_rect(viewport_rect: Rect2, safe_insets: Dictionary) -> Rect2:
	var sl: float = maxf(0.0, float(safe_insets.get("left", 0)))
	var sr: float = maxf(0.0, float(safe_insets.get("right", 0)))
	var st: float = maxf(0.0, float(safe_insets.get("top", 0)))
	var sb: float = maxf(0.0, float(safe_insets.get("bottom", 0)))
	var x0: float = viewport_rect.position.x + sl
	var y0: float = viewport_rect.position.y + st
	var w: float = maxf(0.0, viewport_rect.size.x - sl - sr)
	var h: float = maxf(0.0, viewport_rect.size.y - st - sb)
	return Rect2(Vector2(x0, y0), Vector2(w, h))
