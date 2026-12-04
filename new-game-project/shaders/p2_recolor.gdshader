shader_type canvas_item;

// Simplified 4-Color Palette
uniform vec4 col_orange     : source_color = vec4(1.0, 0.4, 0.4, 1.0); // Head (was green)
uniform vec4 col_green      : source_color = vec4(0.25, 0.72, 0.22, 1.0); // Body main (was light/mid skin)
uniform vec4 col_dark_green : source_color = vec4(0.14, 0.48, 0.14, 1.0); // Body shadow (was dark skin)
uniform vec4 col_grey       : source_color = vec4(0.55, 0.58, 0.60, 1.0); // Bandana & weapon (was light grey)

// Original palette reference colors
const vec3 ORIG_HEAD       = vec3(119.0 / 255.0, 255.0 / 255.0, 123.0 / 255.0);
const vec3 ORIG_SKIN_LIGHT = vec3(255.0 / 255.0, 164.0 / 255.0, 119.0 / 255.0);
const vec3 ORIG_SKIN_MID   = vec3(255.0 / 255.0, 154.0 / 255.0, 104.0 / 255.0);
const vec3 ORIG_SKIN_DARK  = vec3(186.0 / 255.0, 107.0 / 255.0,  68.0 / 255.0);
const vec3 ORIG_WHITE      = vec3(195.0 / 255.0, 195.0 / 255.0, 195.0 / 255.0);

bool match_color(vec3 c1, vec3 c2) {
	return distance(c1, c2) < 0.15;
}

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV);
	if (tex_color.a < 0.01) {
		COLOR = tex_color;
	} else {
		vec3 rgb = tex_color.rgb;
		vec3 out_rgb = rgb;

		if (match_color(rgb, ORIG_HEAD)) {
			out_rgb = col_orange.rgb;
		} else if (match_color(rgb, ORIG_SKIN_LIGHT) || match_color(rgb, ORIG_SKIN_MID)) {
			out_rgb = col_green.rgb;
		} else if (match_color(rgb, ORIG_SKIN_DARK)) {
			out_rgb = col_dark_green.rgb;
		} else if (match_color(rgb, ORIG_WHITE)) {
			out_rgb = col_grey.rgb;
		}

		COLOR = vec4(out_rgb, tex_color.a) * COLOR;
	}
}