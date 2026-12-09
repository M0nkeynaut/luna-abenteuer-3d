class_name Stool
extends CharacterBody3D
## Hocker: Luna schiebt ihn. Stoesst er an eine geschlossene Tuer, klettert Luna hinauf,
## oeffnet die Tuer, und der Hocker kippt um.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")

var fallen := false
var model: Node3D


func setup() -> void:
	collision_layer = Layers.STOOL
	collision_mask = Layers.WORLD | Layers.STOOL | Layers.DOOR | Layers.GATE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.5, 0.45, 0.5)
	shape.shape = b
	shape.position = Vector3(0, 0.24, 0)
	add_child(shape)
	model = Models.stool()
	add_child(model)


## Schiebt den Hocker entlang der Hauptachse von dir.
func push(dir: Vector3, speed: float, delta: float, game: Node) -> void:
	if fallen:
		return
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() < 0.1:
		return
	if absf(d.x) > absf(d.z):
		d = Vector3(signf(d.x), 0, 0)
	else:
		d = Vector3(0, 0, signf(d.z))
	var col := move_and_collide(d * speed * 0.75 * delta)
	if col == null:
		game.say_once("push", "Luna schiebt den Hocker. Hau ruck!")
		return
	var other := col.get_collider()
	if other is Door and not (other as Door).is_open:
		(other as Door).open()
		tip_over(d)
		game.stool_opened_door(other)


func tip_over(d: Vector3) -> void:
	fallen = true
	collision_layer = 0
	collision_mask = 0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(model, "rotation", Vector3(d.z, 0, -d.x) * 1.45, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "position", Vector3(-d.x * 0.1, -0.08, -d.z * 0.1), 0.5)
