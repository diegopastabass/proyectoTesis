"""Lee una pose de la nutria desde lib/ui/otter.dart y la separa en piezas de medalla.

El dibujo se pinta por capas, una sobre otra. En una medalla esmaltada no hay capas: cada
color es una celda y las líneas son filetes de metal. Aquí se pinta igual que en la app y
cada capa nueva recorta a las anteriores, así que al final ninguna pieza se superpone.
"""
import math
import re
from pathlib import Path

from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

DART = Path(__file__).resolve().parents[2] / "lib/ui/otter.dart"
METAL = "metal"
ENAMEL = "enamel"
STEEL = "steel"


class Colors:
    """Los colores de `_C` en otter.dart."""

    def __init__(self, source):
        block = source.split("abstract final class _C {", 1)[1].split("}", 1)[0]
        for name, value in re.findall(r"const (\w+) = Color\(0xFF([0-9A-Fa-f]{6})\)", block):
            setattr(self, name, value.upper())


def svg(d, steps=18):
    """Mismos comandos que `_svg` en otter.dart → [(puntos, cerrada)]."""
    tokens = re.findall(r"[A-Za-z]|-?(?:\d*\.\d+|\d+)", d)
    subs, pts = [], []
    i, x, y, cx, cy, cmd = 0, 0.0, 0.0, 0.0, 0.0, ""

    def n():
        nonlocal i
        i += 1
        return float(tokens[i - 1])

    def bezier(*p):
        for k in range(1, steps + 1):
            t = k / steps
            q = list(p)
            while len(q) > 1:
                q = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1]) for a, b in zip(q, q[1:])]
            pts.append(q[0])

    while i < len(tokens):
        if tokens[i].isalpha():
            cmd = tokens[i]
            i += 1
        rel = cmd.islower()
        ox, oy = (x, y) if rel else (0.0, 0.0)
        at, c = (x, y), cmd.upper()
        if c == "M":
            if pts:
                subs.append((pts, False))
            x, y = ox + n(), oy + n()
            pts = [(x, y)]
            cmd = "l" if rel else "L"
        elif c == "L":
            x, y = ox + n(), oy + n()
            pts.append((x, y))
        elif c == "H":
            x = ox + n()
            pts.append((x, y))
        elif c == "V":
            y = oy + n()
            pts.append((x, y))
        elif c in "CS":
            first = (ox + n(), oy + n()) if c == "C" else (2 * x - cx, 2 * y - cy)
            cx, cy = ox + n(), oy + n()
            x, y = ox + n(), oy + n()
            bezier(at, first, (cx, cy), (x, y))
        elif c in "QT":
            cx, cy = (ox + n(), oy + n()) if c == "Q" else (2 * x - cx, 2 * y - cy)
            x, y = ox + n(), oy + n()
            bezier(at, (cx, cy), (x, y))
        elif c == "Z":
            subs.append((pts, True))
            x, y = pts[0]
            pts = []
    if pts:
        subs.append((pts, False))
    return subs


class Pen:
    """`_Pen` de otter.dart, con polígonos en vez de un lienzo."""

    def __init__(self, colors):
        self.c = colors
        self.parts = []  # [geometría, tipo, color, capa]
        self.layer = 0
        self._matrix = [(1, 0, 0, 1, 0, 0)]

    # --- pintar -------------------------------------------------------------
    def _add(self, geom, kind, color):
        geom = affinity.affine_transform(geom, self._matrix[-1])
        for part in self.parts:
            part[0] = part[0].difference(geom)
        self.parts.append([geom, kind, color, self.layer])

    def _kind(self, color):
        return STEEL if color in (self.c.steel, self.c.steelDark) else ENAMEL

    def _shape(self, subs, fill=None, line="ink", w=3):
        """Como `shape`: primero el relleno y encima la línea. La línea de tinta es metal;
        donde el dibujo junta dos colores sin línea, se agrega un filete fino."""
        ink = self.c.ink
        line = ink if line == "ink" else line
        area = None
        if fill is not None:
            area = unary_union([Polygon(p).buffer(0) for p, _ in subs if len(p) > 2])
            self._add(area, self._kind(fill), fill)
        if line is not None and w > 0:
            strokes = [LineString(p + [p[0]] if closed else p).buffer(w / 2, quad_segs=10) for p, closed in subs]
            self._add(unary_union(strokes), METAL if line == ink else self._kind(line), None if line == ink else line)
        elif area is not None and fill != ink and area.area > 20:
            self._add(area.boundary.buffer(0.85, quad_segs=6), METAL, None)

    def path(self, d, fill=None, line="ink", w=3):
        self._shape(svg(d), fill, line, w)

    def _ellipse(self, x, y, rx, ry, fill, w):
        pts = [(x + rx * math.cos(a), y + ry * math.sin(a)) for a in (2 * math.pi * k / 72 for k in range(72))]
        self._shape([(pts, True)], fill, w=w)

    def circle(self, x, y, r, fill, w=3):
        self._ellipse(x, y, r, r, fill, w)

    def oval(self, x, y, rx, ry, fill, w=3):
        self._ellipse(x, y, rx, ry, fill, w)

    def box(self, x, y, width, height, r, fill, w=3):
        r = min(r, width / 2, height / 2)
        rect = box(x + r, y + r, x + width - r, y + height - r) if min(width, height) > 2 * r else LineString([(x + r, y + height / 2), (x + width - r, y + height / 2)])
        self._shape([(list(rect.buffer(r, quad_segs=10).exterior.coords)[:-1], True)], fill, w=w)

    def at(self, x, y, draw, degrees=0, scale=1):
        a, b, d, e, tx, ty = self._matrix[-1]
        cos, sin = math.cos(math.radians(degrees)) * scale, math.sin(math.radians(degrees)) * scale
        self._matrix.append((a * cos + b * sin, -a * sin + b * cos, d * cos + e * sin, -d * sin + e * cos, a * x + b * y + tx, d * x + e * y + ty))
        draw()
        self._matrix.pop()

    # --- piezas del personaje -------------------------------------------------
    def limb(self, pts, w, color=None):
        sub = [([tuple(map(float, p)) for p in pts], False)]
        self._shape(sub, w=w + 6)
        self._shape(sub, line=color or self.c.body, w=w)

    def paw(self, x, y, r=8, degrees=0, color=None):
        def draw():
            self.circle(0, 0, r, color or self.c.body)
            self.path(f"M-2.6,{-r + 1.5} v4 M2.6,{-r + 1.5} v4", w=1.8)

        self.at(x, y, draw, degrees=degrees)

    def foot(self, x, y, rx, degrees=0, color=None):
        def draw():
            self.oval(0, 0, rx, 6, color or self.c.body)
            self.path(f"M{-rx * .34},1.2 v3.4 M{rx * .34},1.2 v3.4", w=1.8)

        self.at(x, y, draw, degrees=degrees)

    def flipper(self, x, y, degrees=0, scale=1, color=None):
        def draw():
            self.path("M-6,2 C-8,-6 -12,-14 -11,-20 C-9,-25 -5,-24 -4,-21 C-2,-27 2,-27 4,-21 C5,-24 9,-25 11,-20 C12,-14 8,-6 6,2 C3,5 -3,5 -6,2 Z", fill=color or self.c.body)
            self.path("M-4,-18 L-2.4,-9 M4,-18 L2.4,-9", w=1.8)

        self.at(x, y, draw, degrees=degrees, scale=scale)

    def tail(self, x, y, degrees=0, scale=1, color=None):
        self.at(x, y, lambda: self.path("M0,-10 C16,-11 32,-9 46,-2 C53,2 52,9 45,10 C30,11 14,12 0,12 Z", fill=color or self.c.body), degrees=degrees, scale=scale)

    def head(self, x, y, degrees=0, scale=1, asleep=False):
        c = self.c

        def draw():
            self.circle(-23, -3, 6, c.light)
            self.circle(23, -3, 6, c.light)
            self.path("M-25,-4 C-26,14 -14,24 0,24 C14,24 26,14 25,-4 C25,-22 -25,-22 -25,-4 Z", fill=c.light)
            self.path("M-13,6 C-15,19 -2,20 0,11 C2,20 15,19 13,6", w=2.3)
            self.path("M-5.5,3.4 Q0,0.6 5.5,3.4 Q4.4,9.6 0,10.6 Q-4.4,9.6 -5.5,3.4 Z", fill=c.ink, w=1)
            if asleep:
                self.path("M-12.5,-1 q3.5,4 7,0 M5.5,-1 q3.5,4 7,0", w=2.4)
            else:
                for side in (-9, 9):
                    self.oval(side, -1, 2.9, 3.6, c.ink, w=0)
                for side in (-8, 10):
                    self.circle(side, -2.4, 1, "FFFFFF", w=0)
            self.circle(3, -37, 6.5, c.body)
            self.path("M-23,-10 C-23,-38 23,-38 23,-10 Z", fill=c.body)
            self.path("M-14,-14 C-13,-29 3,-33 12,-27 C9,-22 6,-18 5,-14 Z", fill=c.band, line=None)
            self.box(-26, -16, 52, 10, 5, c.band)

        self.at(x, y, draw, degrees=degrees, scale=scale)

    def torso(self, x, y, h=58, scale=1, degrees=0):
        def draw():
            self.path(f"M-19,-16 C-20,{h * .2} -30,{h * .5} -28,{h * .78} C-27,{h + 5} 27,{h + 5} 28,{h * .78} C30,{h * .5} 20,{h * .2} 19,-16 Z", fill=self.c.body)
            self.oval(0, h * .5, 14, h * .36, self.c.light, w=0)

        self.at(x, y, draw, degrees=degrees, scale=scale)

    def disc(self, x, y, r, degrees=0, squash=0.56, thick=5):
        """Disco de pesas visto en perspectiva: la cara mira hacia el eje x local y el grosor
        se aleja hacia atrás."""
        def draw():
            face = Point(0, 0).buffer(1, quad_segs=20)
            front = affinity.scale(face, r * squash, r)
            whole = unary_union([front, affinity.translate(front, -thick, 0)]).convex_hull
            self._shape([(list(whole.exterior.coords)[:-1], True)], self.c.night)
            self.oval(0, 0, r * squash, r, self.c.steelDark, w=2)
            self.oval(0, 0, r * squash * 0.62, r * 0.62, self.c.steel, w=1.6)

        self.at(x, y, draw, degrees=degrees)

    def bar(self, x1, x2, y, h, pair=True):
        self.path(f"M{x1},{y} H{x2}", w=9)
        self.path(f"M{x1},{y} H{x2}", line=self.c.steel, w=4.6)
        self.box(x1 + 5.5, y - h / 2, 9, h, 3, self.c.steelDark)
        self.box(x2 - 14.5, y - h / 2, 9, h, 3, self.c.steelDark)
        if pair:
            self.box(x1 + 14.5, y - h * .36, 7, h * .72, 3, self.c.steelDark)
            self.box(x2 - 21.5, y - h * .36, 7, h * .72, 3, self.c.steelDark)

    def dumbbell(self, x, y, degrees=0, scale=1):
        def draw():
            self.path("M-16,0 H16", w=8.6)
            self.path("M-16,0 H16", line=self.c.steel, w=4.6)
            self.box(-24, -11, 10, 22, 3, self.c.steelDark)
            self.box(14, -11, 10, 22, 3, self.c.steelDark)

        self.at(x, y, draw, degrees=degrees, scale=scale)

    def platform(self, y):
        self.path(f"M0,{y} H200 V210 H0 Z", fill=self.c.night, line=None)
        self.path(f"M0,{y} H200 V{y + 12} H0 Z", fill=self.c.water, w=2.5)

    def waves(self, y):
        def draw():
            self.path("M-4,0 C22,-8 46,6 68,0 S106,-8 124,0 S172,8 204,-2 V90 H-4 Z", fill=self.c.water)
            self.path("M44,20 q10,-6 20,0 t20,0 M108,30 q10,-6 20,0 t20,0 M68,42 q8,-5 16,0 t16,0", line=self.c.band)

        self.at(0, y, draw)


def load_pose(name):
    """Piezas de la pose, recortadas al disco de la escena → [(polígono, tipo, color, capa)]."""
    source = DART.read_text(encoding="utf-8")
    pen = Pen(Colors(source))
    body = source.split(f"OtterPose.{name} => (\n", 1)[1]
    scene, rest = body.split("head: () => ", 1)
    calls = re.findall(r"\.\.(\w+)\((.*)\)[;\s]", scene + "\n")
    head = re.match(r"p\.(\w+)\((.*)\),\n", rest)
    for fn, args in [*calls, head.groups()]:
        if fn == "head":  # La cabeza se dibuja sobre el disco y no se recorta.
            clip = Point(100, 100).buffer(79.5, quad_segs=48)
            for part in pen.parts:
                part[0] = part[0].intersection(clip)
        pen.layer += 1
        args = re.sub(r"(\b[a-z]\w*): ", r"\1=", args).replace("_C.", "C.").replace("null", "None").replace("true", "True").replace("false", "False")
        # El archivo es del propio repositorio; los argumentos son números, textos y colores.
        eval(f"pen.{fn}({args})", {"__builtins__": {}, "pen": pen, "C": pen.c})  # noqa: S307
    return pen.parts, pen.c
