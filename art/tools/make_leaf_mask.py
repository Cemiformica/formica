# Máscara de racimos de hojas para las copas de los robles (sesión 60, D-5xx; César: opción B1, «imágenes generadas por
# script»). No es una textura pintada: es una SILUETA en blanco y negro que el shader de la naturaleza usa para recortar
# las tarjetas de hojas; el color sigue saliendo de la paleta (Guía de arte, regla de máscaras).
#   A (alfa)  = forma: 1 dentro de una hoja, 0 fuera (el shader recorta en 0,5).
#   R = G = B = matiz de cada hoja (0,72–1): unas hojas algo más oscuras que otras y el nervio central marcado, para
#               que el racimo no se vea plano. El shader lo multiplica por el color de la paleta.
# Atlas de 2 × 2 racimos distintos (cada tarjeta usa uno). Cada racimo nace abajo en el centro (donde la tarjeta se
# apoya en la bola) y se abre en abanico hacia arriba, con hojas de juguete: óvalo con punta, borde limpio.
# Borde «de distancia» (sesión 60; César: de muy cerca, el borde de las hojas salía en escalera): el alfa no pasa de 0 a 1 en
# un píxel, sino en EDGE_RAMP píxeles a cada lado, según lo lejos que esté cada punto del borde. El recorte en 0,5 da la misma
# forma, pero al ampliarla de cerca el borde sale curvo y limpio (y de lejos, al promediarse, no adelgaza tanto).
# Uso: python make_leaf_mask.py [salida.png]   (por defecto, assets/textures/leaf_clusters.png)
# Necesita cairocffi, numpy, scipy y Pillow.
# Dónde tocar: las constantes de abajo. Cambiar SEED da otros racimos con la misma receta.

import math
import random
import sys

import cairocffi as cairo
import numpy as np
from scipy import ndimage
from PIL import Image

SIZE = 2048                 # lado del atlas en píxeles
CELLS = 2                   # racimos por lado
SEED = 60
LEAVES = (22, 28)           # hojas por racimo (mínimo, máximo)
LEAF_LENGTH = (0.24, 0.34)  # largo de cada hoja, en lados de casilla
LEAF_WIDTH = 0.62           # ancho / largo
FAN = 190.0                 # grados del abanico (0 = todas hacia arriba)
REACH = 0.48                # hasta dónde llegan las puntas desde el centro de la casilla (en lados)
MARGIN = 0.03               # margen libre en el borde de cada casilla (evita que se cuelen vecinas al alejarse)
SHADE = (0.72, 1.0)         # matiz de cada hoja (oscura, clara)
MIDRIB = 0.80               # matiz del nervio central respecto al de su hoja (1 = sin nervio)
MIDRIB_WIDTH = 0.035        # ancho del nervio, en largos de hoja
FILL = 0.86                 # color de lo transparente lejos de las hojas
EDGE_RAMP = 8.0             # píxeles (a SIZE) que tarda el alfa en ir de 0,5 a 0 por fuera y de 0,5 a 1 por dentro
# Sesión 61 (pinos con tarjetas): la mitad derecha del atlas lleva ramitas de agujas, también 2 × 2. El atlas pasa a
# 2·SIZE × SIZE; los racimos de roble salen idénticos en la mitad izquierda (mismo azar y mismo orden).
NEEDLE_SEED = 61
TWIG_SIDES = (3, 3)         # ramitas laterales por lado del tallo (mínimo, máximo)
TWIG_ANGLE = (58.0, 74.0)   # grados con que salen las ramitas del tallo
NEEDLE_LENGTH = (0.075, 0.095)  # largo de cada aguja, en lados de casilla
NEEDLE_WIDTH = 0.026        # grueso de la aguja, en lados de casilla (gruesa, de juguete: si no, de lejos se pierde)
NEEDLE_STEP = 0.024         # separación entre agujas a lo largo de una ramita
NEEDLE_FORWARD = 48.0       # grados que se inclinan las agujas hacia la punta de su ramita
STEM_WIDTH = 0.022          # grueso del tallo y de las ramitas


def leaf_path(ctx, length: float, width: float) -> None:
    # Hoja de juguete apoyada en (0, 0) y con la punta en (0, -length): óvalo con la punta algo marcada.
    w = width * 0.5
    ctx.move_to(0.0, 0.0)
    ctx.curve_to(w * 1.25, -length * 0.15, w * 1.1, -length * 0.75, 0.0, -length)
    ctx.curve_to(-w * 1.1, -length * 0.75, -w * 1.25, -length * 0.15, 0.0, 0.0)
    ctx.close_path()


def cluster(ctx, x0: float, y0: float, cell: float, rng: random.Random) -> None:
    root = (x0 + cell * 0.5, y0 + cell * 0.92)          # donde nace el racimo (abajo en el centro)
    centre = (x0 + cell * 0.5, y0 + cell * 0.5)
    count = rng.randint(*LEAVES)
    leaves = []
    tries = 0
    while len(leaves) < count and tries < count * 40:
        tries += 1
        # Ángulo en el abanico (0 = arriba) y base repartida entre la raíz y el centro, para que el racimo se llene.
        angle = math.radians(rng.uniform(-FAN * 0.5, FAN * 0.5))
        t = rng.uniform(0.0, 1.0) ** 1.1
        bx = root[0] + (centre[0] - root[0]) * t + rng.uniform(-0.16, 0.16) * cell * (0.4 + t)
        by = root[1] + (centre[1] - root[1]) * t * 1.15
        length = rng.uniform(*LEAF_LENGTH) * cell * (1.0 - 0.25 * t)
        tip = (bx + math.sin(angle) * length, by - math.cos(angle) * length)
        # Que la hoja entera (punta y lados) quede dentro de la casilla y del alcance.
        if math.dist(tip, centre) > REACH * cell:
            continue
        m = (MARGIN + LEAF_WIDTH * 0.3 * length / cell) * cell
        if not (x0 + m < tip[0] < x0 + cell - m and y0 + m < tip[1] < y0 + cell - m):
            continue
        leaves.append((bx, by, angle, length, rng.uniform(*SHADE)))
    # Primero las de abajo y de los lados (detrás), luego las del centro y arriba (delante).
    leaves.sort(key=lambda l: -abs(l[2]))
    for bx, by, angle, length, shade in leaves:
        ctx.save()
        ctx.translate(bx, by)
        ctx.rotate(angle)
        leaf_path(ctx, length, length * LEAF_WIDTH)
        ctx.set_source_rgba(shade, shade, shade, 1.0)
        ctx.fill()
        # Nervio central: una línea algo más oscura desde la base hasta casi la punta.
        ctx.move_to(0.0, -length * 0.05)
        ctx.line_to(0.0, -length * 0.8)
        ctx.set_line_width(length * MIDRIB_WIDTH)
        ctx.set_line_cap(cairo.LINE_CAP_ROUND)
        r = shade * MIDRIB
        ctx.set_source_rgba(r, r, r, 1.0)
        ctx.stroke()
        ctx.restore()


def _twig(ctx, x: float, y: float, angle: float, length: float, cell: float, shade: float, rng: random.Random) -> None:
    # Ramita recta de (x, y) hacia `angle` (0 = arriba) con agujas a los dos lados, cada vez más cortas hacia la punta.
    dx, dy = math.sin(angle), -math.cos(angle)
    ctx.move_to(x, y)
    ctx.line_to(x + dx * length, y + dy * length)
    ctx.set_line_width(STEM_WIDTH * cell)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    s = shade * 0.82
    ctx.set_source_rgba(s, s, s, 1.0)
    ctx.stroke()
    steps = max(2, int(length / (NEEDLE_STEP * cell)))
    for k in range(1, steps + 1):
        t = k / (steps + 0.5)
        px, py = x + dx * length * t, y + dy * length * t
        for side in (-1.0, 1.0):
            a = angle + side * math.radians(NEEDLE_FORWARD + rng.uniform(-8.0, 8.0))
            nl = rng.uniform(*NEEDLE_LENGTH) * cell * (1.0 - 0.45 * t)
            ctx.move_to(px, py)
            ctx.line_to(px + math.sin(a) * nl, py - math.cos(a) * nl)
            ctx.set_line_width(NEEDLE_WIDTH * cell * (1.0 - 0.3 * t))
            v = shade * rng.uniform(0.9, 1.05)
            ctx.set_source_rgba(v, v, v, 1.0)
            ctx.stroke()


def needle_cluster(ctx, x0: float, y0: float, cell: float, rng: random.Random) -> None:
    # Ramita de abeto: un tallo que nace abajo en el centro y sube algo torcido, con ramitas a los dos lados
    # (alternas, más cortas hacia arriba). Como los racimos de roble, nace donde la tarjeta se apoya en el pino.
    root = (x0 + cell * 0.5, y0 + cell * 0.93)
    lean = math.radians(rng.uniform(-8.0, 8.0))
    stem = cell * 0.74
    m = MARGIN * cell + NEEDLE_LENGTH[1] * cell
    sides = rng.randint(*TWIG_SIDES)
    twigs = []
    for k in range(sides * 2):
        t = 0.18 + 0.62 * (k / (sides * 2 - 1))
        side = -1.0 if k % 2 == 0 else 1.0
        bx = root[0] + math.sin(lean) * stem * t
        by = root[1] - math.cos(lean) * stem * t
        ang = lean + side * math.radians(rng.uniform(*TWIG_ANGLE))
        length = cell * rng.uniform(0.36, 0.42) * (1.0 - 0.5 * t)
        # Recortar para que la punta y sus agujas no salgan de la casilla.
        while length > cell * 0.05:
            tx, ty = bx + math.sin(ang) * length, by - math.cos(ang) * length
            if x0 + m < tx < x0 + cell - m and y0 + m < ty < y0 + cell - m:
                break
            length *= 0.9
        twigs.append((bx, by, ang, length, rng.uniform(*SHADE)))
    # Primero las ramitas de abajo (quedan detrás), luego el tallo con sus agujas.
    for bx, by, ang, length, shade in twigs:
        _twig(ctx, bx, by, ang, length, cell, shade, rng)
    _twig(ctx, root[0], root[1], lean, stem, cell, rng.uniform(0.88, 1.0), rng)


def build(path: str) -> None:
    width = SIZE * 2
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, width, SIZE)
    ctx = cairo.Context(surface)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)
    rng = random.Random(SEED)
    cell = SIZE / CELLS
    for j in range(CELLS):
        for i in range(CELLS):
            cluster(ctx, i * cell, j * cell, cell, rng)
    needle_rng = random.Random(NEEDLE_SEED)
    for j in range(CELLS):
        for i in range(CELLS):
            needle_cluster(ctx, SIZE + i * cell, j * cell, cell, needle_rng)
    surface.flush()
    # Cairo guarda BGRA premultiplicado: se pasa a RGBA normal y lo transparente toma el color FILL.
    data = np.frombuffer(surface.get_data(), dtype=np.uint8).reshape(SIZE, width, 4).astype(np.float32)
    alpha = data[:, :, 3] / 255.0
    grey = np.where(alpha > 0.0, data[:, :, 2] / 255.0 / np.maximum(alpha, 1e-6), FILL)
    # Alfa de distancia: + dentro, - fuera, en píxeles desde el borde.
    inside = alpha >= 0.5
    dist_in = ndimage.distance_transform_edt(inside)
    dist_out, nearest = ndimage.distance_transform_edt(~inside, return_indices=True)
    signed = np.where(inside, dist_in - 0.5, -(dist_out - 0.5))
    ramp = np.clip(0.5 + signed / (2.0 * EDGE_RAMP), 0.0, 1.0)
    # Fuera de las hojas, el matiz de la hoja más cercana (así el borde no se oscurece ni se aclara al ampliarlo).
    grey = np.where(inside, grey, grey[nearest[0], nearest[1]])
    out = np.zeros((SIZE, width, 4), dtype=np.uint8)
    out[:, :, 0] = out[:, :, 1] = out[:, :, 2] = np.clip(grey * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 3] = np.clip(ramp * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(out, "RGBA").save(path)
    print("máscara:", path, f"{width}×{SIZE}, {CELLS * CELLS} racimos de roble y {CELLS * CELLS} ramitas de agujas")


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else "../../assets/textures/leaf_clusters.png")
