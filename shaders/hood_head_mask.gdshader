shader_type canvas_item;
render_mode unshaded;

// The hood itself is a solid shell behind the head. This mask trims only the
// back/crown and upper forehead while hood_up is active. The hood fabric stays
// above the bangs while the eyes, nose, mouth, and lower face remain visible.
instance uniform float hood_face_mask : hint_range(0.0, 1.0) = 0.0;
instance uniform bool shaded_skin = false;

void fragment() {
	vec4 vertex_modulate = COLOR;
	vec4 texel = texture(TEXTURE, UV);
	if (hood_face_mask > 0.5) {
		vec2 oval = vec2(
			(UV.x - 0.5) / 0.34,
			(UV.y - 0.53) / 0.36
		);
		if (UV.y < 0.42 || dot(oval, oval) > 1.0) {
			discard;
		}
	}
	if (shaded_skin) {
		// The graded texture already includes the legacy mask's RGB treatment.
		COLOR.a *= texel.a;
	} else {
		COLOR = texel * vertex_modulate;
	}
}
