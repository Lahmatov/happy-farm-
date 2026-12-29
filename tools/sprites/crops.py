"""Crops, four stages each."""
import math

from mathutils import Vector, noise  # noqa: F401

from kit import (HALF, UP, ball, box, everything, fuse, ground, group, ink_width, iso, j, leaf, mat, mesh, rgb, rnd, shadow_catcher, tube)  # noqa: F401
from shapes import *  # noqa: F401,F403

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


SPRITES = {f'crop_{c}_{s}': (lambda c=c, s=s: crop(c, s), *TILE) for c in CROP for s in range(4)}
