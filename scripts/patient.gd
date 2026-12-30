extends Node3D

# Model coordinates are normalized; the top view spans the same distance for every patient.
const VIEW_CM := 97.0
enum Profile { CHIHUAHUA, COLLIE, SHEPHERD, CAT }
enum Probe { CONVEX, MICROCONVEX, LINEAR, PHASED }
const PROBES := ["Convex   /   Abdomen", "Microconvex   /   Compact", "Linear   /   Superficial", "Phased array   /   Cardiac"]
const WIDTH_CM := [4.32, 2.24, 4.8, 1.6]
const APERTURES := [0.88, 1.05, 0.0, 1.25]
const NEAR_RADII := [0.20, 0.10, 0.0, 0.0]
const PROFILES := ["Chihuahua   /   Small dog", "Border Collie   /   Medium dog",
	"German Shepherd   /   Large dog", "Domestic cat   /   Feline"]
const CM_PER_UNIT := [5.0, 10.0, 13.0, 6.0]
const INITIAL_DEPTH := [6, 12, 16, 8]
const BODY := Vector3(2.16, 0.83, 0.92)
const COLLIE_FORM := preload("res://models/collie.json")
const SCAN_LIMIT := Vector2(1.55, 0.73)
const HEART := 5
const NAMES := ["Liver", "Left kidney", "Right kidney", "Spleen", "Bladder", "Heart"]

@onready var camera: Camera3D = $"../Camera"
@onready var table: Node3D = $"../Table"
@onready var probe: Node3D = $Probe
@onready var organs: Node3D = $Organs
@onready var heart: MeshInstance3D = $Organs/Heart
@onready var models: Array[Node3D] = [$Chihuahua, $BorderCollie, $GermanShepherd, $Cat]
@onready var transducers: Array[Node3D] = [$Probe/Convex, $Probe/Microconvex, $Probe/Linear, $Probe/PhasedArray]
@onready var home_camera := camera.transform
@onready var home_size := camera.size
@onready var table_scale := table.scale
@onready var authored_start := Vector2(probe.position.x, probe.position.z)
var start: Vector2
var centers := PackedVector3Array()
var radii := PackedVector3Array()
var palette := PackedVector3Array()
var model: Node3D
var probe_type := Probe.CONVEX
var skin := StandardMaterial3D.new()
var torso: MeshInstance3D
var fur: Material
@onready var fan := MeshInstance3D.new()
var section := ShaderMaterial.new()
var cursor: MeshInstance3D
var following_beam := false
var orbit := Vector2.ZERO
var zoom := 1.0
var zoom_offset := Vector2.ZERO
var legs: Node3D
var contact := Vector3.ZERO
var beam := Vector3.DOWN
var lateral := Vector3.RIGHT
var profile: Profile
var cm_per_unit: float
var chest := Vector3(0, BODY.y, BODY.z)
var waist := chest
var hips := chest
var half_length := BODY.x

func _ready() -> void:
	for organ: MeshInstance3D in [$Organs/Liver, $Organs/LeftKidney, $Organs/RightKidney,
			$Organs/Spleen, $Organs/Bladder, heart]:
		centers.append(organs.transform * organ.position)
		radii.append(organs.scale * organ.scale)
		var paint: StandardMaterial3D = organ.material_override
		var c := paint.albedo_color
		palette.append(Vector3(c.r, c.g, c.b))
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
	if torso:
		torso.material_override = fur
	profile = selected
	cm_per_unit = CM_PER_UNIT[profile]
	chest = Vector3(0, BODY.y, BODY.z)
	waist = chest
	hips = chest
	half_length = BODY.x
	if profile == Profile.COLLIE:
		var form: Dictionary = COLLIE_FORM.data
		half_length = form.half_length
		chest = Vector3(form.chest[0], form.chest[1], form.chest[2])
		waist = Vector3(form.waist[0], form.waist[1], form.waist[2])
		hips = Vector3(form.hips[0], form.hips[1], form.hips[2])
	var ratio: float = CM_PER_UNIT[Profile.COLLIE] / cm_per_unit
	table.scale = table_scale * Vector3(ratio, 1, ratio)
	start = authored_start.clamp(-SCAN_LIMIT, SCAN_LIMIT)
	var width := _section_at(start.x).z * sqrt(1.0 - (start.x / half_length) ** 2)
	start.y = clampf(start.y, -width, width)
	model = models[profile]
	for animal in models:
		animal.visible = animal == model
	# Preserve the patient's authored transform, including when switching back.
	for node: Node3D in [probe, organs, fan, cursor]:
		if node.get_parent() != model:
			node.reparent(model, false)
	torso = model.get_node("Torso")
	legs = model.get_node("Legs")
	fur = torso.material_override
	skin.albedo_color = Color(["c7884e", "a3d7db", "ae7137", "87929e"][profile], 0.16)
	configure_section(section)
	show_anatomy(false)
	side_view(false)


func select_probe(kind: Probe) -> void:
	probe_type = kind
	for transducer in transducers:
		transducer.visible = transducer == transducers[kind]
	section.set_shader_parameter("aperture", APERTURES[kind])
	section.set_shader_parameter("linear_array", kind == Probe.LINEAR)


func configure_section(material: ShaderMaterial) -> void:
	material.set_shader_parameter("half_length", half_length)
	material.set_shader_parameter("chest", chest)
	material.set_shader_parameter("waist", waist)
	material.set_shader_parameter("hips", hips)
	material.set_shader_parameter("centers", centers)
	material.set_shader_parameter("radii", radii)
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
		camera.size = maxf(25.6 / cm_per_unit, depth * 2.72)
	else:
		# Allow for the long axis of the table turning into the shorter viewport axis.
		camera.size = home_size * CM_PER_UNIT[Profile.COLLIE] * (1.0 + 0.6 * sin(orbit.x) ** 2) / cm_per_unit
	var direction := Vector3.BACK.rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, orbit.x)
	camera.position = center + axes * direction * 24.0
	camera.transform = camera.transform.looking_at(center, axes.y)
	camera.position += (camera.basis.x * zoom_offset.x - camera.basis.y * zoom_offset.y) * camera.size
	camera.size /= zoom


func update_beam(depth: float, frozen: bool) -> void:
	var width: float = WIDTH_CM[probe_type] / cm_per_unit if probe_type == Probe.LINEAR else depth * 2.0
	var axes := Basis(lateral * width, -beam * depth, lateral.cross(-beam))
	fan.transform = Transform3D(axes, contact + beam * depth * 0.5)
	section.set_shader_parameter("scan_plane", fan.transform)
	section.set_shader_parameter("frozen", frozen)
	if following_beam:
		_position_camera()


func show_anatomy(enabled: bool) -> void:
	organs.visible = enabled
	fan.visible = enabled
	if enabled:
		torso.material_override = skin
	else:
		torso.material_override = fur


func _section_at(x: float) -> Vector3:
	var rib := chest.lerp(waist, smoothstep(-0.55, 0.85, x))
	return rib.lerp(hips, smoothstep(0.85, 1.75, x))


func wall_distance(p: Vector3) -> float:
	var ring := _section_at(p.x)
	return Vector3(p.x / half_length, (p.y - ring.x) / ring.y, p.z / ring.z).length()


func pick(pixel: Vector2) -> Vector2:
	var origin := model.to_local(camera.project_ray_origin(pixel))
	var direction := (model.global_basis.inverse() * camera.project_ray_normal(pixel)).normalized()
	# Bracket the first visible surface, including oblique views of the waist.
	var middle := -origin.dot(direction)
	var start := origin + direction * (middle - 2.5)
	for i in range(1, 101):
		var end := origin + direction * (middle - 2.5 + i * 0.05)
		if wall_distance(end) <= 1.0:
			for step in 14:
				var mid := (start + end) * 0.5
				if wall_distance(mid) > 1.0:
					start = mid
				else:
					end = mid
			if end.y > _section_at(end.x).x and absf(end.x) <= SCAN_LIMIT.x and absf(end.z) <= SCAN_LIMIT.y:
				return Vector2(end.x, end.z)
			break
		start = end
	return Vector2.INF


func place(point: Vector2, rotation_angle: float, tilt: float) -> void:
	var ring := _section_at(point.x)
	var height := ring.x + ring.y * sqrt(maxf(0, 1.0 - (point.x / half_length) ** 2 - (point.y / ring.z) ** 2))
	contact = Vector3(point.x, height, point.y)
	lateral = Vector3.RIGHT.rotated(Vector3.UP, rotation_angle)
	beam = Vector3.DOWN.rotated(lateral, tilt)
	var axes := Basis(lateral, -beam, lateral.cross(-beam))
	probe.transform = Transform3D(axes.scaled(Vector3.ONE * (8.0 / cm_per_unit)), contact)
