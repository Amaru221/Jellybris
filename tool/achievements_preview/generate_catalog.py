"""Generates catalog.js for the local achievements visual preview from the
Dart catalogue source. Run from the repository root:
    python tool/achievements_preview/generate_catalog.py
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "lib" / "data" / "achievements_catalog.dart"
OUT = Path(__file__).resolve().parent / "catalog.js"

CATEGORY_LABELS = {
    "streaks": "Rachas y constancia",
    "volume": "Volumen y libros terminados",
    "pagesTime": "Páginas y tiempo acumulado",
    "schedule": "Horarios y ritmos",
    "speed": "Velocidad y maratones",
    "exploration": "Exploración, géneros y formatos",
    "organization": "Hábitos de librería y organización",
    "events": "Eventos, resiliencia y secretos",
    "tools": "Herramientas de lectura",
}
RARITIES = {
    "_c": ("common", "Común", "circle"),
    "_u": ("uncommon", "Poco común", "bevel"),
    "_r": ("rare", "Raro", "octagon"),
    "_e": ("epic", "Épico", "shield"),
    "_l": ("legendary", "Legendario", "laurel"),
}
BADGE_VARS = {
    "badgeStreak": "assets/badges/streak-ribbon-flame.webp",
    "badgeTime": "assets/badges/time-hourglass-books.webp",
    "badgeVolume": "assets/badges/volume-stack-magnifier.webp",
    "badgeLaurel": "assets/badges/events-laurel-seal.webp",
    "badgePhoenix": "assets/badges/events-phoenix-book.webp",
    "badgeOwl": "assets/badges/schedule-owl-moon.webp",
    "badgeWings": "assets/badges/speed-winged-book.webp",
    "badgeWorld": "assets/badges/explore-world-map.webp",
    "badgeFormats": "assets/badges/explore-formats.webp",
    "badgeHeadphones": "assets/badges/explore-headphones.webp",
    "badgeComic": "assets/badges/explore-comic.webp",
    "badgeNotes": "assets/badges/habits-check-quill.webp",
    "badgeShield": "assets/badges/habits-bookmark-shield.webp",
    "badgeCompletista": "assets/badges/completista.webp",
    "badgeCritico": "assets/badges/critico-bolsillo.webp",
    "badgeNotas": "assets/badges/notas-creadas.webp",
    "badgeDiccionario": "assets/badges/diccionario-buscas.webp",
    "badgeWikipedia": "assets/badges/wikipedia-buscas.webp",
    "badgeTts": "assets/badges/tts-uso.webp",
    "badgeArchivero": "assets/badges/archivero.webp",
    "badgeAniversario": "assets/badges/aniversario.webp",
    "badgeCazador": "assets/badges/cazador-pendientes.webp",
    "badgeReencuentro": "assets/badges/reencuentro.webp",
    "badgeLadrillo": "assets/badges/ladrillo-domado.webp",
    "badgeMonstruo": "assets/badges/monstruo-tinta.webp",
    "badgeBocado": "assets/badges/bocado-rapido.webp",
}


def eval_num(expr: str) -> int:
    env = {"__builtins__": {}}
    return int(eval(expr, env, {}))


def value_of(block: str, key: str) -> str:
    m = re.search(rf"\b{key}:\s*('(?:[^'\\]|\\.)*'|[^,]+)", block)
    if not m:
        raise ValueError(f"missing {key} in {block[:80]}")
    return m.group(1).strip()


def unquote(s: str) -> str:
    s = s.strip()
    if s.startswith("'") and s.endswith("'"):
        return s[1:-1].replace("\\'", "'")
    return s


def parse_list(block: str, key: str) -> list[str]:
    m = re.search(rf"\b{key}:\s*\[([^\]]*)\]", block)
    if not m:
        raise ValueError(f"missing list {key}")
    return [x.strip() for x in m.group(1).split(",") if x.strip()]


def main() -> None:
    text = SRC.read_text(encoding="utf-8")
    items = []
    pattern = re.compile(r"^\s*_(one|phased)\((.*)\),\s*$", re.M)
    for kind, block in pattern.findall(text):
        def get(key: str) -> str:
            # match `key: '...'` or `key: identifier` until comma/newline
            m = re.search(rf"\b{key}:\s*('(?:[^'\\]|\\.)*'|[^,\n}}]+)", block)
            if not m:
                raise ValueError(f"missing {key} in {block[:100]}")
            return m.group(1).strip()

        def clean(val: str) -> str:
            val = val.strip()
            if val.startswith("'") and val.endswith("'"):
                return val[1:-1].replace("\\'", "'")
            return val

        id_ = clean(get("id"))
        title = clean(get("title"))
        description = clean(get("description"))
        category = clean(get("category")).split(".")[-1]
        icon_var = clean(get("icon"))
        icon = BADGE_VARS.get(icon_var, "")
        metric = clean(get("metric"))
        if kind == "one":
            target = eval_num(clean(get("target")))
            r = RARITIES[clean(get("rarity"))]
            phases = [{"target": target, "rarity": r[0], "rarityLabel": r[1], "frameVariant": r[2]}]
        else:
            targets = [eval_num(x) for x in parse_list(block, "targets")]
            rar_list = parse_list(block, "rarities")
            phases = []
            for i, t in enumerate(targets):
                r = RARITIES[rar_list[min(i, len(rar_list) - 1)]]
                phases.append({
                    "target": t,
                    "rarity": r[0],
                    "rarityLabel": r[1],
                    "frameVariant": r[2],
                })
        last = phases[-1]
        items.append({
            "id": id_,
            "title": title,
            "description": description,
            "category": category,
            "categoryLabel": CATEGORY_LABELS.get(category, category),
            "icon": ("../../" + icon) if icon else "",
            "rawIcon": icon,
            "metricKey": metric,
            "rarity": last["rarity"],
            "rarityLabel": last["rarityLabel"],
            "frameVariant": last["frameVariant"],
            "phases": phases,
        })
    OUT.write_text(
        "window.ACHIEVEMENTS = " + json.dumps(items, ensure_ascii=False, indent=2) + ";\n",
        encoding="utf-8",
    )
    print(f"Wrote {OUT} ({len(items)} achievements)")


if __name__ == "__main__":
    main()
