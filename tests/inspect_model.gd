extends SceneTree
## Zeigt Aufbau, Animationen und Skelett eines Modells:
##   godot --headless --path . -s tests/inspect_model.gd -- models/luna.glb


func _initialize() -> void:
	var path := "res://" + OS.get_cmdline_user_args()[0]
	var scene := load(path) as PackedScene
	var inst := scene.instantiate()
	root.add_child(inst)
	_dump(inst, 0)
	var ap := _find_anim(inst)
	if ap != null:
		for n in ap.get_animation_list():
			var anim := ap.get_animation(n)
			print("Animation '%s': %.2f s, %d Spuren" % [n, anim.length, anim.get_track_count()])
			for t in mini(anim.get_track_count(), 6):
				print("   ", anim.track_get_path(t), " typ ", anim.track_get_type(t))
	var skel := _find_skel(inst)
	if skel != null:
		print("Skelett: %d Knochen" % skel.get_bone_count())
		for b in mini(skel.get_bone_count(), 4):
			print("   ", skel.get_bone_name(b), " rest ", skel.get_bone_rest(b).origin, " global ", skel.get_bone_global_pose(b).origin)
		if ap != null and not ap.get_animation_list().is_empty():
			ap.play(ap.get_animation_list()[0])
			ap.seek(0.5, true)
			print("nach 0.5 s Animation:")
			for b in mini(skel.get_bone_count(), 4):
				print("   ", skel.get_bone_name(b), " global ", skel.get_bone_global_pose(b).origin)
	quit()


func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is Node3D:
		var t := (n as Node3D).transform
		extra = " pos %s scale %s" % [t.origin, t.basis.get_scale()]
	if n is MeshInstance3D:
		extra += " aabb %s" % (n as MeshInstance3D).mesh.get_aabb()
	print("  ".repeat(depth), n.name, " (", n.get_class(), ")", extra)
	for c in n.get_children():
		_dump(c, depth + 1)


func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var a := _find_anim(c)
		if a != null:
			return a
	return null


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skel(c)
		if s != null:
			return s
	return null
