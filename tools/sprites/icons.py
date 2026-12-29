"""Icons, harvest bubbles and effects, seen from the front."""
import math

from mathutils import Vector, noise  # noqa: F401

from kit import (HALF, UP, ball, box, everything, fuse, ground, group, ink_width, iso, j, leaf, mat, mesh, rgb, rnd, shadow_catcher, tube)  # noqa: F401
from crops import berry, cob, frond
from shapes import *  # noqa: F401,F403


def front(objs=None):
    """Tilts a model built in the XZ plane so that it faces the raised camera."""
    import bpy
    from mathutils import Matrix
    bpy.context.view_layer.update()
    r = Matrix.Rotation(math.radians(-30), 4, 'X')
    for o in objs or everything():
        o.matrix_world = r @ o.matrix_world


def prism(outline, depth, material, bevel=0.2, y=0.0):
    """Extruded outline with rounded rims. The outline must be visible whole from its centre."""
    n, k = len(outline), 6
    cx, cz = sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n
    size = min(math.hypot(x - cx, z - cz) for x, z in outline)
    bevel = min(bevel, depth / 2, size * 0.5)
    arc = [math.pi / 2 * i / k for i in range(k + 1)]
    front = [(1 - bevel / size * (1 - math.sin(a)), -depth / 2 + bevel * (1 - math.cos(a))) for a in arc]
    rings = [(0.45 * front[0][0], front[0][1])] + front + [(s, -yy) for s, yy in reversed(front)]
    v = [(cx + (x - cx) * s, y + yy, cz + (z - cz) * s) for s, yy in rings for x, z in outline]
    v += [(cx, y - depth / 2, cz), (cx, y + depth / 2, cz)]
    f = [(r * n + i, (r + 1) * n + i, (r + 1) * n + (i + 1) % n, r * n + (i + 1) % n) for r in range(len(rings) - 1) for i in range(n)]
    last = (len(rings) - 1) * n
    f += [(i, (i + 1) % n, len(v) - 2) for i in range(n)] + [(last + i, len(v) - 1, last + (i + 1) % n) for i in range(n)]
    return mesh(v, f, material)


def star_outline(r1, r2, round_=3):
    pts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        r = r1 if i % 2 == 0 else r2
        pts.append(Vector((math.cos(a) * r, math.sin(a) * r)))
    for _ in range(round_):  # Chaikin corner cutting rounds the points
        out = []
        for i, p in enumerate(pts):
            q = pts[(i + 1) % len(pts)]
            out += [p.lerp(q, 0.2), p.lerp(q, 0.8)]
        pts = out
    return [(p.x, p.y) for p in pts]


def coin():
    gold = mat('#f29a0b', '#ffd83c', rough=0.25, coat=0.7)
    deep = mat('#d97f06', '#f7b41e', rough=0.35, coat=0.4)
    circ = lambda r: [(math.cos(TAU * i / 72) * r, math.sin(TAU * i / 72) * r) for i in range(72)]
    prism(circ(2.15), 0.6, gold, 0.16)
    prism(circ(1.72), 0.64, deep, 0.05)
    prism(star_outline(1.35, 0.68, 2), 0.95, mat('#ffcf2e', '#fff09a', rough=0.22, coat=0.8), 0.12)
    front()


def star():
    prism(star_outline(2.75, 1.65), 0.9, mat('#2f8f1e', '#5fc02f', rough=0.4, coat=0.4), 0.35, 0.25)
    prism(star_outline(2.4, 1.42), 0.9, mat('#55b52b', '#b4ec55', rough=0.25, coat=0.8), 0.38, -0.25)
    group(everything(), (0, 0, -0.12))
    front()


def sparkle():
    glow = mat('#ffd75a', '#fff6cf', rough=0.4, glow=1.2)
    for (x, z), r in (((-0.25, -0.2), 1.75), ((1.25, 1.25), 0.72)):
        pts = []
        for i in range(8):
            a = math.pi / 2 + i * math.pi / 4
            q = r if i % 2 == 0 else r * 0.24
            pts.append((x + math.cos(a) * q, z + math.sin(a) * q))
        prism(pts, 0.35 * r, glow, 0.12 * r)
    front()


def bubble(kind):
    white = mat('#e9f1f7', '#ffffff', rough=0.3, coat=0.5, glow=0.25)
    rim = mat('#c98a3e', '#e9b266', rough=0.5)
    for r, m, y in ((2.95, rim, 0.35), (2.62, white, 0.0)):
        out = [(math.cos(TAU * i / 80) * r, 0.25 + math.sin(TAU * i / 80) * r) for i in range(80)]
        prism(out, 0.5, m, 0.2, y)
        if m is rim:
            prism([(-0.95, -1.7), (0.95, -1.7), (0.0, -3.1)], 0.5, m, 0.12, y)
    before = set(everything())
    ITEMS[kind]()
    new = [o for o in everything() if o not in before]
    import bpy
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in new for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    s = 4.0 / max(hi.x - lo.x, hi.z - lo.z)
    c = (lo + hi) / 2 * s
    group(new, (-c.x, -1.8 - c.y, 0.25 - c.z), 0, s)
    front()


def item_radish():
    ball((0, 0, 0), (1.15, 1.15, 1.1), mat('#e8325f', '#d9042f', rough=0.25, coat=0.8))
    tube([(0, 0, -0.9), (0.05, 0, -1.5), (0.2, 0, -2.0)], [0.35, 0.12, 0.03], mat('#fbe6ea', rough=0.4))
    for a in (-2.7, -2.1, -1.57, -1.0, -0.4):
        leaf((0, 0, 0.95), a, 2.1, 0.5, m_leaf(), rise=1.45 - 0.35 * abs(a + 1.57), droop=0.5, ruffle=0.12, tip=1.4)


def item_wheat():
    grain = mat('#e39a1d', '#ffdf6e', rough=0.42, coat=0.25)
    for lean in (-0.42, 0, 0.42):
        d = Vector((math.sin(lean), 0, math.cos(lean)))
        side = Vector((d.z, 0, -d.x))
        b = Vector((0, 0, -2.2))
        y = Vector((0, -0.3 if lean == 0 else 0, 0))
        tube([b, b + d * 2.4 + y], 0.09, mat('#c08a24', '#f3cb52'), seg=8)
        for g in range(6):
            c = b + d * (2.0 + 0.42 * g) + y
            for s in (-1, 1):
                ball(c + side * s * 0.26, (0.26, 0.26, 0.42), grain, (0, lean + s * 0.45, 0), seg=14)
        ball(b + d * 4.7 + y, (0.22, 0.22, 0.42), grain, (0, lean, 0), seg=14)


def item_carrot():
    o = mat('#ff9d2e', '#ff7409', rough=0.3, coat=0.6)
    zs = [1.2, 1.05, 0.5, -0.4, -1.3, -2.1, -2.4]
    tube([(0, 0, z) for z in zs], [0.45, 0.78, 0.86, 0.7, 0.45, 0.16, 0.03], o, seg=24)
    for z, r in ((0.55, 0.86), (-0.1, 0.77), (-0.8, 0.6)):
        tube([(math.cos(a) * r, math.sin(a) * r, z) for a in [math.pi + i * 0.12 for i in range(12)]], 0.045, mat('#e65a00'), seg=6)
    for a in (-2.8, -2.2, -1.57, -0.9, -0.3):
        frond((0, 0, 1.15), a, 1.9, m_leaf('#2f8f2d', '#8ed645', rib=None), rise=1.5 - 0.3 * abs(a + 1.57), droop=0.4)


def item_strawberry():
    berry(Vector((0, 0, 0)), 1.5)


def item_corn():
    cob(Vector((0, 0, -1.4)), (0.0, -0.05, 1), 1.5)


def item_egg():
    egg = mat('#f0d3ad', '#fffaf0', rough=0.35, coat=0.4)
    prof = [(-math.cos(a) * 1.7 + 0.1, math.sin(a) * (1.32 + 0.18 * math.cos(a))) for a in [math.pi * i / 40 for i in range(41)]]
    tube([(0, 0, z) for z, _ in prof], [max(r, 0.001) for _, r in prof], egg, seg=48)


def item_wool():
    light = mat('#e2c08a', '#fff1d2', rough=0.8)
    deep = mat('#cfa668', '#f3dbb0', rough=0.8)
    ball((0, 0, 0), 1.6, deep)
    for k, (tx, ty) in enumerate(((0.3, 0.5), (1.2, -0.4), (-0.9, 0.2))):
        ca, sa, cb, sb = math.cos(tx), math.sin(tx), math.cos(ty), math.sin(ty)
        for off in (-0.7, -0.42, -0.14, 0.14, 0.42, 0.7):
            r = math.sqrt(1.66 ** 2 - off * off)
            pts = []
            for i in range(41):
                a = TAU * i / 40
                x, y, z = math.cos(a) * r, math.sin(a) * r, off
                y, z = y * ca - z * sa, y * sa + z * ca
                x, z = x * cb + z * sb, -x * sb + z * cb
                pts.append((x, y, z))
            tube(pts, 0.13, light if k % 2 else deep, seg=8)
    tube([(1.2, -0.6, -1.3), (1.9, -0.6, -1.55), (2.4, -0.6, -1.35)], 0.12, light, seg=8)


def item_milk():
    glass = mat('#e6eef6', '#ffffff', rough=0.12, coat=1)
    zs = [(-1.9, 0.9), (-1.75, 1.05), (0.4, 1.05), (1.0, 0.62), (1.6, 0.58)]
    tube([(0, 0, z) for z, _ in zs], [r for _, r in zs], glass, seg=32)
    blue = mat('#1f7fd6', '#5fb6ff', rough=0.3, coat=0.6)
    tube([(0, 0, 1.55), (0, 0, 2.15)], [0.76, 0.72], blue, seg=32)
    tube([(0, 0, -1.05), (0, 0, -0.1)], 1.09, mat('#5fb6ff', '#a9dcff', rough=0.4), seg=32)


ITEMS = {k[5:]: v for k, v in list(globals().items()) if k.startswith('item_')}
ROUND = ((64, 64), (32, 32), (256, 256))


SPRITES = {
    'icon_coin': (coin, (48, 48), (24, 24), (192, 192)),
    'icon_star': (star, (60, 60), (30, 30), (240, 240)),
    'fx_sparkle': (sparkle, (40, 40), (20, 20), (160, 160)),
}
SPRITES.update({f'bubble_{k}': (lambda k=k: bubble(k), *ROUND) for k in ITEMS})
