extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
    call_deferred(&"_run")


func _run() -> void:
    var player_scene := load("res://scenes/player_character.tscn") as PackedScene
    _check(player_scene != null, "Player scene loads")
    if player_scene == null:
        _finish()
        return

    var dresser_scenes: Array[String] = [
        "res://scenes/interactables/toddler_dresser_classic_wood.tscn",
        "res://scenes/interactables/toddler_dresser_white.tscn",
        "res://scenes/interactables/toddler_dresser_cubby_bins.tscn",
        "res://scenes/interactables/toddler_dresser_cute_bear.tscn",
    ]
    for dresser_path in dresser_scenes:
        await _test_dresser(player_scene, dresser_path)

    _finish()


func _test_dresser(player_scene: PackedScene, dresser_path: String) -> void:
    var dresser_scene := load(dresser_path) as PackedScene
    _check(dresser_scene != null, "%s loads" % dresser_path)
    if dresser_scene == null:
        return

    var world := Node2D.new()
    root.add_child(world)
    var dresser := dresser_scene.instantiate() as DresserInteractable
    var player := player_scene.instantiate() as CharacterBody2D
    world.add_child(dresser)
    world.add_child(player)
    dresser.global_position = Vector2(500, 300)
    player.global_scale = Vector2(4, 4)
    player.set("sync_age_with_time_manager", false)
    player.set("age", 3)
    player.set("movement_enabled", false)
    await process_frame
    await physics_frame
    await physics_frame

    var detector_shape := dresser.get_node("InteractionCollision") as CollisionShape2D
    var solid_body := dresser.get_node("SolidBody") as StaticBody2D
    var solid_shape := solid_body.get_node("CollisionShape2D") as CollisionShape2D
    var detector_rectangle := detector_shape.shape as RectangleShape2D
    var footprint_rectangle := solid_shape.shape as RectangleShape2D
    var player_shape := player.get_node("CollisionShape2D") as CollisionShape2D
    var player_footprint := player_shape.shape as RectangleShape2D

    _check(dresser.collision_layer == 4, "%s interaction detector uses interaction layer" % dresser.name)
    _check(dresser.collision_mask == 0, "%s interaction detector is non-physical" % dresser.name)
    _check(solid_body.collision_layer == 1 and solid_body.collision_mask == 1,
        "%s solid body uses world physics" % dresser.name)
    _check(detector_rectangle != null and footprint_rectangle != null,
        "%s detector and footprint shapes exist" % dresser.name)
    if detector_rectangle != null and footprint_rectangle != null:
        _check(footprint_rectangle.size.y <= 16.0,
            "%s solid footprint stays shallow" % dresser.name)
        _check(footprint_rectangle.size.y < detector_rectangle.size.y,
            "%s interaction range is separate from solid collision" % dresser.name)
    _check(player_footprint != null, "player uses a shallow rectangular feet collider")
    if player_footprint != null:
        _check(player_footprint.size == Vector2(16, 4),
            "player collision is limited to the foot-zone footprint")
    _check(player_shape.position.y >= 28.0,
        "player collision is positioned at the feet")

    await _approach_from_front(player, player_shape, solid_shape, dresser.name)
    await _approach_from_left(player, player_shape, solid_shape, dresser.name)
    await _approach_from_right(player, player_shape, solid_shape, dresser.name)

    world.queue_free()
    await process_frame


func _approach_from_front(
    player: CharacterBody2D,
    player_shape: CollisionShape2D,
    solid_shape: CollisionShape2D,
    label: String
) -> void:
    var solid_center := solid_shape.global_position
    player.global_position = Vector2(solid_center.x, solid_center.y + 240.0)
    await physics_frame
    var collision := player.move_and_collide(Vector2(0, -420.0))
    _check(collision != null, "%s blocks the toddler from walking through from the front" % label)
    var center_gap := absf(player_shape.global_position.y - solid_shape.global_position.y)
    _check(center_gap <= 35.0,
        "%s front approach stops at the small floor footprint, not a tall invisible wall (gap %.1f)" % [label, center_gap])


func _approach_from_left(
    player: CharacterBody2D,
    player_shape: CollisionShape2D,
    solid_shape: CollisionShape2D,
    label: String
) -> void:
    var solid_center := solid_shape.global_position
    var foot_offset := player_shape.global_position - player.global_position
    player.global_position = Vector2(solid_center.x - 260.0, solid_center.y - foot_offset.y)
    await physics_frame
    var collision := player.move_and_collide(Vector2(520.0, 0))
    _check(collision != null, "%s blocks the toddler from walking through from the left" % label)
    var center_gap := absf(player_shape.global_position.x - solid_shape.global_position.x)
    _check(center_gap <= 100.0,
        "%s left approach can stand naturally close (gap %.1f)" % [label, center_gap])


func _approach_from_right(
    player: CharacterBody2D,
    player_shape: CollisionShape2D,
    solid_shape: CollisionShape2D,
    label: String
) -> void:
    var solid_center := solid_shape.global_position
    var foot_offset := player_shape.global_position - player.global_position
    player.global_position = Vector2(solid_center.x + 260.0, solid_center.y - foot_offset.y)
    await physics_frame
    var collision := player.move_and_collide(Vector2(-520.0, 0))
    _check(collision != null, "%s blocks the toddler from walking through from the right" % label)
    var center_gap := absf(player_shape.global_position.x - solid_shape.global_position.x)
    _check(center_gap <= 100.0,
        "%s right approach can stand naturally close (gap %.1f)" % [label, center_gap])


func _check(condition: bool, message: String) -> void:
    if condition:
        print("PASS: ", message)
    else:
        failures.append(message)
        push_error("FAIL: " + message)


func _finish() -> void:
    if failures.is_empty():
        print("DRESSER COLLISION RUNTIME TEST: PASS")
        quit(0)
    else:
        print("DRESSER COLLISION RUNTIME TEST: FAIL (", failures.size(), ")")
        quit(1)
