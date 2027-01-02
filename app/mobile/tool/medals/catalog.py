"""Todas las medallas de la app, con los mismos niveles, textos y borde que lib/core/awards/medals.dart,
lib/l10n/awards.dart y lib/features/awards/award_widgets.dart. El nombre de archivo es Medal.id."""
from dataclasses import dataclass

RANKS = ("none", "bronze", "silver", "gold", "platinum", "diamond", "elite")
RANK_NAMES = ("Sin rango", "Bronce", "Plata", "Oro", "Platino", "Diamante", "Élite")
OTTERS = ("Dormilona", "Cría", "Nadadora", "Buceadora", "Exploradora", "Guardiana", "Leyenda")
PARTS = (("pecho", "Pecho", "bench"), ("espalda", "Espalda", "pullUp"), ("hombros", "Hombros", "press"), ("brazos", "Brazos", "curl"),
         ("piernas", "Piernas", "squat"), ("gluteos", "Glúteos", "hipThrust"), ("core", "Core", "float"))
# Múltiplos del peso corporal: los de hombre (o sin sexo indicado) y los de mujer.
LIFTS = (("pecho", "press de banca", "bench", (0.75, 1, 1.5), (0.5, 0.75, 1)),
         ("piernas", "sentadilla", "squat", (1, 1.5, 2), (0.75, 1.25, 1.75)),
         ("espalda", "peso muerto", "deadlift", (1.25, 2, 2.5), (1, 1.5, 2)))
DATE, SESSION = "1 ENE 2027", "Sesión de ejemplo"  # En la app salen del historial de cada persona.


@dataclass(frozen=True)
class Medal:
    id: str
    pose: str
    finish: str
    big: str            # Primera línea del reverso.
    small: str          # Segunda línea.
    badge: str = ""     # Cifra de la placa; los rangos llevan puntos en su lugar.
    date: str = DATE
    session: str = SESSION


def number(v, decimals=2):
    """Como formatNumber en español: coma decimal y punto de miles."""
    whole, _, rest = f"{v:,.{decimals}f}".partition(".")
    rest = rest.rstrip("0")
    return whole.replace(",", ".") + ("," + rest if rest else "")


def short(v):
    return number(v / 1000, 1) + "k" if v >= 1000 else number(v)


def build():
    out = [Medal("rank-none", "sleep", "none", "NUTRIA", "DORMILONA", date="", session="")]
    for level in range(1, 7):
        out.append(Medal(f"rank-general-{level}", "cheer", RANKS[level], "NUTRIA", OTTERS[level].upper()))
    for key, name, pose in PARTS:
        for level in range(1, 7):
            out.append(Medal(f"rank-{key}-{level}", pose, RANKS[level], name.upper(), f"EN {RANK_NAMES[level].upper()}"))

    def family(kind, pose, targets, words, badge=short, session=SESSION):
        for level, v in enumerate(targets, 1):
            out.append(Medal(f"{kind}-{level}", pose, RANKS[level], *words(level, v), badge=badge(v), session=session))

    def weeks(one, many):
        return lambda level, v: ("SEMANA", one) if v == 1 else (f"{number(v)} SEMANAS", many)

    family("fullWeek", "cheer", (1, 4, 12, 26), weeks("COMPLETA", "COMPLETAS"))
    for key, name, pose, men, women in LIFTS:
        for level in range(1, 4):
            for v in (men[level - 1], women[level - 1]):
                big = "TU PESO" if v == 1 else f"{number(v)} VECES"
                small = ("EN " if v == 1 else "TU PESO EN ") + name.upper()
                out.append(Medal(f"lift-{key}-{level}-x{v:g}", pose, RANKS[level], big, small, badge=f"×{number(v)}"))
    family("records", "deadlift", (1, 10, 25, 50, 100), lambda n, v: ("PRIMERA", "MARCA SUPERADA") if n == 1 else (number(v), "MARCAS SUPERADAS"))
    family("sessions", "curl", (1, 10, 25, 50, 100, 200), lambda n, v: ("PRIMERA", "SESIÓN DE FUERZA") if n == 1 else (number(v), "SESIONES DE FUERZA"))
    family("tonnage", "deadlift", (10, 50, 100, 250, 500, 1000), lambda n, v: (number(v), "TONELADAS LEVANTADAS"), lambda v: f"{short(v)} t")
    family("distance", "run", (5, 10, 21.0975, 42.195), lambda n, v: (("PRIMEROS", "5 KM"), ("PRIMEROS", "10 KM"), ("PRIMERA", "MEDIA MARATÓN"), ("PRIMERA", "MARATÓN"))[n - 1], lambda v: f"{v:.0f}K")
    family("cardioKm", "run", (10, 50, 100, 250, 500, 1000), lambda n, v: (f"{number(v)} KM", "SUMADOS"))
    family("climb", "run", (500, 1000, 2500, 5000, 8849), lambda n, v: ("LA ALTURA", "DEL EVEREST") if v == 8849 else (f"{number(v)} M", "DE SUBIDA"))
    family("loggedDays", "eat", (7, 30, 100, 200, 365), lambda n, v: (f"{number(v)} DÍAS", "REGISTRADOS"), session="")
    family("hybridWeek", "cheer", (1, 4, 12, 26), weeks("HÍBRIDA", "HÍBRIDAS"))
    family("activeWeeks", "cheer", (4, 12, 26, 52), weeks("ACTIVA", "ACTIVAS"))
    return {m.id: m for m in out}


MEDALS = build()

if __name__ == "__main__":
    for m in MEDALS.values():
        print(m.id, m.pose, m.finish, m.badge, "|", m.big, "|", m.small)
