extends Control

const Patient := preload("res://scripts/patient.gd")
const TargetPicker := preload("res://scripts/target_picker.gd")
const MINT := Color("50ebcb")
const WHITE := Color("edf6fa")
const MUTED := Color("a5bfcc")
const AMBER := Color("ffd18c")
const VIEW := Rect2(32, 118, 592, 338)
const SCREEN := Rect2(656, 118, 592, 370)
const UNITS := ["°", "°", " cm", "%", "%", " dB"]
const LOCALES := ["en", "es"]
const MOTION_INTERVAL := 1.0 / 30.0

@onready var patient: Patient = $Exam/Patient
@onready var exam_view := SubViewport.new()
@onready var scan_view := SubViewport.new()
@onready var scan := patient.scan
var touches: Dictionary[int, Vector2] = {}
var pinching := false
var point: Vector2
var bands: Array[HSlider] = []
var band_titles: Array[Label] = []
var marks: Array[Vector2] = []
var hover := Vector2.INF
var dragging := false
var outside_scan := false
var motion_elapsed := 0.0


@onready var language: OptionButton = $Language
@onready var profiles: OptionButton = $Profiles
@onready var probes: OptionButton = $Probes
@onready var scale_bar: Control = $ScaleBar
@onready var zoom_button: Button = $ZoomButton
@onready var target: TargetPicker = $Target
@onready var freeze: Button = $Freeze
@onready var anatomy: Button = $Anatomy
@onready var isolate: Button = $Isolate
@onready var side: Button = $Side
@onready var layers: Button = $Layers
@onready var smooth_image: Button = $SmoothImage
@onready var flip: Button = $Flip
@onready var measure: Button = $Measure
@onready var auto_image: Button = $AutoImage
@onready var quarter_turn: Button = $QuarterTurn
@onready var b_mode: Button = $BMode
@onready var tgc_button: Button = $TgcButton
@onready var tgc_panel: Panel = $TgcPanel
@onready var readout: Label = $Readout
@onready var orientation: Label = $Orientation
@onready var head: Label = $Head
@onready var tail: Label = $Tail
@onready var guidance: Label = $Guidance
@onready var ruler: Control = $Ruler
@onready var status: Label = $Status
@onready var feedback: Label = $Feedback
@onready var sliders: Array[HSlider] = [$RotateSlider, $TiltSlider, $DepthSlider, $GainSlider, $FocusSlider, $RangeSlider]
@onready var values: Array[Label] = [$RotateValue, $TiltValue, $DepthValue, $GainValue, $FocusValue, $RangeValue]


func _ready() -> void:
	_patient_view()
	patient.select_profile(profiles.selected as Patient.Profile)
	patient.select_probe(probes.selected as Patient.Probe)
	point = patient.start
	target.set_palette(patient.palette)
	$Reset.pressed.connect(_reset)
	$Credits.pressed.connect(func(): $CreditsDialog.popup_centered())
	$CreditsDialog/Sources/Header/Close.pressed.connect($CreditsDialog.hide)
	profiles.item_selected.connect(_change_patient)
	probes.item_selected.connect(_change_probe)
	language.selected = 1 if TranslationServer.get_locale().begins_with("es") else 0
	language.item_selected.connect(_change_language)
	zoom_button.pressed.connect(func(): _side_view(side.button_pressed))
	_scan_view()
	anatomy.toggled.connect(_toggle_anatomy)
	isolate.toggled.connect(func(_enabled): _update_isolation())
	side.toggled.connect(_side_view)
	layers.toggled.connect(_layer_view)
	b_mode.pressed.connect(func():
		layers.button_pressed = false
		b_mode.button_pressed = true
	)
	measure.toggled.connect(_measure_mode)
	_toggle_anatomy(false)
	_side_view(false)
	target.item_selected.connect(func(_index):
		_update_isolation()
		outside_scan = false
		_update_feedback()
	)
	$ShowPosition.pressed.connect(_locate)
	quarter_turn.pressed.connect(_quarter_turn)
	smooth_image.toggled.connect(func(_enabled): _refresh(false))
	flip.toggled.connect(func(_enabled): _refresh(false))
	auto_image.pressed.connect(_auto_image)
	freeze.icon = freeze.get_theme_icon("pause", "Button")
	freeze.toggled.connect(_set_frozen)
	for i in sliders.size():
		sliders[i].value_changed.connect(func(_value): _refresh(i < 3))
	tgc_button.toggled.connect(func(enabled):
		tgc_panel.visible = enabled
		_redraw_patient()
	)
	$TgcPanel/Done.pressed.connect(func(): tgc_button.button_pressed = false)
	for i in 8:
		band_titles.append(tgc_panel.get_node("Title%d" % i))
		var band: HSlider = tgc_panel.get_node("Band%d" % i)
		bands.append(band)
		band.value_changed.connect(func(_value): _refresh(false))
	_change_language(language.selected)


func _change_language(index: int) -> void:
	TranslationServer.set_locale(LOCALES[index])
	for i in band_titles.size():
		band_titles[i].text = tr("Depth %d%%") % roundi(100.0 * i / 7)
	_refresh()


func _process(delta: float) -> void:
	if freeze.button_pressed:
		return
	# Keep motion independent of high-refresh screens; input still redraws immediately.
	motion_elapsed += delta
	if motion_elapsed < MOTION_INTERVAL:
		return
	var elapsed := motion_elapsed - fmod(motion_elapsed, MOTION_INTERVAL)
	motion_elapsed -= elapsed
	patient.advance_motion(elapsed)
	scan_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if anatomy.button_pressed:
		_redraw_patient()
	if not outside_scan:
		_update_feedback()
	if hover != Vector2.INF:
		_update_readout(_sample(hover))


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
	motion_elapsed = 0.0
	patient.select_profile(index as Patient.Profile)
	target.set_palette(patient.palette)
	_reset()


func _patient_view() -> void:
	exam_view.size = Vector2i(VIEW.size)
	exam_view.msaa_3d = Viewport.MSAA_2X
	exam_view.mesh_lod_threshold = 1.5
	exam_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	exam_view.own_world_3d = true
	exam_view.gui_disable_input = true
	add_child(exam_view)
	# Keep the exam in the editor's 3D world until the console needs its own render target.
	$Exam.reparent(exam_view, false)
	var image: TextureRect = $PatientImage
	image.texture = exam_view.get_texture()
	image.gui_input.connect(_handle_probe)
	scale_bar.draw.connect(func():
		var end := VIEW.size.x * 10.0 / (patient.camera.size * Patient.CM_PER_UNIT)
		scale_bar.draw_rect(Rect2(-8, -12, end + 76, 24), Color("091622cc"))
		scale_bar.draw_line(Vector2.ZERO, Vector2(end, 0), WHITE, 2)
		for x in [0.0, end]:
			scale_bar.draw_line(Vector2(x, -5), Vector2(x, 5), WHITE, 2)
		scale_bar.draw_string(ThemeDB.fallback_font, Vector2(end + 10, 5), "10 cm", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WHITE)
	)


func _scan_view() -> void:
	# Keep scan resolution independent of browser pixel density and cache frozen slices.
	scan_view.size = Vector2i(SCREEN.size)
	scan_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	scan_view.disable_3d = true
	scan_view.gui_disable_input = true
	add_child(scan_view)
	var sector := ColorRect.new()
	sector.size = SCREEN.size
	sector.material = scan
	scan_view.add_child(sector)
	var image: TextureRect = $ScanImage
	image.texture = scan_view.get_texture()
	image.gui_input.connect(_inspect)
	image.mouse_exited.connect(func(): _show_sample(Vector2.INF))
	image.mouse_default_cursor_shape = Control.CURSOR_CROSS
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
		outside_scan = true
		feedback.text = "Outside the scan area. Move closer to the torso."
		feedback.modulate = AMBER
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
		isolate.button_pressed = false
	isolate.visible = enabled
	patient.show_anatomy(enabled)
	anatomy.text = "Hide anatomy" if enabled else "Anatomy + beam"
	patient.cursor.visible = enabled and hover != Vector2.INF
	_redraw_patient()


func _redraw_patient() -> void:
	if not tgc_panel.visible:
		exam_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_isolation() -> void:
	patient.isolate_target(target.selected if isolate.button_pressed else -1)
	isolate.text = "Show all" if isolate.button_pressed else "Isolate target"
	_redraw_patient()


func _update_orientation() -> void:
	_redraw_patient()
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
		patient.update_beam(sliders[2].value / Patient.CM_PER_UNIT, freeze.button_pressed)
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
	var depth := sliders[2].value / Patient.CM_PER_UNIT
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
	var wall := patient.field_distance(Patient.WALL, point_3d)
	if wall > 1.0:
		return tr("Beyond body")
	for i in Patient.names.size():
		var d := patient.field_distance(i, point_3d)
		if d > 1.0:
			continue
		var name_text := tr(Patient.names[i])
		var organ := patient.parts[i].name
		if organ in [&"Stomach", &"Duodenum", &"SmallIntestine", &"Cecum", &"Colon", &"Esophagus"]:
			if d < 0.52:
				return tr("%s / lumen") % name_text
			if d < 0.58:
				return tr("%s / mucosal surface") % name_text
			if d < 0.73:
				return tr("%s / mucosa") % name_text
			if d < 0.80:
				return tr("%s / submucosa") % name_text
			if d < 0.92:
				return tr("%s / muscularis") % name_text
			return tr("%s / adventitia") % name_text if organ == &"Esophagus" else tr("%s / serosa") % name_text
		if d > 0.92:
			return tr("%s / boundary") % name_text
		if i == Patient.HEART:
			return tr("Heart / cavity") if d < 0.68 else tr("Heart / muscle")
		if i == 1 or i == 2:
			if d < 0.43:
				return tr("%s / sinus") % name_text
			return (tr("%s / medulla") if d < 0.72 else tr("%s / cortex")) % name_text
		if organ in [&"Bladder", &"Gallbladder", &"LeftUreter", &"RightUreter", &"Urethra"]:
			return tr("%s / fluid") % name_text
		if organ in [&"Aorta", &"VenaCava", &"PortalVein"]:
			return tr("%s / lumen") % name_text
		return name_text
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
	if anatomy.button_pressed and freeze.button_pressed:
		_redraw_patient()
	_update_readout(sample)
	ruler.queue_redraw()


func _update_readout(sample: Vector3) -> void:
	var legend := layers.button_pressed and not measure.button_pressed and sample == Vector3.INF
	$Legend.visible = legend
	readout.visible = not legend
	if legend:
		return
	if marks.size() == 2:
		var length_cm := _sample(marks[0]).distance_to(_sample(marks[1])) * Patient.CM_PER_UNIT
		readout.text = tr("Distance: %s cm   /   Click to start a new measurement.") % _decimal("%.2f" % length_cm)
	elif measure.button_pressed:
		readout.text = "Click the second point." if marks.size() == 1 else "Click two points in the frozen sector."
	elif sample != Vector3.INF:
		var distance := sample.distance_to(patient.contact)
		if patient.probe_type == Patient.Probe.LINEAR:
			distance = (sample - patient.contact).dot(patient.beam)
		readout.text = tr("%s    /    %s cm deep") % [_describe(sample), _decimal("%.2f" % (distance * Patient.CM_PER_UNIT))]
	else:
		readout.text = "Point to tissue to see its name and depth."


func _quarter_turn() -> void:
	if not freeze.button_pressed:
		sliders[0].value = fmod(sliders[0].value + 90, 360)


func _auto_image() -> void:
	for band in bands:
		band.set_value_no_signal(0)
	sliders[3].set_value_no_signal(50)
	sliders[5].set_value_no_signal(60)
	var offset: Vector3 = patient.centers[target.selected] - patient.contact
	var focus_depth := offset.dot(patient.beam) * Patient.CM_PER_UNIT
	sliders[4].set_value_no_signal(100 * focus_depth / sliders[2].value)
	smooth_image.set_pressed_no_signal(true)
	_refresh(false)


func _locate() -> void:
	var center: Vector3 = patient.centers[target.selected]
	point = Vector2(center.x, center.z)
	_update_isolation()
	_reset_controls(true)


func _reset() -> void:
	point = patient.start
	var cardiac := patient.probe_type == Patient.Probe.PHASED
	target.selected = Patient.HEART if cardiac else Patient.BLADDER
	if cardiac:
		var center: Vector3 = patient.centers[Patient.HEART]
		point = Vector2(center.x, center.z)
	anatomy.button_pressed = false
	side.button_pressed = false
	_side_view(false)
	layers.button_pressed = false
	_reset_controls()


func _reset_controls(guided := false) -> void:
	freeze.button_pressed = false
	tgc_button.button_pressed = false
	flip.set_pressed_no_signal(false)
	smooth_image.set_pressed_no_signal(false)
	for band in bands:
		band.set_value_no_signal(0)
	var depth: int = Patient.INITIAL_DEPTH[patient.profile]
	if guided:
		patient.place(point, 0, 0)
		var distance := (patient.contact.y - patient.centers[target.selected].y) * Patient.CM_PER_UNIT
		depth = maxi(depth, ceili(distance + 1.0))
	var defaults := [0, 0, depth, 50, 50, 60]
	for i in sliders.size():
		sliders[i].set_value_no_signal(defaults[i])
	_refresh()


func _set_frozen(enabled: bool) -> void:
	dragging = false
	status.theme_type_variation = &"Frozen" if enabled else &"Live"
	status.text = "FROZEN" if enabled else "LIVE"
	freeze.icon = freeze.get_theme_icon("play" if enabled else "pause", "Button")
	freeze.text = "Resume" if enabled else "Freeze"
	if not enabled:
		measure.button_pressed = false
	else:
		tgc_button.button_pressed = false
	_refresh()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if target.menu.visible or $CreditsDialog.visible:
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


func _refresh(update_probe := true) -> void:
	outside_scan = false
	if update_probe:
		patient.place(point, deg_to_rad(sliders[0].value), deg_to_rad(sliders[1].value))
		patient.update_beam(sliders[2].value / Patient.CM_PER_UNIT, freeze.button_pressed)
		_redraw_patient()
	scan_view.render_target_update_mode = SubViewport.UPDATE_ONCE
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
	scan.set_shader_parameter("gain", sliders[3].value / 50.0)
	for i in sliders.size():
		values[i].text = str(int(sliders[i].value)) + UNITS[i]
	_show_sample(hover)
	_update_feedback()


func _update_feedback() -> void:
	var offset: Vector3 = patient.centers[target.selected] - patient.contact
	var distance := offset.dot(patient.beam)
	var error := (offset - distance * patient.beam).length() * Patient.CM_PER_UNIT
	# A one-centimeter tolerance alone would mark a near miss on a ureter as centered.
	var closest := patient.contact + patient.beam * distance
	var aligned := false
	if distance < 0 or error > 1.0 or patient.field_distance(target.selected, closest) > 1.0:
		feedback.text = tr("Move or tilt the probe. Center line is %s cm off target.") % _decimal("%.1f" % error)
	elif distance * Patient.CM_PER_UNIT > sliders[2].value:
		feedback.text = "Aligned. Increase depth to include the target center."
	elif sliders[3].value < 15:
		feedback.text = "Aligned. Raise gain to see the echoes."
	else:
		aligned = true
		feedback.text = tr("%s centered. Rotate to compare sections.") % tr(Patient.names[target.selected])
	feedback.modulate = MINT if aligned else AMBER
