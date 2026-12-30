#!/usr/bin/env python3
"""Convierte las figuras del cuerpo a un archivo liviano para la app (assets/data/body.json).

Los dibujos son de Ryan Graves (CC BY 4.0), en la versión simplificada de la librería
muscle_mapper 2.0.0. La app los muestra con su crédito en Ajustes › Créditos.

    dart pub unpack muscle_mapper --no-resolve
    python3 tool/body_map.py muscle_mapper-2.0.0

Cambios respecto del original: solo se conservan la silueta, el peinado y las zonas de
los músculos; las coordenadas se redondean a media unidad y se guardan relativas al punto
anterior. La figura neutra es la masculina con el ancho de cada altura a medio camino de la
femenina, y sin peinado.
"""
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

NS = "{http://www.w3.org/2000/svg}"
OUT = Path(__file__).resolve().parent.parent / "assets/data/body.json"
SCALE = 2  # Enteros en medias unidades.


def curves(d):
    """Ruta SVG (M, C, Q, V, Z absolutas) → subrutas [(x, y), [(x1, y1, x2, y2, x, y), …]]."""
    out = []
    tokens = re.findall(r"[MCQVZ]|-?\d+(?:\.\d+)?", d)
    i, cmd, at = 0, None, (0.0, 0.0)
    while i < len(tokens):
        if tokens[i].isalpha():
            cmd = tokens[i]
            i += 1
            if cmd == "Z":
                continue
        def take(n):
            nonlocal i
            values = [float(t) for t in tokens[i:i + n]]
            i += n
            return values
        if cmd == "M":
            at = tuple(take(2))
            out.append((at, []))
        elif cmd == "C":
            x1, y1, x2, y2, x, y = take(6)
            out[-1][1].append((x1, y1, x2, y2, x, y))
            at = (x, y)
        elif cmd == "Q":
            qx, qy, x, y = take(4)
            x0, y0 = at
            out[-1][1].append((x0 + 2 / 3 * (qx - x0), y0 + 2 / 3 * (qy - y0), x + 2 / 3 * (qx - x), y + 2 / 3 * (qy - y), x, y))
            at = (x, y)
        elif cmd == "V":
            (y,) = take(1)
            x0, y0 = at
            out[-1][1].append((x0, y0, x0, y, x0, y))
            at = (x0, y)
    return out


def mapped(paths, f):
    return [(f(*start), [f(*c[0:2]) + f(*c[2:4]) + f(*c[4:6]) for c in cs]) for start, cs in paths]


def packed(paths):
    """Cada subruta: x, y y seis números por curva, relativos al punto anterior."""
    out = []
    for (x, y), cs in paths:
        cx, cy = round(x * SCALE), round(y * SCALE)
        row = [cx, cy]
        for c in cs:
            p = [round(v * SCALE) for v in c]
            step = [p[0] - cx, p[1] - cy, p[2] - cx, p[3] - cy, p[4] - cx, p[5] - cy]
            if any(step):
                row += step
            cx, cy = p[4], p[5]
        out.append(row)
    return out


def load(path):
    root = ET.parse(path).getroot()
    groups = {g.get("id"): [p for p in g.findall(NS + "path")] for g in root.iter(NS + "g") if g.get("id")}
    body = groups.pop("body")
    # La silueta es el trazo más grueso; el peinado, los trazos de 2 y 3.
    widths = [(float(p.get("stroke-width", 0)), p.get("d")) for p in body]
    outline = max(widths)[1]
    hair = [d for w, d in widths if 2 <= w <= 3]
    return {
        "outline": curves(outline),
        "hair": [c for d in hair for c in curves(d)],
        "muscles": {k: curves("".join(p.get("d") for p in v)) for k, v in groups.items()},
    }


def bounds(paths):
    xs = [v for (x, _), cs in paths for v in [x] + [c[4] for c in cs]]
    ys = [v for (_, y), cs in paths for v in [y] + [c[5] for c in cs]]
    return min(xs), min(ys), max(xs), max(ys)


def shift(view, dx, dy):
    move = lambda x, y: (x + dx, y + dy)
    return {
        "outline": mapped(view["outline"], move),
        "hair": mapped(view["hair"], move),
        "muscles": {k: mapped(v, move) for k, v in view["muscles"].items()},
    }


def widths(view, levels, arms):
    """Hasta dónde llega el tronco con las piernas (o los brazos) en cada altura."""
    parts = [k for k in view["muscles"] if arms or not re.search("bicep|triceps|wrist|hand", k)]
    points = []
    for k in parts:
        for start, cs in view["muscles"][k]:
            points.append(start)
            points += [(c[4], c[5]) for c in cs]
    out = []
    for y in levels:
        xs = [abs(px) for px, py in points if abs(py - y) < 16]
        out.append(max(xs) if xs else None)
    return out


STEP = 20


def smooth(values):
    """Rellena las alturas sin dato y suaviza, para que una no tire de la siguiente."""
    known = [v for v in values if v]
    out = []
    for v in values:
        out.append(v or (out[-1] if out else known[0]))
    for _ in range(3):
        out = [sum(out[max(0, i - 2):i + 3]) / len(out[max(0, i - 2):i + 3]) for i in range(len(out))]
    return out


def neutral(male, female):
    levels = list(range(140, 1130, STEP))
    half = lambda m, f: [(1 + b / a) / 2 if a and b else None for a, b in zip(m, f)]
    trunk = widths(male, levels, arms=False)
    reach = widths(male, levels, arms=True)
    trunk_ratio = smooth(half(trunk, widths(female, levels, arms=False)))
    reach_ratio = smooth(half(reach, widths(female, levels, arms=True)))
    trunk, reach = smooth(trunk), smooth(reach)

    def at(table, y):
        i = max(0.0, min(len(levels) - 1.001, (y - levels[0]) / STEP))
        a = int(i)
        return table[a] + (table[a + 1] - table[a]) * (i - a)

    def warp(x, y):
        inner, outer = at(trunk, y), at(reach, y)
        # Del tronco hacia la mano, el ancho pasa del de uno al del otro.
        t = max(0.0, min(1.0, (abs(x) - inner) / (outer - inner))) if outer - inner > 8 else 0.0
        ratio = at(trunk_ratio, y) * (1 - t) + at(reach_ratio, y) * t
        # La cabeza y el cuello se angostan de a poco desde los hombros.
        ratio = 1 + (ratio - 1) * max(0.0, min(1.0, y / levels[0]))
        return x * ratio, y

    return {
        "outline": mapped(male["outline"], warp),
        "hair": [],
        "muscles": {k: mapped(v, warp) for k, v in male["muscles"].items()},
    }


def main():
    source = Path(sys.argv[1]) / "lib/src/assets/minimal"
    figures = {}
    for sex in ("male", "female"):
        figures[sex] = {}
        for side in ("front", "back"):
            view = load(next(source.glob(f"{sex}_{side}_*.svg")))
            x0, y0, x1, _ = bounds(view["outline"])
            # Centrada en x = 0 y con la coronilla en y = 0, para poder combinarlas.
            figures[sex][side] = shift(view, -(x0 + x1) / 2, -y0)
    # El moño queda sobre la coronilla de la figura femenina: se alinea por los hombros.
    figures["neutral"] = {side: neutral(figures["male"][side], figures["female"][side]) for side in ("front", "back")}

    out = {
        "credit": "Figuras: Ryan Graves (CC BY 4.0), versión simplificada de muscle_mapper, con cambios",
        "scale": SCALE,
        "figures": {},
    }
    for name, sides in figures.items():
        out["figures"][name] = {}
        for side, view in sides.items():
            x0, y0, x1, y1 = bounds(view["outline"] + view["hair"])
            out["figures"][name][side] = {
                "box": [round(v, 1) for v in (x0 - 3, y0 - 3, x1 - x0 + 6, y1 - y0 + 6)],
                "outline": packed(view["outline"]),
                "hair": packed(view["hair"]),
                "muscles": {k: packed(v) for k, v in sorted(view["muscles"].items())},
            }
    OUT.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")))
    print(f"{OUT.name}: {OUT.stat().st_size // 1024} KB")
    for name, sides in out["figures"].items():
        print(name, {s: v["box"] for s, v in sides.items()})


if __name__ == "__main__":
    main()
