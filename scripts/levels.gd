extends RefCounted
## Leveldaten: Lunas Haus, ein Level pro Stockwerk.
## Jedes Feld wird in 3D zu einem Quadrat von TILE Metern. Karten duerfen verschieden gross sein.
##
## Boden und Bau
##   #  Wand              .  Holzboden          ~  Badezimmerfliesen
##   :  Beton (Keller)    ;  Teppichboden        _  Teppich / Spielteppich
##   D  Tuer (zu)         d  Tuer (offen)        E  Eingangstuer (Deko)
##   G  Treppengitter     T  Treppenstufe        X  Ausgang (Treppe)
##   Z  Kuschelplatz      i  Gluehbirne an der Decke (Licht)
## Moebel
##   b  Gitterbett        e  Elternbett          a  Badewanne
##   A  Auto              c  Esstisch            o  Kommode / Sofa (Reihe)
##   z  Kuechenzeile      v  Gaming-Tisch        j  Kleiderschrank
##   n  Regal             k  Kartons             r  Truhe
##   m  Waschmaschine     q  Klo                 t  Spielzeug
##   1/2  Mama/Papa sitzend
## Figuren und Sachen
##   L  Luna              H  Hocker (schiebbar)  M/P  Mama/Papa (patrouillieren)
##   F  Flaeschchen       S  Schnuller           R  Rassel
##   U  Kuschelhund Luzie Y  Schmusedecke
##   B  Woelkchen (Bernhardiner-Pluesch, Aufgabe)   N  Luni (Pluesch-Labrador, Aufgabe)
##   Q  Gegenstand der Aufgabe im Level              V  Couchtisch (Ziel fuer die Fernbedienung)
##   w  Windel            W  Stinkewindel        K  Windelkoenig
##   3  dreckiger Strampler   4  Stinkesocke
##   5  Staubball (zerfaellt in zwei kleine)   6  kleiner Staubball
##
##   *  goldener Schnuller (einer pro Level, gut versteckt, wird ueber das ganze Spiel gezaehlt)
##
## Draussen (Garten, "outdoor": true)
##   ,  Wiese             =  Gartenweg           h  Hauswand
##   #  Hecke             y  Baum                f  Blumenbeet
##   p  Rasensprenger     O  Maehroboter (faehrt hin und her, Richtung in "dirs")
##   C  Eichhoernchen Haselnuss (Aufgabe)        7  Hummel           8  Gartenschlauch
##   _  Picknickdecke (mit "rug": "picknick")
##
## Aufgaben: "count" = so viele Q-Felder muss Luna sammeln, bevor sie abgeben kann.
## "required": true = ohne erledigte Aufgabe zaehlt das Ziel nicht ("blocked" ist der Hinweis dazu).
## "no_dog": true = in diesem Level taucht kein Wachhund auf.
##
## "heights": Hoehenkarte (Ziffer x STEP Meter), "raise": Rechtecke [x0, y0, x1, y1, Ziffer].
## Treppenfelder T bekommen ihre Hoehe aus den Feldern ober- und unterhalb der Treppe.

const STEP := 1.8

const LEVELS := [
	{
		"name": "Die Schlafzimmer",
		"start_yaw": 180.0,
		"floor": "2. Stock",
		"intro": "Mitten in der Nacht wacht Luna auf. Ihr Kuschelhund Luzie ist weg und ihre Schmusedecke auch! Ohne die beiden kann sie nicht schlafen. Luzie sitzt bestimmt oben auf dem Dachboden. Also raus aus dem Kinderzimmer und die Treppe hoch.",
		"tips": [
			"WASD: krabbeln. Maus: umschauen. Umschalttaste: schleichen.",
			"Schieb den Hocker an die Tür, dann klettert Luna hinauf und macht auf.",
			"Mama räumt im Flur Wäsche weg. Ihr gelber Blick darf Luna nicht treffen.",
			"Vor der Treppe ist ein Gitter: dreimal draufhauen mit der linken Maustaste.",
			"Im Bad liegt die Rassel. Mit ihr haut Luna doppelt so stark.",
		],
		"rug": "rosa",
		"wall": Color("e7b9c9"),
		"exit_label": "Treppe hoch ➜",
		"dirs": {"M": Vector2i(-1, 0)},
		"raise": [[3, 13, 4, 13, 1]],
		"map": [
			"######################",
			"#bb....#~~~~~~#;;;;;*#",
			"#bbL...#~aa~~~#j;;;;j#",
			"#......#~~~~R~#;;;W;;#",
			"#..F...#~~w~~~#j;;;;j#",
			"#...H..#~~~~~~#;;F;;;#",
			"####D######d#####d####",
			"#....................#",
			"#.....o.........M....#",
			"###GG#####d###########",
			"###TT#..............o#",
			"###TT#..ee......S....#",
			"###TT#..ee.....w.....#",
			"###XX#...............#",
			"######################",
		],
	},
	{
		"name": "Das grosse Zimmer",
		"floor": "3. Stock",
		"intro": "Hier oben ist es still. Zu still. Zwischen den Kartons rollen Staubbälle herum, und die mögen keine Babys.",
		"tips": [
			"Staubbälle rollen auf Luna zu. Strampeln oder die Rassel helfen.",
			"Die schmale Treppe rechts hinten führt auf den Dachboden. Auch dort ist ein Gitter.",
			"Rechts sitzt Wölkchen, ein grosser Plüsch-Bernhardiner. Vielleicht braucht sie Hilfe?",
		],
		"quest": {
			"giver": "Wölkchen",
			"item": "halstuch",
			"item_name": "Wölkchens Halstuch",
			"task": "Wölkchens rotes Halstuch finden",
			"ask": "Hallo Luna! Die Staubbälle haben mein rotes Halstuch geklaut. Es liegt hinten links bei den Kartons. Bringst du es mir?",
			"thanks": "Mein Halstuch! Danke, Luna. Nimm meinen Leuchtstern mit. Auf dem Dachboden und im Keller ist es dunkel.",
			"reward": "leuchtstern",
		},
		"wall": Color("d6c6e8"),
		"exit_label": "Dachboden ➜",
		"raise": [[19, 1, 19, 1, 1]],
		"map": [
			"######################",
			"#kk.Q....t.......k#X##",
			"#k............5...#T##",
			"#....r............#T##",
			"#..6.......t......#T##",
			"#.................#G##",
			"#......k.............#",
			"#..F......kk....6....#",
			"#...........r........#",
			"#.6......tt.......S.B#",
			"#.........tt....5....#",
			"#k*.................k#",
			"EL.kk.......F......kk#",
			"######################",
		],
	},
	{
		"name": "Der Dachboden",
		"floor": "Dachboden",
		"intro": "Unter dem Dach ist es eng und staubig. Irgendwo hier sitzt Luzie, Lunas kleiner Kuschelhund. Aber der Dachboden gehört den Staubbällen.",
		"tips": [
			"Grosse Staubbälle zerfallen beim Treffer in zwei kleine.",
			"Erst mit Luzie geht es wieder die Treppe hinunter.",
		],
		"wall": Color("b89f84"),
		"floor_tint": Color(0.78, 0.7, 0.62),
		"light": "dim",
		"roof": true,
		"needs": ["U"],
		"exit_label": "Treppe runter ➜",
		"map": [
			"################",
			"#kk...6....r.U.#",
			"#k*........rr..#",
			"#...5.....6....#",
			"#....kk........#",
			"#.6........5...#",
			"#..t.......k...#",
			"#.....F......kk#",
			"#XL............#",
			"################",
		],
	},
	{
		"name": "Die lange Treppe",
		"start_yaw": 180.0,
		"floor": "Treppenhaus",
		"intro": "Mit Luzie im Arm geht es abwärts, ganz nach unten bis ins Erdgeschoss. Vier Treppen und vier Gitter, das wird anstrengend!",
		"tips": [
			"Jedes Gitter dreimal aufschlagen, mit der Rassel reichen zwei Schläge.",
			"Treppen kosten Kraft, hinauf noch mehr als hinunter. Auf den Absätzen stehen Fläschchen.",
		],
		"wall": Color("c9d4b8"),
		"exit_label": "Erdgeschoss ➜",
		"map": [
			"######################",
			"#L..i#.........#....X#",
			"#..F.#....w....#.....#",
			"#....#......i..#..Si.#",
			"##GG###..###GG###..###",
			"##TT###TT###TT###TT###",
			"##TT###TT###TT###TT###",
			"##TT###TT###TT###TT###",
			"##TT###TT###TT###TT###",
			"##..###GG###..###GG###",
			"#.........#..........#",
			"#*F..6....#....w..F..#",
			"#....i....#...i......#",
			"######################",
		],
		"heights": [
			"0000000000000000000000",
			"0444402222222220000000",
			"0444402222222220000000",
			"0444402222222220000000",
			"0044000220002200000000",
			"0000000000000000000000",
			"0000000000000000000000",
			"0000000000000000000000",
			"0000000000000000000000",
			"0033000330001100011000",
			"0333333333011111111110",
			"0333333333011111111110",
			"0333333333011111111110",
			"0000000000000000000000",
		],
	},
	{
		"name": "Der dunkle Keller",
		"start_yaw": 180.0,
		"floor": "Erdgeschoss",
		"intro": "Im Erdgeschoss ist es dunkel. Papa zockt noch im Gaming-Raum. Die Schmusedecke liegt in der Waschküche, ganz hinten im Keller. Und dort hausen dreckige Babykleider.",
		"tips": [
			"Der Keller ist links hinter der Tür. Schieb den Hocker davor.",
			"Dreckige Strampler halten zwei Treffer aus, Stinkesocken sind flink.",
			"Papa läuft im Flur hin und her. Nicht erwischen lassen!",
			"Mit der Decke geht es die Treppe hoch in den 1. Stock.",
			"Im Flur liegt Luni, ein grosser alter Plüsch-Labrador. Er hat ein Anliegen.",
		],
		"quest": {
			"giver": "Luni",
			"item": "tennisball",
			"item_name": "Lunis Ball",
			"task": "Lunis Ball aus der Garage holen",
			"ask": "Wuff! Hallo kleine Luna. Mein Ball ist in der Garage hinter das Auto gerollt. Holst du ihn mir?",
			"thanks": "Wuff wuff, mein Ball! Komm, ich passe auf dich auf. Vor mir haben die dreckigen Babykleider Angst.",
			"reward": "begleiter",
		},
		"wall": Color("8f8a99"),
		"light": "dark",
		"o_style": "sofa",
		"needs": ["Y"],
		"exit_label": "Treppe hoch ➜",
		"dirs": {"P": Vector2i(-1, 0)},
		"map": [
			"########################",
			"#n:k::n:#....X#:Q::::kk#",
			"#::::4::#.L..i#:AAA:i::#",
			"#:3:i:::#.....#:AAA::w:#",
			"#::::::n#.....#::::::F:#",
			"#:4:::::#.....###d######",
			"#:::3:::D.H.....i....N.#",
			"###:#####.........P....#",
			"#:::::::####d###########",
			"#m*m::4:#;;;;;;vvvv;;;;#",
			"#:::i:::#;;;;;;;;;;;;;;#",
			"#:3:::3:#;;;;;;w;;;;oo;#",
			"#Y::4:::#;;F;;;;;;;;;;;#",
			"#:::::::#;;;;;;;;;;;;;;#",
			"########################",
		],
	},
	{
		"name": "Das Wohnzimmer",
		"floor": "1. Stock",
		"intro": "Luzie: da. Schmusedecke: da. Jetzt nur noch zu Mama und Papa auf den Spielteppich! Aber der Windelkönig lässt Luna nicht einfach durch.",
		"tips": [
			"Der Windelkönig braucht drei Treffer, mit der Rassel nur zwei.",
			"Papa sucht die Fernbedienung. Sie muss zurück auf den Couchtisch vor dem Sofa.",
			"Dann zum leuchtenden Herz zwischen Mama und Papa krabbeln.",
		],
		"quest": {
			"giver": "Papa",
			"target": "V",
			"item": "fernbedienung",
			"item_name": "die Fernbedienung",
			"task": "Die Fernbedienung auf den Couchtisch legen",
			"ask": "Luna? Hast du die Fernbedienung gesehen? Die gehört auf den Couchtisch.",
			"thanks": "Da ist sie ja, auf dem Couchtisch! Danke, Luna. Jetzt komm kuscheln!",
			"reward": "kuscheln",
			"required": true,
			"blocked": "Kuscheln gern, aber zuerst muss die Fernbedienung zurück auf den Couchtisch!",
		},
		"rug": "puzzle",
		"wall": Color("efcf96"),
		"o_style": "sofa",
		"map": [
			"######################",
			"#zzzzz..*#....oooo...#",
			"#........#.....VV....#",
			"#...cc...#...______..#",
			"#...cc...d...__1Z2_..#",
			"#..F.....#...______..#",
			"####.#####...______..#",
			"#q..#.......K........#",
			"#.Q.d.......w....t...#",
			"#####...........w....#",
			"#L..i....tt..........#",
			"#.S......tt.....F....#",
			"#....................#",
			"######################",
		],
	},
	{
		"name": "Der Garten",
		"floor": "Am nächsten Morgen",
		"start_yaw": 180.0,
		"intro": "Die Sonne scheint, die Vögel zwitschern. Mama und Papa frühstücken im Garten auf der Picknickdecke. Unter dem Apfelbaum sitzt Haselnuss, ein kleines Eichhörnchen, und sieht ganz traurig aus.",
		"tips": [
			"Haselnuss hat ihre fünf Nüsse verloren. Sie liegen überall im Garten.",
			"Rasensprenger drehen sich. Wer im Wasserstrahl steht, wird nass und verliert ein Herz.",
			"Der Mähroboter fährt seine Bahn. Warte, bis er vorbei ist!",
			"Hummeln und der freche Gartenschlauch lassen sich wegstrampeln.",
			"Erst mit allen Nüssen für Haselnuss geht es zu Mama und Papa.",
		],
		"quest": {
			"giver": "Haselnuss",
			"item": "haselnuss",
			"count": 5,
			"item_name": "die fünf Nüsse",
			"task": "Fünf Nüsse für Haselnuss sammeln",
			"ask": "Hallo Luna! Der Wind hat meine Wintervorräte im ganzen Garten verstreut. Fünf Nüsse waren es. Sammelst du sie für mich?",
			"thanks": "Alle fünf! Du bist die Beste, Luna. Jetzt habe ich genug für den Winter. Schnell, deine Mama und dein Papa warten schon!",
			"reward": "herz",
			"required": true,
			"blocked": "Komm erst mal her, Luna! Aber hat Haselnuss nicht ihre Nüsse verloren? Hilf ihr zuerst!",
			"blocked_by": "Mama",
		},
		"outdoor": true,
		"light": "day",
		"no_dog": true,
		"rug": "picknick",
		"wall": Color("e9dcc4"),
		"dirs": {"O": Vector2i(1, 0)},
		"map": [
			"hhhhhhhhhhhEhhhhhhhhhhhhhh",
			"#ff,,,,,,,=L=,,,,,,,,,,ff#",
			"#,,,,,,,,,===,,,,,,,,,,,,#",
			"#,,y,,,,7,,=,,,,,,p,,,y,,#",
			"#,,,,,,,,,,=,,,,,,,,,,,Q,#",
			"#,Q,,p,,,,,=,,,,,,,,,,,,,#",
			"#,,,,,,,,,,=======,,,8,,,#",
			"#,F,,y,,,,,,,,,,=,,,,,,,,#",
			"#,,,,,,,,,,,,,,,=,,,yC,,,#",
			"#,,O,,,,,,,,,,,,=,,,,,,,,#",
			"#,,,,,8,,,,,,,,,=,,,,,,F,#",
			"#ff,,,,,,y,,,,,,=,,,,,,,,#",
			"#,,,,,,,,,,,,,,,=,,___,,,#",
			"#,Q,,7,,,,,,,,,,===1Z2,Q,#",
			"#,,,,,,,,,,,,,,,,,,___,,,#",
			"#,y,,,,,,,,cc,,,,,,,,,,,,#",
			"#*,,,,,,,,,cc,,,f,,,,,,ff#",
			"#,,,,,,,Q,,,,,,,,,,,,,p,y#",
			"##########################",
		],
	},
]
