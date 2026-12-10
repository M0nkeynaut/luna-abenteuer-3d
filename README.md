# Lunas grosses Abenteuer 3D

Third-Person-Version von [Lunas grossem Abenteuer](https://github.com/M0nkeynaut/luna-abenteuer) für Godot 4. Mitten in der Nacht wacht Luna auf: Ihr Kuschelhund Luzie ist weg und ihre Schmusedecke auch. Sie krabbelt durch ein vierstöckiges Haus, vom Kinderzimmer im 2. Stock hinauf auf den Dachboden und hinunter in den dunklen Keller, bis sie mit Luzie und der Decke bei Mama und Papa auf dem Spielteppich im Wohnzimmer ankommt. Die Kamera folgt ihr von hinten, alles läuft in Echtzeit.

> **Dieses Projekt ist vibe-codet.** Der gesamte Code wurde von der KI Claudet (Anthropic) geschrieben. M0nkeynaut hat die Anforderungen formuliert, die Ergebnisse ausprobiert und über die nächsten Schritte entschieden.

## Herunterladen

| System | Datei |
| --- | --- |
| Windows 10/11, 64 Bit | [Luna3D.exe](https://github.com/M0nkeynaut/luna-abenteuer-3d/releases/latest/download/Luna3D.exe) |
| Linux, 64 Bit | [Luna3D-linux.x86_64](https://github.com/M0nkeynaut/luna-abenteuer-3d/releases/latest/download/Luna3D-linux.x86_64) |

Eine Installation ist nicht nötig, die Datei enthält das ganze Spiel.

## Voraussetzungen

**Windows:** Windows 10 oder 11 (64 Bit) und eine Grafikkarte mit Vulkan, was jeder Gaming-PC der letzten Jahre mitbringt. Beim ersten Start warnen Browser und SmartScreen, weil die Datei nicht signiert ist: im Browser "Behalten", bei "Der Computer wurde durch Windows geschützt" auf "Weitere Informationen" und "Trotzdem ausführen".

**Linux (Arch-basiert, z. B. CachyOS):** Grafiktreiber mit Vulkan (`vulkan-icd-loader` und der Treiber der Grafikkarte). Die Datei vor dem ersten Start mit `chmod +x Luna3D-linux.x86_64` ausführbar machen. Zum Weiterentwickeln: `sudo pacman -S godot` (Version 4.7) und im Projektordner `godot --path .`.

**Proxmox:** Nicht vorgesehen. Das Spiel braucht einen Bildschirm und eine Grafikkarte, ein LXC-Container oder eine VM ohne durchgereichte GPU taugt dafür nicht.

## Steuerung

| Taste | Gamepad | Wirkung |
| --- | --- | --- |
| WASD oder Pfeiltasten | linker Stick | krabbeln |
| Maus, Q und E | rechter Stick | Kamera drehen |
| linke Maustaste, Leertaste oder F | A oder X | strampeln bzw. mit der Rassel hauen (Gegner vertreiben, Treppengitter aufschlagen) |
| Umschalttaste halten | Schultertaste | schleichen |
| Esc | Start | Pause |
| R | Back | Level neu starten |

Im Titelbild springen die Tasten 1 bis 6 direkt in ein Stockwerk. Luna hat dann die Sachen der Stockwerke davor schon dabei.

## Das Haus

| Level | Stockwerk | Was passiert |
| --- | --- | --- |
| 1 | 2. Stock: Die Schlafzimmer | Start im Kinderzimmer, Hocker an die Tür schieben. Bad mit Rassel, Ankleidezimmer, Elternschlafzimmer. Mama räumt im Flur Wäsche weg. Gitter aufschlagen und die Treppe hoch. |
| 2 | 3. Stock: Das grosse Zimmer | Kartons, Truhe und die ersten Staubbälle. Wölkchen, ein grosser Bernhardiner-Plüsch, sucht ihr Halstuch. Schmale Treppe zum Dachboden. |
| 3 | Dachboden | Eng und dämmrig unter der Dachschräge, Mondlicht durchs Giebelfenster, Staubflusen in der Luft. Hier sitzt Luzie. Ohne sie geht es nicht zurück. |
| 4 | Treppenhaus: Die lange Treppe | Vier Treppen im Zickzack bis ins Erdgeschoss, vor jeder ein Gitter. |
| 5 | Erdgeschoss: Der dunkle Keller | Dunkler Keller mit flackernden Glühbirnen und Waschküche, Garage mit Auto, Gaming-Raum mit leuchtenden Bildschirmen. Papa läuft im Flur. Luni, ein grosser alter Plüsch-Labrador, hat seinen Ball verloren. Die Schmusedecke liegt in der Waschküche. |
| 6 | 1. Stock: Das Wohnzimmer | Küche mit Esszimmer, Klo, Wohnzimmer mit Spielteppich. Die Fernbedienung muss zurück auf den Couchtisch, dann wartet der Windelkönig und am Ende der Kuschelplatz zwischen Mama und Papa. |

## Regeln

**Bauch und Herzen:** Der Bauch wird mit der Zeit leer. Treppen kosten zusätzlich Kraft, hinauf mehr als hinunter. Ein Fläschchen füllt den Bauch wieder auf. Ist er leer, weint Luna und verliert alle fünf Sekunden ein Herz. Ein Schnuller gibt ein Herz zurück. Ohne Herzen schläft Luna ein und das Stockwerk beginnt von vorn.

**Türen und Gitter:** Türklinken hängen zu hoch. Schiebt Luna einen Hocker gegen die Tür, klettert sie hinauf und macht auf. Treppengitter springen nach drei Schlägen auf, mit der Rassel nach zwei. Den Lärm hören Mama und Papa und schauen in Lunas Richtung.

**Mama und Papa:** Sie sehen in einem gelben Kegel nach vorn. Wände, Türen und Möbel verdecken die Sicht. Steht Luna kurz darin, taucht ein Fragezeichen auf, bleibt sie drin, geht es zurück ins Bett. Ganz nah hören sie Luna auch, beim Schleichen erst aus kürzerer Entfernung.

**Wachhund:** Einmal pro Stockwerk taucht irgendwann zwischen 12 und 40 Sekunden ein Wachhund auf, an einem zufälligen Platz. Er erscheint nur dort, wo er mindestens doppelt so weit von Luna weg ist, wie er sehen kann (Sichtweite 4,5 m, also mindestens 9 m). Findet sich kein solcher Platz, versucht er es ein paar Sekunden später nochmal. Er liegt da und schwenkt den Kopf hin und her, sein Blick ist ein oranger Kegel. Sieht er Luna oder kommt sie ihm ganz nah, bellt er Alarm und Mama und Papa bringen Luna zurück ins Bett.

**Sprechblasen:** Was Luni, Wölkchen, Mama, Papa und der Wachhund sagen, steht in einer Sprechblase über ihnen. Ist die Figur gerade nicht im Bild, klebt die Blase am Bildrand in ihrer Richtung.

**Gegner:** Strampeln trifft alle Gegner rundum bis 1,1 m, ein heller Ring zeigt die Reichweite. Mit der Rassel in der Hand haut Luna doppelt so stark und bis 1,5 m weit.

| Gegner | Wo | Besonderheit |
| --- | --- | --- |
| Windel, Stinkewindel | Schlafzimmer, Treppenhaus, Wohnzimmer | schweben, die Stinkewindel hält zwei Treffer aus |
| Staubball | grosses Zimmer, Dachboden | rollt, zerfällt beim Treffer in zwei kleine Staubbällchen |
| dreckiger Strampler | Keller | hüpft, hält zwei Treffer aus |
| Stinkesocke | Keller | zappelt und ist flink |
| Windelkönig | Wohnzimmer | drei Leben, mit Rassel zwei |

**Sammelsachen und Aufgaben:**

| Wer oder was | Aufgabe | Belohnung |
| --- | --- | --- |
| Luzie (Dachboden) | finden, sie sitzt dann auf Lunas Rücken | ohne Luzie geht es nicht vom Dachboden herunter |
| Schmusedecke (Waschküche) | finden | ohne Decke geht es nicht in den 1. Stock |
| Wölkchen (3. Stock) | ihr rotes Halstuch zurückbringen | Leuchtstern: helleres Nachtlicht für Dachboden und Keller, ein Herz extra |
| Luni (Erdgeschoss) | seinen Ball aus der Garage holen | Luni läuft mit, die dreckigen Babykleider fliehen vor ihm |
| Fernbedienung (1. Stock) | auf den Couchtisch legen | erst dann zählt der Kuschelplatz |

Trägt Luna einen Gegenstand für eine Aufgabe, hält sie ihn in der linken Hand. Die aktuelle Aufgabe steht oben rechts.

## Modelle

Alle Figuren, Gegner, Möbel und Gegenstände sind mit [Meshy](https://www.meshy.ai) aus Textbeschreibungen erzeugt (Text zu 3D, Textur, bei Luna, Mama und Papa auch Rigging und Animation). Die Beschreibungen stehen in `tools/meshy_assets.py`. Das Skript erzeugt Modelle bei Bedarf neu (`python3 tools/meshy_assets.py luzie woelkchen ...`, braucht eine Meshy-Anmeldung und kostet Credits). Die fertigen Dateien liegen in `models/`.

Lunas Animation heisst bei Meshy "Crawl Backward" und wird rückwärts abgespielt, dann krabbelt sie vorwärts. Mama und Papa gehen mit der Laufanimation aus dem Rigging und sitzen im Wohnzimmer im Schneidersitz ("Sit Cross-legged on Floor"). Fehlt eine Modelldatei, baut das Spiel eine einfache Ersatzfigur aus Grundformen. Aus Grundformen sind ohnehin das Auto, der Esstisch, der Gaming-Tisch, das Klo, die Kleiderschränke, die Regale und die Bauklötze.

Wände, Böden, Treppen, Türen, Gitter und das Dach entstehen im Code aus den Textkarten in `scripts/levels.gd`. Jede Karte hat eine Höhenkarte, Treppenfelder verbinden die Höhen.

## Aufbau

| Datei | Inhalt |
| --- | --- |
| `scripts/levels.gd` | die sechs Stockwerke als Textkarten mit Legende, Texte und Aufgaben |
| `scripts/level.gd` | baut ein Stockwerk: Boden, Treppen, Wände, Dach, Licht, Möbel, Figuren |
| `scripts/main.gd` | Spielablauf, Eingabe, Regeln, Aufgaben, Effekte |
| `scripts/luna.gd` | Luna: krabbeln, schleichen, strampeln, Hocker schieben, Dinge tragen |
| `scripts/parent_ai.gd` | Mama und Papa: Rundgang, Sichtkegel, Hören |
| `scripts/windel.gd` | alle Gegner: Windeln, Staubbälle, Babykleider |
| `scripts/npc.gd` | Luni und Wölkchen: Aufgabe erzählen, danken, mitlaufen |
| `scripts/guard_dog.gd` | Wachhund: Kopf schwenken, Sichtkegel, Hören, Alarm |
| `scripts/models.gd` | lädt die Meshy-Modelle und baut Ersatzfiguren |
| `scripts/hud.gd` | Anzeige, Einblendungen, Titel- und Schlussbild |

## Tests und Entwicklerhilfen

```bash
godot --headless --path . -s tests/test_game.gd
```

Das Skript spielt 34 Situationen in Echtzeit durch, mit Physik, aber ohne Fenster. Darunter sind Hocker und Tür, Gegner und Rassel, Mamas Blick, Gitter, Treppen und Hunger, Luzie, die Schmusedecke, der Wachhund (Abstand beim Auftauchen in allen Stockwerken, Alarm), die Sprechblasen, die drei Aufgaben und der Kuschelplatz.

```bash
python3 tools/check_levels.py
```

Prüft die Karten: gleiche Zeilenlängen, bekannte Zeichen, alles erreichbar, und keine Kante, an der Luna ein Stockwerk tief fallen könnte.

Bildschirmfotos aus einer bestimmten Lage:

```bash
godot --path . -- --state=play --level=2 --tile=4,7 --yaw=-90 --pitch=-30 --press=move_forward --shot=bild.png
```

`--rattle` gibt Luna die Rassel in die Hand, `--kick` lässt sie kurz vor dem Bild strampeln, `--dog` lässt den Wachhund sofort auftauchen. `tests/inspect_model.gd` zeigt Aufbau, Skelett und Animationen einer Modelldatei.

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
