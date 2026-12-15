#!/usr/bin/env python3
"""Coordinate systems for a new story, chosen by the countries it is about.

newstory asks for the countries, sets the first code as the CRS of the QGIS
project and lists all of them in README.md and AGENTS.md. The national systems
keep areas almost true inside their country; 3035, 5070 and 8857 are strictly
equal-area. Codes typed by hand that are not in templates/crs.json are looked up
with projinfo.

  dav_story_crs.py list at            countries for fzf, this one first
  dav_story_crs.py pick at de 31287   code, name, equal-area flag; project CRS first
  dav_story_crs.py qgs FILE 31287     set the project CRS of a .qgs file
  dav_story_crs.py refresh            rebuild templates/crs.json with projinfo
"""

import html
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


DATA = Path(__file__).resolve().parent / "templates/crs.json"
EUROPE = 3035
WORLD = 8857
EQUAL_AREA = {3035, 5070, 8857}

# Code, name, EPSG codes. The first is the project CRS when the story is about
# this country alone; European countries also get 3035.
COUNTRIES = [
    ("at", "Österreich", [31287, 25833]),
    ("de", "Deutschland", [25832, 25833]),
    ("ch", "Schweiz", [2056]),
    ("it", "Italien", [32632, 32633]),
    ("fr", "Frankreich", [2154]),
    ("es", "Spanien", [25830]),
    ("pt", "Portugal", [3763]),
    ("nl", "Niederlande", [28992]),
    ("be", "Belgien", [3812]),
    ("lu", "Luxemburg", [2169]),
    ("dk", "Dänemark", [25832]),
    ("se", "Schweden", [3006]),
    ("no", "Norwegen", [25833]),
    ("fi", "Finnland", [3067]),
    ("ee", "Estland", [3301]),
    ("lv", "Lettland", [3059]),
    ("lt", "Litauen", [3346]),
    ("pl", "Polen", [2180]),
    ("cz", "Tschechien", [5514]),
    ("sk", "Slowakei", [5514]),
    ("hu", "Ungarn", [23700]),
    ("si", "Slowenien", [3794]),
    ("hr", "Kroatien", [3765]),
    ("ba", "Bosnien und Herzegowina", [32633]),
    ("rs", "Serbien", [32634]),
    ("ro", "Rumänien", [3844]),
    ("bg", "Bulgarien", [7801]),
    ("gr", "Griechenland", [2100]),
    ("gb", "Großbritannien", [27700]),
    ("ie", "Irland", [2157]),
    ("ua", "Ukraine", [32636, 32635]),
    ("tr", "Türkei", [32636]),
    ("il", "Israel und Palästina", [2039, 32636]),
    ("us", "USA", [5070]),
    ("eu", "Europa", [EUROPE]),
    ("welt", "Welt", [WORLD]),
]
OUTSIDE_EUROPE = {"il", "us", "welt"}


def projinfo(code):
    # Raycast's PATH has no Homebrew
    path = os.environ.get("PATH", "") + ":/opt/homebrew/bin:/usr/local/bin"
    program = shutil.which("projinfo", path=path)
    if not program:
        return None
    wkt = subprocess.run([program, "-q", "-o", "WKT2:2019", "--single-line", f"EPSG:{code}"],
                         capture_output=True, text=True).stdout.strip()
    name = re.match(r'[A-Z]+\["([^"]+)"', wkt)
    return {"name": name.group(1), "wkt": wkt} if name else None


def lookup(code):
    known = json.loads(DATA.read_text(encoding="utf-8"))
    crs = known.get(str(code)) or projinfo(code)
    if not crs:
        sys.exit(f"EPSG:{code} ist nicht in {DATA.name} und projinfo kennt es nicht.")
    return crs


def pick(choices):
    countries = {code: epsg for code, _, epsg in COUNTRIES}
    unknown = [c for c in choices if c not in countries and not c.isdigit()]
    if unknown:
        sys.exit(f"Unbekanntes Land: {' '.join(unknown)}. Bekannt sind {' '.join(countries)}, "
                 "sonst einen EPSG-Code angeben.")
    picked = [c for c in choices if c in countries]
    codes = [int(c) for c in choices if c.isdigit()]
    if len(picked) == 1:
        codes += countries[picked[0]]
    elif picked:
        codes.append(WORLD if any(c in OUTSIDE_EUROPE for c in picked) else EUROPE)
        codes += [countries[c][0] for c in picked]
    if any(c not in OUTSIDE_EUROPE for c in picked):
        codes.append(EUROPE)
    return list(dict.fromkeys(codes))


def set_qgis_crs(path, code):
    crs = lookup(code)
    values = {
        "wkt": html.escape(crs["wkt"], quote=False), "proj4": "", "srsid": "0",
        "srid": str(code), "authid": f"EPSG:{code}",
        "description": html.escape(crs["name"], quote=False),
        "projectionacronym": "", "ellipsoidacronym": "",
        "geographicflag": "true" if crs["wkt"].startswith("GEOGCRS") else "false",
    }

    # QGIS fills in proj4, srsid and the acronyms from the WKT when it opens the project
    def fill(block):
        text = block.group(0)
        for tag, value in values.items():
            text = re.sub(f"<{tag}>.*?</{tag}>", lambda _: f"<{tag}>{value}</{tag}>", text,
                          count=1, flags=re.S)
        return text

    text = Path(path).read_text(encoding="utf-8")
    # The project CRS and the annotation layer, which follows it
    for section in ("projectCrs", "srs"):
        text = re.sub(f"<{section}>.*?</{section}>", fill, text, count=1, flags=re.S)
    Path(path).write_text(text, encoding="utf-8")


def main(args):
    command = args[0] if args else ""
    rest = [a for arg in args[1:] for a in re.split(r"[\s,]+", arg.lower()) if a]
    if command == "list":
        first = rest[0] if rest else ""
        for code, name, _ in sorted(COUNTRIES, key=lambda c: c[0] != first):
            print(f"{code}\t{name:<26}{' · '.join(map(str, pick([code])))}")
    elif command == "pick":
        for code in pick(rest):
            print(f"{code}\t{lookup(code)['name']}\t{'1' if code in EQUAL_AREA else ''}")
    elif command == "qgs" and len(args) == 3:
        set_qgis_crs(args[1], int(args[2]))
    elif command == "refresh":
        codes = sorted({c for _, _, epsg in COUNTRIES for c in epsg})
        known = {str(c): projinfo(c) for c in codes}
        missing = [c for c, crs in known.items() if not crs]
        if missing:
            sys.exit(f"projinfo fehlt oder kennt nicht: {' '.join(missing)}")
        DATA.write_text(json.dumps(known, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
