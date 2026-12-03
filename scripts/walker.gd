extends CharacterBody3D

const Palette := preload("res://scripts/art.gd")

const WALK_SPEED := 4.4
const SPRINT_SPEED := 6.7
const SENSITIVITY := 0.0026
const EYE_HEIGHT := 1.62
const TOOL_REST := Vector3(0.32, -0.263, -0.57)
const TOOL_LIT := Color("e6f5a0")
const TOOL_UPGRADED := Color("89e9bb")

var art: Palette
var eye := Camera3D.new()
var tool := Node3D.new()
var tool_light: MeshInstance3D
var tool_tips: Array[MeshInstance3D] = []
var active := false
var stride := 0.0


func build(palette: Palette) -> void:
	art = palette
	position = Vector3(-0.9, 0.04, 14.15)
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.72
	body.shape = capsule
	body.position.y = 0.87
	add_child(body)
	eye.position.y = EYE_HEIGHT
	eye.fov = 68.0
	eye.near = 0.08
	eye.far = 105.0
	eye.current = true
	add_child(eye)
	_build_tool()


func set_active(enabled: bool) -> void:
	active = enabled
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE
	tool.visible = enabled
	if not enabled:
		velocity = Vector3.ZERO


func set_tool(powering: bool, upgraded: bool, overdrive: bool, delta: float) -> void:
	var color := Color("ffcc82") if overdrive else (TOOL_UPGRADED if upgraded else TOOL_LIT)
	var emission := 0.85 if powering else 0.20
	for tip in tool_tips:
		tip.material_override = art.material(color, emission)
	tool_light.material_override = art.material(color, emission)
	var offset := Vector3.ZERO
	if active and Vector2(velocity.x, velocity.z).length() > 0.1 and is_on_floor():
		offset = Vector3(sin(stride * 0.5) * 0.014, cos(stride) * 0.014, 0)
	if powering:
		offset += Vector3(sin(stride * 3.0) * 0.008, 0.025, -0.046)
	tool.position = tool.position.lerp(TOOL_REST + offset, 1.0 - exp(-delta * 15.0))


func beam_origin() -> Vector3:
	return tool.to_global(Vector3(0.0, 0.045, -0.28))


func _unhandled_input(event: InputEvent) -> void:
	if active and event is InputEventMouseMotion:
		rotate_y(-event.screen_relative.x * SENSITIVITY)
		eye.rotation.x = clampf(eye.rotation.x - event.screen_relative.y * SENSITIVITY, -1.37, 1.37)


func _physics_process(delta: float) -> void:
	if not active:
		return
	var direction := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var desired := global_transform.basis * Vector3(direction.x, 0.0, direction.y) * speed
	velocity.x = move_toward(velocity.x, desired.x, delta * 34.0)
	velocity.z = move_toward(velocity.z, desired.z, delta * 34.0)
	velocity.y = -0.5 if is_on_floor() else velocity.y - delta * 17.0
	move_and_slide()
	stride += delta * (7.0 + Vector2(velocity.x, velocity.z).length())


func _build_tool() -> void:
	eye.add_child(tool)
	tool.position = TOOL_REST
	tool.rotation_degrees = Vector3(-3, -7, -5)
	var metal := Color("2a3f3f")
	var green := Color("59786a")
	var brass := Color("c98f56")
	art.box(tool, Vector3(0, 0, 0.03), Vector3(0.195, 0.13, 0.32), metal)
	art.box(tool, Vector3(0, 0.058, 0.027), Vector3(0.165, 0.071, 0.26), green)
	var handle := art.box(tool, Vector3(0, -0.108, 0.099), Vector3(0.113, 0.19, 0.118), metal)
	handle.rotation.x = -0.20
	art.box(tool, Vector3(0, 0.003, -0.126), Vector3(0.22, 0.123, 0.069), brass)
	for side: float in [-1.0, 1.0]:
		art.box(tool, Vector3(side * 0.078, 0.0, -0.212), Vector3(0.064, 0.091, 0.151), green)
		var tip: MeshInstance3D = art.box(tool, Vector3(side * 0.078, 0.0, -0.287), Vector3(0.062, 0.079, 0.027), TOOL_LIT, 0.2)
		tool_tips.append(tip)
	for rib in 3:
		art.box(tool, Vector3(0, 0.097, 0.095 - 0.044 * rib), Vector3(0.149, 0.018, 0.022), brass)
	tool_light = art.box(tool, Vector3(0, 0.103, -0.055), Vector3(0.092, 0.022, 0.075), TOOL_LIT, 0.2)
	for child: MeshInstance3D in tool.get_children():
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
