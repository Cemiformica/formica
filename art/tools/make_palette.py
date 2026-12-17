# Genera la textura paleta de Formica (paleta B, D-292/D-293): 128×128 px, rejilla de 16×16 cuadritos de 8 px.
# Mitad izquierda (columnas 0-7): filas 0-7 = la paleta de siempre, SIN CAMBIOS; filas 8-15 = ocho familias nuevas.
# Mitad derecha (columnas 8-15): los mismos colores con el acabado contrario (mate <-> pulido): col + 8.
# Uso: python make_palette.py palette.png vista_previa.png [palette_surface.png]
# El tercer archivo (opcional) es el mapa de superficie (D-105): para cada cuadrito, R = metálico y G = rugosidad
# (0 = espejo, 255 = mate). Lo usa el material compartido palette.tres en Godot.
from PIL import Image, ImageDraw
import sys

OLD = [
    ("madera",            ["f2d29b","e6b877","d49a55","b97d3f","9a6230","7a4a24","5a3519","3d2410"]),
    ("piedra y arena",    ["f3ead6","e2d5b8","cdbd9b","b4a381","978a6c","7a6f58","5d5545","403b31"]),
    ("verdes",            ["d9f08a","b5e061","8ccb45","66b03a","4a9234","357429","25561f","173a15"]),
    ("cobre | malaquita", ["f6b07a","e88a4e","cf6a32","a94e24","7ee0b0","3fbf8a","1f8f66","11604a"]),
    ("arcilla y tierra",  ["e9a585","d4835f","b8673f","9a5232","7c4128","a07a5a","7d5c42","5a412e"]),
    ("grises del Nexo",   ["e6e6e3","c4c4c0","a1a19d","7f807d","60615f","444543","2c2d2c","1a1a1a"]),
    ("ámbar y fuego",     ["fff2b0","ffd76a","ffb83a","ff9420","f06a12","d94410","a82a0c","6e1808"]),
    ("agua y cristal",    ["d8f4fa","9fe3f0","5cc3dd","2f97c0","1f6c94","b8c8d4","8aa3b8","5c7488"]),
]
NEW = [
    ("hierro forjado",    ["8d9399","71777d","585d63","43474c","32363b","24272b","181a1d","0f1012"]),
    ("óxido y chatarra",  ["e3a475","c97e48","ab5d2e","8d4527","703520","58291b","3f1d13","2b130c"]),
    ("latón",             ["fff0b8","f4d97a","e0b94a","c79a2e","a67c1f","836016","60460f","402e09"]),
    ("madera curtida",    ["cfa97f","b58f64","99734d","7d5b3c","644831","4d3725","38271b","251a11"]),
    ("quitina lacada",    ["e0735a","c4533a","a53c2b","86291f","691c1a","4e1414","350d0d","200808"]),
    ("paja y fibras",     ["fbf0c8","f0dca0","e2c77a","cfae5a","b4903f","8f7030","6a5324","473818"]),
    ("esmaltes",          ["f7f3e8","f2c230","e4572e","3a86c8","2a9d8f","6a4c93","c7366f","2b2d42"]),
    ("musgos secos",      ["cdd394","aeb672","8f995a","717c47","57623b","434c2f","303723","1f2418"]),
]
ROWS = OLD + NEW

# Acabados (metálico, rugosidad)
MATTE = (0.0, 0.8)
POLISH = (0.0, 0.25)       # barniz: lo mate con brillo
METAL = (0.35, 0.38)       # grises del Nexo
COPPER = (0.55, 0.28)
CRYSTAL = (0.0, 0.15)
FIRE = (0.0, 0.5)
AMBER_GLOSS = (0.0, 0.1)   # sesión 43: ámbar pulido (resina), la mitad derecha de la fila 6
IRON = (0.6, 0.5)          # hierro forjado: metal oscuro, algo áspero
RUST = (0.25, 0.8)         # óxido: casi mate, un resto de metal
BRASS = (0.7, 0.3)
LACQUER = (0.0, 0.12)
ENAMEL = (0.0, 0.2)
DRY = (0.0, 0.9)           # paja y musgo: lo más mate
FROSTED = (0.0, 0.6)       # cristal esmerilado
SATIN_METAL = (0.2, 0.7)   # metal mate
SOLAR_GLASS = (0.45, 0.05)  # sesión 58 (César): células de la placa solar, cristal azul con mucho reflejo (fila 7, col 4)


def surface(row: int, col: int) -> tuple:
    if row == 5: return METAL
    if row == 3: return COPPER if col < 4 else CRYSTAL
    if row == 7: return SOLAR_GLASS if col == 4 else CRYSTAL
    if row == 6: return FIRE
    if row < 8: return MATTE
    return {8: IRON, 9: RUST, 10: BRASS, 11: MATTE, 12: LACQUER, 13: DRY, 14: ENAMEL, 15: DRY}[row]


def alt_surface(row: int, col: int) -> tuple:
    """Acabado contrario (cols 8-15): lo mate sale pulido y lo brillante sale mate."""
    if row == 6: return AMBER_GLOSS   # sesión 43: antes repetía el fuego; nadie la usaba y ahora es la de la resina
    if row == 7: return FROSTED       # sesión 58: el cristal de la placa solar tiene metal, pero su contrario sigue esmerilado
    base = surface(row, col)
    if base[0] >= 0.2:                    # metales -> metal mate
        return SATIN_METAL
    if base[1] <= 0.3:                    # cristal, lacas, esmaltes -> esmerilado
        return FROSTED
    return POLISH                          # mates -> pulido


img = Image.new("RGB", (128, 128))
d = ImageDraw.Draw(img)
for r, (_, cols) in enumerate(ROWS):
    for c, h in enumerate(cols):
        for cc in (c, c + 8):             # la mitad derecha repite el color
            d.rectangle([cc*8, r*8, cc*8+7, r*8+7], fill="#"+h)
img.save(sys.argv[1])

S = 24
prev = Image.new("RGB", (16*S + 190, 16*S), "white")
pd = ImageDraw.Draw(prev)
prev.paste(img.resize((16*S, 16*S), Image.NEAREST), (0, 0))
for r, (name, _) in enumerate(ROWS):
    pd.text((16*S + 10, r*S + S//2 - 6), f"{r:>2}  {name}" + ("   (nueva)" if r >= 8 else ""), fill="black")
pd.line([(8*S, 0), (8*S, 16*S)], fill="white", width=2)
pd.line([(0, 8*S), (16*S, 8*S)], fill="white", width=2)
prev.save(sys.argv[2])

if len(sys.argv) > 3:
    surf = Image.new("RGB", (128, 128))
    sd = ImageDraw.Draw(surf)
    for r in range(16):
        for c in range(8):
            for cc, fn in ((c, surface), (c + 8, alt_surface)):
                m, ro = fn(r, c)
                sd.rectangle([cc*8, r*8, cc*8+7, r*8+7], fill=(round(m*255), round(ro*255), 255))
    surf.save(sys.argv[3])
