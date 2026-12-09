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
