shader_type canvas_item;
render_mode unshaded;

// Each character can choose its own hair color while every hair Sprite2D
// shares this material. The white pixels are the recolorable hair base.
// Black pixels stay pure black so the original pixel outline and line work
// are never tinted or softened.
instance uniform vec4 hair_base_color : source_color = vec4(
	0.850980,
	0.705882,
	0.356863,
	1.0
);
// hood_up shows selected front hair inside the curved hood opening. Its lower
// edge becomes short jagged bangs above the eye row, so both eyes stay fully
// visible. Rear mass, long sides, and ties remain hidden.
instance uniform float hood_bangs_only : hint_range(0.0, 1.0) = 0.0;

instance uniform bool hair_precolored = false;
instance uniform float hair_texture_padding = 0.0;
instance uniform bool hair_use_afro_ramp = false;
instance uniform vec4 hair_afro_outline : source_color;
instance uniform vec4 hair_afro_shadow : source_color;
instance uniform vec4 hair_afro_body : source_color;
instance uniform vec4 hair_afro_light : source_color;

void fragment() {
	vec2 sample_uv = UV;
	if (hood_bangs_only > 0.5) {
		vec2 padding_uv = hair_texture_padding * TEXTURE_PIXEL_SIZE;
		vec2 native_fraction = vec2(1.0) - 2.0 * padding_uv;
		vec2 native_uv = (UV - padding_uv) / native_fraction;
		float half_width = clamp(0.12 + (native_uv.y - 0.34) * 0.85, 0.12, 0.225);
		float opening_top = 0.34 + abs(native_uv.x - 0.5) * 0.08;
		float fringe_x = (native_uv.x - 0.25) / 0.5;
		float lock_edge = abs(fract(fringe_x * 5.0) - 0.5) * 2.0;
		float bang_bottom = 0.49 + (1.0 - lock_edge) * 0.025;
		if (
			abs(native_uv.x - 0.5) > half_width
			|| native_uv.y < opening_top
			|| native_uv.y > bang_bottom
		) {
			discard;
		}
		// Shift the selected front hair down five native rows so its curved top
		// begins inside the hood; the mask trims its tips above the eyes.
		sample_uv.y = clamp(UV.y - 0.079365 * native_fraction.y, 0.0, 1.0);
	}
	vec4 source = texture(TEXTURE, sample_uv);
	float brightness = dot(source.rgb, vec3(0.299, 0.587, 0.114));
	// White becomes the selected base color. Gray stays a darker version of
	// that color, so any current or future grayscale shadow pixels survive.
	// Pure black remains pure black.
	vec3 tinted = hair_base_color.rgb * brightness;
	if (hair_use_afro_ramp) {
		tinted = hair_afro_outline.rgb;
		if (brightness >= 0.20) {
			tinted = hair_afro_shadow.rgb;
		}
		if (brightness >= 0.57) {
			tinted = hair_afro_body.rgb;
		}
		if (brightness >= 0.875) {
			tinted = hair_afro_light.rgb;
		}
	}
	vec3 pixel_color = hair_precolored ? source.rgb : tinted;
	COLOR = vec4(pixel_color, source.a);
}
