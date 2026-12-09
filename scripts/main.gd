extends Node3D
## Lunas grosses Abenteuer 3D: Spielablauf, Eingabe, Regeln.
##
## Luna krabbelt in Echtzeit durch vier Levels. Der Bauch wird mit der Zeit leer,
## Windeln kosten Herzen, und wenn Mama oder Papa sie entdecken, geht es zurueck ins Bett.

const LevelScript := preload("res://scripts/level.gd")
const LevelData := preload("res://scripts/levels.gd")
const LunaScript := preload("res://scripts/luna.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const HudScript := preload("res://scripts/hud.gd")
const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")

const MAX_HUNGER := 60.0
const HUNGER_RATE := 0.7        # pro Sekunde
const STAIRS_FACTOR := 2.5      # Treppe macht hungriger
const STARVE_EVERY := 5.0       # Sekunden pro verlorenem Herz bei leerem Bauch
const START_HEARTS := 3
const MAX_HEARTS := 5
const KICK_REACH := 1.1         # Strampeln trifft rundum bis hierhin (Meter)
const KICK_REACH_RATTLE := 1.5  # mit der Rassel in der Hand

enum State { TITLE, INTRO, PLAY, PAUSE, EVENT, WIN }

var state: State = State.TITLE
var level_index := 0
var level: Node3D
var luna: Luna
var rig: Node3D
var hud: Control

var hearts := START_HEARTS
var hunger := MAX_HUNGER
var starve_t := 0.0
var grumbled := false
var has_rattle := false
var rattle_at_start := false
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


func _ready() -> void:
	randomize()
	_setup_input()
	rig = CameraRig.new()
	add_child(rig)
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
				if k >= KEY_1 and k <= KEY_4:
					start_game(k - KEY_1)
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
	said = {}
	messages = []
	fade = 1.0


func _show_title() -> void:
	state = State.TITLE
	_load_level(3)
	rig.show_orbit(level.goal_center + Vector3(0, 0, 0.6), 6.5, 3.2)
	luna.global_position = level.goal_center + Vector3(0, 0, 1.4)


func start_game(from_level: int = 0) -> void:
	_reset_stats()
	rattle_at_start = false
	_load_level(from_level)
	state = State.INTRO


func _begin_play() -> void:
	state = State.PLAY
	tell("Los geht's, Luna!")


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
	luna.global_position = level.goal_center
	luna.yaw = 0.0
	luna.velocity = Vector3.ZERO
	rig.show_orbit(level.goal_center, 3.0, 1.6)


func _process(delta: float) -> void:
	time += delta
	fade = maxf(0.0, fade - delta * 2.0)
	match state:
		State.PLAY:
			stats["zeit"] += delta
			_tick_hunger(delta)
			if luna.global_position.y < -6.0:
				_restart_level()
		State.EVENT:
			event_age += delta
			event_timer -= delta
			if event_timer <= 0.0:
				_finish_event()
		State.WIN:
			win_time += delta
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
	var rate := HUNGER_RATE * (STAIRS_FACTOR if level.on_stairs(luna.global_position) else 1.0)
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
	bubble(parent.global_position + Vector3(0, 2.3, 0), "Hab dich!", Color("7a3fa0"))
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
		_:
			hurt("Eine Windel klatscht gegen Luna. Bäh!")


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
		if gone:
			level.windeln.erase(w)
			stats["windeln"] += 1
			poof(w.global_position + Vector3(0, 0.4, 0))
			bubble(w.global_position + Vector3(0, 0.8, 0), "Bonk!" if has_rattle else "Plopp!", Color("3f6fa0"))
			w.queue_free()
			match w.kind:
				"koenig":
					tell("Luna vertreibt den Windelkönig! Der Weg ist frei!")
				"stinke":
					tell("Weg mit der Stinkewindel!")
				_:
					tell("Luna haut die Windel mit der Rassel weg!" if has_rattle else "Luna strampelt die Windel weg!")
		else:
			bubble(w.global_position + Vector3(0, 0.9, 0), "Bonk!" if has_rattle else "Hui!", Color("3f6fa0"))
			var ename := "Der Windelkönig" if w.kind == "koenig" else "Die Stinkewindel"
			tell("Getroffen! %s wackelt. (noch %d)" % [ename, w.hp])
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
			var n: int = g.rattle()
			if g.is_open:
				bubble(g.global_position + Vector3(0, 1.2, 0), "Klick!", Color("2f6f9f"))
				tell("Klick! Das Treppengitter springt auf!")
			else:
				bubble(g.global_position + Vector3(0, 1.2, 0), "Rüttel!", Color("2f6f9f"))
				tell("Luna rüttelt am Treppengitter! (%d/%d)" % [n, g.RATTLES])
			for p in level.parents:
				p.hear(pos)
				bubble(p.global_position + Vector3(0, 2.3, 0), "Hm? Was war das?", Color("3d4a66"))
	if not hit:
		say_once("kick", "Luna strampelt mit Armen und Beinen!")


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
	sparkle(pos)
	level.pickups.erase(p)
	p.queue_free()


func stool_opened_door(door: Node3D) -> void:
	bubble(door.global_position + Vector3(0, 2.0, 0), "Klack!", Color("8a4f1f"))
	tell("Luna klettert auf den Hocker und drückt die Klinke runter. Die Tür geht auf!")


func reach_exit() -> void:
	if state != State.PLAY:
		return
	if level_index + 1 >= LevelData.LEVELS.size():
		reach_goal()
		return
	_start_event("Geschafft! Luna krabbelt weiter ...", "next", 1.8)


func reach_goal() -> void:
	if state != State.PLAY:
		return
	sparkle(level.goal_center + Vector3(0, 0.8, 0))
	_start_event("Mama! Papa! Luna ist da!", "win", 1.8)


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
	if st == "":
		return false
	match st:
		"title":
			_show_title()
		"win":
			start_game(3)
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
	if yaw_arg != "":
		rig.yaw = deg_to_rad(yaw_arg.to_float())
	if pitch_arg != "":
		rig.pitch = deg_to_rad(pitch_arg.to_float())
	return true
