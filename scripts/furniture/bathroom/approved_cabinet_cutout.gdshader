shader_type canvas_item;
render_mode unshaded;

// Render the exact approved review sheet as a native pixel sprite.
// Only the cream review background is transparent; the source PNG is unchanged.
uniform vec2 source_origin;
uniform vec2 source_size;
uniform vec2 native_size = vec2(42.0, 74.0);

void fragment() {
 vec2 local_uv = (UV / TEXTURE_PIXEL_SIZE - source_origin) / source_size;
 vec2 cell_uv = (floor(local_uv * native_size) + vec2(0.5)) / native_size;
 vec2 sheet_uv = (source_origin + cell_uv * source_size) * TEXTURE_PIXEL_SIZE;
 vec4 sample_color = texture(TEXTURE, sheet_uv);
 bool background = sample_color.r > 0.73 && sample_color.g > 0.70
  && sample_color.b < sample_color.r && sample_color.b < sample_color.g;
 COLOR = vec4(sample_color.rgb, background ? 0.0 : sample_color.a);
}
