shader_type canvas_item;
render_mode unshaded;

uniform float animation_time = 0.0;


float soft_rect(vec2 uv, vec2 minimum, vec2 maximum, float feather) {
	float left_edge = smoothstep(minimum.x, minimum.x + feather, uv.x);
	float right_edge = 1.0 - smoothstep(maximum.x - feather, maximum.x, uv.x);
	float top_edge = smoothstep(minimum.y, minimum.y + feather, uv.y);
	float bottom_edge = 1.0 - smoothstep(maximum.y - feather, maximum.y, uv.y);
	return left_edge * right_edge * top_edge * bottom_edge;
}


void fragment() {
	vec2 uv = UV;
	vec4 original = texture(TEXTURE, uv);

	// Only the two original cloud banks move. The egg, sperm, stars, title,
	// and every other part of the original artwork remain completely static.
	float left_cloud = soft_rect(uv, vec2(0.0, 0.565), vec2(0.305, 0.830), 0.050);
	float right_cloud = soft_rect(uv, vec2(0.695, 0.565), vec2(1.0, 0.830), 0.050);
	float cloud_mask = max(left_cloud, right_cloud);
	vec2 cloud_motion = vec2(
		sin(animation_time * 0.62) * 0.018,
		sin(animation_time * 0.39 + 0.8) * 0.003
	);
	vec4 moved_clouds = texture(TEXTURE, clamp(uv - cloud_motion, vec2(0.0), vec2(1.0)));

	COLOR = mix(original, moved_clouds, cloud_mask);
}

