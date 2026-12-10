#!/usr/bin/env python3
"""Erzeugt die 3D-Modelle fuer Lunas Abenteuer 3D mit der Meshy-CLI (0.4.0).

Je Modell: Text-zu-3D-Vorschau, Textur (refine), bei Figuren Rigging und Animationen.
Fertige Dateien landen in models/<name>.glb, Meshy-Projektdaten in meshy_output/.

Jeder kostenpflichtige Auftrag traegt eine feste --operation-id. Laeuft das Skript ein
zweites Mal, liefert die CLI fuer bereits abgeschickte Auftraege das gespeicherte Ergebnis,
statt neu zu bezahlen. Schlaegt ein Schritt fehl, bricht die Kette dieses Modells ab.

Aufruf: python3 tools/meshy_assets.py [name ...]
"""
import json
import subprocess
import sys
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WS = str(ROOT)
PROJECT_ROOT = str(ROOT / "meshy_output")
RUNNER = ["npm", "exec", "--yes", "--package=meshy-cli@0.4.0", "--", "meshy"]
COMMON = ["--output-schema", "v1", "--format", "json", "--no-update-check"]
LOCK = threading.Lock()

CHAR = "stylized cute cartoon game character, soft rounded shapes, friendly, full body, clean simple materials"
PROP = "stylized cute cozy game prop, soft rounded shapes, clean simple materials, single object"

MODELS = [
    {"name": "luna", "poly": 20000, "pose": "a-pose", "height": 0.75,
     "prompt": "Toddler baby girl about one year old, short light brown hair with a small curl on top, rosy cheeks, "
               "big friendly eyes, pink pajama onesie with small white stars, standing in A-pose, " + CHAR,
     "anims": {"luna": 340, "luna_rueckwaerts": 549}},
    {"name": "mama", "poly": 20000, "pose": "a-pose", "height": 1.65,
     "prompt": "Young mother in cozy home clothes, teal long-sleeve top, dark comfortable trousers, slippers, "
               "long brown hair, warm smile, standing in A-pose, " + CHAR,
     "walk": "mama", "anims": {"mama_sitzend": 363}},
    {"name": "papa", "poly": 20000, "pose": "a-pose", "height": 1.8,
     "prompt": "Young father in cozy home clothes, blue t-shirt, dark jeans, socks, short brown hair, "
               "warm smile, standing in A-pose, " + CHAR,
     "walk": "papa", "anims": {"papa_sitzend": 363}},
    {"name": "windel", "poly": 8000,
     "prompt": "Funny floating monster made of a white baby diaper, big cartoon eyes, mischievous eyebrows, "
               "small grin, yellow tape tabs on both sides, light blue waistband, no legs, toy-like game enemy, " + PROP},
    {"name": "windelkoenig", "poly": 10000,
     "prompt": "Funny king monster made of a big white baby diaper wearing a golden crown with pink jewels, "
               "grumpy cartoon face, big eyes, yellow tape tabs, light blue waistband, no legs, toy-like game boss, " + PROP},
    {"name": "flaeschchen", "poly": 5000,
     "prompt": "Baby milk bottle filled with white milk, light blue screw ring, orange silicone teat, "
               "measuring marks, standing upright, " + PROP},
    {"name": "schnuller", "poly": 4000,
     "prompt": "Baby pacifier with mint green shield, pink ring handle and beige silicone teat, " + PROP},
    {"name": "rassel", "poly": 4000,
     "prompt": "Baby rattle toy, pink ball with white dots on a short yellow handle, " + PROP},
    {"name": "hocker", "poly": 5000,
     "prompt": "Small wooden step stool for children, round seat, three sturdy legs, warm natural wood, " + PROP},
    {"name": "gitterbett", "poly": 12000,
     "prompt": "Wooden baby crib with white vertical bars, light blue mattress and blanket with small pink hearts, "
               "small white pillow, " + PROP},
    {"name": "kommode", "poly": 8000,
     "prompt": "Low wide wooden chest of drawers, three drawers with round golden knobs, warm brown wood, " + PROP},
    {"name": "sofa", "poly": 10000,
     "prompt": "Cozy purple three-seat sofa with soft cushions and rounded armrests, " + PROP},
    # --- Erweiterung Haus (Keller, Bad, Elternschlafzimmer, Dachboden), Dezember 2026 ---
    {"name": "strampler", "poly": 8000,
     "prompt": "Funny grumpy monster made of a dirty crumpled baby onesie, food stains and mud spots, "
               "big cartoon eyes, angry eyebrows, sleeves like little arms, no legs, toy-like game enemy, " + PROP},
    {"name": "stinkesocke", "poly": 6000,
     "prompt": "Funny monster made of a dirty smelly striped baby sock, holes and stains, big cartoon eyes, "
               "cheeky grin, toy-like game enemy, " + PROP},
    {"name": "staubball", "poly": 6000,
     "prompt": "Grumpy fluffy grey dust bunny monster, round ball of dust and lint with a hair and fluff, "
               "big angry cartoon eyes, small fangs, toy-like game enemy, " + PROP},
    {"name": "elternbett", "poly": 10000,
     "prompt": "Wooden double bed with white duvet, two pillows and a light grey blanket, simple headboard, " + PROP},
    {"name": "badewanne", "poly": 8000,
     "prompt": "White bathtub with chrome tap, a yellow rubber duck on the rim, " + PROP},
    {"name": "waschmaschine", "poly": 8000,
     "prompt": "Front-loading white washing machine with round glass door and control knobs, " + PROP},
    {"name": "kartons", "poly": 6000,
     "prompt": "Stack of three old cardboard moving boxes, slightly dusty, one open, " + PROP},
    {"name": "truhe", "poly": 8000,
     "prompt": "Old wooden treasure chest with metal bands, closed lid, dusty attic storage, " + PROP},
    {"name": "kuechenzeile", "poly": 10000,
     "prompt": "Short kitchen counter with cabinets, sink and stove top, light wood fronts, " + PROP},
    # Lunas Kuscheltier: Plueschhund "Luzie", sieht aus wie ein kleiner Labrador
    {"name": "luzie", "poly": 8000,
     "prompt": "Small soft plush puppy toy for a baby that looks like a yellow labrador retriever, light golden fur, "
               "floppy ears, black button eyes and nose, sewn smile, little red collar with a heart-shaped tag, "
               "sitting, " + PROP},
    {"name": "schmusedecke", "poly": 6000,
     "prompt": "Small soft baby blanket, light blue fleece with little yellow stars and a satin border, "
               "loosely folded in a soft pile, " + PROP},
    # --- Figuren mit Aufgaben (NPCs) und ihre Sachen ---
    # Luni ist ein Stofftier (grosser, etwas aelterer Pluesch-Labrador), kein echter Hund.
    # Ein zuerst erzeugter echter Hund ("luni") liegt ungenutzt in meshy_output/unbenutzt.
    {"name": "luni_stofftier", "poly": 12000,
     "prompt": "Large old plush toy labrador retriever lying down, worn soft golden fabric, a few patched seams, "
               "black button eyes, stitched nose and smile, floppy ears, cozy and much loved stuffed animal, " + PROP},
    {"name": "woelkchen", "poly": 12000,
     "prompt": "Big fluffy plush toy Saint Bernard dog, white and brown fur, sitting upright, big soft paws, "
               "droopy friendly face, small wooden barrel on the collar, " + PROP},
    {"name": "fernbedienung", "poly": 4000,
     "prompt": "TV remote control, black body with colorful round buttons and a red power button, " + PROP},
    {"name": "couchtisch", "poly": 6000,
     "prompt": "Low wooden coffee table for a living room, rectangular top with rounded corners, short legs, " + PROP},
    {"name": "tennisball", "poly": 3000,
     "prompt": "Old slightly chewed yellow tennis ball dog toy, " + PROP},
    {"name": "halstuch", "poly": 4000,
     "prompt": "Red neckerchief bandana with white polka dots, softly folded triangle, " + PROP},
    {"name": "gluehbirne", "poly": 3000,
     "prompt": "Old bare light bulb hanging from a short cord with a small ceiling socket, warm glass, " + PROP},
    # --- Etappe 1: Garten (Dezember 2026) ---
    {"name": "eichhoernchen", "poly": 10000,
     "prompt": "Cute red squirrel sitting upright on its hind legs, big fluffy curled tail, tufted ears, "
               "big friendly eyes, small paws held in front of the chest, " + PROP},
    {"name": "haselnuss", "poly": 3000,
     "prompt": "Single hazelnut with light brown shell and pale cap at the top, " + PROP},
    {"name": "hummel", "poly": 6000,
     "prompt": "Funny chubby bumblebee monster, fuzzy yellow and black stripes, small translucent wings, "
               "big grumpy cartoon eyes, tiny stinger, toy-like game enemy, " + PROP},
    {"name": "gartenschlauch", "poly": 8000,
     "prompt": "Funny cheeky monster made of a coiled green garden hose, the brass nozzle is its head with big "
               "cartoon eyes and a mischievous grin, few water drops, toy-like game enemy, " + PROP},
    {"name": "rasensprenger", "poly": 5000,
     "prompt": "Small garden lawn sprinkler on a round base, rotating arm with two nozzles, green and yellow plastic, "
               + PROP},
    {"name": "maehroboter", "poly": 8000,
     "prompt": "Robotic lawn mower, low rounded body, white and green plastic shell, small wheels, "
               "little display with two friendly eyes on top, " + PROP},
    {"name": "baum", "poly": 12000,
     "prompt": "Small apple tree with thick trunk and round full green crown with a few red apples, "
               "stylized cartoon tree, " + PROP},
    {"name": "blumenbeet", "poly": 10000,
     "prompt": "Square raised garden flower bed with a low wooden border, colorful tulips and daisies, "
               "dark soil, " + PROP},
    # --- Etappe 2: Spielplatz, Gemuesebeet und Gartenhaeuschen (Dezember 2026) ---
    {"name": "frosch", "poly": 10000,
     "prompt": "Cute green plush toy frog sitting, big round eyes on top of the head, wide sewn smile, "
               "light green belly, soft fabric stuffed animal, " + PROP},
    {"name": "schaufel", "poly": 3000,
     "prompt": "Small red plastic toy sand shovel for children, short handle, " + PROP},
    {"name": "eimer", "poly": 4000,
     "prompt": "Small yellow plastic toy sand bucket with a blue handle, a little sand inside, " + PROP},
    {"name": "matschmonster", "poly": 6000,
     "prompt": "Funny small blob monster made of brown mud, dripping, big silly cartoon eyes, cheeky grin, "
               "toy-like game enemy, " + PROP},
    {"name": "schnecke", "poly": 8000,
     "prompt": "Cute friendly garden snail with a big swirly orange and yellow shell, soft green-grey body, "
               "two little eye stalks, gentle smile, " + PROP},
    {"name": "salat", "poly": 6000,
     "prompt": "Fresh green lettuce head with big crisp leaves, " + PROP},
    {"name": "ameise", "poly": 5000,
     "prompt": "Funny cheeky red ant monster, six thin legs, big cartoon eyes, small antennae, "
               "toy-like game enemy, " + PROP},
    {"name": "gemuesebeet", "poly": 10000,
     "prompt": "Square vegetable garden bed with a low wooden border, carrots, cabbages and small pumpkins "
               "growing in dark soil, " + PROP},
    {"name": "schubkarre", "poly": 8000,
     "prompt": "Old green garden wheelbarrow with one wheel and wooden handles, a bit of soil inside, " + PROP},
    {"name": "giesskanne", "poly": 5000,
     "prompt": "Old zinc metal watering can with a long spout and a round sprinkler head, " + PROP},
    # --- Etappe 3: Badezimmer und Gaming-Raum (Dezember 2026) ---
    {"name": "kapitaen_ente", "poly": 6000,
     "prompt": "Yellow rubber bath duck wearing a small navy blue captain hat with a golden anchor, orange beak, "
               "friendly eyes, " + PROP},
    {"name": "stoepsel", "poly": 3000,
     "prompt": "Round black rubber bathtub drain plug with a small silver ring and a short ball chain, " + PROP},
    {"name": "pluesch_controller", "poly": 8000,
     "prompt": "Cute plush toy shaped like a video game controller, soft dark grey fabric, colorful round button "
               "eyes, small smiling mouth, two little thumbsticks like ears, " + PROP},
    {"name": "batterie", "poly": 3000,
     "prompt": "Single AA battery, green and black label with a lightning symbol, silver ends, " + PROP},
    {"name": "saugroboter", "poly": 6000,
     "prompt": "Round robot vacuum cleaner, white and dark grey, small blue light on top, flat disc shape, " + PROP},
    {"name": "gaming_stuhl", "poly": 10000,
     "prompt": "Black and red gaming chair with high backrest, armrests and five-star wheel base, " + PROP},
    {"name": "waeschekorb", "poly": 6000,
     "prompt": "Woven wicker laundry basket with a few colorful towels and baby clothes peeking out, " + PROP},
    {"name": "shampoo", "poly": 5000,
     "prompt": "Group of three colorful shampoo and baby bath bottles, pastel pink, light blue and white, " + PROP},
    {"name": "handtuecher", "poly": 5000,
     "prompt": "Neat stack of three folded fluffy bath towels, white, light blue and pink, " + PROP},
    # --- Etappe 4: Teich und Haengematte (Dezember 2026) ---
    {"name": "quaki", "poly": 10000,
     "prompt": "Cute mother duck standing, brown speckled feathers, orange beak and feet, big friendly eyes, " + PROP},
    {"name": "gummientchen", "poly": 3000,
     "prompt": "Small classic yellow rubber duckling bath toy, orange beak, " + PROP},
    {"name": "muecke", "poly": 5000,
     "prompt": "Funny cartoon mosquito, thin legs, transparent wings, long pointy nose, big silly eyes, "
               "toy-like game enemy, " + PROP},
    {"name": "haengematte", "poly": 10000,
     "prompt": "Colorful striped fabric hammock on a curved wooden hammock stand, a soft pillow in it, " + PROP},
    {"name": "seerose", "poly": 4000,
     "prompt": "Round green water lily pad with one pink water lily flower, " + PROP},
    {"name": "schilf", "poly": 5000,
     "prompt": "Clump of green reeds and cattails growing together, " + PROP},
    {"name": "goldener_schnuller", "poly": 4000,
     "prompt": "Shiny golden baby pacifier with a small sparkling star on the shield, precious collectible, " + PROP},
]


def log(name, msg):
    with LOCK:
        print(f"[{name}] {msg}", flush=True)


def meshy(*args, timeout=1800):
    proc = subprocess.run(RUNNER + list(args) + COMMON, capture_output=True, text=True, timeout=timeout, cwd=WS)
    out = proc.stdout.strip()
    try:
        data = json.loads(out[out.index("{"):]) if "{" in out else {}
    except ValueError:
        data = {}
    if proc.returncode != 0 or not data.get("ok", False):
        err = data.get("error") or proc.stderr.strip()[-400:]
        raise RuntimeError(f"{' '.join(args[:2])} fehlgeschlagen (exit {proc.returncode}): {err}")
    return data["result"]


def wait(resource, task_id, project, stage):
    res = meshy(resource, "wait", task_id, "--timeout", "1500", "--project", project, "--stage", stage,
                "--workspace", WS)
    task = res.get("task") or res
    status = task.get("status")
    if status is not None and status != "SUCCEEDED":
        raise RuntimeError(f"{resource} {task_id} endete mit {status}")
    return task


def download(project, task_id, out, asset=None, model_format=None, stage="delivered"):
    args = ["download", "--task-json", f"{project}/task_{task_id}.json", "--output", out,
            "--project", project, "--stage", stage, "--workspace", WS, "--overwrite"]
    if asset:
        args += ["--asset", asset]
    if model_format:
        args += ["--model-format", model_format]
    return meshy(*args)


def credits(task):
    return task.get("consumed_credits", "unbekannt")


def run(spec):
    name = spec["name"]
    data = {"should_remesh": True, "topology": "triangle", "target_polycount": spec["poly"]}
    args = ["text-to-3d", "create", "--mode", "preview", "--prompt", spec["prompt"], "--target-formats", "glb",
            "--data", json.dumps(data), "--async", "--operation-id", f"{name}-preview"]
    if spec.get("pose"):
        args += ["--pose-mode", spec["pose"]]
    prev_id = meshy(*args)["submission"]["task_id"]
    log(name, f"Vorschau abgeschickt: {prev_id}")
    project_dir = ROOT / "meshy_output" / name
    if (project_dir / "metadata.json").exists():
        project = str(project_dir)
    else:
        project = meshy("project", "init", "--root", PROJECT_ROOT, "--name", name, "--task-id", prev_id,
                        "--task-type", "text-to-3d", "--workspace", WS)["project_dir"]
    task = wait("text-to-3d", prev_id, project, "preview")
    log(name, f"Vorschau fertig (Credits: {credits(task)})")
    ref_id = meshy("text-to-3d", "create", "--mode", "refine", "--preview-task-id", prev_id,
                   "--enable-pbr", "true", "--texture-resolution", "2k", "--target-formats", "glb",
                   "--async", "--project", project, "--stage", "refine", "--workspace", WS,
                   "--operation-id", f"{name}-refine")["submission"]["task_id"]
    task = wait("text-to-3d", ref_id, project, "refine")
    log(name, f"Textur fertig: {ref_id} (Credits: {credits(task)})")
    download(project, ref_id, f"{project}/vorschau.png", asset="thumbnail.primary", stage="preview")
    if not spec.get("height"):
        download(project, ref_id, str(ROOT / "models" / f"{name}.glb"), model_format="glb")
        log(name, f"fertig: models/{name}.glb")
        return
    rig_id = meshy("rigging", "create", "--input-task-id", ref_id, "--height-meters", str(spec["height"]),
                   "--async", "--project", project, "--stage", "rigging", "--workspace", WS,
                   "--operation-id", f"{name}-rig")["submission"]["task_id"]
    task = wait("rigging", rig_id, project, "rigging")
    log(name, f"Rigging fertig: {rig_id} (Credits: {credits(task)})")
    download(project, rig_id, f"{project}/rigged.glb", asset="result.rigged_character_glb_url", stage="rigging")
    if spec.get("walk"):
        download(project, rig_id, str(ROOT / "models" / f"{spec['walk']}.glb"),
                 asset="result.basic_animations.walking_glb_url", stage="rigging")
        log(name, f"fertig: models/{spec['walk']}.glb (gehen)")
    for out_name, action in spec.get("anims", {}).items():
        anim_id = meshy("animate", "create", "--rig-task-id", rig_id, "--action-id", str(action),
                        "--async", "--project", project, "--stage", f"anim-{out_name}", "--workspace", WS,
                        "--operation-id", f"{name}-anim-{action}")["submission"]["task_id"]
        task = wait("animate", anim_id, project, f"anim-{out_name}")
        download(project, anim_id, str(ROOT / "models" / f"{out_name}.glb"),
                 asset="result.animation_glb_url", stage="animation")
        log(name, f"fertig: models/{out_name}.glb (Aktion {action}, Credits: {credits(task)})")


def safe_run(spec):
    try:
        run(spec)
        return spec["name"], "ok"
    except Exception as exc:  # noqa: BLE001
        log(spec["name"], f"ABBRUCH: {exc}")
        return spec["name"], f"Fehler: {exc}"


if __name__ == "__main__":
    wanted = set(sys.argv[1:])
    specs = [m for m in MODELS if not wanted or m["name"] in wanted]
    (ROOT / "models").mkdir(exist_ok=True)
    with ThreadPoolExecutor(max_workers=6) as pool:
        results = list(pool.map(safe_run, specs))
    print("ZUSAMMENFASSUNG")
    for name, state in results:
        print(f"  {name}: {state}")
