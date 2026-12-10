shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 16.0) = 4.0;
uniform bool add_margins = false;

varying vec2 v_uv;
varying vec4 v_modulate;

void vertex() {
	if (add_margins) {
		vec2 pad_uv = outline_width * TEXTURE_PIXEL_SIZE;
		VERTEX += (UV * 2.0 - 1.0) * outline_width;
		v_uv = mix(-pad_uv, vec2(1.0) + pad_uv, UV);
	} else {
		v_uv = UV;
	}
	v_modulate = COLOR;
}

void fragment() {
	vec2 in_bounds = step(vec2(0.0), v_uv) * step(v_uv, vec2(1.0));
	vec4 center = texture(TEXTURE, clamp(v_uv, vec2(0.0), vec2(1.0))) * (in_bounds.x * in_bounds.y);
	if (center.a >= 0.98) {
		COLOR = center * v_modulate;
	} else {
		float max_a = 0.0;
		int r = int(ceil(outline_width));
		float r2 = outline_width * outline_width;
		for (int dy = -r; dy <= r; dy++) {
			for (int dx = -r; dx <= r; dx++) {
				if (dx == 0 && dy == 0) {
					continue;
				}
				if (float(dx * dx + dy * dy) > r2) {
					continue;
				}
				vec2 sample_uv = v_uv + vec2(float(dx), float(dy)) * TEXTURE_PIXEL_SIZE;
				vec2 b = step(vec2(0.0), sample_uv) * step(sample_uv, vec2(1.0));
				float a = texture(TEXTURE, clamp(sample_uv, vec2(0.0), vec2(1.0))).a * (b.x * b.y);
				max_a = max(max_a, a);
			}
		}
		float outline_a = smoothstep(0.08, 0.5, max_a) * outline_color.a;
		float final_a = max(center.a, outline_a);
		if (final_a <= 0.001) {
			COLOR = vec4(0.0);
		} else {
			vec3 rgb = mix(outline_color.rgb, center.rgb, center.a);
			COLOR = vec4(rgb, final_a) * v_modulate;
		}
	}
}
