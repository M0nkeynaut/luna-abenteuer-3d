extends Node3D
## Third-Person-Kamera: folgt Luna, Maus oder rechter Stick drehen sie.
## Im Titel- und Schlussbild kreist sie langsam um einen Punkt.

const Layers := preload("res://scripts/props.gd")

var target: Node3D
var yaw := -PI * 0.5
var pitch := -0.42
var orbit := false
var orbit_center := Vector3.ZERO
var orbit_radius := 6.0
var orbit_height := 3.0
var orbit_t := 0.0
var spring: SpringArm3D
var cam: Camera3D


func _ready() -> void:
	spring = SpringArm3D.new()
	spring.spring_length = 2.6
	spring.collision_mask = Layers.WORLD | Layers.DOOR
	spring.margin = 0.12
	var s := SphereShape3D.new()
	s.radius = 0.15
	spring.shape = s
	add_child(spring)
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.05
	spring.add_child(cam)
	cam.current = true


func follow(node: Node3D, start_yaw: float) -> void:
	target = node
	orbit = false
	yaw = start_yaw
	pitch = -0.42
	global_position = node.global_position + Vector3(0, 0.45, 0)
	rotation = Vector3(pitch, yaw, 0)
	spring.spring_length = 2.6


func show_orbit(center: Vector3, radius: float, height: float) -> void:
	orbit = true
	orbit_center = center
	orbit_radius = radius
	orbit_height = height


func _unhandled_input(event: InputEvent) -> void:
	if orbit or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		yaw -= m.relative.x * 0.004
		pitch = clampf(pitch - m.relative.y * 0.003, -1.25, -0.05)


func _process(delta: float) -> void:
	if orbit:
		orbit_t += delta * 0.18
		spring.spring_length = 0.0
		global_position = orbit_center + Vector3(sin(orbit_t) * orbit_radius, orbit_height, cos(orbit_t) * orbit_radius)
		look_at(orbit_center + Vector3(0, 0.4, 0))
		return
	if target == null or not is_instance_valid(target):
		return
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	yaw -= stick.x * 2.6 * delta
	pitch = clampf(pitch - stick.y * 1.6 * delta, -1.25, -0.05)
	var want := target.global_position + Vector3(0, 0.45, 0)
	global_position = global_position.lerp(want, minf(1.0, 10.0 * delta))
	rotation = Vector3(pitch, yaw, 0)
