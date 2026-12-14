@tool
extends EditorScript
## Open this script in Godot, then File > Run (Ctrl+Shift+X).
## Save and close the test-room scene before running this installer.
const ROOM = "res://scenes/universal_interaction_test_room.tscn"
const NEW_BED = "res://scenes/interactables/toddler_bed_collection.tscn"
const OLD_BEDS = [
    "res://scenes/interactables/modular_toddler_bed.tscn",
    "res://scenes/interactables/toddler_bed_v2.tscn",
    "res://scenes/interactables/toddler_bed_v3.tscn",
]

func _run() -> void:
    var result = install()
    if result == OK:
        print("Approved toddler bed installed. Reopen the test-room scene; use B/N or Blanket Previous/Next for the 18 looks.")
    else:
        push_error("Toddler bed installation stopped: " + error_string(result))

static func install() -> Error:
    if not FileAccess.file_exists(ROOM) or not ResourceLoader.exists(NEW_BED):
        push_error("Copy assets, scenes and scripts into the existing project first. No room changes made.")
        return ERR_FILE_NOT_FOUND
    var file = FileAccess.open(ROOM, FileAccess.READ)
    if file == null:
        return FileAccess.get_open_error()
    var original = file.get_buffer(file.get_length())
    file.close()
    var content = original.get_string_from_utf8()
    var already = 'path="' + NEW_BED + '"'
    if content.count(already) == 1:
        print("The test room already uses the approved collection. No changes made.")
        return OK
    var replacement = ""
    var matches = 0
    for old in OLD_BEDS:
        var marker = 'path="' + old + '"'
        matches += content.count(marker)
        if content.contains(marker):
            replacement = marker
    if matches != 1:
        push_error("Expected exactly one toddler-bed scene reference. No room changes made. See INSTALL.txt for manual setup.")
        return ERR_INVALID_DATA
    # Validate the new scene before touching the room.
    if load(NEW_BED) == null:
        return ERR_CANT_OPEN
    var backup = ROOM + ".before_approved_blankets.bak"
    var suffix = 1
    while FileAccess.file_exists(backup):
        backup = ROOM + ".before_approved_blankets_" + str(suffix) + ".bak"
        suffix += 1
    var backup_file = FileAccess.open(backup, FileAccess.WRITE)
    if backup_file == null:
        return FileAccess.get_open_error()
    backup_file.store_buffer(original)
    backup_file.flush()
    var result = backup_file.get_error()
    backup_file.close()
    if result != OK:
        return result
    var updated = content.replace(replacement, already).to_utf8_buffer()
    var temporary = ROOM + ".approved_blankets.tmp"
    var output = FileAccess.open(temporary, FileAccess.WRITE)
    if output == null:
        return FileAccess.get_open_error()
    output.store_buffer(updated)
    output.flush()
    result = output.get_error()
    output.close()
    if result != OK:
        return result
    result = DirAccess.rename_absolute(temporary, ROOM)
    if result == OK:
        print("Original room backed up at: " + backup)
    return result
