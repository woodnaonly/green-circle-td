shader_type canvas_item;
render_mode unshaded;

// Only the original, repeating ground tile is sampled. No copy of the screen,
// depth, postprocessing or distortion of the route and characters.
uniform vec4 field;
uniform float tile_span;
uniform float elapsed;
uniform int chapter;
uniform bool high_detail = true;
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
uniform int anomaly_kind = 0;
varying vec3 tint;
varying vec2 place;

void vertex() {
	tint = COLOR.rgb;
	place = field.xy + UV * field.zw;
}

void fragment() {
	vec2 uv = place / tile_span;
	vec3 ink;
	if (chapter == 2) {
		// Refract by less than one world pixel. Red/orange channels pick out
		// the original hot seams; the violet plates stay dark and readable.
		float ripple = sin(place.y * 0.081 + elapsed * 2.15 + sin(place.x * 0.038));
		if (high_detail) {
			float thermal = sin(place.y * 0.145 + elapsed * (3.6 + 0.9 * boss_focus) + place.x * 0.045);
			uv.x += (ripple * 0.76 + thermal * 0.28 * (1.0 + 0.35 * tension)) / tile_span;
			uv.y += (cos(place.x * 0.062 - elapsed * 2.4) * 0.34 - thermal * 0.16) / tile_span;
		}
		ink = texture(TEXTURE, uv).rgb * tint;
		float molten = smoothstep(0.075, 0.50, ink.r - ink.b);
		float flow = 0.5 + 0.5 * sin(dot(place, vec2(0.029, -0.041)) - elapsed * 1.60 + 0.46 * ripple);
		float pulse = 0.5 + 0.5 * sin(1.13 * elapsed + place.x * 0.006);
		float lava_boost = 1.0 + 0.45 * tension + 0.32 * boss_focus;
		ink *= mix(1.0, mix(0.95, 1.03, flow), 1.0 - molten);
		ink += vec3(1.0, 0.53, 0.09) * molten * (0.043 + 0.084 * pulse + 0.138 * flow * flow) * lava_boost;
		float core = smoothstep(0.32, 0.56, ink.r - ink.b);
		float core_beat = 0.5 + 0.5 * sin(elapsed * (2.35 + 0.55 * boss_focus) + place.y * 0.011 - place.x * 0.008);
		ink += vec3(1.0, 0.88, 0.45) * (molten * flow * flow * 0.09 + core * core_beat * 0.12) * lava_boost;
		if (high_detail) {
			float ash_veil = smoothstep(0.22, 0.88, sin(dot(place, vec2(0.0072, 0.0054)) - elapsed * 0.28) * 0.6 + sin(dot(place, vec2(-0.0051, 0.0086)) + elapsed * 0.19) * 0.4);
			ink *= mix(1.0, 0.90, ash_veil * (1.0 - molten) * 0.72);
			float rim_seam = molten * (1.0 - molten) * 4.0;
			float rim_glint = pow(0.5 + 0.5 * sin(dot(place, vec2(0.044, -0.052)) + elapsed * 2.6 + ripple), 3.0);
			ink += (vec3(0.42, 0.14, 0.06) * (0.28 + 0.22 * pulse) + vec3(1.0, 0.72, 0.28) * rim_glint * 0.24) * rim_seam * lava_boost;
			// World-anchored warm reliquary hearth-pools on cooled obsidian plates
			float hearth_a = sin(dot(place, vec2(0.011, 0.016)) - elapsed * 0.42);
			float hearth_b = sin(dot(place, vec2(-0.014, 0.009)) + elapsed * 0.31);
			float hearth = smoothstep(0.45, 1.0, hearth_a * hearth_b) * (1.0 - molten);
			ink += mix(vec3(0.20, 0.08, 0.14), vec3(0.30, 0.10, 0.08), boss_focus * 0.65) * hearth * (0.42 + 0.35 * tension + 0.38 * boss_focus);
			// Orthogonal amber-gold obsidian crystal micro-glints
			float og1 = sin(place.x * 0.16 + place.y * 0.12 + elapsed * 1.15);
			float og2 = sin(place.x * 0.13 - place.y * 0.18 - elapsed * 0.85);
			float o_glint = pow(smoothstep(0.64, 1.0, og1 * og2), 2.0) * (1.0 - molten);
			ink += vec3(1.0, 0.78, 0.36) * o_glint * 0.18 * (1.0 + 0.30 * tension + 0.36 * boss_focus);
			// World-anchored glowing magma crust fissures on cooled basalt plates
			float fiss = pow(1.0 - abs(sin(dot(place, vec2(0.017, -0.024)) + 0.55 * ripple)), 10.0) * (1.0 - molten);
			float fiss_beat = 0.55 + 0.45 * sin(elapsed * 1.45 + place.y * 0.009);
			float fiss_surge = pow(0.5 + 0.5 * sin(dot(place, vec2(0.031, 0.022)) - elapsed * (2.8 + 0.8 * boss_focus)), 4.0);
			ink += vec3(0.95, 0.34, 0.08) * fiss * (0.24 * fiss_beat + 0.16 * fiss_surge) * lava_boost;
			ink += vec3(1.0, 0.86, 0.42) * fiss * fiss * (0.14 * core_beat + 0.22 * fiss_surge) * lava_boost;
			// Storybook cold-pressed parchment weave on cooled obsidian plates
			float lava_weave = sin(place.x * 0.24) * sin(place.y * 0.24) * (1.0 - molten) * 0.014;
			ink += vec3(0.032, 0.020, 0.016) * lava_weave;
		}
		ink = mix(ink, ink * vec3(0.92, 0.90, 0.98), (1.0 - molten) * 0.18 * tension);
		ink += vec3(0.060, 0.018, 0.0) * molten * tension;
	} else if (chapter == 1) {
		ink = texture(TEXTURE, uv).rgb * tint;
		// Long wisps curl over the snow, crossing the ground at two speeds.
		float bend = sin(place.x * 0.019 - elapsed * 0.52);
		float drift = sin(dot(place, vec2(0.010, 0.049)) - elapsed * 0.73 + 0.86 * bend);
		float bank = sin(dot(place, vec2(0.014, -0.024)) - elapsed * 0.36);
		float frost = smoothstep(0.02, 1.15, drift + 0.53 * bank);
		if (high_detail) {
			frost += 0.28 * smoothstep(0.62, 1.0, sin(place.y * 0.12 + 1.6 * bank + bend - elapsed));
		}
		ink = mix(ink, vec3(0.37, 0.68, 0.88), 0.089 * (1.0 - frost));
		ink = mix(ink, vec3(0.98, 1.0, 1.0), 0.24 * frost);
		ink = mix(ink, ink * vec3(0.88, 0.96, 1.07), 0.26 * tension + 0.14 * boss_focus);
		if (high_detail) {
			float ridge = 0.5 + 0.5 * sin(dot(place, vec2(0.032, 0.058)) + 0.65 * bank);
			ink *= mix(0.96, 1.03, smoothstep(0.25, 0.85, ridge));
			float g1 = sin(place.x * 0.17 + place.y * 0.13 + elapsed * 1.45);
			float g2 = sin(place.x * 0.14 - place.y * 0.19 - elapsed * 0.95);
			float glint = pow(smoothstep(0.58, 1.0, g1 * g2), 2.0);
			float frost_boss = 1.0 + 0.35 * tension + 0.42 * boss_focus;
			ink += vec3(0.78, 0.96, 1.0) * glint * 0.22 * frost_boss;
			float crevasse = pow(1.0 - abs(sin(dot(place, vec2(0.019, -0.027)) + 0.55 * bend)), 8.0) * (1.0 - frost);
			ink = mix(ink, ink * vec3(0.76, 0.90, 1.04), crevasse * 0.42);
			float crev_lip = pow(1.0 - abs(sin(dot(place + vec2(0.0, 5.5), vec2(0.019, -0.027)) + 0.55 * bend)), 10.0) * (1.0 - frost);
			float rift_beat = 0.5 + 0.5 * sin(elapsed * (1.95 + 0.65 * boss_focus) + place.x * 0.010 - place.y * 0.012);
			ink += vec3(0.14, 0.22, 0.28) * crev_lip * (1.0 - crevasse) * (0.45 + 0.36 * boss_focus * rift_beat);
			ink += vec3(0.26, 0.82, 0.98) * crevasse * rift_beat * 0.22 * boss_focus;
			float au_a = sin(dot(place, vec2(0.008, 0.013)) - elapsed * (0.34 + 0.14 * boss_focus));
			float au_b = sin(dot(place, vec2(-0.012, 0.007)) + elapsed * (0.23 + 0.10 * boss_focus));
			float aurora = smoothstep(0.42, 1.0, au_a * au_b) * (1.0 - frost);
			ink += mix(vec3(0.08, 0.19, 0.24), vec3(0.14, 0.34, 0.38), boss_focus * 0.65) * aurora * (0.28 + 0.45 * tension + 0.48 * boss_focus);
			float ic1 = sin(place.x * 0.052 + place.y * 0.038 - elapsed * 0.55);
			float ic2 = sin(place.x * 0.041 - place.y * 0.059 + elapsed * 0.42);
			float ice_caustic = pow(smoothstep(0.35, 1.0, ic1 * ic2), 2.0) * (1.0 - frost) * (1.0 - crevasse);
			ink += vec3(0.10, 0.22, 0.28) * ice_caustic * (0.14 + 0.12 * boss_focus);
			// Storybook cold-pressed paper weave on frost plains
			float frost_weave = sin(place.x * 0.24) * sin(place.y * 0.24) * 0.014;
			ink += vec3(0.020, 0.028, 0.034) * frost_weave;
			float storm_sh = smoothstep(0.20, 0.86, sin(dot(place, vec2(0.0078, 0.0056)) - elapsed * 0.26) * 0.6 + sin(dot(place, vec2(-0.0054, 0.0082)) + elapsed * 0.18) * 0.4);
			ink *= mix(1.0, 0.925, storm_sh * (0.62 + 0.18 * boss_focus));
		}
	} else {
		ink = texture(TEXTURE, uv).rgb * tint;
		// The sun patches sway in place rather than sliding with the camera.
		float wind = sin(0.65 * elapsed + dot(place, vec2(-0.009, 0.021)));
		float dapple = sin(place.x * 0.037 + 0.90 * wind) + sin(place.y * 0.053 + place.x * 0.011 - wind);
		if (high_detail) {
			dapple += 0.52 * sin(dot(place, vec2(-0.081, 0.072)) + elapsed * 0.54);
		}
		float sun = smoothstep(0.64, 1.94, dapple);
		ink += vec3(0.118, 0.090, 0.022) * sun - vec3(0.014, 0.017, 0.003);
		if (high_detail) {
			float sun_rim = sun * (1.0 - sun) * 4.0;
			float meadow_beat = 0.85 + 0.15 * sin(elapsed * 2.1 + place.x * 0.007);
			ink += vec3(0.048, 0.036, 0.008) * sun_rim * (1.0 + 0.42 * boss_focus * meadow_beat);
		}
		if (high_detail) {
			float breeze = smoothstep(0.35, 0.95, sin(dot(place, vec2(0.018, 0.031)) - elapsed * 1.15 + 0.5 * wind));
			float paper_glint = pow(smoothstep(0.72, 1.0, sin(place.x * 0.095 - place.y * 0.082 + elapsed * 0.85)), 2.0);
			float weave = sin(place.x * 0.24) * sin(place.y * 0.24) * sun * 0.018;
			float cloud_sh = smoothstep(0.18, 0.85, sin(dot(place, vec2(0.0085, -0.0062)) - elapsed * 0.24) * 0.6 + sin(dot(place, vec2(-0.0048, 0.0094)) + elapsed * 0.17) * 0.4);
			float dg1 = sin(place.x * 0.15 + place.y * 0.11 + elapsed * 1.25);
			float dg2 = sin(place.x * 0.12 - place.y * 0.17 - elapsed * 0.90);
			float dew_glint = pow(smoothstep(0.66, 1.0, dg1 * dg2), 2.0) * sun;
			float mc_caustic = 0.5 + 0.5 * sin(place.x * 0.068 - elapsed * 0.78 + sin(place.y * 0.054 + elapsed * 0.46));
			ink += vec3(0.042, 0.048, 0.012) * breeze + vec3(0.055, 0.046, 0.022) * paper_glint + vec3(0.030, 0.024, 0.012) * weave + vec3(0.96, 1.0, 0.72) * dew_glint * (0.16 + 0.09 * boss_focus) + vec3(1.0, 0.94, 0.62) * mc_caustic * sun * 0.032;
			ink *= mix(1.0, 0.935, cloud_sh * (0.68 + 0.22 * boss_focus));
		}
		ink = mix(ink, ink * vec3(1.03, 0.94, 0.86), 0.26 * tension + 0.12 * boss_focus);
	}

	if (anomaly_strength > 0.01) {
		float a_wave = 0.5 + 0.5 * sin(dot(place, vec2(0.015, 0.019)) - elapsed * 1.15);
		float a_pat = a_wave;
		if (high_detail) {
			if (anomaly_kind == 1) {
				float vein = abs(sin(dot(place, vec2(0.022, -0.017)) + elapsed * 0.85) * cos(dot(place, vec2(-0.013, 0.024)) - elapsed * 0.62));
				a_pat = mix(a_wave, smoothstep(0.08, 0.42, 1.0 - vein), 0.58);
			} else if (anomaly_kind == 2) {
				float seam = abs(sin(dot(place, vec2(0.032, 0.026)) - elapsed * 1.45));
				a_pat = mix(a_wave, pow(smoothstep(0.62, 0.98, 1.0 - seam), 1.6), 0.62);
			} else if (anomaly_kind == 3) {
				float eddy = 0.5 + 0.5 * sin(dot(place, vec2(0.018, 0.014)) + sin(dot(place, vec2(-0.012, 0.021)) + elapsed * 0.9) * 1.8 - elapsed * 1.05);
				a_pat = mix(a_wave, eddy, 0.60);
			}
		}
		ink = mix(ink, ink + anomaly_tint * (0.08 + 0.09 * a_pat), anomaly_strength * 0.68);
	}
	if (high_detail) {
		float key_slope = clamp(dot(UV - vec2(0.5), vec2(-0.55, -0.75)), -0.5, 0.5);
		ink *= vec3(1.0 + 0.052 * key_slope, 1.0 + 0.042 * key_slope, 1.0 - 0.020 * key_slope);
		float shaft_coord = dot(place, vec2(0.0085, -0.0062)) - elapsed * 0.14;
		float shaft = pow(smoothstep(0.35, 1.0, 0.5 + 0.5 * sin(shaft_coord) * cos(shaft_coord * 0.43 + 1.2)), 2.0);
		vec3 shaft_col = (chapter == 1) ? vec3(0.042, 0.072, 0.088) : ((chapter == 2) ? vec3(0.070, 0.028, 0.012) : vec3(0.064, 0.052, 0.018));
		vec3 od_shaft = mix(vec3(0.048, 0.078, 0.092), vec3(0.092, 0.064, 0.020), overdrive_urgent);
		shaft_col = mix(shaft_col, od_shaft, overdrive_focus * 0.48);
		float shaft_gain = 1.0 + 0.24 * boss_focus + 0.30 * overdrive_focus;
		ink += shaft_col * shaft * shaft_gain * (0.65 + 0.35 * clamp(key_slope + 0.5, 0.0, 1.0));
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
		if (high_detail) {
			float ley_b = pow(1.0 - abs(sin(dot(place, vec2(-0.015, 0.021)) + elapsed * 1.1)), 6.0);
			ley = mix(ley, ley_b, 0.55);
		}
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

	// Merged paper light + tension/anomaly vignettes (eliminates fullscreen overdraw passes)
	float vig_scale = high_detail ? 1.0 : 0.57;
	float p_r = clamp(length(UV - vec2(0.43, 0.44)) * 1.251, 0.0, 1.0);
	vec3 p_glow_col = (chapter == 1) ? vec3(0.76, 0.94, 1.00) : ((chapter == 2) ? vec3(1.00, 0.60, 0.27) : vec3(1.00, 0.91, 0.53));
	float p_glow_a = ((chapter == 1) ? 0.036 : ((chapter == 2) ? 0.048 : 0.038)) * vig_scale;
	vec3 p_edge_col = (chapter == 1) ? vec3(0.05, 0.11, 0.19) : ((chapter == 2) ? vec3(0.15, 0.06, 0.05) : vec3(0.14, 0.09, 0.04));
	float p_edge_a = ((chapter == 2) ? 0.125 : 0.115) * vig_scale;
	ink = mix(ink, p_glow_col, p_glow_a * (1.0 - smoothstep(0.0, 0.36, p_r)));
	ink = mix(ink, p_edge_col, p_edge_a * smoothstep(0.61, 1.0, p_r));

	if (tension > 0.02) {
		float t_pulse = tension * (0.88 + 0.12 * sin(elapsed * 2.6)) * vig_scale;
		vec3 t_rim = (chapter == 1) ? vec3(0.05, 0.16, 0.28) : ((chapter == 2) ? vec3(0.35, 0.08, 0.06) : vec3(0.29, 0.07, 0.09));
		float t_alpha = (chapter == 1) ? 0.28 : ((chapter == 2) ? 0.30 : 0.26);
		ink = mix(ink, t_rim, clamp(edge_r * t_alpha * t_pulse, 0.0, 1.0));
	}
	if (anomaly_strength > 0.02) {
		float a_edge = smoothstep(0.46, 0.74, uv_dist);
		float a_scale = high_detail ? 1.0 : 0.55;
		float a_alpha = 0.22 * anomaly_strength * (0.80 + 0.20 * sin(elapsed * 2.1)) * a_scale;
		ink = mix(ink, anomaly_tint, clamp(a_edge * a_alpha, 0.0, 1.0));
	}

	COLOR = vec4(ink, 1.0);
}
