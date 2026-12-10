extends Control
## Anzeige ueber dem 3D-Bild: Herzen, Bauch, Meldungen, Einblendungen, Titel und Schluss.

const Art := preload("res://scripts/art.gd")
const LevelData := preload("res://scripts/levels.gd")

var game: Node
var font: Font
var font_bold: Font
var hearts_fx: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = _make_font(500)
	font_bold = _make_font(800)


func _make_font(weight: int) -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Nunito", "Quicksand", "Comfortaa", "Ubuntu", "Noto Sans", "Segoe UI", "DejaVu Sans", "sans-serif"])
	f.font_weight = weight
	return f


func text(pos: Vector2, s: String, size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		width: float = -1.0, bold: bool = false, outline: int = 0, outline_color: Color = Color("2a1d38")) -> void:
	var f := font_bold if bold else font
	if outline > 0:
		draw_string_outline(f, pos, s, align, width, size, outline, outline_color)
	draw_string(f, pos, s, align, width, size, color)


func _process(delta: float) -> void:
	if game != null and game.state == game.State.WIN:
		if randf() < delta * 7.0:
			hearts_fx.append({"pos": Vector2(randf_range(0.1, 0.9) * size.x, size.y + 20), "vel": Vector2(randf_range(-20, 20), randf_range(-70, -130)),
				"life": 7.0, "size": randf_range(8.0, 16.0), "color": [Color("ff6b8a"), Color("ff9fb8"), Color("ffc2d4")][randi() % 3]})
	for i in range(hearts_fx.size() - 1, -1, -1):
		var h: Dictionary = hearts_fx[i]
		h.life -= delta
		h.pos += h.vel * delta
		if h.life <= 0.0:
			hearts_fx.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if game == null:
		return
	var st: int = game.state
	if st == game.State.TITLE:
		_draw_title()
	elif st == game.State.WIN:
		_draw_win()
	else:
		_draw_hud()
		_draw_speech()
		if st == game.State.INTRO:
			_draw_intro()
		elif st == game.State.EVENT:
			_draw_message_card(game.event_text)
		elif st == game.State.PAUSE:
			_draw_message_card("Pause\n\nEnter oder Klick: weiterspielen\nR: Level neu starten\nM: zurück zum Titel")
	if game.fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.1, game.fade))


## Sprechblasen ueber den Figuren (Woelkchen, Luni, Mama, Papa, Wachhund).
func _draw_speech() -> void:
	var cam: Camera3D = game.rig.cam
	if cam == null:
		return
	var scale_to_hud := size / get_viewport().get_visible_rect().size
	var text_w := 330.0
	for s in game.speech:
		var node: Node3D = s.node
		if not is_instance_valid(node):
			continue
		var p3: Vector3 = node.global_position + Vector3(0, s.height, 0)
		if cam.is_position_behind(p3):
			continue
		var anchor: Vector2 = cam.unproject_position(p3) * scale_to_hud
		var age: float = game.time - s.start
		var left: float = s.until - game.time
		var a := clampf(minf(age / 0.25, left / 0.4), 0.0, 1.0)
		var body := font.get_multiline_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, text_w, 17)
		var w := minf(text_w, body.x) + 28.0
		w = maxf(w, font_bold.get_string_size(s.who, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 28.0)
		var h := body.y + 42.0
		var rect := Rect2(anchor.x - w * 0.5, anchor.y - h - 16.0, w, h)
		rect.position.x = clampf(rect.position.x, 8.0, size.x - w - 8.0)
		rect.position.y = clampf(rect.position.y, 78.0, size.y - h - 60.0)
		var tip := Vector2(clampf(anchor.x, rect.position.x + 18.0, rect.end.x - 18.0), minf(anchor.y, rect.end.y + 16.0))
		var base_x := clampf(tip.x, rect.position.x + 20.0, rect.end.x - 20.0)
		var tail := PackedVector2Array([Vector2(base_x - 10, rect.end.y - 2), Vector2(base_x + 10, rect.end.y - 2), tip])
		Art.rrect(self, Rect2(rect.position + Vector2(0, 4), rect.size), 14.0, Color(0, 0, 0, 0.25 * a))
		draw_colored_polygon(tail, Color(1, 1, 1, 0.97 * a))
		Art.rrect(self, rect, 14.0, Color(1, 1, 1, 0.97 * a))
		text(rect.position + Vector2(14, 22), s.who, 14, Color(0.75, 0.33, 0.54, a), HORIZONTAL_ALIGNMENT_LEFT, -1, true)
		draw_multiline_string(font, rect.position + Vector2(14, 44), s.text, HORIZONTAL_ALIGNMENT_LEFT, text_w, 17, -1, Color(0.23, 0.17, 0.27, a))


func _draw_card(rect: Rect2) -> void:
	Art.rrect(self, Rect2(rect.position + Vector2(0, 6), rect.size), 20.0, Color(0, 0, 0, 0.35))
	Art.rrect(self, rect, 20.0, Color("fff7ec"))
	Art.rrect(self, rect.grow(-6.0), 16.0, Color("fff2e2"))


func _draw_hud() -> void:
	var w := size.x
	Art.rrect(self, Rect2(12, 10, 545, 54), 16.0, Color(0.1, 0.07, 0.16, 0.7))
	var hearts: int = game.hearts
	var slots := maxi(3, hearts)
	for i in slots:
		var col := Color("ff5d7a") if i < hearts else Color(1, 1, 1, 0.16)
		var pulse := 1.0 + (0.12 * sin(game.time * 8.0) if hearts == 1 and i == 0 else 0.0)
		Art.heart(self, Vector2(40 + i * 34, 37), 13.0 * pulse, col)
	var bx := 40.0 + slots * 34.0 + 6.0
	Art.bottle(self, Vector2(bx, 38), 0.9, game.time)
	var bar := Rect2(bx + 16, 28, 160, 18)
	Art.rrect(self, bar, 9.0, Color(1, 1, 1, 0.14))
	var frac: float = game.hunger / game.MAX_HUNGER
	if frac > 0.0:
		var col := Color("fff3d6")
		if frac < 0.25:
			col = Color("ff7a7a").lerp(Color("ffd0d0"), 0.5 + 0.5 * sin(game.time * 8.0))
		Art.rrect(self, Rect2(bar.position, Vector2(maxf(bar.size.x * frac, 18.0), bar.size.y)), 9.0, col)
	text(bar.position + Vector2(0, 14), "Bauch", 12, Color("6b4f3a"), HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, true)
	if game.has_rattle:
		Art.rattle(self, Vector2(bar.end.x + 28, 37), 0.9, game.time)
	# Sammelsachen: Luzie und Schmusedecke (blass, solange sie fehlen)
	_draw_luzie_icon(Vector2(bar.end.x + 70, 37), game.has_luzie)
	_draw_blanket_icon(Vector2(bar.end.x + 112, 37), game.has_decke)
	_draw_gold_icon(Vector2(bar.end.x + 154, 37), game.gold_found.has(game.level_index))
	text(Vector2(bar.end.x + 170, 44), "%d/%d" % [game.gold_found.size(), game.gold_total()], 16, Color("ffd76a"), HORIZONTAL_ALIGNMENT_LEFT, -1, true)
	var data: Dictionary = LevelData.LEVELS[game.level_index]
	var lvl := "Level %d/%d · %s (%s)" % [game.level_index + 1, LevelData.LEVELS.size(), data["name"], data.get("floor", "")]
	text(Vector2(w - 620, 36), lvl, 22, Color("ffe1ee"), HORIZONTAL_ALIGNMENT_RIGHT, 600, true, 6)
	var attack := "Linke Maustaste: mit Rassel hauen" if game.has_rattle else "Linke Maustaste: strampeln"
	text(Vector2(w - 620, 58), attack + " · Umschalt: schleichen · R: neu · Esc: Pause", 14, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 600, false, 4)
	# Aufgabe im Stockwerk (Woelkchen, Luni, Fernbedienung)
	var q: Dictionary = game.quest()
	if not q.is_empty() and (game.quest_asked or game.carrying != "" or game.quest_done):
		var line: String = "Aufgabe: " + q["task"]
		var col := Color("ffe1a8")
		if game.quest_done:
			line = "Erledigt: " + q["task"]
			col = Color("9ee6a8")
		elif game.carrying != "":
			line = "Bring %s %s" % [q["item_name"], "auf den Couchtisch" if q.has("target") else "zu " + q["giver"]]
		elif q.has("count"):
			line += " (%d/%d)" % [game.quest_have, q["count"]]
		text(Vector2(w - 620, 84), line, 16, col, HORIZONTAL_ALIGNMENT_RIGHT, 600, true, 5)
	if game.luna != null and game.luna.sneaking:
		text(Vector2(0, size.y - 70), "Luna schleicht ...", 18, Color("cfe8ff"), HORIZONTAL_ALIGNMENT_CENTER, w, true, 6)
	var msgs: Array = game.messages
	if not msgs.is_empty():
		var last: Dictionary = msgs[msgs.size() - 1]
		var age: float = game.time - last.t
		var a := clampf(1.0 - (age - 5.0) / 1.0, 0.0, 1.0)
		if a > 0.0:
			var fresh := clampf(1.0 - age * 2.0, 0.0, 1.0)
			var tw := font_bold.get_string_size(last.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var box := Rect2((w - tw) * 0.5 - 20, size.y - 52, tw + 40, 38)
			Art.rrect(self, box, 14.0, Color(0.1, 0.07, 0.16, 0.75 * a))
			text(Vector2(box.position.x, box.position.y + 26), last.text, 20, Color("fff2d6").lerp(Color("ffcf6a"), fresh) * Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, true)


func _draw_luzie_icon(c: Vector2, have: bool) -> void:
	var a := 1.0 if have else 0.25
	var fur := Color(0.93, 0.8, 0.55, a)
	var ear := Color(0.8, 0.62, 0.38, a)
	Art.ellipse(self, c + Vector2(-11, 2), 5, 10, ear)
	Art.ellipse(self, c + Vector2(11, 2), 5, 10, ear)
	draw_circle(c, 12.0, fur)
	draw_circle(c + Vector2(-4, -2), 1.8, Color(0.1, 0.08, 0.08, a))
	draw_circle(c + Vector2(4, -2), 1.8, Color(0.1, 0.08, 0.08, a))
	draw_circle(c + Vector2(0, 3), 2.6, Color(0.1, 0.08, 0.08, a))
	draw_line(c + Vector2(-7, 10), c + Vector2(7, 10), Color(0.85, 0.2, 0.2, a), 3.0)


func _draw_blanket_icon(c: Vector2, have: bool) -> void:
	var a := 1.0 if have else 0.25
	Art.rrect(self, Rect2(c - Vector2(14, 10), Vector2(28, 20)), 6.0, Color(0.66, 0.8, 0.95, a))
	draw_line(c + Vector2(-12, 0), c + Vector2(12, 0), Color(0.85, 0.92, 1.0, a), 2.0)
	for p in [Vector2(-7, -5), Vector2(6, -4), Vector2(0, 5)]:
		draw_circle(c + p, 1.8, Color(1.0, 0.85, 0.3, a))


## Goldener Schnuller: hell, wenn er in diesem Level schon gefunden ist.
func _draw_gold_icon(c: Vector2, have: bool) -> void:
	var a := 1.0 if have else 0.45
	draw_circle(c, 11.0, Color(1.0, 0.8, 0.25, a))
	draw_circle(c, 7.0, Color(1.0, 0.92, 0.55, a))
	draw_arc(c + Vector2(0, 11), 5.0, 0.0, PI, 12, Color(1.0, 0.75, 0.2, a), 2.5)


func _draw_intro() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.04, 0.12, 0.6))
	var card := Rect2((size.x - 720) * 0.5, (size.y - 480) * 0.5, 720, 480)
	_draw_card(card)
	var x := card.position.x + 40
	var cw := card.size.x - 80
	var data: Dictionary = LevelData.LEVELS[game.level_index]
	text(Vector2(x, card.position.y + 50), "Level %d von %d" % [game.level_index + 1, LevelData.LEVELS.size()], 16, Color("b07a96"), HORIZONTAL_ALIGNMENT_CENTER, cw, true)
	text(Vector2(x, card.position.y + 92), data["name"], 36, Color("4a2f5c"), HORIZONTAL_ALIGNMENT_CENTER, cw, true)
	var intro: String = data["intro"]
	var y := card.position.y + 132
	draw_multiline_string(font, Vector2(x, y), intro, HORIZONTAL_ALIGNMENT_LEFT, cw, 19, -1, Color("4a3a50"))
	y += font.get_multiline_string_size(intro, HORIZONTAL_ALIGNMENT_LEFT, cw, 19).y + 18
	for tip in data["tips"]:
		Art.heart(self, Vector2(x + 8, y + 2), 6.0, Color("ff7a9a"))
		draw_multiline_string(font, Vector2(x + 24, y + 8), tip, HORIZONTAL_ALIGNMENT_LEFT, cw - 24, 17, -1, Color("5a4a62"))
		y += font.get_multiline_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, cw - 24, 17).y + 8
	var a := 0.6 + 0.4 * sin(game.time * 4.0)
	text(Vector2(x, card.end.y - 28), "Enter, Leertaste oder Klick: Los geht's!", 20, Color(0.75, 0.33, 0.54, a), HORIZONTAL_ALIGNMENT_CENTER, cw, true)


func _draw_message_card(msg: String) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.04, 0.12, 0.4))
	var sz := font_bold.get_multiline_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, 520, 22)
	var card := Rect2((size.x - 600) * 0.5, (size.y - sz.y - 80) * 0.5, 600, sz.y + 80)
	_draw_card(card)
	draw_multiline_string(font_bold, Vector2(card.position.x + 40, card.position.y + 40 + font_bold.get_ascent(22)), msg, HORIZONTAL_ALIGNMENT_CENTER, 520, 22, -1, Color("4a2f5c"))


func _draw_title() -> void:
	var w := size.x
	draw_rect(Rect2(0, 0, w, 260), Color(0.05, 0.03, 0.12, 0.35))
	text(Vector2(0, 120), "Lunas grosses Abenteuer", 64, Color("ffe1ee"), HORIZONTAL_ALIGNMENT_CENTER, w, true, 12, Color("3a2050"))
	text(Vector2(0, 178), "3D · Vom Kinderzimmer bis in den Garten", 28, Color("ffcf9a"), HORIZONTAL_ALIGNMENT_CENTER, w, true, 8, Color("3a2050"))
	text(Vector2(w - 120, size.y - 12), "Version " + game.updater.VERSION, 14, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 110, false, 4, Color("3a2050"))
	var update_msg: String = game.updater.message()
	if update_msg != "":
		var bw := font_bold.get_string_size(update_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 40.0
		var box := Rect2((w - bw) * 0.5, 210, bw, 38)
		Art.rrect(self, box, 14.0, Color(0.1, 0.07, 0.16, 0.8))
		text(Vector2(box.position.x, box.position.y + 26), update_msg, 20, Color("ffd76a"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, true)
	var a := 0.55 + 0.45 * sin(game.time * 3.5)
	text(Vector2(0, size.y - 80), "Enter, Leertaste oder Klick zum Starten", 28, Color(1.0, 0.9, 0.95, a), HORIZONTAL_ALIGNMENT_CENTER, w, true, 8, Color("3a2050"))
	text(Vector2(0, size.y - 40), "WASD/Stick: krabbeln · Maus/rechter Stick: Kamera · Linke Maustaste/Leertaste: strampeln · Umschalt: schleichen · Esc: Pause", 16, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, w, false, 5, Color("3a2050"))


func _draw_win() -> void:
	var w := size.x
	for h in hearts_fx:
		var col: Color = h.color
		col.a = clampf(h.life / 3.0, 0.0, 1.0)
		Art.heart(self, h.pos, h.size, col)
	draw_rect(Rect2(0, 0, w, 220), Color(0.05, 0.03, 0.12, 0.35))
	text(Vector2(0, 100), "Geschafft!", 64, Color("ffe1ee"), HORIZONTAL_ALIGNMENT_CENTER, w, true, 12, Color("3a2050"))
	var story := "Luna sitzt zwischen Mama und Papa auf der Picknickdecke. Die Sonne scheint, Haselnuss knabbert zufrieden an einer Nuss, und Luzie ist auch dabei. Was für ein Abenteuer!"
	draw_multiline_string_outline(font_bold, Vector2((w - 760) * 0.5, 150), story, HORIZONTAL_ALIGNMENT_CENTER, 760, 21, -1, 6, Color("3a2050"))
	draw_multiline_string(font_bold, Vector2((w - 760) * 0.5, 150), story, HORIZONTAL_ALIGNMENT_CENTER, 760, 21, -1, Color("fff2e2"))
	var st: Dictionary = game.stats
	var line := "Zeit: %d:%02d · Gegner weggestrampelt: %d · Fläschchen: %d · Erwischt: %d · Goldene Schnuller: %d/%d" % [
		int(st["zeit"]) / 60, int(st["zeit"]) % 60, st["windeln"], st["flaschen"], st["erwischt"],
		game.gold_found.size(), game.gold_total()]
	text(Vector2(0, size.y - 64), line, 18, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, w, true, 5, Color("3a2050"))
	if game.win_time > 2.5:
		var a := 0.55 + 0.45 * sin(game.time * 3.5)
		text(Vector2(0, size.y - 30), "Enter: nochmal spielen", 20, Color(1.0, 0.9, 0.95, a), HORIZONTAL_ALIGNMENT_CENTER, w, true, 5, Color("3a2050"))
