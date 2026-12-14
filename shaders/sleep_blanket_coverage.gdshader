shader_type canvas_item;

uniform sampler2D column_edges : filter_nearest, repeat_disable;
uniform float neck_y = 0.3;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 edges = texture(column_edges, vec2(UV.x, 0.5));
	vec2 source_uv = UV;
	// Lift each column's existing upper edge to the neck. Its lower edge
	// stays fixed, so the blanket and bed keep their original footprint.
	float raised_top = min(neck_y, edges.r);
	bool covered = edges.b > 0.5 && UV.y >= raised_top && UV.y <= edges.g;
	if (covered) {
		source_uv.y = mix(edges.r, edges.g,
			(UV.y - raised_top) / max(edges.g - raised_top, 0.00001));
	}
	COLOR = texture(TEXTURE, source_uv) * vertex_tint;
	// The source fold has slightly translucent pixels. A front blanket must
	// fully occlude clothing rather than let its color bleed through.
	if (covered) {
		COLOR.a = vertex_tint.a;
	}
}
