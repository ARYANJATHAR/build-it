extends Node3D

const Palette := preload("res://scripts/art.gd")

const INK := Color("293d3c")
const CREAM := Color("f4dcad")
const LIME := Color("e6f5a0")
const BRASS := Color("e2b26e")
const PAVING := Color("a4a397")

var art: Palette
var kiosks: Array[Node3D] = []
var canal_gate := Node3D.new()


func build(palette: Palette) -> void:
	art = palette
	_light_block()
	_streetscape()
	_canal()
	for at in [Vector3(0.1, 0, 10.7), Vector3(-0.65, 0, -4.1), Vector3(6.2, 0, -22.3)]:
		_kiosk(at)
	_horizon()


func open_canal() -> void:
	canal_gate.queue_free()


func _light_block() -> void:
	var sky := Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("6a9ba3")
	atmosphere.sky_horizon_color = Color("efcfaa")
	atmosphere.sky_curve = 0.26
	atmosphere.ground_bottom_color = Color("586864")
	atmosphere.ground_horizon_color = Color("efcfaa")
	atmosphere.sun_angle_max = 19.0
	atmosphere.sun_curve = 0.12
	sky.sky_material = atmosphere
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d2e2de")
	environment.ambient_light_energy = 0.56
	environment.fog_enabled = true
	environment.fog_light_color = Color("c8c3aa")
	environment.fog_density = 0.010
	environment.fog_sky_affect = 0.16
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -39, 0)
	sun.light_color = Color("ffe4bd")
	sun.light_energy = 0.74
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 43.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)


func _streetscape() -> void:
	art.box(self, Vector3(0, -0.33, -4), Vector3(100, 0.52, 48), Color("777d70"))
	art.box(self, Vector3(0, -0.33, -46), Vector3(100, 0.52, 24), Color("777d70"))
	art.solid(self, Vector3(0, -0.52, -18.0), Vector3(48, 1.0, 80))
	art.box(self, Vector3(0, -0.04, 8), Vector3(47.9, 0.08, 4.45), Color("526063"))
	for x in range(-22, 23, 4):
		art.box(self, Vector3(x, 0.008, 8), Vector3(1.7, 0.01, 0.075), Color("d6b984"))
	for side: float in [-1.0, 1.0]:
		art.box(self, Vector3(0, 0.007, 8.0 + side * 2.33), Vector3(47, 0.08, 0.29), Color("d6cbb0"))
	for stripe in 8:
		art.box(self, Vector3(-0.12 + (stripe - 3.5) * 0.67, 0.014, 8.0), Vector3(0.33, 0.016, 3.65), Color("dfd5b5"))

	var random := RandomNumberGenerator.new()
	random.seed = 113
	for row in 16:
		for column in 19:
			var tint := PAVING.lightened(random.randf_range(-0.085, 0.085))
			art.box(self, Vector3((column - 9) * 2.28, -0.029, 4.63 - row * 2.08), Vector3(2.256, 0.067, 2.051), tint)
	for column in 19:
		for row in 4:
			var tint := Color("a39c83").lightened(random.randf_range(-0.08, 0.08))
			art.box(self, Vector3((column - 9) * 2.28, -0.029, 11.34 + row * 2.0), Vector3(2.25, 0.067, 1.97), tint)

	for x: float in [-15.7, 15.7]:
		for z: float in [-43.1, -24.0, -13.6, 1.5, 12.2]:
			_planter(Vector3(x, 0, z), random)
	for x: float in [-11.7, 11.7]:
		_lamp(Vector3(x, 0, 5.0))
	for x: float in [-15.8, -9.6, 9.6, 15.8]:
		art.cylinder(self, Vector3(x, 0.27, 10.75), Vector3(0.17, 0.54, 0.17), INK, 8)
		art.cylinder(self, Vector3(x, 0.46, 10.75), Vector3(0.18, 0.072, 0.18), BRASS, 8)

	for x: float in [-21.7, 21.7]:
		art.box(self, Vector3(x, 0.47, -17.5), Vector3(0.32, 0.94, 74.0), Color("949684"))
		art.box(self, Vector3(x, 0.97, -17.5), Vector3(0.42, 0.14, 74.0), Color("c5be9e"))
		art.solid(self, Vector3(x, 1.3, -17.5), Vector3(0.5, 2.6, 74.0))
	for z: float in [-54.0, 18.7]:
		art.box(self, Vector3(0, 0.52, z), Vector3(43.5, 1.04, 0.37), Color("8c9486"))
		art.box(self, Vector3(0, 1.07, z), Vector3(43.6, 0.13, 0.48), Color("c5be9e"))
		art.solid(self, Vector3(0, 1.2, z), Vector3(44, 2.4, 0.5))

	_site_paint(Vector3(-8, 0, -3.8), 3.02, 2.35, Color("96594b"))
	_site_paint(Vector3(0, 0, -46.5), 2.19, 2.20, Color("45695d"))
	_wayfinding(Vector3(-11.5, 0, 12.6), "STARTER ROW", BRASS)
	_wayfinding(Vector3(10.3, 0, 4.4), "MARKET STREET", Color("c27f68"))
	_wayfinding(Vector3(-10.3, 0, -18.7), "CANAL WALK", Color("78a797"))
	var gate := Vector3(0, 0, 12.1)
	for side: float in [-1.0, 1.0]:
		var marker := gate + Vector3(side * 3.8, 0, 0)
		art.box(self, marker + Vector3(0, 0.53, 0), Vector3(0.42, 1.06, 0.34), INK)
		art.box(self, marker + Vector3(0, 1.09, 0), Vector3(0.48, 0.14, 0.4), BRASS)


func _site_paint(at: Vector3, width: float, depth: float, tint: Color) -> void:
	for side: float in [-1.0, 1.0]:
		for edge: float in [-1.0, 1.0]:
			var peg := at + Vector3(side * width, 0.19, edge * depth)
			art.box(self, peg, Vector3(0.15, 0.38, 0.15), tint)
			art.box(self, peg + Vector3(0, 0.14, 0), Vector3(0.16, 0.07, 0.16), CREAM)
		for index in range(-2, 3):
			art.box(self, at + Vector3(index * width * 0.40, 0.016, side * depth), Vector3(width * 0.29, 0.02, 0.082), tint)
		for index in range(-1, 2):
			art.box(self, at + Vector3(side * width, 0.016, index * depth * 0.49), Vector3(0.082, 0.02, depth * 0.32), tint)


func _planter(at: Vector3, random: RandomNumberGenerator) -> void:
	art.box(self, at + Vector3(0, 0.16, 0), Vector3(2.5, 0.32, 2.0), INK)
	art.box(self, at + Vector3(0, 0.32, 0), Vector3(2.47, 0.15, 1.97), Color("8a8b70"))
	art.box(self, at + Vector3(0, 0.405, 0), Vector3(2.17, 0.05, 1.68), Color("62634d"))
	art.solid(self, at + Vector3(0, 0.24, 0), Vector3(2.49, 0.46, 2.0))
	art.cylinder(self, at + Vector3(0, 1.25, 0), Vector3(0.22, 1.83, 0.22), Color("765947"), 7)
	var crown := SphereMesh.new()
	crown.radial_segments = 7
	crown.rings = 3
	for index in 6:
		var angle := index * TAU / 6.0
		var offset := Vector3(cos(angle) * 0.66, random.randf_range(1.94, 2.74), sin(angle) * 0.57)
		var color := Color("8a9a60").lightened(random.randf_range(-0.14, 0.15))
		art.shape(self, crown, at + offset, Vector3(1.56, 1.2, 1.4), color).rotation.y = angle


func _lamp(at: Vector3) -> void:
	art.cylinder(self, at + Vector3(0, 0.09, 0), Vector3(0.44, 0.18, 0.44), INK, 8)
	art.cylinder(self, at + Vector3(0, 1.52, 0), Vector3(0.105, 2.97, 0.105), INK, 8)
	art.box(self, at + Vector3(0.31, 2.95, 0), Vector3(0.67, 0.075, 0.087), INK)
	art.box(self, at + Vector3(0.66, 2.90, 0), Vector3(0.35, 0.145, 0.26), INK)
	art.box(self, at + Vector3(0.66, 2.82, 0), Vector3(0.29, 0.039, 0.20), CREAM, 0.4)


func _kiosk(at: Vector3) -> void:
	var kiosk := Node3D.new()
	kiosk.position = at
	add_child(kiosk)
	kiosks.append(kiosk)
	art.box(kiosk, Vector3(0, 0.11, 0), Vector3(1.68, 0.22, 0.92), INK)
	art.box(kiosk, Vector3(0, 0.94, 0), Vector3(1.42, 1.68, 0.71), Color("466f62"))
	art.box(kiosk, Vector3(0, 1.75, 0), Vector3(1.56, 0.20, 0.89), INK)
	art.box(kiosk, Vector3(0, 1.26, 0.375), Vector3(1.12, 0.52, 0.071), INK)
	art.box(kiosk, Vector3(0, 1.28, 0.416), Vector3(0.96, 0.36, 0.025), Color("8b9e83"))
	art.text3d(kiosk, "UPGRADES", Vector3(0, 1.28, 0.432), 0.124, INK)
	art.text3d(kiosk, "TOOL STATION", Vector3(0, 1.77, 0.46), 0.163, CREAM)
	art.box(kiosk, Vector3(0, 0.53, 0.368), Vector3(1.18, 0.25, 0.04), INK)
	for x in 7:
		art.box(kiosk, Vector3((x - 3) * 0.15, 0.53, 0.397), Vector3(0.075, 0.13, 0.02), Color("72907a"))
	art.box(kiosk, Vector3(0, 1.94, 0), Vector3(0.32, 0.15, 0.22), BRASS, 0.33)
	art.solid(kiosk, Vector3(0, 0.88, 0), Vector3(1.62, 1.76, 0.86))


func _horizon() -> void:
	var hills := SphereMesh.new()
	hills.radial_segments = 9
	hills.rings = 4
	for index in 13:
		var height := 7.0 + (index * 13 % 9)
		art.shape(self, hills, Vector3((index - 6) * 11.2, -2.6, -66 - (index * 3 % 8)), Vector3(24, height, 16), Color("829f94"))
	for index in 11:
		var height := 2.0 + (index * 3 % 7) * 0.55
		var x := (index - 5) * 6.4
		art.box(self, Vector3(x, height * 0.5 - 0.4, -58.0 - (index % 3) * 2.1), Vector3(2.8 + index % 4, height, 3.4), Color("8b9f98"))
	for index in 4:
		var at := Vector3((index - 1.6) * 20, 12.8 + index * 0.9, -66.5 - index * 2.0)
		art.shape(self, hills, at, Vector3(14, 1.25, 2.4), Color("eee2c5"), 0.1)
		art.shape(self, hills, at + Vector3(4.6, 0.54, 0), Vector3(7.5, 1.67, 2.1), Color("eee2c5"), 0.1)



func _wayfinding(at: Vector3, message: String, color: Color) -> void:
	art.box(self, at + Vector3(0, 0.84, 0), Vector3(0.16, 1.68, 0.15), INK)
	art.box(self, at + Vector3(0, 1.62, 0), Vector3(2.18, 0.48, 0.15), INK)
	art.box(self, at + Vector3(-1.03, 1.62, 0.08), Vector3(0.1, 0.48, 0.02), color)
	art.text3d(self, message, at + Vector3(0, 1.62, 0.081), 0.24, CREAM)


func _canal() -> void:
	var water := Color("568d8a")
	var wall := Color("818b77")
	art.box(self, Vector3(0, -0.28, -31), Vector3(49, 0.15, 6.08), water, 0.12)
	for index in 55:
		var x := float(index * 17 % 91 - 45) * 0.53
		var z := -28.42 - fmod(index * 1.41, 5.13)
		art.box(self, Vector3(x, -0.198, z), Vector3(0.48 + fmod(index * 0.31, 1.8), 0.012, 0.033), water.lightened(0.20))
	for bank: float in [-34.15, -27.85]:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * 11.6, 0, bank)
			art.box(self, at + Vector3(0, 0.21, 0), Vector3(20.0, 0.52, 0.35), wall)
			art.box(self, at + Vector3(0, 0.49, 0), Vector3(20.0, 0.10, 0.49), Color("c5be9e"))
			art.solid(self, at + Vector3(0, 0.65, 0), Vector3(20.0, 1.3, 0.52))
	for side: float in [-1.0, 1.0]:
		art.solid(self, Vector3(side * 1.67, 0.60, -31), Vector3(0.16, 1.2, 6.25))
	art.box(self, Vector3(0, -0.038, -44), Vector3(43, 0.072, 19.5), Color("9b9e80"))
	for tile in 12:
		art.box(self, Vector3(0, 0.007, -35.0 - tile * 1.57), Vector3(4.8, 0.036, 1.53), Color("aeab96").lightened(0.025 * (tile % 3)))
	for x: float in [-4.6, 4.6]:
		for z: float in [-38.5, -47.5]:
			_lamp(Vector3(x, 0, z))
	add_child(canal_gate)
	for bank: float in [-34.08, -27.86]:
		art.solid(canal_gate, Vector3(0, 0.7, bank), Vector3(3.25, 1.4, 0.35))
		var rail := art.box(canal_gate, Vector3(0, 0.66, bank), Vector3(3.26, 0.18, 0.15), Color("985849"))
		for stripe in 6:
			art.box(rail, Vector3((stripe - 2.5) * 0.164, 0, 0.5), Vector3(0.06, 1.0, 0.16), BRASS)
