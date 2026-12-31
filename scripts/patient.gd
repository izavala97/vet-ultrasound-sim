extends Node3D

enum Profile { DOG, CAT }
enum Probe { CONVEX, MICROCONVEX, LINEAR, PHASED }
const WIDTH_CM := [4.32, 2.24, 4.8, 1.6]
const APERTURES := [0.88, 1.05, 0.0, 1.25]
const NEAR_RADII := [0.20, 0.10, 0.0, 0.0]
const CM_PER_UNIT := 10.0
const INITIAL_DEPTH := [12, 8]
const SCAN_LIMIT := [Vector2(1.66, 0.62), Vector2(0.99, 0.37)]
const FIELD_PATHS := ["res://models/dog_fields.png", "res://models/cat_fields.png"]
const SLICE_SIZE := 256
const SLICE_COUNT := 128
const BLADDER := 4
const HEART := 5
const STOMACH := 7
const DUODENUM := 9
const SMALL_INTESTINE := 10
const GUT := [STOMACH, DUODENUM, SMALL_INTESTINE]
const WAVE_PERIODS := [13.0, 12.0, 22.0]
const WALL := 30
static var names := PackedStringArray(preload("res://models/targets.json").data)

@onready var camera: Camera3D = $"../Camera"
@onready var light: DirectionalLight3D = $"../KeyLight"
@onready var use_shadows := light.shadow_enabled
@onready var surface_light := light.light_energy
@onready var probe: Node3D = $Probe
@onready var models: Array[Node3D] = [$Dog, $Cat]
@onready var transducers: Array[Node3D] = [$Probe/Convex, $Probe/Microconvex, $Probe/Linear, $Probe/PhasedArray]
@onready var home_camera := camera.transform
@onready var home_size := camera.size
@onready var authored_start := Vector2(probe.position.x, probe.position.z)
var start: Vector2
var centers := PackedVector3Array()
var box_centers := PackedVector3Array()
var radii := PackedVector3Array()
var palette := PackedVector3Array()
var parts: Array[MeshInstance3D] = []
var rest: Array[Transform3D] = []
var boxes: Array[AABB] = []
var gut_materials: Dictionary[int, ShaderMaterial] = {}
var gut_originals: Dictionary[int, Material] = {}
var waves := Vector3.ONE * -1.5
var motion_time := 0.0
var slices: Array[Image] = []
var fields: ImageTexture3D
var candidates := PackedInt32Array()
var candidate_count := 0
var surface: TriangleMesh
var model: Node3D
var organs: Node3D
var probe_type := Probe.CONVEX
var skin := ShaderMaterial.new()
var torso: MeshInstance3D
var coats: Dictionary[MeshInstance3D, Material] = {}
@onready var fan := MeshInstance3D.new()
var section := ShaderMaterial.new()
var scan := ShaderMaterial.new()
var cursor: MeshInstance3D
var following_beam := false
var orbit := Vector2.ZERO
var zoom := 1.0
var zoom_offset := Vector2.ZERO
var contact := Vector3.ZERO
var beam := Vector3.DOWN
var lateral := Vector3.RIGHT
var profile: Profile


func _ready() -> void:
	candidates.resize(WALL)
	scan.shader = preload("res://scripts/scan.gdshader")
	skin.shader = preload("res://scripts/anatomy.gdshader")
	add_child(fan)
	fan.mesh = QuadMesh.new()
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	section.shader = preload("res://scripts/beam.gdshader")
	section.render_priority = 2
	fan.material_override = section
	cursor = MeshInstance3D.new()
	add_child(cursor)
	cursor.mesh = SphereMesh.new()
	cursor.scale = Vector3.ONE * 0.11
	cursor.visible = false
	var marker := StandardMaterial3D.new()
	cursor.material_override = marker
	marker.no_depth_test = true
	marker.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.render_priority = 3
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func select_profile(selected: Profile) -> void:
	var sheet := load(FIELD_PATHS[selected]) as Image
	if not sheet or sheet.get_size() != Vector2i(SLICE_SIZE * 16, SLICE_SIZE * 8) or sheet.get_format() != Image.FORMAT_L8:
		push_error("Invalid scan sheet: %s" % FIELD_PATHS[selected])
		return
	if torso:
		show_anatomy(false)
		for i in parts.size():
			parts[i].transform = rest[i]
			parts[i].visible = true
			if i in GUT:
				parts[i].material_override = gut_originals[i]
	profile = selected
	start = authored_start.clamp(-SCAN_LIMIT[profile], SCAN_LIMIT[profile])
	model = models[profile]
	for animal in models:
		animal.visible = animal == model
	# Preserve the patient's authored transform, including when switching back.
	for node: Node3D in [probe, fan, cursor]:
		if node.get_parent() != model:
			node.reparent(model, false)
	torso = model.get_node("Torso")
	surface = torso.mesh.generate_triangle_mesh()
	coats.clear()
	for part: MeshInstance3D in [torso, model.get_node("Head"), model.get_node("Legs"), model.get_node("Tail")]:
		coats[part] = part.material_override
	var coat: StandardMaterial3D = torso.get_active_material(0)
	skin.set_shader_parameter("coat", coat.albedo_texture)
	skin.set_shader_parameter("scan_limit", SCAN_LIMIT[profile])
	organs = model.get_node("Organs")
	_load_anatomy(sheet)
	for material: ShaderMaterial in [section, scan]:
		material.set_shader_parameter("fields", fields)
		material.set_shader_parameter("palette", palette)
	show_anatomy(false)
	side_view(false)


func _load_anatomy(sheet: Image) -> void:
	motion_time = 0.0
	waves = Vector3.ONE * -1.5
	parts.clear()
	rest.clear()
	boxes.clear()
	gut_materials.clear()
	gut_originals.clear()
	centers.resize(WALL)
	box_centers.resize(WALL + 1)
	radii.resize(WALL + 1)
	palette.clear()
	for i in WALL:
		var part: MeshInstance3D = organs.get_node(names[i].to_pascal_case())
		parts.append(part)
		rest.append(part.transform)
		var box := part.mesh.get_aabb()
		boxes.append(box)
		var paint: StandardMaterial3D = part.get_active_material(0)
		var c := paint.albedo_color
		palette.append(Vector3(c.r, c.g, c.b))
		if i in GUT:
			gut_originals[i] = part.material_override
			var lining := ShaderMaterial.new()
			lining.shader = preload("res://scripts/gut.gdshader")
			lining.set_shader_parameter("tint", c)
			lining.set_shader_parameter("center", box.get_center())
			lining.set_shader_parameter("radius", box.size * 0.5)
			lining.set_shader_parameter("stomach", i == STOMACH)
			part.material_override = lining
			gut_materials[i] = lining
		_register_pose(i)
	var body := torso.transform * torso.mesh.get_aabb()
	box_centers[WALL] = body.get_center()
	radii[WALL] = body.size * 0.5
	# Share uncompressed slices with cursor sampling, even without a rendering device.
	slices.clear()
	for z in SLICE_COUNT:
		slices.append(sheet.get_region(Rect2i((z % 16) * SLICE_SIZE, (z >> 4) * SLICE_SIZE, SLICE_SIZE, SLICE_SIZE)))
	if fields:
		fields.update(slices)
	else:
		fields = ImageTexture3D.new()
		var error := fields.create(sheet.get_format(), SLICE_SIZE, SLICE_SIZE, SLICE_COUNT, false, slices)
		if error != OK:
			push_error("Cannot create the patient scan volume: %s" % error_string(error))


func select_probe(kind: Probe) -> void:
	probe_type = kind
	for transducer in transducers:
		transducer.visible = transducer == transducers[kind]
	for material: ShaderMaterial in [section, scan]:
		material.set_shader_parameter("aperture", APERTURES[kind])
		material.set_shader_parameter("linear_array", kind == Probe.LINEAR)
	scan.set_shader_parameter("linear_width", WIDTH_CM[kind] / CM_PER_UNIT)
	scan.set_shader_parameter("near_radius", NEAR_RADII[kind])


func _sync_motion(material: ShaderMaterial) -> void:
	material.set_shader_parameter("box_centers", box_centers)
	material.set_shader_parameter("radii", radii)
	material.set_shader_parameter("waves", waves)
	material.set_shader_parameter("candidates", candidates)
	material.set_shader_parameter("candidate_count", candidate_count)


func _update_slice() -> void:
	# Reject whole organ boxes outside the scan rectangle once, not at every pixel.
	# Keep atlas order: overlapping structures must resolve identically to the cursor.
	var normal := fan.basis.z
	var plane_extent := normal.abs()
	var depth_extent := beam.abs()
	var width_extent := lateral.abs()
	var half_width := fan.basis.x.length() * 0.5
	var half_depth := fan.basis.y.length() * 0.5
	candidate_count = 0
	for i in WALL:
		var delta := box_centers[i] - fan.position
		var extent := radii[i]
		if absf(delta.dot(normal)) > extent.dot(plane_extent) + 0.0001:
			continue
		if absf(delta.dot(beam)) > half_depth + extent.dot(depth_extent) + 0.0001:
			continue
		if absf(delta.dot(lateral)) > half_width + extent.dot(width_extent) + 0.0001:
			continue
		candidates[candidate_count] = i
		candidate_count += 1
	_sync_motion(scan)
	if fan.visible:
		_sync_motion(section)


func _register_pose(i: int) -> void:
	# The guided landmark is inside the organ, but need not be its box center.
	var pose := organs.transform * parts[i].transform
	var bounds := pose * boxes[i]
	centers[i] = pose.origin
	box_centers[i] = bounds.get_center()
	radii[i] = bounds.size * 0.5
	if i in GUT:
		var local := (pose.origin - box_centers[i]) / radii[i]
		var factor := _contraction(i, local)
		centers[i].y = lerpf(box_centers[i].y, pose.origin.y, factor)


func advance_motion(delta: float) -> void:
	motion_time += delta
	var cat := profile == Profile.CAT
	var beat := 0.5 - 0.5 * cos(TAU * motion_time / (0.48 if cat else 0.8))
	var inspiration := 0.5 - 0.5 * cos(TAU * motion_time / (2.8 if cat else 3.6))
	var size := 0.6 if cat else 1.0
	var excursion := 0.038 * size * inspiration
	for j in GUT.size():
		waves[j] = 3.0 * fposmod(motion_time / WAVE_PERIODS[j], 1.0) - 1.5
		gut_materials[GUT[j]].set_shader_parameter("peak", waves[j])
	for i in parts.size():
		var pose := rest[i]
		# The lungs expand towards the diaphragm. Abdominal motion tapers to the pelvis.
		var travel := clampf((1.8 - pose.origin.x / size) / 2.93, 0.0, 1.0)
		var stretch := Vector3.ONE
		match parts[i].name:
			&"LeftLung", &"RightLung":
				travel = (pose.origin.x / size + 2.15) / 1.45
				stretch.x += excursion / (1.45 * size)
				stretch.y += 0.018 * inspiration
				stretch.z += 0.012 * inspiration
			&"Diaphragm":
				travel = 1.0
			&"Heart":
				travel = 0.28
				stretch -= Vector3(0.075, 0.115, 0.12) * beat * beat
			&"Aorta":
				travel = 0.26
				stretch.z += 0.017 * beat
			&"VenaCava":
				travel = 0.29
				stretch.z -= 0.018 * inspiration
			&"Trachea", &"Esophagus":
				travel = 0.39
			&"LeftKidney", &"RightKidney", &"LeftAdrenal", &"RightAdrenal":
				travel *= 0.55
			_:
				stretch.x -= excursion / (2.93 * size)
		pose.origin += Vector3(1.0, 0.16, 0.0) * excursion * travel
		pose.basis = pose.basis.scaled(stretch)
		parts[i].transform = pose
		_register_pose(i)
	_update_slice()


func isolate_target(index: int) -> void:
	section.set_shader_parameter("isolated_target", index)
	for i in parts.size():
		parts[i].visible = index < 0 or i == index


func side_view(enabled: bool) -> void:
	following_beam = enabled
	skin.set_shader_parameter("beam_view", enabled)
	orbit = Vector2.ZERO
	zoom = 1.0
	zoom_offset = Vector2.ZERO
	if not enabled:
		_position_camera()


func orbit_camera(motion: Vector2) -> void:
	orbit.x = wrapf(orbit.x - motion.x * 0.01, -PI, PI)
	var elevation := 0.0 if following_beam else asin(home_camera.basis.z.y)
	var minimum := -1.25 if following_beam else 0.14
	orbit.y = clampf(orbit.y + motion.y * 0.01, minimum - elevation, 1.50 - elevation)
	_position_camera()


func zoom_camera(factor: float, pixel: Vector2) -> void:
	var next := clampf(zoom * factor, 1.0, 4.0)
	var size := camera.get_viewport().get_visible_rect().size
	# Keep the point under the gesture stationary in the orthographic view.
	var anchor := (pixel - size * 0.5) / size.x
	zoom_offset += anchor * (1.0 / zoom - 1.0 / next)
	var limit := size / size.x * 0.5 * (1.0 - 1.0 / next)
	zoom_offset = zoom_offset.clamp(-limit, limit)
	zoom = next
	_position_camera()


func _position_camera() -> void:
	var center := home_camera.origin - home_camera.basis.z * 24.0
	var axes := Basis(Vector3.UP, home_camera.basis.get_euler().y)
	var pitch := asin(home_camera.basis.z.y) + orbit.y
	if following_beam:
		var depth := fan.basis.y.length()
		var local := transform * model.transform
		center = local * (contact + beam * depth * 0.24)
		axes = (local.basis * fan.basis).orthonormalized()
		pitch = orbit.y
		camera.size = maxf(25.6 / CM_PER_UNIT, depth * 2.72)
	else:
		# Allow for the long axis of the table turning into the shorter viewport axis.
		camera.size = home_size * (1.0 + 0.6 * sin(orbit.x) ** 2)
	var direction := Vector3.BACK.rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, orbit.x)
	camera.position = center + axes * direction * 24.0
	camera.transform = camera.transform.looking_at(center, axes.y)
	camera.position += (camera.basis.x * zoom_offset.x - camera.basis.y * zoom_offset.y) * camera.size
	camera.size /= zoom


func update_beam(depth: float, frozen: bool) -> void:
	var width: float = WIDTH_CM[probe_type] / CM_PER_UNIT if probe_type == Probe.LINEAR else depth * 2.0
	var axes := Basis(lateral * width, -beam * depth, lateral.cross(-beam))
	fan.transform = Transform3D(axes, contact + beam * depth * 0.5)
	scan.set_shader_parameter("contact", contact)
	scan.set_shader_parameter("lateral", lateral)
	scan.set_shader_parameter("beam", beam)
	scan.set_shader_parameter("depth", depth)
	section.set_shader_parameter("scan_plane", fan.transform)
	section.set_shader_parameter("frozen", frozen)
	_update_slice()
	if following_beam:
		_position_camera()


func show_anatomy(enabled: bool) -> void:
	light.shadow_enabled = use_shadows and not enabled
	light.light_energy = surface_light * (1.85 if enabled else 1.0)
	organs.visible = enabled
	fan.visible = enabled
	if enabled:
		_sync_motion(section)
	for part in coats:
		part.material_override = skin if enabled else coats[part]


func _contraction(index: int, local: Vector3) -> float:
	var along := local.z if index == STOMACH else local.x
	return lerpf(0.86, 1.0, smoothstep(0.0, 0.5, absf(along - waves[GUT.find(index)])))


func field_distance(index: int, point: Vector3) -> float:
	var local := (point - box_centers[index]) / radii[index]
	if index in GUT:
		local.y /= _contraction(index, local)
	if absf(local.x) > 1 or absf(local.y) > 1 or absf(local.z) > 1:
		return 2.0
	# Match the 3D sampler in section.gdshaderinc at texel centers.
	var span := Vector3(127 if index == WALL else 63, 63, 63)
	var offset := Vector3i(index & 3, (index >> 2) & 3, index >> 4) * 64
	var pixel := (local + Vector3.ONE) * 0.5 * span
	var lower := Vector3i(pixel).min(Vector3i(span) - Vector3i.ONE)
	var t := pixel - Vector3(lower)
	var a := offset + lower
	return 2.0 * lerpf(_slice_value(slices[a.z], a, t), _slice_value(slices[a.z + 1], a, t), t.z)


func _slice_value(image: Image, a: Vector3i, t: Vector3) -> float:
	var top := lerpf(image.get_pixel(a.x, a.y).r, image.get_pixel(a.x + 1, a.y).r, t.x)
	var bottom := lerpf(image.get_pixel(a.x, a.y + 1).r, image.get_pixel(a.x + 1, a.y + 1).r, t.x)
	return lerpf(top, bottom, t.y)


func pick(pixel: Vector2) -> Vector2:
	var origin := torso.to_local(camera.project_ray_origin(pixel))
	var direction := (torso.global_basis.inverse() * camera.project_ray_normal(pixel)).normalized()
	var hit := surface.intersect_ray(origin, direction)
	if hit.is_empty() or hit.normal.y <= 0:
		return Vector2.INF
	var p: Vector3 = torso.transform * hit.position
	var limit: Vector2 = SCAN_LIMIT[profile]
	return Vector2(p.x, p.z) if absf(p.x) <= limit.x and absf(p.z) <= limit.y else Vector2.INF


func place(point: Vector2, rotation_angle: float, tilt: float) -> void:
	var origin := torso.transform.affine_inverse() * Vector3(point.x, 3.0, point.y)
	var hit := surface.intersect_ray(origin, Vector3.DOWN)
	if hit.is_empty():
		push_error("Missing torso surface at %s for %s" % [point, model.name])
		return
	contact = torso.transform * hit.position
	lateral = Vector3.RIGHT.rotated(Vector3.UP, rotation_angle)
	beam = Vector3.DOWN.rotated(lateral, tilt)
	var axes := Basis(lateral, -beam, lateral.cross(-beam))
	probe.transform = Transform3D(axes.scaled(Vector3.ONE * (8.0 / CM_PER_UNIT)), contact)
