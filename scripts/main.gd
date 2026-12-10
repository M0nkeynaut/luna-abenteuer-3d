extends Node3D
## Lunas grosses Abenteuer 3D: Spielablauf, Eingabe, Regeln.
##
## Luna krabbelt in Echtzeit durchs Haus und am naechsten Morgen in den Garten. Der Bauch wird mit der Zeit leer,
## Windeln kosten Herzen, und wenn Mama oder Papa sie entdecken, geht es zurueck ins Bett.

const LevelScript := preload("res://scripts/level.gd")
const LevelData := preload("res://scripts/levels.gd")
const LunaScript := preload("res://scripts/luna.gd")
const GuardScript := preload("res://scripts/guard_dog.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const HudScript := preload("res://scripts/hud.gd")
const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const UpdaterScript := preload("res://scripts/updater.gd")

const MAX_HUNGER := 60.0
const HUNGER_RATE := 0.7        # pro Sekunde
const STAIRS_UP := 4.0          # Treppe hinauf macht richtig hungrig
const STAIRS_DOWN := 2.0        # hinunter etwas weniger
const STARVE_EVERY := 5.0       # Sekunden pro verlorenem Herz bei leerem Bauch
const START_HEARTS := 3
const MAX_HEARTS := 5
const KICK_REACH := 1.1         # Strampeln trifft rundum bis hierhin (Meter)
const KICK_REACH_RATTLE := 1.5  # mit der Rassel in der Hand
const DOG_DELAY_MIN := 12.0      # Wachhund taucht frühestens nach so vielen Sekunden auf
const DOG_DELAY_MAX := 40.0

enum State { TITLE, INTRO, PLAY, PAUSE, EVENT, WIN }

var state: State = State.TITLE
var level_index := 0
var level: Node3D
var luna: Luna
var rig: Node3D
var hud: Control
var updater: Node

var hearts := START_HEARTS
var hunger := MAX_HUNGER
var starve_t := 0.0
var grumbled := false
var has_rattle := false
var rattle_at_start := false
var has_luzie := false          # Kuschelhund Luzie (Dachboden)
var luzie_at_start := false
var has_decke := false          # Schmusedecke (Waschkueche im Keller)
var decke_at_start := false
var has_star := false           # Leuchtstern von Woelkchen
var star_at_start := false
var has_eimer := false          # Eimer von Hüpfer: Luna kommt durch den Matsch
var carrying := ""              # Gegenstand der Aufgabe, den Luna gerade traegt
var quest_have := 0             # bei Aufgaben mit "count": so viele hat Luna schon gesammelt
var gold_found: Dictionary = {} # Levels, in denen Luna den goldenen Schnuller gefunden hat (ganzes Spiel)
var quest_done := false
var quest_asked := false
var companion: Node3D           # Luni, wenn er Luna begleitet
var dog: Node3D                 # Wachhund (taucht einmal pro Stockwerk auf)
var dog_timer := 0.0
var dog_done := false
var speech: Array = []          # Sprechblasen ueber Figuren: {node, who, text, until, height}
var stats: Dictionary = {}
var said: Dictionary = {}
var messages: Array = []
var time := 0.0
var fade := 1.0
var event_text := ""
var event_action := ""
var event_timer := 0.0
var event_age := 0.0
var win_time := 0.0

# Entwicklerhilfe: Screenshot ueber die Kommandozeile (siehe README)
var shot_path := ""
var shot_frames := 0
var shot_wait := 90
var shot_press: Array = []
var shot_kick := false
var shot_rattle := false
var shot_dog := false
var shot_eimer := false


func _ready() -> void:
	randomize()
	_setup_input()
	rig = CameraRig.new()
	add_child(rig)
	updater = UpdaterScript.new()
	add_child(updater)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScript.new()
	hud.game = self
	layer.add_child(hud)
	_reset_stats()
	if not _read_cmdline():
		_show_title()


func _reset_stats() -> void:
	stats = {"zeit": 0.0, "windeln": 0, "flaschen": 0, "erwischt": 0, "eingeschlafen": 0}


# --- Eingabe ------------------------------------------------------------------------

func _add_action(action: String, keys: Array, joy_buttons: Array = [], joy_axes: Array = [], mouse_buttons: Array = []) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.25)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for mb in mouse_buttons:
		var m := InputEventMouseButton.new()
		m.button_index = mb
		InputMap.action_add_event(action, m)
	for b in joy_buttons:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(action, j)
	for ax in joy_axes:
		var m := InputEventJoypadMotion.new()
		m.axis = ax[0]
		m.axis_value = ax[1]
		InputMap.action_add_event(action, m)


func _setup_input() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_action("move_back", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add_action("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action("cam_left", [KEY_Q], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_add_action("cam_right", [KEY_E], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_add_action("cam_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_add_action("cam_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_add_action("kick", [KEY_SPACE, KEY_F], [JOY_BUTTON_A, JOY_BUTTON_X], [], [MOUSE_BUTTON_LEFT])
	_add_action("sneak", [KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER])
	_add_action("confirm", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE], [JOY_BUTTON_A, JOY_BUTTON_START])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_add_action("restart", [KEY_R], [JOY_BUTTON_BACK])
	_add_action("menu", [KEY_M], [])


func _unhandled_input(event: InputEvent) -> void:
	if shot_path != "":
		return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	match state:
		State.TITLE:
			if event.is_action_pressed("confirm") or click:
				start_game(0)
			elif event is InputEventKey and event.pressed:
				var k := (event as InputEventKey).physical_keycode
				if k >= KEY_1 and k < KEY_1 + LevelData.LEVELS.size():
					start_game(k - KEY_1)
				elif k == KEY_U:
					updater.act()
		State.INTRO:
			if event.is_action_pressed("confirm") or click:
				_begin_play()
		State.PLAY:
			if event.is_action_pressed("pause"):
				state = State.PAUSE
			elif event.is_action_pressed("restart"):
				_restart_level()
			elif click and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		State.PAUSE:
			if event.is_action_pressed("confirm") or event.is_action_pressed("pause") or click:
				state = State.PLAY
			elif event.is_action_pressed("restart"):
				_restart_level()
			elif event.is_action_pressed("menu"):
				_show_title()
		State.EVENT:
			if (event.is_action_pressed("confirm") or click) and event_age > 0.8:
				_finish_event()
		State.WIN:
			if (event.is_action_pressed("confirm") or click) and win_time > 2.5:
				_show_title()


# --- Ablauf ---------------------------------------------------------------------------

func is_playing() -> bool:
	return state == State.PLAY


func camera_yaw() -> float:
	return rig.yaw


func _load_level(i: int) -> void:
	if level != null:
		remove_child(level)
		level.queue_free()
	level_index = i
	level = LevelScript.new()
	add_child(level)
	level.build(self, i)
	luna = LunaScript.new() as Luna
	level.add_child(luna)
	luna.setup(self)
	luna.global_position = level.luna_start
	luna.yaw = level.start_yaw
	rig.follow(luna, level.start_yaw)
	hearts = START_HEARTS
	hunger = MAX_HUNGER
	starve_t = 0.0
	grumbled = false
	has_rattle = rattle_at_start
	if has_rattle:
		luna.hold_rattle()
	has_luzie = luzie_at_start
	has_decke = decke_at_start
	if has_luzie:
		luna.hold_luzie()
	has_star = star_at_start
	if has_star:
		luna.add_star()
	if level.light_mode in ["dim", "dark"]:
		luna.add_nightlight(level.light_mode == "dark", has_star)
	carrying = ""
	has_eimer = false
	quest_have = 0
	quest_done = false
	quest_asked = false
	companion = null
	dog = null
	dog_done = false
	dog_timer = randf_range(DOG_DELAY_MIN, DOG_DELAY_MAX)
	speech = []
	said = {}
	messages = []
	fade = 1.0


func _show_title() -> void:
	state = State.TITLE
	_load_level(LevelData.LEVELS.size() - 1)
	# Draussen enger kreisen, damit die Kamera nicht hinter die Hecke faehrt
	rig.show_orbit(level.goal_center + Vector3(0, 0, 0.6), 5.0 if level.outdoor else 6.5, 3.6 if level.outdoor else 3.2)
	luna.global_position = level.goal_center + Vector3(0, 0, 1.4)


func start_game(from_level: int = 0) -> void:
	_reset_stats()
	# Wer mitten im Haus einsteigt (Tasten 1-6 im Titelbild), hat die Sachen der Stockwerke davor schon.
	rattle_at_start = from_level > 0
	luzie_at_start = from_level > 2
	decke_at_start = from_level > 4
	star_at_start = from_level > 1
	gold_found = {}
	_load_level(from_level)
	state = State.INTRO


func _begin_play() -> void:
	state = State.PLAY
	tell("Los geht's, Luna!")
	# Papa fragt im Wohnzimmer gleich nach der Fernbedienung
	if quest().has("target"):
		say(level.sitters.get("Papa"), "Papa", quest()["ask"], 1.5)
		quest_asked = true


func _restart_level() -> void:
	_load_level(level_index)
	state = State.PLAY
	tell("Neuer Versuch. Du schaffst das, Luna!")


func _start_event(txt: String, action: String, duration: float) -> void:
	state = State.EVENT
	event_text = txt
	event_action = action
	event_timer = duration
	event_age = 0.0


func _finish_event() -> void:
	match event_action:
		"restart":
			_restart_level()
		"next":
			rattle_at_start = has_rattle
			luzie_at_start = has_luzie
			decke_at_start = has_decke
			star_at_start = has_star
			_load_level(level_index + 1)
			state = State.INTRO
		"win":
			_show_win()


func _show_win() -> void:
	state = State.WIN
	win_time = 0.0
	for w in level.windeln:
		if is_instance_valid(w):
			w.queue_free()
	level.windeln.clear()
	for tag in get_tree().get_nodes_in_group("namensschild"):
		tag.visible = false
	var spot: Vector3 = level.goal_center
	# Am Teich endet alles in der Haengematte: Luna liegt oben drin
	if level.hammock_node != null:
		var box: AABB = Models.measure(level.hammock_node)
		spot = level.hammock_node.global_position + Vector3(0, box.position.y + box.size.y * 0.5, 0)
		luna.set_physics_process(false)
	luna.global_position = spot
	luna.yaw = 0.0
	luna.velocity = Vector3.ZERO
	# Luzie und die Schmusedecke kuscheln mit
	var deck := Models.blanket(0.9)
	deck.position = spot + Vector3(0, 0.0, 0.25)
	level.add_child(deck)
	var dog := Models.luzie(0.34)
	dog.position = spot + Vector3(0.28, 0.05, -0.2)
	dog.rotation.y = PI * 0.15
	level.add_child(dog)
	if luna.luzie_node != null:
		luna.luzie_node.visible = false
	rig.show_orbit(spot, 3.4 if level.hammock_node != null else 3.0, 1.6)


func _process(delta: float) -> void:
	time += delta
	fade = maxf(0.0, fade - delta * 2.0)
	match state:
		State.PLAY:
			stats["zeit"] += delta
			_tick_hunger(delta)
			_check_delivery()
			_tick_dog(delta)
			if luna.global_position.y < level.min_h - 6.0:
				_restart_level()
		State.EVENT:
			event_age += delta
			event_timer -= delta
			if event_timer <= 0.0:
				_finish_event()
		State.WIN:
			win_time += delta
	for i in range(speech.size() - 1, -1, -1):
		var s: Dictionary = speech[i]
		if time > s.until or not is_instance_valid(s.node):
			speech.remove_at(i)
	var want_capture := state == State.PLAY and shot_path == ""
	if want_capture and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.window_is_focused():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not want_capture and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if shot_path != "":
		shot_frames += 1
		for action in shot_press:
			Input.action_press(action)
		if shot_kick and shot_frames == shot_wait - 8:
			luna_kick()
		if shot_frames == shot_wait:
			if luna != null:
				var aabbs: Array = []
				Models._collect_aabbs(luna.model, Transform3D.IDENTITY, aabbs)
				var box: AABB = aabbs[0] if not aabbs.is_empty() else AABB()
				for b in aabbs:
					box = box.merge(b)
				print("Luna %s, Modell-AABB %s, Kamera %s, Federarm %.2f" % [luna.global_position, box, rig.cam.global_position, rig.spring.get_hit_length()])
			get_viewport().get_texture().get_image().save_png(shot_path)
			print("Screenshot gespeichert: ", shot_path)
			get_tree().quit()


func _tick_hunger(delta: float) -> void:
	# Treppen kosten Kraft, hinauf mehr als hinunter
	var factor := 1.0
	if level.on_stairs(luna.global_position):
		factor = STAIRS_UP if luna.velocity.y > 0.05 else STAIRS_DOWN
	var rate := HUNGER_RATE * factor
	hunger = maxf(0.0, hunger - rate * delta)
	if hunger < MAX_HUNGER * 0.25 and not grumbled:
		grumbled = true
		tell("Lunas Bauch grummelt ... Zeit für ein Fläschchen!")
	if hunger <= 0.0:
		starve_t -= delta
		if starve_t <= 0.0:
			starve_t = STARVE_EVERY
			bubble(luna.global_position + Vector3(0, 0.7, 0), "Wääh!", Color("c03a3a"))
			hurt("Luna hat Hunger und weint! Schnell ein Fläschchen finden!")


## Anzahl Levels mit einem goldenen Schnuller (fuer die Anzeige "gefunden / moeglich").
func gold_total() -> int:
	var n := 0
	for lv in LevelData.LEVELS:
		for line in lv["map"]:
			if (line as String).contains("*"):
				n += 1
				break
	return n


# --- Regeln -----------------------------------------------------------------------------

func tell(msg: String) -> void:
	messages.append({"text": msg, "t": time})
	if messages.size() > 6:
		messages.pop_front()


func say_once(key: String, msg: String) -> void:
	if said.has(key):
		return
	said[key] = true
	tell(msg)


func can_see(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.SIGHT)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func hurt(msg: String) -> void:
	if state != State.PLAY:
		return
	hearts -= 1
	luna.flash = 0.6
	tell(msg)
	if hearts <= 0:
		hearts = 0
		stats["eingeschlafen"] += 1
		_start_event("Luna ist ganz erschöpft und schläft auf dem Boden ein ...\nZum Glück nur kurz. Nochmal!", "restart", 3.0)


func caught(parent: Node3D) -> void:
	if state != State.PLAY:
		return
	stats["erwischt"] += 1
	say(parent, parent.who, "Hab dich! Ab ins Bett, kleine Maus!", 2.2)
	_start_event("%s hat Luna entdeckt!\n„Ab ins Bett, kleine Maus!“" % parent.who, "restart", 2.8)


func windel_hits(w: Node3D) -> void:
	var dir := luna.global_position - w.global_position
	luna.knockback(dir)
	# Die Windel zieht sich nach dem Treffer kurz zurueck, damit Luna zurueckschlagen kann.
	w.retreat(-dir)
	bubble(luna.global_position + Vector3(0, 0.7, 0), "Bäh!", Color("6a8f2a"))
	match w.kind:
		"koenig":
			hurt("Der Windelkönig plumpst auf Luna. Bäh!")
		"stinke":
			hurt("Die Stinkewindel stinkt Luna an. Puh!")
		"strampler":
			hurt("Der dreckige Strampler klatscht Luna einen Matschfleck ins Gesicht!")
		"socke":
			hurt("Die Stinkesocke wedelt Luna ihren Mief um die Nase!")
		"staubball", "staubchen":
			hurt("Hatschi! Ein Staubball pustet Luna Staub in die Nase.")
		"hummel":
			hurt("Bsss! Die Hummel brummt Luna um die Ohren und pikst!")
		"schlauch":
			hurt("Der freche Gartenschlauch spritzt Luna nass!")
		"matsch":
			hurt("Platsch! Das Matschmonster klatscht Luna einen Matschfleck aufs Strampelhöschen!")
		"blase":
			hurt("Plopp! Eine Seifenblase zerplatzt an Lunas Nase. Das brennt in den Augen!")
		"muecke":
			hurt("Bsss ... pieks! Eine Mücke sticht Luna. Das juckt!")
		"ameise":
			hurt("Autsch! Die Ameise zwickt Luna in den Zeh!")
		_:
			hurt("Eine Windel klatscht gegen Luna. Bäh!")
	# Seifenblasen zerplatzen bei der Beruehrung
	if w.kind == "blase" and is_instance_valid(w):
		level.windeln.erase(w)
		poof(w.global_position + Vector3(0, 0.4, 0))
		w.queue_free()


## Name eines Gegners fuer Meldungen (mit Artikel im Akkusativ / Nominativ).
const ENEMY_NAMES := {
	"windel": ["die Windel", "Die Windel"], "stinke": ["die Stinkewindel", "Die Stinkewindel"],
	"koenig": ["den Windelkönig", "Der Windelkönig"], "strampler": ["den dreckigen Strampler", "Der Strampler"],
	"socke": ["die Stinkesocke", "Die Stinkesocke"], "staubball": ["den Staubball", "Der Staubball"],
	"staubchen": ["das Staubbällchen", "Das Staubbällchen"],
	"hummel": ["die Hummel", "Die Hummel"], "schlauch": ["den Gartenschlauch", "Der Gartenschlauch"],
	"matsch": ["das Matschmonster", "Das Matschmonster"], "ameise": ["die Ameise", "Die Ameise"],
	"blase": ["die Seifenblase", "Die Seifenblase"], "muecke": ["die Mücke", "Die Mücke"],
}


## Reichweite beim Strampeln (rundum), mit Rassel weiter.
func kick_reach() -> float:
	return KICK_REACH_RATTLE if has_rattle else KICK_REACH


## Strampeln (ohne Rassel) oder Hauen mit der Rassel: trifft alle Windeln rundum
## in Reichweite und ruettelt am Treppengitter.
func luna_kick() -> void:
	var pos := luna.global_position
	var hit := false
	var reach_base := kick_reach()
	kick_ring(pos, reach_base)
	if has_rattle:
		luna.swing_rattle()
	for w in level.windeln.duplicate():
		if not is_instance_valid(w):
			continue
		var to: Vector3 = w.global_position - pos
		var dy := absf(to.y)
		to.y = 0.0
		var reach := reach_base + (0.25 if w.kind == "koenig" else 0.0)
		if to.length() > reach or dy > 1.0:
			continue
		hit = true
		var away := to.normalized() if to.length() > 0.05 else luna.forward()
		var dmg := 2 if has_rattle else 1
		var gone: bool = w.take_hit(dmg, away)
		var names: Array = ENEMY_NAMES.get(w.kind, ["die Windel", "Die Windel"])
		if gone:
			level.windeln.erase(w)
			stats["windeln"] += 1
			var wpos: Vector3 = w.global_position
			poof(wpos + Vector3(0, 0.4, 0))
			bubble(wpos + Vector3(0, 0.8, 0), "Bonk!" if has_rattle else "Plopp!", Color("3f6fa0"))
			w.queue_free()
			if w.kind == "koenig":
				tell("Luna vertreibt den Windelkönig! Der Weg ist frei!")
			elif w.kind == "staubball":
				# Grosse Staubbaelle zerfallen in zwei kleine
				for side in [-1.0, 1.0]:
					var small: Node3D = level.spawn_enemy("staubchen", wpos + away.rotated(Vector3.UP, side * 1.2) * 0.5)
					small.knock = away.rotated(Vector3.UP, side * 0.8) * 3.0
					small.stun = 0.6
				tell("Puff! Der Staubball zerfällt in zwei kleine Staubbällchen!")
			else:
				tell("Luna haut %s mit der Rassel weg!" % names[0] if has_rattle else "Luna strampelt %s weg!" % names[0])
		else:
			bubble(w.global_position + Vector3(0, 0.9, 0), "Bonk!" if has_rattle else "Hui!", Color("3f6fa0"))
			tell("Getroffen! %s wackelt. (noch %d)" % [names[1], w.hp])
	for g in level.gates:
		if g.is_open:
			continue
		var near := false
		for tp in g.tiles:
			var d: Vector3 = tp - pos
			d.y = 0.0
			if d.length() < 1.0:
				near = true
		if near:
			hit = true
			var n: int = g.rattle(2 if has_rattle else 1)
			if g.is_open:
				bubble(g.global_position + Vector3(0, 1.2, 0), "Krach!", Color("2f6f9f"))
				tell("Krach! Luna hat das Treppengitter aufgeschlagen!")
			else:
				bubble(g.global_position + Vector3(0, 1.2, 0), "Bonk!" if has_rattle else "Rüttel!", Color("2f6f9f"))
				tell("Luna haut aufs Treppengitter! (%d/%d)" % [mini(n, g.RATTLES), g.RATTLES])
			for p in level.parents:
				p.hear(pos)
				say(p, p.who, "Hm? Was war das für ein Krach?", 2.2)
	if _dig(pos):
		hit = true
	if not hit:
		say_once("kick", "Luna strampelt mit Armen und Beinen!")


## Strampeln im Sandkasten: Sandhuegel in der Naehe aufwuehlen. Unter einem liegt Hüpfers Schaufel.
func _dig(pos: Vector3) -> bool:
	var dug := false
	for p in level.pickups:
		if is_instance_valid(p) and p.buried and _flat_dist(p.global_position, pos) < 1.0:
			p.dig()
			dug = true
			_burst(p.global_position + Vector3(0, 0.2, 0), Color("d9b46c"), 30, 0.04, 2.6, -9.0)
			bubble(p.global_position + Vector3(0, 0.8, 0), "Da ist sie!", Color("e03a30"))
			tell("Luna buddelt etwas Rotes aus dem Sand: Hüpfers Schaufel!")
	for m in level.mounds.duplicate():
		if is_instance_valid(m) and _flat_dist(m.global_position, pos) < 1.0:
			level.mounds.erase(m)
			dug = true
			_burst(m.global_position + Vector3(0, 0.2, 0), Color("d9b46c"), 24, 0.04, 2.2, -9.0)
			bubble(m.global_position + Vector3(0, 0.7, 0), "Nur Sand ...", Color("a07a3a"))
			m.queue_free()
	return dug


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func pick_up(p: Node3D) -> void:
	if state != State.PLAY or not is_instance_valid(p) or p.is_queued_for_deletion():
		return
	var pos := p.global_position + Vector3(0, 0.5, 0)
	match p.kind:
		"F":
			hunger = MAX_HUNGER
			grumbled = false
			starve_t = 0.0
			stats["flaschen"] += 1
			bubble(pos, "Mmmh!", Color("c0548a"))
			tell("Luna trinkt das Fläschchen leer. Der Bauch ist wieder voll!")
		"S":
			hearts = mini(hearts + 1, MAX_HEARTS)
			bubble(pos, "Nuckel!", Color("2f8f83"))
			tell("Ein Schnuller! Luna fühlt sich gleich besser. (+1 Herz)")
		"R":
			has_rattle = true
			luna.hold_rattle()
			bubble(pos, "Rassel!", Color("d0601f"))
			tell("Luna nimmt ihre Rassel in die Hand! Damit haut sie die Windeln doppelt so stark.")
		"U":
			has_luzie = true
			luna.hold_luzie()
			bubble(pos, "Luzie!", Color("c0548a"))
			tell("Da ist Luzie! Luna drückt ihren Kuschelhund ganz fest. Jetzt wieder runter!")
		"Q":
			var q := quest()
			bubble(pos, "Gefunden!", Color("3f6fa0"))
			# Aufgaben mit "count" (Nuesse): erst wenn alle gesammelt sind, traegt Luna sie zur Figur.
			var need: int = q.get("count", 1)
			quest_have += 1
			if quest_have >= need:
				carrying = quest_item()
				luna.carry(carrying)
			if quest_have < need:
				tell("Noch eine gefunden! (%d/%d)" % [quest_have, need])
			elif q.has("target"):
				tell("Luna hat %s. Jetzt ab damit auf den Couchtisch!" % q["item_name"])
			else:
				tell("Luna hat %s! Jetzt zurück zu %s." % [q["item_name"], q["giver"]])
		"*":
			gold_found[level_index] = true
			bubble(pos, "Gold!", Color("c08a10"))
			tell("Ein goldener Schnuller! Luna hat schon %d von %d gefunden." % [gold_found.size(), gold_total()])
		"Y":
			has_decke = true
			bubble(pos, "Meine Decke!", Color("3f6fa0"))
			tell("Die Schmusedecke! Ganz weich. Jetzt nur noch zu Mama und Papa in den 1. Stock.")
	sparkle(pos)
	level.pickups.erase(p)
	p.queue_free()


func stool_opened_door(door: Node3D) -> void:
	bubble(door.global_position + Vector3(0, 2.0, 0), "Klack!", Color("8a4f1f"))
	tell("Luna klettert auf den Hocker und drückt die Klinke runter. Die Tür geht auf!")


func reach_exit() -> void:
	if state != State.PLAY:
		return
	var needs: Array = LevelData.LEVELS[level_index].get("needs", [])
	if needs.has("U") and not has_luzie:
		bubble(luna.global_position + Vector3(0, 0.8, 0), "Luzie?", Color("c0548a"))
		tell("Ohne Luzie geht Luna nicht weiter. Der Kuschelhund muss hier irgendwo sein!")
		return
	if needs.has("Y") and not has_decke:
		bubble(luna.global_position + Vector3(0, 0.8, 0), "Decke?", Color("3f6fa0"))
		tell("Erst die Schmusedecke holen! Sie liegt in der Waschküche, ganz hinten im Keller.")
		return
	if level_index + 1 >= LevelData.LEVELS.size():
		reach_goal()
		return
	# Pflicht-Aufgaben ohne Kuschelplatz (z. B. Bad): erst erledigen, dann weiter
	var q := quest()
	if q.get("required", false) and not quest_done and not LevelData.LEVELS[level_index].get("goal_required", false):
		var giver_node: Node3D = null
		for n in level.npcs:
			if is_instance_valid(n) and n.who == q["giver"]:
				giver_node = n
		if giver_node != null:
			say(giver_node, q["giver"], q.get("blocked", "Erst die Aufgabe erledigen!"), giver_node.talk_height())
		else:
			tell(q.get("blocked", "Erst die Aufgabe erledigen!"))
		return
	var exit_txt: String = LevelData.LEVELS[level_index].get("exit_text", "")
	if exit_txt != "":
		_start_event(exit_txt, "next", 3.5)
		return
	_start_event("Geschafft! Luna krabbelt weiter ...", "next", 1.8)


func reach_goal() -> void:
	if state != State.PLAY:
		return
	var q := quest()
	if q.get("required", false) and not quest_done:
		var who: String = q.get("blocked_by", "Papa")
		say(level.sitters.get(who), who, q.get("blocked", "Erst die Aufgabe erledigen!"), 1.5)
		return
	sparkle(level.goal_center + Vector3(0, 0.8, 0))
	if level_index + 1 < LevelData.LEVELS.size():
		# Bei Mama und Papa, aber es geht noch weiter (Wohnzimmer -> Garten, Fruehstueck -> Spielplatz)
		var txt: String = LevelData.LEVELS[level_index].get("goal_text", "Mama! Papa! Luna ist da!")
		_start_event(txt, "next", 4.0)
		return
	_start_event("Mama! Papa! Luna ist da!", "win", 1.8)


# --- Aufgaben (Woelkchen, Luni, Fernbedienung) -----------------------------------------------

func quest() -> Dictionary:
	return LevelData.LEVELS[level_index].get("quest", {})


func quest_item() -> String:
	return quest().get("item", "")


## Schnecki, solange Luna sie begleitet (Ziel der Ameisen), sonst null.
func escort_node() -> Node3D:
	if level == null:
		return null
	for npc in level.npcs:
		if is_instance_valid(npc) and npc.has_method("is_target") and npc.is_target():
			return npc
	return null


## Wie schnell Luna auf ihrem Feld vorankommt: Matsch bremst (ausser mit Eimer), die Rutsche hinunter geht schnell.
func ground_speed(pos: Vector3, dir: Vector3) -> float:
	if level == null:
		return 1.0
	match level.tile_at(pos):
		"x":
			if has_eimer:
				if level.pour_sand(pos):
					_burst(pos + Vector3(0, 0.35, 0), Color("d9b46c"), 14, 0.03, 0.8, -9.0)
				say_once("eimer_matsch", "Luna schüttet Sand aus dem Eimer in den Matsch. So geht es!")
				return 1.0
			say_once("matsch", "Igitt, Matsch! Luna kommt kaum voran. Vielleicht hilft ein Eimer Sand?")
			return 0.3
		"/":
			say_once("kabel", "Kabelsalat! Luna verheddert sich und kommt nur langsam voran.")
			return 0.45
		"-":
			say_once("nass", "Huch, die Fliesen sind nass! Luna rutscht.")
			return 1.35
		"u":
			# Rutsche: hinunter (nach Sueden, +z) mit Schwung, hinauf geht es kaum
			if dir.z > 0.3:
				say_once("rutsche", "Huiii! Die Rutsche hinunter!")
				return 2.6
			return 0.35
	return 1.0


## Wie gut Luna auf ihrem Feld greift (wie schnell sie Tempo und Richtung aendern kann).
func ground_grip(pos: Vector3) -> float:
	if level != null and level.tile_at(pos) == "-":
		return 1.4
	return 12.0


func companion_node() -> Node3D:
	return companion if companion != null and is_instance_valid(companion) else null


## Eine Figur erzaehlt Luna ihre Aufgabe.
func quest_ask(npc: Node3D) -> void:
	var q := quest()
	if q.is_empty():
		return
	quest_asked = true
	say(npc, q["giver"], q["ask"], npc.talk_height())


## Luna bringt den Gegenstand (zur Figur oder auf den Couchtisch): Dank und Belohnung.
func quest_deliver(npc: Node3D) -> void:
	var q := quest()
	if q.is_empty():
		return
	quest_done = true
	carrying = ""
	luna.drop_carried()
	var where: Vector3 = npc.global_position if npc != null else level.quest_target
	sparkle(where + Vector3(0, 0.8, 0))
	if npc != null:
		say(npc, q["giver"], q["thanks"], npc.talk_height())
	else:
		say(level.sitters.get(q["giver"]), q["giver"], q["thanks"], 1.5)
	match q.get("reward", ""):
		"leuchtstern":
			has_star = true
			luna.add_star()
			hearts = mini(hearts + 1, MAX_HEARTS)
			if level.light_mode in ["dim", "dark"]:
				luna.add_nightlight(level.light_mode == "dark", true)
		"herz":
			hearts = mini(hearts + 1, MAX_HEARTS)
		"roboter_aus":
			# Knöpfchen schaltet per Funk die Saugroboter aus und kommt mit
			for r in level.robots:
				r.switch_off()
			npc.following = true
			companion = npc
			npc.glow()
			tell("Knöpfchen schaltet die Saugroboter aus! Jetzt kann Luna in Ruhe weiter.")
		"eimer":
			has_eimer = true
			luna.carry("eimer")
			tell("Luna hat jetzt Hüpfers Eimer. Ab durch den Matsch!")
		"begleiter":
			npc.following = true
			companion = npc
		"kuscheln":
			var remote := Models.quest_item("fernbedienung", 0.25)
			remote.position = level.quest_target
			remote.rotation.y = 0.4
			level.add_child(remote)


## Fernbedienung: abgegeben, sobald Luna sie nah an den Couchtisch bringt.
func _check_delivery() -> void:
	if carrying == "" or quest_done or level.quest_target == null:
		return
	var d: Vector3 = level.quest_target - luna.global_position
	d.y = 0.0
	if d.length() < 1.5:
		quest_deliver(null)


# --- Sprechblasen -----------------------------------------------------------------------------

## Sprechblase ueber einer Figur (wird in der Anzeige gezeichnet). height: Hoehe ueber den Fuessen.
func say(node: Node3D, who: String, text: String, height: float = 1.6) -> void:
	if node == null or not is_instance_valid(node):
		tell("%s: %s" % [who, text])
		return
	for i in range(speech.size() - 1, -1, -1):
		if speech[i].node == node:
			speech.remove_at(i)
	var duration := clampf(2.5 + text.length() * 0.055, 3.0, 9.0)
	speech.append({"node": node, "who": who, "text": text, "until": time + duration, "start": time, "height": height})


# --- Wachhund ---------------------------------------------------------------------------------

func _tick_dog(delta: float) -> void:
	if dog_done or LevelData.LEVELS[level_index].get("no_dog", false):
		return
	dog_timer -= delta
	if dog_timer > 0.0:
		return
	if spawn_guard_dog():
		dog_done = true
	else:
		dog_timer = 4.0   # kein Platz weit genug weg: spaeter nochmal versuchen


## Wachhund an einem zufaelligen Platz erscheinen lassen, aber nur mindestens doppelt so weit
## von Luna entfernt, wie er sehen kann. Gibt false zurueck, wenn es keinen solchen Platz gibt.
func spawn_guard_dog() -> bool:
	var spots: Array = level.dog_spots(luna.global_position, 2.0 * GuardScript.RANGE)
	if spots.is_empty():
		return false
	var spot: Dictionary = spots[randi() % spots.size()]
	dog = GuardScript.new()
	dog.position = spot.pos
	level.add_child(dog)
	dog.setup(self, spot.yaw)
	poof(dog.global_position + Vector3(0, 0.4, 0))
	say(dog, "Wachhund", "Wuff? Wer krabbelt denn da noch herum?", 1.0)
	tell("Irgendwo ist ein Wachhund aufgetaucht. Nicht von ihm sehen lassen!")
	return true


func dog_alarm(d: Node3D) -> void:
	if state != State.PLAY:
		return
	stats["erwischt"] += 1
	say(d, "Wachhund", "WUFF! WUFF! WUFF!", 1.0)
	_start_event("Der Wachhund bellt Alarm!\nMama und Papa wachen auf: Ab ins Bett, Luna!", "restart", 2.8)


# --- Garten: Rasensprenger und Maehroboter ---------------------------------------------------

func splash(sprinkler: Node3D) -> void:
	if state != State.PLAY:
		return
	luna.knockback(luna.global_position - sprinkler.global_position)
	bubble(luna.global_position + Vector3(0, 0.7, 0), "Platsch!", Color("2f7fc0"))
	hurt("Platsch! Der Rasensprenger macht Luna klitschnass.")


func swing_hits(_swing: Node3D, dir: Vector3) -> void:
	if state != State.PLAY:
		return
	luna.knockback(dir)
	bubble(luna.global_position + Vector3(0, 0.7, 0), "Schwups!", Color("e8463c"))
	hurt("Schwups! Die Schaukel schubst Luna um. Warte, bis sie oben ist!")


## Der Saugroboter hat Luna entdeckt: er schiebt sie zurueck an den Start (kein Herz weg).
func robot_caught(robot: Node3D) -> void:
	if state != State.PLAY:
		return
	say(robot, "Saugroboter", "Piep piep! Hindernis erkannt. Bitte zurück zum Start!", 0.8)
	bubble(luna.global_position + Vector3(0, 0.7, 0), "Piep!", Color("2f9fd0"))
	tell("Der Saugroboter hat Luna entdeckt und schiebt sie zurück an den Anfang. Schleichen hilft!")
	stats["erwischt"] = stats.get("erwischt", 0) + 1
	fade = 1.0
	luna.global_position = level.luna_start
	luna.velocity = Vector3.ZERO
	luna.move_vel = Vector3.ZERO


func mower_hits(mower: Node3D) -> void:
	if state != State.PLAY:
		return
	luna.knockback(luna.global_position - mower.global_position)
	bubble(luna.global_position + Vector3(0, 0.7, 0), "Brumm!", Color("3f8a35"))
	hurt("Brumm! Der Mähroboter schubst Luna ins Gras.")


# --- Effekte -------------------------------------------------------------------------------

func bubble(pos: Vector3, txt: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = txt
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64
	l.pixel_size = 0.005
	l.outline_size = 18
	l.outline_modulate = Color.WHITE
	l.modulate = color
	add_child(l)
	l.global_position = pos
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3(0, 0.45, 0), 1.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(1.1)
	tw.chain().tween_callback(l.queue_free)


func _burst(pos: Vector3, color: Color, amount: int, radius: float, velocity: float, gravity: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.9
	p.explosiveness = 0.95
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	p.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	p.material_override = m
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = velocity * 0.5
	p.initial_velocity_max = velocity
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


## Heller Ring am Boden, der zeigt, wie weit das Strampeln reicht.
func kick_ring(pos: Vector3, radius: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 48
	ring.mesh = torus
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.95, 0.7, 0.85) if not has_rattle else Color(1.0, 0.6, 0.8, 0.85)
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = pos + Vector3(0, 0.06, 0)
	ring.scale = Vector3(0.25, 0.2, 0.25)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(radius, 0.2, radius), 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(ring.queue_free)


func sparkle(pos: Vector3) -> void:
	_burst(pos, Color("fff2b0"), 24, 0.03, 2.2, -3.0)


func poof(pos: Vector3) -> void:
	_burst(pos, Color(1, 1, 0.95), 20, 0.08, 1.2, 0.6)


# --- Entwicklerhilfe -----------------------------------------------------------------------

## Aufruf: godot --path . -- --state=play --level=2 --tile=5,8 --yaw=0 --shot=bild.png
## state: title, intro, play, win. tile: Lunas Startfeld. yaw: Kamerarichtung (Grad).
func _read_cmdline() -> bool:
	var st := ""
	var lvl := 1
	var tile_arg := ""
	var yaw_arg := ""
	var pitch_arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--level="):
			lvl = a.substr(8).to_int()
		elif a.begins_with("--state="):
			st = a.substr(8)
		elif a.begins_with("--tile="):
			tile_arg = a.substr(7)
		elif a.begins_with("--yaw="):
			yaw_arg = a.substr(6)
		elif a.begins_with("--pitch="):
			pitch_arg = a.substr(8)
		elif a.begins_with("--wait="):
			shot_wait = a.substr(7).to_int()
		elif a.begins_with("--press="):
			shot_press = Array(a.substr(8).split(","))
		elif a == "--rattle":
			shot_rattle = true
		elif a == "--kick":
			shot_kick = true
		elif a == "--eimer":
			shot_eimer = true
		elif a == "--dog":
			shot_dog = true
	if st == "":
		return false
	match st:
		"title":
			_show_title()
		"win":
			start_game(LevelData.LEVELS.size() - 1)
			_show_win()
		_:
			start_game(clampi(lvl - 1, 0, LevelData.LEVELS.size() - 1))
			if st == "play":
				state = State.PLAY
	if shot_rattle:
		has_rattle = true
		luna.hold_rattle()
	if tile_arg != "":
		var parts := tile_arg.split(",")
		luna.global_position = level.tile_pos(parts[0].to_int(), parts[1].to_int()) + Vector3(0, 0.1, 0)
		rig.global_position = luna.global_position + Vector3(0, 0.45, 0)
	if shot_eimer:
		has_eimer = true
		luna.carry("eimer")
	if shot_dog:
		spawn_guard_dog()
		dog_done = true
	if yaw_arg != "":
		rig.yaw = deg_to_rad(yaw_arg.to_float())
	if pitch_arg != "":
		rig.pitch = deg_to_rad(pitch_arg.to_float())
	return true
