"""Refresh city names locally from suprun/katottg.json, katottg_minimal.json."""
import json
import sys
from pathlib import Path

# Region names in KATOTTG order. Leave out regions with no verified feed.
ZONES = {
    "Київ": "kyiv", "Вінницька": "vinnytsia", "Волинська": "volyn",
    "Дніпропетровська": "dnipro", "Житомирська": "zhytomyr",
    "Закарпатська": "zakarpattia", "Запорізька": "zaporizhzhia",
    "Івано-Франківська": "ivano-frankivsk", "Київська": "kyiv-region",
    "Кіровоградська": "kirovohrad", "Львівська": "lviv",
    "Миколаївська": "mykolaiv", "Одеська": "odesa", "Полтавська": "poltava",
    "Рівненська": "rivne", "Сумська": "sumy", "Тернопільська": "ternopil",
    "Харківська": "kharkiv", "Хмельницька": "khmelnytskyi",
    "Черкаська": "cherkasy", "Чернівецька": "chernivtsi", "Чернігівська": "chernihiv"
}
alphabet = "абвгґдеєжзиіїйклмнопрстуфхцчшщьюя"


def generate(source):
    data = json.loads(source.read_text(encoding="utf-8"))
    units = data["admin_units"]
    regions = {u["n"]: u["i"] for u in units if u["l"] == 1}
    rows = {}
    for name, slug in ZONES.items():
        names = {u["n"] for u in units if u["c"] == "M" and u.get("1") == regions[name]}
        if slug == "kyiv":
            names = {"Київ"}
        if not names:
            raise ValueError(name)
        rows[slug] = {
            "name": "м. Київ" if slug == "kyiv" else name + " область",
            "cities": sorted(names, key=lambda n: [alphabet.find(c) for c in n.lower()])
        }
    path = Path(__file__).resolve().parents[1] / "kde/contents/ui/PowerPlaces.js"
    header = "// KATOTTG %s, suprun/katottg.json (MIT). See POWER-LICENSES.txt.\n" % data["valid_on"]
    path.write_text(".pragma library\n\n" + header + "var zones = " +
                    json.dumps(rows, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
    print(len(rows), "regions,", sum(len(row["cities"]) for row in rows.values()), "city names")


if __name__ == "__main__":
    generate(Path(sys.argv[1]))
