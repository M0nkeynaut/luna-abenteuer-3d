extends RefCounted
## Leveldaten. Die Karten sind dieselben wie in der 2D-Version (20 x 12 Felder),
## jedes Feld wird in 3D zu einem Quadrat von TILE Metern.
##
##   #  Wand              .  Holzboden          ~  Badezimmerfliesen
##   _  Teppich           b  Gitterbett          o  Moebel (Kommode, Sofa)
##   t  Spielzeug         D  Tuer (zu)           d  Tuer (offen)
##   E  Eingangstuer      G  Treppengitter       T  Treppenstufe
##   X  Ausgang           Z  Kuschelplatz (Ziel) 1/2  Mama/Papa sitzend
##   L  Luna              H  Hocker (schiebbar)
##   F  Flaeschchen       S  Schnuller           R  Rassel
##   w  Windel            W  Stinkewindel        K  Windelkoenig
##   M  Mama (patrouilliert)  P  Papa (patrouilliert)

const LEVELS := [
	{
		"name": "Das Kinderzimmer",
		"intro": "Mama und Papa haben Luna ins Bettchen gebracht. Gute Nacht! Aber Luna ist kein bisschen müde. Sie klettert aus dem Gitterbett ... doch die Tür ist zu, und die Klinke hängt viel zu hoch.",
		"tips": [
			"WASD oder linker Stick: krabbeln. Maus oder rechter Stick: umschauen.",
			"Gegen den Hocker krabbeln schiebt ihn. Schieb ihn an die Tür!",
			"Der Bauch wird leer. Fläschchen machen ihn wieder voll.",
			"Linke Maustaste oder Leertaste: strampeln. Das trifft alle Windeln rundum, der helle Ring zeigt wie weit.",
		],
		"rug": "rosa",
		"wall": Color("e7b9c9"),
		"map": [
			"####################",
			"#bb.....#..........#",
			"#bbL....#...w......#",
			"#.......#..........#",
			"#..F....#......t...#",
			"#...H...D..........#",
			"#.......#.....S....#",
			"#__.....#..........X",
			"#__...o.#....t.....#",
			"#.......#..........#",
			"#...t...#.....F....#",
			"####################",
		],
	},
	{
		"name": "Der lange Flur",
		"intro": "Im Flur räumt Mama noch die Wäsche weg. Wenn sie Luna entdeckt, heisst es: zurück ins Bett!",
		"tips": [
			"Der gelbe Schein zeigt, wohin Mama schaut. Da darf Luna nicht rein.",
			"Umschalttaste gedrückt halten: schleichen. Dann hört Mama Luna erst ganz nah.",
			"Hinter Möbeln sieht Mama dich nicht.",
			"Im Bad liegt Lunas Rassel. Mit der Rassel in der Hand haut Luna doppelt so stark und weiter.",
		],
		"rug": "rosa",
		"wall": Color("b5cba8"),
		"dirs": {"M": Vector2i(1, 0)},
		"map": [
			"####################",
			"#~~~~~~#...........#",
			"#~R~~~~#..w.....F..#",
			"#~~~~S~#...........#",
			"#~~~~~~#...o...o...#",
			"####D#######.#######",
			"#...H..............#",
			"#......o.....M.....#",
			"EL.................#",
			"#######.####.####.##",
			"#F..w...#......W..X#",
			"####################",
		],
	},
	{
		"name": "Die grosse Treppe",
		"intro": "Vor der Treppe ist das Gitter zu. Aber Luna weiss: Wer lange genug rüttelt, kommt durch. Unten passt Papa auf.",
		"tips": [
			"Vor dem Gitter strampeln (linke Maustaste): rütteln. Nach dem dritten Mal geht es auf, aber Papa hört das!",
			"Die Treppe runterkrabbeln macht hungrig.",
			"Unten geht Papa hin und her. Warte, bis er wegschaut.",
		],
		"rug": "blau",
		"wall": Color("cdb892"),
		"dirs": {"P": Vector2i(1, 0)},
		"lower_from_row": 6,
		"lower_height": -1.6,
		"map": [
			"####################",
			"#.....#..o...#.....#",
			"E.L...D......#..S..#",
			"#..H..#..w...d.....#",
			"#.....#......#..F..#",
			"#########GG#########",
			"#......##TT##.....X#",
			"#..F...##TT##..w...#",
			"#......##TT##......#",
			"#..o..............o#",
			"#P.................#",
			"####################",
		],
	},
	{
		"name": "Das Wohnzimmer",
		"intro": "Da ist er, der Spielteppich! Mama und Papa sitzen schon drauf. Aber der Windelkönig lässt Luna nicht einfach durch.",
		"tips": [
			"Der Windelkönig braucht drei Treffer, mit der Rassel nur zwei.",
			"Krabbel zum leuchtenden Herz zwischen Mama und Papa.",
		],
		"rug": "puzzle",
		"wall": Color("efcf96"),
		"map": [
			"####################",
			"EL....t......oooo..#",
			"#.....t..........w.#",
			"#..F..t...______...#",
			"#.....t...__1Z2_...#",
			"#..tttt...______...#",
			"#.........______...#",
			"#...w.........K....#",
			"#oo.....tt.........#",
			"#.......tt....w..F.#",
			"#..S...............#",
			"####################",
		],
	},
]
