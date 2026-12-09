# Lunas grosses Abenteuer 3D

Third-Person-Version von [Lunas grossem Abenteuer](https://github.com/M0nkeynaut/luna-abenteuer) für Godot 4. Luna soll schlafen, krabbelt aber nachts aus dem Gitterbett durchs Haus, bis sie im Wohnzimmer bei Mama und Papa auf dem Spielteppich ankommt. Die Kamera folgt ihr von hinten, alles läuft in Echtzeit: Mama und Papa gehen mit ihrem Blick hin und her, Windeln jagen Luna, und Hocker lassen sich schieben.

> **Dieses Projekt ist vibe-codet.** Der gesamte Code wurde von der KI Claudet (Anthropic) geschrieben. M0nkeynaut hat die Anforderungen formuliert, die Ergebnisse ausprobiert und über die nächsten Schritte entschieden.

## Herunterladen

| System | Datei |
| --- | --- |
| Windows 10/11, 64 Bit | [Luna3D.exe](https://github.com/M0nkeynaut/luna-abenteuer-3d/releases/latest/download/Luna3D.exe) (etwa 240 MB) |
| Linux, 64 Bit | [Luna3D-linux.x86_64](https://github.com/M0nkeynaut/luna-abenteuer-3d/releases/latest/download/Luna3D-linux.x86_64) (etwa 205 MB) |

Eine Installation ist nicht nötig, die Datei enthält das ganze Spiel. Unter Windows warnen Browser und SmartScreen beim ersten Mal, weil die Datei nicht signiert ist: im Browser "Behalten", bei "Der Computer wurde durch Windows geschützt" auf "Weitere Informationen" und "Trotzdem ausführen". Unter Linux die Datei vor dem ersten Start mit `chmod +x Luna3D-linux.x86_64` ausführbar machen.

Das Spiel braucht eine Grafikkarte mit Vulkan-Unterstützung, was jeder Gaming-PC der letzten Jahre mitbringt.

## Steuerung

| Taste | Gamepad | Wirkung |
| --- | --- | --- |
| WASD oder Pfeiltasten | linker Stick | krabbeln |
| Maus, Q und E | rechter Stick | Kamera drehen |
| linke Maustaste, Leertaste oder F | A oder X | strampeln bzw. mit der Rassel hauen (Windeln vertreiben, am Treppengitter rütteln) |
| Umschalttaste halten | Schultertaste | schleichen |
| Esc | Start | Pause |
| R | Back | Level neu starten |

Im Titelbild springen die Tasten 1 bis 4 direkt in ein Level.

## Regeln

Krabbelt Luna gegen einen Hocker, schiebt sie ihn. Stösst der Hocker an eine Tür, klettert Luna hinauf, drückt die viel zu hohe Klinke und die Tür geht auf. Das Treppengitter springt nach dreimaligem Strampeln davor auf, das Rütteln hören Mama und Papa aber und schauen in Lunas Richtung.

Der Bauch wird mit der Zeit leer, auf der Treppe schneller. Ein Fläschchen füllt ihn wieder auf. Ist er leer, weint Luna und verliert alle fünf Sekunden ein Herz. Ein Schnuller gibt ein Herz zurück.

Windeln jagen Luna und kosten bei Kontakt ein Herz, danach weichen sie kurz zurück. Strampeln trifft alle Windeln rundum bis 1,1 m, ein heller Ring am Boden zeigt die Reichweite. Getroffene Windeln fliegen zurück und sind kurz benommen. Die Rassel aus dem Bad nimmt Luna in die rechte Hand: Damit haut sie doppelt so stark und bis 1,5 m weit, und sie behält die Rassel in den folgenden Levels.

Mama und Papa sehen in einem gelben Kegel nach vorn, Wände, Türen und Möbel verdecken die Sicht. Steht Luna kurz darin, taucht ein Fragezeichen auf, bleibt sie drin, wird sie entdeckt. Ganz nah hören sie Luna auch, beim Schleichen erst aus kürzerer Entfernung. Entdeckt oder ohne Herzen beginnt das Level neu.

| Level | Raum | Was neu ist |
| --- | --- | --- |
| 1 | Das Kinderzimmer | Hocker und Tür, Fläschchen, erste Windel |
| 2 | Der lange Flur | Mama mit Sichtkegel, Rassel im Bad, Stinkewindel |
| 3 | Die grosse Treppe | Treppengitter, echte Treppe ins Untergeschoss, Papa im Gang |
| 4 | Das Wohnzimmer | Windelkönig mit drei Leben, Kuschelplatz zwischen Mama und Papa |

## Modelle

Luna, Mama, Papa, die Windeln und die Gegenstände sind mit [Meshy](https://www.meshy.ai) aus Textbeschreibungen erzeugt (Text zu 3D, Textur, bei den Figuren Rigging und Animation). Die Beschreibungen stehen in `tools/meshy_assets.py`, das Skript erzeugt die Modelle bei Bedarf neu (`python3 tools/meshy_assets.py luna mama ...`, braucht eine Meshy-Anmeldung und kostet Credits). Die fertigen Dateien liegen in `models/`.

Lunas Animation heisst bei Meshy "Crawl Backward" und wird rückwärts abgespielt, dann krabbelt sie vorwärts. Mama und Papa gehen mit der Laufanimation aus dem Rigging und sitzen im Wohnzimmer im Schneidersitz ("Sit Cross-legged on Floor"). Fehlt eine Modelldatei, baut das Spiel eine einfache Ersatzfigur aus Grundformen.

Wände, Böden, Türen, das Treppengitter und die Bauklötze entstehen im Code aus den Textkarten in `scripts/levels.gd`, dieselben Karten wie in der 2D-Version.

## Aufbau

| Datei | Inhalt |
| --- | --- |
| `scripts/main.gd` | Spielablauf, Eingabe, Regeln, Effekte |
| `scripts/level.gd` | baut ein Level aus der Textkarte (Boden, Treppe, Wände, Möbel, Figuren) |
| `scripts/luna.gd` | Luna: krabbeln, schleichen, strampeln, Hocker schieben |
| `scripts/parent_ai.gd` | Mama und Papa: Rundgang, Sichtkegel, Hören |
| `scripts/windel.gd` | Windeln: herumschweben, jagen, klatschen |
| `scripts/models.gd` | lädt die Meshy-Modelle und baut Ersatzfiguren |
| `scripts/hud.gd` | Anzeige, Einblendungen, Titel- und Schlussbild |

## Tests und Entwicklerhilfen

```bash
godot --headless --path . -s tests/test_game.gd
```

Das Skript spielt 14 Situationen in Echtzeit durch, mit Physik, aber ohne Fenster: Hocker an die Tür, Fläschchen, Windeln (auch von hinten), linke Maustaste, Rassel in der Hand, Mamas Blick, Schleichen, Gitter, Treppe, Hunger, Ausgang und Kuschelplatz.

Bildschirmfotos aus einer bestimmten Lage:

```bash
godot --path . -- --state=play --level=2 --tile=4,7 --yaw=-90 --pitch=-30 --press=move_forward --shot=bild.png
```

`--rattle` gibt Luna die Rassel in die Hand, `--kick` lässt sie kurz vor dem Bild strampeln.

`tests/inspect_model.gd` zeigt Aufbau, Skelett und Animationen einer Modelldatei.

## Exporte bauen

Mit den Export-Vorlagen von Godot 4.7.2:

```bash
mkdir -p build && godot --headless --path . --export-release "Windows Desktop" build/Luna3D.exe
```

```bash
godot --headless --path . --export-release "Linux" build/Luna3D.x86_64
```

## Mitwirkende

- [M0nkeynaut](https://github.com/M0nkeynaut)
- Claudet (Anthropic, [claude.ai](https://claude.ai))
