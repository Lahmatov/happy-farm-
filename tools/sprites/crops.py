"""Crops, four stages each: 0 sprout, 1 young, 2 nearly grown, 3 ripe.

Every plant is built at the origin and then planted by `crop`. Leaves are few, broad and turned
towards the camera, produce sits in front of them, so both read at phone size."""
import math

import bpy
from mathutils import Matrix, Vector

from kit import HALF, UP, ball, everything, group, iso, j, mat, mesh, rnd, shadow_catcher, tube
from shapes import TAU, TILE
from shapes import m_leaf as glossy_leaf

VIEW = Vector((0, -UP, 0.5))  # towards the camera
FRONT = -math.pi / 2  # azimuth towards the viewer; screen right is 0
BED = 0.68  # height of the furrow crests above the turf

# Tile coordinates on the crests of the three furrows (v = -0.278, 0, 0.278), see ground.soil.
SPOTS = [(-0.12, -0.278), (-0.13, 0.278), (0.25, -0.24), (0.27, 0.25)]
WIDE_SPOTS = [(-0.20, -0.22), (-0.10, 0.278), (0.34, 0.0)]  # three big plants instead of four


# ------------------------------------------------------------------ leaves

def m_leaf(low, high, rib=None):
    return glossy_leaf(low, high, rib, coat=0)


def _swell(t, peak=1.0):
    """0 at both ends of the leaf, 1 where t ** peak is a half."""
    return max(0.0, math.sin(math.pi * t ** peak))


def spoon(t):
    return max(0.14 * (1 - t), _swell(t, 2.1) ** 0.75)


def strap(t):
    return min(1, 0.45 + 2.2 * t) * (1 - t ** 2.2)


def oval(t):
    return _swell(t, 0.85) ** 0.65 * (0.92 + 0.08 * abs(math.sin(3 * math.pi * t)))


def feather(t):
    return max(0.10 * (1 - t), _swell(t, 1.05) ** 0.7 * (0.38 + 0.62 * abs(math.sin(4 * math.pi * t)) ** 0.7))


def broad(t):
    return _swell(t, 0.62) ** 0.5 * (0.86 + 0.14 * abs(math.sin(2.5 * math.pi * t)))


def blade(base, az, length, width, material, rise=1.2, droop=0.8, shape=spoon, fold=0.35, sweep=0.0, n=28, line='#2b5520'):
    """A broad leaf whose face looks at the camera. It leaves `base` towards azimuth `az` at angle
    `rise` and bends down by `droop`; `sweep` pulls the edges towards the tip (feathery lobes).
    A slightly larger dark copy behind it draws the line where leaves overlap."""
    out = Vector((math.cos(az), math.sin(az), 0))
    p, side = Vector(base), Vector((1, 0, 0))
    verts, back, uvs, faces, m = [], [], [], [], 6
    for i in range(n + 1):
        t = i / n
        ang = rise - droop * t
        d = out * math.cos(ang) + Vector((0, 0, math.sin(ang)))
        turned = d.cross(VIEW)
        if turned.length > 0.25:
            side = (turned if turned.dot(side) >= 0 or i == 0 else -turned).normalized()
        if i:
            p = p + d * (length / n)
        w = width * shape(t) + 0.015
        for k in range(m + 1):
            s = k / m * 2 - 1
            verts.append(p + side * (s * w) + VIEW * (abs(s) * w * fold) + d * (abs(s) * w * sweep))
            back.append(verts[-1] + side * s * 0.075 + d * (0.075 if i == n else 0) - VIEW * 0.07)
            uvs.append((abs(s), t))
    for i in range(n):
        for k in range(m):
            a = i * (m + 1) + k
            faces.append((a, a + 1, a + m + 2, a + m + 1))
    mesh(verts, faces, material, uvs)
    mesh(back, faces, mat(line))
    return p


def frond(p, a, ln, material, rise=1.35, droop=0.9):
    """Carrot leaf: one chunky feather with a few round lobes."""
    blade(p, a, ln, ln * 0.24, material, rise, droop, feather, fold=0.2, sweep=0.55, n=48)


def trefoil(p, a, size, material):
    """Three round leaflets seen flat, pointing to the angle `a` on the screen (0 is right)."""
    for da, k in ((1.3, 0.9), (-1.3, 0.9), (0, 1.0)):
        blade(p, 0, size * k, size * 0.47 * k, material, a + da, 0.12, oval, fold=0.3)


# ------------------------------------------------------------------ crops

def m_young():
    return m_leaf('#55b03a', '#bdeb62', rib='#def59a')


def seedling(size, width, stem=0.7):
    """Two fat seed leaves on a stem."""
    m = m_young()
    tube([(0, 0, 0), (0.05, 0, stem)], 0.13, m)
    for a, k in ((0.25, 1.0), (math.pi - 0.1, 0.9)):
        blade((0.03, 0, stem - 0.08), a, size * k, width, m, 0.95, 0.75, oval)


def shine(p, r):
    """The single highlight of a round fruit of radius `r`, at its upper left."""
    d = Vector((-0.50, -0.68, 0.62)).normalized()
    ball(Vector(p) + d * r * 0.93, (r * 0.17, r * 0.27, r * 0.10), mat('#ffe9e2', glow=0.4),
         d.to_track_quat('Z', 'Y').to_euler(), seg=16)


def radish(st, i):
    if st == 0:
        return seedling(1.45, 0.62)
    m = m_leaf('#2f9438', '#9bdc4c', rib='#dcf5a0')
    top = [0, 0, 0.4, 2.0][st]
    if st == 2:
        ball((0, 0, 0), (0.7, 0.7, 0.55), mat('#b80f35', '#ff3a52'))
    if st == 3:
        ball((0, 0, 0.95), (1.38, 1.38, 1.25), mat('#b80f35', '#ff3a52'))
        shine((0, 0, 0.95), 1.3)
    ln, w = [(2.1, 0.68), (3.0, 0.85), (2.75, 0.82)][st - 1]
    fan = [(1.6, 1.45, 0.3, 1.0), (0.2, 1.0, 0.8, 0.95), (2.95, 1.05, 0.75, 1.0), (-0.6, 0.8, 1.3, 0.66), (-2.45, 0.8, 1.3, 0.7)]
    for a, rise, droop, k in fan[:5 if st < 3 else 4]:
        blade((0, 0, top), a + j(0.2), ln * k * rnd.uniform(0.85, 1.12), w * k, m, rise + j(0.12), droop, spoon)


def wheat(st, i):
    if st < 2:
        m = m_young() if st == 0 else m_leaf('#4da637', '#b9e655')
        ln, w, fan = [(1.75, 0.24, (-0.5, 0.02, 0.55)), (3.5, 0.30, (-0.62, -0.28, 0.0, 0.32, 0.68))][st]
        for x in fan:
            blade((x * 0.7, 0, 0), 0 if x > 0 else math.pi, ln * (1 - 0.4 * abs(x)) * rnd.uniform(0.92, 1.08), w, m,
                  math.pi / 2 - abs(x) * 0.6, abs(x) * 1.2, strap)
        return
    ripe = st == 3
    stalk = mat('#c98a22', '#f0c74a') if ripe else m_leaf('#4da637', '#b4dc50')
    grain = mat('#eda01c', '#ffe25a') if ripe else mat('#8cc23c', '#d5ea6c')
    k, h = (1.12, 1.95) if ripe else (0.8, 2.4)
    for x, y, hh in ((0.05, 0.4, 1.0), (-0.8, 0, 0.85), (0.8, -0.1, 0.72)):
        nod = x * 0.18 * h + j(0.1)
        pts = [Vector((x * 0.5 + nod * t * t, y, h * hh * t)) for t in (0, 0.35, 0.7, 1)]
        tube(pts, 0.13, stalk, seg=8)
        blade(pts[1], 0 if x > 0 else math.pi, 1.7, 0.26, stalk, 1.0, 1.7, strap, line='#9a5f16' if ripe else '#2b5520')
        ear(pts[-1], (pts[-1] - pts[-2]).normalized() + Vector((nod * 0.3, -0.1, 0)), k, grain)


def ear(p, d, k, material):
    """Heavy ear: fat grains in two rows with a third row on the front."""
    d = d.normalized()
    side = d.cross(VIEW).normalized()
    for g in range(4):
        c, s = p + d * (0.25 + 0.55 * g) * k, k * (1, 1.08, 1, 0.82)[g]
        for sgn in (-1, 1):
            axis = (d + side * sgn * 0.55).normalized()
            ball(c + side * sgn * 0.33 * s, (0.29 * s, 0.29 * s, 0.46 * s), material, axis.to_track_quat('Z', 'Y').to_euler(), seg=14)
        ball(c + VIEW * 0.25 * s + d * 0.27 * k, (0.25 * s, 0.25 * s, 0.42 * s), material, d.to_track_quat('Z', 'Y').to_euler(), seg=14)
    ball(p + d * 2.5 * k, (0.24 * k, 0.24 * k, 0.48 * k), material, d.to_track_quat('Z', 'Y').to_euler(), seg=14)


def carrot(st, i):
    if st == 0:
        seedling(1.35, 0.27, 0.55)
        return frond((0, 0, 0.4), 1.6, 1.5, m_young(), 1.5, 0.1)
    m = m_leaf('#2f9a3c', '#a6e04e')
    orange = mat('#ee6209', '#ffa02e')
    top = [0, 0, 0.35, 2.2][st]
    if st == 2:
        ball((0, 0, 0), (0.62, 0.62, 0.5), orange)
    if st == 3:
        tube([(0, 0, z) for z in (-0.6, 0.2, 0.9, 1.5, 1.9, 2.12, 2.2)], (0.45, 0.72, 0.98, 1.17, 1.10, 0.72, 0.05), orange, seg=28)
        for z, r, a0, a1 in ((1.0, 1.02, -2.7, -1.7), (0.45, 0.83, -1.5, -0.55), (1.35, 1.13, -1.2, -0.4)):
            tube([(math.cos(a) * r, math.sin(a) * r, z) for a in [a0 + (a1 - a0) * i / 8 for i in range(9)]], 0.055, mat('#c94a06'), seg=6)
        shine((0, 0, 1.25), 1.15)
    ln = [2.5, 3.5, 2.75][st - 1]
    for a, rise, droop, k in ((1.6, 1.5, 0.15, 1.0), (0.1, 1.1, 0.5, 0.88), (3.05, 1.15, 0.5, 0.92)):
        frond((0, 0, top), a, ln * k * rnd.uniform(0.95, 1.05), m, rise, droop)


def berry(p, r, tilt=0.0):
    """Strawberry with its centre at `p`: broad shoulders, blunt tip, leafy cap."""
    p, before = Vector(p), set(everything())
    prof = ((-1.25, 0.05), (-1.17, 0.27), (-0.9, 0.52), (-0.45, 0.80), (0.05, 0.98), (0.45, 0.98), (0.75, 0.78), (0.92, 0.40), (0.95, 0.05))
    tube([(0, 0, z * r) for z, _ in prof], [w * r for _, w in prof], mat('#d3101f', '#ff4038'), seg=28)
    seed = mat('#ffe07a')
    for z, w, spots in ((0.42, 0.98, (-2.35, -1.57, -0.8)), (-0.02, 0.96, (-1.97, -1.17)), (-0.45, 0.80, (-2.4, -1.57, -0.74)), (-0.86, 0.55, (-1.95, -1.2))):
        for a in spots:
            ball((math.cos(a) * w * r, math.sin(a) * w * r, z * r), (r * 0.075, r * 0.075, r * 0.12), seed, seg=10)
    cap = m_leaf('#3a9a34', '#a5dc4f')
    for a in (0.2, 1.57, 2.94, -2.2, -0.94, -1.57):
        blade((0, 0, r * 0.9), a, r * 0.95, r * 0.27, cap, 0.45, 1.3, oval, n=14)
    _place(before, Matrix.Translation(p) @ Matrix.Rotation(tilt, 4, 'Y'))


def flower(p, size, petal='#ffffff'):
    """Blossom facing the viewer."""
    p, right, up = Vector(p), Vector((1, 0, 0)), Vector((0, 0.5, UP))
    rot = VIEW.to_track_quat('Z', 'Y').to_euler()
    for i in range(5):
        a = TAU * i / 5 + 0.3
        ball(p + (right * math.cos(a) + up * math.sin(a)) * size * 0.55, (size * 0.42, size * 0.42, size * 0.15), mat(petal), rot, seg=14)
    ball(p + VIEW * size * 0.12, size * 0.32, mat('#f0a21a', '#ffdc4e'), seg=14)


def strawberry(st, i):
    if st == 0:
        m = m_young()
        tube([(0, 0, 0), (0, 0, 0.6)], 0.13, m)
        return trefoil((0, 0, 0.6), 1.45, 1.2, m)
    m = m_leaf('#23813a', '#74c944', rib='#b9ea78')
    size = [1.35, 1.5, 1.55][st - 1]
    h = [1.6, 1.7, 2.0][st - 1]
    for x, y, z, a in ((0.1, 0.5, h, 1.6), (0.95, 0.1, h * 0.6, 0.5), (-0.95, 0, h * 0.65, 2.55), (0.1, -0.7, h * 0.35, 1.35))[:3 if st == 1 else 4]:
        tube([(0, 0, 0), (x * 0.5, y * 0.5, z * 0.7), (x, y, z)], 0.11, m)
        trefoil((x, y, z), a + j(0.15), size * (0.85 if y < 0 else 1), m)
    if st == 2:
        flower((-0.75, -1.5, 1.5), 0.62)
        flower((0.85, -1.1, 2.2), 0.55)
    if st == 3:
        for x, y, z, r, tilt in (((-0.95, -1.1, 1.9, 1.05, 0.2), (1.0, -1.4, 1.15, 0.98, -0.15)), ((-0.95, -1.4, 1.2, 1.0, 0.15), (0.95, -1.1, 1.95, 1.05, -0.2)))[i % 2]:
            berry((x, y, z), r, tilt)


def cob(p, d, size=1.0):
    """Corn cob along direction `d`, its husk peeled open towards the camera."""
    p, d = Vector(p), Vector(d).normalized()
    a1 = d.cross(VIEW).normalized()
    a2 = a1.cross(d)  # towards the camera
    gold = mat('#f2a413', '#ffe04a')
    length, radius, rows, around = 2.3 * size, 0.52 * size, 9, 10
    for r in range(rows):
        t = r / (rows - 1)
        rad = radius * (1 - 0.62 * t ** 3.5)
        for k in range(around):
            a = TAU * (k + r % 2 * 0.5) / around
            ball(p + d * t * length + (a1 * math.cos(a) + a2 * math.sin(a)) * rad, (0.19 * size,) * 3, gold, seg=12)
    ball(p + d * length * 0.5, (radius, radius, length * 0.54), gold, d.to_track_quat('Z', 'Y').to_euler(), seg=20)
    husk = m_leaf('#4fa83a', '#c4ea6a', rib='#e6f7ac')
    tilt = math.atan2(d.x, d.z)
    for x, ln, w, open_ in ((-0.9, 2.3, 0.50, 0.9), (0.9, 2.2, 0.50, 0.9), (0.0, 1.0, 0.55, 0.15)):
        ang = math.pi / 2 - tilt
        q = p + a1 * x * radius - d * 0.35 * size + a2 * radius * (1.0 if x == 0 else 0.3)
        blade(q, 0 if x > 0 else math.pi, ln * size, w * size, husk, (ang if x > 0 else math.pi - ang) + 0.1, open_, oval, fold=-0.3)


def corn(st, i):
    if st == 0:
        m = m_young()
        for a, ln, rise, droop in ((1.6, 1.9, 1.5, 0.1), (0.1, 1.7, 1.25, 1.0), (3.05, 1.55, 1.2, 1.1)):
            blade((0, 0, 0), a, ln, 0.36, m, rise, droop, strap)
        return
    h = [1.7, 3.6, 4.0][st - 1]
    m = m_leaf('#2f9438', '#a0de4c', rib='#def5a0')
    tube([(0, 0, 0), (0.06, 0, h * 0.5), (0, 0, h)], (0.32, 0.27, 0.16), mat('#5fae3a', '#aede5c'), seg=12)
    ln, w = [(2.9, 0.55), (3.2, 0.56), (3.2, 0.56)][st - 1]
    levels = [(0.15, 0.55, 0.9), (0.12, 0.34, 0.56, 0.78), (0.17, 0.3, 0.62, 0.82)][st - 1]
    for n, z in enumerate(levels):
        for a in (0.15 + j(0.25), math.pi + j(0.25)) if st > 1 and n in (0, 3) else (math.pi * (n % 2) + j(0.25),):
            blade((0, 0, h * z), a, ln * (1 - 0.3 * z), w, m, 1.15 + j(0.15), 1.75 + j(0.3), strap, fold=0.45)
    if st == 1:
        blade((0, 0, h * 0.9), 1.6, 1.9, 0.36, m, 1.5, 0.2, strap)
        return
    tassel = mat('#d9962b', '#ffe07a') if st == 3 else mat('#93c348', '#dcea84')
    for x in (-0.55, 0.0, 0.55):
        tube([(0, 0, h - 0.1), (x * 0.45, 0, h + 0.85), (x, 0, h + 1.35 - 0.4 * abs(x))], (0.13, 0.19, 0.10), tassel, seg=8)
    if st == 3:
        lean, z = ((-0.15, 2.0), (-0.32, 1.5), (0.28, 1.5))[i]
        cob((lean, -0.6, z), (lean, -0.12, 1), 1.32)
    else:
        blade((0.15, -0.35, 1.3), 0, 2.0, 0.5, m_young(), 1.2, 0.0, oval, fold=-0.5)


def aim(d):
    """Rotation that points the local Z axis along `d`."""
    return Vector(d).to_track_quat('Z', 'Y').to_euler()


def star(p, size, material):
    """Leafy cap on top of a fruit."""
    for a in (0.2, 1.57, 2.94, -2.2, -0.94):
        blade(p, a, size, size * 0.24, material, 0.4, 1.1, oval, n=14)


def tomato(st, i):
    wood = mat('#9a5f2e', '#dca05a')
    if st == 0:
        tube([(0.4, 0.3, 0), (0.45, 0.3, 1.9)], 0.13, wood)
        return seedling(1.3, 0.34, 0.75)
    h = [2.3, 3.0, 3.0][st - 1]
    tube([(0.35, 0.3, 0), (0.75, 0.3, h * 1.42)], 0.2, wood)
    m = m_leaf('#2c8a35', '#86cf45', rib='#c6ee86')
    tube([(0, 0, 0), (-0.1, 0, h * 0.4), (0.05, 0.1, h * 0.8)], (0.2, 0.17, 0.1), m)
    ln = [1.9, 2.3, 2.3][st - 1]
    for z, a, rise in ((0.78, 3.0, 1.2), (0.66, 0.1, 0.65), (0.62, 3.05, 0.6), (0.3, 0.15, 0.5), (0.26, 3.0, 0.55))[:3 if st == 1 else 5]:
        blade((0, 0, h * z), a, ln * rnd.uniform(0.9, 1.1), ln * 0.33, m, rise + j(0.12), 0.9, feather, fold=0.3, sweep=0.35, n=40)
    if st == 2:
        for x, z in ((-0.75, 1.0), (0.7, 1.6)):
            ball((x, -0.8, z), 0.5, mat('#8cc23c', '#d5ea6c'))
            star((x, -0.8, z + 0.45), 0.55, m)
        flower((-0.35, -1.0, 2.2), 0.55, '#ffe04a')
    if st == 3:
        red, cap = mat('#cf2410', '#ff5a34'), m_leaf('#2c8a35', '#a5dc4f')
        for x, y, z, r in ((-1.05, -0.9, 0.9, 1.05), (0.95, -1.0, 0.95, 1.0), (-0.15, -0.6, 2.5, 0.98)):
            ball((x, y, z), (r, r, r * 0.88), red)
            shine((x, y, z - r * 0.12), r)
            star((x, y, z + r * 0.84), r * 0.75, cap)


def sunflower(st, i):
    if st == 0:
        return seedling(1.35, 0.5, 1.15)
    h = [1.9, 3.1, 3.3][st - 1] * (0.95, 1.0, 1.0)[i]
    m = m_leaf('#3c9a34', '#a5dc4f', rib='#def5a0')
    lean = (0.1, -0.35, 0.35)[i] * (st > 1)
    top = Vector((lean, 0, h))
    tube([(0, 0, 0), (lean * 0.3, 0, h * 0.5), top], (0.27, 0.23, 0.2), mat('#5fae3a', '#aede5c'))
    ln = [1.9, 2.3, 2.1][st - 1]
    for z, a in ((0.12, 0.1), (0.2, 3.05), (0.55, 0.3), (0.6, 2.9))[:4 if st < 3 else 2]:
        blade((0, -0.1, h * z), a, ln * (1.05 - 0.4 * z), 0.72, m, 0.85, 1.1, broad)
    if st == 1:
        blade(top - Vector((0, 0, 0.1)), 1.6, 1.4, 0.45, m, 1.5, 0.2, oval)
        return
    f = Vector((lean * 0.5 - 0.1, -0.9, 0.3 if st == 3 else 0.7)).normalized()
    ax = f.cross(Vector((0, 0, 1))).normalized()
    ay = ax.cross(f)

    def ring(count, dist, size, material, depth, turn):
        for k in range(count):
            a = TAU * k / count + turn
            d = ax * math.cos(a) + ay * math.sin(a)
            rot = Matrix((d, f.cross(d), f)).transposed().to_euler()
            ball(top + f * depth + d * dist, size, material, rot, seg=16)

    if st == 2:  # a bud with the first yellow showing
        ring(9, 0.62, (0.52, 0.26, 0.14), mat('#4da637', '#b4dc50'), 0.1, 0.2)
        ball(top + f * 0.15, (0.72, 0.72, 0.45), mat('#f0a21a', '#ffdc4e'), aim(f))
        return
    ring(12, 1.22, (0.60, 0.31, 0.12), mat('#e8820c', '#ffac22'), 0.05, 0.13)
    ring(12, 1.02, (0.58, 0.29, 0.12), mat('#f5a814', '#ffd83c'), 0.22, 0.0)
    ball(top + f * 0.3, (0.92, 0.92, 0.34), mat('#4f2a12', '#7a4520'), aim(f))
    ring(9, 0.60, (0.17, 0.10, 0.09), mat('#ffe9b0'), 0.56, 0.0)
    ring(4, 0.24, (0.17, 0.10, 0.09), mat('#ffe9b0'), 0.63, 0.3)


def vine_leaves(m, size, shape, sweep=0.0):
    """Large leaves on stalks, fanned out behind the fruit."""
    for x, y, z, a, k in ((0.0, 0.9, 1.3, 1.5, 1.0), (1.0, 0.5, 0.75, 0.45, 0.9), (-1.0, 0.5, 0.8, 2.7, 0.95)):
        tube([(0, 0.2, 0), (x * 0.6, y, z * 0.8), (x, y, z)], 0.12, m)
        blade((x, y, z), 0, size * k, size * 0.5 * k, m, a + j(0.15), 0.15, shape, fold=0.3, sweep=sweep, n=40)


def gourd(p, r, material):
    """Pumpkin: a ring of fat ribs and a bent stalk."""
    p = Vector(p)
    for k in range(9):
        a = TAU * k / 9 + FRONT
        ball(p + Vector((math.cos(a), math.sin(a), 0)) * r * 0.52, (r * 0.52, r * 0.40, r * 0.78), material, (0, 0, a))
    q = p + Vector((0, 0, r * 0.62))
    tube([q, q + Vector((0, 0, r * 0.28)), q + Vector((r * 0.25, -0.05, r * 0.5))], (r * 0.17, r * 0.13, r * 0.16), mat('#4f8f34', '#a9cf5a'))


def pumpkin(st, i):
    if st == 0:
        return seedling(1.6, 0.78, 0.6)
    vine_leaves(m_leaf('#2f8a3a', '#8fd04a', rib='#d2f090'), [2.0, 2.1, 2.1][st - 1], broad)
    if st == 2:
        gourd((-0.55, -0.9, 0.5), 0.85, mat('#6fae34', '#c3dc58'))
        flower((0.85, -0.9, 0.95), 0.75, '#ffa726')
    if st == 3:
        gourd((0, -0.7, 1.2), 1.72, mat('#e2620a', '#ff9a2a'))
        shine((-0.2, -0.85, 1.1), 1.62)


def rind(place, open_=1.0):
    """Striped skin of a watermelon; `place` maps a point of the unit sphere to the model. The
    stripes run along X; `open_` below 1 leaves the near part of the sphere out."""
    n, m = 192, 96
    verts, faces, dark = [], [], []
    for a in range(m + 1):
        b = math.pi * open_ * a / m
        for k in range(n):
            t = TAU * k / n
            verts.append(place(Vector((math.cos(b), math.sin(b) * math.cos(t), math.sin(b) * math.sin(t)))))
            if a < m:
                k2 = (k + 1) % n
                faces.append((a * n + k, a * n + k2, (a + 1) * n + k2, (a + 1) * n + k))
                dark.append(math.cos(t * 8 + 0.9 * math.sin(b * 11)) > 0.25)
    o = mesh(verts, faces, mat('#79bb3c', '#c0e66a'))
    o.data.materials.append(mat('#1f6b2c', '#3f9a3a'))
    o.data.polygons.foreach_set('material_index', [int(x) for x in dark])


def melon(p, r, turn):
    rot = Matrix.Rotation(turn, 3, 'Z')
    rind(lambda v: Vector(p) + rot @ Vector((v.x * r * 1.2, v.y * r, v.z * r)))
    shine(p, r)


def half_melon(p, r):
    """Cut melon: the flesh looks at the viewer."""
    f = Vector((-0.12, -0.85, 0.5)).normalized()
    p, q = Vector(p), f.to_track_quat('X', 'Z').to_matrix()
    rind(lambda v: p - q @ (v * r), 0.5)
    face = lambda k, depth, colours: ball(p + f * depth, (r * k, r * k, 0.10), mat(*colours), aim(f), seg=48)
    face(1.0, 0.0, ('#2f8a34', '#4fa83a'))
    face(0.93, 0.06, ('#e4f2b8', '#fbffe0'))
    face(0.80, 0.13, ('#d3101f', '#ff4038'))
    right = f.cross(Vector((0, 0, 1))).normalized()
    up = right.cross(f)
    for k in range(7):
        a = TAU * k / 7 + 0.4
        d = right * math.cos(a) + up * math.sin(a)
        ball(p + f * 0.21 + d * r * 0.47, (r * 0.055, r * 0.055, r * 0.10), mat('#4a2a16'), aim(d), seg=12)


def watermelon(st, i):
    if st == 0:
        seedling(1.35, 0.6, 0.45)
        return frond((0, 0, 0.35), 1.6, 1.3, m_young(), 1.5, 0.1)
    m = m_leaf('#2a8050', '#7cc860', rib='#c4eea0')
    vine_leaves(m, [1.8, 2.1, 2.1][st - 1], feather, 0.4)
    if st == 2:
        melon((-0.4, -0.9, 0.55), 0.75, 0.2)
        flower((0.95, -0.9, 0.9), 0.55, '#ffe04a')
    if st == 3 and i == 2:
        half_melon((0, -0.9, 1.5), 1.9)
    elif st == 3:
        melon((0, -0.7, 1.2), 1.5, (0.25, -0.3)[i])


# ------------------------------------------------------------------ planting

def _place(before, matrix):
    """Transforms everything built since the `before` snapshot."""
    bpy.context.view_layer.update()
    for o in set(everything()) - before:
        o.matrix_world = matrix @ o.matrix_world


def crop(build, st):
    for i, (u, v) in enumerate(WIDE_SPOTS if build in (corn, tomato, sunflower, pumpkin, watermelon) else SPOTS):
        before = set(everything())
        build(st, i)
        lean = (0.03, -0.08, 0.09, -0.03)[i] + j(0.03)
        _place(before, Matrix.Translation(iso(u, v)) @ Matrix.Rotation(lean, 4, 'Y') @ Matrix.Scale((0.95, 1.0, 0.93, 1.05)[i], 4))
    group(everything(), (0, 0, BED))
    shadow_catcher(HALF * 0.86).location.z = BED * 0.9


SPRITES = {f'crop_{f.__name__}_{s}': (lambda f=f, s=s: crop(f, s), *TILE) for f in (radish, wheat, carrot, strawberry, corn, tomato, sunflower, pumpkin, watermelon) for s in range(4)}
