extends SceneTree
func _initialize() -> void:
	var U = load("res://scripts/updater.gd")
	var cases = [["1.4","1.3",true],["1.3","1.3",false],["1.10","1.9",true],["1.2","1.3",false],["2.0","1.9.9",true],["1.3.1","1.3",true]]
	var bad = 0
	for c in cases:
		if U.is_newer(c[0], c[1]) != c[2]:
			bad += 1
			print("FEHLER ", c)
	print("Versionsvergleich: %d Fehler" % bad)
	quit(bad)
