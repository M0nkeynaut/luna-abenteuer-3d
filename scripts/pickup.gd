class_name Pickup
extends Area3D
## Sachen zum Aufheben: Flaeschchen (F), Schnuller (S), Rassel (R), Luzie (U), Schmusedecke (Y),
## Gegenstand der Aufgabe (Q) und goldener Schnuller (*).

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")

var kind := "F"
var model: Node3D
var t := 0.0
var game: Node
var buried := false   # im Sand verbuddelt: erst ausgraben (strampeln), dann aufheben
var mound: Node3D
var glow: MeshInstance3D


func setup(k: String, g: Node) -> void:
	game = g
	kind = k
	t = randf() * TAU
	collision_layer = 0
	collision_mask = Layers.LUNA
	monitoring = true
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.4
	shape.shape = s
	shape.position = Vector3(0, 0.25, 0)
	add_child(shape)
	match k:
		"F":
			model = Models.bottle()
		"S":
			model = Models.pacifier()
		"U":
			model = Models.luzie(0.4)
		"Y":
			model = Models.blanket(0.5)
		"Q":
			model = Models.quest_item(game.quest_item(), 0.3)
		"*":
			model = Models.gold_pacifier()
		_:
			model = Models.rattle()
	add_child(model)
	glow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.3
	disc.bottom_radius = 0.3
	disc.height = 0.005
	glow.mesh = disc
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.95, 0.6, 0.35)
	glow.material_override = m
	glow.position.y = 0.02
	add_child(glow)
	body_entered.connect(func(body: Node3D) -> void:
		if body is Luna and not buried:
			game.pick_up(self))
	if k == "Q" and game.quest().get("buried", false):
		bury()


## Im Sand vergraben: nur ein Sandhuegel, aus dem ein kleines Stueck herausschaut.
func bury() -> void:
	buried = true
	glow.visible = false
	model.position.y = -0.2
	model.rotation = Vector3(0.6, 0.4, 0)
	mound = Models.sand_mound()
	add_child(mound)


## Ausgraben: Huegel weg, der Gegenstand huepft heraus und laesst sich aufheben.
func dig() -> void:
	if not buried:
		return
	buried = false
	mound.queue_free()
	glow.visible = true
	model.rotation = Vector3.ZERO
	# Ist Luna schon drin, sofort aufheben
	for body in get_overlapping_bodies():
		if body is Luna:
			game.call_deferred("pick_up", self)


func _process(delta: float) -> void:
	t += delta
	if buried:
		return
	model.rotation.y += delta * 1.4
	model.position.y = 0.1 + sin(t * 2.5) * 0.05
