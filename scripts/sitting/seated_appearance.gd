extends Node2D
## Potty-only visual timeline adapter. Does not equip/unequip items, run needs,
## prompts, training or cleaning. The approved sitting mesh remains unchanged.
const MasterPose = preload("res://scripts/sitting/master_sitting_visual.gd")
var visual: Node2D
var standing_vertices := PackedVector2Array()
var sitting_vertices := PackedVector2Array()
var privacy_material: ShaderMaterial
var pose_amount := 0.0
var privacy_amount := 0.0


func configure(current_appearance: Texture2D) -> void:
    assert(current_appearance != null)
    visual = MasterPose.new()
    add_child(visual)
    visual.set_appearance(current_appearance)
    standing_vertices = visual.mesh_node.uv.duplicate()
    sitting_vertices = visual.mesh_node.polygon.duplicate()
    var shader = Shader.new()
    shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform float privacy_amount : hint_range(0.0,1.0) = 0.0;
void fragment() {
	vec4 original = texture(TEXTURE, UV);
	vec2 p = floor(UV * vec2(96.0));
	// Replace the visible pelvic garment region directly. No exposed
	// anatomy or substitute lower body exists behind this privacy graphic.
	if (p.x >= 34.0 && p.x < 64.0 && p.y >= 55.0 && p.y < 66.0) {
		vec2 tile = floor((p - vec2(34.0,55.0)) / 3.0);
		float pattern = mod(tile.x + tile.y * 2.0, 3.0);
		vec3 cover = pattern < 1.0 ? vec3(0.43,0.40,0.37) :
			(pattern < 2.0 ? vec3(0.51,0.46,0.41) : vec3(0.38,0.36,0.34));
		original.rgb = mix(original.rgb,cover,privacy_amount);
	}
	COLOR = original;
}
"""
    privacy_material = ShaderMaterial.new()
    privacy_material.shader = shader
    visual.mesh_node.material = privacy_material
    set_pose_amount(0.0)


func set_pose_amount(amount: float) -> void:
    pose_amount = clampf(amount, 0.0, 1.0)
    var points := PackedVector2Array()
    for i in range(standing_vertices.size()):
        points.append(standing_vertices[i].lerp(sitting_vertices[i], pose_amount))
    visual.mesh_node.polygon = points


func set_privacy_amount(amount: float) -> void:
    privacy_amount = clampf(amount, 0.0, 1.0)
    privacy_material.set_shader_parameter("privacy_amount", privacy_amount)


func set_current_appearance(texture: Texture2D) -> void:
    visual.mesh_node.texture = texture
