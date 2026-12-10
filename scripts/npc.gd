class_name NPC
extends Node3D
## Figur mit Aufgabe: Woelkchen (Bernhardiner-Pluesch), Luni (grosser, etwas aelterer Pluesch-Labrador)
## oder Haselnuss (Eichhoernchen im Garten).
## Kommt Luna nah heran, erzaehlt die Figur ihre Aufgabe. Bringt Luna den gesuchten Gegenstand,
## bedankt sie sich und gibt eine Belohnung. Luni kommt danach als Begleiter mit.

const Models := preload("res://scripts/models.gd")
const TALK_RADIUS := 1.9
const FOLLOW_SPEED := 1.7
## Hoehe des Namensschilds und der Sprechblase ueber dem Boden
const TAG_HEIGHT := {"Luni": 1.0, "Wölkchen": 1.65, "Haselnuss": 0.8}
const TALK_HEIGHT := {"Luni": 1.15, "Wölkchen": 1.9, "Haselnuss": 0.95}

var who := "Luni"
var game: Node
var model: Node3D
var tag: Label3D
var talked := false
var done := false
var following := false
var t := 0.0
var talk_cd := 0.0


func setup(w: String, g: Node) -> void:
	who = w
	game = g
	match w:
		"Luni":
			model = Models.luni()
		"Haselnuss":
			model = Models.squirrel()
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
	if game.carrying == game.quest_item():
		done = true
		game.quest_deliver(self)
	elif not talked:
		talked = true
		talk_cd = 4.0
		game.quest_ask(self)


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
