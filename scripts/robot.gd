class_name Saugroboter
extends Node3D
## Saugroboter im Gaming-Raum: faehrt seine Bahn hin und her und schaut mit einem hellblauen
## Sensorkegel nach vorn. Sieht er Luna lange genug, piept er und schiebt sie zurueck an den Start.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const SPEED := 0.8
const RANGE := 3.2            # Sensorweite in Metern
const FOV := 0.55             # halber Sichtwinkel (rad), etwa 30 Grad
const RAYS := 17
const HEAR := 0.6             # so nah bemerkt er Luna auch von hinten (schleichend halb so weit)

var game: Node
var model: Node3D
var a := Vector3.ZERO
var b := Vector3.ZERO
var target := Vector3.ZERO
var yaw := 0.0
var t := 0.0
var suspicion := 0.0
var pause := 0.0              # kurz stehen bleiben an den Enden und nach einem Fang
var off := false              # von Knöpfchen ausgeschaltet
var mark: Label3D
var cone: MeshInstance3D
var imesh: ImmediateMesh


func setup(g: Node, end_a: Vector3, end_b: Vector3) -> void:
	game = g
	a = end_a
	b = end_b
	target = b
	var to := b - a
	yaw = atan2(-to.x, -to.z)
	model = Models.vacuum_robot()
	add_child(model)
	imesh = ImmediateMesh.new()
	cone = MeshInstance3D.new()
	cone.mesh = imesh
	cone.top_level = true
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.3, 0.85, 1.0, 0.3)
	cone.material_override = m
	add_child(cone)
	cone.global_transform = Transform3D.IDENTITY
	var tag := Label3D.new()
	tag.text = "Saugroboter"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 44
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.modulate = Color("8fe0ff")
	tag.position.y = 0.55
	tag.visibility_range_begin = 1.2
	add_child(tag)
	mark = Label3D.new()
	mark.text = "?"
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.font_size = 140
	mark.pixel_size = 0.005
	mark.outline_size = 22
	mark.modulate = Color("4fc8ff")
	mark.position.y = 0.95
	mark.visible = false
	add_child(mark)


func _physics_process(delta: float) -> void:
	t += delta
	model.position.y = absf(sin(t * 18.0)) * 0.004
	if off:
		return
	if game == null or not game.is_playing():
		_update_cone()
		return
	if pause > 0.0:
		pause -= delta
	else:
		var to := target - global_position
		to.y = 0.0
		if to.length() < 0.05:
			target = a if target.is_equal_approx(b) else b
			pause = 0.8
		else:
			global_position += to.normalized() * minf(SPEED * delta, to.length())
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), minf(1.0, 5.0 * delta))
	model.rotation.y = yaw
	_update_cone()
	_check_luna(delta)


## Ausschalten: steht still, kein Sensorkegel mehr.
func switch_off() -> void:
	off = true
	suspicion = 0.0
	mark.visible = false
	imesh.clear_surfaces()
	var zz := Label3D.new()
	zz.text = "z Z z"
	zz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	zz.font_size = 60
	zz.pixel_size = 0.005
	zz.outline_size = 12
	zz.modulate = Color("8fe0ff")
	zz.position.y = 0.8
	add_child(zz)


func _eye() -> Vector3:
	return global_position + Vector3(0, 0.15, 0)


func _update_cone() -> void:
	imesh.clear_surfaces()
	var origin := _eye()
	var floor_y := global_position.y + 0.04
	var center := Vector3(global_position.x, floor_y, global_position.z)
	var space := get_world_3d().direct_space_state
	imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := Vector3.ZERO
	for i in RAYS:
		var ang := yaw - FOV + 2.0 * FOV * i / (RAYS - 1)
		var dir := Vector3(-sin(ang), 0, -cos(ang))
		var end := origin + dir * RANGE
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end, Layers.SIGHT))
		var p: Vector3 = hit.position if not hit.is_empty() else end
		p.y = floor_y
		if i > 0:
			imesh.surface_add_vertex(center)
			imesh.surface_add_vertex(prev)
			imesh.surface_add_vertex(p)
		prev = p
	imesh.surface_end()


func sees(pos: Vector3) -> bool:
	var to := pos - global_position
	var dy := to.y
	to.y = 0.0
	if to.length() > RANGE or absf(dy) > 1.0:
		return false
	if absf(angle_difference(yaw, atan2(-to.x, -to.z))) > FOV:
		return false
	return game.can_see(_eye(), pos + Vector3(0, 0.2, 0))


func _check_luna(delta: float) -> void:
	var luna: Node3D = game.luna
	if luna == null:
		return
	var to := luna.global_position - global_position
	var dy := to.y
	to.y = 0.0
	var hear := HEAR * (0.5 if game.luna.sneaking else 1.0)
	if (to.length() < hear and absf(dy) < 0.8) or sees(luna.global_position):
		suspicion += delta * 2.5
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.8)
	mark.visible = suspicion > 0.02
	mark.text = "!" if suspicion > 0.3 else "?"
	if suspicion >= 0.5:
		suspicion = 0.0
		mark.visible = false
		pause = 2.0
		game.robot_caught(self)
