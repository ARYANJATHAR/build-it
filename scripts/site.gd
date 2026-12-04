extends Node3D

const Palette := preload("res://scripts/art.gd")
const AssetKit := preload("res://scripts/asset_kit.gd")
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

class Piece:
	var model: Node3D
	var destination: Vector3
	var scattered: Vector3
	var tilt: Vector3
	var progress := 0.0
	var duration := 0.0

var title: String
var district: int
var available := false
var stage_ends: Array[int] = []
var stage_names: Array[String] = []
var stage := 0
var radius := 4.7
var marker_offset := Vector3(0, 3.0, 2.1)
var piece_reward := 4
var completion_bonus := 8
var effect: Node3D
var accent: Color
var art: Palette
var pieces: Array[Piece] = []
var flying: Array[Piece] = []
var started := 0
var placed := 0
var launch_delay := 0.0
var beacon: Node3D
var clock_hands: Array[Node3D] = []
var complete := false
var timer := 0.0


func build(palette: Palette, job: Dictionary, kit: AssetKit = null) -> void:
	art = palette
	title = job.title
	district = job.district
	accent = [Color("e5af62"), WARM, COOL][district % 3]
	if job.has("parts"):
		_build_asset_job(job.parts, kit)
		_scatter(job.kind)
		_build_beacon()
		return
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
			stage_ends.append(pieces.size())
			stage_names.append("Assembly")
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


func focus_point() -> Vector3:
	return global_position + Vector3(0, 0.8, 0.25)


func beam_point(index := 0) -> Vector3:
	if not flying.is_empty():
		return flying[maxi(0, flying.size() - 1 - index)].model.global_position
	if started < pieces.size():
		return pieces[started].model.global_position
	return focus_point()


func tick(delta: float, powering: bool, interval: float, duration: float, batch: int) -> void:
	timer += delta
	if complete:
		for hand in clock_hands:
			hand.rotation.z = -fmod(timer * 0.16, TAU)
		if is_instance_valid(effect):
			effect.scale.y = 1.0 + sin(timer * 3.7) * 0.09
		return
	beacon.position.y = sin(timer * 2.3) * 0.11
	if powering:
		launch_delay = maxf(0.0, launch_delay - delta)
		if launch_delay == 0.0:
			for index in mini(batch, stage_ends[stage] - started):
				var piece := pieces[started]
				piece.duration = duration + index * 0.045
				flying.append(piece)
				started += 1
			launch_delay = interval
	else:
		launch_delay = minf(launch_delay, 0.10)

	for index in range(flying.size() - 1, -1, -1):
		var piece := flying[index]
		piece.progress = minf(piece.progress + delta / piece.duration, 1.0)
		var travel := smoothstep(0.0, 1.0, piece.progress)
		piece.model.position = piece.scattered.lerp(piece.destination, travel)
		piece.model.position.y += sin(piece.progress * PI) * (0.45 + radius * 0.26)
		piece.model.rotation = piece.tilt.lerp(Vector3.ZERO, travel)
		if piece.progress == 1.0:
			flying.remove_at(index)
			placed += 1
			piece_placed.emit(self, piece_reward)
			if placed == pieces.size():
				complete = true
				beacon.hide()
				if is_instance_valid(effect):
					effect.show()
				restored.emit(self, completion_bonus)
			elif placed == stage_ends[stage]:
				stage_finished.emit(self, stage_label(), 8)
				stage += 1
				launch_delay = minf(interval, 0.22)


func _part(at: Vector3) -> Node3D:
	var piece := Piece.new()
	piece.destination = at
	piece.model = Node3D.new()
	piece.model.position = at
	add_child(piece.model)
	pieces.append(piece)
	return piece.model


func _block(at: Vector3, size: Vector3, tint: Color) -> Node3D:
	var piece := _part(at)
	art.box(piece, Vector3.ZERO, size, tint)
	return piece


func _scatter(kind: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = abs(title.hash())
	for index in pieces.size():
		var piece := pieces[index]
		var angle := TAU * float(index) / pieces.size() + 0.16
		var distance := radius * random.randf_range(0.78, 1.13)
		var ground := sin(angle) * distance
		if kind == "bridge":
			ground = absf(ground) + 3.35
		var height := minf(piece.destination.y, 0.16 + radius * 0.12)
		if kind == "car":
			height = piece.destination.y
		if stage_names[0] == "Main structures":
			height = 0.045
		piece.scattered = Vector3(cos(angle) * distance, height, ground)
		piece.tilt = Vector3(random.randf_range(-0.24, 0.24), random.randf_range(-1.55, 1.55), random.randf_range(-0.22, 0.22))
		piece.model.position = piece.scattered
		piece.model.rotation = piece.tilt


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
	var brick := Color("a95248")
	var terracotta := Color("bf6151")
	var glass := Color("477273")
	for side: float in [-1.0, 1.0]:
		_block(Vector3(side * 1.35, 1.41, -1.86), Vector3(2.67, 2.3, 0.25), brick)
		var wall := _block(Vector3(side * 2.58, 1.40, 0), Vector3(0.3, 2.28, 3.45), terracotta)
		art.box(wall, Vector3(side * 0.157, 0.12, 0.10), Vector3(0.045, 1.02, 1.84), CREAM)
		art.box(wall, Vector3(side * 0.19, 0.12, 0.10), Vector3(0.048, 0.86, 1.62), glass)
		art.box(wall, Vector3(side * 0.22, 0.12, 0.10), Vector3(0.04, 0.87, 0.09), CREAM)
	for side: float in [-1.0, 1.0]:
		var storefront := _block(Vector3(side * 1.66, 1.4, 1.86), Vector3(2.10, 2.25, 0.24), brick)
		art.box(storefront, Vector3(0, 0.13, 0.15), Vector3(1.82, 1.36, 0.16), CREAM)
		art.box(storefront, Vector3(0, 0.13, 0.24), Vector3(1.61, 1.15, 0.09), glass)
		art.box(storefront, Vector3(0, 0.13, 0.3), Vector3(0.07, 1.16, 0.055), CREAM)
		art.box(storefront, Vector3(0, -0.58, 0.24), Vector3(1.93, 0.11, 0.27), CREAM)

	var door := _block(Vector3(0, 1.39, 1.88), Vector3(1.25, 2.26, 0.26), CREAM)
	art.box(door, Vector3(0, -0.11, 0.18), Vector3(0.94, 1.96, 0.10), INK)
	art.box(door, Vector3(0, 0.15, 0.24), Vector3(0.72, 1.1, 0.04), glass)
	art.box(door, Vector3(0.28, -0.24, 0.27), Vector3(0.06, 0.23, 0.06), BRASS)
	var fascia := _block(Vector3(0, 2.80, 1.9), Vector3(5.55, 0.67, 0.35), INK)
	art.box(fascia, Vector3(0, -0.31, 0.12), Vector3(5.65, 0.08, 0.29), BRASS)
	art.text3d(fascia, "CORNER CAFÉ", Vector3(0, 0.01, 0.18), 0.46, CREAM)
	for side: float in [-1.0, 1.0]:
		var roof := _block(Vector3(side * 1.44, 2.95, -0.13), Vector3(2.86, 0.39, 4.32), terracotta)
		art.box(roof, Vector3(0, 0.19, 0), Vector3(2.88, 0.10, 4.42), CREAM)
	var awning := _part(Vector3(0, 2.47, 2.48))
	for stripe in 13:
		var tint := CREAM if stripe % 2 == 0 else WARM
		var at := (stripe - 6) * 0.395
		var fabric := art.box(awning, Vector3(at, 0, 0), Vector3(0.396, 0.08, 1.06), tint)
		fabric.rotation.x = 0.19
		art.box(awning, Vector3(at, -0.15, 0.52), Vector3(0.396, 0.22, 0.085), tint)
	var chimney := _block(Vector3(1.77, 3.5, -1.25), Vector3(0.67, 0.91, 0.63), brick)
	art.box(chimney, Vector3(0, 0.44, 0), Vector3(0.83, 0.14, 0.78), INK)


func _build_tower() -> void:
	_foundation(Vector3(3.6, 9.0, 3.6))
	var stone := Color("66948e")
	var light_stone := Color("a5b5a1")
	for level in 3:
		var height := 1.18 + level * 1.33
		for side: float in [-1.0, 1.0]:
			var block := _block(Vector3(side * 0.84, height, 0), Vector3(1.64, 1.28, 3.22), stone.lightened(level * 0.075))
			art.box(block, Vector3(side * 0.62, 0, 1.625), Vector3(0.31, 1.24, 0.13), light_stone)
			art.box(block, Vector3(side * 0.835, -0.57, 0), Vector3(0.07, 0.11, 3.30), light_stone)
			if level > 0:
				art.box(block, Vector3(-side * 0.36, 0.09, 1.625), Vector3(0.25, 0.57, 0.06), INK)
		_block(Vector3(0, height + 0.67, 0), Vector3(3.47, 0.14, 3.42), light_stone)

	var entry := _block(Vector3(0, 1.07, 1.69), Vector3(1.12, 1.63, 0.25), INK)
	art.box(entry, Vector3(0, 0.74, 0.03), Vector3(1.35, 0.16, 0.32), BRASS)
	art.box(entry, Vector3(0, -0.10, 0.139), Vector3(0.055, 1.29, 0.028), light_stone)
	art.box(entry, Vector3(0.16, 0.02, 0.16), Vector3(0.14, 0.06, 0.035), BRASS)

	var ledge := _block(Vector3(0, 4.44, 0), Vector3(3.8, 0.39, 3.8), INK)
	art.box(ledge, Vector3(0, 0.14, 0), Vector3(3.92, 0.10, 3.92), CREAM)
	var clock_case := _block(Vector3(0, 5.61, 0), Vector3(3.12, 1.98, 3.12), stone)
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
	art.shape(roof, roof_mesh, Vector3.ZERO, Vector3(4.81, 0.79, 4.81), Color("466963")).rotation.y = PI * 0.25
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
			var seat := _block(Vector3(0, 0.49, 0), Vector3(1.68, 0.12, 0.55), copper)
			for foot: float in [-0.63, 0.63]:
				art.box(seat, Vector3(foot, -0.25, 0), Vector3(0.14, 0.44, 0.49), INK)
			for height: float in [0.71, 0.93]:
				_block(Vector3(0, height, -0.25), Vector3(1.68, 0.15, 0.10), copper)
		"planter":
			_cylinder_part(Vector3(0, 0.16, 0), Vector3(1.0, 0.31, 1.0), clay, 6)
			_cylinder_part(Vector3(0, 0.35, 0), Vector3(1.14, 0.13, 1.14), copper, 6)
			var stalk := _part(Vector3(0, 0.43, 0))
			art.cylinder(stalk, Vector3(0, 0.2, 0), Vector3(0.11, 0.43, 0.11), INK, 6)
			for index in 5:
				var angle := index * TAU / 5.0
				var leaf := art.box(stalk, Vector3(cos(angle) * 0.19, 0.50 + 0.07 * index, sin(angle) * 0.19), Vector3(0.46, 0.16, 0.23), green.lightened(index * 0.07))
				leaf.rotation = Vector3(0, -angle, 0.5)
		"bike_rack":
			_block(Vector3(0, 0.08, 0), Vector3(1.63, 0.16, 0.48), stone)
			for side: float in [-0.43, 0.43]:
				var rail := _part(Vector3(side, 0.4, 0))
				for offset: float in [-0.21, 0.21]:
					art.box(rail, Vector3(offset, 0, 0), Vector3(0.095, 0.67, 0.09), green)
				art.box(rail, Vector3(0, 0.34, 0), Vector3(0.50, 0.10, 0.09), green)
		"stall":
			radius = 2.55
			marker_offset = Vector3(0, 2.45, 0.8)
			completion_bonus = 14
			_block(Vector3(0, 0.51, 0), Vector3(1.85, 0.63, 0.87), green)
			for side: float in [-0.80, 0.80]:
				_cylinder_part(Vector3(side, 0.28, 0.49), Vector3(0.50, 0.15, 0.50), INK, 12).get_child(0).rotation.x = PI * 0.5
			_block(Vector3(0, 0.86, 0), Vector3(2.02, 0.13, 0.94), copper)
			var canopy := _part(Vector3(0, 1.93, 0))
			for side: float in [-0.81, 0.81]:
				art.box(canopy, Vector3(side, -0.59, -0.34), Vector3(0.08, 1.04, 0.08), INK)
			for stripe in 7:
				art.box(canopy, Vector3((stripe - 3) * 0.30, 0, 0), Vector3(0.3, 0.14, 1.15), CREAM if stripe % 2 == 0 else clay).rotation.x = 0.13
		"fountain":
			radius = 2.85
			marker_offset = Vector3(0, 2.42, 1.0)
			completion_bonus = 18
			_cylinder_part(Vector3(0, 0.14, 0), Vector3(2.90, 0.27, 2.90), stone, 12)
			_cylinder_part(Vector3(0, 0.31, 0), Vector3(2.65, 0.16, 2.65), COOL, 12)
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
			var sign := _block(Vector3(0, 1.27, 0), Vector3(1.41, 0.65, 0.13), green)
			art.text3d(sign, "CANAL WALK", Vector3(0, -0.012, 0.072), 0.22, CREAM)
			_block(Vector3(0, 1.65, 0), Vector3(1.57, 0.12, 0.31), copper)
		"bridge":
			radius = 2.55
			marker_offset = Vector3(0, 1.58, 1.65)
			completion_bonus = 22
			for index in 4:
				var deck := _block(Vector3(0, -0.04, (index - 1.5) * 1.60), Vector3(3.24, 0.19, 1.57), copper.lightened(index * 0.043))
				for groove in [-0.5, 0.0, 0.5]:
					art.box(deck, Vector3(0, 0.10, groove), Vector3(3.18, 0.012, 0.035), clay)
			for side: float in [-1.5, 1.5]:
				var railing := _block(Vector3(side, 0.70, 0), Vector3(0.11, 0.12, 6.45), green)
				for index in range(-2, 3):
					art.box(railing, Vector3(0, -0.30, index * 1.5), Vector3(0.095, 0.56, 0.09), INK)
	if kind not in ["bridge", "car"]:
		art.box(self, Vector3(0, 0.016, 0), Vector3(radius * 0.95, 0.025, 0.65), accent)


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
		part.owner = null
		assembled.remove_child(part)
		part.position = Vector3.ZERO
		pivot.add_child(part)
	assembled.free()
	var parking_line := Color("d8c390")
	for side: float in [-1.0, 1.0]:
		art.box(self, Vector3(0, 0.017, side * 1.24), Vector3(5.0, 0.015, 0.07), parking_line)
		art.box(self, Vector3(side * 2.5, 0.017, 0), Vector3(0.07, 0.015, 2.48), parking_line)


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


func restore_progress(count: int) -> void:
	placed = clampi(count, 0, pieces.size())
	started = placed
	complete = placed == pieces.size()
	flying.clear()
	launch_delay = 0.0
	stage = 0
	while stage < stage_ends.size() - 1 and placed >= stage_ends[stage]:
		stage += 1
	for index in pieces.size():
		var piece := pieces[index]
		var settled := index < placed
		piece.progress = 1.0 if settled else 0.0
		piece.model.position = piece.destination if settled else piece.scattered
		piece.model.rotation = Vector3.ZERO if settled else piece.tilt
	beacon.visible = available and not complete
	if is_instance_valid(effect):
		effect.visible = complete
