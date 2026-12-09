class_name Luna
extends CharacterBody3D
## Luna: krabbelt (Kamera-relativ), schleicht, strampelt und schiebt Hocker.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const SPEED := 1.5
const SNEAK_SPEED := 0.8
const GRAVITY := 14.0

var game: Node
var model: Node3D
var sneaking := false
var kick_cd := 0.0
var kick_anim := 0.0
var flash := 0.0
var knock := Vector3.ZERO
var move_vel := Vector3.ZERO
var crawl_t := 0.0
var yaw := 0.0
var rest: Dictionary = {}
var rattle_node: Node3D


func setup(g: Node) -> void:
	game = g
	collision_layer = Layers.LUNA
	collision_mask = Layers.WORLD | Layers.STOOL | Layers.DOOR | Layers.GATE
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.2
	shape.shape = s
	shape.position = Vector3(0, 0.2, 0)
	add_child(shape)
	model = Models.luna()
	add_child(model)
	for n in model.get_children():
		if n is Node3D:
			rest[String(n.name)] = (n as Node3D).position


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


## Rassel in die rechte Hand nehmen (am Handknochen des Meshy-Skeletts,
## bei der Ersatzfigur an der rechten Hand-Kugel).
func hold_rattle() -> void:
	if rattle_node != null and is_instance_valid(rattle_node):
		return
	var holder := Node3D.new()
	holder.name = "rassel_in_hand"
	var pivot := Node3D.new()
	pivot.name = "schwung"
	holder.add_child(pivot)
	pivot.add_child(Models.rattle())
	var skel := _find_skeleton(model)
	if skel != null and skel.find_bone("RightHand") >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = "RightHand"
		skel.add_child(att)
		att.add_child(holder)
		# Das Skelett rechnet in Zentimetern: Groesse ausgleichen, Rassel etwa 25 cm lang
		var s := skel.global_transform.basis.get_scale().x
		holder.scale = Vector3.ONE * (0.85 / maxf(s, 0.0001))
		holder.position = Vector3(0, 4.0, 2.0)
	else:
		var hand := model.get_node_or_null("hand_1") as Node3D
		(hand if hand != null else model).add_child(holder)
		holder.scale = Vector3.ONE * 0.6
		holder.position = Vector3(0, 0.03, 0)
	rattle_node = holder


## Kurzer Schwung mit der Rassel beim Hauen.
func swing_rattle() -> void:
	if rattle_node == null or not is_instance_valid(rattle_node):
		return
	var pivot := rattle_node.get_node("schwung") as Node3D
	var tw := create_tween()
	tw.tween_property(pivot, "rotation:x", -1.3, 0.09).set_ease(Tween.EASE_OUT)
	tw.tween_property(pivot, "rotation:x", 0.5, 0.12)
	tw.tween_property(pivot, "rotation:x", 0.0, 0.12)


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s != null:
			return s
	return null


func knockback(dir: Vector3) -> void:
	knock = Vector3(dir.x, 0, dir.z).normalized() * 1.8


func _physics_process(delta: float) -> void:
	kick_cd = maxf(0.0, kick_cd - delta)
	kick_anim = maxf(0.0, kick_anim - delta)
	flash = maxf(0.0, flash - delta)
	var input := Vector2.ZERO
	if game.is_playing():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		sneaking = Input.is_action_pressed("sneak")
		if Input.is_action_just_pressed("kick") and kick_cd <= 0.0:
			kick_cd = 0.45
			kick_anim = 0.35
			game.luna_kick()
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, game.camera_yaw())
	var speed := SNEAK_SPEED if sneaking else SPEED
	# Gewuenschte Geschwindigkeit getrennt fuehren, damit Anstossen (z. B. am Hocker)
	# Luna nicht jedes Mal fast auf null abbremst.
	move_vel = move_vel.lerp(dir * speed, minf(1.0, 12.0 * delta))
	knock = knock.move_toward(Vector3.ZERO, 9.0 * delta)
	velocity.x = move_vel.x + knock.x
	velocity.z = move_vel.z + knock.z
	if is_on_floor():
		velocity.y = -0.2
	else:
		velocity.y -= GRAVITY * delta
	_check_ahead(speed, delta)
	move_and_slide()
	_animate(delta)


## Schaut, ob Luna gleich gegen einen Hocker, eine Tuer oder das Gitter stoesst.
func _check_ahead(speed: float, delta: float) -> void:
	var horiz := Vector3(velocity.x, 0, velocity.z)
	if horiz.length() < 0.05:
		return
	var motion := horiz * delta + horiz.normalized() * 0.03
	var col := KinematicCollision3D.new()
	if not test_move(global_transform, motion, col):
		return
	var other := col.get_collider()
	if other is Stool:
		(other as Stool).push(-col.get_normal(), speed, delta, game)
	elif other is Door and not (other as Door).is_open:
		game.say_once("door", "Die Türklinke ist viel zu hoch ... Vielleicht hilft ein Hocker?")
	elif other is Gate and not (other as Gate).is_open:
		game.say_once("gate", "Das Treppengitter ist zu. Leertaste: rütteln!")


func _animate(delta: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	var moving := flat.length() > 0.15 and knock.length() < 0.5
	if moving:
		yaw = lerp_angle(yaw, atan2(-flat.x, -flat.z), minf(1.0, 10.0 * delta))
	model.rotation.y = yaw
	model.rotation.z = sin(kick_anim * 40.0) * 0.18 if kick_anim > 0.0 else 0.0
	model.scale = Vector3.ONE * (1.0 + flash * 0.15)
	if Models.animate(model, moving, flat.length() * 3.0):
		return
	# Ersatzfigur: Haende und Knie im Wechsel nach vorne
	crawl_t += delta * flat.length() * 9.0
	for side in [-1, 1]:
		var hand := model.get_node_or_null("hand_%d" % side) as Node3D
		var knee := model.get_node_or_null("knee_%d" % side) as Node3D
		var swing := sin(crawl_t + (0.0 if side < 0 else PI)) * 0.07
		if hand != null:
			hand.position = rest[String(hand.name)] + Vector3(0, maxf(0.0, swing) * 0.6, -swing)
		if knee != null:
			knee.position = rest[String(knee.name)] + Vector3(0, maxf(0.0, -swing) * 0.5, swing)
	var head := model.get_node_or_null("head") as Node3D
	if head != null:
		head.position = rest["head"] + Vector3(0, sin(crawl_t * 2.0) * 0.01, 0)
