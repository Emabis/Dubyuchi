extends RefCounted


## Same-directory temporary file + verified replacement; never truncate the good file.
static func write(path: String, data: Dictionary) -> bool:
    if not path.begins_with("user://"):
        return false
    var encoded := JSON.stringify(data, "\t", true, true)
    if not JSON.parse_string(encoded) is Dictionary:
        return false
    var temporary := path + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(encoded)
    file.flush()
    var error := file.get_error()
    file.close()
    if error != OK or FileAccess.get_file_as_string(temporary) != encoded:
        DirAccess.remove_absolute(temporary)
        return false
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(temporary))
    if not parsed is Dictionary:
        DirAccess.remove_absolute(temporary)
        return false
    # Do not remove the destination first. A failed replace leaves it intact.
    if DirAccess.rename_absolute(temporary, path) != OK:
        DirAccess.remove_absolute(temporary)
        return false
    return true


static func parse(text: String) -> Variant:
    var document := JSON.new()
    return document.data if document.parse(text) == OK else null
