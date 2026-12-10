extends Node3D
## Baut ein Stockwerk aus seiner Textkarte (siehe levels.gd).
## Hoehen kommen aus der Hoehenkarte ("heights"/"raise"), Treppen (T) verbinden die Hoehen.

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const LevelData := preload("res://scripts/levels.gd")
const StoolScript := preload("res://scripts/stool.gd")
const DoorScript := preload("res://scripts/door.gd")
const GateScript := preload("res://scripts/gate.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const WindelScript := preload("res://scripts/windel.gd")
const ParentScript := preload("res://scripts/parent_ai.gd")
const NpcScript := preload("res://scripts/npc.gd")
const SprinklerScript := preload("res://scripts/sprinkler.gd")
const MowerScript := preload("res://scripts/mower.gd")
const SwingScript := preload("res://scripts/swing.gd")
const RobotScript := preload("res://scripts/robot.gd")

const TILE := 1.2
const DOOR_H := 2.15
const PUZZLE := [Color("f4707f"), Color("f6a55a"), Color("f2d04a"), Color("62c98a"), Color("5fa8ee")]
const PARENT_TILES := [".", "~", "_", "d", "g", ":", ";", "i", ",", "=", "s", "x", "-", "/"]
const ENTITY_CHARS := ["L", "w", "W", "K", "3", "4", "5", "6", "7", "8", "M", "P", "H", "F", "S", "R", "U", "Y",
	"B", "N", "C", "Q", "*", "p", "O", "I", "@", "9", "+", "J", "0", "!", "(", ")", "|", "?", "`", "'"]
const ENEMY_KINDS := {"w": "windel", "W": "stinke", "K": "koenig", "3": "strampler", "4": "socke",
	"5": "staubball", "6": "staubchen", "7": "hummel", "8": "schlauch", "9": "matsch", "+": "ameise",
	"?": "blase", "`": "muecke"}
const NPC_NAMES := {"B": "Wölkchen", "N": "Luni", "C": "Haselnuss", "I": "Hüpfer", "@": "Schnecki",
	")": "Kapitän Quietsch", "|": "Knöpfchen", "(": "Quaki"}
const RAMP_CHARS := ["T", "u"]   # Treppe und Rutsche: Hoehe zwischen den Enden
const BLOCK_CHARS := ["b", "e", "a", "A", "c", "V"]
const RUN_CHARS := ["o", "z", "v"]
const SINGLE_CHARS := ["t", "k", "r", "m", "q", "j", "n", "y", "f", "&", "$", "^", "[", "]", "{", "}"]
const HEDGE_H := 1.3          # Hecken im Garten
const HOUSE_H := 3.4          # Hauswand im Garten

var game: Node
var index := 0
var data: Dictionary = {}
var cols := 20
var rows := 12
var raw: Array = []
var grid: Array = []
var flat: Array = []          # Hoehenziffer je Feld
var entities: Array = []
var luna_start := Vector3.ZERO
var start_yaw := -PI * 0.5
var light_mode := "night"
var wall_h := 2.6
var min_h := 0.0
var max_h := 0.0
var parents: Array = []
var windeln: Array = []
var pickups: Array = []
var stools: Array = []
var doors: Array = []
var gates: Array = []
var npcs: Array = []
var sitters: Dictionary = {}   # Mama und Papa auf dem Spielteppich (fuer Sprechblasen)
var quest_target = null       # Ablageplatz fuer den Aufgaben-Gegenstand (Couchtisch)
var bulbs: Array = []         # flackernde Lichter im Dunkeln
var screens: Array = []       # Bildschirmlichter im Gaming-Raum
var sprinklers: Array = []
var mowers: Array = []
var swings: Array = []
var robots: Array = []         # Saugroboter (Gaming-Raum)
var hammock_node: Node3D       # Haengematte am Teich (Schlussbild)
var mounds: Array = []         # Sandhuegel ohne etwas darunter ("!")
var sand_spots: Array = []     # Sandflecken auf dem Matsch
var salad_pos = null          # Ziel fuer Schnecki
var outdoor := false
var center := Vector3.ZERO
var goal_center := Vector3.ZERO
var t := 0.0


func build(g: Node, i: int) -> void:
	game = g
	index = i
	data = LevelData.LEVELS[i]
	light_mode = data.get("light", "night")
	outdoor = data.get("outdoor", false)
	wall_h = 1.4 if data.get("roof", false) else 2.6
	start_yaw = deg_to_rad(data.get("start_yaw", -90.0))
	_parse()
	center = Vector3(cols * TILE * 0.5, 0, rows * TILE * 0.5)
	_build_environment()
	_build_floor()
	_build_walls()
	if data.get("roof", false):
		_build_roof()
	_build_objects()
	if data.has("hammock"):
		var hm: Array = data["hammock"]
		var hammock := Models.hammock()
		hammock.position = tile_pos(hm[0], hm[1])
		hammock.rotation.y = deg_to_rad(hm[2])
		add_child(hammock)
		hammock_node = hammock
		_add_blocker(tile_pos(hm[0], hm[1]), Vector3(2.4, 1.0, 0.8).rotated(Vector3.UP, deg_to_rad(hm[2])).abs())
	_spawn_entities()


# --- Karte und Hoehen ---------------------------------------------------------------

func _parse() -> void:
	var lines: Array = data["map"]
	rows = lines.size()
	cols = (lines[0] as String).length()
	raw = []
	for y in rows:
		var line: String = lines[y]
		var row: Array = []
		for x in cols:
			row.append(line[x])
		raw.append(row)
	# Hoehenziffern
	flat = []
	var hmap: Array = data.get("heights", [])
	for y in rows:
		var row: Array = []
		for x in cols:
			row.append(int((hmap[y] as String)[x]) if not hmap.is_empty() else 0)
		flat.append(row)
	for r in data.get("raise", []):
		for y in range(r[1], r[3] + 1):
			for x in range(r[0], r[2] + 1):
				flat[y][x] = r[4]
	grid = []
	entities = []
	for y in rows:
		var row: Array = []
		for x in cols:
			var ch: String = raw[y][x]
			if ch in ENTITY_CHARS:
				entities.append({"ch": ch, "x": x, "y": y})
				ch = _floor_under(x, y)
			row.append(ch)
		grid.append(row)
	min_h = 999.0
	max_h = -999.0
	for y in rows:
		for x in cols:
			if grid[y][x] != "#":
				var h := float(flat[y][x]) * LevelData.STEP
				min_h = minf(min_h, h)
				max_h = maxf(max_h, h)
	if min_h > max_h:
		min_h = 0.0
		max_h = 0.0


func _floor_under(x: int, y: int) -> String:
	var count := {".": 0, "~": 0, "_": 0, ":": 0, ";": 0, ",": 0, "=": 0, "s": 0, "x": 0, "-": 0}
	for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = Vector2i(x, y) + o
		if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows:
			continue
		var ch: String = raw[n.y][n.x]
		if count.has(ch):
			count[ch] += 1
	var best := "."
	if outdoor:
		best = ","
	for k in ["~", "_", ":", ";", "=", "s", "x"]:
		if count[k] > count[best]:
			best = k
	return best


func tile(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return "#"
	return grid[y][x]


## Kuerzester Weg ueber die Felder (Breitensuche) von einer Weltposition zur anderen,
## als Liste von Feldmitten. Nur flache Felder ohne Wand und Moebel, keine Hoehenwechsel.
## Fuer Schnecki: Sie kriecht so um Beete und Baeume herum zum Salat.
func find_path(from: Vector3, to: Vector3) -> Array:
	var start := Vector2i(int(from.x / TILE), int(from.z / TILE))
	var goal := Vector2i(int(to.x / TILE), int(to.z / TILE))
	var came := {start: start}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + d
			if came.has(nb) or nb.x < 0 or nb.y < 0 or nb.x >= cols or nb.y >= rows:
				continue
			var ch := tile(nb.x, nb.y)
			# Ziel (Salat) darf betreten werden, sonst keine Waende, Moebel oder Rampen
			if nb != goal and (_is_wallish(ch) or ch in SINGLE_CHARS or ch in RAMP_CHARS):
				continue
			if flat[nb.y][nb.x] != flat[cur.y][cur.x]:
				continue
			came[nb] = cur
			queue.append(nb)
	if not came.has(goal):
		return [to]
	var cells: Array = []
	var c := goal
	while c != start:
		cells.push_front(c)
		c = came[c]
	var path: Array = []
	for cell in cells:
		path.append(tile_pos(cell.x, cell.y))
	# Am Salat nicht mitten hinein, sondern davor anhalten
	if path.size() > 0:
		var last: Vector3 = path[path.size() - 1]
		var before: Vector3 = path[path.size() - 2] if path.size() > 1 else from
		path[path.size() - 1] = before.lerp(last, 0.45)
	return path


func _walkable(ch: String) -> bool:
	return ch in [".", "~", "_", "d", "T", "X", "Z", "g", ":", ";", "i", "G", ",", "=", "s", "x", "u", "%", "!", "-", "/", "<"]


## Hoehe an Weltposition z im Feld (x, y). Treppen werden zwischen ihren Enden interpoliert.
func height_at(x: int, y: int, z: float) -> float:
	var ch := tile(x, y)
	if not ch in RAMP_CHARS:
		return float(flat[y][x]) * LevelData.STEP
	var y0 := y
	while tile(x, y0 - 1) == ch:
		y0 -= 1
	var y1 := y
	while tile(x, y1 + 1) == ch:
		y1 += 1
	var h_top := float(flat[maxi(y0 - 1, 0)][x]) * LevelData.STEP
	var h_bot := float(flat[mini(y1 + 1, rows - 1)][x]) * LevelData.STEP
	var z0 := y0 * TILE
	var z1 := (y1 + 1) * TILE
	return lerpf(h_top, h_bot, clampf((z - z0) / (z1 - z0), 0.0, 1.0))


func tile_pos(x: int, y: int) -> Vector3:
	var z := (y + 0.5) * TILE
	return Vector3((x + 0.5) * TILE, height_at(x, y, z), z)


func on_stairs(pos: Vector3) -> bool:
	return tile(int(pos.x / TILE), int(pos.z / TILE)) == "T"


## Sand aus dem Eimer auf den Matsch schuetten (hoechstens ein Fleck alle 35 cm).
## Gibt true zurueck, wenn ein neuer Fleck dazugekommen ist.
func pour_sand(pos: Vector3) -> bool:
	for spot in sand_spots:
		var d: Vector3 = spot - pos
		d.y = 0.0
		if d.length() < 0.35:
			return false
	sand_spots.append(pos)
	var patch := Models.sand_patch(randf_range(0.32, 0.42))
	patch.position = Vector3(pos.x, height_at(int(pos.x / TILE), int(pos.z / TILE), pos.z) + 0.012 + sand_spots.size() * 0.0001, pos.z)
	add_child(patch)
	# kurz aufploppen
	patch.scale *= 0.2
	var tw := patch.create_tween()
	tw.tween_property(patch, "scale", Vector3(1.0, 1.0, patch.scale.z * 5.0), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true


## Feld unter einer Weltposition (fuer Matsch und Rutsche).
func tile_at(pos: Vector3) -> String:
	return tile(int(pos.x / TILE), int(pos.z / TILE))


# --- Licht und Umgebung ------------------------------------------------------------------

func _build_environment() -> void:
	if light_mode == "day" or light_mode == "evening":
		_build_daylight()
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b1530") if light_mode == "night" else Color("06050a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3 if light_mode == "night" else 0.6
	env.glow_hdr_threshold = 1.2 if light_mode == "night" else 0.9
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	match light_mode:
		"dark":
			env.ambient_light_color = Color("8a90b8")
			env.ambient_light_energy = 0.07
			env.fog_enabled = true
			env.fog_light_color = Color("0c0b14")
			env.fog_density = 0.03
		"dim":
			env.ambient_light_color = Color("c8b8a0")
			env.ambient_light_energy = 0.16
			env.fog_enabled = true
			env.fog_light_color = Color("2a2420")
			env.fog_density = 0.02
		"afternoon":
			# Nachmittag drinnen: hell und warm
			env.background_color = Color("cfe3f5")
			env.ambient_light_color = Color("fff2e0")
			env.ambient_light_energy = 0.4
		_:
			env.ambient_light_color = Color("e8d8ff")
			env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if light_mode != "dark":
		var sun := DirectionalLight3D.new()
		sun.light_color = Color("d8dcff")
		sun.light_energy = 0.45 if light_mode == "night" else 0.12
		if light_mode == "afternoon":
			sun.light_color = Color("fff0d6")
			sun.light_energy = 0.45
		sun.shadow_enabled = true
		sun.rotation_degrees = Vector3(-62, 35, 0)
		add_child(sun)
	var has_bulbs := false
	for y in rows:
		for x in cols:
			if tile(x, y) == "i":
				has_bulbs = true
	if has_bulbs or light_mode == "dark":
		return
	# Warme Lampen in den Raeumen (wo keine Gluehbirnen eingezeichnet sind)
	for ly in range(3, rows, 5):
		for lx in range(4, cols, 6):
			if not _walkable(tile(lx, ly)):
				continue
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("ffc98a")
			lamp.light_energy = 1.1 if light_mode == "night" else 0.4
			if light_mode == "afternoon":
				lamp.light_energy = 0.45
			lamp.omni_range = 6.5
			lamp.position = tile_pos(lx, ly) + Vector3(0, minf(2.2, wall_h + 0.6), 0)
			add_child(lamp)


func _process(delta: float) -> void:
	t += delta
	var heart := get_node_or_null("herz") as Node3D
	if heart != null:
		heart.rotation.y += delta * 1.5
		heart.position.y = goal_center.y + 0.75 + sin(t * 3.0) * 0.08
	# Gluehbirnen flackern im Dunkeln
	for b in bulbs:
		var light: OmniLight3D = b.light
		var base: float = b.energy
		var flick := 1.0
		if light_mode == "dark":
			flick = 0.85 + 0.15 * sin(t * 13.0 + b.phase) * sin(t * 7.3 + b.phase * 2.0)
			if fmod(t + b.phase, 6.5) < 0.12:
				flick = 0.15
		light.light_energy = base * flick
	for s in screens:
		var l: OmniLight3D = s
		l.light_color = Color.from_hsv(fmod(t * 0.05 + l.position.x * 0.1, 1.0), 0.7, 1.0)


## Morgenlicht im Garten: Himmel, tief stehende warme Sonne, keine Lampen.
func _build_daylight() -> void:
	var evening := light_mode == "evening"
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("4a5fa8") if evening else Color("5f9ee8")
	sky_mat.sky_horizon_color = Color("f2a868") if evening else Color("cfe3f5")
	sky_mat.ground_horizon_color = Color("f2a868") if evening else Color("cfe3f5")
	sky_mat.ground_bottom_color = Color("6f9a55")
	sky_mat.sun_angle_max = 20.0
	sky_mat.energy_multiplier = 1.25
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.glow_enabled = true
	env.glow_intensity = 0.2
	env.fog_enabled = true
	env.fog_light_color = Color("e8b890") if evening else Color("b8d2ea")
	env.fog_density = 0.002
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffb070") if evening else Color("fff0d6")
	sun.light_energy = 0.85 if evening else 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	# abends steht die Sonne tief im Westen
	sun.rotation_degrees = Vector3(-18, 70, 0) if evening else Vector3(-38, -35, 0)
	add_child(sun)


# --- Boden -------------------------------------------------------------------------------

func _floor_kind(ch: String) -> String:
	match ch:
		"~":
			return "bath"
		"_", "1", "2", "Z":
			return "rug"
		":":
			return "concrete"
		";":
			return "carpet"
		",", "p", "O", "C", "y", "f", "7", "8", "I", "@", "9", "+", "J", "0", "&", "$", "^":
			return "grass"
		"!":
			return "sand"
		"=":
			return "path"
		"s":
			return "sand"
		"x":
			return "mud"
		"u":
			return "plastic"
		"-":
			return "wet"
		"/":
			return "carpet"
		">", "<":
			return "water"
		"T":
			return "wood"
		"#", "E", "h", "l":
			return "dark"
	return "grass" if outdoor else "wood"


## Bodenart eines Feldes: im Gartenhaeuschen Holzdielen statt Wiese.
func _floor_kind_at(ch: String, x: int, y: int) -> String:
	var kind := _floor_kind(ch)
	# Plattform des Kletterturms (erhoehte Felder draussen): Holzboden
	if kind == "grass" and outdoor and flat[y][x] > 0:
		return "wood"
	if kind == "grass" and data.has("shed_roof"):
		var r: Array = data["shed_roof"]
		if x >= r[0] and x <= r[2] and y >= r[1] and y <= r[3]:
			return "wood"
	return kind


func _floor_tint(ch: String, x: int, y: int) -> Color:
	var kind := _floor_kind_at(ch, x, y)
	if kind == "rug":
		var style: String = data.get("rug", "rosa")
		if style == "puzzle":
			return PUZZLE[(x + y * 2) % PUZZLE.size()]
		if style == "picknick":
			return Color("e0484f") if (x + y) % 2 == 0 else Color("fbf4ea")
		return Color("e57f9c") if style == "rosa" else Color("6f9fd6")
	if kind == "carpet":
		return Color("3e4a7a")
	if kind == "concrete":
		return Color("8c8a86")
	if kind == "dark":
		return Color("3b2e4e")
	if kind == "grass":
		return Color("5f9a3c")
	if kind == "path":
		return Color("a8977a")
	if kind == "sand":
		return Color("d4b06a")
	if kind == "mud":
		return Color("5e3d22")
	if kind == "plastic":
		return Color("e8463c") if (y % 2 == 0) else Color("f2c230")
	if kind == "wet":
		return Color("a8d4ee")
	if kind == "water":
		return Color("2f6f8f")
	return data.get("floor_tint", Color.WHITE)


static func _wood_texture() -> ImageTexture:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var plank_h := 32
	var shades: Array = []
	var joints: Array = []
	for p in size / plank_h:
		shades.append(rng.randf_range(-0.06, 0.06))
		joints.append(rng.randi_range(20, size - 20))
	for y in size:
		var p := y / plank_h
		var in_plank := y % plank_h
		for x in size:
			var grain := noise.get_noise_2d(x * 0.15, y * 2.2) * 0.07
			var base := Color("d9b083")
			var v: float = shades[p] + grain
			var c := base.lightened(v) if v > 0.0 else base.darkened(-v)
			if in_plank == 0 or in_plank == plank_h - 1 or absi(x - int(joints[p])) < 1:
				c = c.darkened(0.25)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _tile_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var grout := x % 32 < 2 or y % 32 < 2
			img.set_pixel(x, y, Color("b9d3de") if grout else Color("e3f1f6"))
	return ImageTexture.create_from_image(img)


## Gartenweg: unregelmaessige Steinplatten mit dunklen Fugen.
static func _stone_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	for y in size:
		for x in size:
			var joint := (x + (16 if y >= 64 else 0)) % 64 < 3 or y % 64 < 3
			var v := 0.82 + noise.get_noise_2d(x, y) * 0.12
			img.set_pixel(x, y, Color(0.45, 0.42, 0.38) if joint else Color(v, v * 0.97, v * 0.92))
	return ImageTexture.create_from_image(img)


static func _noise_texture(freq: float, low: float) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = freq
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 128
	tex.height = 128
	var ramp := Gradient.new()
	ramp.set_color(0, Color(low, low, low))
	ramp.set_color(1, Color(1, 1, 1))
	tex.color_ramp = ramp
	return tex


func _build_floor() -> void:
	var kinds := ["wood", "bath", "rug", "concrete", "carpet", "dark", "grass", "path", "sand", "mud", "plastic", "wet", "water"]
	var tools := {}
	var count := {}
	for kind in kinds:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[kind] = st
		count[kind] = 0
	for y in rows:
		for x in cols:
			var ch := tile(x, y)
			var kind := _floor_kind_at(ch, x, y)
			var st: SurfaceTool = tools[kind]
			count[kind] += 1
			var bands := 4 if ch in RAMP_CHARS else 1
			for k in bands:
				var x0 := x * TILE
				var x1 := (x + 1) * TILE
				var z0 := y * TILE + k * TILE / bands
				var z1 := y * TILE + (k + 1) * TILE / bands
				var h0 := height_at(x, y, z0)
				var h1 := height_at(x, y, z1)
				var col := _floor_tint(ch, x, y)
				if ch == "T":
					col = Color(0.92, 0.85, 0.8) if k % 2 == 0 else Color.WHITE
					if outdoor:
						col = Color("b07a48") if k % 2 == 0 else Color("8a5a32")
				var normal := Vector3(0, z1 - z0, -(h1 - h0)).normalized()
				var quad := [Vector3(x0, h0, z0), Vector3(x1, h0, z0), Vector3(x1, h1, z1), Vector3(x0, h1, z1)]
				for idx in [0, 1, 2, 0, 2, 3]:
					st.set_color(col)
					st.set_normal(normal)
					var p: Vector3 = quad[idx]
					st.set_uv(Vector2(p.x, p.z) / TILE)
					st.add_vertex(p)
	var textures := {"wood": _wood_texture(), "bath": _tile_texture(), "rug": _noise_texture(0.3, 0.88),
		"concrete": _noise_texture(0.15, 0.7), "carpet": _noise_texture(0.4, 0.8), "dark": null,
		"grass": _noise_texture(0.5, 0.72), "path": _stone_texture(), "sand": _noise_texture(0.9, 0.85),
		"mud": _noise_texture(0.25, 0.6), "plastic": null, "wet": _tile_texture(), "water": _noise_texture(0.2, 0.8)}
	var scales := {"wood": Vector3(0.5, 0.5, 1), "bath": Vector3(1, 1, 1), "rug": Vector3(2, 2, 1),
		"concrete": Vector3(0.7, 0.7, 1), "carpet": Vector3(2, 2, 1), "dark": Vector3.ONE,
		"grass": Vector3(1.5, 1.5, 1), "path": Vector3(0.6, 0.6, 1), "sand": Vector3(2, 2, 1),
		"mud": Vector3(1, 1, 1), "plastic": Vector3.ONE, "wet": Vector3(1, 1, 1), "water": Vector3(0.5, 0.5, 1)}
	var all := SurfaceTool.new()
	all.begin(Mesh.PRIMITIVE_TRIANGLES)
	for kind in kinds:
		if count[kind] == 0:
			continue
		var mesh: ArrayMesh = (tools[kind] as SurfaceTool).commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.9 if kind in ["rug", "carpet", "concrete", "grass", "path", "sand"] else 0.7
		if kind == "mud":
			m.roughness = 0.85
			m.metallic_specular = 0.1
		if kind == "plastic":
			m.roughness = 0.3
		# Sand, Matsch und Rutsche: Farben wie angegeben (sonst wirken sie im Tageslicht ausgewaschen)
		if kind in ["sand", "mud", "plastic", "water"]:
			m.vertex_color_is_srgb = true
		if kind == "wet":
			# nasse Fliesen glaenzen
			m.roughness = 0.08
			m.metallic_specular = 0.9
		if kind == "water":
			m.roughness = 0.05
			m.metallic_specular = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if textures[kind] != null:
			m.albedo_texture = textures[kind]
			m.uv1_scale = scales[kind]
		mi.material_override = m
		add_child(mi)
		all.append_from(mesh, 0, Transform3D.IDENTITY)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := all.commit().create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_build_slabs()
	if outdoor:
		_build_surroundings()


## Draussen: Wiese bis zum Horizont, damit der Garten nicht in der Luft haengt.
func _build_surroundings() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	ground.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("5a9238")
	m.albedo_texture = _noise_texture(0.5, 0.72)
	m.uv1_scale = Vector3(80, 80, 1)
	m.roughness = 0.95
	ground.material_override = m
	ground.position = center + Vector3(0, min_h - 0.02, 0)
	add_child(ground)


## Dicke Bodenplatten unter allen flachen Feldern, damit niemand durch den Boden faellt.
func _build_slabs() -> void:
	for y in rows:
		var x := 0
		while x < cols:
			if tile(x, y) in RAMP_CHARS:
				x += 1
				continue
			var start := x
			var h: int = flat[y][x]
			while x < cols and not tile(x, y) in RAMP_CHARS and flat[y][x] == h:
				x += 1
			var top := float(h) * LevelData.STEP
			var slab := StaticBody3D.new()
			slab.collision_layer = Layers.WORLD
			slab.collision_mask = 0
			slab.position = Vector3((start + x) * TILE * 0.5, top - 0.5, (y + 0.5) * TILE)
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3((x - start) * TILE, 1.0, TILE)
			cs.shape = b
			slab.add_child(cs)
			add_child(slab)


# --- Waende und Dach ---------------------------------------------------------------------

func _is_wallish(ch: String) -> bool:
	return ch == "#" or ch == "E" or ch == "h" or ch == "l"


## Oberkante einer Wand. Draussen sind "#" Hecken, "l" Holzwaende des Kletterturms
## und "h"/"E" die Hauswand. Draussen steht jede Wand auf der Hoehe ihres eigenen Feldes.
func _wall_top_for(ch: String, x: int, y: int) -> float:
	if not outdoor:
		return _wall_top()
	var base := float(flat[y][x]) * LevelData.STEP
	match ch:
		"#":
			return base + HEDGE_H
		"l":
			return base + 1.0
	return base + float(data.get("house_h", HOUSE_H))


## Art einer Wand fuer Material und Hoehe: "hedge", "timber" (Kletterturm) oder "wall".
func _wall_kind(ch: String) -> String:
	if outdoor and ch == "#":
		return "hedge"
	if ch == "l":
		return "timber"
	return "wall"


static func _hedge_texture() -> NoiseTexture2D:
	var tex := _noise_texture(0.9, 0.45)
	return tex


func _wall_top() -> float:
	return max_h + wall_h


func _build_walls() -> void:
	var base := min_h - 0.1
	var top := _wall_top()
	var wall_col: Color = data.get("wall", Color("e7b9c9"))
	var wall_mat := Models.mat(wall_col, 0.9)
	var cap_mat := Models.mat(Color("3b2e4e"), 0.9)
	var timber_cap := Models.mat(Color("6e4a2a"), 0.9)
	var base_mat := Models.mat(Color("f4ead8"), 0.7)
	var hedge_mat := StandardMaterial3D.new()
	hedge_mat.albedo_color = Color("4f8a3a")
	hedge_mat.albedo_texture = _hedge_texture()
	hedge_mat.uv1_triplanar = true
	hedge_mat.uv1_scale = Vector3(0.8, 0.8, 0.8)
	hedge_mat.roughness = 1.0
	var timber_mat := StandardMaterial3D.new()
	timber_mat.albedo_color = Color("b98a55")
	timber_mat.albedo_texture = _wood_texture()
	timber_mat.uv1_triplanar = true
	timber_mat.uv1_scale = Vector3(0.6, 0.6, 0.6)
	for y in rows:
		var x := 0
		while x < cols:
			if not _is_wallish(tile(x, y)):
				x += 1
				continue
			var start := x
			var kind := _wall_kind(tile(x, y))
			while x < cols and _is_wallish(tile(x, y)) and _wall_kind(tile(x, y)) == kind and flat[y][x] == flat[y][start]:
				x += 1
			var hedge := kind == "hedge"
			var length := (x - start) * TILE
			var c := Vector3(start * TILE + length * 0.5, 0, (y + 0.5) * TILE)
			var run_top := _wall_top_for(tile(start, y), start, y)
			var material: Material = wall_mat
			if hedge:
				material = hedge_mat
			elif kind == "timber":
				material = timber_mat
			_add_box(c + Vector3(0, (base + run_top) * 0.5, 0), Vector3(length, run_top - base, TILE * (0.9 if hedge else 1.0)),
				material, true)
			if not data.get("roof", false) and not hedge:
				var cap: Material = timber_cap if kind == "timber" else cap_mat
				_add_box(c + Vector3(0, run_top + 0.03, 0), Vector3(length + 0.02, 0.06, TILE + 0.02), cap, false)
	if outdoor and not data.has("shed_roof"):
		_build_house_windows()
	if data.has("shed_roof"):
		_build_shed_roof(data["shed_roof"])
	# Fussleisten, wo Boden an die Wand grenzt
	for y in rows:
		for x in cols:
			if not _is_wallish(tile(x, y)):
				continue
			for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var nx: int = x + o.x
				var ny: int = y + o.y
				var nch := tile(nx, ny)
				if _is_wallish(nch) or nch == "D" or nch in RAMP_CHARS or nx < 0 or ny < 0 or nx >= cols or ny >= rows or outdoor:
					continue
				var h := tile_pos(nx, ny).y
				var p := Vector3((x + 0.5) * TILE + o.x * TILE * 0.5, h + 0.06, (y + 0.5) * TILE + o.y * TILE * 0.5)
				var size := Vector3(0.04, 0.12, TILE) if o.x != 0 else Vector3(TILE, 0.12, 0.04)
				_add_box(p, size, base_mat, false)
	# Tueren in Waenden: Sturz ueber der Oeffnung
	for y in rows:
		for x in cols:
			var ch := tile(x, y)
			if ch == "D" or ch == "d" and (_is_wallish(tile(x - 1, y)) or _is_wallish(tile(x, y - 1))):
				var c := tile_pos(x, y)
				var bottom := c.y + DOOR_H
				if top > bottom:
					_add_box(Vector3(c.x, (bottom + top) * 0.5, c.z), Vector3(TILE, top - bottom, TILE), wall_mat, true)


## Garten: Fenster mit Rahmen in der Hauswand ("h"), jedes vierte Feld, zur Gartenseite (+z).
func _build_house_windows() -> void:
	var glass := Models.mat(Color("9cc4e4"), 0.15)
	var frame := Models.mat(Color("f7f3ea"), 0.6)
	for y in rows:
		for x in cols:
			if tile(x, y) != "h" or x % 4 != 1 or not _walkable(tile(x, y + 1)) and tile(x, y + 1) != ",":
				continue
			var p := tile_pos(x, y + 1)
			var face := (y + 1) * TILE + 0.01
			_add_box(Vector3(p.x, max_h + 1.75, face), Vector3(TILE * 0.85, 1.05, 0.04), frame, false)
			_add_box(Vector3(p.x, max_h + 1.75, face + 0.01), Vector3(TILE * 0.7, 0.9, 0.04), glass, false)
			_add_box(Vector3(p.x, max_h + 1.75, face + 0.03), Vector3(0.05, 0.9, 0.02), frame, false)


## Grenzt ein Feld an Wasser? (fuer Schilf am Ufer)
func _next_to_water(x: int, y: int) -> bool:
	for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if tile(x + o.x, y + o.y) == ">":
			return true
	return false


## Flachdach ueber dem Gartenhaeuschen (Rechteck in Feldern), damit es drinnen daemmrig ist.
func _build_shed_roof(r: Array) -> void:
	var x0: int = r[0]
	var y0: int = r[1]
	var x1: int = r[2]
	var y1: int = r[3]
	var top := float(data.get("house_h", HOUSE_H)) + float(flat[y0][x0]) * LevelData.STEP
	var w := (x1 - x0 + 1) * TILE + 0.4
	var d := (y1 - y0 + 1) * TILE + 0.4
	var c := Vector3((x0 + x1 + 1) * TILE * 0.5, top + 0.08, (y0 + y1 + 1) * TILE * 0.5)
	_add_box(c, Vector3(w, 0.16, d), Models.mat(Color("5a4a3e"), 0.95), true)


## Satteldach ueber dem ganzen Stockwerk: First in der Mitte (entlang x), unten auf den Waenden.
func _build_roof() -> void:
	var w := cols * TILE
	var d := rows * TILE
	var eave := max_h + wall_h
	var ridge := eave + 1.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [
		[Vector3(0, eave, 0), Vector3(w, eave, 0), Vector3(w, ridge, d * 0.5), Vector3(0, ridge, d * 0.5)],
		[Vector3(0, ridge, d * 0.5), Vector3(w, ridge, d * 0.5), Vector3(w, eave, d), Vector3(0, eave, d)],
	]
	for q in pts:
		for idx in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = q[idx]
			st.set_uv(Vector2(p.x, p.z + p.y) / TILE)
			st.add_vertex(p)
	# Giebel an beiden Enden
	for gx in [0.0, w]:
		for p in [Vector3(gx, eave, 0), Vector3(gx, ridge, d * 0.5), Vector3(gx, eave, d)]:
			st.set_uv(Vector2(p.z, p.y) / TILE)
			st.add_vertex(p)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_texture = _wood_texture()
	m.albedo_color = Color(0.55, 0.45, 0.38)
	m.uv1_scale = Vector3(0.5, 0.5, 1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	mi.material_override = m
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	# Dachbalken
	var beam := Models.mat(Color("6b4f3a"), 0.9)
	for i in range(1, cols, 3):
		var x := i * TILE
		_add_box(Vector3(x, (eave + ridge) * 0.5, d * 0.25), Vector3(0.12, 0.12, sqrt(pow(d * 0.5, 2) + pow(ridge - eave, 2))), beam, false).rotation.x = -atan2(ridge - eave, d * 0.5)
		_add_box(Vector3(x, (eave + ridge) * 0.5, d * 0.75), Vector3(0.12, 0.12, sqrt(pow(d * 0.5, 2) + pow(ridge - eave, 2))), beam, false).rotation.x = atan2(ridge - eave, d * 0.5)
	# Kleines Fenster im Giebel: Mondlicht faellt schraeg herein
	var moon := SpotLight3D.new()
	moon.light_color = Color("b8c8ff")
	moon.light_energy = 3.0
	moon.spot_range = w * 1.2
	moon.spot_angle = 28.0
	moon.shadow_enabled = true
	moon.position = Vector3(w - 0.3, (eave + ridge) * 0.5, d * 0.5)
	moon.rotation_degrees = Vector3(-25, 90, 0)
	add_child(moon)
	var window := MeshInstance3D.new()
	var pane := QuadMesh.new()
	pane.size = Vector2(0.9, 0.7)
	window.mesh = pane
	window.material_override = Models.mat(Color("9fb4ff"), 0.3, 2.5)
	window.position = Vector3(w - 0.02, (eave + ridge) * 0.5, d * 0.5)
	window.rotation_degrees = Vector3(0, -90, 0)
	add_child(window)
	# Staubflusen in der Luft
	var dust := CPUParticles3D.new()
	dust.amount = 160
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	var mote := SphereMesh.new()
	mote.radius = 0.012
	mote.height = 0.024
	dust.mesh = mote
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1, 0.95, 0.85, 0.55)
	dust.material_override = dm
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(w * 0.45, 1.0, d * 0.4)
	dust.gravity = Vector3(0, -0.01, 0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.06
	dust.spread = 180.0
	dust.position = Vector3(w * 0.5, max_h + 1.2, d * 0.5)
	add_child(dust)


func _add_box(pos: Vector3, size: Vector3, material: Material, collide: bool, layer: int = Layers.WORLD) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Models.box(size)
	mi.material_override = material
	mi.position = pos
	if not collide:
		add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = pos
	mi.position = Vector3.ZERO
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body


## Tatsaechliche Groesse eines Moebelstuecks (Modelle werden ohne Verzerren eingepasst).
func _real_size(piece: Node3D) -> Vector3:
	var s := Models.measure(piece).size * piece.scale.x
	if absf(sin(piece.rotation.y)) > 0.7:
		s = Vector3(s.z, s.y, s.x)
	return Vector3(maxf(s.x, 0.3), maxf(s.y, 0.3), maxf(s.z, 0.3))


func _add_blocker(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.position = pos + Vector3(0, size.y * 0.5, 0)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


# --- Moebel, Tueren, Gitter, Ausgang, Ziel ------------------------------------------------

func _wall_along_x(x: int, y: int) -> bool:
	return _is_wallish(tile(x - 1, y)) or _is_wallish(tile(x + 1, y))


## Drehung, damit die Vorderseite eines Moebels zu einem freien Nachbarfeld zeigt.
func _face_open(x: int, y: int) -> float:
	for pair in [[Vector2i(0, 1), PI], [Vector2i(0, -1), 0.0], [Vector2i(1, 0), -PI * 0.5], [Vector2i(-1, 0), PI * 0.5]]:
		var o: Vector2i = pair[0]
		if _walkable(tile(x + o.x, y + o.y)):
			return pair[1]
	return 0.0


func _place(piece: Node3D, pos: Vector3, yaw: float) -> void:
	piece.position = pos
	piece.rotation.y = yaw
	add_child(piece)
	_add_blocker(pos, _real_size(piece))


func _build_objects() -> void:
	var o_style: String = data.get("o_style", "kommode")
	for y in rows:
		for x in cols:
			var ch := tile(x, y)
			var p := tile_pos(x, y)
			if ch in BLOCK_CHARS and tile(x - 1, y) != ch and tile(x, y - 1) != ch:
				var w := 1
				while tile(x + w, y) == ch:
					w += 1
				var h := 1
				while tile(x, y + h) == ch:
					h += 1
				var size := Vector3(w * TILE * 0.95, 1.0, h * TILE * 0.95)
				var piece: Node3D
				match ch:
					"b":
						size.y = 1.05
						piece = Models.crib(size)
					"e":
						size.y = 0.9
						piece = Models.parents_bed(size)
					"a":
						size.y = 0.7
						piece = Models.bathtub(size)
					"A":
						size.y = 1.3
						piece = Models.car(size)
					"V":
						size.y = 0.45
						size.z = TILE * 0.7
						piece = Models.coffee_table(size)
					_:
						size.y = 0.8
						piece = Models.dining_table(size)
				var block_pos := p + Vector3((w - 1) * TILE * 0.5, 0, (h - 1) * TILE * 0.5)
				_place(piece, block_pos, 0.0)
				if ch == "V":
					quest_target = block_pos + Vector3(0, size.y + 0.03, 0)
			elif ch in RUN_CHARS and tile(x - 1, y) != ch:
				var run := 1
				while tile(x + run, y) == ch:
					run += 1
				var piece: Node3D
				match ch:
					"z":
						piece = Models.kitchen(Vector3(run * TILE * 0.95, 0.95, TILE * 0.7))
					"v":
						piece = Models.gaming_desk(Vector3(run * TILE * 0.95, 0.8, TILE * 0.7))
					_:
						var size := Vector3(run * TILE * 0.95, 0.9, TILE * 0.7)
						piece = Models.sofa(size) if o_style == "sofa" else Models.dresser(size)
				var yaw := PI if _walkable(tile(x, y + 1)) else 0.0
				_place(piece, p + Vector3((run - 1) * TILE * 0.5, 0, 0), yaw)
				if ch == "v":
					for i in run:
						var glow := OmniLight3D.new()
						glow.light_energy = 1.4
						glow.omni_range = 3.5
						glow.position = tile_pos(x + i, y) + Vector3(0, 1.1, 0)
						add_child(glow)
						screens.append(glow)
			elif ch in SINGLE_CHARS:
				var yaw := _face_open(x, y)
				var piece: Node3D
				match ch:
					"t":
						piece = Models.toys(x * 31 + y * 17 + index)
						piece.position = p
						add_child(piece)
						_add_blocker(p, Vector3(TILE * 0.85, 0.5, TILE * 0.85))
						continue
					"k":
						piece = Models.boxes()
					"r":
						piece = Models.chest()
					"m":
						piece = Models.washer()
					"q":
						piece = Models.toilet()
					"j":
						piece = Models.wardrobe()
					"y":
						piece = Models.tree(x * 13 + y * 7)
						piece.position = p
						add_child(piece)
						_add_blocker(p, Vector3(TILE * 0.5, 2.0, TILE * 0.5))
						continue
					"f":
						piece = Models.flowerbed()
					"&":
						piece = Models.veggie_bed()
					"$":
						piece = Models.wheelbarrow()
					"^":
						piece = Models.watering_can()
					"[":
						piece = Models.laundry_basket()
					"]":
						piece = Models.towels()
					"{":
						piece = Models.shampoo()
					"}":
						piece = Models.gaming_chair()
					_:
						piece = Models.shelf()
				_place(piece, p, yaw)
			match ch:
				"i":
					_build_bulb(p)
				"/":
					var c := Models.cables(x * 31 + y * 7)
					c.position = p
					add_child(c)
				">":
					# Seerosen auf manchen Wasserfeldern, Wasser ist nicht begehbar
					_add_blocker(p + Vector3(0, -0.2, 0), Vector3(TILE, 1.4, TILE))
					if (x * 7 + y * 13) % 5 == 0:
						var lily := Models.lily_pad()
						lily.position = p + Vector3(0.15, 0.02, -0.1)
						lily.rotation.y = float(x + y)
						add_child(lily)
				"<":
					var stone := Models.stepping_stone(x * 3 + y)
					stone.position = p
					add_child(stone)
				",":
					# Schilf am Teichufer
					if _next_to_water(x, y) and (x * 5 + y * 3) % 3 == 0:
						var reed := Models.reeds()
						reed.position = p + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
						add_child(reed)
				"%":
					var web := Models.cobweb()
					web.position = p + Vector3(0, 1.7, 0)
					add_child(web)
				"D":
					var door := DoorScript.new() as Door
					door.position = p
					if not _wall_along_x(x, y):
						door.rotation.y = PI * 0.5
					add_child(door)
					door.build(TILE, DOOR_H, Color("a8713f"))
					doors.append(door)
				"d":
					var leaf := Node3D.new()
					leaf.position = p
					if not _wall_along_x(x, y):
						leaf.rotation.y = PI * 0.5
					add_child(leaf)
					Models.part(leaf, Models.box(Vector3(TILE - 0.06, DOOR_H - 0.02, 0.07)), Color("a8713f"), Vector3(-TILE * 0.5 + 0.04, DOOR_H * 0.5, TILE * 0.5 - 0.04), Vector3(0, PI * 0.5, 0))
				"E":
					var deco := Node3D.new()
					if _wall_along_x(x, y):
						# Tuer in einer Wand entlang x (Hauswand im Garten): Vorderseite nach +z
						deco.position = p + Vector3(0, 0, TILE * 0.5 + 0.02)
					else:
						deco.position = p + Vector3(TILE * 0.5 + 0.02, 0, 0)
						deco.rotation.y = PI * 0.5
					add_child(deco)
					Models.part(deco, Models.box(Vector3(TILE - 0.1, DOOR_H, 0.05)), Color("7d5634"), Vector3(0, DOOR_H * 0.5, 0))
					Models.part(deco, Models.sphere(0.035), Color("f2c94c"), Vector3(0.4, 1.95, -0.04))
				"G":
					if tile(x - 1, y) != "G":
						var run := 1
						while tile(x + run, y) == "G":
							run += 1
						var gate := GateScript.new() as Gate
						gate.position = p + Vector3((run - 1) * TILE * 0.5, 0, 0)
						add_child(gate)
						gate.build(run * TILE)
						for i in run:
							gate.tiles.append(tile_pos(x + i, y))
						gates.append(gate)
				"X":
					if tile(x - 1, y) != "X" and tile(x, y - 1) != "X":
						_build_exit(p, x, y)
				"Z":
					goal_center = p
					_build_goal(p)
				"1", "2":
					var sitter := Models.adult("Mama" if ch == "1" else "Papa", true)
					sitter.position = p
					sitter.rotation.y = -PI * 0.5 if ch == "1" else PI * 0.5
					add_child(sitter)
					sitters["Mama" if ch == "1" else "Papa"] = sitter
					var tag := Label3D.new()
					tag.text = "Mama" if ch == "1" else "Papa"
					tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					tag.font_size = 48
					tag.pixel_size = 0.005
					tag.outline_size = 10
					tag.position = p + Vector3(0, 1.45, 0)
					tag.add_to_group("namensschild")
					add_child(tag)
					_add_blocker(p, Vector3(TILE * 0.7, 1.0, TILE * 0.7))


func _build_bulb(p: Vector3) -> void:
	var ceiling := _wall_top() if not data.get("roof", false) else p.y + 2.4
	var lamp_y := minf(p.y + 2.3, ceiling - 0.1)
	var bulb := Models.bulb()
	bulb.position = Vector3(p.x, lamp_y - 0.35, p.z)
	add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color("ffbe6e")
	var energy := 1.6 if light_mode == "dark" else 1.2
	light.light_energy = energy
	light.omni_range = 6.0
	light.shadow_enabled = light_mode == "dark"
	light.position = Vector3(p.x, lamp_y - 0.45, p.z)
	add_child(light)
	bulbs.append({"light": light, "energy": energy, "phase": randf() * 10.0})


## Ausgang (Treppe). Belegen mehrere X-Felder einen Block, gibt es nur einen Ausgang ueber allen.
func _build_exit(p: Vector3, x: int, y: int) -> void:
	var w := 1
	while tile(x + w, y) == "X":
		w += 1
	var h := 1
	while tile(x, y + h) == "X":
		h += 1
	var c := p + Vector3((w - 1) * TILE * 0.5, 0, (h - 1) * TILE * 0.5)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Layers.LUNA
	area.position = c
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w * TILE * 0.8, 1.0, h * TILE * 0.8)
	cs.shape = shape
	cs.position.y = 0.5
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Luna:
			game.reach_exit())
	var glow := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(w * TILE * 0.9, h * TILE * 0.9)
	glow.mesh = quad
	glow.material_override = Models.mat(Color(1.0, 0.85, 0.45), 0.5, 2.0)
	glow.position = c + Vector3(0, 0.02, 0)
	add_child(glow)
	var sign := Label3D.new()
	sign.text = data.get("exit_label", "Weiter ➜")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 72
	sign.pixel_size = 0.005
	sign.outline_size = 14
	sign.modulate = Color("fff2b0")
	sign.position = c + Vector3(0, 1.3, 0)
	sign.visibility_range_begin = 2.2
	add_child(sign)
	var light := OmniLight3D.new()
	light.light_color = Color("ffd98a")
	light.light_energy = 1.5
	light.omni_range = 3.0
	light.position = c + Vector3(0, 0.8, 0)
	add_child(light)


func _build_goal(p: Vector3) -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Layers.LUNA
	area.position = p
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(TILE * 0.7, 1.0, TILE * 0.7)
	cs.shape = shape
	cs.position.y = 0.5
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Luna:
			game.reach_goal())
	var heart := Models.heart_mesh(0.45, Color("ff5d7a"))
	heart.name = "herz"
	heart.position = p + Vector3(0, 0.75, 0)
	add_child(heart)
	var light := OmniLight3D.new()
	light.light_color = Color("ff9fb8")
	light.light_energy = 1.4
	light.omni_range = 3.0
	light.position = p + Vector3(0, 1.0, 0)
	add_child(light)


# --- Figuren ---------------------------------------------------------------------------

func _patrol_end(x: int, y: int, dir: Vector2i) -> Vector2i:
	var c := Vector2i(x, y)
	while PARENT_TILES.has(tile(c.x + dir.x, c.y + dir.y)):
		c += dir
	return c


## Moegliche Plaetze fuer den Wachhund: flacher, freier Boden, mindestens min_dist von Luna weg,
## nicht direkt an Ausgang, Treppe, Gegenstaenden oder anderen Figuren. Mit Blickrichtung ins Freie.
func dog_spots(luna_pos: Vector3, min_dist: float) -> Array:
	var spots: Array = []
	var free_floor := [".", "~", "_", ":", ";", "i", ",", "="]
	var avoid: Array = []
	for n in pickups + npcs + parents + stools:
		if is_instance_valid(n):
			avoid.append((n as Node3D).global_position)
	for y in rows:
		for x in cols:
			if not tile(x, y) in free_floor:
				continue
			var near_special := false
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if tile(x + ox, y + oy) in ["X", "T", "G", "Z", "D"]:
						near_special = true
			if near_special:
				continue
			var p := tile_pos(x, y)
			if p.distance_to(luna_pos) < min_dist:
				continue
			var crowded := false
			for a in avoid:
				if (a as Vector3).distance_to(p) < 1.8:
					crowded = true
			if crowded:
				continue
			# Blickrichtung: dorthin, wo am meisten freier Boden ist
			var best_yaw := 0.0
			var best_free := -1
			for pair in [[Vector2i(0, 1), PI], [Vector2i(0, -1), 0.0], [Vector2i(1, 0), -PI * 0.5], [Vector2i(-1, 0), PI * 0.5]]:
				var o: Vector2i = pair[0]
				var free := 0
				for k in range(1, 5):
					if _walkable(tile(x + o.x * k, y + o.y * k)):
						free += 1
					else:
						break
				if free > best_free:
					best_free = free
					best_yaw = pair[1]
			if best_free >= 1:
				spots.append({"pos": p, "yaw": best_yaw})
	return spots


## Eine Windel (oder ein anderer Gegner) an einer Weltposition erzeugen.
func spawn_enemy(kind: String, pos: Vector3) -> Node3D:
	var enemy := WindelScript.new() as Windel
	enemy.position = pos
	add_child(enemy)
	enemy.setup(kind, game)
	enemy.home = pos
	windeln.append(enemy)
	return enemy


func _spawn_entities() -> void:
	var dirs: Dictionary = data.get("dirs", {})
	for e in entities:
		var ch: String = e.ch
		var x: int = e.x
		var y: int = e.y
		var p := tile_pos(x, y)
		match ch:
			"L":
				luna_start = p + Vector3(0, 0.1, 0)
			"H":
				var stool := StoolScript.new() as Stool
				stool.position = p
				add_child(stool)
				stool.setup()
				stools.append(stool)
			"B", "N", "C", "I", "@", "(", ")", "|":
				var npc := NpcScript.new() as NPC
				npc.position = p
				add_child(npc)
				npc.setup(NPC_NAMES[ch], game)
				npc.rotation.y = start_yaw + PI
				npcs.append(npc)
				if ch == "B":
					_add_blocker(p, Vector3(TILE * 0.8, 1.1, TILE * 0.8))
			"!":
				var mound := Models.sand_mound()
				mound.position = p
				add_child(mound)
				mounds.append(mound)
			"J":
				var swing: Node3D = SwingScript.new()
				swing.position = p
				add_child(swing)
				swing.setup(game, float(x + y) * 0.9)
				swings.append(swing)
			"0":
				var salad := Models.lettuce()
				salad.position = p
				add_child(salad)
				salad_pos = p
			"*":
				# Schon in einem frueheren Versuch gefunden: liegt nicht nochmal da.
				if game.gold_found.has(index):
					continue
				var gold := PickupScript.new() as Pickup
				gold.position = p
				add_child(gold)
				gold.setup(ch, game)
				pickups.append(gold)
			"p":
				var spr := SprinklerScript.new() as Sprinkler
				spr.position = p
				add_child(spr)
				spr.setup(game, float(x * 1.7 + y))
				sprinklers.append(spr)
			"O":
				var d: Vector2i = dirs.get(ch, Vector2i.RIGHT)
				var end_b := _patrol_end(x, y, d)
				var end_a := _patrol_end(x, y, -d)
				var mower := MowerScript.new() as Maehroboter
				mower.position = p
				add_child(mower)
				mower.setup(game, tile_pos(end_a.x, end_a.y), tile_pos(end_b.x, end_b.y))
				mowers.append(mower)
			"'":
				var rd: Vector2i = dirs.get(ch, Vector2i.RIGHT)
				var r_end_b := _patrol_end(x, y, rd)
				var r_end_a := _patrol_end(x, y, -rd)
				var robot: Node3D = RobotScript.new()
				robot.position = p
				add_child(robot)
				robot.setup(game, tile_pos(r_end_a.x, r_end_a.y), tile_pos(r_end_b.x, r_end_b.y))
				robots.append(robot)
			"F", "S", "R", "U", "Y", "Q":
				var pick := PickupScript.new() as Pickup
				pick.position = p
				add_child(pick)
				pick.setup(ch, game)
				pickups.append(pick)
			"M", "P":
				var d: Vector2i = dirs.get(ch, Vector2i.RIGHT)
				var end_b := _patrol_end(x, y, d)
				var end_a := _patrol_end(x, y, -d)
				var parent := ParentScript.new() as ParentAI
				parent.position = p
				add_child(parent)
				parent.setup("Mama" if ch == "M" else "Papa", game, tile_pos(end_a.x, end_a.y), tile_pos(end_b.x, end_b.y), Vector3(d.x, 0, d.y))
				parents.append(parent)
			_:
				if ENEMY_KINDS.has(ch):
					spawn_enemy(ENEMY_KINDS[ch], p)
