# Árbol singular de Isla Alba (C5, hoja `Arbol-singular.md`, D-159): roble-hormiguero enorme y viejo en la cumbre.
# Paso 1, SILUETA: tronco hexagonal torcido con el pie ensanchado, 6 raíces-contrafuerte, ramas maestras, copa en
# tres terrazas separadas de bolas facetadas, guía central, una rama larga hacia el suroeste y dos ramas secas
# quebradas. Inclinado unos 10° al sur: árbol viejo peinado por el viento del mar (norte).
# Paso 2, DETALLE: boca-hornacina al oeste y galerías hexagonales talladas con booleanos (fondo oscuro), setas de
# repisa de quitina lacada, musgo seco al norte. (Las piedras hexagonales delante de la boca se quitaron: estorbaban.)
# Convenciones: origen en el centro de la huella 2 × 2, a ras de suelo; norte = +Y, oeste = −X (la boca irá al oeste).
# Uso: con singular_tree.blend abierto, Editor de texto → abrir → Alt+P (o exec por MCP). Borra y rehace el árbol.
# Dónde tocar: las constantes de medidas y TERRACES; SEED cambia la variante.

import bpy
import bmesh
import math
import random
from mathutils import Matrix, Vector

PALETTE = 128
SWATCH = 8
TEXTURE = "//../../assets/textures/palette.png"
ROOT = "singular_tree"
SEED = 1959

BARK, BARK_DARK, BARK_LIGHT = (0, 5), (0, 6), (0, 4)
DEADWOOD = (0, 2)                     # ramas secas: madera clara
LEAVES = [(2, 2), (2, 3), (2, 4), (2, 5)]
LEAVES_DARK = [(2, 5), (2, 6)]       # bolas de abajo de cada terraza
HOLLOW = (5, 6)                      # fondo de la boca y las galerías: el gris oscuro de los conductos
MOSS = [(15, 2), (15, 3), (15, 4)]  # musgos secos (paleta B)
FUNGUS = [(12, 0), (12, 1), (12, 2)]  # setas de repisa: quitina lacada (paleta B)
MOUTH_W, MOUTH_H, MOUTH_DEPTH = 1.0, 2.0, 0.8   # boca al oeste: ancho, alto y fondo desde la cara del tronco
GALLERIES = [(2.9, 120, 0.16), (3.4, 15, 0.13), (3.9, 250, 0.18), (4.4, 80, 0.12), (5.0, 300, 0.15), (5.5, 200, 0.12)]  # (z, grados, radio)

TRUNK_H = 6.2                         # alto del tronco (m)
TRUNK_RINGS = [(0.0, 1.75), (0.6, 1.45), (1.3, 1.2), (2.6, 1.08), (3.9, 0.96), (5.1, 0.86), (6.2, 0.78)]  # (z, radio)
TRUNK_TWIST = math.radians(7)         # giro de cada anillo: tronco retorcido de árbol viejo
TRUNK_LEAN = Vector((0.15, -1.1, 0.0)) # la punta se va ~1,1 m al sur (unos 10°): el viento del mar viene del norte
ENTRANCE = math.pi                    # la boca, al oeste
ROOTS = 6

# Suavizado (sesión 59, César: formas menos geométricas, como el roble y el pino de `nature_blockout.py`):
# tronco de 10 lados, raíces y ramas de 8, lados suaves (solo se marca lo que dobla más de SHARP_ANGLE) y bolas de la
# copa redondeadas. Las bolas se hacen igual que antes y después se parten: misma forma, mismo sitio y mismos números
# al azar para todo lo demás (ramas, setas, musgo), así no se mueve nada de lo ajustado a mano.
TRUNK_SIDES = 10
TUBE_SIDES = 8
SHARP_ANGLE = 50.0
# Bolas que asomaban a trozos por la cara de su vecina al redondearlas (sesión 59, César: «se atraviesan»): se encogen
# sobre su propio centro, sin moverlas ni tocar los números al azar. (nombre sin el prefijo, factor)
BLOB_SHRINK = {"leaves_0_5": 0.92}


# Terrazas de la copa: (altura del centro, radio del anillo, radio de las bolas, bolas en el anillo, aplastado, desplazamiento)
TERRACES = [
    (8.0, 5.0, 2.4, 11, 0.52, (0.3, -0.5)),    # la de abajo, ancha y plana, como un roble viejo
    (11.4, 3.3, 2.1, 8, 0.56, (-0.3, -0.9)),
    (14.2, 1.6, 1.65, 5, 0.62, (0.2, -1.3)),   # cada terraza más al sur: sigue la inclinación
]
LEADER_TOP = 13.9                     # guía central: el tronco sigue entre las terrazas y se ve en los huecos
NOTCH = math.radians(55)              # escotadura en la terraza de abajo (noreste): silueta asimétrica
LONG_BRANCH = math.radians(-90)       # la rama larga, hacia el sur (hacia donde se inclina): de perfil desde la cuesta y el refugio


def swatch_uv(row: int, col: int) -> Vector:
    return Vector(((col * SWATCH + SWATCH / 2) / PALETTE, 1.0 - (row * SWATCH + SWATCH / 2) / PALETTE))


def get_material():
    mat = bpy.data.materials.get("palette")
    if mat is not None:
        return mat
    img = bpy.data.images.load(TEXTURE, check_existing=True)
    mat = bpy.data.materials.new("palette")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (0, 0)
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.location = (-350, 0)
    tex.image = img
    tex.interpolation = "Closest"
    bsdf.inputs["Roughness"].default_value = 0.8
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def finish(name, bm, color, parent, material, bevel=0.0, organic=False):
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = parent
    for p in mesh.polygons:
        p.use_smooth = True
    if not organic:
        mesh.set_sharp_from_angle(angle=math.radians(SHARP_ANGLE))
    return obj


def prism(sides, r0, r1, z0, z1, angle=0.0):
    bm = bmesh.new()
    bottom, top = [], []
    for i in range(sides):
        a = angle + math.tau * i / sides
        bottom.append(bm.verts.new((r0 * math.cos(a), r0 * math.sin(a), z0)))
        top.append(bm.verts.new((r1 * math.cos(a), r1 * math.sin(a), z1)))
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def bar(p0, p1, r0, r1, sides=6):
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    bm = prism(sides, r0, r1, 0.0, d.length)
    rot = Vector((0.0, 0.0, 1.0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(p0) @ rot, verts=bm.verts)
    return bm


def bezier(p0, p1, p2, p3, steps):
    p0, p1, p2, p3 = (Vector(p) for p in (p0, p1, p2, p3))
    pts = []
    for i in range(steps + 1):
        s = i / steps
        u = 1.0 - s
        pts.append(u * u * u * p0 + 3 * u * u * s * p1 + 3 * u * s * s * p2 + s * s * s * p3)
    return pts


def tube(points, radii, sides=TUBE_SIDES):
    # Tubo continuo por una curva: anillos que siguen la dirección y comparten vértices, sin juntas a la vista.
    bm = bmesh.new()
    rings = []
    prev_n = None
    last = len(points) - 1
    for i, p in enumerate(points):
        tangent = (points[min(i + 1, last)] - points[max(i - 1, 0)]).normalized()
        if prev_n is None:
            ref = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.9 else Vector((1.0, 0.0, 0.0))
            n = tangent.cross(ref).normalized()
        else:
            n = (prev_n - tangent * prev_n.dot(tangent)).normalized()
        prev_n = n
        b = tangent.cross(n)
        r = radii[i]
        rings.append([bm.verts.new(p + (n * math.cos(a) + b * math.sin(a)) * r)
                      for a in (math.tau * k / sides for k in range(sides))])
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def blob(center, radius, squash, rng, jitter=0.1, round_off=True):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(rng.uniform(0, math.tau), 3, "Z"))
    for v in bm.verts:
        v.co *= 1.0 + rng.uniform(-jitter, jitter)
        v.co.z *= squash
    if round_off:
        # Sesión 59: cada cara se parte en cuatro y los puntos nuevos salen hacia fuera (de 20 a 80 triángulos).
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=1.0)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    return bm


def lean_at(z):
    return TRUNK_LEAN * (z / TRUNK_H)


def trunk(root, mat):
    # Anillos hexagonales girados poco a poco y con la punta desplazada: retorcido y viejo.
    bm = bmesh.new()
    rings = []
    for k, (z, r) in enumerate(TRUNK_RINGS):
        off = lean_at(z)
        ring = []
        for i in range(TRUNK_SIDES):
            a = ENTRANCE + math.pi / TRUNK_SIDES + math.tau * i / TRUNK_SIDES + TRUNK_TWIST * k
            ring.append(bm.verts.new((off.x + r * math.cos(a), off.y + r * math.sin(a), z)))
        rings.append(ring)
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    for a, b in zip(rings, rings[1:]):
        for i in range(TRUNK_SIDES):
            j = (i + 1) % TRUNK_SIDES
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    finish(ROOT + "_trunk", bm, BARK, root, mat)


ROOT_STEPS = 7                        # tramos de cada raíz (más = curva más suave)


ROOT_CURVES = {}                      # raíz -> (puntos, radios), para poner el musgo encima
ROOT_CUT_GROW = 0.03                  # m que el cortador de las raíces sobresale del de la boca (evita planos coincidentes)
MOUTH_ROOT_ANGLE = math.radians(45)   # las dos raíces de la boca, a 45° del oeste


def roots(root, mat, rng):
    # Contrafuertes en arco: nacen metidos en el tronco, salen casi en horizontal, se arquean y bajan a hundirse en el
    # suelo. Un solo tubo por raíz, sin juntas. Las dos de la boca salen de los COSTADOS del tronco y se curvan hacia
    # delante como dos brazos, para no cruzar el hueco.
    ROOT_CURVES.clear()
    for k in range(ROOTS):
        mouth = k in (0, ROOTS - 1)
        if mouth:
            s = -1.0 if k == 0 else 1.0
            big = 1.15
            def at(ang, dist, z):
                a = ENTRANCE - s * ang
                return Vector((math.cos(a) * dist, math.sin(a) * dist, z))
            # A medida (César): nace en el eje del tronco a ~2 m (el arranque nunca asoma por detrás), sale por la cara
            # oeste pegada al borde de la boca y se arquea hasta el suelo. Lo que coincida con el hueco lo talla la boca.
            pts = bezier(lean_at(2.1) + Vector((0, 0, 2.1)), at(math.radians(60), 0.75, 1.8),
                         at(MOUTH_ROOT_ANGLE - math.radians(3), 2.3, 1.2), at(MOUTH_ROOT_ANGLE - math.radians(9), 3.6, -0.4), ROOT_STEPS + 1)
        else:
            a = ENTRANCE + math.pi / ROOTS + math.tau * k / ROOTS + rng.uniform(-0.12, 0.12)
            d = Vector((math.cos(a), math.sin(a), 0.0))
            big = rng.uniform(0.85, 1.0)
            pts = bezier(d * 0.05 + Vector((0, 0, 1.4 * big)),          # nace en el eje del tronco, en el pie: la tapa queda dentro
                         d * 1.4 * big + Vector((0, 0, 1.35 * big)),    # sale casi en horizontal
                         d * 2.5 * big + Vector((0, 0, 0.8 * big)),     # arco bajo y ancho, de contrafuerte
                         d * 3.3 * big + Vector((0, 0, -0.4)), ROOT_STEPS)
        r0 = 0.48 if mouth else 0.62
        steps = len(pts) - 1
        radii = [(r0 - (r0 - 0.18) * (i / steps) ** 0.8) * big for i in range(steps + 1)]
        ROOT_CURVES[k] = (pts, radii)
        finish("%s_root_%d" % (ROOT, k), tube(pts, radii), BARK, root, mat)   # mismo color que el tronco: sin costura


def kinked(name, points, r0, r1, color, root, mat, sides=TUBE_SIDES, bevel=0.0):
    # Rama de varios tramos: cada codo cambia de dirección (ramas viejas, quebradas).
    n = len(points) - 1
    for k in range(n):
        ra = r0 + (r1 - r0) * k / n
        rb = r0 + (r1 - r0) * (k + 1) / n
        finish("%s_%d" % (name, k), bar(points[k], points[k + 1], ra, rb, sides), color, root, mat, bevel)


def leader_points():
    top = Vector((0, 0, TRUNK_H - 0.3)) + lean_at(TRUNK_H)
    t1, t2 = TERRACES[1], TERRACES[2]
    return [top,
            Vector((t1[5][0] * 0.6, t1[5][1] * 0.6, 9.8)) + lean_at(TRUNK_H),
            Vector((t2[5][0], t2[5][1], LEADER_TOP)) + lean_at(TRUNK_H)]


def point_at(pts, z):
    # Punto de la guía central a una altura (entre sus codos, en línea recta).
    z = min(max(z, pts[0].z), pts[-1].z)
    for a, b in zip(pts, pts[1:]):
        if a.z <= z <= b.z:
            return a.lerp(b, (z - a.z) / max(b.z - a.z, 1e-6))
    return pts[-1].copy()


# Ramas que sostienen las bolas de cada terraza: (altura de salida bajo la bola, radio al salir, radio al final)
TERRACE_BRANCH = [(2.3, 0.42, 0.16), (1.9, 0.3, 0.12), (1.4, 0.22, 0.09)]
# Torceduras de las ramas (sesión 38, César: las de arriba y la larga eran demasiado rectas). Llevan su propia semilla, así
# el resto del árbol (bolas, musgo, setas) sale igual que antes. Cuánto se aparta cada codo (fracción del largo).
WIGGLE_SEED = SEED + 38
LIMB_WIGGLE = (0.1, 0.2)
LONG_WIGGLE = 0.45                    # m de lado y la mitad arriba o abajo, en cada tramo de la rama larga
# Ramas que no se montan (sesión 38, César: dos se solapaban): si a media rama una queda a menos de LIMB_CLEARANCE veces la
# suma de sus radios de otra que va casi en la misma dirección (menos de LIMB_CLASH_DEGREES), sale LIMB_RETRY_RISE m más
# arriba de la guía y se vuelve a probar.
LIMB_CLEARANCE = 1.8
LIMB_CLASH_DEGREES = 35
LIMB_RETRY_RISE = 0.55
# Ramas cuyo extremo se sube unos metros para que no asome un trocito entre dos bolas de hojas (sesión 53, César: «esa rama
# un poco atravesada no queda bien»). Clave: número de bola (el último número del nombre `limb_T_K`); valor: metros hacia arriba.
LIMB_END_LIFT = {8: 0.6}


def wiggly(p0, p1, wiggle, rng, steps=4):
    # Curva en S de p0 a p1: dos puntos de control apartados hacia lados distintos (uno más que otro) y algo hacia arriba.
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    length = d.length
    axis = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.3, 0.3)))
    perp = d.cross(axis)
    if perp.length < 1e-4:
        perp = d.cross(Vector((0, 0, 1)))
    perp.normalize()
    c1 = p0 + d * 0.33 + perp * length * rng.uniform(*wiggle) + Vector((0, 0, length * 0.06))
    c2 = p0 + d * 0.66 - perp * length * rng.uniform(*wiggle) * 0.6 + Vector((0, 0, length * rng.uniform(-0.03, 0.08)))
    return bezier(p0, c1, c2, p1, steps)


def branches(root, mat, rng, blobs):
    # Guía central con horquilla en lo alto del tronco, y una rama por cada bola de fuera de la copa, que sale de la
    # guía, se tuerce en S y acaba metida dentro de su bola: ninguna bola flota.
    wiggle = random.Random(WIGGLE_SEED)
    leader = leader_points()
    kinked(ROOT + "_leader", leader, 0.62, 0.2, BARK, root, mat)
    made = []   # (mitad, dirección, radio) de las ramas ya hechas
    for k, (t, c, rr) in enumerate(blobs):
        drop, r0, r1 = TERRACE_BRANCH[t]
        base_z = c.z - drop + rng.uniform(-0.3, 0.3)
        for attempt in range(5):
            anchor = point_at(leader, base_z + attempt * LIMB_RETRY_RISE)
            end = c - (c - anchor).normalized() * rr * 0.3 - Vector((0, 0, 0.15)) + Vector((0, 0, LIMB_END_LIFT.get(k, 0.0)))
            pts = wiggly(anchor, end, LIMB_WIGGLE, wiggle)
            mid = pts[len(pts) // 2]
            heading = (end - anchor).normalized()
            if not any((mid - m).length < (r0 + mr) * LIMB_CLEARANCE and
                       math.degrees(heading.angle(md)) < LIMB_CLASH_DEGREES for m, md, mr in made):
                break
        made.append((mid, heading, r0))
        finish("%s_limb_%d_%d" % (ROOT, t, k), tube(pts, [r0 + (r1 - r0) * i / (len(pts) - 1) for i in range(len(pts))]),
               BARK, root, mat)
    # Rama larga: sale más baja, por debajo de la copa, y asoma por debajo de la terraza de abajo con su penacho.
    start = Vector((0, 0, 4.2)) + lean_at(4.2)
    d = Vector((math.cos(LONG_BRANCH), math.sin(LONG_BRANCH), 0.0))
    side = Vector((-d.y, d.x, 0.0))
    pts = bezier(start, start + d * 3.2 + side * 0.6 + Vector((0, 0, 0.9)), start + d * 6.2 - side * 0.5 + Vector((0, 0, 0.9)),
                 start + d * 8.4 + Vector((0, 0, 1.9)), 8)
    # Torcida: cada punto de dentro se aparta de lado (alternando, con un poco de azar) y algo arriba o abajo; los extremos
    # se quedan (sale del tronco y llega al penacho como antes).
    for i in range(1, len(pts) - 1):
        sway = (1 if i % 2 else -1) * wiggle.uniform(0.5, 1.0) * LONG_WIGGLE
        pts[i] = pts[i] + side * sway + Vector((0, 0, wiggle.uniform(-0.5, 0.5) * LONG_WIGGLE))
    finish(ROOT + "_long", tube(pts, [0.5 - 0.37 * i / (len(pts) - 1) for i in range(len(pts))]), BARK, root, mat)
    end = pts[-1]
    for k, (dx, dy, dz, r) in enumerate(((0.0, 0.0, 0.45, 1.55), (1.0, -0.5, -0.05, 1.15), (-0.9, 0.4, 0.15, 1.1),
                                         (0.1, 0.9, 0.3, 1.0))):
        finish("%s_long_leaves_%d" % (ROOT, k), blob(end + Vector((dx, dy, dz)), r, 0.55, rng), LEAVES[k % 3 + 1], root, mat, organic=True)
    # Ramas secas: salen de lado entre las terrazas, gruesas y quebradas, en el lado oeste (lo que ve quien llega).
    # (ángulo, altura de salida, subida, largo). La primera sale por el hueco entre las dos terrazas de abajo y es más
    # larga, para que se vea entera (César: casi no asomaba de las hojas y parecía un fallo).
    for k, (a, h0, rise, length) in enumerate(((math.radians(165), 9.5, 0.4, 1.55), (math.radians(205), 12.9, 0.9, 1.0))):
        d = Vector((math.cos(a), math.sin(a), 0.0))
        side = Vector((-d.y, d.x, 0.0))
        p0 = point_at(leader, h0) + d * 0.2
        pts = [p0, p0 + d * 2.2 * length + side * 0.5 + Vector((0, 0, 0.6 * rise)),
               p0 + d * 3.6 * length - side * 0.3 + Vector((0, 0, 1.4 * rise)),
               p0 + d * 4.6 * length + side * 0.4 + Vector((0, 0, 2.4 * rise))]
        kinked("%s_dead_%d" % (ROOT, k), pts, 0.26, 0.07, DEADWOOD, root, mat, sides=5)
        fork = pts[1]
        kinked("%s_dead_%d_fork" % (ROOT, k), [fork, fork + d * 0.6 + side * 0.7 + Vector((0, 0, 0.9)), fork + d * 0.8 + side * 1.2 + Vector((0, 0, 1.5))],
               0.11, 0.04, DEADWOOD, root, mat, sides=5)


def canopy(root, mat, rng):
    # Cada terraza: una bola central, un anillo interior que la llena y el anillo de fuera. Devuelve las bolas de fuera
    # (terraza, centro, radio) para que cada una tenga su rama.
    outer = []
    for t, (z, ring, r, count, squash, (ox, oy)) in enumerate(TERRACES):
        center = Vector((ox, oy, z)) + lean_at(TRUNK_H)
        finish("%s_leaves_%d_c" % (ROOT, t), blob(center + Vector((0, 0, 0.1)), r * 1.05, squash, rng), LEAVES[1], root, mat, organic=True)
        inner = max(3, count // 2)
        start = rng.uniform(0, math.tau)
        for k in range(inner):
            a = start + math.tau * (k + 0.5) / inner
            c = center + Vector((math.cos(a) * ring * 0.5, math.sin(a) * ring * 0.5, rng.uniform(-0.1, 0.35)))
            finish("%s_leaves_%d_in_%d" % (ROOT, t, k), blob(c, r * 0.95, squash, rng), rng.choice(LEAVES), root, mat, organic=True)
        for k in range(count):
            a = start + math.tau * k / count + rng.uniform(-0.2, 0.2)
            if t == 0 and abs((a - NOTCH + math.pi) % math.tau - math.pi) < 0.4:
                continue   # escotadura
            rr = r * rng.uniform(0.9, 1.15)
            dz = rng.uniform(-0.45, 0.25)
            c = center + Vector((math.cos(a) * ring, math.sin(a) * ring, dz))
            color = rng.choice(LEAVES_DARK) if dz < -0.15 else rng.choice(LEAVES)
            finish("%s_leaves_%d_%d" % (ROOT, t, k), blob(c, rr, squash, rng), color, root, mat, organic=True)
            outer.append((t, c, rr))
    top = Vector(TERRACES[-1][5] + (TERRACES[-1][0] + 1.0,)) + lean_at(TRUNK_H)
    finish(ROOT + "_leaves_top", blob(top, 1.2, 0.7, rng), LEAVES[0], root, mat, organic=True)
    return outer


def trunk_radius(z):
    pts = TRUNK_RINGS
    for (z0, r0), (z1, r1) in zip(pts, pts[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return pts[-1][1]


def paint(bm, color):
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = swatch_uv(*color)


def carve(targets, cutter_bm, mat, wall_color=None):
    # Booleano exacto: resta el cortador a cada objeto. Las caras nuevas toman el color del cortador (fondo oscuro).
    paint(cutter_bm, HOLLOW)
    me = bpy.data.meshes.new("cutter")
    cutter_bm.to_mesh(me)
    cutter_bm.free()
    me.materials.append(mat)
    cutter = bpy.data.objects.new("cutter", me)
    bpy.context.collection.objects.link(cutter)
    for obj in targets:
        mod = obj.modifiers.new("carve", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.solver = "EXACT"
        mod.object = cutter
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    for obj in targets:
        new = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
        old = obj.data
        obj.modifiers.clear()
        obj.data = new
        name = old.name
        bpy.data.meshes.remove(old)
        new.name = name
        for p in new.polygons:
            p.use_smooth = True
        if wall_color is not None:
            # Las paredes nuevas del corte (color del hueco) pasan a otro color: así la pared de la raíz, que queda a la
            # vista junto a la boca, es corteza y no una mancha negra.
            uvl = new.uv_layers.active
            hollow = swatch_uv(*HOLLOW)
            bark = swatch_uv(*wall_color)
            for p in new.polygons:
                if (uvl.data[p.loop_indices[0]].uv - hollow).length < 1e-4:
                    for li in p.loop_indices:
                        uvl.data[li].uv = bark
        new.set_sharp_from_angle(angle=math.radians(SHARP_ANGLE))
    bpy.data.objects.remove(cutter, do_unlink=True)
    bpy.data.meshes.remove(me)


def mouth_cutter():
    # Arco con remate de medio hexágono, a lo largo de X: entra por la cara oeste del tronco.
    bm = bmesh.new()
    w, h = MOUTH_W / 2, MOUTH_H
    y0 = lean_at(1.0).y
    profile = [(-w, 0.12), (w, 0.12), (w, h * 0.7), (w * 0.5, h), (-w * 0.5, h), (-w, h * 0.7)]
    face_x = -trunk_radius(1.0) * math.cos(math.pi / TRUNK_SIDES)   # cara del tronco (sesión 59: 10 lados)
    xs = (face_x - 2.0, face_x + MOUTH_DEPTH)
    rings = [[bm.verts.new((x, y0 + y, z)) for (y, z) in profile] for x in xs]
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[1])))
    n = len(profile)
    for k in range(n):
        j = (k + 1) % n
        bm.faces.new((rings[0][k], rings[1][k], rings[1][j], rings[0][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def gallery_cutters(bm):
    for z, deg, r in GALLERIES:
        a = math.radians(deg)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        c = lean_at(z) + Vector((0, 0, z))
        rad = trunk_radius(z) * math.cos(math.pi / TRUNK_SIDES)
        g = bar(c + d * (rad - 0.35), c + d * (rad + 0.6), r, r, 6)
        for v in g.verts:
            bm.verts.new(v.co)
        # (se copian las caras abajo)
        offset = len(bm.verts) - len(g.verts)
        bm.verts.ensure_lookup_table()
        g.verts.index_update()
        for f in g.faces:
            bm.faces.new([bm.verts[offset + v.index] for v in f.verts])
        g.free()


def details(root, mat, rng):
    trunk_obj = bpy.data.objects[ROOT + "_trunk"]
    cut = mouth_cutter()
    gallery_cutters(cut)
    # Talla también todas las raíces: nacen dentro del tronco y, si no, asomarían dentro del hueco. Las raíces se tallan con
    # un cortador algo más grande (ROOT_CUT_GROW): con el mismo, la pared de la raíz y la del tronco quedaban en el mismo
    # plano y parpadeaban dentro de la boca (sesión 53, César).
    cut_roots = cut.copy()
    bmesh.ops.recalc_face_normals(cut_roots, faces=cut_roots.faces)
    cut_roots.normal_update()
    for v in cut_roots.verts:
        v.co += v.normal * ROOT_CUT_GROW
    carve([trunk_obj], cut, mat)
    carve([bpy.data.objects["%s_root_%d" % (ROOT, k)] for k in range(ROOTS)], cut_roots, mat, wall_color=BARK)
    # Setas de repisa: hexágonos planos medio metidos en el tronco, en grupos de dos o tres.
    for g, (z, deg) in enumerate(((2.4, 60), (3.6, 230), (4.8, 330))):
        for k in range(rng.choice((2, 3))):
            a = math.radians(deg + rng.uniform(-14, 14))
            zz = z + k * 0.28 + rng.uniform(-0.05, 0.05)
            d = Vector((math.cos(a), math.sin(a), 0.0))
            r = rng.uniform(0.22, 0.34)
            c = lean_at(zz) + Vector((0, 0, zz)) + d * (trunk_radius(zz) * 0.9 + r * 0.55)
            shelf = prism(6, r, r * 0.8, -0.05, 0.05, angle=rng.uniform(0, 1))
            bmesh.ops.translate(shelf, vec=c, verts=shelf.verts)
            finish("%s_fungus_%d_%d" % (ROOT, g, k), shelf, rng.choice(FUNGUS), root, mat, 0.012)
    # Musgo seco: gorros medio hundidos encima de las raíces (siguen su curva): dos en las del norte, donde da menos
    # el sol, y uno en las demás (César: que se vea desde todos los lados). Y al pie del tronco por el norte.
    k = 0
    for i, (pts, radii) in ROOT_CURVES.items():
        north = pts[3].y >= 0.6
        if i in (0, ROOTS - 1):
            spots = (5,)   # las de la boca: más abajo, para que no caiga dentro del hueco
        else:
            spots = (2, 4) if north else ((3,) if i % 2 else (4,))
        for s in spots:
            c = pts[s] + Vector((0, 0, radii[s] * 0.45))
            finish("%s_moss_%d" % (ROOT, k), blob(c, radii[s] * 1.15, 0.5, rng, 0.12), rng.choice(MOSS), root, mat, organic=True)
            k += 1
    for deg, z in ((80, 0.6), (60, 1.1), (95, 2.0)):   # lejos de la boca (al oeste, 180°): si no, asoma dentro del hueco
        a = math.radians(deg)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        c = lean_at(z) + Vector((0, 0, z)) + d * (trunk_radius(z) * 0.72)
        finish("%s_moss_%d" % (ROOT, k), blob(c, 0.5, 0.6, rng, 0.12), rng.choice(MOSS), root, mat, organic=True)
        k += 1


def clear():
    old = bpy.data.objects.get(ROOT)
    if old is None:
        return
    for obj in [old] + list(old.children_recursive):
        mesh = obj.data if obj.type == "MESH" else None
        bpy.data.objects.remove(obj, do_unlink=True)
        if mesh is not None and mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def build():
    clear()
    rng = random.Random(SEED)
    mat = get_material()
    root = bpy.data.objects.new(ROOT, None)
    bpy.context.collection.objects.link(root)
    trunk(root, mat)
    roots(root, mat, rng)
    blobs = canopy(root, mat, rng)
    branches(root, mat, rng, blobs)
    details(root, mat, rng)
    for short, factor in BLOB_SHRINK.items():
        me = bpy.data.objects["%s_%s" % (ROOT, short)].data
        center = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
        for v in me.vertices:
            v.co = center + (v.co - center) * factor
        me.update()
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in root.children if o.type == "MESH")
    z = [(o.matrix_world @ Vector(c)).z for o in root.children if o.type == "MESH" for c in o.bound_box]
    xy = [max(abs((o.matrix_world @ Vector(c)).x), abs((o.matrix_world @ Vector(c)).y)) for o in root.children if o.type == "MESH" for c in o.bound_box]
    print("árbol singular: piezas %d | triángulos %d | alto %.1f m | radio máx %.1f m" % (len(root.children), tris, max(z), max(xy)))
    return root


if __name__ == "__main__":
    build()
