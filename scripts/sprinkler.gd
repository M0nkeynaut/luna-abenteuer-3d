class_name Sprinkler
extends Node3D
## Rasensprenger im Garten. Ein Arm mit zwei Duesen dreht sich langsam im Kreis.
## Steht Luna in einem der beiden Wasserstrahlen, wird sie nass: ein Herz weg und ein Schubs.

const Models := preload("res://scripts/models.gd")
const RANGE := 2.2          # so weit reicht der Strahl (Meter)
const SPEED := 1.0          # Drehung in Radiant pro Sekunde
const HALF_WIDTH := 0.2     # halbe Breite eines Strahls (Radiant)
const COOLDOWN := 1.6       # danach kann der Strahl Luna erst wieder treffen

var game: Node
var angle := 0.0
var arm: Node3D
var hit_cd := 0.0


func setup(g: Node, phase: float) -> void:
	game = g
	angle = phase
	add_child(Models.sprinkler())
	arm = Node3D.new()
	arm.position.y = 0.3
	add_child(arm)
	for side in [-1.0, 1.0]:
		arm.add_child(_jet(side))


## Wasserstrahl einer Duese: viele kleine Tropfen, die im Bogen zu Boden fallen.
func _jet(side: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 0.55
	p.local_coords = false
	var drop := SphereMesh.new()
	drop.radius = 0.025
	drop.height = 0.05
	p.mesh = drop
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.9, 1.0, 0.7)
	m.roughness = 0.1
	p.material_override = m
	p.direction = Vector3(side, 0.35, 0)
	p.spread = 3.0
	p.initial_velocity_min = 4.6
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.8, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _process(delta: float) -> void:
	angle = fmod(angle + SPEED * delta, TAU)
	arm.rotation.y = angle
	hit_cd = maxf(0.0, hit_cd - delta)
	if game == null or not game.is_playing() or game.luna == null or hit_cd > 0.0:
		return
	if is_wet(game.luna.global_position):
		hit_cd = COOLDOWN
		game.splash(self)


## Steht eine Position gerade in einem der beiden Strahlen?
func is_wet(pos: Vector3) -> bool:
	var to := pos - global_position
	if absf(to.y) > 0.8:
		return false
	to.y = 0.0
	var d := to.length()
	if d < 0.3 or d > RANGE:
		return false
	# Richtung des Arms (lokal +X) nach der Drehung um angle
	var jet := Vector3(cos(angle), 0, -sin(angle))
	return absf(jet.dot(to / d)) > cos(HALF_WIDTH)
