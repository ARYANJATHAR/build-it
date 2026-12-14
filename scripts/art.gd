extends RefCounted

const Weather := preload("res://scripts/weathered_materials.gd")

var weather := Weather.new()
var materials: Dictionary = {}
var box_mesh := BoxMesh.new()
var cylinder_meshes: Dictionary = {}


func material(tint: Color, glow := 0.0) -> StandardMaterial3D:
	var key := Vector2i(tint.to_rgba32(), roundi(glow * 100.0))
	if not materials.has(key):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = tint
		surface.roughness = 0.88
		if tint.a < 1.0:
			surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			surface.emission_enabled = true
			surface.emission = tint
			surface.emission_energy_multiplier = glow
		materials[key] = surface
	return materials[key]


func shape(parent: Node3D, primitive: Mesh, at: Vector3, size: Vector3, tint: Color, glow := 0.0,
		finish := Weather.Surface.STONE) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = primitive
	visual.material_override = weather.painted(tint, finish) if tint.a >= 1.0 and glow == 0.0 else material(tint, glow)
	visual.position = at
	visual.scale = size
	parent.add_child(visual)
	return visual


func box(parent: Node3D, at: Vector3, size: Vector3, tint: Color, glow := 0.0,
		finish := Weather.Surface.STONE) -> MeshInstance3D:
	return shape(parent, box_mesh, at, size, tint, glow, finish)


func cylinder(parent: Node3D, at: Vector3, size: Vector3, tint: Color, sides := 12, glow := 0.0,
		finish := Weather.Surface.PAINT) -> MeshInstance3D:
	if not cylinder_meshes.has(sides):
		var primitive := CylinderMesh.new()
		primitive.radial_segments = sides
		primitive.rings = 0
		primitive.height = 1.0
		cylinder_meshes[sides] = primitive
	return shape(parent, cylinder_meshes[sides], at, size, tint, glow, finish)


func solid(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	collision.shape = bounds
	body.position = at
	body.add_child(collision)
	parent.add_child(body)


func text3d(parent: Node3D, message: String, at: Vector3, size: float, tint: Color) -> Label3D:
	var sign := Label3D.new()
	sign.text = message
	sign.font = preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
	sign.font_size = 72
	sign.outline_size = 0
	sign.pixel_size = size / 72.0
	sign.modulate = tint
	sign.position = at
	parent.add_child(sign)
	return sign
