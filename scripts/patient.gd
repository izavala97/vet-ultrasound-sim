extends Node3D

# Model coordinates are normalized; the top view spans the same distance for every patient.
const VIEW_CM := 97.0
enum Profile { CHIHUAHUA, COLLIE, SHEPHERD, CAT }
enum Probe { CONVEX, MICROCONVEX, LINEAR, PHASED }
const PROBES := ["Convex   /   Abdomen", "Microconvex   /   Compact", "Linear   /   Superficial", "Phased array   /   Cardiac"]
const WIDTH_CM := [4.32, 2.24, 4.8, 1.6]
const APERTURES := [0.88, 1.05, 0.0, 1.25]
const NEAR_RADII := [0.20, 0.10, 0.0, 0.0]
const GRIPS := ["547380", "197b87", "4064ae", "985276"]
const PROFILES := ["Chihuahua   /   Small dog", "Border Collie   /   Medium dog",
	"German Shepherd   /   Large dog", "Domestic cat   /   Feline"]
const CM_PER_UNIT := [5.0, 10.0, 13.0, 6.0]
const INITIAL_DEPTH := [6, 12, 16, 8]
const COATS := ["c7884e", "333945", "ae7137", "87929e"]
const BODY := Vector3(2.16, 0.83, 0.92)
const HEART := 5
const NAMES := ["Liver", "Left kidney", "Right kidney", "Spleen", "Bladder", "Heart"]
const CENTERS := [
	Vector3(-0.79, 0.14, 0.09), Vector3(0.35, -0.29, -0.42),
	Vector3(0.06, -0.31, 0.42), Vector3(-0.15, 0.22, -0.55),
	Vector3(1.18, 0.12, 0.0), Vector3(-1.53, -0.04, -0.10)
]
const RADII := [
	Vector3(0.57, 0.39, 0.58), Vector3(0.31, 0.17, 0.17),
	Vector3(0.31, 0.17, 0.17), Vector3(0.56, 0.13, 0.15),
	Vector3(0.35, 0.28, 0.29), Vector3(0.21, 0.27, 0.25)
]
const COLORS := ["ca5545", "ea965a", "ea965a", "ba619f", "45bddd", "e33c64"]

var camera := Camera3D.new()
var probe := Node3D.new()
var probe_type := Probe.CONVEX
var skin: StandardMaterial3D
var torso: MeshInstance3D
var fur := ShaderMaterial.new()
var fan := MeshInstance3D.new()
var section := ShaderMaterial.new()
var cursor: MeshInstance3D
var following_beam := false
var orbit := Vector2.ZERO
var zoom := 1.0
var zoom_offset := Vector2.ZERO
var organs := Node3D.new()
var legs := Node3D.new()
var contact := Vector3.ZERO
var beam := Vector3.DOWN
var lateral := Vector3.RIGHT
var profile: Profile
var cm_per_unit: float


func _init(selected: Profile = Profile.COLLIE) -> void:
	profile = selected
	cm_per_unit = CM_PER_UNIT[profile]


func _ready() -> void:
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	side_view(false)
	add_child(legs)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-58, -33, 0)
	light.light_energy = 0.43
	light.shadow_enabled = true
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("102733")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("daeaff")
	environment.ambient_light_energy = 0.39
	camera.environment = environment

	var table := Vector3(51.0 / cm_per_unit, 0.13, 31.0 / cm_per_unit)
	_shape(self, Vector3(-0.32, -1, 0), table, "23505a", true)
	for side in [-1, 1]:
		_shape(self, Vector3(-0.32, -0.84, side * 20.0 / cm_per_unit), Vector3(table.x, 0.025, 0.014), "65919b", true)
	_shape(self, Vector3(-2.8, -0.84, 0), Vector3(1.03, 0.21, 1.38), "407681")
	var coat: String = COATS[profile]
	var cream := "f5f0de" if profile != Profile.SHEPHERD else "c98b50"
	var dark := "623629" if profile == Profile.CHIHUAHUA else "272936"
	var cat := profile == Profile.CAT
	var collie := profile == Profile.COLLIE
	var muzzle := Vector3(0.49, 0.42, 0.39)
	if cat or profile == Profile.CHIHUAHUA:
		muzzle = Vector3(0.29, 0.28, 0.31)
	torso = _shape(self, Vector3.ZERO, BODY, coat)
	skin = torso.material_override
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color.a = 0.16
	fur.shader = preload("res://scripts/coat.gdshader")
	fur.set_shader_parameter("coat", Color(coat))
	fur.set_shader_parameter("profile", profile)
	torso.material_override = fur
	_shape(self, Vector3(-2.2, -0.16, 0), Vector3(0.68, 0.56, 0.59), cream if collie else coat)
	_shape(self, Vector3(-2.85, -0.22, 0), Vector3(0.68, 0.64, 0.72), coat).material_override = fur
	_shape(self, Vector3(-3.18, 0.25, 0), muzzle, dark if profile == Profile.SHEPHERD else cream)
	var nose := Vector3(-3.18 - muzzle.x * 0.58, 0.25 + muzzle.y * 0.7, 0)
	_shape(self, nose, muzzle * 0.42, "cb7980" if cat else "18161b")
	var bushy := collie or profile == Profile.SHEPHERD
	var thickness := 0.21 if bushy else 0.1
	for i in 18:
		var t := i / 17.0
		var tail := Vector3(1.75 + 1.36 * sin(t * 1.6), -0.55, (1.0 - cos(t * 1.6)) * (1.12 if cat else 0.62))
		var width := thickness * (1.06 - t * 0.56)
		_shape(self, tail, Vector3.ONE * width, cream if collie and i > 12 else coat)
	for side in [-1, 1]:
		if collie:
			_shape(self, Vector3(-2.75, -0.57, side * 0.87), Vector3(0.46, 0.17, 0.54), dark)
			_shape(self, Vector3(-2.78, -0.45, side * 0.92), Vector3(0.26, 0.08, 0.35), "513e4a")
		else:
			var ear := _shape(self, Vector3(-2.53, -0.15, side * 0.73), Vector3.ONE, dark)
			var cone := CylinderMesh.new()
			cone.top_radius = 0.025
			cone.bottom_radius = 0.34
			cone.height = 0.66 if cat else 1.02
			ear.mesh = cone
			ear.rotation = Vector3(side * 1.32, 0, -0.65)
			_shape(self, ear.position + Vector3(0, 0.16, 0), Vector3(0.13, 0.075, 0.2), "b0756f").rotation.y = side * 0.64
		if cat:
			for angle in [-0.32, 0.0, 0.32]:
				_shape(self, Vector3(-3.27, 0.43, side * 0.54), Vector3(0.014, 0.014, 0.41), cream).rotation.y = angle
		var eye_size := 0.15 if profile == Profile.CHIHUAHUA else 0.105
		var eye := Vector3(-2.92, 0.26, side * 0.39)
		_shape(self, eye, Vector3.ONE * eye_size, "aabe67" if cat else "633819")
		_shape(self, eye + Vector3.UP * eye_size * 0.54, Vector3(0.75, 0.62, 0.36 if cat else 0.75) * eye_size, "110e16")
		_shape(self, eye + Vector3(-0.03, eye_size * 1.11, 0), Vector3.ONE * 0.03, "ffffff")
		for end in [-1, 1]:
			var leg := Vector3(end * 1.52, 0.22, side * 0.83)
			_shape(legs, leg - Vector3(0, 0.24, side * 0.11), Vector3(0.37, 0.55, 0.33), coat).rotation.x = side * 0.54
			_shape(legs, leg + Vector3(0, 0.27, side * 0.25), Vector3(0.21, 0.51, 0.21), cream if collie else coat).rotation.x = side * 0.46
			var paw := leg + Vector3(end * 0.24, 0.65, side * 0.39)
			_shape(legs, paw, Vector3(0.32, 0.2, 0.24), cream)
			_shape(legs, paw + Vector3.UP * 0.18, Vector3(0.12, 0.04, 0.13), dark)
			for toe in [-1, 0, 1]:
				var tip := paw + Vector3(end * (0.26 - absf(toe) * 0.05), 0.04, toe * 0.15)
				_shape(legs, tip, Vector3(0.14, 0.12, 0.1), cream)
				_shape(legs, tip + Vector3.UP * 0.11, Vector3(0.067, 0.026, 0.057), dark)
	add_child(organs)
	for i in NAMES.size():
		_shape(organs, CENTERS[i], RADII[i], COLORS[i])
	add_child(probe)
	add_child(fan)
	fan.mesh = QuadMesh.new()
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	section.shader = preload("res://scripts/beam.gdshader")
	configure_section(section)
	select_probe(probe_type)
	section.render_priority = 2
	fan.material_override = section
	cursor = _shape(self, Vector3.ZERO, Vector3.ONE * 0.055, "ffffff")
	cursor.visible = false
	var marker: StandardMaterial3D = cursor.material_override
	marker.no_depth_test = true
	marker.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.render_priority = 3
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func select_probe(kind: Probe) -> void:
	probe_type = kind
	for part in probe.get_children():
		part.free()
	# The handle is modeled in 8 cm units and is independent of patient scale.
	var half_width: float = WIDTH_CM[kind] / 16.0
	var flat := kind == Probe.LINEAR or kind == Probe.PHASED
	var thickness := 0.085 if kind == Probe.LINEAR else 0.115
	var tint: String = GRIPS[kind]
	_shape(probe, Vector3(0, 0.06, 0), Vector3(half_width, 0.06, thickness), "172233", flat)
	_shape(probe, Vector3(0, 0.23, 0), Vector3(half_width, 0.14 if flat else 0.19, thickness), "e3eef6", flat)
	_shape(probe, Vector3(0, 0.68, 0), Vector3(0.135, 0.48, 0.115), "cadde4")
	_shape(probe, Vector3(0, 1.16, 0), Vector3(0.065, 0.18, 0.065), "394961")
	_shape(probe, Vector3(-half_width, 0.18, 0), Vector3.ONE * 0.067, "00ffce")
	for i in 4:
		_shape(probe, Vector3(0, 0.51 + i * 0.066, 0), Vector3(0.14, 0.03, 0.12), tint)
	section.set_shader_parameter("aperture", APERTURES[kind])
	section.set_shader_parameter("linear_array", kind == Probe.LINEAR)


static func configure_section(material: ShaderMaterial) -> void:
	material.set_shader_parameter("body", BODY)
	material.set_shader_parameter("centers", PackedVector3Array(CENTERS))
	material.set_shader_parameter("radii", PackedVector3Array(RADII))
	var palette := PackedVector3Array()
	for tint in COLORS:
		var c := Color(tint)
		palette.append(Vector3(c.r, c.g, c.b))
	material.set_shader_parameter("palette", palette)


func side_view(enabled: bool) -> void:
	following_beam = enabled
	legs.visible = not enabled
	orbit = Vector2.ZERO
	zoom = 1.0
	zoom_offset = Vector2.ZERO
	if not enabled:
		_position_camera()


func orbit_camera(motion: Vector2) -> void:
	orbit.x = wrapf(orbit.x - motion.x * 0.01, -PI, PI)
	var elevation := 0.0 if following_beam else atan2(7.75, 4.2)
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
	var center := Vector3(-0.32, 0.25, 0)
	var axes := Basis.IDENTITY
	var pitch := atan2(7.75, 4.2) + orbit.y
	if following_beam:
		var depth := fan.basis.y.length()
		center = contact + beam * depth * 0.24
		axes = fan.basis.orthonormalized()
		pitch = orbit.y
		camera.size = maxf(25.6 / cm_per_unit, depth * 2.72)
	else:
		# Allow for the long axis of the table turning into the shorter viewport axis.
		camera.size = VIEW_CM * (1.0 + 0.6 * sin(orbit.x) ** 2) / cm_per_unit
	var direction := Vector3.BACK.rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, orbit.x)
	camera.position = center + axes * direction * 24.0
	camera.look_at(center, axes.y)
	camera.position += (camera.basis.x * zoom_offset.x - camera.basis.y * zoom_offset.y) * camera.size
	camera.size /= zoom


func update_beam(depth: float, frozen: bool) -> void:
	var width: float = WIDTH_CM[probe_type] / cm_per_unit if probe_type == Probe.LINEAR else depth * 2.0
	var axes := Basis(lateral * width, -beam * depth, lateral.cross(-beam))
	fan.transform = Transform3D(axes, contact + beam * depth * 0.5)
	section.set_shader_parameter("frozen", frozen)
	if following_beam:
		_position_camera()


func _shape(parent: Node3D, pos: Vector3, radius: Vector3, tint: String, box := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if box:
		part.mesh = BoxMesh.new()
		part.mesh.size = Vector3.ONE * 2
	else:
		var sphere := SphereMesh.new()
		sphere.height = 2
		sphere.radius = 1
		sphere.radial_segments = 32
		# Include an equatorial ring so the modeled tip spans its full width.
		sphere.rings = 15
		part.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint)
	part.material_override = material
	parent.add_child(part)
	part.position = pos
	part.scale = radius
	return part


func show_anatomy(enabled: bool) -> void:
	organs.visible = enabled
	fan.visible = enabled
	if enabled:
		torso.material_override = skin
	else:
		torso.material_override = fur


func pick(pixel: Vector2) -> Vector2:
	# Intersect the camera ray with the same ellipsoid used for the skin.
	var origin := camera.project_ray_origin(pixel) / BODY
	var direction := (camera.project_ray_normal(pixel) / BODY).normalized()
	var b := origin.dot(direction)
	var delta := b * b - origin.length_squared() + 1.0
	if delta >= 0:
		var hit := (origin - direction * (b + sqrt(delta))) * BODY
		if hit.y > 0 and absf(hit.x) <= 1.55 and absf(hit.z) <= 0.73:
			return Vector2(hit.x, hit.z)
	return Vector2.INF


func place(point: Vector2, rotation_angle: float, tilt: float) -> void:
	var height := BODY.y * sqrt(1.0 - (point.x / BODY.x) ** 2 - (point.y / BODY.z) ** 2)
	contact = Vector3(point.x, height, point.y)
	lateral = Vector3.RIGHT.rotated(Vector3.UP, rotation_angle)
	beam = Vector3.DOWN.rotated(lateral, tilt)
	var axes := Basis(lateral, -beam, lateral.cross(-beam))
	probe.transform = Transform3D(axes.scaled(Vector3.ONE * (8.0 / cm_per_unit)), contact)
