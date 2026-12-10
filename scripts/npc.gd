class_name NPC
extends Node3D
## Figur mit Aufgabe: Woelkchen (Bernhardiner-Pluesch), Luni (grosser, etwas aelterer Pluesch-Labrador)
## Haselnuss (Eichhoernchen), Hüpfer (Pluesch-Frosch) oder Schnecki (Schnecke).
## Schnecki wird begleitet: Sie kriecht ihren Weg zum Salat nur, solange Luna in der Naehe ist,
## und verkriecht sich kurz in ihr Haus, wenn eine Ameise sie erwischt.
## Kommt Luna nah heran, erzaehlt die Figur ihre Aufgabe. Bringt Luna den gesuchten Gegenstand,
## bedankt sie sich und gibt eine Belohnung. Luni kommt danach als Begleiter mit.

const Models := preload("res://scripts/models.gd")
const TALK_RADIUS := 1.9
const FOLLOW_SPEED := 1.7
## Hoehe des Namensschilds und der Sprechblase ueber dem Boden
const TAG_HEIGHT := {"Luni": 1.0, "Wölkchen": 1.65, "Haselnuss": 0.8, "Hüpfer": 0.75, "Schnecki": 0.6,
	"Kapitän Quietsch": 0.75, "Knöpfchen": 0.7, "Quaki": 0.8}
const TALK_HEIGHT := {"Luni": 1.15, "Wölkchen": 1.9, "Haselnuss": 0.95, "Hüpfer": 0.9, "Schnecki": 0.75,
	"Kapitän Quietsch": 0.9, "Knöpfchen": 0.85, "Quaki": 0.95}
const ESCORT_SPEED := 0.45      # so schnell kriecht Schnecki
const ESCORT_RADIUS := 3.0      # nur wenn Luna naeher ist, kriecht sie weiter
const HIDE_TIME := 3.5          # so lange bleibt sie nach einem Ameisenbiss im Haus

var who := "Luni"
var game: Node
var model: Node3D
var tag: Label3D
var talked := false
var done := false
var following := false
var t := 0.0
var talk_cd := 0.0
var escorting := false          # Schnecki ist unterwegs zum Salat
var escort_path: Array = []     # Wegpunkte (Weltpositionen)
var path_i := 0
var hide_t := 0.0


func setup(w: String, g: Node) -> void:
	who = w
	game = g
	match w:
		"Luni":
			model = Models.luni()
		"Haselnuss":
			model = Models.squirrel()
		"Hüpfer":
			model = Models.frog()
		"Schnecki":
			model = Models.snail()
		"Kapitän Quietsch":
			model = Models.captain_duck()
		"Knöpfchen":
			model = Models.plush_controller()
		"Quaki":
			model = Models.duck()
		_:
			model = Models.woelkchen()
	add_child(model)
	tag = Label3D.new()
	tag.text = w
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 48
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.modulate = Color("ffe1a8")
	tag.position.y = TAG_HEIGHT.get(w, 1.2)
	tag.visibility_range_begin = 1.2
	add_child(tag)


func _process(delta: float) -> void:
	t += delta
	talk_cd = maxf(0.0, talk_cd - delta)
	# Atmen bzw. leichtes Wippen
	var breath := 1.0 + sin(t * (1.6 if who == "Luni" else 1.0)) * 0.02
	model.scale = Vector3(1.0, breath, 1.0)
	if following:
		_follow(delta)
	if escorting or (game != null and game.quest().get("escort", false) and talked):
		_escort(delta)
		return
	if game == null or not game.is_playing() or game.luna == null:
		return
	var d: Vector3 = game.luna.global_position - global_position
	d.y = 0.0
	if d.length() > TALK_RADIUS:
		return
	# zu Luna drehen
	var yaw := atan2(-d.x, -d.z)
	model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, 3.0 * delta))
	if done or talk_cd > 0.0:
		return
	if game.quest().get("escort", false):
		if not talked:
			talked = true
			talk_cd = 4.0
			game.quest_ask(self)
			start_escort()
		return
	if game.carrying == game.quest_item():
		done = true
		game.quest_deliver(self)
	elif not talked:
		talked = true
		talk_cd = 4.0
		game.quest_ask(self)


## Knöpfchen leuchtet, wenn die Batterien drin sind.
func glow() -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("7fd8ff")
	light.light_energy = 1.6
	light.omni_range = 4.0
	light.position.y = 0.6
	add_child(light)


## Weg zum Salat berechnen und losgehen (nur Schnecki).
func start_escort() -> void:
	if game.level.salad_pos == null:
		return
	escort_path = game.level.find_path(global_position, game.level.salad_pos)
	path_i = 0
	escorting = true


## Schnecki kriecht, solange Luna nah genug ist und keine Ameise sie erschreckt hat.
func _escort(delta: float) -> void:
	if done or not escorting:
		return
	if hide_t > 0.0:
		hide_t -= delta
		# im Haus verkrochen: flach und klein
		model.scale = Vector3(1.0, 0.55, 0.8)
		return
	if game == null or not game.is_playing() or game.luna == null:
		return
	var d: Vector3 = game.luna.global_position - global_position
	d.y = 0.0
	if d.length() > ESCORT_RADIUS:
		if talk_cd <= 0.0:
			talk_cd = 6.0
			game.say(self, who, "Luna? Warte auf mich!", talk_height())
		return
	if path_i >= escort_path.size():
		arrive()
		return
	var target: Vector3 = escort_path[path_i]
	var to := target - global_position
	var flat_to := Vector3(to.x, 0, to.z)
	if flat_to.length() < 0.08:
		path_i += 1
		return
	var step := minf(ESCORT_SPEED * delta, flat_to.length())
	global_position += flat_to.normalized() * step
	global_position.y = lerpf(global_position.y, target.y, minf(1.0, 6.0 * delta))
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-flat_to.x, -flat_to.z), minf(1.0, 4.0 * delta))


## Am Salat angekommen: Aufgabe erledigt.
func arrive() -> void:
	if done:
		return
	done = true
	escorting = false
	game.quest_deliver(self)


## Eine Ameise hat Schnecki erwischt.
func scare() -> void:
	if hide_t > 0.0 or done:
		return
	hide_t = HIDE_TIME
	game.say(self, who, "Iiih, eine Ameise! Ich verkrieche mich in mein Haus!", talk_height())


## Kann eine Ameise Schnecki gerade aergern?
func is_target() -> bool:
	return escorting and not done and hide_t <= 0.0


## Hoehe der Sprechblase ueber dem Boden
func talk_height() -> float:
	return TALK_HEIGHT.get(who, 1.5)


## Luni laeuft hinter Luna her (nach erledigter Aufgabe).
func _follow(delta: float) -> void:
	var luna: Node3D = game.luna
	if luna == null:
		return
	var to := luna.global_position - global_position
	var dy := to.y
	to.y = 0.0
	var d := to.length()
	if d > 7.0 or absf(dy) > 1.0:
		# zu weit weg: einfach hinter Luna auftauchen
		global_position = luna.global_position - luna.forward() * 1.0
		return
	if d > 1.2:
		var step := minf(FOLLOW_SPEED * delta, d - 1.2)
		global_position += to.normalized() * step
		global_position.y = lerpf(global_position.y, luna.global_position.y, minf(1.0, 6.0 * delta))
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-to.x, -to.z), minf(1.0, 8.0 * delta))
		model.position.y = absf(sin(t * 9.0)) * 0.05
	else:
		model.position.y = 0.0
