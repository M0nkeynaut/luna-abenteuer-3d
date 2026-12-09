class_name Door
extends StaticBody3D
## Tuer mit hoher Klinke. Geht nur auf, wenn ein Hocker davor geschoben wird.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")

var is_open := false
var pivot: Node3D
var shape: CollisionShape3D


func build(width: float, height: float, color: Color) -> void:
	collision_layer = Layers.DOOR
	collision_mask = 0
	shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(width, height, 0.14)
	shape.shape = b
	shape.position = Vector3(0, height * 0.5, 0)
	add_child(shape)
	pivot = Node3D.new()
	pivot.position = Vector3(-width * 0.5, 0, 0)
	add_child(pivot)
	Models.part(pivot, Models.box(Vector3(width - 0.04, height - 0.02, 0.07)), color, Vector3(width * 0.5, height * 0.5, 0))
	for i in 2:
		Models.part(pivot, Models.box(Vector3(width * 0.7, height * 0.3, 0.09)), color.darkened(0.12), Vector3(width * 0.5, height * (0.3 + i * 0.4), 0))
	# Klinke ganz oben, fuer Luna viel zu hoch
	for side in [-1.0, 1.0]:
		Models.part(pivot, Models.sphere(0.035), Color("f2c94c"), Vector3(width - 0.14, height - 0.25, side * 0.06))
		Models.part(pivot, Models.box(Vector3(0.14, 0.025, 0.025)), Color("f2c94c"), Vector3(width - 0.2, height - 0.25, side * 0.08))


func open() -> void:
	if is_open:
		return
	is_open = true
	shape.set_deferred("disabled", true)
	create_tween().tween_property(pivot, "rotation:y", -1.75, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
