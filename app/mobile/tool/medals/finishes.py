"""Escala de acabados de las medallas (R37.2 y R37.3): metal, desgaste y brillo de cada rango.

La forma de cada uno (borde, pista, piedras, calado) está en medal_mesh.py. Un color que
empieza con «~» es el metal iridiscente de Élite; el número es cuánta luz lleva.
"""
from dataclasses import dataclass


@dataclass(frozen=True)
class Finish:
    key: str
    label: str
    dots: int          # Puntos del rango.
    main: str          # Metal pulido.
    deep: str          # Fondo de la pista.
    mid: str           # Rincones.
    patina: str        # Lo más hundido.
    field: str         # Campo del reverso.
    wear: float        # Rayones y pátina: 1 es el más gastado.
    polished: float    # Rugosidad del metal pulido, del mate y del esmalte.
    matte: float
    enamel: float
    lift: float = 0.0  # Segundo nivel del relieve: cuánto se separa la nutria del fondo.
    metal: float = 1.0  # Bajo 1, conserva color propio donde no hay nada claro que reflejar.


FINISHES = {f.key: f for f in (
    Finish("none", "Sin rango", 0, "A0968A", "776E63", "564E45", "332D27", "8E8579", 1.0, 0.55, 0.68, 0.42),
    Finish("bronze", "Bronce", 1, "CF9670", "967058", "6B4A38", "3A271D", "B4866A", 1.0, 0.42, 0.60, 0.24),
    Finish("silver", "Plata", 2, "E4E7EA", "AEB5BB", "757D84", "42484E", "C9CED2", 0.7, 0.30, 0.50, 0.17),
    Finish("gold", "Oro", 3, "FBD58C", "D2A352", "966D30", "6B4B20", "E9B658", 0.45, 0.24, 0.48, 0.13),
    Finish("platinum", "Platino", 4, "E4F1FF", "8FAFD2", "5B7BA0", "2A405C", "D2E3F5", 0.22, 0.25, 0.46, 0.06, 2.0, 0.88),
    Finish("diamond", "Diamante", 5, "CDF0F8", "5A9BB0", "2F6C80", "123C4A", "B4E2EE", 0.06, 0.24, 0.42, 0.05, 2.3, 0.86),
    Finish("elite", "Élite", 6, "~1.0", "~0.75", "~0.4", "~0.07", "~0.95", 0.04, 0.27, 0.40, 0.05, 2.6, 0.82),
)}
