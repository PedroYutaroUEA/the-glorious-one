shader_type canvas_item;

// Block 2.4 — Unified Mobile-safe Mob Appearance Shader:
// 1. Remaps grayscale luminance sprites using 1 of 20 gradient ramps in ramp_lut (5x20):
//    Rows 0..9   = Small Mob pastel/vibrant ramps
//    Rows 10..19 = Medium Mob darker/less-pastel ramps (same 10 hue families)
// 2. Applies Guide OS daytime "corruption/glitch" distortion overlay:
//    Day (1.0) -> ominous dark-crimson/magenta static + pixel tearing
//    Night (oscillating) -> flickers between corrupted perception and real colors
//    Ending 3 / Offline (0.0) -> pure real vibrant Alpha-5 colors

uniform sampler2D ramp_lut : filter_nearest, repeat_disable;
uniform int ramp_index : hint_range(0, 19) = 0;
uniform float corruption_strength : hint_range(0.0, 1.0) = 0.0;
uniform float seed_offset = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 sample_ramp(float stop_idx, float row_v) {
	float u = (clamp(stop_idx, 0.0, 4.0) + 0.5) / 5.0;
	return texture(ramp_lut, vec2(u, row_v)).rgb;
}

void fragment() {
	vec2 uv = UV;
	vec2 tex_px = TEXTURE_PIXEL_SIZE;
	float px = floor(uv.x / tex_px.x);
	float py = floor(uv.y / tex_px.y);
	float step_t = floor(TIME * 11.0 + seed_offset * 17.3);

	// Pixel-snapped horizontal tear glitch when Guide corruption filter is active
	float glitch_tear = 0.0;
	if (corruption_strength > 0.01) {
		float band = floor(py * 0.5);
		float trig = hash12(vec2(band, step_t));
		if (trig > 1.0 - 0.32 * corruption_strength) {
			float dir = hash12(vec2(step_t + 3.1, band)) > 0.5 ? 1.0 : -1.0;
			float mag = (trig > 1.0 - 0.12 * corruption_strength) ? 2.0 : 1.0;
			uv.x += dir * mag * tex_px.x;
			glitch_tear = 1.0;
		}
	}

	vec4 src = texture(TEXTURE, uv);
	if (src.a < 0.05) {
		COLOR = vec4(0.0);
	} else {
		float lum = src.r;
		vec3 col;
		if (lum < 0.06) {
			col = vec3(0.071, 0.055, 0.094); // #120E18 crisp pupil / mouth hollow
		} else if (lum > 0.98) {
			col = vec3(0.980, 0.973, 1.000); // #FAF8FF shocking eye sclera / fangs
		} else {
			float row_v = (float(ramp_index) + 0.5) / 20.0;
			float scaled = clamp((lum - 0.11) / (0.933 - 0.11), 0.0, 1.0) * 4.0;
			float idx0 = floor(scaled);
			float idx1 = min(idx0 + 1.0, 4.0);
			float frac = scaled - idx0;
			col = mix(sample_ramp(idx0, row_v), sample_ramp(idx1, row_v), frac);
		}

		// Guide perceptual corruption filter (Day = menacing glitched anomaly; Fim 3 = off)
		if (corruption_strength > 0.01) {
			float gray = dot(col, vec3(0.299, 0.587, 0.114));
			vec3 corrupted_base = vec3(gray * 0.42) + vec3(0.34, 0.02, 0.14) * (0.45 + gray);
			// Preserve eerie glowing red/magenta shock eyes under corruption
			if (lum > 0.98) {
				corrupted_base = vec3(1.0, 0.16, 0.34);
			}
			col = mix(col, corrupted_base, 0.68 * corruption_strength);

			// Crackling pixel static & scanline noise
			float n_px = hash12(vec2(px, py) + vec2(step_t * 1.37, seed_offset * 9.1));
			if (n_px > 1.0 - 0.14 * corruption_strength) {
				col = mix(col, vec3(0.98, 0.14, 0.48), 0.85 * corruption_strength);
			} else if (n_px < 0.08 * corruption_strength) {
				col = mix(col, vec3(0.05, 0.02, 0.07), 0.85 * corruption_strength);
			} else if (glitch_tear > 0.5 && mod(py, 2.0) < 1.0) {
				col = mix(col, vec3(0.05, 0.92, 0.98), 0.45 * corruption_strength);
			}
		}

		if (flash_amount > 0.001) {
			col = mix(col, vec3(0.45, 0.98, 1.0), flash_amount);
		}

		COLOR = vec4(col, src.a) * COLOR;
	}
}
