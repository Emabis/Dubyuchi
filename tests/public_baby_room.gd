extends SceneTree

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, detail: String) -> void:
    if not ok:
        push_error(detail)
        failures += 1

func run() -> void:
    change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
    await scene_changed
    check(current_scene.scene_file_path == "res://scenes/title_screen.tscn", "Title screen")
    current_scene._start_game()
    await scene_changed
    var menu_buttons := current_scene.find_children("*", "Button", true, false)
    check(menu_buttons.size() == 3, "Demo must only offer baby room, WorldCalendar and return to title")
    check(current_scene.has_node("Center/Content/ButtonRow/BabyMovementTestButton"), "Baby room is available")
    check(current_scene.has_node("Center/Content/ButtonRow/BackButton"), "Return to title is available")
    check(current_scene.has_node("Center/Content/ButtonRow/WorldCalendarButton"), "WorldCalendar is available")
    current_scene.get_node("Center/Content/ButtonRow/WorldCalendarButton").pressed.emit()
    await scene_changed
    check(current_scene.scene_file_path == "res://scenes/test_rooms/world_calendar.tscn", "WorldCalendar room")
    var calendar = current_scene.get_node("HUD/Preview")
    check(calendar.images.has("book/letters") and calendar.images.has("icons/note"), "Calendar art loaded")
    calendar.click(Vector2(40, 80))
    calendar.tick(0.5)
    check(calendar.state == "open", "Calendar opens")
    calendar.clock.advance_minutes(2, calendar.lab.people)
    check(calendar.clock.current_date.month == 11 and calendar.clock.current_date.day == 1, "Calendar midnight rollover")
    calendar.get_node("BackToMenu").pressed.emit()
    await scene_changed
    check(current_scene.scene_file_path == "res://scenes/new_life.tscn", "Calendar returns to demo menu")
    current_scene.get_node("Center/Content/ButtonRow/BabyMovementTestButton").pressed.emit()
    await scene_changed
    var room := current_scene
    var baby = room.actor
    var start: Vector2 = baby.position
    check(baby.pose == "sit" and not room.has_node("Furniture"), "Start")
    for facing in ["front", "back"]:
        baby.show_pose("sit")
        baby.set_facing(facing)
        for frame in baby.clips.views[facing]:
            baby.show_pose(frame)
            for part in baby._sprites.values():
                if part.visible:
                    check(part.texture != null, "Missing layer in " + frame)
                    var rect: Rect2 = part.texture.get_image().get_used_rect()
                    var corner: Vector2 = (part.position + rect.position) * baby.scale
                    var end: Vector2 = corner + rect.size * baby.scale
                    check(corner.x >= -124 and corner.y >= -232 and end.x <= 124 and end.y <= 44, "Clipping in " + frame)
    baby.show_pose("sit")
    room.turn.pressed.emit()
    check(baby.facing == "front", "Turn")
    Input.action_press("ui_up")
    var poses := {}
    for i in 145:
        await physics_frame
        poses[baby.pose] = true
    Input.action_release("ui_up")
    await physics_frame
    await physics_frame
    check(baby.position.y < start.y and baby.facing == "back" and baby.pose == "idle", "Up")
    check(poses.has("crawl_00") and poses.has("crawl_07"), "Crawl cycle")
    Input.action_press("ui_right")
    Input.action_press("ui_down")
    for i in 60: await physics_frame
    Input.action_release("ui_right")
    Input.action_release("ui_down")
    check(baby.position.x > start.x and baby.facing == "front", "Diagonal")
    var space := InputEventKey.new()
    space.keycode = KEY_SPACE
    space.pressed = true
    root.push_input(space)
    for i in 60: await physics_frame
    check(baby.pose == "sit", "Space")
    room.posture.pressed.emit()
    for i in 60: await physics_frame
    check(baby.pose == "idle", "Crawl button")
    baby.position = Vector2(125, 563)
    Input.action_press("ui_left")
    Input.action_press("ui_down")
    for i in 8: await physics_frame
    Input.action_release("ui_left")
    Input.action_release("ui_down")
    check(baby.position == Vector2(124, 564), "Bounds")
    room._reset()
    for i in 60: await physics_frame
    check(baby.position == start and baby.pose == "sit" and baby.facing == "front", "Reset")
    room.get_node("BackToMenu").pressed.emit()
    await scene_changed
    check(current_scene.scene_file_path == "res://scenes/new_life.tscn", "Back to menu")
    print("Public baby room failures: ", failures)
    quit(1 if failures else 0)
