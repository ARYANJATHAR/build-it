extends RefCounted

enum Surface { STONE, BRICK, TIMBER, PAINT, CANVAS, FOLIAGE }

const SHADER := preload("res://assets/materials/weathered-surface.gdshader")
const MAPS := [
	preload("res://assets/materials/pitted-stone.png"),
	preload("res://assets/materials/fired-brick.png"),
	preload("res://assets/materials/worn-timber.png"),
	preload("res://assets/materials/oxidized-paint.png"),
	preload("res://assets/materials/woven-canvas.png"),
	preload("res://assets/materials/leaf-grain.png"),
]
const TILING := [0.86, 0.52, 1.22, 1.17, 1.12, 0.75]
const RELIEF := [0.008, 0.017, 0.008, 0.005, 0.003, 0.005]

var primitive_materials: Dictionary[Vector2i, ShaderMaterial] = {}
var model_materials: Dictionary[Material, Dictionary] = {}


func painted(color: Color, surface: Surface) -> ShaderMaterial:
	var key := Vector2i(color.to_rgba32(), surface)
	if not primitive_materials.has(key):
		var material := _finish(surface, color, 0.88, 0.0, 1.0)
		primitive_materials[key] = material
	return primitive_materials[key]


func model_surface(source: Material, surface: Surface) -> Material:
	if not source is StandardMaterial3D:
		return source
	# Keep glazing, illuminated parts and authored normal maps on their original materials.
	if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.emission_enabled or source.normal_enabled:
		return source
	var finishes: Dictionary = model_materials.get_or_add(source, {})
	if finishes.has(surface):
		return finishes[surface]
	var material := _finish(surface, source.albedo_color, source.roughness, source.metallic, 0.70)
	if source.albedo_texture != null:
		material.set_shader_parameter("palette_texture", source.albedo_texture)
	material.set_shader_parameter("source_uv_scale", Vector2(source.uv1_scale.x, source.uv1_scale.y))
	material.set_shader_parameter("source_uv_offset", Vector2(source.uv1_offset.x, source.uv1_offset.y))
	material.set_shader_parameter("use_vertex_color", source.vertex_color_use_as_albedo)
	finishes[surface] = material
	return material


func model_kind(asset: String) -> Surface:
	var family := asset.get_slice("-", 0)
	if family in ["tree", "sidewalk", "background", "backyard", "pink", "purple", "yellow", "orange", "lawn", "shrub", "palm", "potted"]:
		return Surface.FOLIAGE
	if family in ["bench", "pier", "boardwalk", "crate", "fence", "pallet", "boat", "coreto"]:
		return Surface.TIMBER
	if family in ["building", "house", "shop", "fountain", "church", "station", "subway", "farol", "dock", "estatua", "tunnel", "overpass", "planter", "stone", "warehouse"]:
		return Surface.STONE
	if family == "shade":
		return Surface.CANVAS
	return Surface.PAINT


func apply_to_model(mesh: MeshInstance3D, surface: Surface) -> void:
	if mesh.material_override != null:
		mesh.material_override = model_surface(mesh.material_override, surface)
		return
	for index in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(index, model_surface(mesh.get_active_material(index), surface))


func _finish(surface: Surface, tint: Color, roughness: float, metallic: float, amount: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("wear_map", MAPS[surface])
	material.set_shader_parameter("tiling", TILING[surface])
	material.set_shader_parameter("bump_strength", RELIEF[surface] * amount)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("base_roughness", roughness)
	material.set_shader_parameter("base_metallic", metallic)
	material.set_shader_parameter("weather_amount", amount)
	return material
