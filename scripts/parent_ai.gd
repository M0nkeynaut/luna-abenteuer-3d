class_name ParentAI
extends Node3D
## Mama oder Papa: gehen zwischen zwei Punkten hin und her, schauen sich an den Enden um
## und bringen Luna zurueck ins Bett, wenn sie sie sehen oder ganz nah hoeren.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const FOV := 0.6           # halber Sichtwinkel (rad), etwa 34 Grad
const RANGE := 6.0
const RAYS := 23
const SPEED := 1.0

var who := "Mama"
var game: Node
var a := Vector3.ZERO
var b := Vector3.ZERO
var goal := Vector3.ZERO
var yaw := 0.0
var base_yaw := 0.0
var wait := 0.0
var look_t := 0.0
var alert := 0.0
var alert_at := Vector3.ZERO
var suspicion := 0.0
var walk_t := 0.0
var model: Node3D
var cone: MeshInstance3D
var imesh: ImmediateMesh
var mark: Label3D


func setup(w: String, g: Node, pa: Vector3, pb: Vector3, start_dir: Vector3) -> void:
	who = w
	game = g
	a = pa
	b = pb
	goal = b if (b - global_position).dot(start_dir) > 0.0 else a
	yaw = atan2(-start_dir.x, -start_dir.z)
	model = Models.adult(w)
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
	m.albedo_color = Color(1.0, 0.85, 0.3, 0.3)
	cone.material_override = m
	add_child(cone)
	cone.global_transform = Transform3D.IDENTITY
	var tag := Label3D.new()
	tag.text = w
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.position.y = 2.05
	add_child(tag)
	mark = Label3D.new()
	mark.text = "?"
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.font_size = 160
	mark.pixel_size = 0.005
	mark.outline_size = 24
	mark.modulate = Color("ffcf4a")
	mark.position.y = 2.45
	mark.visible = false
	add_child(mark)


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


## Geraeusch gehoert (z. B. Ruetteln am Gitter): kurz stehen bleiben und hinschauen.
func hear(pos: Vector3) -> void:
	alert = 2.5
	alert_at = pos


func _physics_process(delta: float) -> void:
	var moving := false
	if game.is_playing():
		moving = _move(delta)
	model.rotation.y = yaw
	if not Models.animate(model, moving):
		walk_t += delta * (8.0 if moving else 0.0)
		for side in [-1, 1]:
			var leg := model.get_node_or_null("leg_%d" % side) as Node3D
			if leg != null:
				leg.rotation.x = sin(walk_t) * 0.5 * side
			var arm := model.get_node_or_null("arm_%d" % side) as Node3D
			if arm != null:
				arm.rotation.x = -sin(walk_t) * 0.4 * side
	_update_cone()
	if game.is_playing():
		_check_luna(delta)


func _move(delta: float) -> bool:
	if alert > 0.0:
		alert -= delta
		var to := alert_at - global_position
		to.y = 0.0
		if to.length() > 0.1:
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), minf(1.0, 4.0 * delta))
		return false
	if wait > 0.0:
		wait -= delta
		look_t += delta
		yaw = base_yaw + sin(look_t * 2.0) * 0.7
		if wait <= 0.0:
			goal = a if goal.is_equal_approx(b) else b
		return false
	var to := goal - global_position
	to.y = 0.0
	if to.length() < 0.05:
		global_position = Vector3(goal.x, global_position.y, goal.z)
		wait = 1.6
		look_t = 0.0
		base_yaw = yaw
		return false
	var step := minf(SPEED * delta, to.length())
	global_position += to.normalized() * step
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), minf(1.0, 6.0 * delta))
	return true


func _eye() -> Vector3:
	return global_position + Vector3(0, 0.35, 0)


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
		var q := PhysicsRayQueryParameters3D.create(origin, end, Layers.SIGHT)
		var hit := space.intersect_ray(q)
		var p: Vector3 = hit.position if not hit.is_empty() else end
		p.y = floor_y
		if i > 0:
			imesh.surface_add_vertex(center)
			imesh.surface_add_vertex(prev)
			imesh.surface_add_vertex(p)
		prev = p
	imesh.surface_end()


func _check_luna(delta: float) -> void:
	var luna: Node3D = game.luna
	var to := luna.global_position - global_position
	var dy := to.y
	to.y = 0.0
	var d := to.length()
	var hear_radius := 0.7 if game.luna.sneaking else 1.5
	if d < hear_radius and absf(dy) < 1.0:
		game.caught(self)
		return
	var seen := false
	if d < RANGE and absf(dy) < 1.2:
		var diff := absf(angle_difference(yaw, atan2(-to.x, -to.z)))
		if diff < FOV and game.can_see(_eye(), luna.global_position + Vector3(0, 0.25, 0)):
			seen = true
	if seen:
		suspicion += delta * (3.0 if d < 3.0 else 1.8)
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.8)
	mark.visible = suspicion > 0.02
	mark.modulate.a = clampf(0.4 + suspicion * 1.5, 0.0, 1.0)
	if suspicion >= 0.6:
		mark.text = "!"
		game.caught(self)
