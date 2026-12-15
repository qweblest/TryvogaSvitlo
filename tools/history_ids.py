"""Regenerate only the public identifiers from the official map's region catalogue."""

import json
import sys
from pathlib import Path

ui = Path(__file__).resolve().parents[1] / "kde/contents/ui"
aliases = {
    "Володимир-Волинський район": "Володимирський район",
    "Новомосковський район": "Самарівський район",
    "Новоград-Волинський район": "Звягельський район",
    "Сєвєродонецький район": "Сіверськодонецький район",
    "Червоноградський район": "Шептицький район",
    "Красноградський район": "Берестинський район",
    "Автономна Республіка Крим": "АР Крим",
}
catalog = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
districts = json.JSONDecoder().raw_decode(
    (ui / "Regions.js").read_text(encoding="utf-8").split("var districts = ")[1]
)[0]
allowed = set(districts) | {d for ds in districts.values() for d in ds}
ids = {}
for feature in catalog["features"]:
    p = feature["properties"]
    name = p["name"].replace("’", "'")
    name = aliases.get(name, name)
    if int(p["rank"]) in (1, 2) and name in allowed:
        if name in ids or not str(p["regionId"]).isdigit():
            raise ValueError(name)
        ids[name] = str(p["regionId"])
if len(ids) < 148 or len(set(ids.values())) != len(ids):
    raise ValueError("Check the name mapping before updating")
(ui / "HistoryIds.js").write_text(
    ".pragma library\n\n// Region IDs from map.ukrainealarm.com, matched by name.\nvar ids = "
    + json.dumps(ids, ensure_ascii=False, indent=4, sort_keys=True)
    + "\n",
    encoding="utf-8",
)
print(len(ids), "IDs. Unavailable:", sorted(allowed - set(ids)))
