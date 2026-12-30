extends Control

const Patient := preload("res://scripts/patient.gd")
const MINT := Color("50ebcb")
const WHITE := Color("edf6fa")
const MUTED := Color("a5bfcc")
const VIEW := Rect2(32, 118, 592, 338)
const SCREEN := Rect2(656, 118, 592, 370)
const START := Vector2(0.68, 0.0)
const UNITS := ["°", "°", " cm", "%", "%", " dB"]
const LOCALES := ["en", "es"]

var patient := Patient.new()
var language := OptionButton.new()
var profiles := OptionButton.new()
var probes := OptionButton.new()
var scale_bar := Control.new()
var zoom_button: Button
var touches: Dictionary[int, Vector2] = {}
var pinching := false
var beat_time := 0.0
var heart_scale := 1.0
var scan := ShaderMaterial.new()
var point := START
var target := OptionButton.new()
var freeze: Button
var anatomy: Button
var side: Button
var layers: Button
var smooth_image: Button
var flip: Button
var measure: Button
var auto_image: Button
var quarter_turn: Button
var b_mode: Button
var tgc_button: Button
var tgc_panel := Panel.new()
var bands: Array[HSlider] = []
var band_titles: Array[Label] = []
var readout := Label.new()
var marks: Array[Vector2] = []
var hover := Vector2.INF
var orientation := Label.new()
var head: Label
var tail: Label
var guidance := Label.new()
var ruler := Control.new()
var status := Label.new()
var feedback := Label.new()
var sliders: Array[HSlider] = []
var values: Array[Label] = []
var dragging := false


func _ready() -> void:
	_style_console()
	_rect(Rect2(0, 0, 1280, 720), Color("091622"))
	_rect(Rect2(0, 0, 1280, 64), Color("102636"))
	_text("BrainBeam", 32, 10, 30, MINT)
	add_child(profiles)
	profiles.position = Vector2(227, 10)
	profiles.size = Vector2(328, 42)
	for title in Patient.PROFILES:
		profiles.add_item(title)
	profiles.selected = patient.profile
	profiles.item_selected.connect(_change_patient)
	add_child(probes)
	probes.position = Vector2(570, 10)
	probes.size = Vector2(292, 42)
	probes.tooltip_text = "Select a transducer. Phased array starts the simulated heart exercise."
	for title in Patient.PROBES:
		probes.add_item(title)
	probes.item_selected.connect(_change_probe)
	_text("Simulation only\nNot for clinical use", 878, 10, 14, MUTED)
	add_child(language)
	language.position = Vector2(1018, 11)
	language.size = Vector2(120, 40)
	language.tooltip_text = "Language"
	language.add_item("English")
	language.add_item("Español")
	language.selected = 1 if TranslationServer.get_locale().begins_with("es") else 0
	language.item_selected.connect(_change_language)
	_button("Reset", 1148, 11, 100).pressed.connect(_reset)
	_text("01    Patient", 32, 80, 18)
	zoom_button = _button("100%", 180, 72, 110)
	zoom_button.tooltip_text = "Reset camera angle and zoom"
	zoom_button.pressed.connect(func(): _side_view(side.button_pressed))
	_text("02    Scan", 656, 80, 18)
	_label(status, 1154, 81, 15, MINT)
	_patient_view()
	_scan_view()
	anatomy = _toggle("Anatomy + beam", 302, 72, 182, "Reveal the organs and the current scan plane.")
	anatomy.toggled.connect(_toggle_anatomy)
	side = _toggle("Beam view", 494, 72, 130, "Follow the scan plane in close-up as the probe turns.")
	side.toggled.connect(_side_view)
	layers = _toggle("Layers", 915, 72, 106, "Show the tissue types sampled by the beam.")
	layers.toggled.connect(_layer_view)
	b_mode = _toggle("B-mode", 799, 72, 106, "Return to the grayscale image.")
	b_mode.pressed.connect(func():
		layers.button_pressed = false
		b_mode.button_pressed = true
	)
	measure = _toggle("Measure", 1031, 72, 114, "Freeze, then click two points inside the sector.")
	measure.toggled.connect(_measure_mode)
	_toggle_anatomy(false)
	_label(guidance, 32, 521, 16, MUTED)
	_side_view(false)
	_label(readout, 656, 509, 16, MINT)
	_rect(Rect2(20, 550, 616, 158), Color("102636"))
	_rect(Rect2(644, 550, 616, 158), Color("102636"))
	_text("Find", 36, 568, 16, MUTED)
	add_child(target)
	target.position = Vector2(103, 559)
	target.size = Vector2(179, 40)
	for organ in Patient.NAMES:
		target.add_item(organ)
	target.selected = 4
	target.item_selected.connect(func(_index): _refresh())
	_button("Show position", 292, 559, 166).pressed.connect(_locate)
	quarter_turn = _button("Rotate 90°", 468, 559, 150)
	quarter_turn.pressed.connect(_quarter_turn)
	_label(feedback, 36, 612, 16, MINT)
	_slider("Rotate", 36, 647, 0, 360, 0, "Turn the image plane around the vertical axis.")
	_slider("Tilt", 338, 647, -35, 35, 0, "Steer the beam without sliding the probe.")
	_slider("Depth", 662, 553, 3, 22, 12, "Set the displayed range in simulated centimeters.")
	_slider("Gain", 966, 553, 0, 100, 50, "Adjust overall B-mode brightness.")
	_slider("Focus", 662, 604, 0, 100, 50, "Emphasize contrast at a fraction of the displayed depth.")
	_slider("Dyn. range", 966, 604, 35, 95, 60, "A smaller range increases B-mode contrast.")
	smooth_image = _toggle("Smooth", 662, 659, 100, "Reduce synthetic speckle.")
	flip = _toggle("L / R", 770, 659, 78, "Mirror the sector and its marker horizontally.")
	smooth_image.toggled.connect(func(_enabled): _refresh())
	flip.toggled.connect(func(_enabled): _refresh())
	tgc_button = _toggle("TGC", 856, 659, 74, "Adjust brightness independently at eight depths.")
	_tgc_controls()
	auto_image = _button("Auto", 938, 659, 82)
	auto_image.tooltip_text = "Normalize gain and contrast, smooth speckle and focus at target depth."
	auto_image.pressed.connect(_auto_image)
	freeze = _button("Freeze   [Space]", 1028, 659, 214)
	freeze.toggle_mode = true
	freeze.toggled.connect(_set_frozen)
	_shortcut_overlay()
	_change_language(language.selected)


func _change_language(index: int) -> void:
	TranslationServer.set_locale(LOCALES[index])
	for i in band_titles.size():
		band_titles[i].text = tr("Depth %d%%") % roundi(100.0 * i / 7)
	_refresh()


func _shortcut_overlay() -> void:
	var overlay := _rect(Rect2(VIEW.position.x, VIEW.end.y, VIEW.size.x, 58), Color("102733"))
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shortcut(overlay, 8, 6, "Left drag", "Move probe")
	_shortcut(overlay, 8, 32, "Right drag", "Orbit camera")
	_shortcut(overlay, 213, 6, "Q / E", "Rotate probe")
	_shortcut(overlay, 213, 32, "Space", "Freeze / resume")
	_shortcut(overlay, 432, 6, "R", "Reset view")
	_shortcut(overlay, 432, 32, "Wheel / pinch", "Zoom")


func _shortcut(overlay: Control, x: int, y: int, keys: String, action: String) -> void:
	var pair := HBoxContainer.new()
	overlay.add_child(pair)
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.position = Vector2(x, y)
	pair.add_theme_constant_override("separation", 6)
	var keycap := _text(keys, 0, 0, 14, MINT)
	var style := _box(Color("203f54"))
	style.content_margin_left = 6
	style.content_margin_right = 6
	keycap.add_theme_stylebox_override("normal", style)
	keycap.reparent(pair)
	_text(action, 0, 0, 14).reparent(pair)


func _process(delta: float) -> void:
	if freeze.button_pressed:
		return
	beat_time = fmod(beat_time + delta, 0.8)
	heart_scale = 0.92 + 0.08 * cos(TAU * beat_time / 0.8)
	patient.organs.get_child(Patient.HEART).scale = Patient.RADII[Patient.HEART] * heart_scale
	patient.section.set_shader_parameter("heart_scale", heart_scale)
	scan.set_shader_parameter("heart_scale", heart_scale)
	if hover != Vector2.INF:
		_show_sample(hover)


func _change_probe(index: int) -> void:
	patient.select_probe(index as Patient.Probe)
	freeze.button_pressed = false
	tgc_button.button_pressed = false
	if index == Patient.Probe.PHASED:
		target.selected = Patient.HEART
		_locate()
	else:
		_refresh()


func _change_patient(index: int) -> void:
	var viewport := patient.get_parent()
	viewport.remove_child(patient)
	patient.free()
	patient = Patient.new(index as Patient.Profile)
	viewport.add_child(patient)
	if probes.selected != patient.probe_type:
		patient.select_probe(probes.selected as Patient.Probe)
	_reset()
	_toggle_anatomy(false)


func _patient_view() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW.size)
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.own_world_3d = true
	add_child(viewport)
	viewport.add_child(patient)
	var image := TextureRect.new()
	add_child(image)
	image.texture = viewport.get_texture()
	image.position = VIEW.position
	image.size = VIEW.size
	image.gui_input.connect(_handle_probe)
	head = _text("HEAD", 46, 130, 14, MUTED)
	tail = _text("TAIL", 570, 130, 14, MUTED)
	_label(orientation, 263, 130, 14, WHITE)
	add_child(scale_bar)
	scale_bar.position = VIEW.position + Vector2(18, 319)
	scale_bar.draw.connect(func():
		var end := VIEW.size.x * 10.0 / (patient.camera.size * patient.cm_per_unit)
		scale_bar.draw_rect(Rect2(-8, -12, end + 76, 24), Color("091622cc"))
		scale_bar.draw_line(Vector2.ZERO, Vector2(end, 0), WHITE, 2)
		for x in [0.0, end]:
			scale_bar.draw_line(Vector2(x, -5), Vector2(x, 5), WHITE, 2)
		scale_bar.draw_string(ThemeDB.fallback_font, Vector2(end + 10, 5), "10 cm", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WHITE)
	)


func _scan_view() -> void:
	scan.shader = preload("res://scripts/scan.gdshader")
	Patient.configure_section(scan)
	var image := _rect(SCREEN, WHITE)
	image.material = scan
	image.gui_input.connect(_inspect)
	image.mouse_exited.connect(func(): _show_sample(Vector2.INF))
	image.mouse_default_cursor_shape = Control.CURSOR_CROSS
	add_child(ruler)
	ruler.position = SCREEN.position
	ruler.draw.connect(func():
		var depth := int(sliders[2].value)
		var marker_offset: float = 27 + 285 * Patient.NEAR_RADII[patient.probe_type]
		if patient.probe_type == Patient.Probe.LINEAR:
			marker_offset = 12.0 + SCREEN.size.y * 0.43 * Patient.WIDTH_CM[patient.probe_type] / depth
		ruler.draw_circle(Vector2(296 + (marker_offset if flip.button_pressed else -marker_offset), 22), 6, MINT)
		var tip := tr("Tip %s cm") % _decimal("%.1f" % Patient.WIDTH_CM[patient.probe_type])
		ruler.draw_string(ThemeDB.fallback_font, Vector2(14, 25), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
		var focus_y := SCREEN.size.y * (0.06 + 0.86 * sliders[4].value / 100)
		if not layers.button_pressed:
			ruler.draw_line(Vector2(529, focus_y), Vector2(544, focus_y), MINT, 4)
		for cm in range(0, depth + 1, 2):
			var y := SCREEN.size.y * (0.06 + 0.86 * cm / depth)
			ruler.draw_line(Vector2(548, y), Vector2(558, y), MUTED)
			ruler.draw_string(ThemeDB.fallback_font, Vector2(563, y + 5), str(cm), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
		if hover != Vector2.INF:
			ruler.draw_circle(hover, 6, WHITE, false, 2)
		for mark in marks:
			ruler.draw_line(mark - Vector2(7, 0), mark + Vector2(7, 0), MINT, 2)
			ruler.draw_line(mark - Vector2(0, 7), mark + Vector2(0, 7), MINT, 2)
		if marks.size() == 2:
			ruler.draw_dashed_line(marks[0], marks[1], MINT, 2)
	)
	_text("cm", 1214, 462, 14, MUTED)


func _handle_probe(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch_patient(event)
		return
	if event is InputEventMagnifyGesture:
		_zoom(event.factor, event.position)
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var direction := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		var amount := minf(event.factor, 1.0) if event.factor > 0 else 1.0
		_zoom(pow(1.16, direction * amount), event.position)
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		patient.orbit_camera(event.relative)
		_update_orientation()
		return
	if freeze.button_pressed or side.button_pressed:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
	elif not event is InputEventMouseMotion:
		return
	if dragging:
		_place_probe(event.position)


func _place_probe(pixel: Vector2) -> void:
	var hit := patient.pick(pixel)
	if hit == Vector2.INF:
		feedback.text = "Outside the scan area. Move closer to the torso."
		return
	point = hit
	_refresh()


func _zoom(factor: float, pixel: Vector2) -> void:
	patient.zoom_camera(factor, pixel)
	_update_orientation()
	get_viewport().set_input_as_handled()


func _touch_patient(event: InputEvent) -> void:
	var can_place := not freeze.button_pressed and not side.button_pressed
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
			pinching = pinching or touches.size() > 1
		else:
			# A tap places on release so the first finger of a pinch cannot move the probe.
			if touches.has(event.index) and not pinching and not event.canceled and can_place:
				_place_probe(event.position)
			touches.erase(event.index)
			if touches.is_empty():
				pinching = false
	elif event is InputEventScreenDrag and touches.has(event.index):
		var previous := touches[event.index]
		touches[event.index] = event.position
		if touches.size() == 2:
			var ids := touches.keys()
			var other := touches[ids[1] if ids[0] == event.index else ids[0]]
			var distance := previous.distance_to(other)
			if distance > 1.0:
				_zoom(event.position.distance_to(other) / distance, (event.position + other) * 0.5)
		elif not pinching and can_place:
			_place_probe(event.position)


func _toggle_anatomy(enabled: bool) -> void:
	if not enabled:
		side.button_pressed = false
	patient.show_anatomy(enabled)
	anatomy.text = "Hide anatomy" if enabled else "Anatomy + beam"
	patient.cursor.visible = enabled and hover != Vector2.INF


func _update_orientation() -> void:
	zoom_button.text = "%d%%" % roundi(patient.zoom * 100)
	var aligned := not side.button_pressed and patient.orbit.is_zero_approx() and is_equal_approx(patient.zoom, 1.0)
	head.visible = aligned
	tail.visible = aligned
	orientation.visible = aligned
	scale_bar.visible = not side.button_pressed
	scale_bar.queue_redraw()


func _side_view(enabled: bool) -> void:
	touches.clear()
	pinching = false
	patient.side_view(enabled)
	_update_orientation()
	orientation.text = "Patient left"
	guidance.text = "Switch to the top view to reposition the probe." if enabled else "Drag on the torso. The teal dot marks the probe's left edge."
	if enabled:
		anatomy.button_pressed = true
		patient.update_beam(sliders[2].value / patient.cm_per_unit, freeze.button_pressed)
	side.text = "Top view" if enabled else "Beam view"
	dragging = false


func _layer_view(enabled: bool) -> void:
	if enabled:
		anatomy.button_pressed = true
		tgc_button.button_pressed = false
	_refresh()


func _measure_mode(enabled: bool) -> void:
	marks.clear()
	if enabled:
		freeze.button_pressed = true
	_show_sample(Vector2.INF)


func _sample(pixel: Vector2) -> Vector3:
	# Invert the projection used by scan.gdshader, including the curved near edge.
	var kind := patient.probe_type
	var near_radius: float = Patient.NEAR_RADII[kind]
	var plane := Vector2((pixel.x - SCREEN.size.x / 2.0) / SCREEN.size.y, pixel.y / SCREEN.size.y - 0.06 + near_radius)
	if flip.button_pressed:
		plane.x = -plane.x
	var depth := sliders[2].value / patient.cm_per_unit
	if kind == Patient.Probe.LINEAR:
		if plane.y < 0 or plane.y > 0.86 or absf(plane.x) >= 0.43 * Patient.WIDTH_CM[kind] / sliders[2].value:
			return Vector3.INF
		return patient.contact + (patient.beam * plane.y + patient.lateral * plane.x) * depth / 0.86
	var fraction := (plane.length() - near_radius) / 0.86
	if fraction < 0 or fraction > 1 or absf(plane.x) >= plane.y * Patient.APERTURES[kind]:
		return Vector3.INF
	var ray := (patient.beam * plane.y + patient.lateral * plane.x).normalized()
	return patient.contact + ray * fraction * depth


func _describe(point_3d: Vector3) -> String:
	var wall := (point_3d / Patient.BODY).length()
	if wall > 1.0:
		return tr("Beyond body")
	for i in Patient.NAMES.size():
		var d: float = ((point_3d - Patient.CENTERS[i]) / Patient.RADII[i]).length()
		if i == Patient.HEART:
			d /= heart_scale
		if d > 1.0:
			continue
		var name_text := tr(Patient.NAMES[i])
		if d > 0.92:
			return tr("%s / boundary") % name_text
		if i == Patient.HEART:
			return tr("Heart / cavity") if d < 0.68 else tr("Heart / muscle")
		if i == 1 or i == 2:
			if d < 0.43:
				return tr("%s / sinus") % name_text
			return (tr("%s / medulla") if d < 0.72 else tr("%s / cortex")) % name_text
		return tr("Bladder / fluid") if i == 4 else name_text
	if wall > 0.97:
		return tr("Skin")
	if wall > 0.90:
		return tr("Fat")
	if wall > 0.82:
		return tr("Muscle")
	return tr("Soft tissue")


func _decimal(number: String) -> String:
	return number.replace(".", ",") if TranslationServer.get_locale() == "es" else number


func _inspect(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_show_sample(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if measure.button_pressed and _sample(event.position) != Vector3.INF:
			if marks.size() == 2:
				marks.clear()
			marks.append(event.position)
		_show_sample(event.position)


func _show_sample(pixel: Vector2) -> void:
	var sample := Vector3.INF if pixel == Vector2.INF else _sample(pixel)
	hover = pixel if sample != Vector3.INF else Vector2.INF
	patient.cursor.visible = anatomy.button_pressed and sample != Vector3.INF
	if sample != Vector3.INF:
		patient.cursor.position = sample
	if marks.size() == 2:
		var length_cm := _sample(marks[0]).distance_to(_sample(marks[1])) * patient.cm_per_unit
		readout.text = tr("Distance: %s cm   /   Click to start a new measurement.") % _decimal("%.2f" % length_cm)
	elif measure.button_pressed:
		readout.text = "Click the second point." if marks.size() == 1 else "Click two points in the frozen sector."
	elif sample != Vector3.INF:
		var distance := sample.distance_to(patient.contact)
		if patient.probe_type == Patient.Probe.LINEAR:
			distance = (sample - patient.contact).dot(patient.beam)
		readout.text = tr("%s    /    %s cm deep") % [_describe(sample), _decimal("%.2f" % (distance * patient.cm_per_unit))]
	elif layers.button_pressed:
		readout.text = "Peach: skin   /   Gold: fat   /   Red: muscle   /   Hover for organ layers"
	else:
		readout.text = "Hover to identify tissue. Use Layers for a color map."
	ruler.queue_redraw()


func _quarter_turn() -> void:
	if not freeze.button_pressed:
		sliders[0].value = fmod(sliders[0].value + 90, 360)


func _tgc_controls() -> void:
	add_child(tgc_panel)
	tgc_panel.position = VIEW.position
	tgc_panel.size = VIEW.size
	tgc_panel.add_theme_stylebox_override("panel", _box(Color("142e42")))
	tgc_panel.visible = false
	tgc_button.toggled.connect(func(enabled): tgc_panel.visible = enabled)
	var heading := Label.new()
	tgc_panel.add_child(heading)
	heading.position = Vector2(24, 15)
	heading.text = "Time gain compensation   /   Near to far"
	var close := _button("Done", 0, 0, 88)
	close.reparent(tgc_panel)
	close.position = Vector2(480, 8)
	close.pressed.connect(func(): tgc_button.button_pressed = false)
	for i in 8:
		var title := Label.new()
		tgc_panel.add_child(title)
		title.position = Vector2(24, 58 + i * 35)
		band_titles.append(title)
		var band := HSlider.new()
		tgc_panel.add_child(band)
		bands.append(band)
		band.position = Vector2(155, 58 + i * 35)
		band.size = Vector2(398, 25)
		band.min_value = -80
		band.max_value = 80
		band.tick_count = 3
		band.value_changed.connect(func(_v): _refresh())


func _auto_image() -> void:
	for band in bands:
		band.set_value_no_signal(0)
	sliders[3].set_value_no_signal(50)
	sliders[5].set_value_no_signal(60)
	var offset: Vector3 = Patient.CENTERS[target.selected] - patient.contact
	var focus_depth := offset.dot(patient.beam) * patient.cm_per_unit
	sliders[4].set_value_no_signal(100 * focus_depth / sliders[2].value)
	smooth_image.button_pressed = true
	_refresh()


func _locate() -> void:
	var center: Vector3 = Patient.CENTERS[target.selected]
	point = Vector2(center.x, center.z)
	_reset_controls()


func _reset() -> void:
	point = START
	var cardiac := patient.probe_type == Patient.Probe.PHASED
	target.selected = Patient.HEART if cardiac else 4
	if cardiac:
		var center: Vector3 = Patient.CENTERS[Patient.HEART]
		point = Vector2(center.x, center.z)
	anatomy.button_pressed = false
	side.button_pressed = false
	_side_view(false)
	layers.button_pressed = false
	_reset_controls()


func _reset_controls() -> void:
	freeze.button_pressed = false
	tgc_button.button_pressed = false
	flip.button_pressed = false
	smooth_image.button_pressed = false
	for band in bands:
		band.set_value_no_signal(0)
	var defaults := [0, 0, Patient.INITIAL_DEPTH[patient.profile], 50, 50, 60]
	for i in sliders.size():
		sliders[i].set_value_no_signal(defaults[i])
	ruler.queue_redraw()
	_refresh()


func _set_frozen(enabled: bool) -> void:
	dragging = false
	freeze.text = "Resume   [Space]" if enabled else "Freeze   [Space]"
	if not enabled:
		measure.button_pressed = false
	else:
		tgc_button.button_pressed = false
	_refresh()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	match event.keycode:
		KEY_Q, KEY_E:
			if not freeze.button_pressed:
				var step := -5 if event.keycode == KEY_Q else 5
				sliders[0].value = fposmod(sliders[0].value + step, 360.0)
		KEY_R:
			if not event.echo:
				_side_view(side.button_pressed)
		KEY_SPACE:
			if not event.echo:
				freeze.button_pressed = not freeze.button_pressed
		_:
			return
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	var depth := sliders[2].value / patient.cm_per_unit
	var kind := patient.probe_type
	scan.set_shader_parameter("linear_array", kind == Patient.Probe.LINEAR)
	scan.set_shader_parameter("linear_width", Patient.WIDTH_CM[kind] / patient.cm_per_unit)
	scan.set_shader_parameter("near_radius", Patient.NEAR_RADII[kind])
	scan.set_shader_parameter("aperture", Patient.APERTURES[kind])
	patient.place(point, deg_to_rad(sliders[0].value), deg_to_rad(sliders[1].value))
	patient.update_beam(depth, freeze.button_pressed)
	var locked := freeze.button_pressed or layers.button_pressed
	b_mode.button_pressed = not layers.button_pressed
	quarter_turn.disabled = freeze.button_pressed
	auto_image.disabled = locked
	for i in sliders.size():
		sliders[i].editable = not freeze.button_pressed and (i < 3 or not layers.button_pressed)
		sliders[i].modulate.a = 1.0 if sliders[i].editable else 0.4
	smooth_image.disabled = locked
	tgc_button.disabled = locked
	flip.disabled = freeze.button_pressed
	var compensation := PackedFloat32Array()
	for band in bands:
		compensation.append(1.0 + band.value / 100.0)
	scan.set_shader_parameter("tgc", compensation)
	scan.set_shader_parameter("focus", sliders[4].value / 100.0)
	scan.set_shader_parameter("dynamic_range", sliders[5].value)
	scan.set_shader_parameter("smooth_image", smooth_image.button_pressed)
	scan.set_shader_parameter("flip", flip.button_pressed)
	scan.set_shader_parameter("layers", layers.button_pressed)
	scan.set_shader_parameter("contact", patient.contact)
	scan.set_shader_parameter("lateral", patient.lateral)
	scan.set_shader_parameter("beam", patient.beam)
	scan.set_shader_parameter("depth", depth)
	scan.set_shader_parameter("gain", sliders[3].value / 50.0)
	status.text = "FROZEN" if freeze.button_pressed else "LIVE"
	for i in sliders.size():
		values[i].text = str(int(sliders[i].value)) + UNITS[i]
	_show_sample(hover)
	var offset: Vector3 = Patient.CENTERS[target.selected] - patient.contact
	var distance := offset.dot(patient.beam)
	var error := (offset - distance * patient.beam).length() * patient.cm_per_unit
	if distance < 0 or error > 0.1 * patient.cm_per_unit:
		feedback.text = tr("Move or tilt the probe. Center line is %s cm off target.") % _decimal("%.1f" % error)
	elif distance > depth:
		feedback.text = "Aligned. Increase depth to include the target center."
	elif sliders[3].value < 15:
		feedback.text = "Aligned. Raise gain to see the echoes."
	else:
		feedback.text = tr("%s centered. Rotate to compare sections.") % tr(Patient.NAMES[target.selected])


func _slider(title: String, x: int, y: int, low: int, high: int, initial: int, hint: String) -> void:
	_text(title, x, y, 16, MUTED)
	values.append(_text("", x + 208, y, 16, WHITE))
	var slider := HSlider.new()
	add_child(slider)
	sliders.append(slider)
	slider.position = Vector2(x, y + 23)
	slider.size = Vector2(274, 24)
	slider.tooltip_text = hint
	slider.min_value = low
	slider.max_value = high
	slider.value = initial
	slider.value_changed.connect(func(_value): _refresh())


func _rect(bounds: Rect2, tint: Color) -> ColorRect:
	var panel := ColorRect.new()
	add_child(panel)
	panel.position = bounds.position
	panel.size = bounds.size
	panel.color = tint
	return panel


func _box(tint: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tint
	box.set_corner_radius_all(8)
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box


func _style_console() -> void:
	theme = Theme.new()
	theme.default_font_size = 16
	for kind in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", kind, _box(Color("203f54")))
		theme.set_stylebox("hover", kind, _box(Color("316077")))
		theme.set_stylebox("pressed", kind, _box(Color("117568")))
		theme.set_stylebox("hover_pressed", kind, _box(Color("168476")))
		theme.set_stylebox("disabled", kind, _box(Color("172f40")))
		theme.set_color("font_color", kind, WHITE)
		theme.set_color("font_pressed_color", kind, WHITE)
	var track := _box(Color("315066"))
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", _box(Color("32bca9")))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box(MINT))


func _toggle(title: String, x: int, y: int, width: int, hint: String) -> Button:
	var button := _button(title, x, y, width)
	button.toggle_mode = true
	button.tooltip_text = hint
	return button


func _button(title: String, x: int, y: int, width: int) -> Button:
	var button := Button.new()
	add_child(button)
	button.text = title
	button.position = Vector2(x, y)
	button.size = Vector2(width, 40)
	return button


func _text(title: String, x: int, y: int, font_size: int, tint := WHITE) -> Label:
	var label := Label.new()
	label.text = title
	_label(label, x, y, font_size, tint)
	return label


func _label(label: Label, x: int, y: int, font_size: int, tint: Color) -> void:
	add_child(label)
	label.position = Vector2(x, y)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
