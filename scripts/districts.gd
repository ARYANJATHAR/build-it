extends Node3D

const Palette := preload("res://scripts/art.gd")
const AssetKit := preload("res://scripts/asset_kit.gd")

const DISTRICTS := ["Starter Row", "Market Street", "Canal Walk", "Harbor Yard", "Garden Quarter", "Transit Works"]
const AREAS := ["Old Ward", "Harbor Yard", "Garden Quarter", "Transit Works"]
const CENTERS := [Vector3(0, 0, -17.65), Vector3(137, 0, -18), Vector3(-137, 0, -18), Vector3(0, 0, -164)]
const STARTS := [Vector3(-0.9, 0.04, 14.15), Vector3(137, 0.04, 5), Vector3(-137, 0.04, 5), Vector3(0, 0.04, -141)]
const ENTRY_REQUIREMENTS := [0, 3, 4, 5]
const PALETTES := [Color("e6b36f"), Color("678c9d"), Color("7c9d65"), Color("ac8266")]
const EXTRA_JOBS := [
	{"title": "Fishing Pier", "kind": "pier", "district": 3, "at": Vector3(126.5, 0, 0), "parts": [["pier-end", -2.1, 0, 2.8], ["pier-straight", 0, 0, 3.1], ["pier-ramp", 2.0, 0, 2.6], ["boat-remo", -1.7, -2.6, 2.5], ["boat-pesca", 1.4, -2.6, 2.7], ["buoy", 2.5, 2, 1.3]]},
	{"title": "Freight Yard", "kind": "freight", "district": 3, "at": Vector3(147.8, 0, -11), "parts": [["container-blue", -2.1, -3.2, 3.3], ["container-red", 2.0, -3.2, 3.3], ["pallet-caixas", 0, 0, 1.9], ["crate-wood", -2.1, 0, 1.4], ["empilhadeira", 2.2, 1.6, 2.7], ["truck-cavalo-blue", -2.1, 2.7, 2.9]]},
	{"title": "Harbor Lights", "kind": "beacon", "district": 3, "at": Vector3(137, 0, -31), "parts": [["farol", 0, -1.15, 6.2], ["bench-waterfront", -3, 1, 1.9], ["lamp-post-waterfront", 3, 0, 3.3], ["trash-bin-waterfront", 3.1, 2, 1.05], ["buoy-ball", -2.1, 2.5, 1.1]]},
	{"title": "Playground", "kind": "playground", "district": 4, "at": Vector3(-147, 0, -1.5), "parts": [["balanco", -2.2, -2.7, 3.2], ["escorregador", 2.1, -2.4, 3.2], ["gangorra", 0.1, 0, 2.8], ["box-sand", -2.6, 2.6, 2.1], ["ball", 2.8, 2.8, 0.8], ["bench-village-green", 1, 3, 1.9]]},
	{"title": "Garden Homes", "kind": "garden", "district": 4, "at": Vector3(-126.2, 0, -12.2), "parts": [["house-cottage", -2.6, -2.45, 4.2], ["house-small", 2.4, -2.4, 4.1], ["fence-wood-4m", -1.9, 0.3, 2.6], ["casinha-cachorro", 2.1, 1.1, 1.6], ["potted-tree", -2, 2.2, 1.8], ["red-mailbox", 2, 3, 1.2]]},
	{"title": "Festival Square", "kind": "festival", "district": 4, "at": Vector3(-137, 0, -31), "parts": [["coreto", 0, -2.7, 4.3], ["stall-flowers", -3, 0, 2.4], ["stall-frutas", 3, 0, 2.4], ["potted-tree-b", -2.5, 2.5, 1.6], ["bench-square", 0, 3, 1.9], ["bebedouro-birds", 2.6, 2.5, 1.4]]},
	{"title": "Station Platforms", "kind": "platforms", "district": 5, "at": Vector3(-10.1, 0, -148), "parts": [["station-platform", -2.6, -2, 3.6], ["station-end", 2.1, -2, 3.3], ["stop-bus", -2.5, 1.4, 2.7], ["bus", 2.5, 1.8, 3.4], ["traffic-light", -0.3, 2.5, 2.7], ["bench-concrete", 0.1, 0.2, 1.8]]},
	{"title": "Signal Workshop", "kind": "signals", "district": 5, "at": Vector3(10.2, 0, -159), "parts": [["control-painel", -2.3, -2.2, 2.7], ["control-tank-1", 1.8, -2.4, 3.0], ["control-robot-corpo", -0.4, 0, 2.1], ["control-robot-arm", -2.9, 1.2, 1.8], ["control-robot-cabeca", 2.5, 1.3, 1.4], ["radar", 0.1, 3, 2.1]]},
	{"title": "Civic Terminal", "kind": "terminal", "district": 5, "at": Vector3(0, 0, -177), "parts": [["subway-entrance", 0, -2.4, 4.8], ["telefone-square", -3, 0, 1.8], ["lamp-post-square", 3, 0, 3.3], ["estatua", -2.5, 2.7, 2.2], ["planter-square-round", 2.5, 2.7, 1.9], ["trofeu", 0, 2.7, 1.45]]},
]

var art: Palette
var kit: AssetKit
var stations: Array[Node3D] = []


func build(palette: Palette, assets: AssetKit) -> void:
	art = palette
	kit = assets
	_old_ward()
	_harbor()
	_garden()
	_transit()


func _old_ward() -> void:
	var old_town := ["building-corner", "shop-bakery", "building-terracota", "shop-barbearia", "building-narrow", "shop-relojoaria", "building-sage"]
	for index in old_town.size():
		var side := -1.0 if index % 2 == 0 else 1.0
		kit.place(self, old_town[index], Vector3(side * 25, 0, 13 - index * 5.9), Vector3(6.0, 10.0, 7.0), side * 19, false)
	for row in [
		["shop-cafe", -16.4, -3.1, 4.6], ["shop-floricultura", 14.6, -4.2, 4.3], ["shop-mercearia", 17.5, -9.7, 4.7],
		["shop-sorveteria", -15, -8.4, 4.2], ["bench-street", -13.7, 8.6, 1.8], ["blue-mailbox", -8.9, 8.8, 1.1],
		["planter-square-retangular", 7.8, -13.6, 2.1], ["pink-ipe-tree", 8.6, -16.4, 4.0], ["purple-ipe-tree", -9.0, -15.2, 3.8],
		["trash-bin", 11.1, 8.6, 0.95], ["taxi", 16.7, 7.2, 3.3], ["car-blue", -17.8, 6.9, 3.3],
		["lamp-post-double", -14.6, -27.0, 3.8], ["lamp-post-double", 14.6, -27.0, 3.8],
	]:
		_put(row)


func _harbor() -> void:
	var area := _grounds(1, Color("a9b5ae"), Color("55778a"))
	for row in [
		["boardwalk-waves-terracota", -8.0, -25.4, 10.4], ["boardwalk-curto", 7.5, -24.6, 10.0],
		["warehouse-medio", 18.4, -0.8, 9.6, -30], ["crane-portico", 17.3, -17.0, 9.4, 22],
		["building-waterfront-a", -21.5, -10.3, 8.6], ["building-waterfront-c", -18.1, -16.3, 7.1],
		["boat-veleiro", -10.6, -29.5, 6.8, 35], ["ship-casco", 15.5, -29.5, 9.5, 4], ["ship-ponte", 15.5, -29.5, 4.1, 4, 0.53],
		["kiosk-coco", -19.0, 9.1, 3.2], ["kiosk-sorvete", 19.2, 11.3, 3.4], ["palm-curve", -15.7, 13.2, 5.0],
		["palm-alta", 17.2, 4.5, 6.2], ["dock-edge", -3.7, -25.0, 6.0], ["stone-tetrapode", 12.1, -25.7, 2.0],
		["barrel-blue", 15.4, -13.4, 1.1], ["barrel-yellow", 17.8, -13.1, 1.1], ["container-20-red", 18.7, -8.4, 4.4],
		["crate-longo", 17.7, 16.3, 2.4], ["bench-waterfront", -6, -15.5, 2.3], ["shade-sun-blue", -16, 4.2, 3.4],
	]:
		_put(row, area)
	var center: Vector3 = CENTERS[1]
	art.box(self, center + Vector3(0, -0.14, -36), Vector3(80, 0.1, 23), Color("588c9f"), 0.07)
	for index in 24:
		var x := float(index * 19 % 67 - 33)
		var z := -29.0 - fmod(index * 2.43, 14.0)
		art.box(self, center + Vector3(x, -0.081, z), Vector3(1.2 + fmod(index * 0.7, 2.8), 0.009, 0.052), Color("a3c2bc"))


func _garden() -> void:
	var area := _grounds(2, Color("9aa77c"), Color("6e8d5c"))
	for row in [
		["house-townhouse", -18.3, -10, 7.2], ["house-porch", -18.8, -1.2, 6.4], ["house-l", 19.4, -2.1, 6.4],
		["house-townhouse-porch", 17.4, -17.7, 7.5], ["church", -17.0, -21.7, 9.0], ["park-pergola", 18.3, 9, 5.3],
		["playground-floor", -10, 16.5, 9.1, 0, 0.036], ["lawn-10x10", 11.4, 6.1, 10.0, 0, 0.036], ["lawn-9x10", -12.0, -14.9, 8.6, 0, 0.036],
		["yellow-ipe-tree", -19.5, 6, 4.7], ["pink-ipe-tree", 15.4, 15.1, 4.8], ["backyard-tree", 14.5, -8.2, 4.8],
		["orange-tree", -12.9, -5.2, 4.0], ["purple-ipe-tree", 8.0, -20.9, 4.2], ["shrub-hortensia", 16.6, 0.2, 2.0],
		["fence-living-4m", 18.8, 13.4, 4.0], ["bench-village", 12, 12.3, 2.1], ["pot-flowers-village", 13.3, 13.2, 1.2],
		["lamp-post-village", -17.0, 15.6, 3.8], ["fountain-sem-fim", -18.4, 1.8, 3.3], ["mural-sun", 17.9, -23.0, 5.0],
		["tree-square-a", -8.2, -20.4, 4.1], ["tree-square-b", 10.8, -17.7, 4.0], ["pot-flowers", 5.6, -15.8, 1.35],
		["fence-wood-side", -13.7, -17.8, 4.1], ["bench-village", 7.2, -16.8, 2.0],
	]:
		_put(row, area)
	for index in 7:
		kit.place(self, "background-tree", area + Vector3((index - 3) * 10.0, 0, -34.6 - (index % 2) * 3.8), Vector3.ONE * (6.5 + index % 3), index * 17.0, false)


func _transit() -> void:
	var area := _grounds(3, Color("aba8aa"), Color("8f7168"))
	for row in [
		["building-artdeco", -19.9, -4.4, 10.7], ["building-glass-tower", 18.9, -8.7, 14.4, -10],
		["building-hotel", -17.7, -17.9, 10.0], ["building-stepped", 20.4, -22.3, 11.5, -15],
		["warehouse-large", 17.5, 8.9, 9.2], ["annex", -19.1, 8.1, 7.8], ["tunnel-curve", -12.4, -22.3, 5.0],
		["overpass-ramp", 14.8, -16.4, 8], ["yard-trilhos", 0, -21.8, 8.2], ["yard-stripes", 13.2, 4.2, 5.0],
		["truck-carreta", 18, 16.4, 5.2], ["van", -16.0, 19.5, 3.1], ["lamp-post-street", -15.3, 4.2, 3.8],
		["lamp-post-street", 15.3, 4.2, 3.8], ["mural-cidade", -12.5, -19.9, 5.2], ["subway-corridor", 9.1, -20.3, 5.9],
		["pallet", 16.1, 15.9, 1.7], ["barrier-base", 16.0, 1.9, 1.6], ["barrier-arm", 15.9, 1.9, 3.0, 0, 0.9],
	]:
		_put(row, area)


func _grounds(index: int, floor: Color, trim: Color) -> Vector3:
	var center: Vector3 = CENTERS[index]
	art.box(self, center + Vector3(0, -0.16, 0), Vector3(47.8, 0.30, 53.8), floor)
	art.solid(self, center + Vector3(0, -0.16, 0), Vector3(47.8, 0.30, 53.8))
	for lane in 18:
		art.box(self, center + Vector3(0, 0.006, (lane - 8.5) * 2.9), Vector3(6.7, 0.039, 2.86), floor.lightened(0.10 + (lane % 3) * 0.018))
	for side: float in [-1.0, 1.0]:
		art.box(self, center + Vector3(side * 3.8, 0.005, 0), Vector3(0.17, 0.034, 52), trim)
		for slab in 12:
			var shade := floor.lightened(0.025 + float(slab % 4) * 0.016)
			art.box(self, center + Vector3(side * 13.0, -0.012, (slab - 5.5) * 4.39), Vector3(17.5, 0.013, 4.32), shade)
	_boundaries(center, Vector2(24, 27), trim)
	var station := Node3D.new()
	station.position = center + Vector3(4.9, 0, 19.8)
	add_child(station)
	stations.append(station)
	kit.place(station, "stand-square", Vector3.ZERO, Vector3.ONE * 2.35, 0)
	_sign(station.position + Vector3(0, 0, 0.6), "TOOL STATION", PALETTES[index])
	_sign(center + Vector3(-4.75, 0, 18.1), AREAS[index].to_upper(), PALETTES[index])
	return center


func _boundaries(center: Vector3, extent: Vector2, trim: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var left := center + Vector3(side * extent.x, 0.31, 0)
		art.box(self, left, Vector3(0.33, 0.7, extent.y * 2.0), trim)
		art.solid(self, left + Vector3(0, 0.9, 0), Vector3(0.4, 2.5, extent.y * 2.0))
		var end := center + Vector3(0, 0.31, side * extent.y)
		art.box(self, end, Vector3(extent.x * 2.0, 0.7, 0.33), trim)
		art.solid(self, end + Vector3(0, 0.9, 0), Vector3(extent.x * 2.0, 2.5, 0.4))


func _sign(at: Vector3, caption: String, tint: Color) -> void:
	art.box(self, at + Vector3(0, 0.87, 0), Vector3(0.13, 1.75, 0.14), Color("435c61"))
	art.box(self, at + Vector3(0, 1.74, 0), Vector3(2.6, 0.53, 0.16), Color("284852"))
	art.box(self, at + Vector3(-1.22, 1.74, 0.085), Vector3(0.15, 0.53, 0.02), tint)
	art.text3d(self, caption, at + Vector3(0.035, 1.74, 0.086), 0.26, Color("fff2d0"))


func _put(row: Array, origin := Vector3.ZERO) -> void:
	var turn: float = row[4] if row.size() > 4 else 0.0
	var height: float = row[5] if row.size() > 5 else 0.0
	kit.place(self, row[0], origin + Vector3(row[1], height, row[2]), Vector3.ONE * float(row[3]), turn)
