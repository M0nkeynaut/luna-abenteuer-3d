class_name Gate
extends StaticBody3D
## Treppengitter: dreimal ruetteln, dann springt es auf.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const RATTLES := 3

var rattles := 0
var is_open := false
var bars: Node3D
var shape: CollisionShape3D
var tiles: Array = []   # Weltpositionen der Gitterfelder


func build(width: float) -> void:
	collision_layer = Layers.GATE
	collision_mask = 0
	shape = CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(width, 1.0, 0.12)
	shape.shape = b
	shape.position = Vector3(0, 0.5, 0)
	add_child(shape)
	bars = Node3D.new()
	bars.position = Vector3(-width * 0.5, 0, 0)
	add_child(bars)
	var white := Color("fbfbfb")
	Models.part(bars, Models.box(Vector3(width, 0.06, 0.06)), white, Vector3(width * 0.5, 0.92, 0))
	Models.part(bars, Models.box(Vector3(width, 0.06, 0.06)), white, Vector3(width * 0.5, 0.05, 0))
	var count := int(width / 0.09)
	for i in count:
		var x := (i + 0.5) * width / count
		Models.part(bars, Models.cyl(0.015, 0.015, 0.86), white, Vector3(x, 0.48, 0))
	Models.part(bars, Models.box(Vector3(0.1, 0.12, 0.1)), Color("9fd3f0"), Vector3(width - 0.08, 0.92, 0))


## Gibt die Zahl der bisherigen Ruettler zurueck.
func rattle(strength: int = 1) -> int:
	if is_open:
		return rattles
	rattles += strength
	var tw := create_tween()
	for i in 6:
		tw.tween_property(bars, "position:x", bars.position.x + (0.04 if i % 2 == 0 else -0.04), 0.04)
	tw.tween_property(bars, "position:x", bars.position.x, 0.04)
	if rattles >= RATTLES:
		is_open = true
		shape.set_deferred("disabled", true)
		tw.tween_property(bars, "rotation:y", -1.6, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	return rattles
