extends CanvasLayer

signal begin
signal resume
signal restart
signal leave
signal upgrade_requested(index: int)

const WardMap := preload("res://scripts/ward_map.gd")

const HEAD := preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
const BODY := preload("res://assets/fonts/Barlow-Medium.ttf")
const MONO := preload("res://assets/fonts/IBMPlexMono-Medium.ttf")
const PAPER := Color("f5e6c8")
const MUTED := Color("bac8b9")
const ACCENT := Color("e0ef9a")
const DARK := Color("192a2a")
const CARD := Color("192a2aee")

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
var shop_buttons: Array[Button] = []
var offers: Array = []
var job_states: Array[Label] = []
var map: WardMap
var wallet_tween: Tween
var previous_coins := 0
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
	match mode:
		"start":
			subheading.text = "WARD 07  /  RESTORATION PLAYTEST"
			heading.text = "CITY IN\nPIECES"
			menu_text.text = "Piece together a broken ward. Start with street furniture,\nthen bring its market and canal back to life."
			primary.text = "Start playtest"
			secondary.text = "Quit"
			menu_footer.text = "WASD   MOVE     MOUSE   LOOK     LMB / SPACE   RESTORE"
		"pause":
			subheading.text = "CITY IN PIECES  /  WARD 07"
			heading.text = "PLAYTEST\nPAUSED"
			menu_text.text = "Resume to return to the block."
			primary.text = "Resume"
			secondary.text = "Restart"
			menu_footer.text = "ESC   RESUME     TAB   WORK LOG     SHIFT   SPRINT"
		"complete":
			subheading.text = "CITY IN PIECES  /  WARD 07"
			heading.text = "BLOCK\nRESTORED"
			menu_text.text = "Starter Row, Market Street and the canal are back.\n%d coins remaining." % coins
			primary.text = "Keep exploring"
			secondary.text = "Play again"
			menu_footer.text = "9 / 9   JOBS COMPLETE"
	primary.grab_focus()


func set_status(title: String, instructions: String, coins: int, restored: int, local_jobs: int, can_buy: bool) -> void:
	objective.text = title
	detail.text = instructions
	wallet.text = "%03d" % coins
	total.text = "%d / 9 JOBS" % restored
	district_fill.size.x = 273.0 * float(local_jobs) / 3.0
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
	navigation_text.text = "%s  ·  %d m" % [title, roundi(distance)]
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
	_label(mission, Rect2(16, 8, 272, 19), "WARD 07  /  DISTRICT JOBS", 11, MONO, ACCENT)
	objective = _label(mission, Rect2(15, 24, 273, 40), "", 33, HEAD, PAPER)
	detail = _label(mission, Rect2(16, 63, 272, 25), "", 16, BODY, MUTED)
	_rect(mission, Rect2(16, 95, 273, 3), Color("49605a"))
	district_fill = _rect(mission, Rect2(16, 95, 0, 3), ACCENT)

	navigation = _panel(play, Rect2(-127, 25, 254, 44), Vector2(0.5, 0), CARD)
	navigation_arrow = Polygon2D.new()
	navigation_arrow.polygon = PackedVector2Array([Vector2(0, -8), Vector2(6, 5), Vector2(0, 2), Vector2(-6, 5)])
	navigation_arrow.position = Vector2(20, 22)
	navigation_arrow.color = ACCENT
	navigation.add_child(navigation_arrow)
	navigation_text = _label(navigation, Rect2(34, 1, 210, 43), "", 16, BODY, PAPER)

	var ledger := _panel(play, Rect2(-193, 25, 167, 108), Vector2(1, 0), CARD)
	_label(ledger, Rect2(14, 8, 137, 18), "COINS", 11, MONO, Color("edbd75"))
	wallet = _label(ledger, Rect2(13, 24, 137, 44), "000", 40, HEAD, PAPER)
	total = _label(ledger, Rect2(14, 74, 137, 20), "0 / 9 JOBS", 12, MONO, MUTED)
	upgrade_hint = _panel(play, Rect2(-193, 141, 167, 31), Vector2(1, 0), CARD)
	_label(upgrade_hint, Rect2(13, 0, 147, 31), "UPGRADE AVAILABLE", 11, MONO, ACCENT)

	toast = _panel(play, Rect2(-174, 84, 348, 41), Vector2(0.5, 0), CARD)
	_rect(toast, Rect2(0, 0, 3, 41), ACCENT)
	toast_text = _label(toast, Rect2(12, 0, 324, 41), "", 16, BODY, ACCENT)
	toast.hide()

	var actions := _panel(play, Rect2(26, -65, 376, 39), Vector2(0, 1), CARD)
	_label(actions, Rect2(12, 0, 353, 39), "WASD MOVE    HOLD LMB RESTORE    TAB WORK LOG", 12, MONO, PAPER)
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
	shade.color = Color("19272731")
	menu.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("152524fa"), Color("152524ef"), Color("1525248a"), Color("15252406")])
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
	var background := ACCENT if highlighted else Color("243a37")
	button.add_theme_font_override("font", HEAD)
	button.add_theme_font_size_override("font_size", 25)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, foreground)
	button.add_theme_stylebox_override("normal", _style(background, ACCENT if highlighted else Color("6e8576")))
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


func setup_dispatch(jobs: Array, districts: Array, upgrades: Array) -> void:
	offers = upgrades
	dispatch = _screen()
	var dim := ColorRect.new()
	dim.color = Color("0b1819ca")
	dispatch.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dispatch_body = _panel(dispatch, Rect2(-500, -277, 1000, 554), Vector2(0.5, 0.5), Color("152726"))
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
	_build_shop(upgrades)
	_build_log(jobs, districts)
	dispatch.hide()


func show_shop(coins: int, owned: Array) -> void:
	_show_dispatch(false)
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


func show_log(statuses: Array[int], at: Vector3, yaw: float, caches: Array[Vector3]) -> void:
	_show_dispatch(true)
	var completed := statuses.count(2)
	dispatch_info.text = "%d / %d jobs complete  ·  Select repairs by approaching them in the ward" % [completed, statuses.size()]
	for index in statuses.size():
		job_states[index].text = ["LOCKED", "AVAILABLE", "RESTORED"][statuses[index]]
		job_states[index].modulate = [Color("7c8f89"), Color("edbd75"), ACCENT][statuses[index]]
	map.statuses = statuses
	map.caches = caches
	map.player_position = at
	map.player_yaw = yaw
	map.queue_redraw()


func _show_dispatch(log_mode: bool) -> void:
	menu.hide()
	play.hide()
	dispatch.show()
	shop_view.visible = not log_mode
	log_view.visible = log_mode
	dispatch_title.text = "WORK LOG" if log_mode else "TOOL STATION"
	dispatch_back.grab_focus()


func _build_shop(upgrades: Array) -> void:
	var accents := [Color("edbd75"), Color("8bc6bf"), ACCENT]
	var symbols := ["FAST PULL", "LONG RANGE", "DOUBLE PULL"]
	var descriptions := ["Best for jobs with lots of small parts.", "Useful when a work zone is crowded.", "Fills staged assemblies in fewer waves."]
	for index in upgrades.size():
		var card := _panel(shop_view, Rect2(index * 321, 0, 302, 302), Vector2.ZERO, Color("263b38"))
		_rect(card, Rect2(0, 0, 302, 3), accents[index])
		_label(card, Rect2(18, 21, 260, 26), symbols[index], 12, MONO, accents[index])
		_label(card, Rect2(17, 50, 266, 56), upgrades[index].name, 43, HEAD, PAPER)
		_label(card, Rect2(18, 114, 264, 32), upgrades[index].effect, 20, BODY, PAPER)
		_label(card, Rect2(18, 155, 264, 51), descriptions[index], 17, BODY, MUTED)
		var button := _button(card, Rect2(18, 229, 266, 51), true)
		button.add_theme_stylebox_override("disabled", _style(Color("233330"), Color("5e736b")))
		button.add_theme_color_override("font_disabled_color", MUTED)
		button.pressed.connect(func(): upgrade_requested.emit(index))
		shop_buttons.append(button)
	var note := _panel(shop_view, Rect2(0, 319, 944, 64), Vector2.ZERO, Color("263b38"))
	_label(note, Rect2(17, 0, 910, 64), "Overdrive unlocks after Starter Row. Press Q for a short burst of extra pulls, then let it recharge.", 19, BODY, MUTED)


func _build_log(jobs: Array, districts: Array) -> void:
	var map_card := _panel(log_view, Rect2(0, 0, 401, 394), Vector2.ZERO, Color("203533"))
	map = WardMap.new()
	map.jobs = jobs
	_attach(map_card, map, Rect2(0, 0, 401, 382))
	map.mouse_filter = Control.MOUSE_FILTER_PASS
	_label(map_card, Rect2(25, 372, 369, 15), "△ YOU    ● JOB    ▪ STATION    + CACHE", 11, MONO, PAPER)
	for district in districts.size():
		var row := _panel(log_view, Rect2(419, 132 * district, 525, 121), Vector2.ZERO, Color("263b38"))
		var shade: Color = [Color("edbd75"), Color("d9937b"), Color("99cbbc")][district]
		_rect(row, Rect2(0, 0, 3, 121), shade)
		_label(row, Rect2(15, 8, 482, 41), districts[district].to_upper(), 32, HEAD, PAPER)
		for local in 3:
			var index := district * 3 + local
			var x := 16 + local * 169
			_label(row, Rect2(x, 60, 158, 25), jobs[index].title, 18, BODY, PAPER)
			job_states.append(_label(row, Rect2(x, 85, 158, 20), "", 11, MONO, Color.WHITE))
