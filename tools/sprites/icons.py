"""Icons, harvest bubbles and effects, seen from the front.

Everything is modelled in the XZ plane facing -Y (smaller y is nearer to the viewer); `front`
then turns it towards the raised camera.
"""
import math

import bpy
from mathutils import Matrix, Vector

from kit import INK, ball, everything, ink_width, mat, mesh, rgb, tube
from shapes import TAU

GOLD = ('#f0a21a', '#ffdc4e')
GREEN = ('#3c9a34', '#a5dc4f')


def front():
    """Tilts the finished model so that it faces the raised camera. The kit's own contour is off:
    `outline` draws rounder ones."""
    ink_width(0)
    move(everything(), Matrix.Rotation(math.radians(-30), 4, 'X'))


def move(objs, m):
    bpy.context.view_layer.update()
    for o in objs:
        o.matrix_world = m @ o.matrix_world


def place(objs, x=0.0, z=0.0, size=1.0, tilt=0.0, y=0.0):
    """Turns clockwise by `tilt`, scales, then shifts. Items are drawn around the origin."""
    move(objs, Matrix.Translation((x, y, z)) @ Matrix.Rotation(tilt, 4, 'Y') @ Matrix.Scale(size, 4))


def paint(colour):
    """Exact flat colour that takes no light or shadow: spots, highlights, contours."""
    if colour in bpy.data.materials:
        return bpy.data.materials[colour]
    m = bpy.data.materials.new(colour)
    m.use_nodes = True
    n = m.node_tree.nodes
    e = n.new('ShaderNodeEmission')
    e.inputs['Color'].default_value = rgb(colour)
    m.node_tree.links.new(e.outputs[0], n['Material Output'].inputs['Surface'])
    return m


def outline(objs, width=0.12):
    """Dark contour: a flat, slightly larger copy of each object standing at its middle depth, so
    that parts get a line where they overlap each other. Small details marked `plain` have none."""
    bpy.context.view_layer.update()
    ink = paint(INK)
    for o in objs:
        if o.get('plain'):
            continue
        m = o.matrix_world
        nm = m.to_3x3().inverted().transposed()
        pts = [m @ v.co + (nm @ v.normal).normalized() * width for v in o.data.vertices]
        mid = (min(p.y for p in pts) + max(p.y for p in pts)) / 2
        card = mesh([(p.x, mid + (p.y - mid) * 0.02, p.z) for p in pts], [tuple(f.vertices) for f in o.data.polygons], ink)
        card.visible_shadow = card.visible_diffuse = card.visible_glossy = False


def plain(o):
    o['plain'] = True
    return o


def prism(points, depth, material, bevel=0.2, y=0.0):
    """Extruded outline with rounded rims. The outline must be visible whole from its centre."""
    n, k = len(points), 6
    cx, cz = sum(p[0] for p in points) / n, sum(p[1] for p in points) / n
    size = min(math.hypot(x - cx, z - cz) for x, z in points)
    bevel = min(bevel, depth / 2, size * 0.5)
    arc = [math.pi / 2 * i / k for i in range(k + 1)]
    near = [(1 - bevel / size * (1 - math.sin(a)), -depth / 2 + bevel * (1 - math.cos(a))) for a in arc]
    rings = [(0.45 * near[0][0], near[0][1])] + near + [(s, -yy) for s, yy in reversed(near)]
    v = [(cx + (x - cx) * s, y + yy, cz + (z - cz) * s) for s, yy in rings for x, z in points]
    v += [(cx, y - depth / 2, cz), (cx, y + depth / 2, cz)]
    f = [(r * n + i, (r + 1) * n + i, (r + 1) * n + (i + 1) % n, r * n + (i + 1) % n) for r in range(len(rings) - 1) for i in range(n)]
    last = (len(rings) - 1) * n
    f += [(i, (i + 1) % n, len(v) - 2) for i in range(n)] + [(last + i, len(v) - 1, last + (i + 1) % n) for i in range(n)]
    return mesh(v, f, material)


def curve(points, n=24):
    """Smooth curve through a few points given as tuples of any length."""
    p = [Vector(points[0])] + [Vector(q) for q in points] + [Vector(points[-1])]
    out = []
    for i in range(n + 1):
        t = i / n * (len(points) - 1)
        k = min(int(t), len(points) - 2)
        t -= k
        a, b, c, d = p[k:k + 4]
        out.append(b + (c - a) * (t / 2) + (a * 2 - b * 5 + c * 4 - d) * (t * t / 2) + (b * 3 - a - c * 3 + d) * (t ** 3 / 2))
    return out


def blob(points, material, y=0.0, flat=0.6, seg=28):
    """Fat round shape along a curve of (x, z, radius), squeezed in depth by `flat`."""
    c = curve(points)
    caps = []
    for end, inner in ((c[0], c[1]), (c[-1], c[-2])):  # half round ends instead of flat cuts
        d = Vector((end[0] - inner[0], end[1] - inner[1])).normalized() * end[2] * 0.8
        caps.append([Vector((end[0] + d[0] * math.sin(a), end[1] + d[1] * math.sin(a), end[2] * math.cos(a))) for a in (0.3, 0.6, 0.9, 1.2, 1.5)])
    c = caps[0][::-1] + c + caps[1]
    o = tube([(p[0], 0, p[1]) for p in c], [max(p[2], 0.004) for p in c], material, seg)
    for v in o.data.vertices:
        v.co.y = v.co.y * flat + y
    return o


def stroke(points, r, material, y):
    """Painted line or spot lying on top of a shape."""
    return plain(blob([(x, z, r) for x, z in points], material, y, 0.35, 10))


def dot(x, z, rx, rz, material, y, turn=0.0):
    return plain(ball((x, y, z), (rx, 0.06, rz), material, (0, turn, 0)))


def shine(x, z, rx, rz, y, turn=0.6):
    """The single painted highlight of an item."""
    return dot(x, z, rx, rz, paint('#fff8e6'), y, turn)


def circle(r, x=0.0, z=0.0, n=80):
    return [(x + math.cos(TAU * i / n) * r, z + math.sin(TAU * i / n) * r) for i in range(n)]


def star_outline(r1, r2, tips=5, round_=3):
    pts = [Vector((math.cos(a), math.sin(a))) * (r2 if i % 2 else r1)
           for i in range(2 * tips) for a in [math.pi / 2 + i * math.pi / tips]]
    for _ in range(round_):  # Chaikin corner cutting rounds the points
        pts = [p.lerp(pts[(i + 1) % len(pts)], t) for i, p in enumerate(pts) for t in (0.2, 0.8)]
    return [tuple(p) for p in pts]


def fat_leaf(x, z, angle, length, width, bend=0.3, y=0.0, colours=GREEN):
    """Broad leaf with a light rib. `angle` is clockwise from straight up."""
    at = lambda t: (x + math.sin(angle + bend * t) * length * t, z + math.cos(angle + bend * t) * length * t)
    shape = ((0, 0.25), (0.3, 0.8), (0.62, 1.0), (0.86, 0.6), (1, 0.05))
    blob([(*at(t), width * w) for t, w in shape], mat(*colours), y, 0.4)
    stroke([at(0.12), at(0.45), at(0.78)], width * 0.13, mat('#d6f08a'), y - width * 0.4)


# ------------------------------------------------------------------ produce


def radish():
    for a, ln, y in ((-0.75, 1.9, 0.25), (0.75, 1.8, 0.2), (0.0, 2.25, 0.0)):
        fat_leaf(a * 0.35, 0.75, a, ln, 0.56, 0.35 * a, y)
    blob([(0.1, -0.9, 0.55), (0.12, -1.45, 0.3), (0.3, -2.0, 0.12), (0.55, -2.35, 0.03)], mat('#f6c9d2', '#fff3ee'), 0.1, 0.8)
    blob([(0, 1.05, 0.25), (0, 0.85, 0.85), (0, 0.1, 1.36), (0.03, -0.65, 1.02), (0.1, -1.2, 0.3)], mat('#d3134a', '#ff4a78'), 0, 0.7)
    shine(-0.62, 0.42, 0.2, 0.36, -0.86)


def wheat():
    grain, straw = mat(*GOLD), mat('#d98c1c', '#f6c444')
    for lean, y in ((-0.5, 0.3), (0.5, 0.3), (0.0, 0.0)):
        d, side = Vector((math.sin(lean), math.cos(lean))), Vector((math.cos(lean), -math.sin(lean)))
        base = Vector((0, -1.3))
        at = lambda along, across=0.0: tuple(base + d * along + side * across)
        blob([(*at(-1.05), 0.13), (*at(0.5), 0.12), (*at(1.6), 0.12)], straw, y)
        for g in range(3):
            for s in (-1, 1):
                x, z = at(1.5 + 0.62 * g, s * 0.36)
                ball((x, y - 0.1 * g, z), (0.34, 0.28, 0.5), grain, (0, lean + s * 0.42, 0))
        x, z = at(3.35)
        ball((x, y - 0.3, z), (0.32, 0.28, 0.52), grain, (0, lean, 0))
    blob([(-0.42, -1.3, 0.2), (0, -1.36, 0.22), (0.42, -1.3, 0.2)], mat('#b8322a', '#e8543f'), -0.35)


def carrot():
    for a, ln, y in ((-0.7, 1.6, 0.3), (0.7, 1.55, 0.25), (-0.05, 1.95, 0.05)):
        fat_leaf(a * 0.3, 1.0, a, ln, 0.46, 0.25 * a, y)
    blob([(0, 1.35, 0.3), (0, 1.1, 0.86), (0, 0.45, 1.06), (0, -0.6, 0.78), (0.05, -1.7, 0.4), (0.12, -2.35, 0.06)], mat('#f0700f', '#ff9a2b'), 0, 0.7)
    crease = mat('#c94f05')
    for x, z, w in ((-0.72, 0.1, 0.5), (0.42, -0.42, 0.42), (-0.36, -1.02, 0.36)):
        stroke([(x - w / 2, z + 0.03), (x, z - 0.05), (x + w / 2, z)], 0.07, crease, -0.72 + 0.12 * abs(z))
    shine(-0.45, 0.82, 0.16, 0.34, -0.66, 0.5)


def strawberry():
    blob([(0, 1.25, 0.5), (0, 0.95, 1.28), (0, 0.2, 1.5), (0, -0.8, 1.05), (0, -1.65, 0.42), (0, -1.95, 0.05)], mat('#cf1f2c', '#ff4b46'), 0, 0.65)
    for x, z in ((-0.98, -0.42), (0.0, -0.1), (0.92, -0.15), (-0.5, -0.8), (0.5, -0.8), (0.02, -1.4)):
        dot(x, z, 0.1, 0.17, mat('#ffd75a'), -0.93 + 0.3 * abs(x) ** 2 + 0.17 * max(0, -z) ** 1.5)
    for a, ln, y in ((-1.85, 1.4, -0.55), (1.85, 1.4, -0.55), (-2.4, 1.35, -0.8), (2.4, 1.35, -0.8), (3.14, 1.15, -0.95)):
        fat_leaf(0, 1.35, a, ln, 0.31, 0, y)
    blob([(0, 1.3, 0.2), (0.08, 1.75, 0.17), (0.3, 2.1, 0.2)], mat(*GREEN), -0.9)
    shine(-0.88, 0.22, 0.17, 0.32, -0.9)


def corn():
    width = lambda z: 1.08 * math.sqrt(1 - ((z + 0.3) / 2.75) ** 2)
    blob([(0, z, width(z) * 0.95 + 0.15) for z in (-1.5, -0.6, 0.4, 1.2, 1.75)], mat('#d98c1c', '#f0a21a'), 0, 0.3)
    kernel = mat(*GOLD)
    for row in range(8):
        z = -1.25 + 0.46 * row
        r = width(z)
        for k in range(5):
            a = (k - 2) * 0.6
            plain(ball((math.sin(a) * r, -math.cos(a) * r * 0.8, z), (0.31 * math.cos(a) + 0.06, 0.2, 0.26), kernel, seg=16))
    for s in (-1, 1):
        blob([(0.1 * s, -2.2, 0.3), (0.72 * s, -1.4, 0.62), (1.12 * s, -0.3, 0.46), (1.5 * s, 0.75, 0.04)], mat(*GREEN), -0.75, 0.5)
        stroke([(0.35 * s, -1.9), (0.82 * s, -1.2), (1.18 * s, -0.2)], 0.07, mat('#d6f08a'), -1.05)


def egg():
    shape = [(math.pi * i / 16, 1.42 + 0.2 * math.cos(math.pi * i / 16)) for i in range(17)]
    blob([(0, 0.35 - math.cos(a) * 1.75, math.sin(a) * r) for a, r in shape], mat('#e8b98a', '#ffe0ba'), 0, 0.7)
    for x, z, r in ((0.45, 1.25, 0.15), (0.88, 0.55, 0.2), (0.15, 0.55, 0.13), (-0.2, 1.62, 0.12), (-0.8, -0.1, 0.18), (0.3, -0.1, 0.15)):
        dot(x, z, r, r * 1.15, paint('#b8743c'), -1.05 + 0.33 * abs(x) ** 2 + 0.14 * max(0, z) ** 2)
    shine(-0.62, 0.95, 0.2, 0.38, -0.8)
    blob([(-1.45, -0.95, 0.42), (-0.7, -1.35, 0.72), (0, -1.45, 0.78), (0.7, -1.35, 0.72), (1.45, -0.95, 0.42)], mat('#c07a1e', '#e8a83a'), -0.9)
    light = mat('#f0b840', '#ffdf86')
    for x0, z0, x1, z1 in ((-1.7, -0.75, -0.2, -1.2), (-0.7, -0.75, 0.75, -1.15), (0.35, -0.8, 1.6, -0.7), (-1.3, -1.35, 0.1, -1.7), (0.1, -1.6, 1.4, -1.15), (-0.45, -2.0, 0.7, -1.95)):
        stroke([(x0, z0), ((x0 + x1) / 2, (z0 + z1) / 2 - 0.08), (x1, z1)], 0.14, light, -1.42)
    for x, z, dx, dz in ((-1.7, -0.75, -0.5, 0.4), (1.65, -0.75, 0.5, 0.45), (1.5, -1.25, 0.6, 0.05)):  # loose straws
        blob([(x, z, 0.13), (x + dx, z + dz, 0.1)], light, -0.8)


def wool():
    strand = mat('#ecdcbc', '#fffaf0')
    blob([(0.9, -1.4, 0.25), (1.5, -1.85, 0.25), (2.1, -1.7, 0.25), (2.3, -1.15, 0.23)], mat('#fff0d4', '#fffaf0'), -0.6)
    ball((0, 0, 0), (1.8, 1.2, 1.8), mat('#d3b888', '#e6cfa2'))
    r = 1.56
    for turn, near, reach, rows in ((0.7, 0.0, 1.6, (-1.25, -0.75, -0.25, 0.25, 0.75, 1.2, 1.5)), (-0.8, 0.35, 1.2, (-1.3, -0.8, -0.3))):
        for off in rows:
            c = math.sqrt(r * r - off * off)
            pts = [Vector((math.sin(a) * c, -math.cos(a) * c - near, off - 0.25 * math.cos(a))) for a in [reach * (i / 15 - 1) for i in range(31)]]
            plain(tube([Matrix.Rotation(turn, 3, 'Y') @ p for p in pts], [0.25 * min(1, math.sin(math.pi * (i + 1) / 32) * 3) for i in range(31)], strand, 14))


def milk():
    blob([(0, -2.0, 0.95), (0, -1.9, 1.2), (0, -0.4, 1.24), (0, 0.45, 1.2), (0, 1.05, 0.72), (0, 1.7, 0.66)], mat('#dfe9f2', '#ffffff'), 0, 0.75)
    prism([(-0.86, 1.45), (0, 1.38), (0.86, 1.45), (0.92, 1.6), (0.84, 2.15), (0.7, 2.28), (0, 2.32), (-0.7, 2.28), (-0.84, 2.15), (-0.92, 1.6)], 1.3, mat('#b8322a', '#e8543f'), 0.2)
    blob([(0, -1.6, 1.25), (0, -1.5, 1.29), (0, 0.0, 1.29), (0, 0.1, 1.25)], mat('#2f86d8', '#5db4f5'), 0, 0.77)
    blob([(0, -1.15, 0.38), (0, -0.85, 0.46), (0, -0.4, 0.24), (0, -0.12, 0.03)], paint('#fffaea'), -1.12, 0.2)['plain'] = True
    shine(-0.62, 0.62, 0.13, 0.26, -0.8, 0.45)


def tomato():
    ball((0, 0, -0.35), (1.9, 0.95, 1.6), mat('#c4261c', '#ff5a36'), seg=64)
    for a, ln, y in ((-1.75, 1.35, -0.85), (1.75, 1.35, -0.85), (-2.5, 1.2, -1.1), (2.5, 1.2, -1.1), (3.14, 0.95, -1.2)):
        fat_leaf(0, 1.0, a, ln, 0.27, 0.25 if a > 0 else -0.25, y)
    blob([(0, 0.95, 0.2), (0.05, 1.45, 0.17), (0.3, 1.85, 0.2)], mat(*GREEN), -1.2)
    shine(-1.12, 0.15, 0.2, 0.38, -0.85)


def sunflower():
    blob([(0, 0, 0.2), (0.1, -1.4, 0.2), (0.0, -2.3, 0.22)], mat(*GREEN), 0.5)
    fat_leaf(0.05, -2.05, -1.15, 1.75, 0.46, 0.4, 0.3)
    fat_leaf(0.05, -2.05, 1.15, 1.75, 0.46, -0.4, 0.3)
    petal = mat('#f59a12', '#ffd93a')
    for ring, (n, ln, y) in enumerate(((7, 2.2, 0.2), (7, 2.1, -0.1))):
        for i in range(n):
            a = TAU * (i + ring / 2) / n
            blob([(math.sin(a) * d, 0.75 + math.cos(a) * d, w) for d, w in ((0.6, 0.35), (ln * 0.68, 0.52), (ln * 0.95, 0.14))], petal, y, 0.4)
    ball((0, -0.35, 0.75), (1.02, 0.4, 1.02), mat('#6b3a1a', '#9a5a2a'))
    for i in range(7):
        a = TAU * i / 6
        d = 0.52 if i else 0
        dot(math.sin(a) * d, 0.75 + math.cos(a) * d, 0.13, 0.13, paint('#d9964a'), -0.78 + 0.25 * d * d)


def pumpkin():
    rind = mat('#e0650a', '#ffa62e')
    for x, w, h, y in ((1.42, 0.72, 1.12, 0.4), (0.78, 0.8, 1.36, 0.0), (0.0, 0.82, 1.45, -0.35)):
        for side in (-1, 1) if x else (1,):
            ball((x * side, y, -0.4), (w, 0.6, h), rind, (0, 0.1 * x * side, 0))
    fat_leaf(0.15, 1.0, 1.25, 1.75, 0.5, 0.35, -0.3)
    blob([(0, 0.85, 0.36), (-0.05, 1.35, 0.25), (-0.4, 1.85, 0.27)], mat('#5a8a2c', '#9cc04a'), -0.7)
    shine(-0.98, 0.35, 0.17, 0.34, -0.72, 0.3)


def half_disc(r, x, z, turn):
    """Half circle with its flat side up, turned clockwise."""
    pts = [(math.cos(a) * r, math.sin(a) * r) for a in [math.pi + math.pi * i / 40 for i in range(41)]]
    c, s = math.cos(turn), math.sin(turn)
    return [(x + px * c + pz * s, z - px * s + pz * c) for px, pz in pts]


def watermelon():
    rx, rz = 1.95, 1.75
    ball((-0.35, 0.8, 0.45), (rx, 1.2, rz), mat('#58a834', '#9bdc52'))
    for lon in (-1.15, -0.58, 0.0, 0.58, 1.15):
        at = lambda t: (-0.35 + math.sin(lon) * math.cos(t) * rx, 0.8 - math.cos(lon) * math.cos(t) * 1.2, 0.45 + math.sin(t) * rz)
        ts = [-1.35 + 2.7 * i / 24 for i in range(25)]
        plain(tube([at(t) for t in ts], [0.03 + math.cos(t) * (0.17 + 0.05 * math.sin(9 * t)) for t in ts], mat('#1f6b2c', '#2f8a35')))
    blob([(-0.35, 2.1, 0.14), (-0.3, 2.45, 0.13), (0.0, 2.65, 0.14)], mat(*GREEN), 0.6)
    x, z, turn = 0.45, -0.25, -0.22
    prism(half_disc(2.1, x, z, turn), 0.5, mat('#2f8a2b', '#4fae35'), 0.1, -1.2)
    plain(prism(half_disc(1.83, x, z, turn), 0.5, paint('#e9f5b4'), 0.03, -1.26))
    plain(prism(half_disc(1.65, x, z, turn), 0.5, mat('#e02c34', '#ff5a52'), 0.03, -1.34))
    for sx, sz in ((-0.95, -0.42), (-0.32, -0.5), (0.32, -0.5), (0.95, -0.42), (0.0, -1.08)):
        dot(x + sx * math.cos(turn) + sz * math.sin(turn), z - sx * math.sin(turn) + sz * math.cos(turn), 0.11, 0.18, paint(INK), -1.62, sx * 0.4)


# item, clockwise tilt, size, shift inside the disc
BUBBLES = {
    'radish': (radish, 0.35, 1.06, (0.0, -0.45)),
    'wheat': (wheat, 0.12, 0.95, (0, -0.2)),
    'carrot': (carrot, 0.5, 1.07, (-0.1, -0.33)),
    'strawberry': (strawberry, 0.22, 1.12, (0, -0.1)),
    'corn': (corn, 0.38, 1.05, (0, 0)),
    'egg': (egg, 0.1, 1.05, (0, 0)),
    'wool': (wool, -0.05, 1.12, (-0.12, 0.02)),
    'milk': (milk, 0.2, 1.05, (0, 0)),
    'tomato': (tomato, 0.15, 1.12, (0, 0)),
    'sunflower': (sunflower, 0.12, 0.98, (0, -0.33)),
    'pumpkin': (pumpkin, -0.08, 1.05, (0, 0)),
    'watermelon': (watermelon, 0, 0.96, (0.02, -0.12)),
}


def bubble(kind):
    z0 = 0.42
    # Rim and pointer are one outline: at each angle the farthest of a big circle and a row of
    # shrinking circles that runs down to the tip.
    circles = [(0.0, 2.58)] + [(1.7 + 1.38 * t, 0.85 - 0.67 * t) for t in [i / 40 for i in range(41)]]
    rim = []
    for i in range(480):
        a = TAU * i / 480  # from the pointer, counterclockwise
        reach = 0
        for d, r in circles:
            h = r * r - (d * math.sin(a)) ** 2
            if h >= 0:
                reach = max(reach, d * math.cos(a) + math.sqrt(h))
        rim.append((math.sin(a) * reach, z0 - math.cos(a) * reach))
    prism(rim, 0.6, mat('#d98a35', '#f7c266'), 0.16, 0.5)
    plain(prism(circle(2.2, 0, z0), 0.5, paint('#efdcb6'), 0.03, 0.4))
    plain(prism(circle(2.1, -0.09, z0 + 0.09), 0.5, paint('#fffaea'), 0.03, 0.36))
    before = set(everything())
    make, tilt, size, (x, z) = BUBBLES[kind]
    make()
    new = [o for o in everything() if o not in before]
    place(new, x, z0 + z, size, tilt, -1.6)
    outline(everything())
    front()


def item(kind):
    """The same produce without the disc, centred and scaled to fill 85 % of the canvas."""
    make, tilt, *_ = BUBBLES[kind]
    make()
    place(everything(), tilt=tilt)
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ v.co for o in everything() for v in o.data.vertices]
    x0, x1, z0, z1 = min(p.x for p in pts), max(p.x for p in pts), min(p.z for p in pts), max(p.z for p in pts)
    size = 4.9 / max(x1 - x0, z1 - z0)
    place(everything(), -(x0 + x1) / 2 * size, -(z0 + z1) / 2 * size, size)
    outline(everything())
    front()


# ------------------------------------------------------------------ interface icons


def coin():
    prism(circle(2.12), 0.6, mat('#e8930f', '#ffd23c'), 0.18, 0.3)
    plain(prism(circle(1.68), 0.6, mat('#c97a0c'), 0.03, 0.2))
    plain(prism(circle(1.6, 0.06, -0.06), 0.6, mat('#ffc62e', '#ffb51f'), 0.03, 0.16))
    gold = mat('#fff0a0')
    blob([(0, -1.1, 0.17), (0, -0.4, 0.16), (0, 0.2, 0.15)], gold, -0.3)
    for s in (-1, 1):
        blob([(0, -0.1, 0.1), (0.4 * s, 0.25, 0.36), (0.75 * s, 0.6, 0.38), (1.1 * s, 0.95, 0.04)], gold, -0.35, 0.4)
    outline(everything())
    front()


def star():
    prism(star_outline(2.75, 1.7), 0.8, mat('#2f8a2b', '#4fae35'), 0.3, 0.3)
    plain(prism(star_outline(2.25, 1.38), 0.8, mat('#7fcf3a', '#c8f06a'), 0.3, -0.1))
    shine(-0.62, 0.62, 0.17, 0.42, -0.52, 0.75)
    place(everything(), 0, -0.12, 1.0, 0.1)
    outline(everything())
    front()


def sparkle():
    for x, z, r in ((-0.25, -0.2, 1.7), (1.25, 1.25, 0.65)):
        for size, colour, y in ((1.0, '#ffc02e', 0.0), (0.66, '#fff6cf', -0.4)):
            o = prism(star_outline(r * size, r * size * 0.34, 4, 2), 0.3, paint(colour), 0.05, y)
            place([o], x, z)
    front()


def farmer(shirt, hair, braids):
    skin, straw, dark = mat('#f0a878', '#ffcfa2'), mat('#e39a2c', '#ffd873'), paint(INK)
    bust = [(math.cos(math.pi * i / 40) * 1.5, -2.5 + math.sin(math.pi * i / 40) ** 0.8 * 1.7) for i in range(41)]
    prism(bust + [(-1.4, -2.65), (0, -2.75), (1.4, -2.65)], 0.8, mat(*shirt), 0.3, 0.5)
    for s in (-1, 1):
        if braids:
            blob([(1.05 * s, 0.2, 0.38), (1.32 * s, -0.55, 0.4), (1.3 * s, -1.1, 0.24)], mat(*hair), 0.1)
            ball((1.33 * s, -0.25, -1.0), (0.3, 0.2, 0.17), mat(*shirt))
        else:
            blob([(1.0 * s, 0.4, 0.3), (1.12 * s, 0.0, 0.32)], mat(*hair), 0.1)
    blob([(0, 0.7, 0.9), (0, 0.2, 1.2), (0, -0.35, 1.14), (0, -0.7, 0.8)], skin, 0, 0.7)
    for s in (-1, 1):
        dot(0.43 * s, 0.0, 0.17, 0.25, dark, -0.9)
        dot(0.43 * s - 0.05, 0.08, 0.06, 0.08, paint('#ffffff'), -1.0)
        dot(0.78 * s, -0.4, 0.22, 0.15, paint('#f58a6c'), -0.72)
    if braids:
        stroke([(-0.3, -0.42), (0, -0.6), (0.3, -0.42)], 0.08, dark, -0.86)
    else:  # moustache
        blob([(-0.62, -0.3, 0.08), (-0.3, -0.36, 0.2), (0, -0.28, 0.16), (0.3, -0.36, 0.2), (0.62, -0.3, 0.08)], mat(*hair), -0.9)
    ball((0, -0.4, 1.0), (1.85, 0.6, 0.34), straw)
    blob([(0, 1.6, 0.98), (0, 1.7, 0.94), (0, 1.85, 0.82)], straw, -0.8, 0.5)
    blob([(-0.9, 1.34, 0.12), (-0.45, 1.24, 0.17), (0, 1.21, 0.18), (0.45, 1.24, 0.17), (0.9, 1.34, 0.12)], mat(*shirt), -1.45)


HIM = ('#2f78c8', '#5db4f5'), ('#6b3a1a', '#8f5327'), False
HER = ('#b8322a', '#f0604a'), ('#c96a1c', '#f0a040'), True


def friends():
    for args, x, z, tilt, y in ((HIM, 1.2, 0.5, 0.1, 1.6), (HER, -1.15, -0.1, -0.1, -0.6)):
        before = set(everything())
        farmer(*args)
        new = [o for o in everything() if o not in before]
        place(new, x, z, 0.82, tilt, y)
    outline(everything())
    front()


def unfriend():
    farmer(*HIM)
    place(everything(), -0.4, 0.1, 1.05, -0.06)
    prism(circle(1.12, 1.6, -1.55), 0.5, mat('#c22a22', '#f0604a'), 0.15, -2.6)
    plain(prism([(2.25, -1.33), (0.95, -1.33), (0.95, -1.77), (2.25, -1.77)], 0.2, paint('#fffaea'), 0.05, -2.9))
    outline(everything())
    front()


def basket():
    wood, light = mat('#9a5f2e', '#c98a48'), mat('#d79a52', '#f0c080')
    blob([(-1.95, -0.6, 0.2), (-1.8, 1.2, 0.2), (-1.0, 2.35, 0.2), (0, 2.62, 0.2), (1.0, 2.35, 0.2), (1.8, 1.2, 0.2), (1.95, -0.6, 0.2)], light, 1.2)
    for make, x, z, size, tilt, y in ((carrot, -1.0, 0.1, 0.52, -0.35, 0.4), (corn, 1.0, 0.35, 0.52, 0.3, 0.5), (radish, 0.0, 0.1, 0.62, 0.05, -0.1)):
        before = set(everything())
        make()
        place([o for o in everything() if o not in before], x, z, size, tilt, y)
    prism([(2.2, -0.4), (0, -0.4), (-2.2, -0.4), (-1.75, -2.35), (-1.45, -2.6), (0, -2.65), (1.45, -2.6), (1.75, -2.35)], 1.4, wood, 0.2, -0.9)
    for row, (z, w) in enumerate(((-1.12, 1.95), (-1.66, 1.58), (-2.2, 1.65))):  # woven strips
        for i in range(4 + row % 2):
            x = (i - (3 + row % 2) / 2) * w * 0.47
            plain(ball((x, -1.6, z), (w * 0.2, 0.12, 0.2), light))
    blob([(-2.2, -0.45, 0.3), (0, -0.55, 0.34), (2.2, -0.45, 0.3)], light, -1.5)
    place(everything(), 0, -0.02, 0.95)
    outline(everything())
    front()


def lock():
    steel = mat('#7f93a6', '#b9c9d6')
    blob([(-1.12, -0.2, 0.33), (-1.12, 1.1, 0.33), (-0.8, 1.95, 0.33), (0, 2.3, 0.33), (0.8, 1.95, 0.33), (1.12, 1.1, 0.33), (1.12, -0.2, 0.33)], steel, 0.3)
    body = [(math.copysign(abs(math.cos(a)) ** 0.5, math.cos(a)) * 2.05, -0.95 + math.copysign(abs(math.sin(a)) ** 0.5, math.sin(a)) * 1.6)
            for a in [TAU * i / 96 for i in range(96)]]
    prism(body, 1.3, mat(*GOLD), 0.4)
    dark = mat('#6b3a14')
    dot(0, -0.62, 0.46, 0.46, dark, -0.66)
    plain(prism([(-0.2, -0.7), (0.2, -0.7), (0.34, -1.65), (-0.34, -1.65)], 0.1, dark, 0.03, -0.68))
    shine(-1.35, 0.0, 0.16, 0.36, -0.62, 0.7)
    place(everything(), tilt=0.08)
    outline(everything())
    front()


def plus():
    prism(circle(2.72), 0.8, mat('#d98a35', '#f7c266'), 0.2, 0.5)
    plain(prism(circle(2.25), 0.8, paint('#fffaea'), 0.05, 0.4))
    a, b = 0.56, 1.62
    cross = [(a, a), (a, b), (-a, b), (-a, a), (-b, a), (-b, -a), (-a, -a), (-a, -b), (a, -b), (a, -a), (b, -a), (b, a)]
    pts = [Vector(p) for p in cross]
    for _ in range(3):
        pts = [p.lerp(pts[(i + 1) % len(pts)], t) for i, p in enumerate(pts) for t in (0.15, 0.85)]
    prism([tuple(p) for p in pts], 0.8, mat('#4aa838', '#8ed645'), 0.22, -0.4)
    outline(everything())
    front()


def journal():
    prism([(2.55, -1.75), (2.55, 1.7), (0, 1.55), (-2.55, 1.7), (-2.55, -1.75), (0, -2.0)], 0.4, mat('#b8322a', '#e8543f'), 0.12, 0.5)
    paper, line = mat('#dcc9a0', '#f6ead0'), paint('#c9a877')
    for s in (-1, 1):  # pages rise from the spine and fall to the edge
        top = [(s * 2.3 * t, 1.55 + 0.38 * math.sin(math.pi * t ** 0.7)) for t in [i / 12 for i in range(13)]]
        page = top + [(x, z - 3.25) for x, z in top[::-1]]
        prism(page if s < 0 else page[::-1], 0.4, paper, 0.05, 0.0)
    for z in (0.95, 0.35, -0.25, -0.85):
        stroke([(0.45, z + 0.12), (1.1, z + 0.2), (1.9, z)], 0.07, line, -0.24)
    blob([(-1.15, -0.95, 0.1), (-1.15, 0.2, 0.1)], mat(*GREEN), -0.3)
    for s in (-1, 1):
        fat_leaf(-1.15, 0.1, 0.8 * s, 1.05, 0.3, 0.3 * s, -0.35)
    before = set(everything())
    prism([(0.3, -1.15), (0.3, 1.6), (-0.3, 1.6), (-0.3, -1.15)], 0.5, mat(*GOLD), 0.12)
    prism([(0.3, 1.6), (0.3, 2.1), (-0.3, 2.1), (-0.3, 1.6)], 0.5, mat('#e0607a', '#ff94a4'), 0.12)
    prism([(0.3, -1.15), (-0.3, -1.15), (-0.07, -1.85), (0.07, -1.85)], 0.5, mat('#eec79a', '#ffe6c2'), 0.05)
    dot(0, -1.75, 0.09, 0.15, paint(INK), -0.4)
    place([o for o in everything() if o not in before], 1.3, -0.65, 0.95, 0.65, -1.0)
    outline(everything())
    front()


def gift():
    red, gold = mat('#c22a22', '#f0604a'), mat(*GOLD)
    prism([(2.0, 0.3), (-2.0, 0.3), (-1.85, -2.5), (1.85, -2.5)], 1.2, red, 0.2, 0)
    prism([(0.42, 0.3), (-0.42, 0.3), (-0.42, -2.5), (0.42, -2.5)], 0.3, gold, 0.05, -0.55)
    prism([(2.3, 0.75), (-2.3, 0.75), (-2.3, -0.3), (2.3, -0.3)], 1.2, red, 0.2, -0.5)
    prism([(0.48, 0.75), (-0.48, 0.75), (-0.48, -0.3), (0.48, -0.3)], 0.3, gold, 0.05, -1.05)
    for s in (-1, 1):
        blob([(0.2 * s, 0.95, 0.2), (0.95 * s, 1.55, 0.52), (1.5 * s, 1.6, 0.5), (1.75 * s, 1.3, 0.3)], gold, -0.8, 0.5)
        plain(blob([(0.8 * s, 1.35, 0.1), (1.2 * s, 1.48, 0.2), (1.45 * s, 1.42, 0.12)], mat('#c97a0c'), -1.05, 0.3))
    ball((0, -1.2, 1.05), (0.48, 0.35, 0.45), gold)
    place(everything(), 0, 0.2, 1.05, -0.07)
    outline(everything())
    front()


def water():
    blue, light = mat('#2470c0', '#5db4f5'), mat('#4a9ee4', '#9ad6ff')
    blob([(1.4, 0.95, 0.2), (2.35, 0.7, 0.2), (2.45, -0.5, 0.2), (1.55, -1.35, 0.2)], light, 0.3)
    blob([(-0.55, 1.1, 0.19), (-0.1, 2.05, 0.19), (0.75, 2.2, 0.19), (1.35, 1.2, 0.19)], light, 0.4)
    blob([(-0.3, -1.1, 0.4), (-1.2, -0.3, 0.32), (-1.85, 0.75, 0.25)], blue, 0.2)
    before = set(everything())
    blob([(-0.62, 0, 0.12), (0, 0.06, 0.24), (0.62, 0, 0.12)], light, 0, 0.8)
    place([o for o in everything() if o not in before], -1.95, 0.98, 1.05, -0.6, -0.2)
    prism([(1.4, 1.05), (-0.7, 1.05), (-0.95, -1.7), (-0.7, -1.95), (1.4, -1.95), (1.65, -1.7)], 1.2, blue, 0.35, -0.5)
    blob([(-0.75, 1.05, 0.22), (0.35, 0.98, 0.24), (1.45, 1.05, 0.22)], light, -1.0)
    blob([(-0.88, -0.9, 0.17), (0.35, -0.98, 0.18), (1.58, -0.9, 0.17)], light, -1.1)
    shine(-0.35, 0.2, 0.15, 0.36, -1.15, 0.1)
    for x, z in ((-2.45, 0.15), (-1.95, -0.75), (-2.55, -1.35)):
        blob([(x, z - 0.2, 0.24), (x, z, 0.2), (x, z + 0.3, 0.03)], mat('#3f9fe8', '#a6e0ff'), -0.3)
    place(everything(), 0.1, 0.0, 0.98)
    outline(everything())
    front()


def talk():
    pts = [(math.copysign(abs(math.cos(a)) ** 0.75, math.cos(a)) * 2.6, 0.35 + math.copysign(abs(math.sin(a)) ** 0.75, math.sin(a)) * 2.1)
           for a in [TAU * i / 96 for i in range(96)]]
    k = [i for i, a in enumerate([360 * i / 96 for i in range(96)]) if 222 < a < 254]
    prism(pts[:k[0]] + [(-1.75, -2.35), (-1.65, -2.5), (-1.45, -2.48)] + pts[k[-1] + 1:], 0.9, mat('#ffb428', '#ffe672'), 0.3)
    dark = paint(INK)
    for s in (-1, 1):
        dot(0.75 * s, 0.85, 0.24, 0.36, dark, -0.5)
        dot(0.75 * s - 0.07, 0.98, 0.09, 0.12, paint('#ffffff'), -0.6)
        dot(1.45 * s, 0.1, 0.32, 0.21, paint('#f58a5c'), -0.5)
    stroke([(-0.85, 0.0), (-0.45, -0.5), (0, -0.66), (0.45, -0.5), (0.85, 0.0)], 0.13, dark, -0.5)
    outline(everything())
    front()


ROUND = ((64, 64), (32, 32), (256, 256))
ICON = ((60, 60), (30, 30), (240, 240))

SPRITES = {
    'icon_coin': (coin, (48, 48), (24, 24), (192, 192)),
    'icon_star': (star, *ICON),
    'icon_friends': (friends, *ICON),
    'icon_unfriend': (unfriend, *ICON),
    'icon_basket': (basket, *ICON),
    'icon_journal': (journal, *ICON),
    'icon_gift': (gift, *ICON),
    'icon_water': (water, *ICON),
    'icon_talk': (talk, *ICON),
    'icon_lock': (lock, *ICON),
    'icon_plus': (plus, *ICON),
    'fx_sparkle': (sparkle, (40, 40), (20, 20), (160, 160)),
}
SPRITES.update({f'bubble_{k}': (lambda k=k: bubble(k), *ROUND) for k in BUBBLES})
SPRITES.update({f'item_{k}': (lambda k=k: item(k), *ICON) for k in BUBBLES})
