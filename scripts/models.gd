extends RefCounted
## Figuren und Gegenstaende.
##
## Liegt unter res://models/<name>.glb ein Modell (zum Beispiel von Meshy), wird es geladen,
## auf die gewuenschte Groesse skaliert und so gedreht, dass es nach -Z schaut (Godot-Vorne).
## Fehlt es, baut die Funktion eine einfache Ersatzfigur aus Grundformen.
## Jede Figur steht mit den Fuessen auf y = 0 und schaut nach -Z.

const MODEL_DIR := "res://models/"


# --- Hilfen ---------------------------------------------------------------------

static func mat(color: Color, rough: float = 0.75, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 24
	s.rings = 12
	return s


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func cyl(r_top: float, r_bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = 20
	return c


## Laedt res://models/<name>.glb, skaliert es auf target (entlang axis: 0=x, 1=y, 2=z, 3=laengste Seite)
## und setzt es mit der Mitte unten auf den Ursprung. Gibt null zurueck, wenn es kein Modell gibt.
static func load_model(name: String, target: float, axis: int = 1, turn: float = PI) -> Node3D:
	var path := MODEL_DIR + name + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	var holder := Node3D.new()
	holder.name = name
	var pivot := Node3D.new()
	pivot.rotation.y = turn
	holder.add_child(pivot)
	pivot.add_child(inst)
	var boxes: Array = []
	_collect_aabbs(inst, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return holder
	var aabb: AABB = boxes[0]
	for b in boxes:
		aabb = aabb.merge(b)
	var size := aabb.size[axis] if axis < 3 else maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var s := target / maxf(size, 0.0001)
	inst.scale = Vector3.ONE * s
	inst.position = -Vector3(aabb.get_center().x, aabb.position.y, aabb.get_center().z) * s
	_setup_animations(inst)
	return holder


static func _collect_aabbs(node: Node, xf: Transform3D, out: Array) -> void:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		if mi.get_parent() is Skeleton3D or mi.skin != null:
			# Verformtes Modell: die Eckpunkte liegen schon in Metern, die Skalierung
			# des Skeletts (bei Meshy 0.01, Zentimeter) gilt nur fuer die Knochen.
			out.append(mi.mesh.get_aabb())
		else:
			out.append(t * mi.mesh.get_aabb())
	for c in node.get_children():
		_collect_aabbs(c, t, out)


static func find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var a := find_anim(c)
		if a != null:
			return a
	return null


static func _setup_animations(node: Node) -> void:
	var ap := find_anim(node)
	if ap == null:
		return
	for n in ap.get_animation_list():
		var anim := ap.get_animation(n)
		anim.loop_mode = Animation.LOOP_LINEAR
		_strip_root_motion(anim)


## Entfernt die Vorwaertsbewegung der Huefte aus der Animation (nur Hoehe bleibt),
## damit das Spiel die Figur bewegt und nicht die Animation.
static func _strip_root_motion(anim: Animation) -> void:
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(anim.track_get_path(t)).ends_with(":Hips"):
			continue
		var count := anim.track_get_key_count(t)
		if count == 0:
			continue
		var first: Vector3 = anim.track_get_key_value(t, 0)
		for k in count:
			var v: Vector3 = anim.track_get_key_value(t, k)
			anim.track_set_key_value(t, k, Vector3(first.x, v.y, first.z))


## Passt ein Modell in eine Box (Breite x, Hoehe y, Tiefe z), ohne es zu verzerren.
static func load_model_fit(name: String, box_size: Vector3, turn: float = PI) -> Node3D:
	var m := load_model(name, 1.0, 1, turn)
	if m == null:
		return null
	var size := measure(m).size
	if size.y <= 0.0001:
		return m
	# load_model hat auf Hoehe 1 skaliert; jetzt passend in alle drei Richtungen
	var s := minf(box_size.y / size.y, minf(box_size.x / maxf(size.x, 0.0001), box_size.z / maxf(size.z, 0.0001)))
	m.scale = Vector3.ONE * s
	return m


## Ausmasse einer Figur in ihrem eigenen Koordinatensystem (ohne die eigene Transformation).
static func measure(holder: Node3D) -> AABB:
	var boxes: Array = []
	for c in holder.get_children():
		_collect_aabbs(c, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var aabb: AABB = boxes[0]
	for b in boxes:
		aabb = aabb.merge(b)
	return aabb


## Spielt die erste Animation, solange sich die Figur bewegt, und haelt sie sonst an
## (die Figur bleibt dann in der Haltung des aktuellen Bilds stehen, nicht in der A-Pose).
static func animate(holder: Node, moving: bool, speed: float = 1.0, idle_speed: float = 0.0) -> bool:
	var ap := find_anim(holder)
	if ap == null:
		return false
	var list := ap.get_animation_list()
	if list.is_empty():
		return false
	if not ap.is_playing():
		ap.play(list[0])
		ap.seek(0.4, true)
	var dir := -1.0 if holder.has_meta("reverse") else 1.0
	ap.speed_scale = (speed if moving else idle_speed) * dir
	return true


# --- Luna -------------------------------------------------------------------------

static func luna() -> Node3D:
	# Das Meshy-Modell steht in A-Pose (etwa 75 cm gross). Seine Animation heisst
	# "Crawl Backward" und wird rueckwaerts abgespielt, dann krabbelt Luna vorwaerts.
	var m := load_model("luna", 0.75, 1)
	if m != null:
		m.set_meta("reverse", true)
		return m
	var n := Node3D.new()
	n.name = "luna"
	var pj := Color("f6a6c1")
	var skin := Color("ffd9b8")
	part(n, capsule(0.13, 0.42), pj, Vector3(0, 0.2, 0.02), Vector3(PI * 0.5, 0, 0))
	part(n, sphere(0.12), Color("fbfbf7"), Vector3(0, 0.24, 0.2))
	var head := part(n, sphere(0.13), skin, Vector3(0, 0.3, -0.24))
	head.name = "head"
	part(n, sphere(0.035), Color("9a6a45"), Vector3(0, 0.44, -0.24))
	for side in [-1.0, 1.0]:
		part(n, sphere(0.018), Color("3a2a3a"), Vector3(side * 0.05, 0.33, -0.36))
		part(n, sphere(0.025), Color(0.96, 0.6, 0.62), Vector3(side * 0.08, 0.28, -0.34))
		part(n, sphere(0.045), skin, Vector3(side * 0.1, 0.05, -0.16)).name = "hand_%d" % int(side)
		part(n, sphere(0.055), pj.darkened(0.1), Vector3(side * 0.1, 0.06, 0.18)).name = "knee_%d" % int(side)
	return n


# --- Mama und Papa ------------------------------------------------------------------

static func adult(who: String, sitting: bool = false) -> Node3D:
	var mama := who == "Mama"
	var model_name := ("mama" if mama else "papa") + ("_sitzend" if sitting else "")
	# Die Groesse richtet sich nach der stehenden Grundhaltung, auch beim Sitzmodell.
	var m := load_model(model_name, 1.65 if mama else 1.8)
	if m != null:
		if sitting:
			animate(m, true, 1.0)
		return m
	var n := Node3D.new()
	n.name = who
	var shirt := Color("5fb3a6") if mama else Color("5b7bd0")
	var pants := Color("4b4668") if mama else Color("3b4a68")
	var hair := Color("6b4430") if mama else Color("4a3426")
	var skin := Color("f2c9a5")
	var hip := 0.0 if sitting else 0.85
	if sitting:
		for side in [-1.0, 1.0]:
			part(n, capsule(0.08, 0.6), pants, Vector3(side * 0.12, 0.1, -0.15), Vector3(PI * 0.5, side * 0.6, 0))
	else:
		for side in [-1.0, 1.0]:
			part(n, capsule(0.08, 0.85), pants, Vector3(side * 0.11, 0.43, 0)).name = "leg_%d" % int(side)
	part(n, capsule(0.2, 0.7), shirt, Vector3(0, hip + 0.33, 0))
	for side in [-1.0, 1.0]:
		part(n, capsule(0.06, 0.6), shirt.darkened(0.08), Vector3(side * 0.27, hip + 0.33, 0), Vector3(0, 0, side * 0.12)).name = "arm_%d" % int(side)
	var head_y := hip + 0.85
	part(n, sphere(0.14), skin, Vector3(0, head_y, 0))
	if mama:
		part(n, sphere(0.155), hair, Vector3(0, head_y + 0.03, 0.03))
		part(n, capsule(0.12, 0.42), hair, Vector3(0, head_y - 0.12, 0.08))
	else:
		part(n, sphere(0.15), hair, Vector3(0, head_y + 0.05, 0.03), Vector3.ZERO, Vector3(1, 0.7, 1))
	for side in [-1.0, 1.0]:
		part(n, sphere(0.02), Color("3a2a3a"), Vector3(side * 0.05, head_y + 0.02, -0.13))
	return n


# --- Gegner -------------------------------------------------------------------------

## Modellname und Groesse (laengste Seite in Metern) je Gegnerart
const ENEMY_MODELS := {
	"windel": ["windel", 0.45], "stinke": ["windel", 0.45], "koenig": ["windelkoenig", 0.8],
	"strampler": ["strampler", 0.6], "socke": ["stinkesocke", 0.5],
	"staubball": ["staubball", 0.65], "staubchen": ["staubball", 0.32],
	"hummel": ["hummel", 0.42], "schlauch": ["gartenschlauch", 0.6],
	"matsch": ["matschmonster", 0.5], "ameise": ["ameise", 0.36],
	"muecke": ["muecke", 0.34],
}


static func enemy(kind: String) -> Node3D:
	if kind in ["windel", "stinke", "koenig"]:
		return windel(kind)
	if kind == "blase":
		return soap_bubble()
	var spec: Array = ENEMY_MODELS.get(kind, ["windel", 0.45])
	var m := load_model(spec[0], spec[1], 3)
	if m != null:
		return m
	var n := Node3D.new()
	var size: float = spec[1]
	match kind:
		"strampler":
			part(n, box(Vector3(0.45, 0.4, 0.2)), Color("e8dccb"), Vector3(0, 0.25, 0))
			for side in [-1.0, 1.0]:
				part(n, capsule(0.06, 0.25), Color("9fb8d8"), Vector3(side * 0.28, 0.3, 0), Vector3(0, 0, side * 1.2))
				part(n, sphere(0.04), Color("3a2a3a"), Vector3(side * 0.08, 0.32, -0.11))
			part(n, sphere(0.06), Color("7a5a3a"), Vector3(0.1, 0.15, -0.1))
		"socke":
			part(n, cyl(0.1, 0.1, 0.4), Color("f0f0f0"), Vector3(0, 0.2, 0))
			for i in 3:
				part(n, cyl(0.105, 0.105, 0.05), Color("5b7bd0"), Vector3(0, 0.1 + i * 0.12, 0))
			for side in [-1.0, 1.0]:
				part(n, sphere(0.035), Color("3a2a3a"), Vector3(side * 0.04, 0.32, -0.1))
		_:
			part(n, sphere(size * 0.5), Color("8a8a8a"), Vector3(0, size * 0.5, 0))
			for side in [-1.0, 1.0]:
				part(n, sphere(size * 0.1), Color.WHITE, Vector3(side * size * 0.15, size * 0.6, -size * 0.42))
				part(n, sphere(size * 0.05), Color("3a2a3a"), Vector3(side * size * 0.15, size * 0.6, -size * 0.5))
	return n


# --- Windeln ------------------------------------------------------------------------

static func windel(kind: String) -> Node3D:
	var model_name := "windel"
	var size := 0.45
	if kind == "stinke":
		model_name = "stinkewindel"
	elif kind == "koenig":
		model_name = "windelkoenig"
		size = 0.8
	var m := load_model(model_name, size, 3)
	if m == null and kind != "windel":
		m = load_model("windel", size, 3)
	if m != null:
		if kind == "stinke":
			_tint(m, Color(0.85, 0.92, 0.55))
		if kind == "koenig" and not m.name.begins_with("windelkoenig"):
			_add_crown(m, size)
		return m
	var n := Node3D.new()
	n.name = model_name
	var base := Color("fbfbf7")
	if kind == "stinke":
		base = Color("e4e0a2")
	var s := size / 0.45
	var body := Node3D.new()
	body.scale = Vector3.ONE * s
	n.add_child(body)
	part(body, box(Vector3(0.42, 0.26, 0.2)), base, Vector3(0, 0.15, 0))
	part(body, box(Vector3(0.44, 0.04, 0.21)), Color("9fd3f0"), Vector3(0, 0.27, 0))
	for side in [-1.0, 1.0]:
		part(body, box(Vector3(0.07, 0.08, 0.05)), Color("ffcf5c"), Vector3(side * 0.24, 0.25, -0.06))
		part(body, sphere(0.045), Color.WHITE, Vector3(side * 0.08, 0.17, -0.1))
		part(body, sphere(0.022), Color("3a2a3a"), Vector3(side * 0.08, 0.17, -0.14))
		part(body, box(Vector3(0.08, 0.015, 0.01)), Color("3a2a3a"), Vector3(side * 0.08, 0.23, -0.105), Vector3(0, 0, side * -0.4))
	if kind == "koenig":
		_add_crown(n, size)
	return n


static func _add_crown(n: Node3D, size: float) -> void:
	var crown := Node3D.new()
	crown.name = "krone"
	crown.position = Vector3(0, size * 0.62, 0)
	n.add_child(crown)
	part(crown, cyl(size * 0.26, size * 0.26, size * 0.12), Color("ffcf4a"), Vector3.ZERO)
	for i in 5:
		var a := TAU * i / 5.0
		part(crown, cyl(0.0, size * 0.06, size * 0.14), Color("ffcf4a"), Vector3(cos(a) * size * 0.22, size * 0.12, sin(a) * size * 0.22))
	part(crown, sphere(size * 0.05), Color("e0457b"), Vector3(0, 0.02, -size * 0.26))


static func _tint(node: Node, color: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var src := mi.get_active_material(i)
			if src is BaseMaterial3D:
				var m := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
				m.albedo_color = m.albedo_color * color
				mi.set_surface_override_material(i, m)
	for c in node.get_children():
		_tint(c, color)


# --- Gegenstaende -------------------------------------------------------------------------

static func bottle() -> Node3D:
	var m := load_model("flaeschchen", 0.28)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.06, 0.06, 0.2), Color(1, 1, 1, 1), Vector3(0, 0.1, 0))
	part(n, cyl(0.055, 0.055, 0.13), Color("fff3d6"), Vector3(0, 0.07, 0))
	part(n, cyl(0.065, 0.065, 0.04), Color("7fc8f8"), Vector3(0, 0.21, 0))
	part(n, sphere(0.035), Color("f2b880"), Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	return n


static func pacifier() -> Node3D:
	var m := load_model("schnuller", 0.18, 3)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.08, 0.08, 0.025), Color("8fd3c7"), Vector3(0, 0.1, 0), Vector3(PI * 0.5, 0, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.035
	ring.outer_radius = 0.05
	part(n, ring, Color("ff9fb2"), Vector3(0, 0.1, 0.04), Vector3(PI * 0.5, 0, 0))
	part(n, sphere(0.03), Color("f2c58a"), Vector3(0, 0.1, -0.04))
	return n


static func rattle() -> Node3D:
	var m := load_model("rassel", 0.3, 3)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.02, 0.02, 0.18), Color("ffcf4a"), Vector3(0, 0.09, 0))
	part(n, sphere(0.08), Color("ff7aa8"), Vector3(0, 0.23, 0))
	return n


static func stool() -> Node3D:
	var m := load_model("hocker", 0.45)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.24, 0.24, 0.06), Color("c97f3f"), Vector3(0, 0.42, 0))
	for i in 3:
		var a := TAU * i / 3.0
		part(n, cyl(0.025, 0.03, 0.42), Color("9a5a2a"), Vector3(cos(a) * 0.16, 0.2, sin(a) * 0.16), Vector3(sin(a) * 0.15, 0, -cos(a) * 0.15))
	return n


static func crib(size: Vector3) -> Node3D:
	var m := load_model_fit("gitterbett", size)
	if m != null:
		return m
	var n := Node3D.new()
	var wood := Color("f6e7cf")
	part(n, box(Vector3(size.x, 0.12, size.z)), Color("eef5fd"), Vector3(0, 0.4, 0))
	part(n, box(Vector3(size.x * 0.96, 0.06, size.z * 0.55)), Color("b9d4f0"), Vector3(0, 0.48, size.z * 0.2))
	part(n, box(Vector3(size.x * 0.5, 0.08, size.z * 0.2)), Color.WHITE, Vector3(0, 0.5, -size.z * 0.32))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		part(n, cyl(0.04, 0.04, size.y), wood, Vector3(corner.x * size.x * 0.48, size.y * 0.5, corner.y * size.z * 0.48))
	for z in [-1.0, 1.0]:
		part(n, box(Vector3(size.x, 0.05, 0.05)), wood, Vector3(0, size.y, z * size.z * 0.48))
		var count := int(size.x / 0.12)
		for i in count:
			var x := -size.x * 0.48 + (i + 0.5) * size.x * 0.96 / count
			part(n, cyl(0.012, 0.012, size.y - 0.4), wood, Vector3(x, 0.4 + (size.y - 0.4) * 0.5, z * size.z * 0.48))
	for x in [-1.0, 1.0]:
		part(n, box(Vector3(0.05, 0.05, size.z)), wood, Vector3(x * size.x * 0.48, size.y, 0))
		var count := int(size.z / 0.12)
		for i in count:
			var z := -size.z * 0.48 + (i + 0.5) * size.z * 0.96 / count
			part(n, cyl(0.012, 0.012, size.y - 0.4), wood, Vector3(x * size.x * 0.48, 0.4 + (size.y - 0.4) * 0.5, z))
	return n


static func dresser(size: Vector3) -> Node3D:
	var m := load_model_fit("kommode", size)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(size), Color("9b6a43"), Vector3(0, size.y * 0.5, 0))
	part(n, box(Vector3(size.x + 0.04, 0.04, size.z + 0.04)), Color("b88358"), Vector3(0, size.y, 0))
	for i in 3:
		var y := size.y * (0.22 + i * 0.27)
		part(n, box(Vector3(size.x * 0.9, size.y * 0.22, 0.02)), Color("a8764d"), Vector3(0, y, -size.z * 0.5 - 0.01))
		part(n, sphere(0.025), Color("f2c94c"), Vector3(0, y, -size.z * 0.5 - 0.03))
	return n


static func sofa(size: Vector3) -> Node3D:
	var m := load_model_fit("sofa", size)
	if m != null:
		return m
	var n := Node3D.new()
	var c := Color("7d5ba6")
	part(n, box(Vector3(size.x, 0.4, size.z)), c, Vector3(0, 0.2, 0))
	part(n, box(Vector3(size.x, 0.5, size.z * 0.25)), c.darkened(0.1), Vector3(0, 0.6, size.z * 0.38))
	for side in [-1.0, 1.0]:
		part(n, box(Vector3(0.18, 0.55, size.z)), c.darkened(0.15), Vector3(side * (size.x * 0.5 - 0.09), 0.3, 0))
	var cushions := maxi(1, int(size.x / 0.8))
	for i in cushions:
		var x := -size.x * 0.5 + 0.2 + (i + 0.5) * (size.x - 0.4) / cushions
		part(n, box(Vector3((size.x - 0.4) / cushions - 0.04, 0.12, size.z * 0.6)), Color("9b7bc6"), Vector3(x, 0.46, -size.z * 0.05))
	return n


static func toys(seed_value: int) -> Node3D:
	var n := Node3D.new()
	var cols := [Color("ff6b6b"), Color("4dabf7"), Color("ffd43b"), Color("69db7c"), Color("b197fc")]
	var letters := ["L", "U", "N", "A"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 5:
		var s := rng.randf_range(0.18, 0.26)
		var pos := Vector3(rng.randf_range(-0.35, 0.35), s * 0.5, rng.randf_range(-0.35, 0.35))
		if i >= 3:
			pos.y += 0.24
		var block := part(n, box(Vector3(s, s, s)), cols[rng.randi() % cols.size()], pos, Vector3(0, rng.randf_range(0, PI), 0))
		var label := Label3D.new()
		label.text = letters[rng.randi() % letters.size()]
		label.font_size = 96
		label.pixel_size = s / 140.0
		label.outline_size = 0
		label.modulate = Color.WHITE
		label.position = Vector3(0, 0, -s * 0.51)
		label.rotation.y = PI
		block.add_child(label)
		var label2 := label.duplicate() as Label3D
		label2.position = Vector3(0, s * 0.51, 0)
		label2.rotation = Vector3(-PI * 0.5, 0, 0)
		block.add_child(label2)
	part(n, sphere(0.12), cols[rng.randi() % cols.size()], Vector3(rng.randf_range(-0.3, 0.3), 0.12, rng.randf_range(-0.3, 0.3)))
	return n


# --- Sammelsachen und neue Moebel (Haus-Erweiterung) ----------------------------------------

## Lunas Kuscheltier: Plueschhund Luzie (sieht aus wie ein kleiner Labrador)
static func luzie(size: float = 0.32) -> Node3D:
	var m := load_model("luzie", size)
	if m != null:
		return m
	var n := Node3D.new()
	var fur := Color("e8c98f")
	part(n, sphere(size * 0.35), fur, Vector3(0, size * 0.35, 0))
	part(n, sphere(size * 0.28), fur, Vector3(0, size * 0.78, -size * 0.05))
	for side in [-1.0, 1.0]:
		part(n, capsule(size * 0.08, size * 0.3), fur.darkened(0.15), Vector3(side * size * 0.25, size * 0.72, 0))
		part(n, sphere(size * 0.04), Color("1e1a1a"), Vector3(side * size * 0.1, size * 0.85, -size * 0.27))
	part(n, sphere(size * 0.06), Color("1e1a1a"), Vector3(0, size * 0.75, -size * 0.32))
	part(n, cyl(size * 0.2, size * 0.2, size * 0.05), Color("d83a3a"), Vector3(0, size * 0.55, 0))
	return n


static func blanket(size: float = 0.45) -> Node3D:
	var m := load_model("schmusedecke", size, 3)
	if m != null:
		return m
	var n := Node3D.new()
	for i in 3:
		part(n, box(Vector3(size, 0.05, size * 0.7)), Color("a9cdf2"), Vector3(0, 0.025 + i * 0.05, i * 0.01))
	return n


static func parents_bed(size: Vector3) -> Node3D:
	var m := load_model_fit("elternbett", size)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(size.x, 0.35, size.z)), Color("b88358"), Vector3(0, 0.18, 0))
	part(n, box(Vector3(size.x * 0.95, 0.2, size.z * 0.95)), Color("f4f4f4"), Vector3(0, 0.45, 0))
	part(n, box(Vector3(size.x, 0.8, 0.08)), Color("9b6a43"), Vector3(0, 0.4, -size.z * 0.48))
	return n


static func bathtub(size: Vector3) -> Node3D:
	var m := load_model_fit("badewanne", size)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(size.x, 0.55, size.z)), Color("f6f6f6"), Vector3(0, 0.28, 0))
	part(n, box(Vector3(size.x * 0.85, 0.05, size.z * 0.75)), Color("bfe3f5"), Vector3(0, 0.5, 0))
	return n


static func car(size: Vector3) -> Node3D:
	# Kein Meshy-Modell: ein einfaches Auto aus Grundformen
	var n := Node3D.new()
	var paint := Color("c0392b")
	var l := maxf(size.x, size.z)
	var w := minf(size.x, size.z)
	var body := Node3D.new()
	n.add_child(body)
	if size.z > size.x:
		body.rotation.y = PI * 0.5
	part(body, box(Vector3(l, 0.55, w * 0.9)), paint, Vector3(0, 0.5, 0))
	part(body, box(Vector3(l * 0.55, 0.45, w * 0.85)), paint.lightened(0.1), Vector3(-l * 0.05, 1.0, 0))
	part(body, box(Vector3(l * 0.5, 0.36, w * 0.87)), Color("2d3a4a"), Vector3(-l * 0.05, 1.0, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			part(body, cyl(0.28, 0.28, 0.18), Color("222222"), Vector3(sx * l * 0.32, 0.28, sz * w * 0.45), Vector3(PI * 0.5, 0, 0))
	part(body, box(Vector3(0.05, 0.12, 0.25)), Color("fff2b0"), Vector3(l * 0.5, 0.55, w * 0.3))
	part(body, box(Vector3(0.05, 0.12, 0.25)), Color("fff2b0"), Vector3(l * 0.5, 0.55, -w * 0.3))
	return n


static func dining_table(size: Vector3) -> Node3D:
	var n := Node3D.new()
	var wood := Color("a8764d")
	part(n, box(Vector3(size.x * 0.8, 0.06, size.z * 0.8)), wood, Vector3(0, 0.75, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			part(n, box(Vector3(0.06, 0.75, 0.06)), wood.darkened(0.2), Vector3(sx * size.x * 0.35, 0.37, sz * size.z * 0.35))
	for sz in [-1.0, 1.0]:
		var chair := Node3D.new()
		chair.position = Vector3(0, 0, sz * size.z * 0.5)
		n.add_child(chair)
		part(chair, box(Vector3(0.4, 0.05, 0.4)), wood, Vector3(0, 0.45, 0))
		part(chair, box(Vector3(0.4, 0.45, 0.05)), wood, Vector3(0, 0.68, sz * 0.18))
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				part(chair, box(Vector3(0.04, 0.45, 0.04)), wood.darkened(0.2), Vector3(cx * 0.17, 0.22, cz * 0.17))
	return n


static func kitchen(size: Vector3) -> Node3D:
	var m := load_model_fit("kuechenzeile", size)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(size), Color("e9d6b2"), Vector3(0, size.y * 0.5, 0))
	part(n, box(Vector3(size.x, 0.05, size.z)), Color("d8d8d8"), Vector3(0, size.y, 0))
	return n


static func gaming_desk(size: Vector3) -> Node3D:
	var n := Node3D.new()
	part(n, box(Vector3(size.x, 0.05, size.z * 0.8)), Color("1f1f28"), Vector3(0, 0.75, 0))
	for sx in [-1.0, 1.0]:
		part(n, box(Vector3(0.05, 0.75, size.z * 0.7)), Color("2a2a36"), Vector3(sx * size.x * 0.47, 0.37, 0))
	var screens := maxi(1, int(size.x / 0.9))
	for i in screens:
		var x := -size.x * 0.5 + (i + 0.5) * size.x / screens
		part(n, box(Vector3(0.75, 0.42, 0.04)), Color("111111"), Vector3(x, 1.08, size.z * 0.25))
		var glow := part(n, box(Vector3(0.7, 0.37, 0.01)), Color("6ad0ff"), Vector3(x, 1.08, size.z * 0.225))
		glow.material_override = mat(Color.from_hsv(float(i) / screens, 0.6, 1.0), 0.4, 3.0)
	part(n, box(Vector3(0.45, 0.03, 0.15)), Color("222222"), Vector3(0, 0.79, -size.z * 0.05))
	var rgb := part(n, box(Vector3(size.x, 0.02, 0.02)), Color("ff4fd8"), Vector3(0, 0.73, -size.z * 0.4))
	rgb.material_override = mat(Color("ff4fd8"), 0.4, 4.0)
	# Gaming-Stuhl
	var chair := Node3D.new()
	chair.position = Vector3(0, 0, -size.z * 0.75)
	n.add_child(chair)
	part(chair, box(Vector3(0.5, 0.1, 0.5)), Color("c0392b"), Vector3(0, 0.5, 0))
	part(chair, box(Vector3(0.5, 0.75, 0.1)), Color("1f1f28"), Vector3(0, 0.9, -0.22))
	part(chair, cyl(0.04, 0.04, 0.45), Color("444444"), Vector3(0, 0.25, 0))
	return n


static func boxes() -> Node3D:
	var m := load_model("kartons", 0.9)
	if m != null:
		return m
	var n := Node3D.new()
	for i in 3:
		part(n, box(Vector3(0.6 - i * 0.08, 0.35, 0.5 - i * 0.05)), Color("c49a64"), Vector3(0, 0.18 + i * 0.35, 0))
	return n


static func chest() -> Node3D:
	var m := load_model("truhe", 0.95, 0)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(0.9, 0.5, 0.55)), Color("8a5a32"), Vector3(0, 0.25, 0))
	part(n, box(Vector3(0.92, 0.06, 0.57)), Color("5a5a5a"), Vector3(0, 0.42, 0))
	return n


static func washer() -> Node3D:
	var m := load_model("waschmaschine", 0.9)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(0.6, 0.85, 0.6)), Color("f4f4f4"), Vector3(0, 0.43, 0))
	part(n, cyl(0.2, 0.2, 0.03), Color("8fa8c0"), Vector3(0, 0.45, -0.3), Vector3(PI * 0.5, 0, 0))
	return n


static func toilet() -> Node3D:
	var n := Node3D.new()
	var white := Color("f6f6f6")
	part(n, cyl(0.17, 0.13, 0.4), white, Vector3(0, 0.2, 0.05))
	part(n, cyl(0.21, 0.21, 0.05), white, Vector3(0, 0.42, 0))
	part(n, box(Vector3(0.38, 0.42, 0.18)), white, Vector3(0, 0.62, 0.22))
	part(n, box(Vector3(0.08, 0.03, 0.04)), Color("c0c0c0"), Vector3(0.1, 0.85, 0.22))
	return n


static func wardrobe() -> Node3D:
	var n := Node3D.new()
	var wood := Color("d9c3a0")
	part(n, box(Vector3(1.0, 2.0, 0.55)), wood, Vector3(0, 1.0, 0))
	part(n, box(Vector3(0.01, 1.9, 0.01)), wood.darkened(0.3), Vector3(0, 1.0, -0.28))
	for sx in [-1.0, 1.0]:
		part(n, box(Vector3(0.03, 0.2, 0.03)), Color("b0b0b0"), Vector3(sx * 0.06, 1.05, -0.29))
	return n


static func shelf() -> Node3D:
	var n := Node3D.new()
	var metal := Color("7a7f88")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			part(n, box(Vector3(0.04, 1.6, 0.04)), metal, Vector3(sx * 0.45, 0.8, sz * 0.2))
	var rng := RandomNumberGenerator.new()
	for i in 4:
		part(n, box(Vector3(0.95, 0.03, 0.45)), metal.lightened(0.1), Vector3(0, 0.1 + i * 0.48, 0))
		for j in 2:
			part(n, box(Vector3(0.25, 0.22, 0.25)), Color.from_hsv(rng.randf(), 0.3, 0.7), Vector3(-0.25 + j * 0.45, 0.23 + i * 0.48, 0))
	return n


static func bulb() -> Node3D:
	var m := load_model("gluehbirne", 0.45)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.005, 0.005, 0.3), Color("333333"), Vector3(0, 0.3, 0))
	var glass := part(n, sphere(0.05), Color("ffe0a0"), Vector3(0, 0.1, 0))
	glass.material_override = mat(Color("ffe0a0"), 0.3, 3.0)
	return n


# --- Figuren mit Aufgaben und ihre Sachen ---------------------------------------------------

## Luni: grosser, etwas aelterer Pluesch-Labrador, liegt auf dem Boden (etwa 1 m lang)
static func luni() -> Node3D:
	var m := load_model("luni_stofftier", 1.05, 3)
	if m != null:
		return m
	var n := Node3D.new()
	var fur := Color("e2bd7e")
	part(n, capsule(0.2, 0.8), fur, Vector3(0, 0.22, 0.05), Vector3(PI * 0.5, 0, 0))
	part(n, sphere(0.16), fur, Vector3(0, 0.32, -0.45))
	part(n, box(Vector3(0.12, 0.1, 0.16)), fur.lightened(0.1), Vector3(0, 0.27, -0.6))
	part(n, sphere(0.03), Color("1e1a1a"), Vector3(0, 0.3, -0.69))
	for side in [-1.0, 1.0]:
		part(n, capsule(0.05, 0.2), fur.darkened(0.15), Vector3(side * 0.15, 0.3, -0.42), Vector3(0, 0, side * 0.3))
		part(n, capsule(0.06, 0.3), fur, Vector3(side * 0.12, 0.06, -0.45), Vector3(PI * 0.5, 0, 0))
	return n


## Wachhund: echter Labrador, liegt auf dem Boden (etwa 1 m lang)
static func guard_dog() -> Node3D:
	var m := load_model("wachhund", 1.05, 3)
	if m != null:
		return m
	var n := luni()
	_tint(n, Color(0.85, 0.75, 0.6))
	return n


## Woelkchen: grosser Bernhardiner-Pluesch (etwa 1.1 m hoch, sitzend)
static func woelkchen() -> Node3D:
	var m := load_model("woelkchen", 1.1)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, sphere(0.4), Color("f4f0e8"), Vector3(0, 0.4, 0))
	part(n, sphere(0.3), Color("8a5a32"), Vector3(0, 0.88, 0))
	part(n, sphere(0.16), Color("f4f0e8"), Vector3(0, 0.8, -0.24))
	for side in [-1.0, 1.0]:
		part(n, capsule(0.08, 0.3), Color("6b4428"), Vector3(side * 0.28, 0.85, 0), Vector3(0, 0, side * 0.3))
		part(n, sphere(0.04), Color("1e1a1a"), Vector3(side * 0.1, 0.95, -0.25))
	part(n, cyl(0.07, 0.07, 0.12), Color("a8713f"), Vector3(0, 0.6, -0.33), Vector3(0, 0, PI * 0.5))
	return n


## Gegenstand einer Aufgabe: "tennisball", "halstuch" oder "fernbedienung"
static func quest_item(item: String, size: float = 0.25) -> Node3D:
	var m := load_model(item, size, 3)
	if m != null:
		return m
	var n := Node3D.new()
	match item:
		"tennisball":
			part(n, sphere(size * 0.4), Color("d8f046"), Vector3(0, size * 0.4, 0))
		"haselnuss":
			part(n, sphere(size * 0.4), Color("9a6a3a"), Vector3(0, size * 0.4, 0), Vector3.ZERO, Vector3(1, 1.15, 1))
			part(n, sphere(size * 0.3), Color("e8d3a8"), Vector3(0, size * 0.72, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
		"halstuch":
			part(n, box(Vector3(size, 0.04, size * 0.6)), Color("d83a3a"), Vector3(0, 0.02, 0))
		"schaufel":
			part(n, box(Vector3(size * 0.35, 0.03, size * 0.4)), Color("e03a30"), Vector3(0, 0.03, -size * 0.25))
			part(n, cyl(0.02, 0.02, size * 0.6), Color("e03a30"), Vector3(0, 0.03, size * 0.2), Vector3(PI * 0.5, 0, 0))
		"eimer":
			part(n, cyl(size * 0.4, size * 0.3, size * 0.7), Color("f2c230"), Vector3(0, size * 0.35, 0))
		"stoepsel":
			part(n, cyl(size * 0.35, size * 0.3, size * 0.2), Color("222222"), Vector3(0, size * 0.1, 0))
		"batterie":
			part(n, cyl(size * 0.15, size * 0.15, size * 0.8), Color("3a9a3a"), Vector3(0, size * 0.15, 0), Vector3(0, 0, PI * 0.5))
		"gummientchen":
			part(n, sphere(size * 0.35), Color("ffd23a"), Vector3(0, size * 0.3, 0), Vector3.ZERO, Vector3(1.2, 0.9, 1))
			part(n, sphere(size * 0.22), Color("ffd23a"), Vector3(0, size * 0.65, -size * 0.15))
		_:
			part(n, box(Vector3(size * 0.25, 0.04, size)), Color("1e1e1e"), Vector3(0, 0.02, 0))
			part(n, sphere(0.015), Color("e03030"), Vector3(0, 0.045, -size * 0.35))
	return n


static func coffee_table(size: Vector3) -> Node3D:
	var m := load_model_fit("couchtisch", size)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(size.x, 0.05, size.z)), Color("a8764d"), Vector3(0, size.y, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			part(n, box(Vector3(0.05, size.y, 0.05)), Color("7d5232"), Vector3(sx * size.x * 0.45, size.y * 0.5, sz * size.z * 0.4))
	return n


## Leuchtstern (Belohnung von Woelkchen): kleiner leuchtender Stern
static func star(size: float = 0.12) -> Node3D:
	var poly := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0 - PI * 0.5
		var r := size if i % 2 == 0 else size * 0.45
		poly.append(Vector2(cos(a) * r, sin(a) * r))
	var csg := CSGPolygon3D.new()
	csg.polygon = poly
	csg.depth = size * 0.3
	csg.material = mat(Color("ffe26a"), 0.3, 3.0)
	var holder := Node3D.new()
	holder.add_child(csg)
	csg.position.z = size * 0.15
	return holder


static func heart_mesh(size: float, color: Color) -> Node3D:
	var poly := PackedVector2Array()
	var count := 28
	for i in count:
		var a := TAU * i / count
		var x := 16.0 * pow(sin(a), 3)
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		poly.append(Vector2(x, y) * (size / 32.0))
	var csg := CSGPolygon3D.new()
	csg.polygon = poly
	csg.depth = size * 0.25
	csg.material = mat(color, 0.4, 1.2)
	var holder := Node3D.new()
	holder.add_child(csg)
	csg.position.z = size * 0.125
	return holder


# --- Garten -------------------------------------------------------------------------------

## Apfelbaum (etwa 3 m hoch). seed_value dreht und skaliert ihn leicht, damit nicht alle gleich aussehen.
static func tree(seed_value: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var height := rng.randf_range(2.7, 3.3)
	var m := load_model("baum", height)
	var n: Node3D = m
	if n == null:
		n = Node3D.new()
		part(n, cyl(0.12, 0.18, 1.4), Color("7a5232"), Vector3(0, 0.7, 0))
		part(n, sphere(1.0), Color("4f9a3e"), Vector3(0, 2.0, 0), Vector3.ZERO, Vector3(1, 0.85, 1))
		for i in 6:
			var a := TAU * i / 6.0
			part(n, sphere(0.07), Color("d8342c"), Vector3(cos(a) * 0.85, 1.9 + (i % 2) * 0.3, sin(a) * 0.85))
	n.rotation.y = rng.randf() * TAU
	return n


static func flowerbed() -> Node3D:
	var m := load_model_fit("blumenbeet", Vector3(1.1, 0.7, 1.1))
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(1.1, 0.25, 1.1)), Color("8a5a32"), Vector3(0, 0.125, 0))
	part(n, box(Vector3(1.0, 0.05, 1.0)), Color("4a3424"), Vector3(0, 0.26, 0))
	var colors := [Color("f2607a"), Color("ffd24a"), Color("ffffff"), Color("b77ae0")]
	for i in 9:
		var p := Vector3((i % 3 - 1) * 0.3, 0.45, (i / 3 - 1) * 0.3)
		part(n, cyl(0.01, 0.01, 0.2), Color("3f8a35"), p - Vector3(0, 0.1, 0))
		part(n, sphere(0.06), colors[i % colors.size()], p + Vector3(0, 0.02, 0))
	return n


## Rasensprenger: nur der Sockel, der drehende Arm mit den Strahlen kommt aus sprinkler.gd.
static func sprinkler() -> Node3D:
	var m := load_model("rasensprenger", 0.35)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.16, 0.2, 0.08), Color("3f9a4a"), Vector3(0, 0.04, 0))
	part(n, cyl(0.03, 0.03, 0.22), Color("f2c94c"), Vector3(0, 0.18, 0))
	part(n, capsule(0.025, 0.4), Color("f2c94c"), Vector3(0, 0.3, 0), Vector3(0, 0, PI * 0.5))
	return n


static func mower() -> Node3D:
	var m := load_model("maehroboter", 0.75, 3)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.32, 0.36, 0.2), Color("f2f2ee"), Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1, 1, 1.25))
	part(n, box(Vector3(0.3, 0.02, 0.18)), Color("2a3a2a"), Vector3(0, 0.25, -0.1))
	for side in [-1.0, 1.0]:
		part(n, sphere(0.025), Color("7cf07c"), Vector3(side * 0.06, 0.265, -0.12))
		part(n, cyl(0.08, 0.08, 0.05), Color("2a2a2a"), Vector3(side * 0.33, 0.08, 0.15), Vector3(0, 0, PI * 0.5))
	return n


## Haselnuss: kleines Eichhoernchen, sitzt aufrecht (etwa 0.55 m hoch, Spielzeug-Massstab)
static func squirrel() -> Node3D:
	var m := load_model("eichhoernchen", 0.55)
	if m != null:
		return m
	var n := Node3D.new()
	var fur := Color("c8642a")
	part(n, sphere(0.15), fur, Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(1, 1.2, 1))
	part(n, sphere(0.1), fur, Vector3(0, 0.38, -0.03))
	part(n, capsule(0.09, 0.45), fur.lightened(0.1), Vector3(0, 0.3, 0.17), Vector3(-0.3, 0, 0))
	for side in [-1.0, 1.0]:
		part(n, sphere(0.03), fur.darkened(0.2), Vector3(side * 0.06, 0.48, -0.02))
		part(n, sphere(0.018), Color("1e1a1a"), Vector3(side * 0.04, 0.4, -0.12))
	return n


## Goldener Schnuller: Sammelstueck, einer pro Level
static func gold_pacifier() -> Node3D:
	var m := load_model("goldener_schnuller", 0.2, 3)
	if m == null:
		m = pacifier()
		_tint(m, Color("ffd34a"))
	var light := OmniLight3D.new()
	light.light_color = Color("ffe08a")
	light.light_energy = 0.8
	light.omni_range = 1.4
	light.position.y = 0.2
	m.add_child(light)
	return m


# --- Etappe 2: Spielplatz und Gemuesebeet ------------------------------------------

## Hüpfer, der Pluesch-Frosch
static func frog() -> Node3D:
	var m := load_model("frosch", 0.5)
	if m != null:
		return m
	var n := Node3D.new()
	var green := Color("5cb83c")
	part(n, sphere(0.2), green, Vector3(0, 0.18, 0), Vector3.ZERO, Vector3(1.2, 0.9, 1))
	part(n, sphere(0.14), green.lightened(0.3), Vector3(0, 0.15, -0.1), Vector3.ZERO, Vector3(1, 0.8, 0.6))
	for side in [-1.0, 1.0]:
		part(n, sphere(0.07), green, Vector3(side * 0.1, 0.36, -0.04))
		part(n, sphere(0.04), Color.WHITE, Vector3(side * 0.1, 0.38, -0.09))
		part(n, sphere(0.02), Color("1e1a1a"), Vector3(side * 0.1, 0.38, -0.12))
	return n


## Schnecki, die Schnecke
static func snail() -> Node3D:
	var m := load_model("schnecke", 0.45)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, capsule(0.07, 0.4), Color("a8b09a"), Vector3(0, 0.07, 0), Vector3(PI * 0.5, 0, 0))
	part(n, sphere(0.15), Color("e89a3a"), Vector3(0, 0.2, 0.05))
	for side in [-1.0, 1.0]:
		part(n, cyl(0.01, 0.01, 0.12), Color("a8b09a"), Vector3(side * 0.04, 0.17, -0.17), Vector3(-0.4, 0, 0))
		part(n, sphere(0.02), Color("1e1a1a"), Vector3(side * 0.04, 0.23, -0.2))
	return n


## Salatkopf: Ziel fuer Schnecki
static func lettuce() -> Node3D:
	var m := load_model("salat", 0.4)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, sphere(0.18), Color("7acb4a"), Vector3(0, 0.14, 0), Vector3.ZERO, Vector3(1, 0.75, 1))
	return n


static func veggie_bed() -> Node3D:
	var m := load_model_fit("gemuesebeet", Vector3(1.15, 0.6, 1.15))
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(1.15, 0.25, 1.15)), Color("8a5a32"), Vector3(0, 0.125, 0))
	part(n, box(Vector3(1.05, 0.05, 1.05)), Color("3a2a1c"), Vector3(0, 0.26, 0))
	for i in 4:
		part(n, sphere(0.12), Color("5f9a3c"), Vector3((i % 2 - 0.5) * 0.5, 0.35, (i / 2 - 0.5) * 0.5))
	return n


static func wheelbarrow() -> Node3D:
	var m := load_model_fit("schubkarre", Vector3(0.7, 0.6, 1.15))
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(0.6, 0.3, 0.7)), Color("3f7a3a"), Vector3(0, 0.4, 0))
	part(n, cyl(0.15, 0.15, 0.06), Color("1e1e1e"), Vector3(0, 0.15, -0.45), Vector3(0, 0, PI * 0.5))
	return n


static func watering_can() -> Node3D:
	var m := load_model("giesskanne", 0.5, 3)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.13, 0.15, 0.3), Color("9aa4a8"), Vector3(0, 0.15, 0))
	part(n, cyl(0.02, 0.03, 0.35), Color("9aa4a8"), Vector3(0, 0.25, -0.2), Vector3(-0.8, 0, 0))
	return n


## Spinnennetz in einer Ecke des Gartenhaeuschens (duenne, halbdurchsichtige Faeden)
static func cobweb() -> Node3D:
	var n := Node3D.new()
	var silk := mat(Color(1, 1, 1, 0.45), 0.4, 0.3)
	silk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 6:
		var a := float(i) / 6.0 * PI
		var mi := MeshInstance3D.new()
		mi.mesh = box(Vector3(0.9, 0.006, 0.006))
		mi.material_override = silk
		mi.rotation = Vector3(0, PI * 0.25, a)
		n.add_child(mi)
	for r in [0.12, 0.24, 0.38]:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = r - 0.004
		t.outer_radius = r
		t.rings = 12
		t.ring_segments = 3
		ring.mesh = t
		ring.material_override = silk
		ring.rotation = Vector3(PI * 0.5, PI * 0.25, 0)
		n.add_child(ring)
	return n


## Kleiner Sandhuegel im Sandkasten (vielleicht ist etwas darunter verbuddelt)
static func sand_mound() -> Node3D:
	var n := Node3D.new()
	var m := mat(Color("c9a35e"), 1.0)
	m.vertex_color_is_srgb = true
	var mi := MeshInstance3D.new()
	mi.mesh = sphere(0.38)
	mi.material_override = m
	mi.scale = Vector3(1.0, 0.5, 1.0)
	mi.position.y = 0.02
	n.add_child(mi)
	return n


## Sandfleck auf dem Matsch (wenn Luna Sand aus dem Eimer schuettet)
static func sand_patch(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius * 1.08
	c.height = 0.03
	c.radial_segments = 14
	c.rings = 1
	mi.mesh = c
	mi.material_override = mat(Color("d9b46c"), 1.0)
	mi.scale = Vector3(1.0, 1.0, randf_range(0.75, 1.0))
	mi.rotation.y = randf() * TAU
	return mi


# --- Etappe 3: Badezimmer und Gaming-Raum --------------------------------------------

## Seifenblase: schillernde, halbdurchsichtige Kugel (Gegner im Bad)
static func soap_bubble() -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.95, 1.0, 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic = 0.3
	m.roughness = 0.05
	m.rim_enabled = true
	m.rim = 1.0
	m.rim_tint = 0.2
	m.emission_enabled = true
	m.emission = Color("b48cff")
	m.emission_energy_multiplier = 0.25
	var mi := MeshInstance3D.new()
	mi.mesh = sphere(0.26)
	mi.material_override = m
	mi.position.y = 0.3
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	# kleiner Lichtfleck
	part(n, sphere(0.05), Color(1, 1, 1), Vector3(-0.09, 0.42, -0.16))
	return n


## Kapitän Quietsch, die Gummiente mit Kapitänsmütze
static func captain_duck() -> Node3D:
	var m := load_model("kapitaen_ente", 0.5)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, sphere(0.2), Color("ffd23a"), Vector3(0, 0.18, 0), Vector3.ZERO, Vector3(1.2, 0.85, 1))
	part(n, sphere(0.13), Color("ffd23a"), Vector3(0, 0.4, -0.08))
	part(n, box(Vector3(0.1, 0.04, 0.1)), Color("f08a20"), Vector3(0, 0.38, -0.2))
	part(n, cyl(0.1, 0.12, 0.06), Color("1e2a5a"), Vector3(0, 0.53, -0.08))
	return n


## Knöpfchen, der Plüsch-Controller
static func plush_controller() -> Node3D:
	var m := load_model("pluesch_controller", 0.5)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(0.45, 0.2, 0.25)), Color("3a3a44"), Vector3(0, 0.15, 0))
	for side in [-1.0, 1.0]:
		part(n, sphere(0.05), Color("e84a5a") if side < 0 else Color("4ab8e8"), Vector3(side * 0.12, 0.2, -0.13))
	return n


static func vacuum_robot() -> Node3D:
	var m := load_model("saugroboter", 0.5)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.24, 0.25, 0.1), Color("eeeeee"), Vector3(0, 0.05, 0))
	part(n, cyl(0.05, 0.05, 0.02), Color("4fc8ff"), Vector3(0, 0.11, -0.12))
	return n


static func gaming_chair() -> Node3D:
	var m := load_model_fit("gaming_stuhl", Vector3(0.8, 1.35, 0.8))
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(0.55, 0.1, 0.55)), Color("1e1e1e"), Vector3(0, 0.5, 0))
	part(n, box(Vector3(0.55, 0.8, 0.1)), Color("c02a2a"), Vector3(0, 0.95, 0.25))
	return n


static func laundry_basket() -> Node3D:
	var m := load_model_fit("waeschekorb", Vector3(0.7, 0.6, 0.55))
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.3, 0.25, 0.5), Color("c8a46a"), Vector3(0, 0.25, 0))
	return n


static func shampoo() -> Node3D:
	var m := load_model_fit("shampoo", Vector3(0.45, 0.4, 0.3))
	if m != null:
		return m
	var n := Node3D.new()
	var colors := [Color("f4a6c0"), Color("a6d2f4"), Color("ffffff")]
	for i in 3:
		part(n, cyl(0.05, 0.05, 0.25 + i * 0.04), colors[i], Vector3((i - 1) * 0.12, 0.13, 0))
	return n


static func towels() -> Node3D:
	var m := load_model_fit("handtuecher", Vector3(0.55, 0.4, 0.45))
	if m != null:
		return m
	var n := Node3D.new()
	var colors := [Color("ffffff"), Color("a6d2f4"), Color("f4a6c0")]
	for i in 3:
		part(n, box(Vector3(0.5, 0.1, 0.4)), colors[i], Vector3(0, 0.05 + i * 0.1, 0))
	return n


## Kabelsalat auf einem Bodenfeld: ein paar bunte, gewundene Kabel
static func cables(seed_value: int) -> Node3D:
	var n := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var colors := [Color("1e1e1e"), Color("e8e8e8"), Color("2a5ad8"), Color("d83a3a")]
	for c in 3:
		var col: Color = colors[rng.randi_range(0, colors.size() - 1)]
		var p := Vector3(rng.randf_range(-0.5, 0.5), 0.02, rng.randf_range(-0.5, 0.5))
		var ang := rng.randf() * TAU
		for i in 7:
			ang += rng.randf_range(-0.9, 0.9)
			var step := Vector3(-sin(ang), 0, -cos(ang)) * 0.16
			var mid := p + step * 0.5
			part(n, cyl(0.012, 0.012, 0.17), col, mid, Vector3(PI * 0.5, ang, 0))
			p += step
			p.x = clampf(p.x, -0.55, 0.55)
			p.z = clampf(p.z, -0.55, 0.55)
	return n


# --- Etappe 4: Teich und Haengematte --------------------------------------------------

## Quaki, die Entenmama am Teich
static func duck() -> Node3D:
	var m := load_model("quaki", 0.55)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, sphere(0.2), Color("8a6a4a"), Vector3(0, 0.2, 0), Vector3.ZERO, Vector3(1, 0.8, 1.3))
	part(n, sphere(0.12), Color("8a6a4a"), Vector3(0, 0.42, -0.15))
	part(n, box(Vector3(0.1, 0.03, 0.12)), Color("f08a20"), Vector3(0, 0.4, -0.27))
	return n


static func lily_pad() -> Node3D:
	var m := load_model("seerose", 0.45)
	if m != null:
		return m
	var n := Node3D.new()
	part(n, cyl(0.3, 0.3, 0.02), Color("3f8a3a"), Vector3(0, 0.01, 0))
	part(n, sphere(0.07), Color("f2a0c0"), Vector3(0.08, 0.06, 0))
	return n


static func reeds() -> Node3D:
	var m := load_model("schilf", 1.1)
	if m != null:
		return m
	var n := Node3D.new()
	for i in 6:
		var a := float(i) / 6.0 * TAU
		part(n, cyl(0.012, 0.018, 0.9), Color("5f8a3a"), Vector3(cos(a) * 0.12, 0.45, sin(a) * 0.12), Vector3(cos(a) * 0.1, 0, sin(a) * 0.1))
	return n


static func hammock() -> Node3D:
	var m := load_model_fit("haengematte", Vector3(2.6, 1.3, 1.0))
	if m != null:
		return m
	var n := Node3D.new()
	part(n, box(Vector3(2.4, 0.08, 0.15)), Color("8a5a32"), Vector3(0, 0.05, 0))
	part(n, box(Vector3(1.6, 0.05, 0.8)), Color("e8463c"), Vector3(0, 0.6, 0))
	for side in [-1.0, 1.0]:
		part(n, box(Vector3(0.1, 1.1, 0.1)), Color("8a5a32"), Vector3(side * 1.15, 0.55, 0))
	return n


## Trittstein im Teich: flacher, runder grauer Stein
static func stepping_stone(seed_value: int) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = cyl(0.5, 0.55, 0.16)
	var m := mat(Color("9a968e"), 0.95)
	mi.material_override = m
	mi.position.y = -0.06
	mi.rotation.y = float(seed_value) * 0.7
	mi.scale = Vector3(1.0, 1.0, 0.85 + float(seed_value % 3) * 0.05)
	n.add_child(mi)
	return n

