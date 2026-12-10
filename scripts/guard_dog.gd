class_name Wachhund
extends Node3D
## Wachhund: taucht einmal pro Stockwerk auf, liegt da und schwenkt den Kopf hin und her.
## Sieht er Luna (oranger Blickkegel) oder ist sie ganz nah, bellt er Alarm.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const RANGE := 4.5            # Sichtweite in Metern
const FOV := 0.7              # halber Sichtwinkel (rad), etwa 40 Grad
const SWEEP := 1.2            # so weit schwenkt er den Kopf nach links und rechts (rad)
const RAYS := 21
const HEAR := 1.1             # so nah hoert er Luna (beim Schleichen halb so weit)

var game: Node
var model: Node3D
var base_yaw := 0.0
var yaw := 0.0
var t := 0.0
var suspicion := 0.0
var mark: Label3D
var cone: MeshInstance3D
var imesh: ImmediateMesh


func setup(g: Node, look_yaw: float) -> void:
	game = g
	base_yaw = look_yaw
	yaw = look_yaw
	t = randf() * TAU
	model = Models.guard_dog()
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
	m.albedo_color = Color(1.0, 0.55, 0.2, 0.3)
	cone.material_override = m
	add_child(cone)
	cone.global_transform = Transform3D.IDENTITY
	var tag := Label3D.new()
	tag.text = "Wachhund"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 44
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.modulate = Color("ffb27a")
	tag.position.y = 0.95
	tag.visibility_range_begin = 1.2
	add_child(tag)
	mark = Label3D.new()
	mark.text = "?"
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.font_size = 140
	mark.pixel_size = 0.005
	mark.outline_size = 22
	mark.modulate = Color("ff9a3c")
	mark.position.y = 1.35
	mark.visible = false
	add_child(mark)


func _physics_process(delta: float) -> void:
	t += delta
	# Kopf langsam hin und her schwenken
	yaw = base_yaw + sin(t * 0.9) * SWEEP
	model.rotation.y = yaw
	model.scale = Vector3(1.0, 1.0 + sin(t * 1.8) * 0.015, 1.0)
	_update_cone()
	if game.is_playing():
		_check_luna(delta)


func _eye() -> Vector3:
	return global_position + Vector3(0, 0.35, 0)


func _update_cone() -> void:
	imesh.clear_surfaces()
	var origin := _eye()
	var floor_y := global_position.y + 0.05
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
	if to.length() > RANGE or absf(dy) > 1.2:
		return false
	if absf(angle_difference(yaw, atan2(-to.x, -to.z))) > FOV:
		return false
	return game.can_see(_eye(), pos + Vector3(0, 0.25, 0))


func _check_luna(delta: float) -> void:
	var luna: Node3D = game.luna
	var to := luna.global_position - global_position
	var dy := to.y
	to.y = 0.0
	var hear := HEAR * (0.5 if game.luna.sneaking else 1.0)
	if to.length() < hear and absf(dy) < 1.0:
		game.dog_alarm(self)
		return
	if sees(luna.global_position):
		suspicion += delta * 2.0
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.8)
	mark.visible = suspicion > 0.02
	if suspicion >= 0.5:
		mark.text = "!"
		game.dog_alarm(self)
