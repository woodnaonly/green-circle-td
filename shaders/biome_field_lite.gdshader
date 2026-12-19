shader_type canvas_item;
render_mode unshaded;

// Lite biome shader dedicated to biome_quality == 1 (mobile default).
// Statically omits high_detail trig/pow branches and merges paper/tension/anomaly
// vignettes into the single ground pass to eliminate fullscreen overdraw.
uniform vec4 field;
uniform float tile_span;
uniform float elapsed;
uniform int chapter;
uniform float tension : hint_range(0.0, 1.0) = 0.0;
uniform float boss_focus : hint_range(0.0, 1.0) = 0.0;
uniform float overdrive_focus : hint_range(0.0, 1.0) = 0.0;
uniform float overdrive_urgent : hint_range(0.0, 1.0) = 0.0;
uniform float wave_warmth : hint_range(0.0, 1.0) = 0.0;
uniform float skill_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 skill_tint = vec3(0.45, 0.88, 1.0);
uniform vec2 skill_origin = vec2(0.0);
uniform float skill_radius = 0.0;
uniform float bullet_time : hint_range(0.0, 1.0) = 0.0;
uniform vec3 anomaly_tint = vec3(0.0);
uniform float anomaly_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 tint;
varying vec2 place;

void vertex() {
	tint = COLOR.rgb;
	place = field.xy + UV * field.zw;
}

void fragment() {
	vec2 uv = place / tile_span;
	vec3 ink = texture(TEXTURE, uv).rgb * tint;

	if (chapter == 2) {
		float ripple = sin(place.y * 0.081 + elapsed * 2.15 + sin(place.x * 0.038));
		float molten = smoothstep(0.075, 0.50, ink.r - ink.b);
		float flow = 0.5 + 0.5 * sin(dot(place, vec2(0.029, -0.041)) - elapsed * 1.60 + 0.46 * ripple);
		float pulse = 0.5 + 0.5 * sin(1.13 * elapsed + place.x * 0.006);
		float lava_boost = 1.0 + 0.45 * tension + 0.32 * boss_focus;
		ink *= mix(1.0, mix(0.95, 1.03, flow), 1.0 - molten);
		ink += vec3(1.0, 0.53, 0.09) * molten * (0.043 + 0.084 * pulse + 0.138 * flow * flow) * lava_boost;
		float core = smoothstep(0.32, 0.56, ink.r - ink.b);
		float core_beat = 0.5 + 0.5 * sin(elapsed * (2.35 + 0.55 * boss_focus) + place.y * 0.011 - place.x * 0.008);
		ink += vec3(1.0, 0.88, 0.45) * (molten * flow * flow * 0.09 + core * core_beat * 0.12) * lava_boost;
		ink = mix(ink, ink * vec3(0.92, 0.90, 0.98), (1.0 - molten) * 0.18 * tension);
		ink += vec3(0.060, 0.018, 0.0) * molten * tension;
	} else if (chapter == 1) {
		float bend = sin(place.x * 0.019 - elapsed * 0.52);
		float drift = sin(dot(place, vec2(0.010, 0.049)) - elapsed * 0.73 + 0.86 * bend);
		float bank = sin(dot(place, vec2(0.014, -0.024)) - elapsed * 0.36);
		float frost = smoothstep(0.02, 1.15, drift + 0.53 * bank);
		ink = mix(ink, vec3(0.37, 0.68, 0.88), 0.089 * (1.0 - frost));
		ink = mix(ink, vec3(0.98, 1.0, 1.0), 0.24 * frost);
		ink = mix(ink, ink * vec3(0.88, 0.96, 1.07), 0.26 * tension + 0.14 * boss_focus);
	} else {
		float wind = sin(0.65 * elapsed + dot(place, vec2(-0.009, 0.021)));
		float dapple = sin(place.x * 0.037 + 0.90 * wind) + sin(place.y * 0.053 + place.x * 0.011 - wind);
		float sun = smoothstep(0.64, 1.94, dapple);
		ink += vec3(0.118, 0.090, 0.022) * sun - vec3(0.014, 0.017, 0.003);
		ink = mix(ink, ink * vec3(1.03, 0.94, 0.86), 0.26 * tension + 0.12 * boss_focus);
	}

	if (anomaly_strength > 0.01) {
		float a_wave = 0.5 + 0.5 * sin(dot(place, vec2(0.015, 0.019)) - elapsed * 1.15);
		ink = mix(ink, ink + anomaly_tint * (0.08 + 0.09 * a_wave), anomaly_strength * 0.68);
	}

	float uv_dist = length(UV - vec2(0.5));
	float edge_r = smoothstep(0.36, 0.78, uv_dist);

	if (boss_focus > 0.01) {
		float b_pulse = 0.88 + 0.12 * sin(elapsed * 2.4);
		vec3 vig_tint = (chapter == 1) ? vec3(0.76, 0.86, 0.98) : ((chapter == 2) ? vec3(0.92, 0.74, 0.72) : vec3(0.84, 0.78, 0.70));
		ink = mix(ink, ink * vig_tint * 0.82, edge_r * boss_focus * b_pulse * 0.42);
		vec3 focus_lift = (chapter == 1) ? vec3(0.018, 0.028, 0.036) : ((chapter == 2) ? vec3(0.036, 0.022, 0.012) : vec3(0.030, 0.026, 0.012));
		ink += focus_lift * (1.0 - edge_r) * boss_focus * b_pulse;
	}
	if (overdrive_focus > 0.01) {
		float od_spd = mix(2.2, 6.4, overdrive_urgent);
		float od_edge = smoothstep(0.24, 0.72, uv_dist);
		float od_pulse = 0.76 + 0.24 * sin(elapsed * od_spd);
		float ley = 0.5 + 0.5 * sin(dot(place, vec2(0.022, 0.016)) - elapsed * 1.45);
		vec3 od_col = mix(vec3(0.28, 0.86, 0.96), vec3(1.0, 0.86, 0.36), 0.45 + 0.35 * sin(elapsed * 1.8 + place.x * 0.008));
		od_col = mix(od_col, vec3(1.0, 0.66, 0.22), overdrive_urgent * 0.45);
		ink += od_col * (0.045 + 0.075 * ley) * od_edge * overdrive_focus * od_pulse;
		float od_center = (1.0 - od_edge) * (0.012 + 0.018 * ley) * (1.0 + 0.45 * overdrive_urgent);
		ink += od_col * od_center * overdrive_focus * od_pulse;
	}
	if (wave_warmth > 0.005) {
		float w_rad = 1.0 - smoothstep(0.08, 0.78, uv_dist);
		vec3 w_col = (chapter == 1) ? vec3(0.11, 0.16, 0.19) : ((chapter == 2) ? vec3(0.19, 0.12, 0.05) : vec3(0.16, 0.14, 0.06));
		float w_shimmer = 0.86 + 0.14 * sin(dot(place, vec2(0.011, -0.009)) + elapsed * 2.2);
		ink += w_col * (0.28 + 0.72 * w_rad) * w_shimmer * wave_warmth * 0.44;
	}
	if (skill_flash > 0.005) {
		if (skill_radius > 1.0) {
			float wd = length(place - skill_origin);
			float ring_r = skill_radius * (1.0 - skill_flash * 0.72);
			float band = exp(-pow((wd - ring_r) / 28.0, 2.0));
			float loc_glow = 1.0 - smoothstep(0.0, skill_radius * 1.15, wd);
			ink += skill_tint * (0.10 + 0.58 * band + 0.28 * loc_glow) * skill_flash * 0.32;
		} else {
			float s_rad = 1.0 - smoothstep(0.12, 0.82, uv_dist);
			float s_rim = smoothstep(0.32, 0.82, uv_dist);
			ink += skill_tint * (0.14 + 0.42 * s_rad + 0.34 * s_rim) * skill_flash * 0.24;
		}
	}
	if (bullet_time > 0.01) {
		float bt_edge = smoothstep(0.24, 0.78, uv_dist);
		vec3 bt_tint = (chapter == 1) ? vec3(0.84, 0.90, 0.96) : vec3(0.88, 0.85, 0.80);
		ink = mix(ink, ink * bt_tint * (1.0 - 0.17 * bt_edge), bullet_time);
	}

	// Merged paper light + tension/anomaly vignettes (0.57/0.55 lite scale)
	float p_r = clamp(length(UV - vec2(0.43, 0.44)) * 1.251, 0.0, 1.0);
	vec3 p_glow_col = (chapter == 1) ? vec3(0.76, 0.94, 1.00) : ((chapter == 2) ? vec3(1.00, 0.60, 0.27) : vec3(1.00, 0.91, 0.53));
	float p_glow_a = ((chapter == 1) ? 0.036 : ((chapter == 2) ? 0.048 : 0.038)) * 0.57;
	vec3 p_edge_col = (chapter == 1) ? vec3(0.05, 0.11, 0.19) : ((chapter == 2) ? vec3(0.15, 0.06, 0.05) : vec3(0.14, 0.09, 0.04));
	float p_edge_a = ((chapter == 2) ? 0.125 : 0.115) * 0.57;
	ink = mix(ink, p_glow_col, p_glow_a * (1.0 - smoothstep(0.0, 0.36, p_r)));
	ink = mix(ink, p_edge_col, p_edge_a * smoothstep(0.61, 1.0, p_r));

	if (tension > 0.02) {
		float t_pulse = tension * (0.88 + 0.12 * sin(elapsed * 2.6)) * 0.57;
		vec3 t_rim = (chapter == 1) ? vec3(0.05, 0.16, 0.28) : ((chapter == 2) ? vec3(0.35, 0.08, 0.06) : vec3(0.29, 0.07, 0.09));
		float t_alpha = (chapter == 1) ? 0.28 : ((chapter == 2) ? 0.30 : 0.26);
		ink = mix(ink, t_rim, clamp(edge_r * t_alpha * t_pulse, 0.0, 1.0));
	}
	if (anomaly_strength > 0.02) {
		float a_edge = smoothstep(0.46, 0.74, uv_dist);
		float a_alpha = 0.22 * anomaly_strength * (0.80 + 0.20 * sin(elapsed * 2.1)) * 0.55;
		ink = mix(ink, anomaly_tint, clamp(a_edge * a_alpha, 0.0, 1.0));
	}

	COLOR = vec4(ink, 1.0);
}
