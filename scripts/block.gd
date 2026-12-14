extends Node3D

const Palette := preload("res://scripts/art.gd")
const City := preload("res://scripts/city.gd")
const RestorationSite := preload("res://scripts/site.gd")
const Walker := preload("res://scripts/walker.gd")
const Hud := preload("res://scripts/hud.gd")
const Sound := preload("res://scripts/sound.gd")
const AssetKit := preload("res://scripts/asset_kit.gd")
const Districts := preload("res://scripts/districts.gd")
const CampaignSave := preload("res://scripts/campaign_save.gd")

const DISTRICTS := Districts.DISTRICTS
const JOBS := [
	{"title": "Park Bench", "kind": "bench", "district": 0, "at": Vector3(-3.5, 0, 10.9)},
	{"title": "Flower Planter", "kind": "planter", "district": 0, "at": Vector3(3.8, 0, 11.4)},
	{"title": "Bike Rack", "kind": "bike_rack", "district": 0, "at": Vector3(8.4, 0, 14.1)},
	{"title": "Yellow Car", "kind": "car", "district": 0, "at": Vector3(-10.2, 0, 12.8)},
	{"title": "Corner Café", "kind": "cafe", "district": 1, "at": Vector3(-8, 0, -3.8)},
	{"title": "Market Cart", "kind": "stall", "district": 1, "at": Vector3(6.3, 0, 0.5)},
	{"title": "Square Fountain", "kind": "fountain", "district": 1, "at": Vector3(2.8, 0, -11.3)},
	{"title": "Notice Board", "kind": "notice", "district": 2, "at": Vector3(-5.5, 0, -21.0)},
	{"title": "Canal Footbridge", "kind": "bridge", "district": 2, "at": Vector3(0, 0, -31.0)},
	{"title": "Clock Tower", "kind": "tower", "district": 2, "at": Vector3(0, 0, -46.5)},
]
const UPGRADES := [
	{"name": "Boosted Coil", "effect": "30% shorter fitting time", "cost": 30},
	{"name": "Long Lens", "effect": "+4 m restoration range", "cost": 34, "range_bonus": 4.0},
	{"name": "Dual Fork", "effect": "Wider aim for pickup and fitting", "cost": 52},
]
const SALVAGE_CACHES := [
	{"at": Vector3(-12.8, 0, -11.0), "district": 1},
	{"at": Vector3(11.6, 0, -24.3), "district": 2},
]
const BASIC_RANGE := 6.6
const SHOP_RANGE := 3.35
const BURST_LENGTH := 6.0
const BURST_RECHARGE := 16.0
const FIT_TIME := 0.44
const SALVAGE_AMBER := Color("ffcc82")

var art := Palette.new()
var city := City.new()
var district_world := Districts.new()
var kit := AssetKit.new()
var save_store := CampaignSave.new()
var pending_save: Dictionary
var jobs: Array = JOBS + Districts.EXTRA_JOBS
var area := 0
var saved_time := 0.0
var dirty := false
var walker := Walker.new()
var hud := Hud.new()
var sound := Sound.new()
var sites: Array[RestorationSite] = []
var sites_by_kind: Dictionary[String, RestorationSite] = {}
var title_camera := Camera3D.new()
var repair_site: RestorationSite
var coins := 0
var upgrades := [false, false, false]
var district_counts: Array[int] = [0, 0, 0, 0, 0, 0]
var district_totals: Array[int] = [0, 0, 0, 0, 0, 0]
var active_district := 0
var complete_sites := 0
var caches: Array[Node3D] = []
var doubled_pieces := 0
var burst_left := 0.0
var recharge_left := 0.0
var mode := "start"


func _ready() -> void:
	get_tree().auto_accept_quit = false
	add_child(city)
	city.build(art, kit)
	add_child(district_world)
	district_world.build(art, kit)
	city.kiosks.append_array(district_world.stations)
	pending_save = save_store.read()
	for cache in SALVAGE_CACHES:
		_add_cache(cache.at)
	for job in jobs:
		var site := RestorationSite.new()
		site.position = job.at
		add_child(site)
		site.build(art, job, kit)
		site.set_available(site.district == 0)
		site.piece_placed.connect(_on_piece_placed)
		site.restored.connect(_on_site_restored)
		site.stage_finished.connect(_on_stage_finished)
		site.show_plan(true)
		sites.append(site)
		sites_by_kind[job.kind] = site
		district_totals[site.district] += 1
	add_child(walker)
	walker.build(art)
	walker.set_active(false)
	add_child(title_camera)
	title_camera.position = Vector3(11.3, 4.2, 14.1)
	title_camera.look_at(Vector3(-14.2, 2.15, -6.5))
	title_camera.fov = 72.0
	title_camera.far = 105.0
	title_camera.make_current()
	add_child(sound)
	sound.build()
	add_child(hud)
	hud.build()
	hud.setup_dispatch(jobs, DISTRICTS, UPGRADES, kit)
	hud.show_continue(not pending_save.is_empty())
	hud.begin.connect(_start_play)
	hud.resume.connect(_start_play)
	hud.restart.connect(_restart)
	hud.leave.connect(_quit_playtest)
	hud.upgrade_requested.connect(_buy_upgrade)
	hud.travel_requested.connect(_travel_to)
	_update_status()


func _process(delta: float) -> void:
	if mode != "play":
		return
	if burst_left > 0.0:
		burst_left = maxf(0.0, burst_left - delta)
		if burst_left == 0.0:
			recharge_left = BURST_RECHARGE
	else:
		recharge_left = maxf(0.0, recharge_left - delta)

	var near_shop := _near_station()
	_update_repair_site(not near_shop)
	var target := repair_site if repair_site != null else _target_site()
	for site in sites:
		site.tick(delta)
	var handling := repair_site != null and (repair_site.carried_piece != null or repair_site.fitting_piece != null)
	walker.set_tool(handling, upgrades.count(true) > 0, burst_left > 0.0, delta)
	_update_prompt(target, near_shop and not handling)
	_update_navigation()
	_check_caches()
	hud.show_salvage(doubled_pieces)
	hud.show_overdrive(active_district > 0, burst_left / BURST_LENGTH, recharge_left / BURST_RECHARGE)
	hud.tick(delta)
	saved_time += delta
	if dirty and saved_time >= 2.5:
		_save_campaign()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		match mode:
			"play": _open_menu("pause")
			"pause", "complete", "shop", "log", "confirm": _start_play()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		var fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("work_log") and not event.is_echo() and mode in ["play", "log"]:
		if mode == "log":
			_start_play()
		else:
			_open_dispatch("log")
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if mode != "play" or event.is_echo():
		return
	if event.is_action_pressed("restore"):
		_update_repair_site(not _near_station())
		if repair_site != null:
			if repair_site.aimed_piece != null:
				repair_site.pick_up_piece()
			elif repair_site.carried_piece != null:
				var duration := FIT_TIME * (0.7 if upgrades[0] else 1.0)
				repair_site.fit_piece(duration * (0.7 if burst_left > 0.0 else 1.0))
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and _near_station():
		_open_dispatch("shop")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("overdrive") and active_district > 0 and burst_left == 0.0 and recharge_left == 0.0:
		burst_left = BURST_LENGTH
		sound.install_coil()
		hud.notify("Overdrive engaged")
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_quit_playtest()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play":
		_open_menu("pause")


func _target_site() -> RestorationSite:
	var reach := _repair_reach()
	var nearest: RestorationSite
	var score := INF
	for site in sites:
		if not _facing(site.focus_point(), reach, 0.70):
			continue
		var offset := _flat_offset(site.focus_point())
		var rank := offset.length() + (1.0 - offset.normalized().dot(-walker.global_basis.z)) * 7.0
		if site.complete or not site.available:
			rank += 20.0
		if rank < score:
			nearest = site
			score = rank
	return nearest


func _repair_reach() -> float:
	var lens_bonus := float(UPGRADES[1].range_bonus) if upgrades[1] else 0.0
	return BASIC_RANGE + lens_bonus + (3.0 if burst_left > 0.0 else 0.0)


func _update_repair_site(can_pick: bool) -> void:
	var reach := _repair_reach()
	var padding := 0.16 if upgrades[2] else 0.07
	if repair_site != null:
		if repair_site.fitting_piece != null:
			return
		if repair_site.carried_piece != null:
			repair_site.update_carry(walker.eye, reach, padding + 0.05)
			return

	var nearest_site: RestorationSite
	var nearest_piece: RestorationSite.Piece
	if can_pick:
		var origin := walker.eye.global_position
		var end := origin - walker.eye.global_basis.z * reach
		var distance := INF
		for site in sites:
			var hit := site.pick_piece(origin, end, reach, padding, distance)
			if hit != null:
				nearest_site = site
				nearest_piece = hit
				distance = hit.aim_distance_squared
	if repair_site != null and repair_site != nearest_site:
		repair_site.set_aimed_piece(null)
	repair_site = nearest_site
	if nearest_site != null:
		nearest_site.set_aimed_piece(nearest_piece)


func _cancel_repair() -> void:
	var site := repair_site
	repair_site = null
	if site != null:
		site.cancel_hand_repair()


func _near_station() -> bool:
	for kiosk in city.kiosks:
		if _facing(kiosk.global_position, SHOP_RANGE, 0.87):
			return true
	return false


func _flat_offset(target: Vector3) -> Vector3:
	var offset := target - walker.global_position
	offset.y = 0.0
	return offset


func _facing(target: Vector3, reach: float, angle_threshold: float) -> bool:
	var offset := _flat_offset(target)
	return offset.length_squared() <= reach * reach and offset.normalized().dot(-walker.global_basis.z) > angle_threshold


func _update_prompt(site: RestorationSite, near_shop: bool) -> void:
	if near_shop:
		hud.show_prompt("Tool Station", "E  ·  Browse upgrades and prices", -1.0, true)
	elif not is_instance_valid(site):
		hud.show_prompt("", "")
	elif site.complete:
		hud.show_prompt(site.title, "Restored", -1.0)
	elif not site.available:
		var hint := "Finish the jobs in %s first" % DISTRICTS[active_district]
		if site == sites_by_kind.tower and active_district == 2:
			hint = "Restore the notice board and footbridge first"
		hud.show_prompt(site.title, hint, -1.0)
	else:
		var progress := site.stage_progress()
		var hint := "Aim at a loose piece"
		if site.fitting_piece != null:
			hint = "Fitting piece"
		elif site.carried_piece != null:
			hint = "LMB or Space to fit" if site.can_fit else "Aim at the highlighted spot"
		elif site.aimed_piece != null:
			hint = "LMB or Space to pick up"
		var detail := "%s  ·  %d / %d fitted" % [hint, progress.x, progress.y]
		hud.show_prompt("%s  ·  %s" % [site.title, site.stage_label()], detail,
			float(progress.x) / progress.y, site.aimed_piece != null or site.can_fit)


func _update_navigation() -> void:
	var next: RestorationSite
	var distance := INF
	for site in sites:
		if site.available and not site.complete:
			var near := _flat_offset(site.global_position).length()
			if near < distance:
				distance = near
				next = site
	if is_instance_valid(next) and distance < 72.0:
		_show_marker(next.title, next.global_position)
	elif complete_sites < sites.size():
		hud.show_navigation("Tab  ·  Travel to %s" % DISTRICTS[active_district], 0.0, 0.0)
	else:
		hud.show_navigation("", 0.0, 0.0)


func _show_marker(label: String, at: Vector3) -> void:
	var direction := walker.global_basis.inverse() * _flat_offset(at)
	hud.show_navigation(label, direction.length(), atan2(direction.x, -direction.z))


func _on_piece_placed(_site: RestorationSite, reward: int) -> void:
	dirty = true
	if doubled_pieces > 0:
		doubled_pieces -= 1
		reward *= 2
	coins += reward
	sound.place_piece()
	_update_status()


func _on_stage_finished(site: RestorationSite, label: String, bonus: int) -> void:
	coins += bonus
	sound.restore_site()
	hud.notify("%s  ·  %s fitted  +%d" % [site.title, label, bonus])
	_update_status()


func _on_site_restored(site: RestorationSite, bonus: int) -> void:
	coins += bonus
	complete_sites += 1
	district_counts[site.district] += 1
	sound.restore_site()
	if site == sites_by_kind.bridge:
		city.open_canal()
	if district_counts[active_district] == district_totals[active_district] and active_district < DISTRICTS.size() - 1:
		active_district += 1
		var message: String = DISTRICTS[active_district] + " unlocked"
		if active_district == 1:
			message += "  ·  Q Overdrive"
		hud.notify(message)
	else:
		hud.notify("%s restored  +%d" % [site.title, bonus])
	_refresh_availability()
	_update_status()
	_save_campaign()
	if complete_sites == sites.size():
		_open_menu("complete")


func _buy_upgrade(index: int) -> void:
	if mode != "shop" or upgrades[index] or coins < UPGRADES[index].cost:
		return
	coins -= UPGRADES[index].cost
	upgrades[index] = true
	sound.install_coil()
	hud.notify("%s installed" % UPGRADES[index].name)
	_update_status()
	hud.refresh_shop(coins, upgrades)
	_save_campaign()


func _update_status() -> void:
	var location := mini(active_district, 2) if area == 0 else area + 2
	var objective: String = DISTRICTS[location].to_upper()
	var instruction := "Pick up a piece and fit it."
	var local_jobs := district_counts[location]
	var local_total := district_totals[location]
	if complete_sites == sites.size():
		objective = "WARD RESTORED"
		instruction = "All %d jobs complete." % sites.size()
	elif active_district > location:
		instruction = "Tab to travel to %s." % DISTRICTS[active_district]
	elif active_district == 1:
		instruction = "Restore the square and its small businesses."
	elif active_district == 2:
		instruction = "Repair the crossing to reach the tower."
	var has_purchase := false
	for index in UPGRADES.size():
		has_purchase = has_purchase or (not upgrades[index] and coins >= UPGRADES[index].cost)
	hud.set_status(objective, instruction, coins, complete_sites, local_jobs, local_total, has_purchase)


func _start_play() -> void:
	if mode == "start":
		for site in sites:
			site.show_plan(false)
		walker.eye.make_current()
		_load_campaign()
	mode = "play"
	hud.show_play()
	walker.set_active(true)


func _open_menu(next_mode: String) -> void:
	mode = next_mode
	_cancel_repair()
	if mode != next_mode:
		return
	walker.set_active(false)
	hud.show_menu(next_mode, coins)
	if next_mode == "pause" and dirty:
		_save_campaign()


func _open_dispatch(kind: String) -> void:
	mode = kind
	_cancel_repair()
	if mode != kind:
		return
	walker.set_active(false)
	if kind == "shop":
		hud.show_shop(coins, upgrades)
	else:
		var statuses: Array[int] = []
		for site in sites:
			statuses.append(2 if site.complete else (1 if site.available else 0))
		var cache_positions: Array[Vector3] = []
		for cache in caches:
			if is_instance_valid(cache) and cache.visible:
				cache_positions.append(cache.global_position)
		hud.show_log(statuses, walker.global_position, walker.rotation.y, cache_positions, area, active_district)


func _restart() -> void:
	if mode != "confirm":
		_open_menu("confirm")
		return
	if save_store.clear() != OK:
		hud.notify("The saved game could not be cleared")
		_start_play()
		return
	sound.stop()
	get_tree().reload_current_scene()


func _quit_playtest() -> void:
	_cancel_repair()
	if mode != "start" and dirty:
		_save_campaign()
	sound.stop()
	get_tree().quit()


func _add_cache(at: Vector3) -> void:
	var cache := Node3D.new()
	cache.position = at
	add_child(cache)
	art.cylinder(cache, Vector3(0, 0.10, 0), Vector3(0.78, 0.22, 0.78), Color("46594f"), 8)
	var capsule := art.box(cache, Vector3(0, 0.81, 0), Vector3(0.31, 0.31, 0.31), SALVAGE_AMBER, 0.56)
	capsule.rotation = Vector3(0.26, 0.55, 0.78)
	var flag := art.text3d(cache, "SALVAGE CACHE", Vector3(0, 1.38, 0), 0.23, SALVAGE_AMBER)
	flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	flag.outline_size = 8
	flag.outline_modulate = Color("243535")
	cache.hide()
	caches.append(cache)


func _check_caches() -> void:
	for index in caches.size():
		var cache := caches[index]
		if not is_instance_valid(cache) or active_district < SALVAGE_CACHES[index].district:
			continue
		cache.show()
		if _flat_offset(cache.global_position).length_squared() <= 1.0:
			doubled_pieces += 6
			cache.hide()
			cache.queue_free()
			sound.install_coil()
			hud.notify("Salvage Cache  ·  6 double-pay pieces added")
			dirty = true


func _refresh_availability() -> void:
	var tower_unlocked := sites_by_kind.notice.complete and sites_by_kind.bridge.complete
	for job in sites:
		job.set_available(job.district <= active_district and (job != sites_by_kind.tower or tower_unlocked))


func _travel_to(destination: int) -> void:
	if mode != "log" or destination >= Districts.AREAS.size() or active_district < Districts.ENTRY_REQUIREMENTS[destination]:
		return
	_move_to_area(destination)
	_save_campaign()
	_start_play()


func _move_to_area(destination: int) -> void:
	area = destination
	walker.position = Districts.STARTS[destination]
	walker.velocity = Vector3.ZERO
	walker.rotation.y = 0.0
	walker.eye.rotation.x = 0.0
	_update_status()


func _save_campaign() -> void:
	var repairs: Dictionary = {}
	for index in sites.size():
		repairs[jobs[index].kind] = sites[index].progress_for_save()
	var collected: Array[bool] = []
	for cache in caches:
		collected.append(not is_instance_valid(cache) or cache.is_queued_for_deletion())
	var state := {"repairs": repairs, "coins": coins, "upgrades": upgrades, "area": area,
		"salvage_pieces": doubled_pieces, "collected": collected}
	if save_store.write(state) == OK:
		dirty = false
	saved_time = 0.0


func _load_campaign() -> void:
	if pending_save.is_empty():
		return
	var repairs: Dictionary = pending_save.get("repairs", {})
	for index in sites.size():
		var site := sites[index]
		site.restore_progress(repairs.get(jobs[index].kind, 0))
		if site.complete:
			complete_sites += 1
			district_counts[site.district] += 1
	while active_district < DISTRICTS.size() - 1 and district_counts[active_district] == district_totals[active_district]:
		active_district += 1
	if sites_by_kind.bridge.complete:
		city.open_canal()
	_refresh_availability()
	coins = maxi(0, int(pending_save.get("coins", 0)))
	var owned: Array = pending_save.get("upgrades", [])
	for index in mini(owned.size(), upgrades.size()):
		upgrades[index] = bool(owned[index])
	var saved_area := clampi(int(pending_save.get("area", 0)), 0, Districts.AREAS.size() - 1)
	doubled_pieces = maxi(0, int(pending_save.get("salvage_pieces", 0)))
	var collected: Array = pending_save.get("collected", [])
	for index in mini(collected.size(), caches.size()):
		if collected[index]:
			caches[index].queue_free()
	_move_to_area(saved_area)
	pending_save.clear()
