shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

uniform float scanline_intensity : hint_range(0.0, 0.25) = 0.045;
uniform float glitch_strength : hint_range(0.0, 1.0) = 0.0;
uniform float signal_integrity : hint_range(0.0, 100.0) = 100.0;
uniform vec4 bracket_color : source_color = vec4(0.30, 0.88, 0.96, 0.32);

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;

	// Mobile-safe horizontal interference jitter when Guide signal degrades at night
	if (glitch_strength > 0.01) {
		float step_t = floor(TIME * 12.0);
		float band = floor(uv.y * 45.0);
		float trigger = hash12(vec2(band, step_t));
		float threshold = 1.0 - (glitch_strength * 0.14);
		if (trigger > threshold) {
			float shift = (hash12(vec2(step_t, band * 1.7)) - 0.5) * 0.012 * glitch_strength;
			uv.x = clamp(uv.x + shift, 0.0, 1.0);
		}
	}

	// Minimal RGB split (only 3 texture lookups total on Mobile TBDR)
	float rgb_offset = 0.0014 * glitch_strength * (1.0 - signal_integrity / 200.0);
	float r = texture(SCREEN_TEXTURE, vec2(clamp(uv.x + rgb_offset, 0.0, 1.0), uv.y)).r;
	float g = texture(SCREEN_TEXTURE, uv).g;
	float b = texture(SCREEN_TEXTURE, vec2(clamp(uv.x - rgb_offset, 0.0, 1.0), uv.y)).b;
	vec3 col = vec3(r, g, b);

	// Subtle horizontal scanlines (240 logical lines)
	float scan = sin(SCREEN_UV.y * 240.0 * 3.14159265 * 2.0) * 0.5 + 0.5;
	col *= 1.0 - (scan * scanline_intensity);

	// Subtle corner framing brackets indicating Guide OS surveillance lens
	vec2 px = abs(SCREEN_UV - vec2(0.5)) * 2.0;
	bool in_corner_x = px.x > 0.92 && px.y > 0.965;
	bool in_corner_y = px.y > 0.90 && px.x > 0.978;
	bool is_edge = (px.x > 0.975 || px.y > 0.965) && (in_corner_x || in_corner_y);
	if (is_edge) {
		col = mix(col, bracket_color.rgb, bracket_color.a);
	}

	COLOR = vec4(col, 1.0);
}
