extends Node3D

const Palette := preload("res://scripts/art.gd")
const Surface := Palette.Weather.Surface
const AssetKit := preload("res://scripts/asset_kit.gd")
const CornerCafe := preload("res://assets/structures/corner-cafe.glb")
const YellowCar := preload("res://assets/vehicles/yellow-car.tscn")

signal piece_placed(site, amount)
signal restored(site, bonus)
signal stage_finished(site, label, bonus)

const CREAM := Color("f3d5a4")
const INK := Color("283737")
const BRASS := Color("edb568")
const WARM := Color("da7259")
const COOL := Color("74b4a6")
const LIME := Color("e6f5a0")

const CAFE_SECTIONS := [
	"BackLeft", "WestWall", "BackRight", "EastWall",
	"ShopLeft", "ShopRight", "Entry", "Fascia",
	"RoofLeft", "RoofRight", "Awning", "Chimney",
]


class Piece:
	var model: Node3D
	var destination: Vector3
	var scattered: Vector3
	var tilt: Vector3
	var progress := 0.0
	var section_index: int
	var reward := 4
	var aim_distance_squared: float
	var intact_glass: Node3D
	var broken_glass: Node3D
	var surfaces: Array[MeshInstance3D] = []
	var bounds: AABB
	var carry_basis := Basis.IDENTITY

	func show_intact_glass(intact: bool) -> void:
		if intact_glass != null:
			intact_glass.visible = intact
		if broken_glass != null:
			broken_glass.visible = not intact

var title: String
var district: int
var available := false
var stage_ends: Array[int] = []
var stage_names: Array[String] = []
var stage := 0
var radius := 4.7
var marker_offset := Vector3(0, 3.0, 2.1)
var completion_bonus := 8
var effect: Node3D
var accent: Color
var art: Palette
var pieces: Array[Piece] = []
var section_count := 0
var debris_reach := 0.0
var placed := 0
var beacon: Node3D
var clock_hands: Array[Node3D] = []
var complete := false
var timer := 0.0

var aimed_piece: Piece
var carried_piece: Piece
var fit_preview: Node3D
var fit_material: StandardMaterial3D
var pickup_material: StandardMaterial3D
var can_fit := false
var fitting_piece: Piece
var fit_tween: Tween


func build(palette: Palette, job: Dictionary, kit: AssetKit = null) -> void:
	art = palette
	title = job.title
	district = job.district
	accent = [Color("e5af62"), WARM, COOL][district % 3]
	if job.has("parts"):
		_build_asset_job(job.parts, kit)
	else:
		match job.kind:
			"cafe":
				_build_cafe()
				stage_ends.assign([4, 8, 12])
				stage_names.assign(["Walls", "Shopfront", "Roof & awning"])
				completion_bonus = 20
			"tower":
				_build_tower()
				stage_ends.assign([10, 16, 19])
				stage_names.assign(["Stone base", "Clockworks", "Crown"])
				completion_bonus = 36
			_:
				_build_prop(job.kind)
				stage_ends.append(section_count)
				stage_names.append("Assembly")
	# Legacy stages are counted in full sections. A section can now have two fragments.
	var fragment_count := 0
	for index in stage_ends.size():
		while fragment_count < pieces.size() and pieces[fragment_count].section_index < stage_ends[index]:
			fragment_count += 1
		stage_ends[index] = fragment_count
	for piece in pieces:
		_measure_piece(piece)
	pickup_material = _repair_highlight(Color(1.0, 0.78, 0.32, 0.43))
	fit_material = _repair_highlight(Color(0.43, 0.81, 1.0, 0.31))
	fit_material.no_depth_test = true
	if job.kind == "cafe":
		_scatter_cafe()
	else:
		_scatter(job.kind)
	_build_beacon()


func set_available(value: bool) -> void:
	available = value
	beacon.visible = available and not complete


func stage_label() -> String:
	return stage_names[stage]


func stage_progress() -> Vector2i:
	var previous := stage_ends[stage - 1] if stage > 0 else 0
	return Vector2i(placed - previous, stage_ends[stage] - previous)


func show_plan(enabled: bool) -> void:
	beacon.visible = not enabled and available and not complete
	for piece in pieces:
		piece.model.position = piece.destination if enabled else piece.scattered
		piece.model.rotation = Vector3.ZERO if enabled else piece.tilt
		piece.show_intact_glass(enabled)


func focus_point() -> Vector3:
	return global_position + Vector3(0, 0.8, 0.25)


func tick(delta: float) -> void:
	timer += delta
	if complete:
		for hand in clock_hands:
			hand.rotation.z = -fmod(timer * 0.16, TAU)
		if is_instance_valid(effect):
			effect.scale.y = 1.0 + sin(timer * 3.7) * 0.09
		return
	beacon.position.y = sin(timer * 2.3) * 0.11


func _finish_piece(piece: Piece) -> void:
	piece.progress = 1.0
	piece.show_intact_glass(true)
	placed += 1
	piece_placed.emit(self, piece.reward)
	if placed == pieces.size():
		complete = true
		beacon.hide()
		if is_instance_valid(effect):
			effect.show()
		restored.emit(self, completion_bonus)
	elif placed == stage_ends[stage]:
		stage_finished.emit(self, stage_label(), 8)
		stage += 1


func _part(at: Vector3, paired := false) -> Node3D:
	var piece := Piece.new()
	if paired:
		pieces.back().reward = 2
		piece.reward = 2
	else:
		section_count += 1
	piece.section_index = section_count - 1
	piece.destination = at
	piece.model = Node3D.new()
	piece.model.position = at
	add_child(piece.model)
	pieces.append(piece)
	return piece.model


func _block(at: Vector3, size: Vector3, tint: Color, paired := false, finish := Surface.STONE) -> Node3D:
	var piece := _part(at, paired)
	art.box(piece, Vector3.ZERO, size, tint, 0.0, finish)
	return piece


func _measure_piece(piece: Piece) -> void:
	for surface: MeshInstance3D in piece.model.find_children("*", "MeshInstance3D", true, false):
		if surface.mesh == null:
			continue
		var pose := piece.model.global_transform.affine_inverse() * surface.global_transform
		# Include the glass profiles in the carry/fit bounds and highlight all visible meshes.
		var bounds := pose * surface.get_aabb()
		piece.bounds = bounds if piece.surfaces.is_empty() else piece.bounds.merge(bounds)
		piece.surfaces.append(surface)
	var span := piece.bounds.size
	if span.x < minf(span.y, span.z):
		var side := -1.0 if piece.destination.x < 0.0 else 1.0
		piece.carry_basis = Basis(Vector3.UP, -side * PI / 2.0)
	elif span.y < minf(span.x, span.z):
		piece.carry_basis = Basis(Vector3.RIGHT, PI / 2.0)
	elif piece.destination.z < -1.8:
		piece.carry_basis = Basis(Vector3.UP, PI)


func _scatter(kind: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = abs(title.hash())
	for index in pieces.size():
		var angle := TAU * float(index) / pieces.size() + 0.16
		var distance := radius * random.randf_range(0.85, 1.16)
		var drop := Vector2(cos(angle), sin(angle)) * distance
		if kind == "bridge":
			drop = Vector2((index % 4 - 1.5) * 1.72, 4.45 + float(index / 4) * 2.25)
		elif kind == "tower":
			# Keep tower debris off the canal and out of the raised platform.
			drop = Vector2((index % 6 - 2.5) * 1.65, 3.8 + float(index / 6) * 1.85)
		var piece := pieces[index]
		piece.tilt = Vector3(
			random.randf_range(-0.24, 0.24),
			random.randf_range(-1.55, 1.55),
			random.randf_range(-0.22, 0.22))
		_set_debris_pose(piece, drop)


func _set_debris_pose(piece: Piece, drop: Vector2) -> void:
	var rotated := Transform3D(Basis.from_euler(piece.tilt), Vector3.ZERO) * piece.bounds
	var center := rotated.get_center()
	piece.scattered = Vector3(drop.x - center.x, 0.035 - rotated.position.y, drop.y - center.z)
	piece.model.transform = Transform3D(Basis.from_euler(piece.tilt), piece.scattered)
	piece.show_intact_glass(false)
	debris_reach = maxf(debris_reach, drop.length() + rotated.size.length() * 0.5)


func _build_beacon() -> void:
	beacon = Node3D.new()
	add_child(beacon)
	var flag := art.box(beacon, marker_offset, Vector3.ONE * (0.14 if radius < 2.5 else 0.18), LIME, 0.65)
	flag.rotation.z = PI * 0.25
	flag.rotation.y = PI * 0.25
	var label: Label3D = art.text3d(beacon, title.to_upper(), marker_offset + Vector3(0, 0.33, 0), 0.27 if radius < 2.5 else 0.33, CREAM)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 9
	label.outline_modulate = Color("243535")


func _foundation(size: Vector3) -> void:
	art.box(self, Vector3(0, 0.10, 0), Vector3(size.x + 0.38, 0.20, size.z + 0.38), Color("9d9782"))
	art.box(self, Vector3(0, 0.22, 0), Vector3(size.x, 0.08, size.z), INK)
	art.solid(self, Vector3(0, size.y * 0.5, 0), size)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			art.box(self, Vector3(x * size.x * 0.49, 0.14, z * size.z * 0.49), Vector3(0.2, 0.28, 0.2), accent)


func _build_cafe() -> void:
	_foundation(Vector3(5.45, 3.8, 4.0))
	var cafe := CornerCafe.instantiate()
	# Each adjacent pair replaces one section in the original save order.
	for section in CAFE_SECTIONS:
		for suffix in ["A", "B"]:
			var fragment_name: String = section + suffix
			var fragment := cafe.get_node(fragment_name) as Node3D
			var destination := _part(fragment.position, suffix == "B")
			fragment.owner = null
			cafe.remove_child(fragment)
			destination.add_child(fragment)
			fragment.position = Vector3.ZERO
			var piece := pieces.back() as Piece
			piece.intact_glass = fragment.get_node_or_null(fragment_name + "_GlassIntact") as Node3D
			piece.broken_glass = fragment.get_node_or_null(fragment_name + "_GlassBroken") as Node3D
	cafe.free()


func _scatter_cafe() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = abs(title.hash())
	var first := 0
	for lane in stage_ends.size():
		var row: Array[Piece] = []
		var widths: Array[float] = []
		var width := 0.0
		for index in range(first, stage_ends[lane]):
			var piece := pieces[index]
			piece.tilt = Vector3(
				1.1 if lane == 0 else random.randf_range(-0.26, 0.42),
				random.randf_range(-0.32, 0.32),
				random.randf_range(-0.11, 0.11))
			var bounds := Transform3D(Basis.from_euler(piece.tilt), Vector3.ZERO) * piece.bounds
			row.append(piece)
			widths.append(bounds.size.x + 0.46)
			width += widths.back()
		var edge := -width * 0.5
		for index in row.size():
			_set_debris_pose(row[index], Vector2(edge + widths[index] * 0.5, 3.68 + (2 - lane) * 2.27))
			edge += widths[index]
		first = stage_ends[lane]


func _repair_highlight(tint: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.albedo_color = tint
	return surface


func pick_piece(ray_start: Vector3, ray_end: Vector3, reach: float, padding: float, nearest_distance: float) -> Piece:
	if not available or complete or global_position.distance_squared_to(ray_start) > pow(reach + debris_reach, 2):
		return null
	var nearest: Piece
	var first := stage_ends[stage - 1] if stage > 0 else 0
	for index in range(first, stage_ends[stage]):
		var piece := pieces[index]
		if piece.progress == 1.0:
			continue
		var hit: Variant = piece.bounds.grow(padding).intersects_segment(
			piece.model.to_local(ray_start), piece.model.to_local(ray_end))
		if hit is Vector3:
			var depth := ray_start.distance_squared_to(piece.model.to_global(hit))
			if depth < nearest_distance:
				nearest = piece
				piece.aim_distance_squared = depth
				nearest_distance = depth
	return nearest


func set_aimed_piece(piece: Piece) -> void:
	if piece == aimed_piece:
		return
	if aimed_piece != null:
		for surface in aimed_piece.surfaces:
			surface.material_overlay = null
	aimed_piece = piece
	if aimed_piece != null:
		for surface in aimed_piece.surfaces:
			surface.material_overlay = pickup_material


func pick_up_piece() -> void:
	carried_piece = aimed_piece
	set_aimed_piece(null)
	fit_preview = Node3D.new()
	fit_preview.position = carried_piece.destination
	add_child(fit_preview)
	var local := carried_piece.model.global_transform.affine_inverse()
	for original in carried_piece.surfaces:
		if original == carried_piece.broken_glass:
			continue
		var outline := MeshInstance3D.new()
		outline.mesh = original.mesh
		outline.transform = local * original.global_transform
		outline.material_override = fit_material
		outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fit_preview.add_child(outline)


func update_carry(camera: Camera3D, reach: float, padding: float) -> void:
	var span := carried_piece.bounds.size
	var fit_scale := clampf(0.46 / maxf(span.x, maxf(span.y, span.z)), 0.01, 2.0)
	var inspection_angle := Basis.from_euler(Vector3(-0.15, -0.22, -0.09))
	var pose := (camera.global_basis * inspection_angle * carried_piece.carry_basis).scaled(Vector3.ONE * fit_scale)
	var carry_at := camera.to_global(Vector3(-0.58, -0.24, -0.89))
	carried_piece.model.global_transform = Transform3D(pose, carry_at - pose * carried_piece.bounds.get_center())
	var socket := carried_piece.bounds.grow(padding)
	socket.position += carried_piece.destination
	var ray_start := camera.global_position
	var ray_end := ray_start - camera.global_basis.z * reach
	can_fit = socket.intersects_segment(to_local(ray_start), to_local(ray_end)) != null
	fit_material.albedo_color = Color(0.61, 0.97, 0.49, 0.43) if can_fit else Color(0.43, 0.81, 1.0, 0.31)


func fit_piece(duration: float) -> void:
	if carried_piece == null or not can_fit:
		return
	fitting_piece = carried_piece
	_clear_carry()
	var target := Transform3D(Basis.IDENTITY, fitting_piece.destination)
	fit_tween = create_tween()
	fit_tween.tween_property(fitting_piece.model, "transform", target, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	fit_tween.tween_callback(_commit_fit)


func cancel_hand_repair() -> void:
	set_aimed_piece(null)
	if carried_piece != null:
		carried_piece.model.transform = Transform3D(Basis.from_euler(carried_piece.tilt), carried_piece.scattered)
		_clear_carry()
	if fitting_piece != null:
		fit_tween.kill()
		_commit_fit()


func _clear_carry() -> void:
	fit_preview.hide()
	fit_preview.queue_free()
	fit_preview = null
	carried_piece = null
	can_fit = false


func _commit_fit() -> void:
	var piece := fitting_piece
	fitting_piece = null
	fit_tween = null
	piece.model.transform = Transform3D(Basis.IDENTITY, piece.destination)
	_finish_piece(piece)


func _build_tower() -> void:
	_foundation(Vector3(3.6, 9.0, 3.6))
	var stone := Color("8c7767")
	var light_stone := Color("a5b5a1")
	for level in 3:
		var height := 1.18 + level * 1.33
		for side: float in [-1.0, 1.0]:
			var block := _block(Vector3(side * 0.84, height, 0), Vector3(1.64, 1.28, 3.22), stone.lightened(level * 0.075), false, Surface.BRICK)
			art.box(block, Vector3(side * 0.62, 0, 1.625), Vector3(0.31, 1.24, 0.13), light_stone)
			art.box(block, Vector3(side * 0.835, -0.57, 0), Vector3(0.07, 0.11, 3.30), light_stone)
			for course in 5:
				var trim_width := 0.23 + 0.10 * (course % 2)
				for end: float in [-1.0, 1.0]:
					art.box(block, Vector3(side * 0.72, (course - 2) * 0.24, end * 1.62),
						Vector3(trim_width, 0.223, 0.095), light_stone.darkened(course * 0.016))
			if level > 0:
				art.box(block, Vector3(-side * 0.36, 0.09, 1.625), Vector3(0.25, 0.57, 0.06), INK)
		_block(Vector3(0, height + 0.67, 0), Vector3(3.47, 0.14, 3.42), light_stone)

	var entry := _block(Vector3(0, 1.07, 1.69), Vector3(1.12, 1.63, 0.25), INK)
	art.box(entry, Vector3(0, 0.74, 0.03), Vector3(1.35, 0.16, 0.32), BRASS)
	art.box(entry, Vector3(0, -0.10, 0.139), Vector3(0.055, 1.29, 0.028), light_stone)
	art.box(entry, Vector3(0.16, 0.02, 0.16), Vector3(0.14, 0.06, 0.035), BRASS)

	var ledge := _block(Vector3(0, 4.44, 0), Vector3(3.8, 0.39, 3.8), INK)
	art.box(ledge, Vector3(0, 0.14, 0), Vector3(3.92, 0.10, 3.92), CREAM)
	var clock_case := _block(Vector3(0, 5.61, 0), Vector3(3.12, 1.98, 3.12), stone, false, Surface.BRICK)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			art.box(clock_case, Vector3(x * 1.51, 0.0, z * 1.51), Vector3(0.31, 1.95, 0.31), light_stone)
	for side in 4:
		var angle := side * PI * 0.5
		var face := _part(Vector3(0, 5.62, 1.68).rotated(Vector3.UP, angle))
		var trim := Node3D.new()
		trim.rotation.y = angle
		face.add_child(trim)
		art.cylinder(trim, Vector3.ZERO, Vector3(1.62, 0.16, 1.62), BRASS, 24).rotation.x = PI * 0.5
		art.cylinder(trim, Vector3(0, 0, 0.092), Vector3(1.38, 0.07, 1.38), CREAM, 24).rotation.x = PI * 0.5
		for mark in 12:
			var dial_angle := mark * TAU / 12.0
			var point := Vector3(sin(dial_angle) * 0.56, cos(dial_angle) * 0.56, 0.134)
			art.box(trim, point, Vector3(0.047, 0.088, 0.025), INK).rotation.z = -dial_angle
		var hands := Node3D.new()
		trim.add_child(hands)
		art.box(hands, Vector3(0, 0.205, 0.17), Vector3(0.053, 0.47, 0.03), INK)
		art.box(trim, Vector3(-0.14, 0, 0.18), Vector3(0.33, 0.06, 0.03), INK)
		art.box(trim, Vector3(0, 0, 0.20), Vector3(0.1, 0.1, 0.05), BRASS)
		clock_hands.append(hands)

	var cap := _block(Vector3(0, 6.66, 0), Vector3(3.69, 0.30, 3.69), INK)
	art.box(cap, Vector3(0, -0.15, 0), Vector3(3.74, 0.10, 3.74), BRASS)
	var roof := _part(Vector3(0, 7.10, 0))
	var roof_mesh := CylinderMesh.new()
	roof_mesh.radial_segments = 4
	roof_mesh.rings = 0
	roof_mesh.height = 1.0
	roof_mesh.bottom_radius = 0.5
	roof_mesh.top_radius = 0.10
	art.shape(roof, roof_mesh, Vector3.ZERO, Vector3(4.81, 0.79, 4.81), Color("466963"), 0.0, Surface.PAINT).rotation.y = PI * 0.25
	var spire := _part(Vector3(0, 7.65, 0))
	art.cylinder(spire, Vector3.ZERO, Vector3(0.30, 0.91, 0.30), INK, 8)
	art.cylinder(spire, Vector3(0, 0.48, 0), Vector3(0.33, 0.15, 0.33), BRASS, 8)


func _build_prop(kind: String) -> void:
	var green := Color("577b68")
	var clay := Color("a55846")
	var copper := Color("c8835a")
	var stone := Color("a7a692")
	radius = 1.65
	marker_offset = Vector3(0, 1.18, 0.18)
	match kind:
		"car":
			_build_car()
		"bench":
			_build_bench()
		"planter":
			_build_flower_planter()
		"bike_rack":
			_build_bike_rack()
		"stall":
			radius = 2.55
			marker_offset = Vector3(0, 2.45, 0.8)
			completion_bonus = 14
			var cart := _block(Vector3(0, 0.51, 0), Vector3(1.85, 0.63, 0.87), green, false, Surface.TIMBER)
			for slat in 8:
				art.box(cart, Vector3((slat - 3.5) * 0.222, 0.0, 0.448),
					Vector3(0.209, 0.51, 0.046), green.lightened(float(slat % 3) * 0.045), 0.0, Surface.TIMBER)
			for height in [-0.278, 0.268]:
				art.box(cart, Vector3(0, height, 0.462), Vector3(1.83, 0.05, 0.048), INK, 0.0, Surface.PAINT)
			for side: float in [-0.80, 0.80]:
				var wheel := _part(Vector3(side, 0.28, 0.49))
				var rim := TorusMesh.new()
				rim.inner_radius = 0.193
				rim.outer_radius = 0.25
				rim.rings = 24
				rim.ring_segments = 8
				art.shape(wheel, rim, Vector3.ZERO, Vector3.ONE, INK, 0.0, Surface.PAINT).rotation.x = PI / 2.0
				art.cylinder(wheel, Vector3.ZERO, Vector3(0.116, 0.15, 0.116), BRASS, 12).rotation.x = PI / 2.0
				for spoke in 8:
					var angle := TAU * float(spoke) / 8.0
					_pipe(wheel, Vector3.ZERO, Vector3(cos(angle), sin(angle), 0) * 0.207, 0.024, INK)
			_block(Vector3(0, 0.86, 0), Vector3(2.02, 0.13, 0.94), copper, false, Surface.TIMBER)
			var frame := _part(Vector3(0, 1.93, 0))
			for side: float in [-0.81, 0.81]:
				art.box(frame, Vector3(side, -0.59, -0.34), Vector3(0.064, 1.04, 0.064), INK, 0.0, Surface.PAINT)
				art.box(frame, Vector3(side, -0.042, 0.0), Vector3(0.064, 0.047, 1.11), INK, 0.0, Surface.PAINT)
			art.box(frame, Vector3(0, -0.034, 0.548), Vector3(1.91, 0.038, 0.042), INK, 0.0, Surface.PAINT)
			var canopy := _part(Vector3(0, 1.93, 0), true)
			for stripe in 7:
				var at := (stripe - 3) * 0.30
				var tint := CREAM if stripe % 2 == 0 else clay
				art.box(canopy, Vector3(at, 0.025, 0), Vector3(0.298, 0.062, 1.12), tint, 0.0, Surface.CANVAS).rotation.x = 0.13
				art.box(canopy, Vector3(at, -0.086, 0.55), Vector3(0.294, 0.13, 0.036), tint, 0.0, Surface.CANVAS)
		"fountain":
			radius = 2.85
			marker_offset = Vector3(0, 2.42, 1.0)
			completion_bonus = 18
			var basin := _part(Vector3(0, 0.14, 0))
			art.cylinder(basin, Vector3.ZERO, Vector3(2.90, 0.27, 2.90), stone, 32, 0.0, Surface.STONE)
			art.cylinder(basin, Vector3(0, -0.082, 0), Vector3(3.02, 0.089, 3.02), stone.darkened(0.22), 32, 0.0, Surface.STONE)
			var crown := _part(Vector3(0, 0.205, 0), true)
			var rim := TorusMesh.new()
			rim.inner_radius = 1.23
			rim.outer_radius = 1.49
			rim.rings = 48
			rim.ring_segments = 10
			art.shape(crown, rim, Vector3.ZERO, Vector3(1, 0.92, 1), CREAM.darkened(0.10))
			var lining := _part(Vector3(0, 0.295, 0))
			art.cylinder(lining, Vector3.ZERO, Vector3(2.45, 0.060, 2.45), COOL.darkened(0.26), 36, 0.0, Surface.STONE)
			for index in 12:
				var angle := TAU * float(index) / 12.0
				var radial := Vector3(cos(angle), 0.022, sin(angle))
				var tile := art.box(lining, radial * Vector3(1.15, 1.0, 1.15),
					Vector3(0.13, 0.022, 0.116), COOL.lightened(float(index % 3) * 0.15))
				tile.rotation.y = -angle
			_cylinder_part(Vector3(0, 0.57, 0), Vector3(0.48, 0.49, 0.48), CREAM, 8)
			_cylinder_part(Vector3(0, 0.86, 0), Vector3(1.34, 0.18, 1.34), stone, 12)
			_cylinder_part(Vector3(0, 1.06, 0), Vector3(0.33, 0.29, 0.33), CREAM, 8)
			effect = Node3D.new()
			effect.position.y = 1.12
			add_child(effect)
			art.cylinder(effect, Vector3(0, 0.32, 0), Vector3(0.085, 0.68, 0.085), Color("a5e6dcd0"), 8, 0.15)
			for index in 6:
				var angle := index * TAU / 6.0
				var jets := Vector3(cos(angle), 0, sin(angle))
				var stream := art.box(effect, jets * 0.16 + Vector3.UP * 0.12, Vector3(0.045, 0.29, 0.045), Color("bcece0c0"), 0.1)
				stream.rotation = Vector3(0, -angle, 0.38)
			effect.hide()
		"notice":
			marker_offset.y = 2.04
			for side: float in [-0.56, 0.56]:
				_block(Vector3(side, 0.71, 0), Vector3(0.11, 1.42, 0.12), INK)
			var sign := _block(Vector3(0, 1.27, 0), Vector3(1.41, 0.65, 0.13), green, false, Surface.TIMBER)
			art.box(sign, Vector3(0, 0, 0.079), Vector3(1.21, 0.46, 0.032), green.darkened(0.29), 0.0, Surface.PAINT)
			art.text3d(sign, "CANAL WALK", Vector3(0, 0.045, 0.101), 0.22, CREAM)
			art.text3d(sign, "WARD 07  /  PUBLIC WALKWAY", Vector3(0, -0.128, 0.101), 0.062, CREAM.darkened(0.08))
			for side: float in [-1.0, 1.0]:
				for height: float in [-0.20, 0.20]:
					_bolt(sign, Vector3(side * 0.585, height, 0.103), Vector3.BACK, BRASS, 0.018)
			_block(Vector3(0, 1.65, 0), Vector3(1.57, 0.12, 0.31), copper, false, Surface.PAINT)
		"bridge":
			radius = 2.55
			marker_offset = Vector3(0, 1.58, 1.65)
			completion_bonus = 22
			for index in 4:
				for side: float in [-1.0, 1.0]:
					var deck := _part(Vector3(side * 0.81, -0.04, (index - 1.5) * 1.60), side > 0.0)
					art.box(deck, Vector3(0, -0.035, 0), Vector3(1.60, 0.14, 1.57), INK, 0.0, Surface.PAINT)
					for plank in 7:
						var wood := copper.darkened(0.13).lightened(float((plank + index) % 4) * 0.054)
						var z := (plank - 3) * 0.224
						art.box(deck, Vector3(0, 0.071, z), Vector3(1.601, 0.071, 0.211), wood, 0.0, Surface.TIMBER)
						for edge: float in [-0.70, 0.70]:
							_bolt(deck, Vector3(edge, 0.106, z), Vector3.UP, INK, 0.017)
			for side: float in [-1.5, 1.5]:
				for end: float in [-1.6, 1.6]:
					var railing := _part(Vector3(side, 0.70, end), end > 0.0)
					art.box(railing, Vector3.ZERO, Vector3(0.12, 0.102, 3.19), green, 0.0, Surface.PAINT)
					art.box(railing, Vector3(0, -0.22, 0), Vector3(0.045, 0.042, 3.16), green, 0.0, Surface.PAINT)
					for post: float in [-1.43, 0.0, 1.43]:
						art.box(railing, Vector3(0, -0.33, post), Vector3(0.083, 0.60, 0.08), INK, 0.0, Surface.PAINT)
						art.box(railing, Vector3(0, -0.61, post), Vector3(0.18, 0.036, 0.18), INK, 0.0, Surface.PAINT)
	if kind not in ["bridge", "car"]:
		art.box(self, Vector3(0, 0.016, 0), Vector3(radius * 0.95, 0.025, 0.65), accent)


func _build_bench() -> void:
	var iron := Color("40514c")
	var wood := Color("98724d")
	var frame := _part(Vector3(0, 0.43, 0))
	for x: float in [-0.67, 0.67]:
		for z: float in [-0.23, 0.23]:
			_pipe(frame, Vector3(x, -0.40, z * 1.08), Vector3(x, -0.036, z * 0.79), 0.058, iron)
			art.box(frame, Vector3(x, -0.397, z), Vector3(0.145, 0.043, 0.17), iron, 0.0, Surface.PAINT)
		_pipe(frame, Vector3(x, -0.025, 0.245), Vector3(x, -0.025, -0.245), 0.075, iron)
		_pipe(frame, Vector3(x, -0.041, -0.237), Vector3(x, 0.52, -0.318), 0.059, iron)
		_pipe(frame, Vector3(x, 0.184, 0.185), Vector3(x, 0.211, -0.255), 0.060, iron)
		_pipe(frame, Vector3(x, 0.184, 0.185), Vector3(x, -0.035, 0.213), 0.047, iron)
	art.box(frame, Vector3(0, -0.22, -0.19), Vector3(1.38, 0.048, 0.04), iron, 0.0, Surface.PAINT)
	var seat := _part(Vector3(0, 0.48, 0), true)
	for strip in 5:
		var z := (strip - 2) * 0.110
		art.box(seat, Vector3(0, 0.0, z), Vector3(1.72, 0.057, 0.099),
			wood.lightened(float(strip % 3) * 0.075), 0.0, Surface.TIMBER)
		for x: float in [-0.67, 0.67]:
			_bolt(seat, Vector3(x, 0.029, z), Vector3.UP, iron, 0.016)
	for height: float in [0.71, 0.88]:
		var slat := _block(Vector3(0, height, -0.269), Vector3(1.72, 0.137, 0.061), wood,
			false, Surface.TIMBER)
		slat.get_child(0).rotation.x = -0.10
		for x: float in [-0.67, 0.67]:
			_bolt(slat, Vector3(x, 0, 0.031), Vector3.BACK, iron, 0.017)


func _build_flower_planter() -> void:
	var clay := Color("9b614c")
	var pot := _part(Vector3(0, 0.17, 0))
	var terracotta := CylinderMesh.new()
	terracotta.radial_segments = 32
	terracotta.rings = 0
	terracotta.top_radius = 0.51
	terracotta.bottom_radius = 0.395
	terracotta.height = 0.32
	art.shape(pot, terracotta, Vector3.ZERO, Vector3.ONE, clay)
	art.cylinder(pot, Vector3(0, -0.124, 0), Vector3(0.86, 0.038, 0.86), clay.darkened(0.15), 28, 0.0, Surface.STONE)
	var lip := _part(Vector3(0, 0.35, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.433
	rim.outer_radius = 0.555
	rim.rings = 36
	rim.ring_segments = 10
	art.shape(lip, rim, Vector3.ZERO, Vector3.ONE, clay.lightened(0.16))
	_cylinder_part(Vector3(0, 0.341, 0), Vector3(0.90, 0.035, 0.90), Color("4d4637"), 24)
	var blooms := _part(Vector3(0, 0.405, 0), true)
	var leaf := SphereMesh.new()
	leaf.radial_segments = 12
	leaf.rings = 6
	for index in 6:
		var angle := TAU * float(index) / 6.0
		var radial := Vector3(cos(angle), 0, sin(angle))
		var crown := radial * (0.145 + float(index % 2) * 0.079) + Vector3.UP * (0.33 + float(index % 3) * 0.08)
		_pipe(blooms, radial * 0.029, crown, 0.021, Color("556b46"))
		var sprig := art.shape(blooms, leaf, crown * 0.55 + radial * 0.065, Vector3(0.24, 0.055, 0.107),
			Color("62794d"), 0.0, Surface.FOLIAGE)
		sprig.rotation.y = -angle
		for petal in 5:
			var phi := TAU * float(petal) / 5.0
			var offset := Vector3(cos(phi), 0.004, sin(phi)) * 0.068
			var hue := Color("c27352") if index % 2 == 0 else Color("d5a05d")
			art.shape(blooms, leaf, crown + offset, Vector3(0.100, 0.032, 0.082), hue, 0.0, Surface.FOLIAGE)
		art.shape(blooms, leaf, crown + Vector3.UP * 0.023, Vector3(0.065, 0.039, 0.065), BRASS, 0.0, Surface.FOLIAGE)


func _build_bike_rack() -> void:
	var paint := Color("53786d")
	for half: float in [-1.0, 1.0]:
		var footing := _block(Vector3(half * 0.42, 0.065, 0), Vector3(0.818, 0.124, 0.48),
			Color("a19e8d"), half > 0.0)
		for x: float in [-0.27, 0.27]:
			art.box(footing, Vector3(x, 0.07, 0.0), Vector3(0.142, 0.034, 0.226), INK, 0.0, Surface.PAINT)
			for z: float in [-0.073, 0.073]:
				_bolt(footing, Vector3(x, 0.089, z), Vector3.UP, BRASS, 0.020)
	for side: float in [-0.42, 0.42]:
		var loop := _part(Vector3(side, 0.44, 0.0))
		var previous := Vector3(0.267, 0.09, 0)
		_pipe(loop, Vector3(0.267, -0.32, 0), previous, 0.074, paint)
		for edge in range(1, 13):
			var angle := PI * float(edge) / 12.0
			var point := Vector3(0.267 * cos(angle), 0.09 + 0.267 * sin(angle), 0)
			_pipe(loop, previous, point, 0.074, paint)
			previous = point
		_pipe(loop, previous, Vector3(-0.267, -0.32, 0), 0.074, paint)


func _pipe(parent: Node3D, start: Vector3, end: Vector3, diameter: float, tint: Color) -> void:
	var span := end - start
	var tube := art.cylinder(parent, (start + end) * 0.5, Vector3(diameter, span.length() + 0.008, diameter), tint, 12)
	tube.quaternion = Quaternion(Vector3.UP, span.normalized())


func _bolt(parent: Node3D, at: Vector3, normal: Vector3, tint: Color, diameter: float) -> void:
	var bolt := art.cylinder(parent, at, Vector3(diameter, diameter * 0.45, diameter), tint, 6)
	bolt.quaternion = Quaternion(Vector3.UP, normal)


func _cylinder_part(at: Vector3, size: Vector3, tint: Color, sides: int) -> Node3D:
	var piece := _part(at)
	art.cylinder(piece, Vector3.ZERO, size, tint, sides)
	return piece


func _build_car() -> void:
	radius = 3.05
	marker_offset = Vector3(0, 1.85, 0.85)
	completion_bonus = 12
	var assembled := YellowCar.instantiate()
	for part: MeshInstance3D in assembled.get_children():
		var pivot := _part(part.position)
		if part.name.begins_with("Wheel"):
			_detail_car_wheel(pivot, signf(part.position.z))
		part.owner = null
		assembled.remove_child(part)
		part.position = Vector3.ZERO
		pivot.add_child(part)
		art.weather.apply_to_model(part, Surface.PAINT)
	assembled.free()
	var parking_line := Color("d8c390")
	for side: float in [-1.0, 1.0]:
		art.box(self, Vector3(0, 0.017, side * 1.24), Vector3(5.0, 0.015, 0.07), parking_line)
		art.box(self, Vector3(side * 2.5, 0.017, 0), Vector3(0.07, 0.015, 2.48), parking_line)


func _detail_car_wheel(wheel: Node3D, side: float) -> void:
	var rubber := Color("353634")
	for tread in 24:
		var angle := float(tread) * TAU / 24.0
		var radial := Vector3(cos(angle), sin(angle), 0.0)
		for row: float in [-1.0, 1.0]:
			var at := radial * (0.368 + 0.018 * absf(radial.x)) + Vector3.BACK * row * 0.031
			var block := art.box(wheel, at, Vector3(0.012, 0.059, 0.038), rubber, 0.0, Surface.PAINT)
			block.rotation.z = angle + row * 0.10
	var rim := TorusMesh.new()
	rim.inner_radius = 0.183
	rim.outer_radius = 0.211
	rim.rings = 28
	rim.ring_segments = 8
	art.shape(wheel, rim, Vector3(0, 0, side * 0.126), Vector3.ONE, Color("818277"),
		0.0, Surface.PAINT).rotation.x = PI / 2.0
	art.cylinder(wheel, Vector3(0, 0, side * 0.136), Vector3(0.126, 0.037, 0.126),
		Color("55564d"), 16, 0.0, Surface.PAINT).rotation.x = PI / 2.0
	for lug in 5:
		var angle := float(lug) * TAU / 5.0
		var at := Vector3(cos(angle) * 0.093, sin(angle) * 0.093, side * 0.139)
		_bolt(wheel, at, Vector3.BACK * side, Color("a29e83"), 0.024)


func _build_asset_job(parts: Array, kit: AssetKit) -> void:
	radius = 5.2
	marker_offset = Vector3(0, 3.3, 1.8)
	completion_bonus = 24
	for entry in parts:
		var at := Vector3(entry[1], 0, entry[2])
		kit.place(_part(at), entry[0], Vector3.ZERO, Vector3.ONE * float(entry[3]))
	var footings := Color("506e72")
	for z: float in [-4.25, 4.25]:
		art.box(self, Vector3(0, 0.012, z), Vector3(8.3, 0.018, 0.085), footings)
	for x: float in [-4.15, 4.15]:
		art.box(self, Vector3(x, 0.012, 0), Vector3(0.085, 0.018, 8.5), footings)
	stage_ends.assign([2, parts.size()])
	stage_names.assign(["Main structures", "Finishing pieces"])


func progress_for_save() -> Array[int]:
	var fitted: Array[int] = []
	for index in pieces.size():
		if pieces[index].progress == 1.0:
			fitted.append(index)
	return fitted


func restore_progress(saved: Variant) -> void:
	cancel_hand_repair()
	var fitted := {}
	if saved is Array:
		for index in saved:
			if index is int and index >= 0 and index < pieces.size():
				fitted[index] = true
	else:
		var count := int(saved) if saved is int or saved is float else 0
		for index in pieces.size():
			if pieces[index].section_index < count:
				fitted[index] = true
	placed = 0
	stage = 0
	for index in pieces.size():
		var piece := pieces[index]
		var settled := fitted.has(index)
		piece.progress = 1.0 if settled else 0.0
		piece.model.transform = Transform3D(
			Basis.IDENTITY if settled else Basis.from_euler(piece.tilt),
			piece.destination if settled else piece.scattered)
		piece.show_intact_glass(settled)
		if settled:
			placed += 1
	# Check actual sockets in order so the first unfinished stage stays selectable.
	while stage < stage_ends.size() - 1:
		var first := stage_ends[stage - 1] if stage > 0 else 0
		var pending := false
		for index in range(first, stage_ends[stage]):
			if pieces[index].progress == 0.0:
				pending = true
				break
		if pending:
			break
		stage += 1
	complete = placed == pieces.size()
	beacon.visible = available and not complete
	if is_instance_valid(effect):
		effect.visible = complete
