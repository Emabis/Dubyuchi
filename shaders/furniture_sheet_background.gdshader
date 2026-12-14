shader_type canvas_item;
render_mode unshaded;

// Punches out the furniture sheet's presentation fill so the room floor shows
// through. The supplied PNG stays byte-identical.
uniform vec4 sheet_background : source_color = vec4(0.980392, 0.941176, 0.890196, 1.0);
uniform float key_threshold : hint_range(0.0, 0.2) = 0.055;
uniform float hide_above_uv : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (hide_above_uv > 0.001 && UV.y < hide_above_uv) {
		discard;
	}
	vec4 texel = texture(TEXTURE, UV);
	float dist = distance(texel.rgb, sheet_background.rgb);
	if (texel.a < 0.5 || dist <= key_threshold) {
		discard;
	}
	COLOR = texel * COLOR;
}
