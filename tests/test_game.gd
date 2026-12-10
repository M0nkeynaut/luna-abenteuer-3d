extends SceneTree
## Spielt die Regeln in Echtzeit durch (Physik laeuft mit, nur ohne Fenster):
##   godot --headless --path . -s tests/test_game.gd
##
## Kamera-Richtung in den Tests: yaw -90 Grad, dann ist "vorwaerts" +X (nach rechts auf der Karte),
## "rechts" +Z (nach unten auf der Karte), "links" -Z (nach oben) und "zurueck" -X (nach links).
## Levels: 0 Schlafzimmer, 1 grosses Zimmer, 2 Dachboden, 3 Treppenhaus, 4 Keller, 5 Wohnzimmer, 6 Garten.

const Models := preload("res://scripts/models.gd")
const GuardScript := preload("res://scripts/guard_dog.gd")
const PLAY := 2
const EVENT := 4
const WIN := 5

var main: Node
var failures := 0
var steps: Array = []
var cur := -1
var frame := 0
var pressed: Array = []
var dog_report := {}


func _initialize() -> void:
	seed(42)
	Engine.max_fps = 60
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	steps = [
		{"name": "Hocker an die Tür schieben öffnet sie", "frames": 180, "press": ["move_right"],
			"setup": func() -> void: _start(0); _place(4, 4),
			"check": func() -> bool: return main.level.doors[0].is_open and main.level.stools[0].fallen},
		{"name": "Fläschchen aufheben", "frames": 70, "press": ["move_right"],
			"setup": func() -> void: _start(0); _place(3, 3),
			"check": func() -> bool: return main.stats["flaschen"] == 1},
		{"name": "Windel klatscht gegen Luna", "frames": 200, "press": [],
			"setup": func() -> void: _start(0, true); _only("windel"); _place(9, 4),
			"check": func() -> bool: return main.hearts < 3},
		{"name": "Strampeln trifft auch eine Windel hinter Luna", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(0, true)
				_only("windel")
				main.has_rattle = false
				_place(9, 4)
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(-0.95, 0, 0)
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
		{"name": "Rassel im Bad landet in Lunas Hand", "frames": 60, "press": ["move_left"],
			"setup": func() -> void: _start(0); _place(12, 4),
			"check": func() -> bool: return main.has_rattle and main.luna.find_child("rassel_in_hand", true, false) != null},
		{"name": "Mit der Rassel fliegt die Stinkewindel mit einem Schlag weg", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(0, true)
				_only("stinke")
				_place(18, 4)
				main.has_rattle = true
				main.luna.hold_rattle()
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(0, 0, 1.35)
				main.luna_kick(),
			"check": func() -> bool: return main.level.windeln.is_empty()},
		{"name": "Mama entdeckt Luna im Flur", "frames": 120, "press": [],
			"setup": func() -> void: _start(0); _place(12, 8),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "restart"},
		{"name": "Hinter Mama bleibt Luna unentdeckt", "frames": 120, "press": [],
			"setup": func() -> void: _start(0); _place(20, 7),
			"check": func() -> bool: return main.state == PLAY},
		{"name": "Gitter aufschlagen, Mama horcht", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(0)
				main.has_rattle = false
				_place(4, 8)
				main.luna.global_position.z += 0.4
				for i in 3:
					main.luna_kick(),
			"check": func() -> bool: return main.level.gates[0].is_open and main.level.parents[0].alert > 0.0},
		{"name": "Treppe hinauf: Luna steigt und wird hungrig", "frames": 200, "press": ["move_right"],
			"setup": func() -> void:
				_start(0)
				main.level.parents.clear()
				_place(4, 8)
				main.level.gates[0].rattle(3),
			"check": func() -> bool: return main.luna.global_position.y > 0.6 and main.MAX_HUNGER - main.hunger > 2.8},
		{"name": "Ausgang oben an der Treppe führt weiter", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _start(0); main.level.parents.clear(); _place(4, 12),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		{"name": "Grosser Staubball zerfällt in zwei kleine", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(1, true)
				_only("staubball")
				_place(8, 9)
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(0.8, 0, 0)
				main.luna_kick(),
			"check": func() -> bool:
				var small := 0
				for w in main.level.windeln:
					if w.kind == "staubchen":
						small += 1
				return small == 2},
		{"name": "Rollender Staubball bleibt über dem Boden", "frames": 90, "press": [],
			"setup": func() -> void:
				_start(1, true)
				_only("staubball")
				_place(8, 9)
				var w: Node3D = main.level.windeln[0]
				w.global_position = main.luna.global_position + Vector3(3.0, 0, 0)
				w.knock = Vector3(-1.5, 0, 0),
			"check": func() -> bool:
				var w: Node3D = main.level.windeln[0]
				var boxes: Array = []
				Models._collect_aabbs(w.model, w.model.get_parent().global_transform, boxes)
				var low := 999.0
				for b in boxes:
					low = minf(low, (b as AABB).position.y)
				print("         (Staubball: gerollt %.1f rad, tiefster Punkt %.3f m über dem Boden)" % [w.roll, low - w.global_position.y])
				return w.roll > 1.0 and low - w.global_position.y > -0.08},
		{"name": "Ohne Luzie bleibt der Dachboden zu", "frames": 60, "press": ["move_back"],
			"setup": func() -> void: _start(2); main.has_luzie = false; _place(2, 8),
			"check": func() -> bool: return main.state == PLAY and main.level_index == 2},
		{"name": "Luzie aufheben, sie sitzt auf Lunas Rücken", "frames": 60, "press": ["move_left"],
			"setup": func() -> void: _start(2); main.has_luzie = false; _place(13, 2),
			"check": func() -> bool: return main.has_luzie and main.luna.find_child("luzie_auf_dem_ruecken", true, false) != null},
		{"name": "Mit Luzie geht es die Treppe runter", "frames": 60, "press": ["move_back"],
			"setup": func() -> void: _start(2); main.has_luzie = true; _place(2, 8),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		{"name": "Treppenhaus: erste Treppe hinunter", "frames": 180, "press": ["move_right"],
			"setup": func() -> void:
				_start(3)
				_place(2, 3)
				for g in main.level.gates:
					g.rattle(3),
			"check": func() -> bool: return main.luna.global_position.y < 6.2},
		{"name": "Ohne Schmusedecke bleibt die Kellertreppe zu", "frames": 60, "press": ["move_forward"],
			"setup": func() -> void: _start(4); main.has_decke = false; main.level.parents.clear(); _place(12, 1),
			"check": func() -> bool: return main.state == PLAY and main.level_index == 4},
		{"name": "Schmusedecke in der Waschküche aufheben", "frames": 60, "press": ["move_back"],
			"setup": func() -> void: _start(4); main.has_decke = false; _place(2, 12),
			"check": func() -> bool: return main.has_decke},
		{"name": "Leerer Bauch kostet ein Herz", "frames": 60, "press": [],
			"setup": func() -> void: _start(0); _place(18, 12); main.hunger = 0.3,
			"check": func() -> bool: return main.hearts == 2},
		{"name": "Wachhund taucht nur doppelt so weit weg auf, wie er sieht", "frames": 1, "press": [],
			"setup": func() -> void:
				dog_report = {"min": 999.0, "levels": 0}
				for lv in 6:
					_start(lv)
					var spawned := false
					for k in 8:
						if main.spawn_guard_dog():
							spawned = true
							var d: float = main.dog.global_position.distance_to(main.luna.global_position)
							dog_report.min = minf(dog_report.min, d)
							main.dog.queue_free()
							main.dog = null
					if spawned:
						dog_report.levels += 1,
			"check": func() -> bool:
				print("         (Wachhund: in %d von 6 Stockwerken aufgetaucht, nächster Abstand %.1f m, nötig %.1f m)" % [dog_report.levels, dog_report.min, 2.0 * GuardScript.RANGE])
				return dog_report.levels >= 4 and dog_report.min >= 2.0 * GuardScript.RANGE},
		{"name": "Wachhund sieht Luna und bellt Alarm", "frames": 60, "press": [],
			"setup": func() -> void:
				_start(1)
				main.level.parents.clear()
				_place(9, 11)
				_dog_at(6, 11, -PI * 0.5),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "restart" and _said("Wachhund")},
		{"name": "Hinter dem Wachhund bleibt Luna unentdeckt", "frames": 150, "press": [],
			"setup": func() -> void:
				_start(1)
				main.level.parents.clear()
				_place(3, 11)
				_dog_at(6, 11, -PI * 0.5),
			"check": func() -> bool: return main.state == PLAY},
		{"name": "Ganz nah hört der Wachhund Luna auch von hinten", "frames": 10, "press": [],
			"setup": func() -> void:
				_start(1)
				main.level.parents.clear()
				_place(6, 11)
				main.luna.global_position.x -= 0.8
				_dog_at(6, 11, -PI * 0.5),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "restart"},
		{"name": "Wölkchen erzählt ihre Aufgabe in einer Sprechblase", "frames": 30, "press": [],
			"setup": func() -> void: _start(1); _place(19, 9),
			"check": func() -> bool: return main.quest_asked and _said("Wölkchen")},
		{"name": "Wölkchens Halstuch aufheben, Luna trägt es", "frames": 60, "press": ["move_left"],
			"setup": func() -> void: _start(1); main.has_star = false; _place(4, 2),
			"check": func() -> bool: return main.carrying == "halstuch" and main.luna.find_child("traegt", true, false) != null},
		{"name": "Halstuch zu Wölkchen: Dank und Leuchtstern", "frames": 30, "press": [],
			"setup": func() -> void:
				main.state = PLAY
				_place(19, 9),
			"check": func() -> bool: return main.quest_done and main.has_star and main.luna.get_node_or_null("leuchtstern") != null},
		{"name": "Lunis Ball abgeben: Luni begleitet Luna", "frames": 30, "press": [],
			"setup": func() -> void:
				_start(4)
				main.level.parents.clear()
				main.carrying = "tennisball"
				_place(20, 6),
			"check": func() -> bool: return main.quest_done and main.companion_node() != null},
		{"name": "Dreckige Babykleider fliehen vor Luni", "frames": 40, "press": [],
			"setup": func() -> void:
				_start(4, true)
				main.level.parents.clear()
				_only("strampler")
				_place(5, 10)
				main.carrying = "tennisball"
				main.quest_deliver(main.level.npcs[0])
				main.level.npcs[0].global_position = main.luna.global_position
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(1.0, 0, 0),
			"check": func() -> bool:
				var d: Vector3 = main.level.windeln[0].global_position - main.luna.global_position
				return main.hearts == 3 and d.length() > 1.3},
		{"name": "Ohne Fernbedienung zählt der Kuschelplatz nicht", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _start(5); _place(16, 3),
			"check": func() -> bool: return main.state == PLAY},
		{"name": "Fernbedienung auf den Couchtisch legen", "frames": 30, "press": [],
			"setup": func() -> void:
				_start(5)
				main.carrying = "fernbedienung"
				_place(16, 3),
			"check": func() -> bool: return main.quest_done and main.carrying == ""},
		{"name": "Danach Kuschelplatz erreicht", "frames": 90, "press": ["move_right"],
			"setup": func() -> void:
				main.state = PLAY
				_place(16, 3),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		{"name": "Nach dem Kuscheln geht es am nächsten Morgen in den Garten", "frames": 2, "press": [],
			"setup": func() -> void: main._finish_event(),
			"check": func() -> bool: return main.level_index == 6 and main.state == 1 and main.level.outdoor},
		{"name": "Garten: Tageslicht, fünf Nüsse, drei Rasensprenger, Mähroboter, Haselnuss", "frames": 2, "press": [],
			"setup": func() -> void: _start(6),
			"check": func() -> bool:
				var nuts := 0
				for pk in main.level.pickups:
					if pk.kind == "Q":
						nuts += 1
				return main.level.light_mode == "day" and nuts == 5 and main.level.sprinklers.size() == 3 \
					and main.level.mowers.size() == 1 and main.level.npcs[0].who == "Haselnuss"},
		{"name": "Eine Nuss aufheben zählt mit, Luna trägt noch nichts", "frames": 70, "press": ["move_forward"],
			"setup": func() -> void: _start(6); _place(22, 4),
			"check": func() -> bool: return main.quest_have == 1 and main.carrying == ""},
		{"name": "Mit der fünften Nuss trägt Luna die Nüsse", "frames": 70, "press": ["move_forward"],
			"setup": func() -> void: _start(6); main.quest_have = 4; _place(22, 4),
			"check": func() -> bool: return main.quest_have == 5 and main.carrying == "haselnuss"},
		{"name": "Ohne Nüsse zählt die Picknickdecke nicht", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _start(6); main.level.mowers.clear(); _place(20, 12),
			"check": func() -> bool: return main.state == PLAY and _said("Mama")},
		{"name": "Nüsse zu Haselnuss: Dank und ein Herz extra", "frames": 30, "press": [],
			"setup": func() -> void:
				_start(6)
				main.quest_have = 5
				main.carrying = "haselnuss"
				_place(21, 9),
			"check": func() -> bool: return main.quest_done and main.carrying == "" and main.hearts == 4 and _said("Haselnuss")},
		{"name": "Danach Picknickdecke erreicht: weiter zum Spielplatz", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _place(20, 12),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		{"name": "Im Strahl des Rasensprengers wird Luna nass", "frames": 3, "press": [],
			"setup": func() -> void:
				_start(6)
				var spr: Node3D = main.level.sprinklers[0]
				spr.angle = 0.0
				main.luna.global_position = spr.global_position + Vector3(1.2, 0.1, 0),
			"check": func() -> bool: return main.hearts == 2},
		{"name": "Neben dem Strahl bleibt Luna trocken", "frames": 3, "press": [],
			"setup": func() -> void:
				_start(6)
				var spr: Node3D = main.level.sprinklers[0]
				spr.angle = PI * 0.5
				main.luna.global_position = spr.global_position + Vector3(1.2, 0.1, 0),
			"check": func() -> bool: return main.hearts == 3},
		{"name": "Mähroboter schubst Luna ins Gras", "frames": 3, "press": [],
			"setup": func() -> void:
				_start(6)
				var m: Node3D = main.level.mowers[0]
				main.luna.global_position = m.global_position + Vector3(0.4, 0.1, 0),
			"check": func() -> bool: return main.hearts == 2},
		{"name": "Hummel fliegt zu Luna und pikst", "frames": 200, "press": [],
			"setup": func() -> void: _start(6, true); _only("hummel"); _place(7, 4),
			"check": func() -> bool: return main.hearts < 3},
		{"name": "Gartenschlauch lässt sich wegstrampeln (zwei Treffer)", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(6, true)
				_only("schlauch")
				main.has_rattle = false
				_place(20, 6)
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(0.8, 0, 0)
				main.luna_kick()
				main.level.windeln[0].stun = 0.0
				main.luna_kick(),
			"check": func() -> bool: return main.level.windeln.is_empty()},
		{"name": "Goldener Schnuller wird gezählt", "frames": 70, "press": ["move_forward"],
			"setup": func() -> void: _start(0); _place(19, 1),
			"check": func() -> bool: return main.gold_found.has(0) and main.gold_found.size() == 1},
		{"name": "Nach einem Neustart liegt er nicht nochmal da", "frames": 2, "press": [],
			"setup": func() -> void: main._restart_level(),
			"check": func() -> bool:
				for pk in main.level.pickups:
					if pk.kind == "*":
						return false
				return main.gold_found.size() == 1 and main.gold_total() == 12},
		# --- Etappe 2: Spielplatz (Level 8) ---
		{"name": "Spielplatz: Hüpfer erzählt von der Schaufel", "frames": 20, "press": [],
			"setup": func() -> void: _start(7); _place(3, 4),
			"check": func() -> bool: return main.quest_asked and _said("Hüpfer")},
		{"name": "Die Schaufel ist verbuddelt und lässt sich nicht einfach aufheben", "frames": 30, "press": [],
			"setup": func() -> void: _start(7); _place(18, 10),
			"check": func() -> bool: return main.carrying == "" and main.quest_have == 0},
		{"name": "Strampeln auf dem Hügel buddelt die Schaufel aus", "frames": 30, "press": [],
			"setup": func() -> void: _start(7); _place(18, 10); main.luna_kick(),
			"check": func() -> bool: return main.carrying == "schaufel"},
		{"name": "Unter den anderen Hügeln ist nur Sand", "frames": 5, "press": [],
			"setup": func() -> void: _start(7); _place(19, 7); main.luna_kick(),
			"check": func() -> bool: return main.level.mounds.size() == 3 and main.carrying == ""},
		{"name": "Im Matsch kommt Luna kaum voran", "frames": 60, "press": ["move_forward"],
			"setup": func() -> void: _start(7); _place(3, 15); main.set_meta("p0", main.luna.global_position),
			"check": func() -> bool: return main.luna.global_position.distance_to(main.get_meta("p0")) < 0.6},
		{"name": "Schaufel zu Hüpfer: Luna bekommt den Eimer", "frames": 20, "press": [],
			"setup": func() -> void: _start(7); main.carrying = "schaufel"; _place(3, 4),
			"check": func() -> bool: return main.quest_done and main.has_eimer and _said("Hüpfer")},
		{"name": "Mit dem Eimer geht es durch den Matsch", "frames": 60, "press": ["move_forward"],
			"setup": func() -> void: _start(7); main.has_eimer = true; _place(3, 15); main.set_meta("p0", main.luna.global_position),
			"check": func() -> bool: return main.luna.global_position.distance_to(main.get_meta("p0")) > 1.1 and main.level.sand_spots.size() >= 3},
		{"name": "Leiter hinauf und Rutsche hinunter", "frames": 800, "press": ["move_right"],
			"setup": func() -> void: _start(7); _place(14, 4),
			"check": func() -> bool:
				var p: Vector3 = main.luna.global_position
				return p.z > main.level.tile_pos(14, 13).z - 0.4 and p.y < 0.3},
		{"name": "Oben auf dem Kletterturm ist Luna hoch über dem Boden", "frames": 500, "press": ["move_right"],
			"setup": func() -> void: _start(7); _place(14, 4),
			"check": func() -> bool: return main.luna.global_position.y > 1.6 or main.luna.global_position.z > main.level.tile_pos(14, 9).z},
		{"name": "Schaukel unten: Luna wird geschubst", "frames": 4, "press": [],
			"setup": func() -> void:
				_start(7)
				var sw: Node3D = main.level.swings[0]
				sw.phase = 0.0
				main.luna.global_position = sw.global_position + Vector3(0, 0.1, 0),
			"check": func() -> bool: return main.hearts < 3},
		{"name": "Schaukel oben: Luna kommt drunter durch", "frames": 6, "press": [],
			"setup": func() -> void:
				_start(7)
				var sw: Node3D = main.level.swings[0]
				sw.phase = PI * 0.5
				main.luna.global_position = sw.global_position + Vector3(0, 0.1, 0),
			"check": func() -> bool: return main.hearts == 3},
		{"name": "Matschmonster lässt sich wegstrampeln", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(7, true)
				_only("matsch")
				main.has_rattle = false
				_place(10, 12)
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(0.8, 0, 0)
				main.luna_kick(),
			"check": func() -> bool: return main.level.windeln.is_empty()},
		{"name": "Ausgang des Spielplatzes führt zum Gemüsebeet", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _start(7); main.has_eimer = true; _place(20, 15),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		# --- Etappe 2: Gemüsebeet (Level 9) ---
		{"name": "Gemüsebeet: Schnecki bittet um Begleitung", "frames": 20, "press": [],
			"setup": func() -> void: _start(8); _place(5, 11),
			"check": func() -> bool: return _snail().escorting and _said("Schnecki") and _snail().escort_path.size() > 5},
		{"name": "Ist Luna weit weg, wartet Schnecki", "frames": 60, "press": [],
			"setup": func() -> void:
				_start(8)
				_snail().start_escort()
				_snail().talked = true
				_place(20, 3)
				main.set_meta("s0", _snail().global_position),
			"check": func() -> bool: return _snail().global_position.distance_to(main.get_meta("s0")) < 0.05},
		{"name": "Mit Luna in der Nähe kriecht Schnecki los", "frames": 90, "press": [],
			"setup": func() -> void:
				_start(8)
				_snail().start_escort()
				_snail().talked = true
				_place(6, 10)
				main.set_meta("s0", _snail().global_position),
			"check": func() -> bool: return _snail().global_position.distance_to(main.get_meta("s0")) > 0.4},
		{"name": "Eine Ameise erschreckt Schnecki", "frames": 60, "press": [],
			"setup": func() -> void:
				_start(8, true)
				_only("ameise")
				_snail().start_escort()
				_snail().talked = true
				_place(6, 10)
				main.level.windeln[0].global_position = _snail().global_position + Vector3(-1.0, 0, 0),
			"check": func() -> bool: return _snail().hide_t > 0.0},
		{"name": "Ohne Schnecki am Salat zählt die Decke nicht", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _start(8); _place(20, 12),
			"check": func() -> bool: return main.state == PLAY and _said("Mama")},
		{"name": "Schnecki am Salat: Dank und ein Herz extra", "frames": 10, "press": [],
			"setup": func() -> void:
				_start(8)
				_snail().start_escort()
				_snail().talked = true
				_snail().path_i = _snail().escort_path.size()
				main.luna.global_position = _snail().global_position + Vector3(0.6, 0.1, 0),
			"check": func() -> bool: return main.quest_done and main.hearts == 4 and _said("Schnecki")},
		{"name": "Danach Picknickdecke: weiter ins Badezimmer", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _place(20, 12),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		{"name": "Schnecki findet einen Weg um die Beete herum", "frames": 1, "press": [],
			"setup": func() -> void: _start(8),
			"check": func() -> bool:
				var path: Array = main.level.find_path(_snail().global_position, main.level.salad_pos)
				return path.size() >= 18 and path[path.size() - 1].distance_to(main.level.salad_pos) < 1.0},
		# --- Etappe 3: Badezimmer (Level 10) ---
		{"name": "Bad: Kapitän Quietsch erzählt vom Stöpsel", "frames": 20, "press": [],
			"setup": func() -> void: _start(9); _place(16, 5),
			"check": func() -> bool: return main.quest_asked and _said("Kapitän Quietsch")},
		{"name": "Bad: ohne Stöpsel geht es nicht hinaus", "frames": 60, "press": ["move_right"],
			"setup": func() -> void: _start(9); _place(18, 11),
			"check": func() -> bool: return main.state == PLAY and _said("Kapitän Quietsch")},
		{"name": "Bad: Stöpsel zu Quietsch, ein Herz extra", "frames": 20, "press": [],
			"setup": func() -> void: _start(9); main.carrying = "stoepsel"; _place(16, 5),
			"check": func() -> bool: return main.quest_done and main.hearts == 4},
		{"name": "Bad: danach führt der Ausgang in den Gaming-Raum", "frames": 60, "press": ["move_right"],
			"setup": func() -> void: _place(18, 11),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "next"},
		{"name": "Bad: auf nassen Fliesen rutscht Luna weiter", "frames": 12, "press": [],
			"setup": func() -> void: _start(9); _place(12, 4); main.luna.move_vel = Vector3(0, 0, 1.5),
			"check": func() -> bool: return main.luna.move_vel.length() > 0.8},
		{"name": "Bad: auf trockenen Fliesen bleibt Luna gleich stehen", "frames": 12, "press": [],
			"setup": func() -> void: _start(9); _place(6, 2); main.luna.move_vel = Vector3(0, 0, 1.5),
			"check": func() -> bool: return main.luna.move_vel.length() < 0.2},
		{"name": "Bad: Seifenblase platzt beim Strampeln", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(9, true)
				_only("blase")
				main.has_rattle = false
				_place(6, 2)
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(0.7, 0, 0)
				main.luna_kick(),
			"check": func() -> bool: return main.level.windeln.is_empty()},
		{"name": "Bad: Seifenblase an der Nase kostet ein Herz und platzt", "frames": 60, "press": [],
			"setup": func() -> void:
				_start(9, true)
				_only("blase")
				_place(6, 2)
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(0.3, 0, 0),
			"check": func() -> bool: return main.hearts == 2 and main.level.windeln.is_empty()},
		# --- Etappe 3: Gaming-Raum (Level 11) ---
		{"name": "Gaming: Saugroboter sieht Luna und schiebt sie zurück", "frames": 50, "press": [],
			"setup": func() -> void: _start(10); _place(6, 7),
			"check": func() -> bool: return main.luna.global_position.distance_to(main.level.luna_start) < 0.6},
		{"name": "Gaming: hinter dem Saugroboter ist Luna sicher", "frames": 50, "press": [],
			"setup": func() -> void: _start(10); _place(1, 7),
			"check": func() -> bool: return main.luna.global_position.distance_to(main.level.tile_pos(1, 7)) < 0.6},
		{"name": "Gaming: Kabelsalat bremst", "frames": 1, "press": [],
			"setup": func() -> void: _start(10),
			"check": func() -> bool: return main.ground_speed(main.level.tile_pos(5, 4), Vector3.RIGHT) < 0.5},
		{"name": "Gaming: Batterien zu Knöpfchen schalten die Roboter aus", "frames": 20, "press": [],
			"setup": func() -> void: _start(10); main.quest_have = 2; main.carrying = "batterie"; _place(10, 12),
			"check": func() -> bool:
				for r in main.level.robots:
					if not r.off:
						return false
				return main.quest_done and _said("Knöpfchen")},
		{"name": "Gaming: ausgeschaltete Roboter fangen niemanden", "frames": 50, "press": [],
			"setup": func() -> void:
				_start(10)
				for r in main.level.robots:
					r.switch_off()
				_place(6, 7),
			"check": func() -> bool: return main.luna.global_position.distance_to(main.level.tile_pos(6, 7)) < 0.6},
		# --- Etappe 4: Teich (Level 12) ---
		{"name": "Teich: ins Wasser kommt Luna nicht", "frames": 90, "press": ["move_forward"],
			"setup": func() -> void: _start(11); _place(2, 8),
			"check": func() -> bool: return main.luna.global_position.x < 4.0 * 1.2 + 0.05},
		{"name": "Teich: über die Trittsteine nach Norden", "frames": 150, "press": ["move_left"],
			"setup": func() -> void: _start(11); _place(8, 13),
			"check": func() -> bool:
				var p: Vector3 = main.luna.global_position
				return p.z < main.level.tile_pos(8, 11).z and absf(p.y) < 0.3},
		{"name": "Teich: ohne Gummientchen keine Hängematte", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _start(11); _place(21, 14),
			"check": func() -> bool: return main.state == PLAY and _said("Papa")},
		{"name": "Teich: drei Gummientchen zu Quaki", "frames": 20, "press": [],
			"setup": func() -> void: _start(11); main.quest_have = 3; main.carrying = "gummientchen"; _place(3, 14),
			"check": func() -> bool: return main.quest_done and _said("Quaki")},
		{"name": "Teich: danach Picknickdecke, gewonnen", "frames": 90, "press": ["move_right"],
			"setup": func() -> void: _place(21, 14),
			"check": func() -> bool: return main.state == EVENT and main.event_action == "win"},
		{"name": "Teich: im Schlussbild liegt Luna in der Hängematte", "frames": 30, "press": [],
			"setup": func() -> void: main._show_win(),
			"check": func() -> bool:
				var d: Vector3 = main.luna.global_position - main.level.hammock_node.global_position
				return Vector2(d.x, d.z).length() < 0.3 and d.y > 0.3},
		{"name": "Teich: Mücke lässt sich wegstrampeln", "frames": 5, "press": [],
			"setup": func() -> void:
				_start(11, true)
				_only("muecke")
				main.has_rattle = false
				_place(5, 16)
				main.level.windeln[0].global_position = main.luna.global_position + Vector3(0.7, 0, 0)
				main.luna_kick(),
			"check": func() -> bool: return main.level.windeln.is_empty()},
	]


func _start(level: int, keep_windeln: bool = false) -> void:
	main.start_game(level)
	main.state = PLAY
	if not keep_windeln:
		for w in main.level.windeln:
			w.queue_free()
		main.level.windeln.clear()


## Nur Gegner einer Art im Level lassen (den ersten davon).
func _only(kind: String) -> void:
	var keep: Node3D = null
	for w in main.level.windeln:
		if w.kind == kind and keep == null:
			keep = w
		else:
			w.queue_free()
	main.level.windeln = [keep] if keep != null else []


## Wachhund auf ein Feld legen, Blick in Richtung look_yaw, Kopf startet in der Mitte des Schwenks.
func _dog_at(x: int, y: int, look_yaw: float) -> void:
	main.dog_done = true
	var d := GuardScript.new()
	d.position = main.level.tile_pos(x, y)
	main.level.add_child(d)
	d.setup(main, look_yaw)
	d.t = 0.0
	main.dog = d


## Hat diese Figur gerade eine Sprechblase?
## Schnecki im Gemuesebeet
func _snail() -> Node3D:
	for n in main.level.npcs:
		if n.who == "Schnecki":
			return n
	return null


func _said(who: String) -> bool:
	for s in main.speech:
		if s.who == who:
			return true
	return false


func _place(x: int, y: int) -> void:
	main.luna.global_position = main.level.tile_pos(x, y) + Vector3(0, 0.1, 0)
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
			print("  FEHLER ", steps[cur].name, "  (Zustand %d, Level %d, Luna %s, Herzen %d, Bauch %.1f)" % [main.state, main.level_index, main.luna.global_position, main.hearts, main.hunger])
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
