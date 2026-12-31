extends SceneTree

const Patient := preload("res://scripts/patient.gd")
const Main := preload("res://scripts/main.gd")


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	var spanish := TranslationServer.get_locale().begins_with("es")
	var startup: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	if startup == null or not startup.can_instantiate():
		push_error("The configured main scene cannot be loaded.")
		quit(1)
		return
	assert(_verify_authored_scene(startup))
	var sim: Main = startup.instantiate()
	root.add_child(sim)
	# Advance the simulation explicitly so motion checks don't depend on render speed.
	sim.set_process(false)
	await process_frame
	assert(sim.language.selected == int(spanish))
	assert(_verify_language_switch(sim))
	assert(_verify_shortcuts(sim))
	assert(_verify_zoom(sim))
	assert(sim.profiles.item_count == 2 and sim.profiles.selected == Patient.Profile.DOG)
	var home_size := sim.patient.camera.size
	for profile in sim.profiles.item_count:
		sim.profiles.selected = profile
		sim.profiles.item_selected.emit(profile)
		await process_frame
		var patient := sim.patient
		assert(patient.profile == profile and patient.camera.size == home_size)
		assert(patient.model.is_visible_in_tree() and not patient.models[1 - profile].visible)
		assert(_verify_shape(patient))
		assert(_verify_head_support(patient))
		assert(_verify_skin(patient))
		assert(not patient.organs.visible and not sim.freeze.button_pressed)
		assert(patient.pick(Vector2.ZERO) == Vector2.INF)
		assert(sim.target.choices.size() == patient.parts.size() and sim.target.choices.size() == Patient.WALL)
		for i in sim.target.choices.size():
			sim.target.choices[i].pressed.emit()
			assert(sim.target.selected == i and sim.target.text == Patient.names[i])
			sim._locate()
			var center: Vector3 = patient.centers[i]
			var offset := center - patient.contact
			assert(offset.normalized().is_equal_approx(patient.beam))
			assert(offset.length() < sim.scan.get_shader_parameter("depth"))
			assert(absf(patient.field_distance(Patient.WALL, patient.contact) - 1.0) < 0.03)
			var pixel := patient.camera.unproject_position(patient.contact)
			assert(patient.pick(pixel).distance_to(sim.point) < 0.002)
			assert(sim.feedback.text.contains("centered"))
			assert(i in patient.candidates.slice(0, patient.candidate_count))
			var fraction: float = offset.length() / sim.scan.get_shader_parameter("depth")
			var pixel_center := Main.SCREEN.size * Vector2(0.5, 0.06 + 0.86 * fraction)
			sim.layers.button_pressed = true
			sim._show_sample(pixel_center)
			assert(patient.cursor.visible and patient.cursor.position.distance_to(center) < 0.001)
			assert(sim.readout.text.begins_with(Patient.names[i]), "%s: %s" % [Patient.names[i], sim.readout.text])
			assert(patient.fan.visible and not sim.sliders[3].editable)
			sim.layers.button_pressed = false
		sim.side.button_pressed = true
		sim.sliders[0].value = 90
		sim.sliders[1].value = 20
		assert(patient.lateral.is_equal_approx(Vector3.FORWARD))
		assert(not patient.beam.is_equal_approx(Vector3.DOWN))
		assert(patient.camera.basis.z.is_equal_approx(patient.fan.basis.z))
		assert((patient.fan.transform * Vector3(0, 0.5, 0)).is_equal_approx(patient.contact))
		sim.side.button_pressed = false
		var left := sim._sample(Vector2(222, 175))
		sim.flip.button_pressed = true
		assert(left.is_equal_approx(sim._sample(Vector2(370, 175))))
		sim.bands[4].value = 40
		assert(is_equal_approx(sim.scan.get_shader_parameter("tgc")[4], 1.4))
		sim.measure.button_pressed = true
		var mark := InputEventMouseButton.new()
		mark.pressed = true
		mark.button_index = MOUSE_BUTTON_LEFT
		for y in [0.0, 0.25, 0.75]:
			mark.position = Main.SCREEN.size * Vector2(0.5, 0.06 + 0.86 * y) if y > 0 else Vector2.ZERO
			sim._inspect(mark)
		assert(sim.marks.size() == 2 and sim.freeze.button_pressed)
		assert(sim.readout.text.contains("%.2f cm" % (sim.sliders[2].value / 2)))
		sim.freeze.button_pressed = false
		assert(sim.marks.is_empty() and not sim.measure.button_pressed)
		var contact := patient.contact
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = Main.VIEW.size / 2
		sim.freeze.button_pressed = true
		sim._handle_probe(click)
		assert(patient.contact == contact)
		sim.freeze.button_pressed = false
		sim._handle_probe(click)
		assert(patient.contact != contact)
		sim.anatomy.button_pressed = true
		sim.freeze.button_pressed = true
		assert(_verify_probes(sim))
		assert(_verify_motion(sim))
		assert(_verify_slice_candidates(sim))
		assert(_verify_cached_views(sim))
	print("PASS: English/Spanish, orbit and zoom, dog and cat anatomy, 60 landmarks, 8 probe combinations, breathing, pulse, gut motion, isolation, beam, layers, flip, TGC, calipers and freeze.")
	quit()


func _verify_authored_scene(startup: PackedScene) -> bool:
	# Change saved nodes before _ready, just as an editor override would.
	var sim: Main = startup.instantiate()
	var patient: Patient = sim.get_node("Exam/Patient")
	var head: MeshInstance3D = patient.get_node("Dog/Head")
	var liver: MeshInstance3D = patient.get_node("Dog/Organs/Liver")
	var handle: Node3D = patient.get_node("Probe")
	var reset: Button = sim.get_node("Reset")
	patient.position.x += 0.32
	patient.rotation.y = 0.15
	head.position.z += 0.08
	liver.position.x += 0.05
	handle.position.x = 0.4
	reset.position.x = 1135
	root.add_child(sim)
	sim._change_patient(Patient.Profile.CAT)
	sim._change_patient(Patient.Profile.DOG)
	assert(head.is_visible_in_tree() and is_equal_approx(head.position.z, 0.08))
	assert(reset.position.x == 1135)
	assert(is_equal_approx(patient.contact.x, 0.4))
	assert(patient.centers[0] == liver.position)
	assert(sim.scan.get_shader_parameter("box_centers")[0].is_equal_approx(liver.transform * liver.mesh.get_aabb().get_center()))
	var pixel := patient.camera.unproject_position(handle.global_position)
	assert(patient.pick(pixel).distance_to(sim.point) < 0.002)
	sim.free()
	return true


func _verify_language_switch(sim: Main) -> bool:
	sim.target.selected = 1
	sim._locate()
	sim.language.selected = 1
	sim.language.item_selected.emit(1)
	assert(sim.feedback.text.contains("Riñón izquierdo"))
	assert(sim._describe(sim.patient.centers[1]) == "Riñón izquierdo / seno renal")
	assert(sim._describe(sim.patient.centers[Patient.STOMACH]).begins_with("Estómago / "))
	assert(sim.band_titles[7].text == "Prof. 100%")
	sim.measure.button_pressed = true
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	for fraction in [0.25, 0.75]:
		click.position = Main.SCREEN.size * Vector2(0.5, 0.06 + 0.86 * fraction)
		sim._inspect(click)
	assert(sim.readout.text.begins_with("Distancia: 6,00 cm"))
	var contact := sim.patient.contact
	sim.language.selected = 0
	sim.language.item_selected.emit(0)
	assert(sim.freeze.button_pressed and sim.marks.size() == 2)
	assert(sim.patient.contact == contact and sim.target.selected == 1)
	assert(sim.readout.text.begins_with("Distance: 6.00 cm"))
	assert(sim.feedback.text.contains("Left kidney centered"))
	sim._reset()
	return true


func _verify_shortcuts(sim: Main) -> bool:
	var patient := sim.patient
	var original := patient.camera.transform
	var contact := patient.contact
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT
	motion.relative = Vector2(60, -30)
	sim._handle_probe(motion)
	assert(not patient.camera.transform.is_equal_approx(original))
	assert(patient.contact == contact and not sim.head.visible)
	var pixel := patient.camera.unproject_position(contact)
	assert(patient.pick(pixel).distance_to(sim.point) < 0.002)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_Q
	sim._input(key)
	assert(sim.sliders[0].value == 355 and patient.lateral.z > 0)
	key.keycode = KEY_R
	sim._input(key)
	assert(patient.camera.transform.is_equal_approx(original) and sim.head.visible)
	assert(sim.sliders[0].value == 355 and patient.contact == contact)
	key.keycode = KEY_E
	sim._input(key)
	assert(patient.lateral.is_equal_approx(Vector3.RIGHT))
	sim.side.button_pressed = true
	sim.freeze.button_pressed = true
	sim._input(key)
	assert(sim.sliders[0].value == 0)
	sim._handle_probe(motion)
	assert(not patient.camera.basis.z.is_equal_approx(patient.fan.basis.z))
	key.keycode = KEY_R
	sim._input(key)
	assert(patient.camera.basis.z.is_equal_approx(patient.fan.basis.z))
	assert(sim.freeze.button_pressed and sim.side.button_pressed)
	sim._reset()
	return true


func _verify_zoom(sim: Main) -> bool:
	var patient := sim.patient
	var original := patient.camera.size
	var contact := patient.contact
	var pixel := patient.camera.unproject_position(contact)
	var wheel := InputEventMouseButton.new()
	wheel.position = pixel
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	sim._handle_probe(wheel)
	assert(patient.camera.size < original)
	assert(patient.pick(pixel).distance_to(sim.point) < 0.002)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	sim._handle_probe(wheel)
	assert(is_equal_approx(patient.camera.size, original))
	var first := InputEventScreenTouch.new()
	first.index = 2
	first.pressed = true
	first.position = Main.VIEW.size / 2
	sim._handle_probe(first)
	var second := InputEventScreenTouch.new()
	second.index = 5
	second.pressed = true
	second.position = first.position + Vector2(60, 0)
	sim._handle_probe(second)
	var drag := InputEventScreenDrag.new()
	drag.index = second.index
	drag.position = first.position + Vector2(120, 0)
	sim._handle_probe(drag)
	assert(is_equal_approx(patient.camera.size, original / 2))
	second.pressed = false
	sim._handle_probe(second)
	first.pressed = false
	sim._handle_probe(first)
	assert(patient.contact == contact and sim.touches.is_empty())
	sim.side.button_pressed = true
	sim.freeze.button_pressed = true
	var beam_size := patient.camera.size
	var depth := sim.sliders[2].value
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	for i in 15:
		sim._handle_probe(wheel)
	assert(is_equal_approx(patient.camera.size, beam_size / 4))
	sim.zoom_button.pressed.emit()
	assert(is_equal_approx(patient.camera.size, beam_size))
	assert(sim.freeze.button_pressed and sim.sliders[2].value == depth)
	sim._reset()
	return true


func _verify_shape(patient: Patient) -> bool:
	# Check the enclosed size of the artwork, not a clinical mass estimate.
	var liters := 0.0
	for part in ["Torso", "Head", "Legs", "Tail"]:
		var mesh: MeshInstance3D = patient.model.get_node(part)
		var faces := mesh.mesh.get_faces()
		for j in range(0, faces.size(), 3):
			liters += faces[j].dot(faces[j+1].cross(faces[j+2])) / 6.0
	var reference := 15.0 if patient.profile == Patient.Profile.DOG else 4.0
	assert(absf(absf(liters) - reference) < 0.1 * reference)
	if patient.profile == Patient.Profile.CAT:
		var y := patient.torso.mesh.get_aabb().get_center().y
		var ribs := patient.surface.intersect_ray(Vector3(-0.4, y, 0), Vector3.BACK)
		var waist := patient.surface.intersect_ray(Vector3(0.5, y, 0), Vector3.BACK)
		assert(waist.position.z < ribs.position.z * 0.95, "The cat should taper behind the ribs")
	for index in patient.parts.size():
		var organ := patient.parts[index]
		var hit := organ.mesh.generate_triangle_mesh().intersect_ray(Vector3.ZERO, Vector3.UP)
		assert(not hit.is_empty())
		var boundary: Vector3 = patient.organs.transform * organ.transform * hit.position
		var distance := patient.field_distance(index, boundary)
		assert(absf(distance - 1.0) < 0.1, "%s field misses its mesh: %.3f" % [organ.name, distance])
	return true


func _verify_head_support(patient: Patient) -> bool:
	var head: MeshInstance3D = patient.model.get_node("Head")
	var cushion: MeshInstance3D = patient.model.get_node("Cushion")
	var radii := cushion.mesh.get_aabb().size * 0.5
	var gap := INF
	for vertex: Vector3 in head.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := cushion.to_local(head.to_global(vertex)) / radii
		if absf(p.z) < 0.3 and absf(p.x) < 0.6:
			var top := sqrt(maxf(0, 1.0 - p.x * p.x - p.z * p.z))
			gap = minf(gap, (p.y - top) * radii.y)
	assert(absf(gap) * Patient.CM_PER_UNIT < 0.1, "Skull must rest on the cushion")
	return true


func _verify_skin(patient: Patient) -> bool:
	var triangles := patient.torso.mesh.get_faces()
	var limit: Vector2 = Patient.SCAN_LIMIT[patient.profile]
	var midline := patient.torso.mesh.get_aabb().get_center().y
	var samples := 0
	for i in range(0, triangles.size(), 3):
		var p := patient.torso.transform * ((triangles[i] + triangles[i+1] + triangles[i+2]) / 3.0)
		if absf(p.x) > limit.x or absf(p.z) > limit.y or p.y < midline:
			continue
		patient.place(Vector2(p.x, p.z), 0, 0)
		var gap_mm := p.distance_to(patient.contact) * Patient.CM_PER_UNIT * 10.0
		assert(gap_mm < 1.0, "Contact error: %.3f mm at %s" % [gap_mm, p])
		samples += 1
	assert(samples > 100)
	return true


func _verify_probes(sim: Main) -> bool:
	var patient := sim.patient
	sim._reset()
	for kind in [Patient.Probe.MICROCONVEX, Patient.Probe.LINEAR, Patient.Probe.PHASED, Patient.Probe.CONVEX]:
		sim.probes.selected = kind
		sim.probes.item_selected.emit(kind)
		assert(patient.probe_type == kind)
		var model := patient.transducers[kind]
		assert(model.is_visible_in_tree())
		var tip: MeshInstance3D = model.get_node("Lens")
		var tip_size := tip.mesh.get_aabb().size.x * tip.global_transform.basis.x.length()
		var tip_pixels := patient.camera.unproject_position(Vector3.RIGHT * tip_size).distance_to(
			patient.camera.unproject_position(Vector3.ZERO))
		var expected: float = Patient.WIDTH_CM[kind] * Main.VIEW.size.x / (patient.camera.size * Patient.CM_PER_UNIT)
		assert(absf(tip_pixels - expected) < 0.01, "%s: %.3f px, expected %.3f" % [model.name, tip_pixels, expected])
		var near_point := sim._sample(Vector2(313, 28))
		var far_point := sim._sample(Vector2(313, 290))
		assert(far_point != Vector3.INF)
		if kind == Patient.Probe.LINEAR:
			assert(near_point != Vector3.INF)
			assert(is_zero_approx((near_point - far_point).dot(patient.lateral)))
			assert(is_equal_approx(patient.fan.basis.x.length() * Patient.CM_PER_UNIT, Patient.WIDTH_CM[kind]))
			assert(sim._sample(Vector2(480, 290)) == Vector3.INF)
		elif kind == Patient.Probe.PHASED:
			assert(near_point == Vector3.INF and sim.target.selected == Patient.HEART)
			assert(sim.feedback.text.contains("Heart centered"))
		else:
			assert(near_point != Vector3.INF)
			assert((far_point - near_point).dot(patient.lateral) > 0)
	return true


func _verify_motion(sim: Main) -> bool:
	var patient := sim.patient
	sim.target.selected = Patient.STOMACH
	sim._locate()
	sim.anatomy.button_pressed = true
	sim.isolate.button_pressed = true
	var liver: MeshInstance3D = patient.organs.get_node("Liver")
	var lung: MeshInstance3D = patient.organs.get_node("LeftLung")
	var diaphragm: MeshInstance3D = patient.organs.get_node("Diaphragm")
	var stomach := patient.parts[Patient.STOMACH]
	var heart := patient.parts[Patient.HEART]
	assert(stomach.is_visible_in_tree() and not liver.is_visible_in_tree())
	assert(sim._describe(patient.centers[0]).begins_with("Liver"))
	var base := diaphragm.position.x
	var lung_width := lung.scale.x
	var initial_pulse := heart.scale
	var contact := patient.contact
	sim._process(0.21)
	assert(not heart.scale.is_equal_approx(initial_pulse))
	assert(diaphragm.position.x > base and lung.scale.x > lung_width)
	sim._process(6.2)
	assert(patient.contact == contact)
	assert(absf(patient.waves.x) < 0.1)
	assert(is_equal_approx(stomach.material_override.get_shader_parameter("peak"), patient.waves.x))
	for material in [sim.scan, patient.section]:
		assert(material.get_shader_parameter("waves") == patient.waves)
		assert(material.get_shader_parameter("box_centers") == patient.box_centers)
		assert(material.get_shader_parameter("radii") == patient.radii)
	for i in patient.parts.size():
		assert(sim._describe(patient.centers[i]).begins_with(Patient.names[i]))
	sim.freeze.button_pressed = true
	var frozen := patient.centers.duplicate()
	var waves := patient.waves
	var pulse := heart.scale
	sim._process(1.1)
	assert(patient.centers == frozen and patient.waves == waves and heart.scale == pulse)
	sim.freeze.button_pressed = false
	sim._process(0.41)
	assert(patient.centers != frozen and patient.waves != waves)
	sim.isolate.button_pressed = false
	assert(liver.is_visible_in_tree())
	sim.target.selected = Patient.names.find("Left ureter")
	sim._locate()
	sim.point.y += 0.05
	sim._refresh()
	assert(not sim.feedback.text.contains("centered"))
	sim._reset()
	return true


func _verify_slice_candidates(sim: Main) -> bool:
	# An angled section can cross a narrow organ even if its center misses the plane.
	var p := sim.patient
	var rejected := false
	for kind in [Patient.Probe.LINEAR, Patient.Probe.CONVEX]:
		sim._change_probe(kind)
		sim.target.selected = Patient.names.find("Left ureter")
		sim._locate()
		sim.sliders[0].value = 47
		sim.sliders[1].value = -21
		sim._process(0.43)
		var visible := p.candidates.slice(0, p.candidate_count)
		rejected = rejected or visible.size() < Patient.WALL
		assert(sim.scan.get_shader_parameter("candidate_count") == visible.size())
		for x in range(35, 592, 18):
			for y in range(33, 344, 14):
				var sample := sim._sample(Vector2(x, y))
				if sample == Vector3.INF:
					continue
				for i in Patient.WALL:
					if p.field_distance(i, sample) <= 1.0:
						assert(i in visible, "Culled visible tissue: %s" % Patient.names[i])
	assert(rejected)
	sim._reset()
	return true


func _verify_cached_views(sim: Main) -> bool:
	sim.exam_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sim.scan_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sim._process(0.1)
	assert(sim.exam_view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(sim.scan_view.render_target_update_mode == SubViewport.UPDATE_ONCE)
	sim.sliders[3].value = 68
	assert(sim.exam_view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(is_equal_approx(sim.scan.get_shader_parameter("gain"), 1.36))
	sim.anatomy.button_pressed = true
	sim.freeze.button_pressed = true
	sim.exam_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sim.scan_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sim._process(0.2)
	assert(sim.exam_view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(sim.scan_view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	sim._show_sample(Main.SCREEN.size * 0.5)
	assert(sim.exam_view.render_target_update_mode == SubViewport.UPDATE_ONCE)
	assert(sim.scan_view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	sim._reset()
	return true
