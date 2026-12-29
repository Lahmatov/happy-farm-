"""Buildings, trees and other scenery."""
import math

from mathutils import Vector, noise  # noqa: F401

from kit import (HALF, UP, ball, box, everything, fuse, ground, group, ink_width, iso, j, leaf, mat, mesh, rgb, rnd, shadow_catcher, tube)  # noqa: F401
from shapes import *  # noqa: F401,F403


def foliage(c, r, count, size, low, high, seed_dir=None):
    """A puffy crown: a core plus many overlapping leaves facing outwards."""
    c = Vector(c)
    r = Vector(r if not isinstance(r, (int, float)) else (r, r, r))
    m = mat(low, high, rough=0.5, coat=0.15, noise=0.18, scale=0.8)
    ball(c, tuple(r * 0.93), mat(low, high, rough=0.8, noise=0.2, scale=0.8), seg=24)
    leaves = m_leaf(low, high, rib=None, coat=0.15)
    for i in range(count):
        z = 1 - 1.75 * (i + 0.5) / count
        a = i * 2.39996 + j(0.2)
        q = math.sqrt(max(0, 1 - z * z))
        d = Vector((q * math.cos(a), q * math.sin(a), z))
        if d.y > 0.55:
            continue
        p = c + Vector((d.x * r.x, d.y * r.y, d.z * r.z)) * 0.93
        leaf(p, a + j(0.4), size * rnd.uniform(0.85, 1.2), size * 0.42, leaves if i % 2 else m, rise=math.asin(max(-1, min(1, d.z))) * 0.6 + 0.35, droop=1.3, n=6, fold=0.15, tip=0.9)


def apple(p, r=0.5):
    ball(p, (r, r, r * 0.95), mat('#c40d1d', '#ff4a3a', rough=0.2, coat=0.9), seg=20)
    tube([Vector(p) + Vector((0, 0, r * 0.8)), Vector(p) + Vector((0.05, 0, r * 1.35))], 0.05, mat('#6b4423'), seg=6)


def trunk(h, r=0.75):
    m = mat('#6f4320', '#b67a45', rough=0.85, noise=0.35, scale=1.4, bump=0.5)
    tube([(0, 0, 0), (0, 0, 0.35), (0.08, 0, h * 0.4), (0, 0, h)], [r * 1.65, r * 1.12, r * 0.85, r * 0.8], m, seg=18)
    for a in (-2.6, -1.5, -0.4, 1.0):
        tube([(math.cos(a) * r * 0.7, math.sin(a) * r * 0.7, 0.45), (math.cos(a) * r * 2.0, math.sin(a) * r * 2.0, 0.02)], [r * 0.45, r * 0.15], m, seg=10)


def tree():
    trunk(5.2)
    crowns = [((0, 0.3, 9.4), 3.5), ((-2.9, 0, 7.6), 2.7), ((2.9, 0, 7.6), 2.7), ((-0.2, -1.5, 7.0), 2.8), ((0, 0, 11.8), 2.5), ((-2.0, -0.4, 10.2), 2.3), ((2.1, -0.4, 10.2), 2.3)]
    for c, r in crowns:
        foliage(c, r, 150, 1.15, '#2c8428', '#9adb45')
    for p in ((-3.5, -2.45, 8.0), (-1.2, -4.2, 7.6), (1.4, -4.1, 7.0), (3.5, -2.5, 8.2), (0.2, -3.2, 10.3), (-2.2, -2.7, 10.9), (2.4, -2.7, 10.7), (0.6, -2.4, 12.6)):
        apple(Vector(p) + Vector((p[0] * 0.05, -0.75, 0.15)), 0.62)
    shadow_catcher(30, True)


def pine():
    trunk(3.0, 0.65)
    for k in range(5):
        z, r = 2.7 + k * 2.15, 3.7 - k * 0.68
        n = 26 - k * 3
        m = m_leaf('#1f6b3a', '#5fbf5a', rib=None, coat=0.1)
        for ring in range(3):
            for i in range(n):
                a = TAU * (i + ring * 0.33) / n + j(0.08)
                leaf(Vector((math.cos(a) * 0.4, math.sin(a) * 0.4, z + 1.9 - ring * 0.45)), a, r * (0.72 + 0.17 * ring), 0.42, m, rise=0.05 - 0.1 * ring, droop=0.75, n=8, fold=0.3, tip=0.8)
    core = mat('#1f6b3a', '#4fae52', rough=0.7)
    tube([(0, 0, 3.4), (0, 0, 8.5), (0, 0, 14.6)], [2.2, 1.2, 0.05], core, seg=20)
    for k in range(3):
        for i in range(8):
            a = TAU * (i + k * 0.5) / 8
            leaf((0, 0, 14.5 - 0.75 * k), a, 0.9 + 0.35 * k, 0.24 + 0.05 * k, m_leaf('#1f6b3a', '#5fbf5a', rib=None, coat=0.1), rise=-0.75, droop=0.35, n=6, fold=0.3)
    shadow_catcher(30, True)


def bush():
    for c, r in (((-1.7, 0, 1.35), (1.75, 1.5, 1.5)), ((1.7, 0, 1.3), (1.75, 1.5, 1.45)), ((0, 0.2, 2.1), (2.0, 1.6, 1.8)), ((0, -0.9, 1.1), (1.8, 1.2, 1.2))):
        foliage(c, r, 110, 0.85, '#2f8a2b', '#97d846')
    for x, z, c in ((-2.5, 1.7, '#ff7fb0'), (-1.2, 2.5, '#ffffff'), (0.1, 3.2, '#ff7fb0'), (1.3, 2.4, '#ffd83a'), (2.6, 1.6, '#ff7fb0'), (0.2, 1.7, '#ffffff'), (-1.3, 1.1, '#ffd83a'), (1.4, 1.1, '#ff7fb0')):
        daisy((x * 1.02, -2.75 + 0.28 * abs(x), z - 0.1), c, '#ffb21c' if c != '#ffd83a' else '#f08a12', 0.42, 0.3, 6)
    shadow_catcher(30, True)


def flowers():
    for _ in range(26):
        blades((j(2.3), j(1.8), 0), rnd.uniform(0.7, 1.2), 5)
    kinds = [('#ff6fa5', '#ffd23a'), ('#ffffff', '#ffb91c'), ('#ffcf2e', '#f08a12'), ('#ff8a3c', '#ffe27a'), ('#b586f5', '#ffe27a')]
    for i, (x, y) in enumerate(((-2.2, 0.2), (-1.2, -1.2), (-0.6, 1.2), (0.3, -0.2), (1.1, -1.5), (1.4, 0.9), (2.3, -0.3), (-1.7, 1.5), (0.4, 2.0))):
        p, e = kinds[i % 5]
        for s in (-1, 1):
            leaf((x, y, 0), j(3), 0.9, 0.16, m_grass(), rise=1.1, droop=1.2, n=6)
        daisy((x, y, 0), p, e, 0.56, rnd.uniform(1.2, 2.1), 7)
    shadow_catcher(30, True)


def tuft():
    for i in range(9):
        a = TAU * i / 9
        leaf((math.cos(a) * 0.25, math.sin(a) * 0.2, 0), a, rnd.uniform(1.4, 2.0), 0.15, m_grass(), rise=1.4, droop=0.9, n=8)
    shadow_catcher(30, True)


def roof(w, d, h, z, material, over=0.5, t=0.35):
    """Gable roof with the ridge along Y."""
    a = math.atan2(h, w / 2)
    ln = math.hypot(w / 2, h) + over
    out = []
    for s in (-1, 1):
        cx = s * (ln / 2) * math.cos(a)
        out.append(box((cx, 0, z + h - (ln / 2) * math.sin(a) + 0.1), (ln, d + 2 * over, t), material, 0.1, (0, s * a, 0)))
    return out


def barn():
    red, red2 = m_wood('#a8241c', '#de4a36'), m_wood('#971d18', '#c93b2b')
    white = mat('#efe6d6', '#ffffff', rough=0.5)
    w, d, h = 7.4, 7.0, 4.6
    n = 9
    for i in range(n):  # planks on the two visible walls
        x = -w / 2 + (i + 0.5) * w / n
        top = h + (1 - abs(x) / (w / 2)) * 3.0
        box((x, -d / 2, top / 2), (w / n - 0.05, 0.35, top), red if i % 2 else red2, 0.06)
        y = -d / 2 + (i + 0.5) * d / n
        for s in (-1, 1):
            box((s * w / 2, y, h / 2), (0.35, d / n - 0.05, h), red2 if i % 2 else red, 0.06)
    box((0, 0, h / 2), (w - 0.2, d - 0.2, h), red2, 0)
    slate = mat('#7a4a33', '#c98a5c', rough=0.7, noise=0.25, scale=1.2, bump=0.2)
    roof(w, d, 3.2, h, slate, 0.75, 0.4)
    a = math.atan2(3.2, w / 2)
    ln = math.hypot(w / 2, 3.2) + 0.75
    for s in (-1, 1):
        for k in range(5):
            t = (k + 0.7) / 5 * ln
            box((s * t * math.cos(a), 0, h + 3.2 - t * math.sin(a) + 0.38), (0.22, d + 1.5, 0.16), mat('#a9704a', '#dba274', rough=0.7), 0.06, (0, s * a, 0))
        box((s * ln / 2 * math.cos(a), -d / 2 - 0.72, h + 3.2 - ln / 2 * math.sin(a) + 0.05), (ln, 0.25, 0.6), white, 0.08, (0, s * a, 0))
    box((0, 0, h + 3.6), (0.7, d + 1.6, 0.35), mat('#a9704a', '#dba274', rough=0.7), 0.12)
    for s in (-1, 1):
        box((s * (w / 2 - 0.05), -d / 2 - 0.12, h / 2), (0.5, 0.4, h), white, 0.08)
    y = -d / 2 - 0.25
    box((0, y, 1.75), (3.5, 0.2, 3.5), m_wood('#7e4a22', '#b67436'), 0.05)
    for x, z, sx, sz, r in ((0, 3.5, 3.9, 0.36, 0), (-1.75, 1.75, 0.36, 3.6, 0), (1.75, 1.75, 0.36, 3.6, 0), (0, 1.75, 0.28, 3.5, 0), (-0.88, 1.75, 0.26, 3.75, 0.45), (0.88, 1.75, 0.26, 3.75, -0.45)):
        box((x, y - 0.15, z), (sx, 0.22, sz), white, 0.06, (0, r, 0))
    box((0, y, 5.45), (1.7, 0.25, 1.5), mat('#4a2c16', rough=0.9), 0.05)
    hay = mat('#d99a2c', '#ffe07a', rough=0.9, bump=0.6, noise=0.4, scale=3)
    ball((0, y - 0.15, 5.05), (0.8, 0.4, 0.5), hay)
    for x, z, sx, sz in ((0, 6.25, 2.0, 0.26), (0, 4.7, 2.0, 0.26), (-0.9, 5.45, 0.26, 1.6), (0.9, 5.45, 0.26, 1.6)):
        box((x, y - 0.1, z), (sx, 0.3, sz), white, 0.06)
    for s, yy in ((1, -1.3), (1, 1.6)):
        for q, m_ in ((0.0, white), (0.08, mat('#8fd2f2', '#dff5ff', rough=0.1, coat=1))):
            sz = 1.5 if q == 0 else 1.15
            box((s * (w / 2 + 0.12 + q), yy, 2.7), (0.3, sz, sz), m_, 0.05)
    group(everything(), (0.0, 0, 0), 0.62)
    for p in ((-5.4, -4.6), (-4.3, -5.9)):
        bale(p, 0.95)
    for _ in range(22):
        a = rnd.uniform(-2.9, -0.2)
        blades((math.cos(a) * 6.2 + 0.5, math.sin(a) * 5.9, 0), rnd.uniform(0.7, 1.1), 5)
    shadow_catcher(30, True)


def bale(p, r=1.5, turn=0.5):
    before = set(everything())
    straw = mat('#c98d25', '#ffdf78', rough=0.9, noise=0.45, scale=3.2, bump=0.8)
    n = 28
    pts = [Vector((0, y, r)) for y in (-r * 0.95, -r * 0.85, r * 0.85, r * 0.95)]
    tube(pts, [r * 0.93, r, r, r * 0.93], straw, seg=n)
    y = -r * 0.97
    spiral = [Vector((math.cos(a) * r * 0.86 * (1 - a / 26), y, r + math.sin(a) * r * 0.86 * (1 - a / 26))) for a in [i * 0.35 for i in range(68)]]
    tube(spiral, 0.07 * r, mat('#b87a1e', '#e9b84c', rough=0.9), seg=6)
    for yy in (-r * 0.45, r * 0.45):
        tube([Vector((math.cos(a) * r * 1.01, yy, r + math.sin(a) * r * 1.01)) for a in [TAU * i / 30 for i in range(31)]], 0.05 * r, mat('#a86a2a', rough=0.8), seg=6)
    for _ in range(60):
        a, yy = j(3.14), j(r * 0.9)
        q = Vector((math.cos(a) * r, yy, r + math.sin(a) * r))
        tube([q, q + Vector((math.cos(a) * 0.12 + j(0.2), j(0.3), math.sin(a) * 0.12))], 0.025, mat('#e8b440', '#fff0b0', rough=0.8), seg=4)
    group([o for o in everything() if o not in before], (p[0], p[1], 0), turn)


def hay():
    bale((-1.55, 0.6), 1.55, 0.55)
    bale((1.75, -0.6), 1.45, 0.35)
    bale((0.1, 0.4), 1.35, 0.45)
    group(everything()[-66:], (0, 0, 2.55))
    for _ in range(40):
        p = Vector((j(3.4), j(2.4) - 0.8, 0.05))
        tube([p, p + Vector((j(0.5), j(0.5), 0.05))], 0.04, mat('#e8b440', '#fff0b0', rough=0.8), seg=5)
    shadow_catcher(30, True)


def pond():
    n = 72

    def rim(a):
        return 1 + 0.10 * math.sin(2 * a + 0.6) + 0.06 * math.sin(3 * a)

    def ring(k, z):
        return [Vector((math.cos(TAU * i / n) * 7.0 * k * rim(TAU * i / n), math.sin(TAU * i / n) * 5.6 * k * rim(TAU * i / n), z)) for i in range(n)]

    def disc(k, z, m):
        v = ring(k, z)
        mesh(v, [tuple(range(n))], m, smooth=False)
    disc(1.0, 0.02, mat('#c9a35c', '#ecd08c', rough=0.95, noise=0.3, scale=2))
    disc(0.90, 0.05, mat('#4db7dc', '#7fd9ee', rough=0.08, coat=1, noise=0.4, scale=0.35))
    disc(0.68, 0.07, mat('#2f9fd0', '#58c4e6', rough=0.06, coat=1, noise=0.4, scale=0.35))
    for i in range(30):
        a = TAU * i / 30 + j(0.08)
        p = Vector((math.cos(a) * 7.05 * rim(a), math.sin(a) * 5.65 * rim(a), 0))
        if i % 3 == 0:
            stone(p, rnd.uniform(0.45, 0.8))
        else:
            blades(p, rnd.uniform(0.9, 1.5), 6)
    for x, y, r in ((-2.8, -1.2, 0.95), (-1.3, -2.3, 0.7), (2.9, 1.4, 0.85), (3.6, -0.6, 0.6)):
        v = [Vector((0, 0, 0))] + [Vector((math.cos(a) * r, math.sin(a) * r, 0)) for a in [0.35 + (TAU - 0.7) * i / 22 for i in range(23)]]
        mesh([p + Vector((x, y, 0.14)) for p in v], [(0, i, i + 1) for i in range(1, 23)], mat('#3a9a3a', '#7fce4c', rough=0.4, coat=0.4, noise=0.2, scale=1))
    for x, y in ((-2.7, -1.0), (3.0, 1.5)):
        for layer, (k, up) in enumerate(((7, 0.35), (5, 0.8))):
            for i in range(k):
                leaf((x, y, 0.25), TAU * i / k + layer, 0.75 - 0.15 * layer, 0.2, mat('#ff8fc0', '#ffe0ee', rough=0.4, sss=0.2), rise=up + 0.3, droop=-0.3, n=7, fold=0.4)
        ball((x, y, 0.45), 0.16, mat('#ffcf2e'), seg=12)
    for x, h in ((5.0, 4.4), (5.6, 3.6), (4.5, 3.4)):
        y = 3.4
        tube([(x, y, 0), (x + 0.1, y, h)], 0.08, m_grass(), seg=6)
        ball((x + 0.1, y, h), (0.22, 0.22, 0.72), mat('#6b3f1d', '#9a6030', rough=0.8), seg=14)
        leaf((x, y, 0), j(3), h * 0.9, 0.18, m_grass(), rise=1.5, droop=0.5)
    shadow_catcher(30, True)


def windmill():
    stonew = mat('#d9c7a6', '#fff6e2', rough=0.8, noise=0.15, scale=1.2, bump=0.15)
    pts = [(0, 0, 0), (0, 0, 0.5), (0, 0, 9.0), (0, 0, 9.4)]
    tube(pts, [3.35, 3.2, 2.1, 2.1], stonew, seg=40)
    tube([(0, 0, 0), (0, 0, 1.0)], [3.55, 3.4], mat('#8d8478', '#c4bbac', rough=0.85, noise=0.3, scale=2, bump=0.5), seg=40)
    red = mat('#a8301f', '#e8623f', rough=0.55, noise=0.12, scale=1)
    tube([(0, 0, 9.2), (0, 0, 9.5), (0, 0, 11.2), (0, 0, 12.4)], [2.75, 2.7, 1.3, 0.05], red, seg=40)
    ball((0, 0, 12.4), 0.28, mat('#e79a10', '#ffe05a', rough=0.3))
    white = mat('#efe6d6', '#ffffff', rough=0.5)
    wood = m_wood()
    box((0, -3.12, 1.7), (1.9, 0.5, 3.1), wood, 0.1)
    ball((0, -3.1, 3.2), (0.95, 0.27, 0.8), wood)
    ball((0.55, -3.45, 1.7), 0.12, mat('#ffd23a', rough=0.3))
    for z, x in ((5.6, 0), (5.0, -1.9)):
        y = -math.sqrt(max(0.1, (3.2 - (z - 0.5) * 0.13) ** 2 - x * x))
        box((x, y, z), (1.2, 0.35, 1.4), white, 0.1, (0, 0, math.atan2(x, -y) * 1.0))
        box((x * 1.04, y - 0.1, z), (0.85, 0.35, 1.05), mat('#7cc4ea', '#d5f1ff', rough=0.1, coat=1), 0.05, (0, 0, math.atan2(x, -y) * 1.0))
    tube([(0, -1.5, 9.0), (0, -3.3, 9.0)], 0.34, wood)
    for _ in range(22):
        a = rnd.uniform(-3.0, -0.1)
        blades((math.cos(a) * 3.7, math.sin(a) * 3.7, 0), rnd.uniform(0.8, 1.3), 5)
    shadow_catcher(30, True)


def sails():
    """Seen from the front; the game turns them on the windmill hub."""
    hub = Vector((0, 0, 0))
    wood = m_wood()
    ball(hub, 0.5, wood)
    for k in range(4):
        a = k * TAU / 4
        d, s = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        box(hub + d * 2.9 + Vector((0, -0.12, 0)), (5.8, 0.24, 0.24), wood, 0.05, (0, -a, 0))
        box(hub + d * 3.55 + s * 0.66 + Vector((0, -0.05, 0)), (4.1, 0.08, 1.15), mat('#f4ead8', '#ffffff', rough=0.7), 0.02, (0, -a, 0))
        for t in (1.5, 2.5, 3.5, 4.5, 5.6):
            box(hub + d * t + s * 0.62 + Vector((0, -0.16, 0)), (0.13, 0.12, 1.3), wood, 0.03, (0, -a, 0))
        box(hub + d * 3.55 + s * 1.24 + Vector((0, -0.16, 0)), (4.2, 0.12, 0.13), wood, 0.03, (0, -a, 0))
    front()


def sunflowers():
    for x, y, h in ((-1.6, 0.5, 5.0), (0.2, -0.4, 6.2), (1.9, 0.4, 4.6)):
        st = mat('#4b9a2e', '#8fce45', rough=0.6)
        tube([(x, y, 0), (x + 0.1, y, h * 0.5), (x, y, h)], 0.16, st)
        for k in range(5):
            leaf((x, y, h * (0.15 + 0.13 * k)), k * 2.6 + 3.3, 1.9, 0.55, m_leaf(), rise=0.7, droop=1.4, tip=1.2)
        c = Vector((x, y - 0.25, h))
        f = Vector((-0.12, -0.95, 0.35)).normalized()
        a1 = f.cross(Vector((0, 0, 1))).normalized()
        a2 = a1.cross(f)
        for ring, (n, r) in enumerate(((16, 1.15), (14, 0.98))):
            for i in range(n):
                a = TAU * (i + 0.5 * ring) / n
                d = a1 * math.cos(a) + a2 * math.sin(a)
                ball(c + d * r * 0.82 + f * 0.06 * ring, (0.50, 0.2, 0.07), mat('#f59a0c', '#ffd62e', rough=0.45), (d + f * 0.12).to_track_quat('X', 'Z').to_euler(), seg=12)
        ball(c + f * 0.08, (0.72, 0.72, 0.3), mat('#4a2a10', '#8a5522', rough=0.8, bump=0.9, scale=7), f.to_track_quat('Z', 'Y').to_euler(), seg=26)
    for _ in range(14):
        blades((j(2.4), j(1.2), 0), rnd.uniform(0.8, 1.2), 5)
    shadow_catcher(30, True)


def stones():
    stone((-0.9, 0.2, 0), 1.25, 0.8)
    stone((0.9, -0.2, 0), 0.85, 0.75)
    stone((0.1, -1.0, 0), 0.45)
    for x, y in ((-2.1, -0.4), (1.8, -0.7), (0.4, 0.9), (-0.7, -1.2)):
        blades((x, y, 0), 1.1, 6)
    shadow_catcher(30, True)


SPRITES = {
    'decor_tree': (tree, (224, 164), (70, 144), (896, 656)),
    'decor_pine': (pine, (188, 176), (48, 150), (752, 704)),
    'decor_bush': (bush, (116, 76), (46, 54), (464, 304)),
    'decor_flowers': (flowers, (92, 60), (34, 44), (368, 240)),
    'decor_tuft': (tuft, (52, 28), (18, 20), (208, 112)),
    'decor_barn': (barn, (224, 164), (90, 120), (896, 656)),
    'decor_hay': (hay, (136, 88), (46, 64), (544, 352)),
    'decor_pond': (pond, (188, 112), (86, 66), (752, 448)),
    'decor_windmill': (windmill, (184, 164), (52, 140), (736, 656)),
    'decor_sails': (sails, (128, 128), (64, 64), (512, 512)),
    'decor_sunflowers': (sunflowers, (128, 96), (36, 82), (512, 384)),
    'decor_stones': (stones, (72, 44), (28, 30), (288, 176)),
}
