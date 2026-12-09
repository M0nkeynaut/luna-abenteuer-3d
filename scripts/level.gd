extends Node3D
## Baut ein Level aus seiner Textkarte (siehe levels.gd).

const Models := preload("res://scripts/models.gd")
const Layers := preload("res://scripts/props.gd")
const LevelData := preload("res://scripts/levels.gd")
const StoolScript := preload("res://scripts/stool.gd")
const DoorScript := preload("res://scripts/door.gd")
const GateScript := preload("res://scripts/gate.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const WindelScript := preload("res://scripts/windel.gd")
const ParentScript := preload("res://scripts/parent_ai.gd")

const TILE := 1.2
const WALL_H := 2.6
const DOOR_H := 2.15
const COLS := 20
const ROWS := 12
const PUZZLE := [Color("f4707f"), Color("f6a55a"), Color("f2d04a"), Color("62c98a"), Color("5fa8ee")]
const PARENT_TILES := [".", "~", "_", "d", "g"]

var game: Node
var index := 0
var data: Dictionary = {}
var raw: Array = []
var grid: Array = []
var entities: Array = []
var luna_start := Vector3.ZERO
var start_yaw := -PI * 0.5
var parents: Array = []
var windeln: Array = []
var pickups: Array = []
var stools: Array = []
var doors: Array = []
var gates: Array = []
var center := Vector3.ZERO
var goal_center := Vector3.ZERO
var low := 0.0
var lower_from := 99
var stair_top := -1
var stair_bottom := -1


func build(g: Node, i: int) -> void:
	game = g
	index = i
	data = LevelData.LEVELS[i]
	low = data.get("lower_height", 0.0)
	lower_from = data.get("lower_from_row", 99)
	_parse()
	center = Vector3(COLS * TILE * 0.5, 0, ROWS * TILE * 0.5)
	_build_environment()
	_build_floor()
	_build_walls()
	_build_objects()
	_spawn_entities()


# --- Karte lesen --------------------------------------------------------------------

func _parse() -> void:
	var rows: Array = data["map"]
	raw = []
	for y in ROWS:
		var line: String = rows[y]
		var row: Array = []
		for x in COLS:
			row.append(line[x])
		raw.append(row)
	grid = []
	entities = []
	for y in ROWS:
		var row: Array = []
		for x in COLS:
			var ch: String = raw[y][x]
			if ch in ["L", "w", "W", "K", "M", "P", "H", "F", "S", "R"]:
				entities.append({"ch": ch, "x": x, "y": y})
				ch = _floor_under(x, y)
			if ch == "T":
				if stair_top < 0:
					stair_top = y
				stair_bottom = y
			row.append(ch)
		grid.append(row)


func _floor_under(x: int, y: int) -> String:
	var count := {".": 0, "~": 0, "_": 0}
	for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = Vector2i(x, y) + o
		if n.x < 0 or n.y < 0 or n.x >= COLS or n.y >= ROWS:
			continue
		var ch: String = raw[n.y][n.x]
		if count.has(ch):
			count[ch] += 1
	var best := "."
	for k in ["~", "_"]:
		if count[k] > count[best]:
			best = k
	return best


func tile(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= COLS or y >= ROWS:
		return "#"
	return grid[y][x]


## Bodenhoehe an einer Stelle (z in Metern), beruecksichtigt die Treppe.
func height_at_z(z: float, row: int) -> float:
	if row < lower_from:
		return 0.0
	if stair_top >= 0 and row >= stair_top and row <= stair_bottom:
		var z0 := stair_top * TILE
		var z1 := (stair_bottom + 1) * TILE
		return lerpf(0.0, low, clampf((z - z0) / (z1 - z0), 0.0, 1.0))
	return low


func tile_pos(x: int, y: int) -> Vector3:
	var z := (y + 0.5) * TILE
	var h := height_at_z(z, y) if tile(x, y) == "T" else (0.0 if y < lower_from else low)
	return Vector3((x + 0.5) * TILE, h, z)


func on_stairs(pos: Vector3) -> bool:
	var x := int(pos.x / TILE)
	var y := int(pos.z / TILE)
	return tile(x, y) == "T"


# --- Licht und Umgebung ------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b1530")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e8d8ff")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_hdr_threshold = 1.2
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("d8dcff")
	sun.light_energy = 0.45
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-62, 35, 0)
	add_child(sun)
	# Warme Lampen in den Raeumen
	for ly in [3, 8]:
		for lx in [4, 10, 16]:
			if tile(lx, ly) == "#":
				continue
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("ffc98a")
			lamp.light_energy = 1.1
			lamp.omni_range = 6.5
			lamp.position = tile_pos(lx, ly) + Vector3(0, 2.2, 0)
			add_child(lamp)


# --- Boden ----------------------------------------------------------------------------

## Welche Bodenart ein Feld hat: Holz, Fliesen, Teppich oder dunkel (unter Waenden).
func _floor_kind(ch: String) -> String:
	match ch:
		"~":
			return "bath"
		"_", "1", "2", "Z":
			return "rug"
		"#", "E":
			return "dark"
	return "wood"


func _floor_tint(ch: String, x: int, y: int) -> Color:
	if _floor_kind(ch) == "rug":
		var style: String = data.get("rug", "rosa")
		if style == "puzzle":
			return PUZZLE[(x + y * 2) % PUZZLE.size()]
		return Color("e57f9c") if style == "rosa" else Color("6f9fd6")
	if ch == "#" or ch == "E":
		return Color("3b2e4e")
	return Color.WHITE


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
			var c := base.lightened(shades[p] + grain) if shades[p] + grain > 0.0 else base.darkened(-(shades[p] + grain))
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


static func _fabric_texture() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.3
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 128
	tex.height = 128
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.88, 0.88, 0.88))
	ramp.set_color(1, Color(1, 1, 1))
	tex.color_ramp = ramp
	return tex


func _build_floor() -> void:
	var tools := {}
	for kind in ["wood", "bath", "rug", "dark"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[kind] = st
	var count := {"wood": 0, "bath": 0, "rug": 0, "dark": 0}
	for y in ROWS:
		for x in COLS:
			var ch := tile(x, y)
			var kind := _floor_kind(ch)
			var st: SurfaceTool = tools[kind]
			count[kind] += 1
			var bands := 4 if ch == "T" else 1
			for k in bands:
				var x0 := x * TILE
				var x1 := (x + 1) * TILE
				var z0 := y * TILE + k * TILE / bands
				var z1 := y * TILE + (k + 1) * TILE / bands
				var h0: float
				var h1: float
				if ch == "T":
					h0 = height_at_z(z0, y)
					h1 = height_at_z(z1, y)
				else:
					h0 = 0.0 if y < lower_from else low
					h1 = h0
				var col := _floor_tint(ch, x, y)
				if ch == "T":
					col = Color(0.92, 0.85, 0.8) if k % 2 == 0 else Color.WHITE
				var normal := Vector3(0, z1 - z0, -(h1 - h0)).normalized() if ch == "T" else Vector3.UP
				var quad := [Vector3(x0, h0, z0), Vector3(x1, h0, z0), Vector3(x1, h1, z1), Vector3(x0, h1, z1)]
				for idx in [0, 1, 2, 0, 2, 3]:
					st.set_color(col)
					st.set_normal(normal)
					var p: Vector3 = quad[idx]
					st.set_uv(Vector2(p.x, p.z) / TILE)
					st.add_vertex(p)
	var textures := {"wood": _wood_texture(), "bath": _tile_texture(), "rug": _fabric_texture(), "dark": null}
	var scales := {"wood": Vector3(0.5, 0.5, 1), "bath": Vector3(1, 1, 1), "rug": Vector3(2, 2, 1), "dark": Vector3.ONE}
	var all := SurfaceTool.new()
	all.begin(Mesh.PRIMITIVE_TRIANGLES)
	for kind in tools:
		if count[kind] == 0:
			continue
		var mesh: ArrayMesh = tools[kind].commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.9 if kind == "rug" else 0.7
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
	# Dicke Bodenplatten unter den flachen Bereichen, damit niemand durch den Boden faellt
	var upper_rows := mini(lower_from, ROWS)
	_add_slab(Rect2(0, 0, COLS * TILE, upper_rows * TILE), 0.0)
	if lower_from < ROWS:
		_add_slab(Rect2(0, lower_from * TILE, COLS * TILE, (ROWS - lower_from) * TILE), low, stair_top, stair_bottom)


## Platte von 1 m Dicke unter der Bodenhoehe top. Treppenfelder werden ausgespart.
func _add_slab(area: Rect2, top: float, skip_from: int = -1, skip_to: int = -1) -> void:
	var parts: Array = [area]
	if skip_from >= 0:
		# Bereich der Treppe (Spalten mit "T") aus der Platte herausnehmen
		var cols: Array = []
		for x in COLS:
			if tile(x, skip_from) == "T":
				cols.append(x)
		if not cols.is_empty():
			var x0: float = cols.front() * TILE
			var x1: float = (cols.back() + 1) * TILE
			var z1 := (skip_to + 1) * TILE
			parts = [
				Rect2(area.position.x, area.position.y, x0 - area.position.x, area.size.y),
				Rect2(x1, area.position.y, area.end.x - x1, area.size.y),
				Rect2(x0, z1, x1 - x0, area.end.y - z1),
			]
	for r: Rect2 in parts:
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		var slab := StaticBody3D.new()
		slab.collision_layer = Layers.WORLD
		slab.collision_mask = 0
		slab.position = Vector3(r.get_center().x, top - 0.5, r.get_center().y)
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(r.size.x, 1.0, r.size.y)
		cs.shape = b
		slab.add_child(cs)
		add_child(slab)


# --- Waende ---------------------------------------------------------------------------

func _is_wallish(ch: String) -> bool:
	return ch == "#" or ch == "E"


func _build_walls() -> void:
	var base := low - 0.1 if lower_from < 99 else 0.0
	var wall_col: Color = data.get("wall", Color("e7b9c9"))
	var wall_mat := Models.mat(wall_col, 0.9)
	var cap_mat := Models.mat(Color("3b2e4e"), 0.9)
	var base_mat := Models.mat(Color("f4ead8"), 0.7)
	for y in ROWS:
		var x := 0
		while x < COLS:
			if not _is_wallish(tile(x, y)):
				x += 1
				continue
			var start := x
			while x < COLS and _is_wallish(tile(x, y)):
				x += 1
			var length := (x - start) * TILE
			var c := Vector3(start * TILE + length * 0.5, 0, (y + 0.5) * TILE)
			_add_box(c + Vector3(0, (base + WALL_H) * 0.5, 0), Vector3(length, WALL_H - base, TILE), wall_mat, true)
			_add_box(c + Vector3(0, WALL_H + 0.03, 0), Vector3(length + 0.02, 0.06, TILE + 0.02), cap_mat, false)
	# Fussleisten dort, wo Boden an die Wand grenzt
	for y in ROWS:
		for x in COLS:
			if not _is_wallish(tile(x, y)):
				continue
			for o in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var nx: int = x + o.x
				var ny: int = y + o.y
				var nch := tile(nx, ny)
				if _is_wallish(nch) or nch == "D" or nx < 0 or ny < 0 or nx >= COLS or ny >= ROWS:
					continue
				var h := tile_pos(nx, ny).y
				var p := Vector3((x + 0.5) * TILE + o.x * TILE * 0.5, h + 0.06, (y + 0.5) * TILE + o.y * TILE * 0.5)
				var size := Vector3(0.04, 0.12, TILE) if o.x != 0 else Vector3(TILE, 0.12, 0.04)
				_add_box(p, size, base_mat, false)
	# Tueren in Waenden: Sturz ueber der Oeffnung
	for y in ROWS:
		for x in COLS:
			var ch := tile(x, y)
			if ch == "D" or ch == "d" and _is_wallish(tile(x - 1, y)) or ch == "d" and _is_wallish(tile(x, y - 1)):
				var c := tile_pos(x, y)
				_add_box(Vector3(c.x, (DOOR_H + WALL_H) * 0.5, c.z), Vector3(TILE, WALL_H - DOOR_H, TILE), wall_mat, true)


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


func _build_objects() -> void:
	for y in ROWS:
		for x in COLS:
			var ch := tile(x, y)
			var p := tile_pos(x, y)
			match ch:
				"b":
					if tile(x - 1, y) != "b" and tile(x, y - 1) != "b":
						var w := 1
						while tile(x + w, y) == "b":
							w += 1
						var h := 1
						while tile(x, y + h) == "b":
							h += 1
						var size := Vector3(w * TILE * 0.95, 1.05, h * TILE * 0.95)
						var crib := Models.crib(size)
						crib.position = p + Vector3((w - 1) * TILE * 0.5, 0, (h - 1) * TILE * 0.5)
						add_child(crib)
						_add_blocker(crib.position, _real_size(crib))
				"o":
					if tile(x - 1, y) != "o":
						var run := 1
						while tile(x + run, y) == "o":
							run += 1
						var size := Vector3(run * TILE * 0.95, 0.9 if index != 3 else 0.85, TILE * 0.7)
						var piece := Models.sofa(size) if index == 3 else Models.dresser(size)
						piece.position = p + Vector3((run - 1) * TILE * 0.5, 0, 0)
						var open_below := tile(x, y + 1) != "#"
						piece.rotation.y = PI if open_below else 0.0
						add_child(piece)
						_add_blocker(piece.position, _real_size(piece))
				"t":
					var toys := Models.toys(x * 31 + y * 17 + index)
					toys.position = p
					add_child(toys)
					_add_blocker(p, Vector3(TILE * 0.85, 0.5, TILE * 0.85))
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
					var panel := Models.part(leaf, Models.box(Vector3(TILE - 0.06, DOOR_H - 0.02, 0.07)), Color("a8713f"), Vector3(-TILE * 0.5 + 0.04, DOOR_H * 0.5, TILE * 0.5 - 0.04), Vector3(0, PI * 0.5, 0))
					panel.name = "offene_tuer"
				"E":
					var deco := Node3D.new()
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
					_build_exit(p, x, y)
				"Z":
					goal_center = p
					_build_goal(p)
				"1", "2":
					var sitter := Models.adult("Mama" if ch == "1" else "Papa", true)
					sitter.position = p
					sitter.rotation.y = -PI * 0.5 if ch == "1" else PI * 0.5
					add_child(sitter)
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


func _build_exit(p: Vector3, x: int, y: int) -> void:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = Layers.LUNA
	area.position = p
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(TILE * 0.8, 1.0, TILE * 0.8)
	cs.shape = shape
	cs.position.y = 0.5
	area.add_child(cs)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Luna:
			game.reach_exit())
	var glow := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(TILE * 0.9, TILE * 0.9)
	glow.mesh = quad
	glow.material_override = Models.mat(Color(1.0, 0.85, 0.45), 0.5, 2.0)
	glow.position = p + Vector3(0, 0.02, 0)
	add_child(glow)
	var arrow := Label3D.new()
	arrow.text = "Weiter ➜"
	arrow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	arrow.font_size = 72
	arrow.pixel_size = 0.005
	arrow.outline_size = 14
	arrow.modulate = Color("fff2b0")
	arrow.position = p + Vector3(0, 1.0, 0)
	add_child(arrow)
	var light := OmniLight3D.new()
	light.light_color = Color("ffd98a")
	light.light_energy = 1.5
	light.omni_range = 3.0
	light.position = p + Vector3(0, 0.8, 0)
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


func _process(delta: float) -> void:
	var heart := get_node_or_null("herz") as Node3D
	if heart != null:
		heart.rotation.y += delta * 1.5
		heart.position.y = goal_center.y + 0.75 + sin(Time.get_ticks_msec() * 0.003) * 0.08


# --- Figuren ---------------------------------------------------------------------------

func _patrol_end(x: int, y: int, dir: Vector2i) -> Vector2i:
	var c := Vector2i(x, y)
	while PARENT_TILES.has(tile(c.x + dir.x, c.y + dir.y)):
		c += dir
	return c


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
			"F", "S", "R":
				var pick := PickupScript.new() as Pickup
				pick.position = p
				add_child(pick)
				pick.setup(ch, game)
				pickups.append(pick)
			"w", "W", "K":
				var windel := WindelScript.new() as Windel
				windel.position = p
				add_child(windel)
				windel.setup({"w": "windel", "W": "stinke", "K": "koenig"}[ch], game)
				windel.home = p
				windeln.append(windel)
			"M", "P":
				var d: Vector2i = dirs.get(ch, Vector2i.RIGHT)
				var end_b := _patrol_end(x, y, d)
				var end_a := _patrol_end(x, y, -d)
				var parent := ParentScript.new() as ParentAI
				parent.position = p
				add_child(parent)
				parent.setup("Mama" if ch == "M" else "Papa", game, tile_pos(end_a.x, end_a.y), tile_pos(end_b.x, end_b.y), Vector3(d.x, 0, d.y))
				parents.append(parent)
