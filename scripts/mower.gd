class_name Maehroboter
extends Node3D
## Maehroboter im Garten: faehrt auf seiner Bahn hin und her (wie Mama und Papa im Haus).
## Faehrt er Luna an, schubst er sie ins Gras (ein Herz weg) und dreht um.

const Models := preload("res://scripts/models.gd")
const SPEED := 1.0
const HIT := 0.7            # Abstand, ab dem er Luna anfaehrt (Meter)
const COOLDOWN := 1.5

var game: Node
var model: Node3D
var a := Vector3.ZERO
var b := Vector3.ZERO
var target := Vector3.ZERO
var hit_cd := 0.0
var t := 0.0


func setup(g: Node, end_a: Vector3, end_b: Vector3) -> void:
	game = g
	a = end_a
	b = end_b
	target = b
	model = Models.mower()
	add_child(model)


func _process(delta: float) -> void:
	t += delta
	hit_cd = maxf(0.0, hit_cd - delta)
	# leises Brummen: ein bisschen wackeln
	model.position.y = absf(sin(t * 20.0)) * 0.006
	if game == null or not game.is_playing():
		return
	var to := target - global_position
	to.y = 0.0
	if to.length() < 0.05:
		turn_around()
	else:
		global_position += to.normalized() * minf(SPEED * delta, to.length())
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), minf(1.0, 6.0 * delta))
	if game.luna == null or hit_cd > 0.0:
		return
	var d: Vector3 = game.luna.global_position - global_position
	if absf(d.y) < 0.6 and Vector2(d.x, d.z).length() < HIT:
		hit_cd = COOLDOWN
		game.mower_hits(self)
		turn_around()


func turn_around() -> void:
	target = a if target.is_equal_approx(b) else b
