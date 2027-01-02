"""Geometría de las medallas de pecho: del dibujo plano a piezas con relieve, en seis rangos.

Unidades del dibujo (cuadro de 200 × 200); el centro de la medalla queda en el origen, la
cara mira a +Z y el frente está cerca de z = 0. Escribe un .npz que lee build_medal.py.

    pip install shapely numpy pillow fonttools brotli
    python medal_mesh.py medalla salida.npz [vista_previa.png]   (los nombres están en catalog.py)
"""
import math
import sys
from pathlib import Path

import numpy as np
import shapely
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from shapely import affinity, constrained_delaunay_triangles, set_precision
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union

from catalog import MEDALS
from finishes import FINISHES
from otter_shapes import ENAMEL, METAL, load_pose, svg

FONT = "/Applications/Blender.app/Contents/Resources/5.3/datafiles/fonts/Inter.woff2"

# --- Medidas ---------------------------------------------------------------
SCENE = 0.9            # La escena se achica para dar lugar a los laureles.
R_SCENE = 79.5 * SCENE
R_BEZEL = 75.0         # Aro interior.
R_TRACK = 87.0         # Hasta aquí llega la pista de los laureles.
R_EDGE, TEETH, TOOTH = 97.4, 72, 1.5
THICK = 13.0           # Canto.
LAYER = 0.10           # Oro casi no separa planos: el relieve en niveles es de Platino.
DEEP = -5.0            # Fondo oculto de las celdas.

STEEL_TINT = {"C9CDD1": "B4BBC2", "8D949A": "747D85"}

MATERIALS = ["MAT_Metal_Polished", "MAT_Metal_Matte", "MAT_Enamel_Color", "MAT_Gem_Faceted"]
POLISHED, MATTE, ENAMELED, GEM = range(4)


def linear(hex_color):
    v = np.array([int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


IRIS = np.array([linear(h) for h in ("E4F6CB", "9FE0B8", "66C6CB", "96AFEC", "E2B8EB", "F6E7B8")])


def iridescent(points, normals, light):
    """Metal de Élite: el color corre con la posición y con la inclinación de la superficie."""
    at = (points[:, 0] - points[:, 1]) / 260 + 0.42 * (normals[:, 0] * 0.6 + normals[:, 1] * 0.8) + 0.16
    at = (at % 1) * len(IRIS)
    i, f = at.astype(int) % len(IRIS), (at % 1)[:, None]
    return (IRIS[i] * (1 - f) + IRIS[(i + 1) % len(IRIS)] * f) * light


def shade(hex_color, k):
    """El mismo color, más oscuro o más claro."""
    return "".join(f"{min(255, round(int(hex_color[i:i + 2], 16) * k)):02X}" for i in (0, 2, 4))


def polygons(geom, min_area=0.03):
    if geom.is_empty:
        return []
    if isinstance(geom, Polygon):
        geom = MultiPolygon([geom])
    return [orient(p) for p in getattr(geom, "geoms", []) if isinstance(p, Polygon) and p.area > min_area]


def clean(geom, e=0.06):
    """Quita astillas que dejan los recortes."""
    geom = geom.buffer(-e, quad_segs=4).buffer(e, quad_segs=4).simplify(0.03)
    return set_precision(geom, 1e-4)


def coords(geom):
    return [(round(x, 4), round(y, 4)) for p in polygons(geom, 0) for r in (p.exterior, *p.interiors) for x, y in r.coords[:-1]]


def slopes(profile):
    """Inclinación de la superficie en cada punto del perfil; la última es plana."""
    seg = [math.atan2(b[1] - a[1], b[0] - a[0]) for a, b in zip(profile, profile[1:])]
    if not seg:
        return [0.0]
    return [seg[0], *((a + b) / 2 for a, b in zip(seg, seg[1:])), 0.0]


def ring_normals(points, toward, angle, sign):
    """Dirección exacta de la superficie en un anillo: perpendicular al borde de la pieza. Con
    esto los reflejos son limpios aunque la malla tenga pocos triángulos."""
    pts = shapely.points(points)
    lines = shapely.get_coordinates(shapely.shortest_line(pts, toward)).reshape(-1, 2, 2)
    inward = (lines[:, 1] - lines[:, 0]) * sign
    size = np.linalg.norm(inward, axis=1, keepdims=True)
    inward = np.divide(inward, size, out=np.zeros_like(inward), where=size > 1e-6)
    return np.column_stack([-math.sin(angle) * inward, np.full(len(points), math.cos(angle))])


class Mesh:
    def __init__(self, finish=FINISHES["gold"], badge=""):
        self.k = finish
        self.badge = badge
        self.plaque = plaque_shape(badge) if badge else None
        # Grados que ocupan los puntos o la placa a cada lado del centro, abajo.
        self.half = math.degrees(math.asin((self.plaque.bounds[2] + 1.5) / 81)) if badge else finish.dots * 3.45
        self.v, self.n, self.f, self.m, self.c = [], [], [], [], []

    def _emit(self, tris, material, back):
        """Une los vértices iguales de la pieza (posición, normal y color) y la agrega."""
        index, faces = {}, []
        for tri in tris:
            ids = [index.setdefault(p, len(index)) for p in tri]
            if len(set(ids)) == 3:
                faces.append(ids)
        if not faces:
            return
        pts = np.array([k[0] for k in index], dtype=float)
        normals = np.array([k[1] for k in index], dtype=float)
        if back:
            pts = pts * (-1, 1, -1) + (0, 0, -THICK)
            normals = normals * (-1, 1, -1)
        base = sum(len(a) for a in self.v)
        self.v.append(pts)
        self.n.append(normals)
        self.f.append(np.array(faces) + base)
        self.m.append(np.full(len(faces), material))
        colors = np.array([(0, 0, 0) if k[2][0] == "~" else linear(k[2]) for k in index], dtype=float)
        iris = np.array([float(k[2][1:]) if k[2][0] == "~" else 0 for k in index])
        if iris.any():
            colors[iris > 0] = iridescent(pts, normals, iris[:, None])[iris > 0]
        self.c.append(colors)

    def solid(self, geom, z, profile, material, color, floor=DEEP, back=False, walls=True):
        """Levanta `geom` a la altura z. `profile` = [(distancia al borde, altura, color?)], de
        afuera hacia adentro: con eso se hacen biseles, filetes redondos, esmalte curvo y la
        pátina que se junta en los rincones."""
        profile = [(d, h, c[0] if c else color) for d, h, *c in profile]
        angles = slopes(profile)
        for poly in polygons(geom):
            poly = set_precision(poly, 1e-4)
            tris, rings = [], [(poly, z + profile[0][1], profile[0][2])]
            for d, h, tint in profile[1:]:
                inner = poly.buffer(-d, quad_segs=6)
                if inner.is_empty or inner.area < 0.02:
                    break
                rings.append((set_precision(inner.simplify(0.02), 1e-4), z + h, tint))
            looks = []  # Por anillo: punto → vértice completo.
            for k, (shape, h, tint) in enumerate(rings):
                pts = coords(shape)
                if k:
                    normals = ring_normals(pts, poly.boundary, angles[k], -1)
                else:
                    normals = ring_normals(pts, rings[1][0], angles[0], 1) if len(rings) > 1 else [(0, 0, 1)] * len(pts)
                looks.append({q: ((*q, round(h, 4)), tuple(np.round(n, 4)), tint) for q, n in zip(pts, normals)})
            for k, (outer, _, _) in enumerate(rings):
                last = k + 1 == len(rings)
                band = outer if last else outer.difference(rings[k + 1][0])
                near = looks[k] if last else {**looks[k], **looks[k + 1]}
                for p in polygons(band, 1e-5):
                    for t in constrained_delaunay_triangles(p).geoms:
                        corners = [(round(x, 4), round(y, 4)) for x, y in orient(t).exterior.coords[:3]]
                        if all(q in near for q in corners):
                            tris.append([near[q] for q in corners])
            if walls:
                _, top, tint = rings[0]
                for r in polygons(poly, 0):
                    for line in (r.exterior, *r.interiors):
                        pts = np.array(line.coords[:-1])
                        edge = np.roll(pts, -1, 0) - pts
                        flat = np.column_stack([edge[:, 1], -edge[:, 0]]) / np.linalg.norm(edge, axis=1, keepdims=True)
                        for i, a in enumerate(pts):
                            j = (i + 1) % len(pts)
                            ends = []
                            for at, other in ((i, i - 1), (j, j)):
                                # Suaviza el canto curvo y deja vivas las esquinas.
                                n = flat[i]
                                if flat[i] @ flat[other] > 0.6:
                                    n = flat[i] + flat[other]
                                    n = n / np.linalg.norm(n)
                                n = (*np.round(n, 4), 0.0)
                                x, y = pts[at]
                                ends.append([((x, y, lv), n, tint) for lv in (floor, top)])
                            (a0, a1), (b0, b1) = ends
                            tris += [[a0, b0, b1], [a0, b1, a1]]
            self._emit(tris, material, back)

    def save(self, path):
        np.savez(path, v=np.concatenate(self.v), n=np.concatenate(self.n), f=np.concatenate(self.f), m=np.concatenate(self.m), c=np.concatenate(self.c), materials=MATERIALS)
        print(f"{sum(map(len, self.v))} vértices, {sum(map(len, self.f))} triángulos")


def dome(width, height, steps=4):
    """Canto redondo: sale vertical desde el borde y llega plano arriba."""
    return [(width * (1 - math.cos(a)), height * math.sin(a)) for a in (math.pi / 2 * k / steps for k in range(steps + 1))]


def disc(r, n=90):
    return Point(0, 0).buffer(r, quad_segs=n)


def ring(r1, r2):
    return disc(r2).difference(disc(r1))


def polar(degrees, r):
    """0° arriba, en el sentido del reloj, como en la app; aquí Y va hacia arriba."""
    a = math.radians(degrees)
    return r * math.sin(a), r * math.cos(a)


# --- Partes -------------------------------------------------------------------------
def toothed():
    """Borde dentado de dientes redondos."""
    n = TEETH * 10
    pts = []
    for k in range(n):
        a = 2 * math.pi * k / n
        r = R_EDGE + TOOTH * (abs(math.cos(a * TEETH / 2)) ** 0.8 * 2 - 1)
        pts.append((r * math.sin(a), r * math.cos(a)))
    return orient(Polygon(pts))


def leaf(x, y, angle, length, width):
    """Hoja en punta; `angle` es hacia dónde apunta, desde +X."""
    side = [(length * t, width / 2 * math.sin(math.pi * t ** 0.78) ** 0.9) for t in (k / 16 for k in range(17))]
    shape = Polygon(side + [(u, -v) for u, v in reversed(side[1:-1])])
    return affinity.translate(affinity.rotate(shape, angle, origin=(0, 0)), x, y)


LEAF = [(0, 0.5), (0.25, 1.0), (0.8, 1.5), (1.5, 1.95), (2.2, 2.2)]


def chiseled(mesh, x, y, angle, length, width, floor, back):
    """Hoja tallada a bisel, con una arista al centro: para los metales más pulidos."""
    n = 14
    half = [width / 2 * math.sin(math.pi * (k / n) ** 0.78) ** 0.9 if 0 < k < n else 0.0 for k in range(n + 1)]
    cos, sin = math.cos(math.radians(angle)), math.sin(math.radians(angle))

    def at(u, v, h):
        return np.array([x + u * cos - v * sin, y + u * sin + v * cos, h])

    mesh.solid(leaf(x, y, angle, length, width), 0, [(0, 0.7)], POLISHED, mesh.k.main, floor=floor, back=back)
    tris = []
    for side in (1, -1):
        edge = [at(length * k / n, side * half[k], 0.7) for k in range(n + 1)]
        spine = [at(length * k / n, 0, 0.7 + 1.75 * (2 * half[k] / width) ** 0.7) for k in range(n + 1)]
        faces = []
        for k in range(n):
            for t in ((edge[k], edge[k + 1], spine[k + 1]), (edge[k], spine[k + 1], spine[k])):
                c = np.cross(t[1] - t[0], t[2] - t[0]) * side
                if np.linalg.norm(c) > 1e-6:
                    faces.append((k, t if side > 0 else (t[0], t[2], t[1]), c))
        # Suave a lo largo de la hoja, viva en la arista.
        smooth = [sum((c for j, _, c in faces if j in (k - 1, k)), np.zeros(3)) for k in range(n + 1)]
        smooth = [tuple(np.round(c / np.linalg.norm(c), 4)) for c in smooth]
        where = {tuple(np.round(q, 4)): smooth[k] for k in range(n + 1) for q in (edge[k], spine[k])}
        for _, t, _ in faces:
            tris.append([(tuple(np.round(q, 4)), where[tuple(np.round(q, 4))], mesh.k.main) for q in t])
    tris = [t if np.cross(np.subtract(t[1][0], t[0][0]), np.subtract(t[2][0], t[0][0]))[2] > 0 else [t[0], t[2], t[1]] for t in tris]
    tris = [[(q, tuple(-v for v in n) if n[2] < 0 else n, c) for q, n, c in t] for t in tris]
    mesh._emit(tris, POLISHED, back)


def laurels(mesh, length=11.2, width=5.6, floor=-2, back=False):
    """Dos ramas que nacen junto a los puntos del rango y casi se tocan arriba. Devuelve su
    silueta, para oscurecer el fondo alrededor."""
    k = mesh.k
    mid = (R_BEZEL + R_TRACK) / 2
    room = mesh.half - 3 * 3.45  # Más puntos o una placa más ancha, ramas más cortas.
    shapes = []

    def put(x, y, angle, long, wide):
        shapes.append(leaf(x, y, angle, long, wide))
        if k.lift:
            chiseled(mesh, x, y, angle, long, wide, floor, back)
        else:
            mesh.solid(shapes[-1], 0, LEAF, POLISHED, k.main, floor=floor, back=back)

    for side in (1, -1):
        stem = LineString([polar(side * d, mid) for d in np.linspace(164 - room, 10, 90)]).buffer(0.7, quad_segs=5)
        mesh.solid(stem, 0.2, dome(0.65, 1.0, 3), POLISHED, k.main, floor=floor, back=back)
        shapes.append(stem)
        for i, d in enumerate(np.linspace(161 - room, 15, 18)):
            (x, y), (x2, y2) = polar(side * d, mid), polar(side * (d - 1), mid)
            heading = math.degrees(math.atan2(y2 - y, x2 - x))
            size = 1 - 0.16 * i / 17
            for turn in (30, -30):
                put(x, y, heading + turn, length * size, width * size)
        (x, y), (x2, y2) = polar(side * 11, mid), polar(side * 10, mid)
        put(x, y, math.degrees(math.atan2(y2 - y, x2 - x)), 8.5, 4.4)
    return unary_union(shapes)


def rank_dots(mesh, count):
    """Un punto por nivel, para quien no distingue los colores; o la placa, si la medalla lleva cifra."""
    if mesh.badge:
        plaque(mesh)
        return
    mid = (R_BEZEL + R_TRACK) / 2
    for k in range(count):
        x, y = polar(180 + (k - (count - 1) / 2) * 6.9, mid)
        cup = Point(x, y).buffer(4.5, quad_segs=12)
        gem = Point(x, y).buffer(2.75, quad_segs=12)
        mesh.solid(cup.difference(gem), 0, dome(0.85, 2.3, 4), POLISHED, mesh.k.main, floor=-2)
        mesh.solid(gem, 0.9, [(0, 0), (0.5, 0.55), (1.2, 0.95), (2.0, 1.15)], ENAMELED, "262626", floor=-2)


CROWN = [(0, 0), (0.25, 0.55), (0.8, 1.15), (1.7, 1.75), (3.0, 2.2), (4.2, 2.35)]


def plaque_shape(badge):
    """Placa de las medallas que cuentan algo: lleva su cifra en vez de los puntos del rango."""
    width = max(40.0, np.ptp(np.array(text(badge, 17, 0, 800, 0.3).bounds)[[0, 2]]) + 15)
    return box(-width / 2 + 9, -92.5 + 9, width / 2 - 9, -69.5 - 9).buffer(9, quad_segs=14)


def plaque(mesh):
    k, shape = mesh.k, mesh.plaque
    inside = shape.buffer(-2.3, quad_segs=14)
    label = clean(affinity.translate(text(mesh.badge, 17, 0, 800, 0.3), 0, -81 - 17 * 0.364), 0.02)
    mesh.solid(shape.difference(inside), 2.3, dome(1.15, 2.5, 6), POLISHED, k.main, floor=-2)
    mesh.solid(inside.difference(label), 3.2, [(0, 0)], MATTE, k.field, walls=False)
    mesh.solid(label, 3.1, [(0, 0), (0.35, 0.55), (0.9, 0.85), (1.6, 0.95)], ENAMELED, "262626")


def covered(mesh, x, y, r, back=False):
    return mesh.plaque is not None and not back and mesh.plaque.distance(Point(x, y)) < r


def bead(mesh, x, y, r, z, back=False):
    """Perla de metal."""
    if covered(mesh, x, y, r, back):
        return
    mesh.solid(Point(x, y).buffer(r, quad_segs=5), z, dome(r * 0.92, r * 0.95, 3), POLISHED, mesh.k.main, floor=z - 1, back=back)


ICE = ("FFFFFF", "E4F7FD", "B5E4F3", "7CC6DF", "FFFFFF", "CDEEF9")
AURORA = ("FFFFFF", "DDF3BE", "9FE0C0", "8FC9E8", "E3C6F2", "FBF0CF")


def gem(mesh, x, y, r, z, setting=True):
    """Piedra talla brillante: cada faceta es plana y tiene su propio tono, así destella al girar."""
    if covered(mesh, x, y, r + 0.85):
        return
    rng = np.random.default_rng(int(abs(x * 97 + y * 31) * 10) + 1)
    tones = AURORA if mesh.k.key == "elite" else ICE
    at = lambda deg, rad, h: np.array([x + r * rad * math.cos(math.radians(deg)), y + r * rad * math.sin(math.radians(deg)), z + r * h])  # noqa: E731
    top, mid, low = (lambda i: at(45 * i, 0.55, 0.46)), (lambda i: at(45 * i + 22.5, 0.80, 0.30)), (lambda j: at(22.5 * j, 1.0, 0.0))  # noqa: E731
    facets = []
    for i in range(8):
        facets.append([[at(0, 0, 0.43), top(i), top(i + 1)]])
        facets.append([[top(i), mid(i), top(i + 1)]])
        facets.append([[top(i), mid(i - 1), low(2 * i)], [top(i), low(2 * i), mid(i)]])
        facets.append([[mid(i), low(2 * i), low(2 * i + 1)]])
        facets.append([[mid(i), low(2 * i + 1), low(2 * i + 2)]])
    tris = []
    for facet in facets:
        tone = tones[rng.integers(len(tones))]
        for a, b, c in facet:
            n = np.cross(b - a, c - a)
            n = tuple(np.round(n / np.linalg.norm(n), 4))
            tris.append([(tuple(np.round(q, 4)), n, tone) for q in (a, b, c)])
    mesh._emit(tris, GEM, False)
    if setting:
        cup = Point(x, y).buffer(r + 0.85, quad_segs=10).difference(Point(x, y).buffer(r * 0.97, quad_segs=10))
        mesh.solid(cup, z - 0.5, dome(0.42, 0.95, 3), POLISHED, mesh.k.main, floor=-2)


def star(points, r1, r2, turn=0.0):
    a = [math.pi * i / points + math.radians(turn) for i in range(points * 2)]
    return orient(Polygon([((r1, r2)[i % 2] * math.sin(t), (r1, r2)[i % 2] * math.cos(t)) for i, t in enumerate(a)]))


def lobed(n=18, r=95.0, size=3.6):
    """Borde de Platino: lóbulos redondos con valles marcados."""
    a = [2 * math.pi * k / 720 for k in range(720)]
    return orient(Polygon([((r + size * abs(math.cos(t * n / 2)) ** 0.55) * math.sin(t), (r + size * abs(math.cos(t * n / 2)) ** 0.55) * math.cos(t)) for t in a]))


# Hombro corto y cara ancha: los metales muy pulidos necesitan planos que miren a la luz.
SHOULDER = [(0, 0), (0.25, 0.7), (0.7, 1.35), (1.3, 1.75), (1.9, 1.9)]


def rim(mesh, r_inner, back=False):
    """Borde de la medalla, distinto en cada rango."""
    k, half = mesh.k, -THICK / 2

    def groove(r1, r2, z=0.5):
        mesh.solid(ring(r1, r2), 0, [(0, z)], MATTE, k.patina, back=back, walls=False)

    if k.key in ("none", "bronze"):  # Disco liso.
        mesh.solid(ring(r_inner, 97.6), 0, dome(3.4, 2.5, 7), POLISHED, k.main, floor=half, back=back)
    elif k.key == "silver":  # Doble aro.
        mesh.solid(ring(r_inner + 5.9, 98.0), 0, dome(2.4, 2.7, 7), POLISHED, k.main, floor=half, back=back)
        groove(r_inner + 3.7, r_inner + 6.2, 0.2)
        mesh.solid(ring(r_inner, r_inner + 4.0), 0.3, dome(2.0, 2.6, 7), POLISHED, k.main, back=back)
    elif k.key == "gold":  # Los dientes suben en curva hasta un surco y un filete pulido.
        mesh.solid(toothed().difference(disc(r_inner + 3.2)), 0, CROWN, POLISHED, k.main, floor=half, back=back)
        groove(r_inner + 2.7, r_inner + 3.6)
        mesh.solid(ring(r_inner, r_inner + 2.9), 0.6, dome(1.4, 2.5, 6), POLISHED, k.main, back=back)
    elif k.key == "platinum":  # Lóbulos con perlas y un cordón fino en el surco.
        mesh.solid(lobed().difference(disc(r_inner + 4.6)), 0.3, SHOULDER, POLISHED, k.main, floor=half, back=back)
        groove(r_inner + 2.3, r_inner + 5.0, 0.3)
        mesh.solid(ring(r_inner, r_inner + 2.6), 0.9, dome(1.3, 2.7, 6), POLISHED, k.main, back=back)
        for i in range(108):
            bead(mesh, *polar(360 * i / 108, r_inner + 3.6), 1.05, 1.5, back)
        for i in range(18):
            bead(mesh, *polar(20 * i, 95.1), 2.3, 2.0, back)
    elif k.key == "diamond":  # Doce lados facetados, con una piedra en cada punta.
        mesh.solid(star(6, 100.2, 100.2).difference(disc(r_inner + 2.9)), 0, [(0, 0), (0.3, 0.9), (1.9, 2.0), (2.2, 2.05)], POLISHED, k.main, floor=half, back=back)
        groove(r_inner + 2.3, r_inner + 3.3)
        mesh.solid(ring(r_inner, r_inner + 2.6), 0.9, dome(1.3, 2.7, 6), POLISHED, k.main, back=back)
        if not back:
            for i in range(12):
                gem(mesh, *polar(30 * i, 94.6), 3.0, 2.4)
    else:  # Élite: dos estrellas asoman por detrás de un aro con piedras.
        hole = disc(r_inner + 1.2)
        ray = SHOULDER
        mesh.solid(star(12, 99.2, 91.0, 15).difference(hole), -4.6, ray, POLISHED, "~0.8", floor=half, back=back)
        mesh.solid(star(12, 100.4, 91.5).difference(hole), -2.2, ray, POLISHED, "~0.95", floor=half, back=back)
        mesh.solid(ring(r_inner, 94.2), 0.4, dome(1.8, 2.7, 7), POLISHED, k.main, floor=half, back=back)
        if not back:
            for i in range(12):
                gem(mesh, *polar(30 * i, 90.6), 2.5, 3.4)


def track_floor(mesh, shapes=None):
    """Fondo mate de la pista, más oscuro junto a lo que sobresale."""
    k = mesh.k
    track = ring(R_BEZEL - 0.2, R_TRACK + 0.2)
    if shapes is not None:
        track = track.difference(shapes.buffer(-0.2))
    mesh.solid(set_precision(track.simplify(0.01), 1e-4), -0.4, [(0, 0, k.patina), (0.5, 0, k.mid), (1.3, 0, k.deep)], MATTE, k.deep, walls=False)


def frame(mesh):
    k, mid = mesh.k, (R_BEZEL + R_TRACK) / 2
    rim(mesh, R_TRACK)
    if k.key == "elite":
        half, side = -THICK / 2, max(25, mesh.half + 2)
        for back in (False, True):  # Calada: se ve a través, así que lleva dos caras.
            mesh.solid(ring(R_SCENE, R_BEZEL), 0.3, dome(1.5, 2.6, 6), POLISHED, k.main, floor=half, back=back)
            laurels(mesh, 15.0, 7.0, floor=half, back=back)
            wedge = Polygon([(0, 0), *(polar(d, 120) for d in np.linspace(180 - side, 180 + side, 12))])
            plate = ring(R_BEZEL - 0.3, R_TRACK + 0.3).intersection(wedge)
            mesh.solid(plate, -0.4, [(0, 0, k.patina), (0.5, 0, k.mid), (1.3, 0, k.deep)], MATTE, k.deep, floor=half, back=back)
        rank_dots(mesh, k.dots)
        return
    mesh.solid(ring(R_SCENE, R_BEZEL), 0.3, dome(1.5, 2.4, 6), POLISHED, k.main)
    if k.key in ("none", "bronze"):
        rank_dots(mesh, k.dots)
        track_floor(mesh)
    elif k.key == "silver":
        mesh.solid(ring(77.0, 78.5), -0.4, dome(0.7, 1.2, 4), POLISHED, k.main, floor=-2)
        rank_dots(mesh, k.dots)
        track_floor(mesh)
    elif k.key == "diamond":
        rank_dots(mesh, k.dots)
        edge = 180 - (mesh.half + 7.5)
        stones = round(edge / 155.25 * 26 / 2) * 2 + 1
        for i, d in enumerate(np.linspace(-edge, edge, stones)):
            gem(mesh, *polar(d, mid), 4.55, 0.9)
            if i:
                for r in (mid - 3.1, mid + 3.1):
                    bead(mesh, *polar(d - edge / (stones - 1), r), 1.15, 0.3)
        track_floor(mesh)
    else:
        branches = laurels(mesh)
        rank_dots(mesh, k.dots)
        if k.key == "platinum":
            for side in (1, -1):
                for d in np.linspace(153, 19, 17):
                    for r in (mid - 4.4, mid + 4.4):
                        bead(mesh, *polar(side * d, r), 0.95, -0.2)
        track_floor(mesh, branches)


# El fondo es una lámina casi plana: así sus reflejos no compiten con la nutria.
SHEET = [(0, 0), (0.3, 0.10), (0.8, 0.18)]
RAYS, RAY_TINT = 26, "4A6355"
# Detrás de la nutria, para que no se vea dónde se juntan. Igual que `_rayOrigin` en otter.dart.
RAY_ORIGIN = {
    "bench": (100, 106), "pullUp": (100, 116), "press": (100, 124), "curl": (100, 106),
    "squat": (100, 112), "hipThrust": (100, 102), "float": (96, 108), "deadlift": (98, 96),
    "run": (104, 102), "cheer": (100, 110), "eat": (100, 102), "sleep": (104, 102),
}


def rays(origin):
    """Rayos que salen desde la nutria, en dos tonos del verde del fondo → (filetes, celdas)."""
    cx, cy = origin.centroid.x, origin.centroid.y
    far = [(cx + 200 * math.sin(a), cy + 200 * math.cos(a)) for a in (2 * math.pi * (k + 0.5) / RAYS for k in range(RAYS))]
    fillets = unary_union([LineString([(cx, cy), q]).buffer(0.36) for q in far])
    return fillets, [(Polygon([(cx, cy), a, b]), RAY_TINT if k % 2 else None) for k, (a, b) in enumerate(zip(far, far[1:] + far[:1]))]


def absorb_slivers(parts, cells, width=1.5):
    """Entre dos contornos casi pegados quedan restos de color demasiado finos para esmaltar.
    Como en una medalla real, ese hueco se llena con el metal que lo rodea."""
    def split(geom):
        pieces = polygons(geom, 0)
        thin = [p for p in pieces if p.buffer(-width / 2).is_empty]
        return unary_union([p for p in pieces if not p.buffer(-width / 2).is_empty]), thin

    slivers = []
    for part in [*parts, *cells]:
        if part[1] != METAL:
            part[0], thin = split(part[0])
            slivers += thin
    metals = [part for part in parts if part[1] == METAL]
    for part in metals:  # Migas de filete que dejó un recorte.
        pieces = polygons(part[0], 0)
        if len(pieces) > 1:
            slivers += [p for p in pieces if p.area < 3]
            part[0] = unary_union([p for p in pieces if p.area >= 3])
    for bit in slivers:
        near = [m for m in metals if m[0].distance(bit) < 0.15]
        if near:
            host = max(near, key=lambda m: m[3])
            # Se junta con el filete vecino sin montarse sobre las demás piezas.
            others = unary_union([q[0] for q in parts if q is not host])
            host[0] = host[0].union(bit.buffer(0.16).difference(others)).buffer(0)
    return len(slivers)


SHEET_DEEP = [(0, 0), (0.3, 0.10), (0.8, 0.18), (2.0, 0.24), (4.5, 0.28)]


def glaze(profile, color):
    """Esmalte de brillo profundo: más oscuro donde se junta con el metal y luminoso al centro."""
    return [(d, h, shade(color, min(1.12, 0.60 + 0.56 * (1 - math.exp(-d / 1.6))))) for d, h in profile]


def lifted_layers(parts, colors):
    """Capas del segundo nivel: la nutria y lo que usa. Piso, agua y fondo quedan abajo."""
    edge = ring(R_SCENE - 0.6, R_SCENE + 2)
    layers = {}
    for geom, kind, color, layer in parts:
        layers.setdefault(layer, []).append((geom, kind, color))
    return {n for n, items in layers.items() if not any(g.intersects(edge) for g, *_ in items) and {c for _, kind, c in items if kind != METAL} != {colors.night}}


def scene(mesh, pose):
    """La nutria: celdas de esmalte entre filetes de metal."""
    k = mesh.k
    parts, colors = load_pose(pose)
    fit = lambda g: affinity.affine_transform(g, (SCENE, 0, 0, -SCENE, -100 * SCENE, 100 * SCENE))  # noqa: E731
    parts = [(clean(fit(g)), kind, color, layer) for g, kind, color, layer in parts]
    taken = unary_union([g for g, *_ in parts])
    empty = disc(R_SCENE).difference(taken)
    fillets, sectors = rays(fit(Point(RAY_ORIGIN.get(pose, (100, 100)))))
    cells = [[clean(g.intersection(empty).difference(fillets)), ENAMEL, color or colors.night] for g, color in sectors]
    parts = [list(part) for part in parts]
    absorb_slivers(parts, cells)
    for geom, _, color in cells:
        mesh.solid(geom, 0, glaze(SHEET_DEEP, color) if k.lift else SHEET, ENAMELED, color)
    mesh.solid(clean(fillets.intersection(empty), 0.04), 0, dome(0.32, 0.45, 2), POLISHED, k.main)
    pillow = [(0, 0), (0.35, 0.10), (0.9, 0.24), (1.9, 0.38), (3.6, 0.50), (6.5, 0.58)]
    raised = lifted_layers(parts, colors) if k.lift else ()
    for geom, kind, color, layer in parts:
        z = layer * LAYER + (k.lift if layer in raised else 0)
        if kind == METAL:
            mesh.solid(geom, z, dome(0.95, 1.15), POLISHED, k.main)
        elif kind == ENAMEL:
            small = color in ("262626", "FFFFFF")  # Ojos y nariz: gotas que sobresalen.
            thin = geom.buffer(-1.6).is_empty  # Olas, cintas y brillos no tienen centro: se apagarían.
            shape = [(d, h * (1.6 if small else 1.35 if k.lift else 1)) for d, h in pillow]
            mesh.solid(geom, z + (0.35 if small else 0), glaze(shape, color) if k.lift and not small and not thin else shape, ENAMELED, color)
        else:
            mesh.solid(geom, z, [(0, 0.1), (0.5, 0.55), (1.2, 0.7)], MATTE, STEEL_TINT[color])
    return parts


def text(line, size, y, weight, tracking=0.0, cache={}):  # noqa: B006
    """Línea de texto centrada → polígono."""
    if weight not in cache:
        cache[weight] = instantiateVariableFont(TTFont(FONT), {"wght": weight, "opsz": 28}, inplace=False)
    font = cache[weight]
    glyphs, cmap, scale = font.getGlyphSet(), font.getBestCmap(), size / font["head"].unitsPerEm
    x, shapes = 0.0, []
    for ch in line:
        name = cmap[ord(ch)]
        pen = SVGPathPen(glyphs, ntos=lambda v: f"{v:.3f}")
        glyphs[name].draw(TransformPen(pen, (scale, 0, 0, scale, x, 0)))
        # Los trazos de una letra pueden cruzarse: se suman, y solo se restan los huecos,
        # que vienen dibujados en sentido contrario.
        contours = [pts for pts, _ in svg(pen.getCommands(), steps=7) if len(pts) > 2]
        if contours:
            area = [sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(c, [*c[1:], c[0]])) for c in contours]
            outer = max(area, key=abs) > 0
            fill = lambda keep: unary_union([Polygon(c).buffer(0) for c, v in zip(contours, area) if (v > 0) == keep])  # noqa: E731
            shapes.append(fill(outer).difference(fill(not outer)))
        x += glyphs[name].width * scale + tracking
    return affinity.translate(unary_union(shapes), -(x - tracking) / 2, y)


def fitted(line, radius):
    """La línea de texto, achicada si no cabe a lo ancho del reverso."""
    string, size, y, weight, tracking = line
    shape = text(*line)
    room = 2 * math.sqrt(radius ** 2 - max(abs(y), abs(y + size * 0.75)) ** 2)
    width = shape.bounds[2] - shape.bounds[0]
    if width <= room:
        return shape
    f = room / width
    return affinity.translate(affinity.scale(shape, f, f, origin=(0, y)), 0, size * 0.36 * (1 - f))


def reverse(mesh, lines):
    """El reverso: campo mate con el texto grabado y pátina en el fondo de las letras."""
    k = mesh.k
    if k.key == "elite":  # El calado llega hasta el aro interior: el campo es más chico.
        field, r_branch = disc(R_SCENE + 0.2), 62.5
        rim(mesh, R_TRACK, back=True)
    else:
        field, r_branch = disc(85.2), 69
        rim(mesh, 85.0, back=True)
        mesh.solid(ring(79.0, 80.4), 0, dome(0.65, 0.8, 3), POLISHED, k.main, floor=-2, back=True)
    words = clean(unary_union([fitted(line, 60 if k.key == "elite" else 69) for line in lines]), 0.02)
    branch = [LineString([polar(s * d, r_branch) for d in np.linspace(168, 118, 40)]).buffer(0.5) for s in (1, -1)]
    for s in (1, -1):
        for d in np.linspace(165, 121, 8):
            (x, y), (x2, y2) = polar(s * d, r_branch), polar(s * (d - 1), r_branch)
            h = math.degrees(math.atan2(y2 - y, x2 - x))
            branch += [leaf(x, y, h + t, 7.4, 3.2) for t in (31, -31)]
    rule = affinity.scale(Point(0, 0).buffer(1, quad_segs=24), 26, 0.55)
    cut = unary_union([words, *branch, affinity.translate(rule, 0, 1.5)])
    cut = set_precision(cut.simplify(0.01), 1e-4)
    mesh.solid(field.difference(cut), 0, [(0, -0.35), (0.3, 0)], MATTE, k.field, floor=-1.7, back=True)
    mesh.solid(cut, -1.6, [(0, 0)], MATTE, k.patina, back=True, walls=False)


def preview(parts, path):
    from PIL import Image, ImageDraw

    k = 5
    img = Image.new("RGB", (200 * k, 200 * k), "#FFD27A")
    draw = ImageDraw.Draw(img)
    for geom, kind, color, _ in parts:
        for p in polygons(geom):
            for n, r in enumerate((p.exterior, *p.interiors)):
                if n == 0:
                    draw.polygon([((x + 100) * k, (100 - y) * k) for x, y in r.coords], fill="#FFD27A" if kind == METAL else f"#{color}")
    img.save(path)


def medal(name):
    m = MEDALS[name]
    mesh = Mesh(FINISHES[m.finish], m.badge)
    frame(mesh)
    shapes = scene(mesh, m.pose)
    lines = [(m.big, 25, 20, 800, 1.2), (m.small, 13, 5.5, 600, 2.6), (m.date, 10.5, -14, 600, 0.8), (m.session, 8, -27, 500, 0.2)]
    reverse(mesh, [line for line in lines if line[0]])
    return mesh, shapes


if __name__ == "__main__":
    out, drawn = medal(sys.argv[1])
    out.save(sys.argv[2])
    if len(sys.argv) > 3:
        preview(drawn, Path(sys.argv[3]))
