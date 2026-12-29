"""Ground: soil, locked plots, pen, meadow texture."""
import math

from mathutils import Vector, noise  # noqa: F401

from kit import (HALF, UP, ball, box, everything, fuse, ground, group, ink_width, iso, j, leaf, mat, mesh, rgb, rnd, shadow_catcher, tube)  # noqa: F401
from shapes import *  # noqa: F401,F403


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


SPRITES = {
    'soil_dry': (lambda: soil(False), *TILE),
    'soil_wet': (lambda: soil(True), *TILE),
    'soil_locked': (lambda: meadow(0), *TILE),
    'soil_locked_b': (lambda: meadow(1), *TILE),
    'soil_locked_c': (lambda: meadow(2), *TILE),
    'soil_next': (soil_next, *TILE),
    'pen': (pen, *TILE),
    'ground_grass': (lawn, (256, 256), (128, 128), (512, 512)),
}
