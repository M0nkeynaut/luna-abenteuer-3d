class_name Windel
extends CharacterBody3D
## Schwebende Windel. Jagt Luna, sobald sie sie sieht, und klatscht gegen sie.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const CHASE_RANGE := 6.0
## Lebenspunkte, Tempo, Kollisionsradius, Reichweite fuer Treffer bei Luna
const STATS := {
	"windel": [1, 1.0, 0.22, 0.55], "stinke": [2, 0.85, 0.22, 0.55], "koenig": [3, 0.6, 0.38, 0.75],
	"strampler": [2, 0.8, 0.26, 0.6], "socke": [1, 1.3, 0.2, 0.5],
	"staubball": [2, 0.9, 0.3, 0.6], "staubchen": [1, 1.2, 0.16, 0.45],
	"hummel": [1, 1.25, 0.2, 0.55], "schlauch": [2, 0.75, 0.26, 0.6],
	"matsch": [1, 0.8, 0.24, 0.55], "ameise": [1, 1.05, 0.16, 0.45],
	"blase": [1, 0.55, 0.26, 0.55], "muecke": [1, 1.35, 0.15, 0.5],
}
const GROUND_KINDS := ["strampler", "socke", "staubball", "staubchen", "schlauch", "matsch", "ameise"]
const ROLLING_KINDS := ["staubball", "staubchen"]

var kind := "windel"
var hp := 1
var max_hp := 1
var speed := 1.0
var radius := 0.22
var reach := 0.55
var roll := 0.0
var ball_half := 0.0          # halbe Hoehe eines Staubballs (Rollpunkt)
var game: Node
var model: Node3D
var facing: Node3D            # wird zur Blickrichtung gedreht
var roll_pivot: Node3D        # nur bei Staubbaellen: Drehpunkt in der Mitte
var home := Vector3.ZERO
var wander_to := Vector3.ZERO
var wander_t := 0.0
var hit_cd := 0.0
var stun := 0.0
var flash := 0.0
var knock := Vector3.ZERO
var t := 0.0
var hp_label: Label3D


func setup(k: String, g: Node) -> void:
	kind = k
	game = g
	t = randf() * TAU
	var stats: Array = STATS.get(k, STATS["windel"])
	hp = stats[0]
	speed = stats[1]
	radius = stats[2]
	reach = stats[3]
	max_hp = hp
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD | Layers.ENEMY | Layers.STOOL | Layers.DOOR | Layers.GATE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	shape.shape = s
	shape.position = Vector3(0, maxf(radius, 0.25), 0)
	add_child(shape)
	model = Models.enemy(k)
	if k in ROLLING_KINDS:
		# Staubbaelle rollen um ihre Mitte: Blickrichtung -> Rollpunkt in halber Hoehe -> Modell.
		# (Das Modell selbst hat seinen Ursprung unten; um den gedreht, taucht es in den Boden.)
		ball_half = maxf(Models.measure(model).size.y * 0.5, 0.05)
		facing = Node3D.new()
		add_child(facing)
		roll_pivot = Node3D.new()
		roll_pivot.position.y = ball_half
		facing.add_child(roll_pivot)
		roll_pivot.add_child(model)
		model.position.y = -ball_half
	else:
		add_child(model)
		facing = model
	if k == "stinke":
		var puff := CPUParticles3D.new()
		puff.amount = 10
		puff.lifetime = 1.6
		var ball := SphereMesh.new()
		ball.radius = 0.05
		ball.height = 0.1
		puff.mesh = ball
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.albedo_color = Color(0.55, 0.75, 0.25, 0.5)
		puff.material_override = pm
		puff.direction = Vector3.UP
		puff.spread = 25.0
		puff.gravity = Vector3(0, 0.3, 0)
		puff.initial_velocity_min = 0.15
		puff.initial_velocity_max = 0.3
		puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		puff.emission_sphere_radius = 0.15
		puff.position.y = 0.6
		add_child(puff)
	if max_hp > 1:
		hp_label = Label3D.new()
		hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hp_label.font_size = 72
		hp_label.pixel_size = 0.004
		hp_label.outline_size = 12
		hp_label.modulate = Color("ff5d7a")
		hp_label.position.y = 1.25 if k == "koenig" else 0.85
		add_child(hp_label)
		_update_label()


func _update_label() -> void:
	if hp_label != null:
		hp_label.text = "♥".repeat(maxi(hp, 0)) + "♡".repeat(maxi(max_hp - hp, 0))


func _physics_process(delta: float) -> void:
	t += delta
	hit_cd -= delta
	flash = maxf(0.0, flash - delta)
	model.scale = Vector3.ONE
	_animate_body(delta)
	model.scale *= 1.0 + flash * 0.4
	if not game.is_playing():
		return
	var luna: Node3D = game.luna
	var to := luna.global_position - global_position
	var dy := to.y
	to.y = 0.0
	var d := to.length()
	var v := Vector3.ZERO
	var eye := global_position + Vector3(0, 0.4, 0)
	stun = maxf(0.0, stun - delta)
	# Vor Luni haben die dreckigen Babykleider Angst: sie fliehen und greifen nicht an.
	var fleeing := false
	var dog: Node3D = game.companion_node()
	if dog != null and kind in ["strampler", "socke"]:
		var from_dog := global_position - dog.global_position
		from_dog.y = 0.0
		if from_dog.length() < 3.0:
			fleeing = true
			v = from_dog.normalized() * speed * 1.3
	# Ameisen wollen Schnecki aergern, solange sie unterwegs ist
	var snail: Node3D = game.escort_node() if kind == "ameise" else null
	if fleeing:
		pass
	elif snail != null and stun <= 0.0:
		var to_snail := snail.global_position - global_position
		to_snail.y = 0.0
		if to_snail.length() < 0.5:
			snail.scare()
			retreat(-to_snail)
		else:
			v = to_snail.normalized() * speed
	elif stun > 0.0:
		# benommen oder auf dem Rueckzug: nicht jagen
		v = Vector3.ZERO
	elif d < CHASE_RANGE and absf(dy) < 1.0 and game.can_see(eye, luna.global_position + Vector3(0, 0.25, 0)):
		v = to / maxf(d, 0.001) * speed
	else:
		wander_t -= delta
		if wander_t <= 0.0:
			wander_to = home + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
			wander_t = randf_range(2.0, 4.0)
		var w := wander_to - global_position
		w.y = 0.0
		if w.length() > 0.2:
			v = w.normalized() * speed * 0.4
	velocity = v + knock
	knock = knock.move_toward(Vector3.ZERO, 6.0 * delta)
	move_and_slide()
	var look := v if v.length() > 0.05 else to
	if look.length() > 0.05:
		facing.rotation.y = lerp_angle(facing.rotation.y, atan2(-look.x, -look.z), minf(1.0, 5.0 * delta))
	roll += Vector3(velocity.x, 0, velocity.z).length() * delta / maxf(ball_half, 0.1)
	# Ameisen auf dem Weg zu Schnecki lassen Luna in Ruhe
	if d < reach and absf(dy) < 0.8 and hit_cd <= 0.0 and stun <= 0.0 and not fleeing and snail == null:
		hit_cd = 1.6
		game.windel_hits(self)


## Bewegung je Art: Windeln schweben, Strampler huepfen, Socken zappeln, Staubbaelle rollen.
func _animate_body(_delta: float) -> void:
	match kind:
		"strampler":
			var hop := absf(sin(t * 5.0))
			model.position.y = hop * 0.18
			model.scale = Vector3(1.0 + (1.0 - hop) * 0.08, 1.0 - (1.0 - hop) * 0.1, 1.0)
			model.rotation.z = sin(t * 5.0) * 0.08
		"socke":
			model.position.y = 0.02 + absf(sin(t * 7.0)) * 0.05
			model.rotation.z = sin(t * 9.0) * 0.25
		"staubball", "staubchen":
			facing.position.y = absf(sin(t * 6.0)) * 0.03
			roll_pivot.rotation.x = -roll
		"hummel":
			# fliegt hoeher als die Windeln und brummt hin und her
			model.position.y = 0.45 + sin(t * 5.0) * 0.08
			model.position.x = sin(t * 3.1) * 0.05
			model.rotation.z = sin(t * 11.0) * 0.12
		"matsch":
			# wabbelt
			var wob := sin(t * 6.0)
			model.scale = Vector3(1.0 + wob * 0.1, 1.0 - wob * 0.1, 1.0 + wob * 0.1)
		"ameise":
			model.position.y = absf(sin(t * 14.0)) * 0.02
		"blase":
			# schwebt und wabbelt sanft
			model.position.y = 0.15 + sin(t * 1.6) * 0.12
			var wob := sin(t * 3.0) * 0.05
			model.scale = Vector3(1.0 + wob, 1.0 - wob, 1.0 + wob)
		"muecke":
			model.position.y = 0.35 + sin(t * 9.0) * 0.06
		"schlauch":
			# schlaengelt sich am Boden
			model.position.y = 0.02
			model.rotation.z = sin(t * 6.0) * 0.15
			model.scale = Vector3(1.0 + sin(t * 6.0) * 0.06, 1.0, 1.0 - sin(t * 6.0) * 0.06)
		_:
			model.position.y = 0.2 + sin(t * 3.0) * 0.06
			model.rotation.z = sin(t * 2.2) * 0.1


## Nach einem Treffer bei Luna kurz zurueckweichen.
func retreat(dir: Vector3) -> void:
	knock = Vector3(dir.x, 0, dir.z).normalized() * 1.6
	stun = 1.3


## Gibt true zurueck, wenn die Windel weg ist.
func take_hit(dmg: int, from_dir: Vector3) -> bool:
	hp -= dmg
	flash = 0.35
	knock = Vector3(from_dir.x, 0, from_dir.z).normalized() * 5.0
	stun = 1.2
	hit_cd = maxf(hit_cd, 1.0)
	_update_label()
	return hp <= 0
