extends Control

const INK := Color("1b302f")
const PAPER := Color("f0e4c8")
const MUTED := Color("819691")
const READY := Color("ecbe76")
const DONE := Color("c9eb9c")
const FONT := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")

var jobs: Array = []
var statuses: Array[int] = []
var caches: Array[Vector3] = []
var player_position: Vector3
var player_yaw := 0.0


func _draw() -> void:
	var bounds := Rect2(_map(Vector3(-21.7, 0, -54)), Vector2(346, 354))
	draw_rect(bounds, INK.lightened(0.07))
	for x in range(-20, 21, 5):
		_segment(Vector3(x, 0, -54), Vector3(x, 0, 18.7), Color("455652"), 1.0)
	for z in range(-50, 19, 5):
		_segment(Vector3(-21.7, 0, z), Vector3(21.7, 0, z), Color("455652"), 1.0)
	_segment(Vector3(-21.7, 0, 8), Vector3(21.7, 0, 8), Color("7c7563"), 19.0)
	_segment(Vector3(-21.7, 0, -31), Vector3(21.7, 0, -31), Color("426f75"), 29.0)
	_segment(Vector3(0, 0, -34), Vector3(0, 0, -28), DONE if statuses.size() == jobs.size() and statuses.size() > 7 and statuses[7] == 2 else MUTED, 18.0)
	_zone_label("STARTER ROW", Vector3(-19, 0, 16.5))
	_zone_label("MARKET STREET", Vector3(-19, 0, -16.5))
	_zone_label("CANAL WALK", Vector3(-19, 0, -41.5))
	for at in [Vector3(0.1, 0, 10.7), Vector3(-0.65, 0, -4.1), Vector3(6.2, 0, -22.3)]:
		draw_rect(Rect2(_map(at) - Vector2(4, 4), Vector2(8, 8)), Color("86bac0"))
	for index in mini(jobs.size(), statuses.size()):
		var position := _map(jobs[index].at)
		var color := [MUTED, READY, DONE][statuses[index]] as Color
		draw_circle(position, 8.0, INK)
		draw_circle(position, 5.3, color)
	for cache in caches:
		var center := _map(cache)
		draw_line(center - Vector2(0, 5), center + Vector2(0, 5), READY, 2)
		draw_line(center - Vector2(5, 0), center + Vector2(5, 0), READY, 2)
	var point := _map(player_position)
	var arrow := PackedVector2Array([Vector2(0, -10), Vector2(6, 7), Vector2(0, 4), Vector2(-6, 7)])
	for index in arrow.size():
		arrow[index] = point + arrow[index].rotated(-player_yaw)
	draw_colored_polygon(arrow, PAPER)
	draw_rect(bounds, Color("627770"), false, 1.0)


func _map(world: Vector3) -> Vector2:
	return Vector2(27.0 + (world.x + 21.7) * 7.97, 19.0 + (world.z + 54.0) * 4.87)


func _segment(from: Vector3, to: Vector3, color: Color, width: float) -> void:
	draw_line(_map(from), _map(to), color, width)


func _zone_label(text: String, at: Vector3) -> void:
	draw_string(FONT, _map(at), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("b9c6b7"))


func _get_tooltip(at: Vector2) -> String:
	for index in mini(jobs.size(), statuses.size()):
		if at.distance_squared_to(_map(jobs[index].at)) <= 100.0:
			return "%s · %s" % [jobs[index].title, ["Locked", "Available", "Restored"][statuses[index]]]
	for cache in caches:
		if at.distance_squared_to(_map(cache)) <= 100.0:
			return "Salvage Cache · Next six pieces pay double"
	return ""
