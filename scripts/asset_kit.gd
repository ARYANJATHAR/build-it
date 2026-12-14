extends RefCounted

const FOLDER := "res://assets/neighborhood/"
const Weather := preload("res://scripts/weathered_materials.gd")

var source_models: Dictionary[String, PackedScene] = {}
var weather := Weather.new()


func model(asset: String, fit: Vector3, turn := 0.0, shadows := true) -> Node3D:
	if not source_models.has(asset):
		source_models[asset] = load(FOLDER + asset + ".glb") as PackedScene
	var source := source_models[asset].instantiate() as Node3D
	var normalized := Node3D.new()
	var visuals := Node3D.new()
	var bounds := _copy_geometry(source, Transform3D.IDENTITY, visuals, shadows, weather.model_kind(asset))
	source.free()
	var uniform := INF
	for axis in 3:
		if fit[axis] > 0.0 and bounds.size[axis] > 0.001:
			uniform = minf(uniform, fit[axis] / bounds.size[axis])
	uniform = 1.0 if is_inf(uniform) else uniform
	visuals.scale = Vector3.ONE * uniform
	var anchor := bounds.get_center()
	anchor.y = bounds.position.y
	visuals.position = -anchor * uniform
	normalized.add_child(visuals)
	normalized.rotation.y = deg_to_rad(turn)
	return normalized


func place(parent: Node3D, asset: String, at: Vector3, fit: Vector3, turn := 0.0, shadows := true) -> Node3D:
	var instance := model(asset, fit, turn, shadows)
	instance.position = at
	parent.add_child(instance)
	return instance


func _copy_geometry(node: Node, from: Transform3D, into: Node3D, shadows: bool, finish: Weather.Surface) -> AABB:
	var pose := from
	if node is Node3D:
		pose *= node.transform
	var bounds := AABB()
	if node is MeshInstance3D and node.mesh != null and node.visible:
		var mesh := MeshInstance3D.new()
		mesh.mesh = node.mesh
		mesh.material_override = node.material_override
		mesh.transform = pose
		if not shadows:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in node.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, node.get_surface_override_material(surface))
		weather.apply_to_model(mesh, finish)
		into.add_child(mesh)
		bounds = pose * node.mesh.get_aabb()
	for child in node.get_children():
		var extent := _copy_geometry(child, pose, into, shadows, finish)
		if extent.size != Vector3.ZERO:
			bounds = extent if bounds.size == Vector3.ZERO else bounds.merge(extent)
	return bounds
