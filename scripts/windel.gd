class_name Windel
extends CharacterBody3D
## Schwebende Windel. Jagt Luna, sobald sie sie sieht, und klatscht gegen sie.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const CHASE_RANGE := 6.0

var kind := "windel"
var hp := 1
var max_hp := 1
var speed := 1.0
var game: Node
var model: Node3D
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
	match k:
		"stinke":
			hp = 2
			speed = 0.85
		"koenig":
			hp = 3
			speed = 0.6
		_:
			hp = 1
			speed = 1.0
	max_hp = hp
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD | Layers.ENEMY | Layers.STOOL | Layers.DOOR | Layers.GATE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.38 if k == "koenig" else 0.22
	shape.shape = s
	shape.position = Vector3(0, 0.4, 0)
	add_child(shape)
	model = Models.windel(k)
	add_child(model)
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
	model.position.y = 0.2 + sin(t * 3.0) * 0.06
	model.rotation.z = sin(t * 2.2) * 0.1
	model.scale = Vector3.ONE * (1.0 + flash * 0.4)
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
	if stun > 0.0:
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
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-look.x, -look.z), minf(1.0, 5.0 * delta))
	var reach := 0.75 if kind == "koenig" else 0.55
	if d < reach and absf(dy) < 0.8 and hit_cd <= 0.0 and stun <= 0.0:
		hit_cd = 1.6
		game.windel_hits(self)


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
