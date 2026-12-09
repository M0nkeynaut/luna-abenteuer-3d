extends SceneTree
## Spielt die Regeln in Echtzeit durch (Physik laeuft mit, nur ohne Fenster):
##   godot --headless --path . -s tests/test_game.gd
##
## Kamera-Richtung in den Tests: yaw -90 Grad, dann ist "vorwaerts" +X (nach rechts auf der Karte)
## und "rechts" +Z (nach unten auf der Karte).

const PLAY := 2
const EVENT := 4
const WIN := 5

var main: Node
var failures := 0
var steps: Array = []
var cur := -1
var frame := 0
var pressed: Array = []


func _initialize() -> void:
	seed(42)
	Engine.max_fps = 60
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	steps = [
		{"name": "Hocker an die Tür schieben öffnet sie", "frames": 400, "press": ["move_forward"],
			"setup": func() -> void: _start(0); _place(3, 5),
			"check": func() -> bool: return main.level.doors[0].is_open and main.level.stools[0].fallen},
		{"name": "Fläschchen aufheben", "frames": 70, "press": ["move_right"],
			"setup": func() -> void: _start(0); _place(3, 3),
			"check": func() -> bool: return main.stats["flaschen"] == 1},
		{"name": "Windel klatscht gegen Luna", "frames": 200, "press": [],
			"setup": func() -> void: _start(0, true); _place(11, 2),
			"check": func() -> bool: return main.hearts < 3},
		{"name": "Strampeln trifft auch eine Windel hinter Luna", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(0, true)
				_place(11, 2)
				var w: Node3D = main.level.windeln[0]
				w.global_position = main.luna.global_position + Vector3(-0.95, 0, 0)
				main.luna.yaw = -PI * 0.5
				main.luna_kick(),
			"check": func() -> bool: return main.level.windeln.is_empty() and main.stats["windeln"] == 1},
		{"name": "Linke Maustaste ist Strampeln", "frames": 1, "press": [],
			"setup": func() -> void: pass,
			"check": func() -> bool:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = true
				return ev.is_action("kick")},
		{"name": "Aufgehobene Rassel ist in Lunas Hand", "frames": 60, "press": ["move_left"],
			"setup": func() -> void: _start(1); _place(2, 3),
			"check": func() -> bool: return main.has_rattle and main.luna.find_child("rassel_in_hand", true, false) != null},
		{"name": "Mit der Rassel fliegt die Stinkewindel mit einem Schlag weg", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(1, true)
				_place(14, 8)
				main.has_rattle = true
				main.luna.hold_rattle()
				var stinke: Node3D = null
				for w in main.level.windeln:
					if w.kind == "stinke":
						stinke = w
				main.level.windeln = [stinke]
				stinke.global_position = main.luna.global_position + Vector3(0, 0, 1.35)
				main.luna_kick(),
			"check": func() -> bool: return main.level.windeln.is_empty()},
		{"name": "Mama entdeckt Luna vor sich", "frames": 120, "press": [],
			"setup": func() -> void: _start(1); _place(17, 7),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "restart"},
		{"name": "Hinter Mama bleibt Luna unentdeckt", "frames": 120, "press": [],
			"setup": func() -> void: _start(1); _place(8, 8),
			"check": func() -> bool: return main.state == PLAY},
		{"name": "Dreimal rütteln öffnet das Gitter, Papa horcht", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(2)
				_place(10, 4)
				main.luna.global_position.z += 0.75
				main.luna.yaw = PI
				for i in 3:
					main.luna_kick(),
			"check": func() -> bool: return main.level.gates[0].is_open and main.level.parents[0].alert > 0.0},
		{"name": "Luna krabbelt die Treppe hinunter", "frames": 160, "press": ["move_right"],
			"setup": func() -> void:
				_start(2)
				_place(10, 4)
				main.level.gates[0].rattles = 2
				main.level.gates[0].rattle(),
			"check": func() -> bool: return main.luna.global_position.y < -0.4},
		{"name": "Leerer Bauch kostet ein Herz", "frames": 60, "press": [],
			"setup": func() -> void: _start(0); _place(5, 9); main.hunger = 0.3,
			"check": func() -> bool: return main.hearts == 2},
		{"name": "Ausgang führt ins nächste Level", "frames": 90, "press": ["move_forward"],
			"setup": func() -> void: _start(0); _place(18, 7),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		{"name": "Kuschelplatz erreicht", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _start(3); _place(13, 3),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "win"},
	]


func _start(level: int, keep_windeln: bool = false) -> void:
	main.start_game(level)
	main.state = PLAY
	if not keep_windeln:
		for w in main.level.windeln:
			w.queue_free()
		main.level.windeln.clear()


func _place(x: int, y: int) -> void:
	main.luna.global_position = main.level.tile_pos(x, y) + Vector3(0, 0.05, 0)
	main.luna.velocity = Vector3.ZERO
	main.rig.yaw = -PI * 0.5


func _process(_delta: float) -> bool:
	if cur >= 0 and frame < steps[cur].frames:
		frame += 1
		return false
	for a in pressed:
		Input.action_release(a)
	pressed = []
	if cur >= 0:
		var ok: bool = steps[cur].check.call()
		if ok:
			print("  ok     ", steps[cur].name)
		else:
			failures += 1
			print("  FEHLER ", steps[cur].name, "  (Zustand %d, Luna %s, Herzen %d)" % [main.state, main.luna.global_position, main.hearts])
	cur += 1
	if cur >= steps.size():
		print("FERTIG: %d Fehler" % failures)
		quit(1 if failures > 0 else 0)
		return true
	steps[cur].setup.call()
	for a in steps[cur].press:
		Input.action_press(a)
		pressed.append(a)
	frame = 0
	return false
