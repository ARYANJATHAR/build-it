extends RefCounted

const PATH := "user://city-in-pieces-campaign.cfg"
const VERSION := 1


func read() -> Dictionary:
	var config := ConfigFile.new()
	if config.load(PATH) != OK or config.get_value("progress", "version", 0) != VERSION:
		return {}
	var state: Variant = config.get_value("progress", "campaign", {})
	return state if state is Dictionary else {}


func write(state: Dictionary) -> Error:
	var config := ConfigFile.new()
	config.set_value("progress", "version", VERSION)
	config.set_value("progress", "campaign", state)
	var pending := PATH + ".tmp"
	var saved := config.save(pending)
	if saved != OK:
		return saved
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(PATH))


func clear() -> Error:
	if not FileAccess.file_exists(PATH):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
