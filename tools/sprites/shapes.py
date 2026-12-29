"""Palette and shapes shared by several sprite families."""
import math

from mathutils import Vector, noise  # noqa: F401

from kit import (HALF, UP, ball, box, everything, fuse, ground, group, ink_width, iso, j, leaf, mat, mesh, rgb, rnd, shadow_catcher, tube)  # noqa: F401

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

TILE = ((128, 128), (64, 88), (512, 512))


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
