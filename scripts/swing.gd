class_name Schaukel
extends Node3D
## Schaukel auf dem Spielplatz: Gestell quer zur Karte, der Sitz pendelt entlang z hin und her.
## Ist der Sitz unten und Luna genau darunter, schubst er sie weg (ein Herz).

const Models := preload("res://scripts/models.gd")
const PIVOT_H := 2.2        # Hoehe der Querstange
const ROPE := 1.85          # Seillaenge bis zum Sitz
const AMPLITUDE := 0.85     # groesster Ausschlag (Radiant)
const SPEED := 1.7          # Pendeltempo
const HIT_RADIUS := 0.5     # so nah muss Luna am Sitz sein
const LOW := 0.7            # nur wenn der Sitz tiefer haengt als das, trifft er
const COOLDOWN := 1.5

var game: Node
var seat: Node3D
var phase := 0.0
var swing_angle := 0.0
var hit_cd := 0.0


func setup(g: Node, start_phase: float) -> void:
	game = g
	phase = start_phase
	var wood := Color("8a5a32")
	# Gestell: zwei A-Boecke links und rechts, Querstange oben
	for side in [-1.0, 1.0]:
		for lean in [-1.0, 1.0]:
			# Bein schraeg gestellt: unten bei z = lean * 0.8, oben bei z = 0 unter der Querstange
			Models.part(self, Models.cyl(0.04, 0.05, 2.35), wood, Vector3(side * 0.75, PIVOT_H * 0.5, lean * 0.4),
				Vector3(-lean * 0.35, 0, 0))
	Models.part(self, Models.cyl(0.05, 0.05, 1.6), wood, Vector3(0, PIVOT_H, 0), Vector3(0, 0, PI * 0.5))
	seat = Node3D.new()
	seat.position.y = PIVOT_H
	add_child(seat)
	for side in [-1.0, 1.0]:
		Models.part(seat, Models.cyl(0.01, 0.01, ROPE), Color("d8cbb0"), Vector3(side * 0.22, -ROPE * 0.5, 0))
	Models.part(seat, Models.box(Vector3(0.55, 0.05, 0.25)), Color("e8463c"), Vector3(0, -ROPE, 0))


func _process(delta: float) -> void:
	phase += delta * SPEED
	swing_angle = sin(phase) * AMPLITUDE
	seat.rotation.x = swing_angle
	hit_cd = maxf(0.0, hit_cd - delta)
	if game == null or not game.is_playing() or game.luna == null or hit_cd > 0.0:
		return
	var luna_pos: Vector3 = game.luna.global_position
	if hits(luna_pos):
		hit_cd = COOLDOWN
		game.swing_hits(self, seat_direction())


## Weltposition des Sitzes
func seat_position() -> Vector3:
	return global_position + Vector3(0, PIVOT_H - cos(swing_angle) * ROPE, -sin(swing_angle) * ROPE)


## In welche Richtung der Sitz gerade schwingt (fuer den Schubs)
func seat_direction() -> Vector3:
	return Vector3(0, 0, -1.0 if cos(phase) > 0.0 else 1.0)


func hits(pos: Vector3) -> bool:
	var s := seat_position()
	if s.y - global_position.y > LOW:
		return false
	return Vector2(pos.x - s.x, pos.z - s.z).length() < HIT_RADIUS
