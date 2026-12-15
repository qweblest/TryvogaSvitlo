"""Rebuild the simplified, projected Ukraine map from the HDX COD-AB GeoJSON ZIP."""

import json
import sys
import zipfile
from collections import defaultdict
from pathlib import Path

import numpy as np
import shapely as s
from shapely.geometry import shape

ui = Path(__file__).resolve().parents[1] / "kde/contents/ui"
with zipfile.ZipFile(sys.argv[1]) as src:
    features = json.loads(src.read("ukr_admin2.geojson"))["features"]
regions = json.JSONDecoder().raw_decode(
    (ui / "Regions.js").read_text(encoding="utf-8").split("var districts = ")[1]
)[0]
items = defaultdict(list)


def project(x, y):
    # Albers, standard parallels 46 and 51, central meridian 31E
    n = (np.sin(np.deg2rad(46)) + np.sin(np.deg2rad(51))) / 2
    c = np.cos(np.deg2rad(46)) ** 2 + 2 * n * np.sin(np.deg2rad(46))
    r = 6371 * np.sqrt(c - 2 * n * np.sin(np.deg2rad(y))) / n
    th = n * np.deg2rad(x - 31)
    return r * np.sin(th), r * np.cos(th)


def names(props):
    ob = props["adm1_name1"]
    reg = {
        "Київ": "м. Київ",
        "Севастополь": "Севастополь",
        "Автономна Республіка Крим": "АР Крим",
    }.get(ob, ob + " область")
    d = props["adm2_name1"] + " район" if regions[reg] else ""
    if d.startswith("Чорнобильська"):
        d = "Чорнобильська зона відчуження"
    else:
        assert not d or d in regions[reg], (reg, d)
    return reg, d


for f in features:
    k = names(f["properties"])
    g = s.transform(shape(f["geometry"]), project, interleaved=False)
    if not g.is_valid:
        g = s.make_valid(g)
    items[k].append(g)
shapes = [s.union_all(parts) for parts in items.values()]
print("coverage", s.coverage_is_valid(shapes), s.total_bounds(shapes), flush=True)
xmin, ymin, xmax, ymax = s.total_bounds(shapes)
K = 1280 / (xmax - xmin)
H = round((ymax - ymin) * K)


def xy(x, y):
    return [round((x - xmin) * K), round((y - ymin) * K)]


def rings(g):
    g = s.orient_polygons(g)

    def poly():
        for p in s.get_parts(g):
            if p.geom_type != "Polygon" or p.area < 4:
                continue
            for line in [p.exterior, *p.interiors]:
                points = s.get_coordinates(line)
                coords = np.round((points[:-1, :] - [xmin, ymin]) * K).astype(int)
                if len(coords) < 3:
                    continue
                yield coords.flatten().tolist()

    return list(poly())


shapes = s.coverage_simplify(shapes, 2.15)
parts = []
byregion = defaultdict(list)
for (reg, d), g in zip(items, shapes):
    byregion[reg].append(g)
    parts.append([reg, d, rings(g)])
    assert parts[-1][-1]
bounds = []
for k, v in byregion.items():
    geom = s.union_all(v)
    bounds.append([k, rings(geom)])
print(len(parts), len(bounds), H)
locations = [
    ("Луцьк", 25.32, 50.75),
    ("Рівне", 26.25, 50.62),
    ("Львів", 24.03, 49.84),
    ("Ужгород", 22.3, 48.62),
    ("Ів.-Франківськ", 24.71, 48.92),
    ("Тернопіль", 25.59, 49.55),
    ("Чернівці", 25.94, 48.29),
    ("Хмельницький", 26.99, 49.42),
    ("Вінниця", 28.47, 49.23),
    ("Житомир", 28.66, 50.25),
    ("Київ", 30.52, 50.45),
    ("Чернігів", 31.29, 51.5),
    ("Суми", 34.8, 50.91),
    ("Полтава", 34.55, 49.59),
    ("Черкаси", 32.06, 49.44),
    ("Харків", 36.23, 49.99),
    ("Кропивницький", 32.26, 48.51),
    ("Дніпро", 35.05, 48.47),
    ("Запоріжжя", 35.14, 47.84),
    ("Донецьк", 37.8, 48.02),
    ("Луганськ", 39.31, 48.57),
    ("Одеса", 30.73, 46.48),
    ("Миколаїв", 31.99, 46.98),
    ("Херсон", 32.62, 46.63),
    ("Сімферополь", 34.10, 44.95),
    ("Севастополь", 33.52, 44.61),
]
labels = [[name, *xy(*project(x, y))] for name, x, y in locations]
out = ui / "Geometry.js"
with out.open("w", encoding="utf-8") as dest:
    dest.write(
        ".pragma library\n\n// Simplified and projected from Kartographia / OCHA Ukraine COD-AB, CC BY 3.0 IGO. See MAP-LICENSE.txt.\n"
    )
    for key, obj in [
        ("width", 1280),
        ("height", H),
        ("districts", parts),
        ("outlines", bounds),
        ("labels", labels),
    ]:
        dest.write(
            "var "
            + key
            + " = "
            + json.dumps(obj, ensure_ascii=False, separators=(",", ":")).replace(']],["', ']],\n["')
            + "\n"
        )
print(out.stat().st_size)
