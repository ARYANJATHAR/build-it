extends CanvasLayer

signal begin
signal resume
signal restart
signal leave
signal upgrade_requested(index: int)
signal travel_requested(area: int)

const Districts := preload("res://scripts/districts.gd")
const AssetKit := preload("res://scripts/asset_kit.gd")
const WardMap := preload("res://scripts/ward_map.gd")

const HEAD := preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
const BODY := preload("res://assets/fonts/Barlow-Medium.ttf")
const MONO := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")
const PAPER := Color("fff4d9")
const MUTED := Color("cfdfd6")
const ACCENT := Color("ffce72")
const DARK := Color("183d48")
const CARD := Color("214b57f5")
const TILE := Color("315c68")
const PORCELAIN := Color("f0e4c8")
const TERRACOTTA := Color("dc896d")

var play: Control
var menu: Control
var objective: Label
var detail: Label
var wallet: Label
var total: Label
var district_fill: ColorRect
var upgrade_hint: Panel
var salvage_card: Panel
var salvage_text: Label
var navigation: Panel
var navigation_text: Label
var navigation_arrow: Polygon2D
var overdrive: Panel
var overdrive_text: Label
var overdrive_fill: ColorRect
var prompt_bar: ColorRect
var dispatch: Control
var dispatch_title: Label
var dispatch_info: Label
var dispatch_body: Panel
var dispatch_back: Button
var shop_view: Control
var log_view: Control
var travel_buttons: Array[Button] = []
var district_rows: Array[Panel] = []
var has_continue := false
var shop_buttons: Array[Button] = []
var offers: Array = []
var job_states: Array[Label] = []
var map: WardMap
var wallet_tween: Tween
var previous_coins := 0
var job_count := 0
var prompt: Panel
var prompt_title: Label
var prompt_detail: Label
var fill: ColorRect
var reticle: Control
var toast: Panel
var toast_text: Label
var toast_time := 0.0
var heading: Label
var subheading: Label
var menu_text: Label
var primary: Button
var secondary: Button
var quit_button: Button
var menu_footer: Label
var menu_mode := "start"


func build() -> void:
	play = _screen()
	_build_play()
	menu = _screen()
	_build_menu()
	show_menu("start", 0)


func show_play() -> void:
	menu.hide()
	dispatch.hide()
	play.show()


func show_menu(mode: String, coins: int) -> void:
	menu_mode = mode
	play.hide()
	if is_instance_valid(dispatch):
		dispatch.hide()
	menu.show()
	secondary.show()
	quit_button.visible = mode in ["pause", "complete"]
	match mode:
		"start":
			subheading.text = "WARD 07  /  MUNICIPAL RESTORATION"
			heading.text = "CITY IN\nPIECES"
			menu_text.text = "Bring six districts back to life. Start with a bench,\nthen rebuild the harbor, gardens, and transit works."
			primary.text = "Continue" if has_continue else "Start restoring"
			secondary.text = "Quit"
			menu_footer.text = "WASD   MOVE     MOUSE   LOOK     LMB / SPACE   PICK UP / FIT"
		"pause":
			subheading.text = "CITY IN PIECES  /  WARD 07"
			heading.text = "SHIFT\nPAUSED"
			menu_text.text = "Resume to return to the block."
			primary.text = "Resume"
			secondary.text = "New game"
			menu_footer.text = "ESC   RESUME     TAB   WORK LOG     SHIFT   SPRINT"
		"complete":
			subheading.text = "CITY IN PIECES  /  WARD 07"
			heading.text = "BLOCK\nRESTORED"
			menu_text.text = "All six districts are back in service.\n%d coins remaining." % coins
			primary.text = "Keep exploring"
			secondary.text = "Play again"
			menu_footer.text = "%d / %d   JOBS COMPLETE" % [job_count, job_count]
		"confirm":
			subheading.text = "CITY IN PIECES  /  WARD 07"
			heading.text = "START\nOVER?"
			menu_text.text = "Starting a new game clears your saved repairs and upgrades."
			primary.text = "Keep current game"
			secondary.text = "Start over"
			menu_footer.text = "ESC   RETURN TO GAME"
	primary.grab_focus()


func show_continue(available: bool) -> void:
	has_continue = available
	if menu_mode == "start":
		primary.text = "Continue" if has_continue else "Start restoring"


func set_status(title: String, instructions: String, coins: int, restored: int, local_jobs: int, local_total: int, can_buy: bool) -> void:
	objective.text = title
	detail.text = instructions
	wallet.text = "%03d" % coins
	total.text = "%d / %d JOBS" % [restored, job_count]
	district_fill.size.x = 273.0 * float(local_jobs) / local_total
	upgrade_hint.visible = can_buy
	if coins > previous_coins:
		if is_instance_valid(wallet_tween):
			wallet_tween.kill()
		wallet.modulate = ACCENT
		wallet_tween = create_tween()
		wallet_tween.tween_property(wallet, "modulate", Color.WHITE, 0.27)
	previous_coins = coins


func show_prompt(title: String, description: String, progress := -1.0, lit := false) -> void:
	prompt.visible = not title.is_empty()
	prompt_title.text = title
	prompt_detail.text = description
	prompt_bar.visible = progress >= 0.0
	fill.visible = prompt_bar.visible
	fill.size.x = 423.0 * clampf(progress, 0.0, 1.0)
	reticle.modulate = ACCENT if lit else PAPER


func show_navigation(title: String, distance: float, bearing: float) -> void:
	navigation.visible = not title.is_empty()
	navigation_text.text = "%s  ·  %d m" % [title, roundi(distance)] if distance > 0.0 else title
	navigation_arrow.visible = distance > 0.0
	navigation_arrow.rotation = bearing


func show_overdrive(unlocked: bool, active: float, recharge: float) -> void:
	overdrive.visible = unlocked
	if active > 0.0:
		overdrive_text.text = "OVERDRIVE ACTIVE"
		overdrive_fill.color = Color("edbd75")
		overdrive_fill.size.x = 190 * active
	elif recharge > 0.0:
		overdrive_text.text = "OVERDRIVE  /  %02ds" % ceili(recharge * 16.0)
		overdrive_fill.color = MUTED
		overdrive_fill.size.x = 190 * (1.0 - recharge)
	else:
		overdrive_text.text = "Q  OVERDRIVE READY"
		overdrive_fill.color = ACCENT
		overdrive_fill.size.x = 190


func show_salvage(pieces: int) -> void:
	salvage_card.visible = pieces > 0
	salvage_text.text = "2× PAY  ·  %d PIECES LEFT" % pieces


func notify(message: String) -> void:
	toast_text.text = message
	toast_time = 2.6
	toast.modulate.a = 1.0
	toast.show()


func tick(delta: float) -> void:
	toast_time = maxf(0.0, toast_time - delta)
	toast.modulate.a = minf(1.0, toast_time * 2.5)
	if toast_time == 0.0:
		toast.hide()


func _build_play() -> void:
	var mission := _panel(play, Rect2(26, 25, 305, 108), Vector2.ZERO, CARD)
	_rect(mission, Rect2(0, 0, 3, 108), ACCENT)
	_label(mission, Rect2(16, 8, 272, 19), "WARD 07  /  REPAIR CREW", 11, MONO, ACCENT)
	objective = _label(mission, Rect2(15, 24, 273, 40), "", 33, HEAD, PAPER)
	detail = _label(mission, Rect2(16, 63, 272, 25), "", 16, BODY, MUTED)
	_rect(mission, Rect2(16, 95, 273, 3), Color("49605a"))
	district_fill = _rect(mission, Rect2(16, 95, 0, 3), ACCENT)

	navigation = _panel(play, Rect2(-157, 25, 314, 44), Vector2(0.5, 0), CARD)
	navigation_arrow = Polygon2D.new()
	navigation_arrow.polygon = PackedVector2Array([Vector2(0, -8), Vector2(6, 5), Vector2(0, 2), Vector2(-6, 5)])
	navigation_arrow.position = Vector2(20, 22)
	navigation_arrow.color = ACCENT
	navigation.add_child(navigation_arrow)
	navigation_text = _label(navigation, Rect2(34, 1, 266, 43), "", 16, BODY, PAPER)

	var ledger := _panel(play, Rect2(-193, 25, 167, 108), Vector2(1, 0), CARD)
	_label(ledger, Rect2(14, 8, 137, 18), "COINS", 11, MONO, Color("edbd75"))
	wallet = _label(ledger, Rect2(13, 24, 137, 44), "000", 40, HEAD, PAPER)
	total = _label(ledger, Rect2(14, 74, 137, 20), "", 12, MONO, MUTED)
	upgrade_hint = _panel(play, Rect2(-193, 141, 167, 31), Vector2(1, 0), CARD)
	_label(upgrade_hint, Rect2(13, 0, 147, 31), "UPGRADE AVAILABLE", 11, MONO, ACCENT)

	toast = _panel(play, Rect2(-174, 84, 348, 41), Vector2(0.5, 0), CARD)
	_rect(toast, Rect2(0, 0, 3, 41), ACCENT)
	toast_text = _label(toast, Rect2(12, 0, 324, 41), "", 16, BODY, ACCENT)
	toast.hide()

	var actions := _panel(play, Rect2(26, -65, 376, 39), Vector2(0, 1), CARD)
	_label(actions, Rect2(12, 0, 353, 39), "WASD MOVE    LMB PICK UP / FIT    TAB MAP", 12, MONO, PAPER)
	overdrive = _panel(play, Rect2(-240, -76, 214, 50), Vector2.ONE, CARD)
	overdrive_text = _label(overdrive, Rect2(12, 3, 190, 31), "", 12, MONO, PAPER)
	_rect(overdrive, Rect2(12, 37, 190, 3), Color("49605a"))
	overdrive_fill = _rect(overdrive, Rect2(12, 37, 0, 3), ACCENT)
	overdrive.hide()
	salvage_card = _panel(play, Rect2(-240, -114, 214, 32), Vector2.ONE, CARD)
	salvage_text = _label(salvage_card, Rect2(12, 0, 195, 32), "", 12, MONO, Color("edbd75"))
	salvage_card.hide()

	reticle = Control.new()
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach(play, reticle, Rect2(-10, -10, 20, 20), Vector2(0.5, 0.5))
	_rect(reticle, Rect2(9, 9, 2, 2), Color.WHITE)
	_rect(reticle, Rect2(9, 0, 2, 6), Color.WHITE)
	_rect(reticle, Rect2(9, 14, 2, 6), Color.WHITE)
	_rect(reticle, Rect2(0, 9, 6, 2), Color.WHITE)
	_rect(reticle, Rect2(14, 9, 6, 2), Color.WHITE)

	prompt = _panel(play, Rect2(-227, 144, 454, 82), Vector2(0.5, 0.5), CARD)
	prompt_title = _label(prompt, Rect2(14, 8, 426, 29), "", 25, HEAD, PAPER)
	prompt_detail = _label(prompt, Rect2(15, 36, 426, 30), "", 16, BODY, MUTED)
	prompt_bar = _rect(prompt, Rect2(15, 72, 423, 3), Color("49605a"))
	fill = _rect(prompt, Rect2(15, 72, 0, 3), ACCENT)
	prompt.hide()


func _build_menu() -> void:
	var shade := ColorRect.new()
	shade.color = Color("183d4827")
	menu.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("12333dfb"), Color("12333dec"), Color("12333d83"), Color("12333d06")])
	gradient.offsets = PackedFloat32Array([0.0, 0.31, 0.57, 0.90])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 512
	texture.height = 4
	var curtain := TextureRect.new()
	curtain.texture = texture
	curtain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu.add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var content := Control.new()
	_attach(menu, content, Rect2(77, -273, 560, 550), Vector2(0, 0.5))
	_rect(content, Rect2(0, 6, 37, 3), ACCENT)
	subheading = _label(content, Rect2(0, 22, 545, 26), "", 15, MONO, ACCENT)
	heading = _label(content, Rect2(-4, 54, 560, 259), "", 116, HEAD, PAPER)
	heading.add_theme_constant_override("line_spacing", -29)
	menu_text = _label(content, Rect2(0, 326, 557, 65), "", 23, BODY, PAPER)
	menu_text.add_theme_constant_override("line_spacing", 4)
	primary = _button(content, Rect2(0, 422, 234, 55), true)
	secondary = _button(content, Rect2(246, 422, 154, 55), false)
	quit_button = _button(content, Rect2(412, 422, 154, 55), false)
	quit_button.text = "Save & quit"
	quit_button.pressed.connect(func(): leave.emit())
	primary.pressed.connect(_primary)
	secondary.pressed.connect(_secondary)
	menu_footer = _label(content, Rect2(0, 507, 600, 23), "", 13, MONO, MUTED)


func _primary() -> void:
	if menu_mode == "start":
		begin.emit()
	else:
		resume.emit()


func _secondary() -> void:
	if menu_mode == "start":
		leave.emit()
	else:
		restart.emit()


func _screen() -> Control:
	var screen := Control.new()
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return screen


func _panel(parent: Control, area: Rect2, anchor: Vector2, tint: Color) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(tint, Color("a1ba9d49")))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach(parent, panel, area, anchor)
	return panel


func _rect(parent: Control, area: Rect2, tint: Color) -> ColorRect:
	var rectangle := ColorRect.new()
	rectangle.color = tint
	rectangle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach(parent, rectangle, area)
	return rectangle


func _label(parent: Control, area: Rect2, text: String, size: int, font: Font, tint: Color, anchor := Vector2.ZERO) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach(parent, label, area, anchor)
	return label


func _button(parent: Control, area: Rect2, highlighted: bool) -> Button:
	var button := Button.new()
	var foreground := DARK if highlighted else PAPER
	var background := ACCENT if highlighted else Color("315c68")
	button.add_theme_font_override("font", HEAD)
	button.add_theme_font_size_override("font_size", 25)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, foreground)
	button.add_theme_stylebox_override("normal", _style(background, ACCENT if highlighted else Color("80aeb5")))
	button.add_theme_stylebox_override("hover", _style(background.lightened(0.16), PAPER))
	button.add_theme_stylebox_override("pressed", _style(background.darkened(0.16), PAPER))
	var focus := _style(Color.TRANSPARENT, PAPER)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(3)
	button.add_theme_stylebox_override("focus", focus)
	_attach(parent, button, area)
	return button


func _style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	return style


func _attach(parent: Control, child: Control, area: Rect2, anchor := Vector2.ZERO) -> void:
	parent.add_child(child)
	child.anchor_left = anchor.x
	child.anchor_right = anchor.x
	child.anchor_top = anchor.y
	child.anchor_bottom = anchor.y
	child.offset_left = area.position.x
	child.offset_top = area.position.y
	child.offset_right = area.end.x
	child.offset_bottom = area.end.y


func setup_dispatch(jobs: Array, districts: Array, upgrades: Array, kit: AssetKit) -> void:
	offers = upgrades
	job_count = jobs.size()
	dispatch = _screen()
	var dim := ColorRect.new()
	dim.color = Color("102c38c8")
	dispatch.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dispatch_body = _panel(dispatch, Rect2(-500, -277, 1000, 554), Vector2(0.5, 0.5), Color("193f4a"))
	_rect(dispatch_body, Rect2(0, 0, 1000, 3), ACCENT)
	_label(dispatch_body, Rect2(29, 20, 400, 21), "CITY IN PIECES  /  WARD 07", 12, MONO, ACCENT)
	dispatch_title = _label(dispatch_body, Rect2(27, 40, 500, 55), "", 52, HEAD, PAPER)
	dispatch_info = _label(dispatch_body, Rect2(30, 96, 700, 26), "", 17, BODY, MUTED)
	dispatch_back = _button(dispatch_body, Rect2(829, 35, 142, 44), false)
	dispatch_back.text = "Back to ward"
	dispatch_back.pressed.connect(func(): resume.emit())
	shop_view = Control.new()
	_attach(dispatch_body, shop_view, Rect2(28, 142, 944, 384))
	log_view = Control.new()
	_attach(dispatch_body, log_view, Rect2(28, 133, 944, 395))
	_build_shop(upgrades, kit)
	_build_log(jobs, districts)
	dispatch.hide()


func show_shop(coins: int, owned: Array) -> void:
	_show_dispatch("TOOL STATION")
	shop_view.show()
	refresh_shop(coins, owned)


func refresh_shop(coins: int, owned: Array) -> void:
	dispatch_info.text = "%d coins available  ·  Upgrades last for the whole run" % coins
	for index in shop_buttons.size():
		var button := shop_buttons[index]
		var price: int = offers[index].cost
		button.disabled = owned[index] or coins < price
		if owned[index]:
			button.text = "Installed"
		elif button.disabled:
			button.text = "%d coins needed" % (price - coins)
		else:
			button.text = "Buy for %d coins" % price
	if is_instance_valid(dispatch.get_viewport().gui_get_focus_owner()) and dispatch.get_viewport().gui_get_focus_owner() is Button:
		var focused: Button = dispatch.get_viewport().gui_get_focus_owner()
		if focused.disabled:
			dispatch_back.grab_focus()


func show_log(statuses: Array[int], at: Vector3, yaw: float, caches: Array[Vector3], area: int, unlocked: int) -> void:
	_show_dispatch("WARD MAP")
	log_view.show()
	var completed := statuses.count(2)
	dispatch_info.text = "%d / %d repairs complete  ·  Select an unlocked district to travel" % [completed, statuses.size()]
	for index in statuses.size():
		job_states[index].text = ["LOCKED", "AVAILABLE", "RESTORED"][statuses[index]]
		job_states[index].modulate = [Color("adc1c4"), ACCENT, Color("bceb9b")][statuses[index]]
	for index in travel_buttons.size():
		var button := travel_buttons[index]
		button.disabled = index == area or unlocked < Districts.ENTRY_REQUIREMENTS[index]
		var label: String = Districts.AREAS[index]
		if index == area:
			label += "  ·  Here"
		elif button.disabled:
			label += "  ·  Locked"
		button.text = label
	for district in district_rows.size():
		district_rows[district].visible = district < 3 if area == 0 else district == area + 2
	map.area = area
	map.statuses = statuses
	map.caches = caches
	map.player_position = at
	map.player_yaw = yaw
	map.queue_redraw()


func _show_dispatch(title: String) -> void:
	menu.hide()
	play.hide()
	dispatch.show()
	shop_view.hide()
	log_view.hide()
	dispatch_title.text = title
	dispatch_back.grab_focus()


func _build_shop(upgrades: Array, kit: AssetKit) -> void:
	var assets := ["concentrated", "aim-long", "multi-projectile"]
	var accents := [Color("ecc06b"), Color("8ac4bb"), TERRACOTTA]
	for index in upgrades.size():
		var card := _panel(shop_view, Rect2(index * 321, 0, 302, 319), Vector2.ZERO, PORCELAIN)
		card.add_theme_stylebox_override("panel", _style(PORCELAIN, accents[index]))
		var window := _panel(card, Rect2(13, 13, 276, 140), Vector2.ZERO, accents[index])
		_model_preview(window, kit, assets[index])
		_label(card, Rect2(17, 161, 267, 53), upgrades[index].name, 40, HEAD, DARK)
		_label(card, Rect2(19, 217, 264, 27), upgrades[index].effect, 19, BODY, DARK)
		var button := _button(card, Rect2(18, 251, 266, 48), true)
		button.add_theme_stylebox_override("disabled", _style(Color("d0bd98"), Color("c0a77c")))
		button.add_theme_color_override("font_disabled_color", DARK)
		button.pressed.connect(func(): upgrade_requested.emit(index))
		shop_buttons.append(button)
	var note := _panel(shop_view, Rect2(0, 331, 944, 49), Vector2.ZERO, TILE)
	_label(note, Rect2(17, 0, 910, 49), "Q  Overdrive unlocks after Starter Row and recharges between uses.", 18, BODY, PAPER)


func _model_preview(parent: Control, kit: AssetKit, asset: String) -> void:
	var frame := SubViewportContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.stretch = true
	_attach(parent, frame, Rect2(5, 4, 266, 132))
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	frame.add_child(viewport)
	var root := Node3D.new()
	viewport.add_child(root)
	kit.place(root, asset, Vector3.ZERO, Vector3(2.45, 1.65, 1.95), -22, false)
	var camera := Camera3D.new()
	camera.position = Vector3(2.3, 1.63, 3.95)
	camera.fov = 35
	root.add_child(camera)
	camera.look_at(Vector3(0, 0.49, 0))
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -38, 0)
	light.light_energy = 1.34
	root.add_child(light)
	var ambient := WorldEnvironment.new()
	ambient.environment = Environment.new()
	ambient.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.environment.ambient_light_color = Color("f4e9d5")
	ambient.environment.ambient_light_energy = 0.83
	root.add_child(ambient)


func _build_log(jobs: Array, districts: Array) -> void:
	for index in Districts.AREAS.size():
		var tab := _button(log_view, Rect2(index * 239, 0, 227, 41), false)
		tab.add_theme_font_size_override("font_size", 20)
		tab.add_theme_stylebox_override("disabled", _style(Color("214551"), Color("70949a")))
		tab.add_theme_color_override("font_disabled_color", MUTED)
		tab.pressed.connect(func(): travel_requested.emit(index))
		travel_buttons.append(tab)
	var map_card := _panel(log_view, Rect2(0, 53, 401, 341), Vector2.ZERO, PORCELAIN)
	map = WardMap.new()
	map.jobs = jobs
	_attach(map_card, map, Rect2(0, 0, 401, 319))
	map.mouse_filter = Control.MOUSE_FILTER_PASS
	_label(map_card, Rect2(25, 320, 369, 15), "△ YOU    ● JOB    ▪ STATION    + CACHE", 11, MONO, DARK)
	job_states.resize(jobs.size())
	for district in districts.size():
		var y := 53 + 115 * district if district < 3 else 53
		var row := _panel(log_view, Rect2(419, y, 525, 108), Vector2.ZERO, TILE)
		district_rows.append(row)
		var shade: Color = [ACCENT, TERRACOTTA, Color("b9d79a")][district % 3]
		_rect(row, Rect2(8, 10, 4, 88), shade)
		_label(row, Rect2(20, 6, 478, 36), districts[district].to_upper(), 29, HEAD, PAPER)
		var district_jobs: Array[int] = []
		for index in jobs.size():
			if jobs[index].district == district:
				district_jobs.append(index)
		var width := 502.0 / district_jobs.size()
		for local in district_jobs.size():
			var index := district_jobs[local]
			var x := 20.0 + local * width
			_label(row, Rect2(x, 50, width - 9, 23), jobs[index].title, 18, BODY, PAPER)
			job_states[index] = _label(row, Rect2(x, 77, width - 9, 16), "", 11, MONO, Color.WHITE)
