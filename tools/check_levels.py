#!/usr/bin/env python3
"""Prueft die Karten in scripts/levels.gd: Masse, Zeichen, Erreichbarkeit und Hoehenspruenge.

Aufruf: python3 tools/check_levels.py
"""
import re
import sys
from collections import deque
from pathlib import Path

SRC = Path(__file__).resolve().parent.parent / "scripts" / "levels.gd"
KNOWN = set("#.~:;_DdEGTXZibeaAcozvjnkrmqt12LHMPFSRUYwWK3456BNQV*,=hyfpOC78sxluJI@09+&$^%!-/<>()|?`'[]{}")
BLOCKING = set("#EbeaocvzjnkrmqtV12Bhyfl&$^>[]{}")  # Waende und Moebel; Tueren/Gitter gelten als passierbar
ITEMS = set("FSRUYwWK3456HMPQN*C78pOI@0J9+)|(?`'")


def blocks(text):
    """Liest map/heights/raise je Level grob aus dem GDScript-Text."""
    levels = []
    for part in re.split(r'\n\t\{\n', text)[1:]:
        lv = {}
        m = re.search(r'"name": "([^"]+)"', part)
        lv["name"] = m.group(1)
        for key in ("map", "heights"):
            mm = re.search(r'"%s": \[\n(.*?)\n\t\t\]' % key, part, re.S)
            lv[key] = re.findall(r'"([^"]*)"', mm.group(1)) if mm else None
        mm = re.search(r'"raise": (\[\[.*?\]\])', part)
        lv["raise"] = eval(mm.group(1)) if mm else []
        mm = re.search(r'"needs": \[([^\]]*)\]', part)
        lv["needs"] = re.findall(r'"(\w)"', mm.group(1)) if mm else []
        levels.append(lv)
    return levels


def heights(lv):
    rows, cols = len(lv["map"]), len(lv["map"][0])
    h = [[0] * cols for _ in range(rows)]
    if lv["heights"]:
        for y in range(rows):
            for x in range(cols):
                h[y][x] = int(lv["heights"][y][x])
    for x0, y0, x1, y1, d in lv["raise"]:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                h[y][x] = d
    return h


def check(lv):
    errs = []
    m = lv["map"]
    rows, cols = len(m), len(m[0])
    for y, line in enumerate(m):
        if len(line) != cols:
            errs.append(f"Zeile {y} hat {len(line)} statt {cols} Zeichen")
        for ch in line:
            if ch not in KNOWN:
                errs.append(f"unbekanntes Zeichen {ch!r} in Zeile {y}")
    if lv["heights"] and (len(lv["heights"]) != rows or any(len(r) != cols for r in lv["heights"])):
        errs.append("Hoehenkarte hat andere Masse als die Karte")
    if errs:
        return errs
    h = heights(lv)
    cells = {(x, y): m[y][x] for y in range(rows) for x in range(cols)}
    start = next(c for c, ch in cells.items() if ch == "L")
    seen, q = {start}, deque([start])
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if n in cells and n not in seen and cells[n] not in BLOCKING:
                # Hoehenwechsel nur ueber Treppen- und Rutschenfelder
                a, b = cells[(x, y)], cells[n]
                if a not in "Tu" and b not in "Tu" and h[y][x] != h[n[1]][n[0]]:
                    errs.append(f"Kante: {(x, y)} Hoehe {h[y][x]} neben {n} Hoehe {h[n[1]][n[0]]}")
                    continue
                seen.add(n)
                q.append(n)
    for c, ch in cells.items():
        if ch in ITEMS | set("XZG") and c not in seen:
            errs.append(f"{ch} bei {c} nicht erreichbar")
    if not any(ch in "XZ" for ch in cells.values()):
        errs.append("kein Ausgang und kein Ziel")
    # Treppen: jede senkrechte T-Reihe braucht flache Felder oben und unten mit verschiedener Hoehe
    for x in range(cols):
        y = 0
        while y < rows:
            if m[y][x] in "Tu":
                ch = m[y][x]
                y0 = y
                while y < rows and m[y][x] == ch:
                    y += 1
                top, bot = h[y0 - 1][x], h[y][x]
                if top == bot:
                    errs.append(f"Treppe Spalte {x} Zeilen {y0}-{y - 1}: oben und unten gleich hoch")
            y += 1
    return errs


def main():
    levels = blocks(SRC.read_text(encoding="utf-8"))
    bad = 0
    for i, lv in enumerate(levels, 1):
        errs = check(lv)
        print(f"Level {i} {lv['name']}: {'ok' if not errs else 'FEHLER'} ({len(lv['map'][0])}x{len(lv['map'])})")
        for e in errs:
            print("   ", e)
        bad += len(errs)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
