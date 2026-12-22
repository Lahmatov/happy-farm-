"""Every sprite of the game as a small 3D model. Original designs, nothing traced or copied.

Each function builds one sprite in an empty scene. SPRITES at the bottom maps names to
(builder, canvas size, ground anchor, output pixels)."""
import math

from mathutils import Vector, noise

from kit import (HALF, UP, ball, box, everything, fuse, ground, group, iso, j, leaf, mat, mesh, rgb, rnd, shadow_catcher, tube)

TAU = 2 * math.pi

# Palette. Leaves run from a cool deep green to a warm yellow green.


def m_grass():
    return mat('#5aa52a', '#b4e052', rough=0.7, noise=0.25, scale=0.9)


def m_ground():
    return mat('#6bb531', '#8ccb43', rough=0.95, noise=0.35, scale=0.55, bump=0.25)


def m_leaf(low='#2f8a2b', high='#8fd440', rib='#c9ec7c', coat=0.25):
    return mat(low, high, rough=0.42, coat=coat, rib=rib, noise=0.10, scale=1.4)


def m_wood(low='#8a5527', high='#cf9350'):
    return mat(low, high, rough=0.6, noise=0.28, scale=1.6, bump=0.15)


# ------------------------------------------------------------------ ground tiles


def slab(half, z0, z1, material, inset=0.0):
    c = [Vector((half, 0, 0)), Vector((0, half, 0)), Vector((-half, 0, 0)), Vector((0, -half, 0))]
    v = [p + Vector((0, 0, z0)) for p in c] + [p + Vector((0, 0, z1)) for p in c]
    fc = [(0, 1, 2, 3), (4, 5, 6, 7)] + [(i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4) for i in range(4)]
    o = mesh(v, fc, material, smooth=False)
    return o


def surface(half, height, material, n=110):
    """Square patch of ground (turned 45 degrees) with height(u, v) relief; u, v in -0.5..0.5."""
    v, f = [], []
    for a in range(n + 1):
        for b in range(n + 1):
            u, w = a / n - 0.5, b / n - 0.5
            p = iso(u, w) * (half / HALF)
            v.append((p.x, p.y, height(u, w)))
    for a in range(n):
        for b in range(n):
            k = a * (n + 1) + b
            f.append((k, k + 1, k + n + 2, k + n + 1))
    return mesh(v, f, material)


def blades(p, size=1.0, count=5, material=None, spread=0.16):
    material = material or m_grass()
    for i in range(count):
        a = TAU * i / count + j(0.6)
        q = Vector(p) + Vector((math.cos(a), math.sin(a), 0)) * spread * size * rnd.random()
        leaf(q, a, size * rnd.uniform(0.7, 1.15), 0.075 * size + 0.02, material, rise=1.45, droop=rnd.uniform(0.3, 1.0), n=5, fold=0.3)


def base_tile():
    """Earth sides under a turf top. Slightly oversized so neighbours never show a seam."""
    h = HALF + 0.03
    slab(h, -0.95, -0.2, mat('#7a4a22', '#a56a35', rough=0.95, noise=0.35, scale=1.3, bump=0.5))
    slab(h, -0.32, -0.01, mat('#4f9425', '#7cc03a', rough=0.9, noise=0.2, scale=1.5))


def fringe(per_edge=26, size=0.55, front_only=False):
    """Little grass blades along the rim: they hide the hard edge of the slab."""
    for e in range(4):
        for i in range(per_edge):
            t = (i + rnd.random()) / per_edge - 0.5
            u, v = [(0.488, t), (t, 0.488), (-0.488, t), (t, -0.488)][e]
            if front_only and e > 1:
                continue
            blades(iso(u, v), size * rnd.uniform(0.7, 1.1), 3)


def daisy(p, petal='#ffffff', eye='#ffc928', size=0.34, stem=0.35, petals=8):
    p = Vector(p)
    tube([p, p + Vector((0, 0, stem))], 0.035, m_grass(), seg=6)
    c = p + Vector((0, 0, stem))
    tilt = Vector((0, -0.45, 1)).normalized()
    ax = tilt.cross(Vector((1, 0, 0))).normalized()
    ay = tilt.cross(ax)
    mp = mat(petal, petal, rough=0.5, sss=0.2)
    rot = tilt.to_track_quat('Z', 'Y').to_euler()
    for i in range(petals):
        a = TAU * i / petals
        d = ax * math.cos(a) + ay * math.sin(a)
        ball(c + d * size * 0.62, (size * 0.36, size * 0.36, size * 0.16), mp, rot, seg=12)
    ball(c + tilt * size * 0.14, size * 0.36, mat(eye, eye, rough=0.5), seg=12)


def stone(p, r, squash=0.62):
    o = ball(Vector(p) + Vector((0, 0, r * 0.25)), (r, r * 0.85, r * squash), mat('#8d8f93', '#d2d3d0', rough=0.8, noise=0.25, scale=1.5, bump=0.3), (0, 0, j(3)), seg=20)
    return o


def soil(wet):
    base_tile()
    turf = lambda u, v: 0.03 * noise.noise(Vector((u * 9, v * 9, 0)))
    surface(HALF, turf, m_ground(), 60)
    top = ('#4a2811', '#86512a') if wet else ('#8a5426', '#cb8d4e')
    m = mat(*top, rough=0.45 if wet else 0.95, coat=0.25 if wet else 0, noise=0.22, scale=2.2, bump=0.55)
    lim = 0.445

    def h(u, v):
        edge = min(1, max(0, (0.5 - max(abs(u), abs(v))) / 0.07))
        row = 0.5 + 0.5 * math.cos(v / (2 * lim) * lim / 0.445 * TAU * 5)
        lump = 0.10 * noise.noise(Vector((u * 26, v * 26, 3))) + 0.10 * noise.noise(Vector((u * 11, v * 11, 9)))
        return -0.10 + edge * (0.16 + 0.52 * row ** 0.8 + lump)

    surface(HALF * lim * 2, h, m, 150)
    clod = mat(*top, rough=0.6 if wet else 0.95, coat=0.2 if wet else 0, noise=0.2, scale=2, bump=0.4)
    for _ in range(46):
        u, v = j(0.40), j(0.40)
        r = rnd.uniform(0.07, 0.17)
        ball(iso(u, v) * 0.93 + Vector((0, 0, h(u / 1, v / 1) + r * 0.3)), (r, r * 0.8, r * 0.7), clod, (j(1), j(1), j(3)), seg=10)
    if wet:
        drop = mat('#cfeaff', '#ffffff', rough=0.05, coat=1)
        for _ in range(26):
            u, v = j(0.40), j(0.40)
            ball(iso(u, v) * 0.93 + Vector((0, 0, h(u, v) + 0.05)), rnd.uniform(0.035, 0.06), drop, seg=10)
    fringe(24, 0.5)


def meadow(variant):
    base_tile()
    surface(HALF, lambda u, v: 0.10 * noise.noise(Vector((u * 5 + variant * 7, v * 5, 1))), m_ground(), 60)
    for _ in range(150):
        blades(iso(j(0.47), j(0.47)), rnd.uniform(0.45, 0.85), 4)
    fringe(24, 0.55)
    for _ in range([3, 2, 4][variant]):
        daisy(iso(j(0.36), j(0.36)), size=0.32, stem=0.55)
    if variant == 0:
        stone(iso(0.18, -0.12), 0.55)
        stone(iso(0.27, -0.10), 0.34)
    if variant == 1:
        for _ in range(3):
            daisy(iso(j(0.33), j(0.33)), '#ffd83a', '#f4a11c', 0.30, 0.5)
    if variant == 2:
        stone(iso(-0.22, 0.2), 0.42)


def soil_next():
    meadow(1)
    w = m_wood()
    tube([(0, 0, 0), (0, 0, 3.0)], 0.3, w)
    box((0, -0.32, 3.75), (3.9, 0.42, 2.5), w, 0.22, (0, 0, 0.0))
    for z in (3.15, 4.35):
        box((0, -0.45, z), (3.5, 0.3, 0.9), m_wood('#a3672f', '#e0a761'), 0.12)
    gold = mat('#f09a12', '#ffd94a', rough=0.28, coat=0.6)
    pts = [Vector((math.cos(a) * 0.52, -0.95, 4.02 + math.sin(a) * 0.62)) for a in [math.pi * i / 12 for i in range(13)]]
    tube([pts[0] - Vector((0, 0, 0.4))] + pts + [pts[-1] - Vector((0, 0, 0.4))], 0.15, mat('#b9c2cc', '#f4f7fa', rough=0.25, coat=0.5))
    box((0, -0.95, 3.4), (1.7, 0.6, 1.35), gold, 0.25)
    ball((0, -1.28, 3.5), 0.2, mat('#5b3510', rough=0.6))
    box((0, -1.27, 3.25), (0.16, 0.12, 0.42), mat('#5b3510', rough=0.6), 0.03)


# ------------------------------------------------------------------ crops

SPOTS = [ground(x, y) for x, y in ((17.3, -8.6), (-17.3, -8.6), (17.3, 8.6), (-17.3, 8.6), (0, 0))]
CORN_SPOTS = [ground(5.1, -8.2), ground(18, 7.5), ground(-19, 2)]
BED = 0.35  # crops stand on the ridges of the soil


def sprout(p, size=1.0, leaves=2, material=None):
    material = material or m_leaf('#4fa52f', '#b2e65a')
    tube([p, p + Vector((0, 0, 0.45 * size))], 0.09 * size, material, seg=8)
    a0 = j(0.5)
    for i in range(leaves):
        leaf(p + Vector((0, 0, 0.4 * size)), a0 + TAU * i / leaves, 1.15 * size, 0.36 * size, material, rise=0.95, droop=0.9, n=9)


def radish(p, st):
    if st == 0:
        return sprout(p, 1.15, 3)
    n, ln, w = [(5, 2.0, 0.55), (8, 2.9, 0.75), (9, 3.3, 0.82)][st - 1]
    top = p
    if st == 3:
        ball(p + Vector((0, 0, 0.5)), (1.02, 1.02, 1.0), mat('#d81e4c', '#e0063a', rough=0.25, coat=0.7))
        top = p + Vector((0, 0, 1.35))
    m = m_leaf('#2c8a2f', '#86d13f')
    a0 = j(3)
    for i in range(n):
        inner = i % 3 == 2
        leaf(top, a0 + TAU * i / n * 1.0 + j(0.2), ln * (0.8 if inner else 1) * rnd.uniform(0.9, 1.08), w * (0.85 if inner else 1), m,
             rise=1.45 if inner else 1.15, droop=0.9 if inner else 1.45, ruffle=0.14, tip=1.5)


def wheat(p, st):
    n = [7, 11, 12, 13][st]
    h = [1.3, 2.7, 4.2, 4.7][st]
    stalk = [mat('#5aac32', '#b6e55c'), mat('#4b9f2c', '#a6dc4c'), mat('#6aa62c', '#cfe05a'), mat('#c08a24', '#f3cb52')][st]
    for i in range(n):
        a = TAU * i / n + j(0.3)
        r = 0.15 + 0.62 * math.sqrt(rnd.random())
        b = p + Vector((math.cos(a) * r, math.sin(a) * r, 0))
        lean = Vector((math.cos(a), math.sin(a), 0)) * rnd.uniform(0.25, 0.75)
        hh = h * rnd.uniform(0.82, 1.08)
        pts = [b + lean * (t * t) + Vector((0, 0, hh * t)) for t in (0, 0.3, 0.6, 0.85, 1)]
        if st < 2:
            leaf(b, a, hh * 1.1, 0.16, stalk, rise=1.5, droop=0.9, n=8)
            continue
        tube(pts, 0.065, stalk, seg=6)
        if i % 2 == 0:
            leaf(pts[1], a + 1, 1.7, 0.13, stalk, rise=1.2, droop=1.8, n=8)
        d = (pts[-1] - pts[-2]).normalized()
        side = d.cross(Vector((0, 1, 0))).normalized()
        grain = mat('#8dbb35', '#d8e66a', rough=0.5) if st == 2 else mat('#e39a1d', '#ffdf6e', rough=0.42, coat=0.25)
        k = 1.0 if st == 3 else 0.78
        for g in range(7):
            c = pts[-1] + d * (g * 0.23 * k)
            for sgn in (-1, 1):
                ball(c + side * sgn * 0.14 * k + Vector((0, -0.05, 0)), (0.15 * k, 0.15 * k, 0.24 * k), grain, (0, sgn * 0.45, 0), seg=10)
        ball(pts[-1] + d * (1.65 * k), (0.12 * k, 0.12 * k, 0.24 * k), grain, seg=10)


def frond(p, a, ln, material, rise=1.35, droop=0.9):
    """Feathery carrot leaf: a stem with paired leaflets that shrink towards the tip."""
    out = Vector((math.cos(a), math.sin(a), 0))
    n, pts = 11, [Vector(p)]
    for i in range(n):
        ang = rise - droop * i / n
        pts.append(pts[-1] + (out * math.cos(ang) + Vector((0, 0, math.sin(ang)))) * ln / n)
    tube(pts, [0.09 * (1 - 0.7 * i / n) for i in range(n + 1)], material, seg=6)
    for i in range(3, n + 1):
        s = ln * 0.30 * (1.15 - i / n)
        for sgn in (-1, 1):
            leaf(pts[i], a + sgn * 1.0, s, s * 0.30, material, rise=0.7, droop=0.7, n=5, fold=0.1)
    leaf(pts[-1], a, ln * 0.16, ln * 0.05, material, rise=0.6, droop=0.4, n=5)


def carrot(p, st):
    if st == 0:
        return sprout(p, 1.05, 4, m_leaf('#56a834', '#bdea62'))
    m = m_leaf('#2f8f2d', '#8ed645', rib=None)
    n, ln = [(5, 2.1), (7, 3.2), (8, 3.7)][st - 1]
    top = p
    if st == 3:
        o = mat('#ff6a00', '#ff9d2e', rough=0.3, coat=0.6, sss=0.12)
        ball(p + Vector((0, 0, 0.3)), (0.95, 0.95, 1.05), o)
        for z, r in ((0.35, 0.965), (0.8, 0.86)):
            tube([p + Vector((math.cos(a) * r, math.sin(a) * r, z)) for a in [TAU * i / 24 for i in range(25)]], 0.045, mat('#e65a00', rough=0.4), seg=6)
        top = p + Vector((0, 0, 1.2))
    a0 = j(3)
    for i in range(n):
        frond(top, a0 + TAU * i / n + j(0.2), ln * rnd.uniform(0.88, 1.08), m, rise=1.5 if i % 2 else 1.2, droop=0.7 if i % 2 else 1.15)


def trefoil(p, a, size, material, tilt=0.5):
    for da, s in ((0, 1.0), (1.15, 0.9), (-1.15, 0.9)):
        leaf(p, a + da, size * s, size * 0.42 * s, material, rise=tilt, droop=0.9, teeth=0.13, n=12, tip=0.9, fold=0.18)


def berry(p, r, tilt=0.0):
    red = mat('#c5081f', '#ff3340', rough=0.22, coat=0.9, sss=0.15)
    b = ball(p, (r, r, r * 1.12), red)
    b2 = ball(p - Vector((0, 0, r * 0.55)), (r * 0.66, r * 0.66, r * 0.8), red)
    seed = mat('#ffe27a', rough=0.4)
    for ring, z in enumerate((-0.75, -0.35, 0.08, 0.48)):
        rr = (0.62, 0.90, 0.99, 0.86)[ring] * r
        for i in range(8):
            a = TAU * (i + ring % 2 * 0.5) / 8
            if math.sin(a) < 0.35:
                ball(p + Vector((math.cos(a) * rr, math.sin(a) * rr, z * r * 1.12)), r * 0.075, seed, seg=8)
    for i in range(6):
        leaf(p + Vector((0, 0, r * 1.05)), TAU * i / 6, r * 1.0, r * 0.26, m_leaf('#3c9a2e', '#93d948'), rise=0.35, droop=1.3, n=6)
    return b, b2


def strawberry(p, st):
    if st == 0:
        m = m_leaf('#4fa52f', '#b2e65a')
        tube([p, p + Vector((0, 0, 0.6))], 0.08, m, seg=8)
        return trefoil(p + Vector((0, 0, 0.55)), -1.57 + j(0.6), 1.05, m)
    m = m_leaf('#2a842e', '#79c93d', rib='#b6e272')
    n, h, sz = [(5, 0.95, 1.15), (9, 1.5, 1.35), (9, 1.6, 1.4)][st - 1]
    a0 = j(3)
    for i in range(n):
        a = a0 + TAU * i / (n - 1)
        r = 0 if i == n - 1 else 0.85 if st > 1 else 0.55
        q = p + Vector((math.cos(a) * r, math.sin(a) * r, h * (1.25 if r == 0 else rnd.uniform(0.7, 1.05))))
        tube([p, (p + q) / 2 + Vector((0, 0, 0.25)), q], 0.06, m, seg=6)
        trefoil(q, a, sz * rnd.uniform(0.9, 1.05), m)
    if st == 2:
        for a in (-2.6, -1.7, -0.8, 0.4, 2.2):
            daisy(p + Vector((math.cos(a) * 0.95, math.sin(a) * 0.95, 0.5)), size=0.42, stem=1.25, petals=5)
    if st == 3:
        for a, r, z in ((-2.55, 1.25, 1.0), (-1.55, 1.5, 0.75), (-0.6, 1.25, 1.05), (-2.0, 0.9, 1.9), (-0.95, 0.85, 2.0)):
            berry(p + Vector((math.cos(a) * r, math.sin(a) * r, z)), 0.56)


def cob(p, d, size=1.0, kernels=True):
    """Corn cob along direction d, husk open towards the camera."""
    d = Vector(d).normalized()
    a1 = d.cross(Vector((0, 1, 0))).normalized()
    a2 = d.cross(a1)
    core = mat('#f5a80f', '#ffd21f', rough=0.35, coat=0.5)
    L, R = 2.1 * size, 0.42 * size
    rows, around = 13, 12
    for r in range(rows):
        t = r / (rows - 1)
        rad = R * (1 - 0.55 * t ** 3) * (0.8 + 0.2 * min(1, t * 6))
        for k in range(around):
            a = TAU * (k + (r % 2) * 0.5) / around
            c = p + d * (t * L) + (a1 * math.cos(a) + a2 * math.sin(a)) * rad
            ball(c, 0.135 * size, core, seg=9)
    ball(p + d * L * 0.5, (R * 0.9, R * 0.9, L * 0.52), core, d.to_track_quat('Z', 'Y').to_euler(), seg=14)
    husk = m_leaf('#5aa935', '#b9e362', rib='#d9f09a')
    az = math.atan2(d.y, d.x)
    rise = math.asin(max(-1, min(1, d.z)))
    for da, ln in ((0.9, 2.0), (-0.9, 2.0), (2.6, 2.3), (-2.6, 2.3)):
        q = p + (a1 * math.cos(da) + a2 * math.sin(da)) * R * 0.8 - d * 0.1
        leaf(q, az + da * 0.35, ln * size, 0.42 * size, husk, rise=rise + 0.05, droop=0.25, n=10, fold=0.5)
    for i in range(7):
        q = p + d * (L * 1.0)
        tube([q, q + d * 0.35 + Vector((j(0.2), j(0.2), 0)), q + d * 0.5 + Vector((j(0.4), j(0.4), -0.1))], 0.035, mat('#c9762b', '#e8a95a'), seg=5)


def corn(p, st):
    if st == 0:
        m = m_leaf('#4fa52f', '#b2e65a')
        for i in range(4):
            leaf(p, TAU * i / 4 + 0.5, 1.7, 0.25, m, rise=1.4, droop=1.1, n=9)
        return
    h = [2.6, 5.2, 6.4][st - 1]
    m = m_leaf('#2f8d2e', '#8bd343', rib='#d3f08c')
    tube([p, p + Vector((0.05, 0, h * 0.5)), p + Vector((0, 0, h))], [0.24, 0.2, 0.1], mat('#5fa836', '#a7d957', rough=0.5))
    n = [5, 8, 8][st - 1]
    a0 = j(0.3) + 0.2
    for i in range(n):
        t = i / n
        leaf(p + Vector((0, 0, h * (0.08 + 0.80 * t))), a0 + math.pi * i + 0.55 * i, [2.4, 3.3, 3.5][st - 1] * (1 - 0.35 * t), 0.36, m, rise=1.15, droop=2.0, n=16, fold=0.35)
    if st >= 2:
        for i in range(8):
            a = TAU * i / 8
            q = p + Vector((0, 0, h - 0.1))
            tip = q + Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, 0.95 + 0.25 * (i % 2)))
            tube([q, (q + tip) / 2 + Vector((0, 0, 0.18)), tip], 0.06, mat('#d79a35', '#f7d678') if st == 3 else mat('#8fbf43', '#d6e67e'), seg=6)
    if st == 3:
        cob(p + Vector((-0.25, -0.45, h * 0.36)), (-0.62, -0.35, 1), 1.0)
        cob(p + Vector((0.25, -0.45, h * 0.50)), (0.62, -0.30, 1), 0.9)


CROP = dict(radish=radish, wheat=wheat, carrot=carrot, strawberry=strawberry, corn=corn)


def crop(cid, st):
    for p in (CORN_SPOTS if cid == 'corn' else SPOTS):
        CROP[cid](p + Vector((0, 0, 0.0)), st)
    group(everything(), (0, 0, BED))
    shadow_catcher(HALF * 0.94).location.z = BED * 0.9


# ------------------------------------------------------------------ pen and animals


def pen():
    base_tile()
    surface(HALF, lambda u, v: 0.02, m_ground(), 20)
    straw = mat('#d99a2c', '#ffdf7a', rough=0.85, noise=0.4, scale=2.5, bump=0.5)
    surface(HALF * 0.9, lambda u, v: 0.02 + 0.32 * min(1, (0.5 - max(abs(u), abs(v))) / 0.10) + 0.08 * noise.noise(Vector((u * 14, v * 14, 0))), straw, 80)
    ms = [mat('#e0a433', '#ffe48a', rough=0.7), mat('#cf8f27', '#f7cf62', rough=0.7), mat('#f3c65a', '#fff0ad', rough=0.7)]
    for i in range(620):
        p = iso(j(0.43), j(0.43)) + Vector((0, 0, 0.34 + 0.12 * rnd.random()))
        a, ln = j(3.2), rnd.uniform(0.35, 0.8)
        d = Vector((math.cos(a), math.sin(a), j(0.25))) * ln / 2
        tube([p - d, p + Vector((0, 0, 0.05)), p + d], 0.035, ms[i % 3], seg=5)
    fringe(22, 0.5)
    w, w2 = m_wood('#9a5f2b', '#d99c58'), m_wood('#a86c33', '#eab671')
    edges = [(lambda t: iso(-0.47, t)), (lambda t: iso(t, -0.47))]
    for e in edges:
        ang = math.atan2((e(0.5) - e(-0.5)).y, (e(0.5) - e(-0.5)).x)
        for z in (0.95, 1.85):
            c = e(0.0) + Vector((0, 0, z))
            box(c, ((e(0.48) - e(-0.48)).length, 0.22, 0.46), w2, 0.1, (0, j(0.012), ang))
        for t in (-0.47, -0.16, 0.16, 0.47):
            if t == -0.47 and e is edges[1]:
                continue  # the corner post is shared
            q = e(t)
            box(q + Vector((0, 0, 1.25)), (0.55, 0.55, 2.7), w, 0.16, (0, 0, math.pi / 4))
            ball(q + Vector((0, 0, 2.6)), (0.32, 0.32, 0.22), w2, seg=14)


def eye(p, r=0.17, out=(-0.6, -0.8, 0.1)):
    ball(p, (r, r, r * 1.2), mat('#1d120c', rough=0.08, coat=1), seg=16)
    g = Vector(p) + Vector(out).normalized() * r * 0.75 + Vector((-r * 0.15, 0, r * 0.55))
    ball(g, r * 0.32, mat('#ffffff', rough=0.3, glow=0.7), seg=10)


def animal_done(turn=0.62, z=0.38, scale=1.0, at=(0, 0)):
    """Turns the animal and adds its shadow, which stays inside the pen."""
    p = ground(*at)
    group(everything(), (p.x, p.y, z), turn, scale)
    shadow_catcher(HALF * 0.88).location.z = z


def on_meadow(animal):
    """The same animal outside a pen (login screen): the whole shadow falls on flat grass."""
    import bpy
    animal()
    for o in everything():
        if o.is_shadow_catcher:
            bpy.data.objects.remove(o)
    shadow_catcher(30, True).location.z = 0.38


def chicken():
    white = mat('#efe3d2', '#ffffff', rough=0.7, sss=0.2, noise=0.06, scale=2)
    body = [ball((0.25, 0, 1.95), (1.75, 1.35, 1.4), white), ball((-0.75, 0, 2.35), (1.15, 1.1, 1.3), white),
            ball((-1.15, 0, 3.4), (0.92, 0.88, 1.0), white), ball((-1.2, 0, 4.0), (0.88, 0.84, 0.82), white),
            ball((1.6, 0, 2.7), (0.75, 0.6, 0.85), white)]
    fuse(body, white, 0.11, 12)
    for i, (y, z, a) in enumerate(((0, 4.0, -0.45), (0.34, 3.75, -0.6), (-0.34, 3.75, -0.6), (0.2, 3.3, -0.95), (-0.2, 3.3, -0.95))):
        ball((2.1 + 0.12 * i, y, z - 0.25), (0.34, 0.2, 0.92), white, (0, -a * 1.0, 0), seg=16)
    wing = mat('#e5d3ba', '#fff8ec', rough=0.7)
    for s in (-1, 1):
        for k in range(4):
            ball((0.15 + 0.42 * k, s * (1.30 - 0.06 * k), 2.25 - 0.13 * k), (0.72 - 0.07 * k, 0.24, 0.62 - 0.08 * k), wing, (0, 0.35, 0), seg=18)
        eye((-1.72, s * 0.62, 4.12), 0.17, (-0.6, s * 0.8, 0.1))
        ball((-1.55, s * 0.76, 3.72), (0.2, 0.09, 0.16), mat('#ffb3a7', rough=0.7), seg=12)
        leg = mat('#f08a12', '#ffb43a', rough=0.45)
        tube([(0.15, s * 0.55, 0.9), (0.15, s * 0.55, 0.12)], 0.12, leg, seg=8)
        for da in (-0.6, 0, 0.6):
            tube([(0.15, s * 0.55, 0.12), (0.15 - math.cos(da) * 0.62, s * 0.55 + math.sin(da) * 0.62, 0.08)], [0.12, 0.08], leg, seg=8)
    red = mat('#c90f1f', '#ff3b3b', rough=0.35, coat=0.5)
    for x, z, r in ((-1.75, 4.85, 0.3), (-1.3, 5.05, 0.38), (-0.85, 4.88, 0.32)):
        ball((x, 0, z), (r, 0.17, r * 1.2), red, seg=18)
    for s in (-1, 1):
        ball((-1.98, s * 0.17, 3.2), (0.17, 0.15, 0.34), red, seg=14)
    beak = mat('#f28a10', '#ffc04a', rough=0.35, coat=0.3)
    ball((-2.2, 0, 3.86), (0.5, 0.26, 0.2), beak, (0, -0.15, 0), seg=16)
    ball((-2.12, 0, 3.7), (0.36, 0.22, 0.14), beak, seg=14)
    animal_done(scale=1.02, at=(1, 4))


def sheep():
    wool = mat('#eadcc4', '#fffdf6', rough=0.95, sss=0.2)
    c, r = Vector((0.45, 0, 2.55)), Vector((2.35, 1.65, 1.6))
    ball(c, tuple(r * 0.93), wool)
    n = 120
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        a = i * 2.39996
        q = math.sqrt(1 - z * z)
        d = Vector((q * math.cos(a), q * math.sin(a), z))
        ball(c + Vector((d.x * r.x, d.y * r.y, d.z * r.z)), rnd.uniform(0.40, 0.56), wool, seg=16)
    dark = mat('#3b2b26', '#6b5046', rough=0.6, sss=0.1)
    for x in (-0.85, 1.55):
        for y in (-0.75, 0.75):
            tube([(x, y, 1.5), (x, y, 0.25)], [0.36, 0.30], dark, seg=14)
            ball((x - 0.08, y, 0.2), (0.38, 0.33, 0.22), mat('#241815', rough=0.4), seg=14)
    fuse([ball((-2.35, 0, 3.35), (0.95, 0.82, 0.95), dark), ball((-2.95, 0, 2.95), (0.72, 0.62, 0.58), dark)], dark, 0.09, 8)
    for i in range(16):
        a = i * 2.4
        ball((-1.98 + 0.5 * math.cos(a) * (i / 16), 0.62 * math.sin(a) * (i / 16) ** 0.5, 4.2 + 0.12 * math.cos(i)), 0.42, wool, seg=14)
    for s in (-1, 1):
        ball((-1.95, s * 1.08, 3.62), (0.26, 0.56, 0.2), dark, (s * -0.35, 0, 0.2 * s), seg=16)
        ball((-2.03, s * 1.08, 3.58), (0.18, 0.40, 0.14), mat('#d98f86', rough=0.7), (s * -0.35, 0, 0.2 * s), seg=14)
        ball((-2.93, s * 0.42, 3.62), (0.24, 0.24, 0.29), mat('#ffffff', rough=0.3, coat=0.5), seg=16)
        eye((-3.08, s * 0.47, 3.62), 0.15, (-0.7, s * 0.5, 0.1))
        ball((-3.6, s * 0.17, 3.05), (0.05, 0.07, 0.05), mat('#1d120c', rough=0.4), seg=8)
    ball((-3.62, 0, 3.12), (0.13, 0.26, 0.15), mat('#e58f8b', '#ffb9b0', rough=0.45), seg=14)
    ball((2.85, 0, 2.9), 0.52, wool, seg=16)
    animal_done(scale=0.98, at=(2, 2))


def cow_mat():
    import bpy
    m = mat('#f4ece2', '#ffffff', rough=0.5, sss=0.1)
    m = m.copy()
    nt = m.node_tree
    b = nt.nodes['Principled BSDF']
    base = b.inputs['Base Color'].links[0].from_socket
    tc = nt.nodes.new('ShaderNodeTexCoord')
    mp = nt.nodes.new('ShaderNodeMapping')
    mp.inputs['Location'].default_value = (3.1, 1.0, 0.4)
    nz = nt.nodes.new('ShaderNodeTexNoise')
    nz.inputs['Scale'].default_value = 0.42
    nz.inputs['Detail'].default_value = 0.5
    r = nt.nodes.new('ShaderNodeMapRange')
    r.inputs[1].default_value, r.inputs[2].default_value = 0.505, 0.525
    mx = nt.nodes.new('ShaderNodeMix')
    mx.data_type = 'RGBA'
    nt.links.new(tc.outputs['Object'], mp.inputs[0])
    nt.links.new(mp.outputs[0], nz.inputs['Vector'])
    nt.links.new(nz.outputs[0], r.inputs[0])
    nt.links.new(r.outputs[0], mx.inputs['Factor'])
    nt.links.new(base, mx.inputs['A'])
    mx.inputs['B'].default_value = rgb('#40312b')
    nt.links.new(mx.outputs['Result'], b.inputs['Base Color'])
    return m


def cow():
    hide = cow_mat()
    white = mat('#f4ece2', '#ffffff', rough=0.5, sss=0.1)
    parts = [ball((-0.6, 0, 2.95), (1.6, 1.45, 1.45), hide), ball((0.7, 0, 2.95), (1.7, 1.5, 1.5), hide), ball((1.7, 0, 2.95), (1.35, 1.4, 1.4), hide),
             ball((-1.6, 0, 3.6), (1.0, 0.95, 1.1), hide)]
    for x in (-1.1, 2.0):
        for y in (-0.82, 0.82):
            parts.append(ball((x, y, 1.3), (0.5, 0.46, 1.15), hide))
    fuse(parts, hide, 0.11, 10)
    hoof = mat('#4a3730', '#6d5247', rough=0.35, coat=0.3)
    for x in (-1.1, 2.0):
        for y in (-0.82, 0.82):
            ball((x - 0.04, y, 0.26), (0.5, 0.46, 0.32), hoof, seg=18)
    dark = mat('#40312b', '#5a463d', rough=0.5)
    fuse([ball((-2.55, 0, 4.55), (0.98, 0.95, 1.0), white), ball((-2.95, 0, 4.0), (0.88, 0.8, 0.75), white)], white, 0.09, 8)
    ball((-2.35, -0.55, 4.72), (0.70, 0.52, 0.72), dark, seg=22)
    pink = mat('#f08f93', '#ffc2bd', rough=0.4, coat=0.25, sss=0.2)
    ball((-3.4, 0, 3.62), (0.72, 0.86, 0.6), pink)
    for s in (-1, 1):
        ball((-4.02, s * 0.33, 3.75), (0.08, 0.13, 0.12), mat('#a94c55', rough=0.5), seg=10)
        ball((-3.2, s * 0.52, 4.75), (0.24, 0.26, 0.33), mat('#ffffff', rough=0.3, coat=0.5), seg=16)
        eye((-3.36, s * 0.55, 4.72), 0.18, (-0.7, s * 0.4, 0.1))
        ball((-2.1, s * 1.3, 4.85), (0.27, 0.62, 0.24), dark if s < 0 else white, (s * -0.15, 0, 0.25 * s), seg=16)
        ball((-2.2, s * 1.32, 4.82), (0.18, 0.42, 0.15), pink, (s * -0.15, 0, 0.25 * s), seg=14)
        tube([(-2.35, s * 0.55, 5.35), (-2.4, s * 0.85, 5.75), (-2.5, s * 0.8, 6.15)], [0.24, 0.18, 0.06], mat('#d9b98a', '#fff3da', rough=0.4), seg=10)
    ball((1.1, 0, 1.75), (0.75, 0.7, 0.5), pink)
    tube([(3.0, 0, 3.6), (3.5, 0.0, 3.1), (3.55, 0.0, 2.2)], 0.11, white, seg=8)
    ball((3.55, 0, 1.95), (0.26, 0.26, 0.42), dark, seg=14)
    tube([Vector((-1.95 + 0.28 * math.sin(a), math.cos(a) * 0.98, 3.35 + math.sin(a) * 0.95)) for a in [TAU * i / 24 for i in range(25)]], 0.15, mat('#c4231f', '#ef4a3c', rough=0.5), seg=8)
    ball((-2.62, -0.35, 2.55), (0.36, 0.36, 0.40), mat('#e79a10', '#ffe05a', rough=0.25, coat=0.6), seg=18)
    animal_done(scale=0.94, at=(3, 3))


# ------------------------------------------------------------------ scenery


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


# ------------------------------------------------------------------ icons and effects (seen from the front)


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


def lawn():
    """Seamless grass texture: every blade is repeated across the edges of the tile."""
    w, d = 25.6, 51.2  # 256 x 256 sprite pixels on screen
    mesh([(-40, -80, 0), (40, -80, 0), (40, 80, 0), (-40, 80, 0)], [(0, 1, 2, 3)], mat('#7cc03c', rough=1), smooth=False)
    ms = [mat('#84c742', '#a4dc58', rough=0.9), mat('#8acb46', '#aee062', rough=0.9), mat('#79bd3a', '#97d24e', rough=0.9)]
    for _ in range(620):
        x, y, a, k, m = j(w / 2), j(d / 2), j(3.14), rnd.uniform(0.35, 0.65), ms[rnd.randrange(3)]
        for dx in (-w, 0, w):
            for dy in (-d, 0, d):
                if abs(x + dx) < w / 2 + 2 and abs(y + dy) < d / 2 + 4:
                    for i in range(4):
                        leaf((x + dx, y + dy, 0), a + TAU * i / 4, k * (1 + 0.1 * i), 0.09, m, rise=1.2, droop=0.9, n=4)


ITEMS = {k[5:]: v for k, v in list(globals().items()) if k.startswith('item_')}

TILE = ((128, 128), (64, 88), (512, 512))
ROUND = ((64, 64), (32, 32), (256, 256))

# Decor canvases are wide enough for the whole shadow (check-art.mjs fails if one is cut off).
SPRITES = {
    'soil_dry': (lambda: soil(False), *TILE),
    'soil_wet': (lambda: soil(True), *TILE),
    'soil_locked': (lambda: meadow(0), *TILE),
    'soil_locked_b': (lambda: meadow(1), *TILE),
    'soil_locked_c': (lambda: meadow(2), *TILE),
    'soil_next': (soil_next, *TILE),
    'pen': (pen, *TILE),
    'animal_chicken': (chicken, *TILE),
    'animal_sheep': (sheep, *TILE),
    'animal_cow': (cow, *TILE),
    'decor_tree': (tree, (224, 164), (70, 144), (896, 656)),
    'decor_pine': (pine, (188, 176), (48, 150), (752, 704)),
    'decor_bush': (bush, (116, 76), (46, 54), (464, 304)),
    'decor_flowers': (flowers, (92, 60), (34, 44), (368, 240)),
    'decor_cow': (lambda: on_meadow(cow), (168, 108), (56, 80), (672, 432)),
    'decor_chicken': (lambda: on_meadow(chicken), (124, 88), (46, 68), (496, 352)),
    'decor_tuft': (tuft, (52, 28), (18, 20), (208, 112)),
    'decor_barn': (barn, (224, 164), (90, 120), (896, 656)),
    'decor_hay': (hay, (136, 88), (46, 64), (544, 352)),
    'decor_pond': (pond, (188, 112), (86, 66), (752, 448)),
    'decor_windmill': (windmill, (184, 164), (52, 140), (736, 656)),
    'decor_sails': (sails, (128, 128), (64, 64), (512, 512)),
    'decor_sunflowers': (sunflowers, (128, 96), (36, 82), (512, 384)),
    'decor_stones': (stones, (72, 44), (28, 30), (288, 176)),
    'ground_grass': (lawn, (256, 256), (128, 128), (512, 512)),
    'icon_coin': (coin, (48, 48), (24, 24), (192, 192)),
    'icon_star': (star, (60, 60), (30, 30), (240, 240)),
    'fx_sparkle': (sparkle, (40, 40), (20, 20), (160, 160)),
}
for _c in CROP:
    for _s in range(4):
        SPRITES[f'crop_{_c}_{_s}'] = (lambda c=_c, s=_s: crop(c, s), *TILE)
for _k in ITEMS:
    SPRITES[f'bubble_{_k}'] = (lambda k=_k: bubble(k), *ROUND)
