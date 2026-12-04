extends Control

const Districts := preload("res://scripts/districts.gd")
const INK := Color("234b59")
const LAND := Color("eee2bd")
const GRID := Color("d3c4a0")
const MUTED := Color("85999a")
const READY := Color("d78a57")
const DONE := Color("62804e")
const WATER := Color("92bdc3")
const FONT := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")
const FRAME := Rect2(23, 13, 355, 293)

var jobs: Array = []
var statuses: Array[int] = []
var caches: Array[Vector3] = []
var player_position: Vector3
var player_yaw := 0.0
var area := 0


func _draw() -> void:
	draw_rect(FRAME, LAND)
	for grid in range(1, 10):
		var offset := FRAME.size * (grid / 10.0)
		draw_line(FRAME.position + Vector2(offset.x, 0), Vector2(FRAME.position.x + offset.x, FRAME.end.y), GRID)
		draw_line(FRAME.position + Vector2(0, offset.y), Vector2(FRAME.end.x, FRAME.position.y + offset.y), GRID)
	if area == 0:
		_draw_old_ward()
	else:
		_draw_district()
	for index in mini(jobs.size(), statuses.size()):
		if not _job_visible(jobs[index].district):
			continue
		var point := _map(jobs[index].at)
		var color: Color = [MUTED, READY, DONE][statuses[index]]
		draw_circle(point, 7.1, INK, true, -1.0, true)
		draw_circle(point, 5.0, color, true, -1.0, true)
	if area == 0:
		for cache in caches:
			var center := _map(cache)
			draw_line(center - Vector2(0, 5), center + Vector2(0, 5), READY, 2)
			draw_line(center - Vector2(5, 0), center + Vector2(5, 0), READY, 2)
	var player := _map(player_position)
	var triangle := PackedVector2Array([Vector2(0, -10), Vector2(6, 7), Vector2(0, 4), Vector2(-6, 7)])
	for index in triangle.size():
		triangle[index] = player + triangle[index].rotated(-player_yaw)
	draw_colored_polygon(triangle, INK)
	draw_rect(FRAME, INK, false, 1.0)


func _draw_old_ward() -> void:
	_segment(Vector3(-21.7, 0, 8), Vector3(21.7, 0, 8), Color("c8b892"), 15.0)
	_segment(Vector3(-21.7, 0, -31), Vector3(21.7, 0, -31), WATER, 23.0)
	_segment(Vector3(0, 0, -34), Vector3(0, 0, -28), DONE if _bridge_restored() else MUTED, 13.0)
	_zone_label("STARTER ROW", Vector3(-19, 0, 17.1))
	_zone_label("MARKET STREET", Vector3(-19, 0, -16.5))
	_zone_label("CANAL WALK", Vector3(-19, 0, -41.5))
	for at in [Vector3(0.1, 0, 10.7), Vector3(-0.65, 0, -4.1), Vector3(6.2, 0, -22.3)]:
		_station(at)


func _draw_district() -> void:
	var center: Vector3 = Districts.CENTERS[area]
	_segment(center + Vector3(0, 0, -26.9), center + Vector3(0, 0, 26.9), Color("c8b892"), 40.0)
	if area == 1:
		_segment(center + Vector3(-23.8, 0, -23.5), center + Vector3(23.8, 0, -23.5), WATER, 30.0)
	elif area == 2:
		draw_rect(Rect2(_map(center + Vector3(7.0, 0, -10)), Vector2(93, 116)), Color("b2c292"))
	elif area == 3:
		for side: float in [-1.0, 1.0]:
			var track := center + Vector3(side * 16.0, 0, 0)
			_segment(track + Vector3(0, 0, -25), track + Vector3(0, 0, 25), Color("b4a08e"), 8.0)
	_zone_label(Districts.AREAS[area].to_upper(), center + Vector3(-20, 0, -21))
	_station(center + Vector3(4.9, 0, 19.8))


func _map(world: Vector3) -> Vector2:
	var center: Vector3 = Districts.CENTERS[area]
	var layout := Vector2(43.4, 72.7) if area == 0 else Vector2(48.0, 54.0)
	var flat := Vector2(world.x - center.x, world.z - center.z) / layout
	return FRAME.position + FRAME.size * (Vector2(0.5, 0.5) + flat)


func _segment(from: Vector3, to: Vector3, color: Color, width: float) -> void:
	draw_line(_map(from), _map(to), color, width)


func _station(at: Vector3) -> void:
	draw_rect(Rect2(_map(at) - Vector2(4, 4), Vector2(8, 8)), Color("547d87"))


func _zone_label(text: String, at: Vector3) -> void:
	draw_string(FONT, _map(at), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK)


func _job_visible(district: int) -> bool:
	return district < 3 if area == 0 else district == area + 2


func _get_tooltip(at: Vector2) -> String:
	for index in mini(jobs.size(), statuses.size()):
		if _job_visible(jobs[index].district) and at.distance_squared_to(_map(jobs[index].at)) <= 100.0:
			return "%s · %s" % [jobs[index].title, ["Locked", "Available", "Restored"][statuses[index]]]
	if area == 0:
		for cache in caches:
			if at.distance_squared_to(_map(cache)) <= 100.0:
				return "Salvage Cache · Next six pieces pay double"
	return ""


func _bridge_restored() -> bool:
	for index in mini(jobs.size(), statuses.size()):
		if jobs[index].kind == "bridge":
			return statuses[index] == 2
	return false
