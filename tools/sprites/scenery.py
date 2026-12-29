"""Buildings, trees and other scenery."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

from kit import UP, ball, box, everything, fuse, group, ink_width, j, leaf, mat, mesh, rnd, shadow_catcher, tube
from shapes import TAU

# ------------------------------------------------------------------ materials


def m_foliage(tone=0):
    """Tree green, calmer than crops; `tone` 0 is a clump in the light, 1 one at the back."""
    return mat(*(('#3f8a3a', '#78b445'), ('#35793a', '#5c9c42'))[tone], rough=0.8)


def m_stem():
    return mat('#4a9a3c', '#8ac74c', rough=0.8)


def m_beam():
    return mat('#9a5f2e', '#c98a4a', rough=0.7)


def m_cream():
    return mat('#e4d0a6', '#f6e6c4', rough=0.7)


def m_rock():
    return mat('#858279', '#c2bdae', rough=0.9)


def m_glow():
    return mat('#ef8f1c', '#ffc04a', glow=0.3)


# ------------------------------------------------------------------ helpers


def beam(a, b, w, t, material, face=(0, -1, 0), bevel=0.1):
    """Plank from `a` to `b`, `w` wide and `t` thick, with its broad side turned to `face`."""
    a, b = Vector(a), Vector(b)
    x = (b - a).normalized()
    z = (Vector(face) - x * x.dot(Vector(face))).normalized()
    o = box((0, 0, 0), ((b - a).length, w, t), material, min(bevel, w / 3, t / 3))
    o.matrix_world = Matrix.Translation((a + b) / 2) @ Matrix((x, z.cross(x), z)).transposed().to_4x4()
    return o


def prism(profile, y0, y1, material):
    """Solid with the (x, z) `profile` as its front, running along Y."""
    n = len(profile)
    v = [(x, y, z) for y in (y0, y1) for x, z in profile]
    return mesh(v, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)], material, smooth=False)


def rock(p, r, squash=0.75, material=None):
    """Chunky boulder with a few soft facets."""
    bm = bmesh.new()
    for i in range(13):
        z = 1 - 2 * (i + 0.5) / 13
        a, q = i * 2.4 + j(0.35), math.sqrt(1 - z * z)
        s = r * rnd.uniform(0.88, 1.08)
        bm.verts.new((q * math.cos(a) * s, q * math.sin(a) * s, z * s * squash))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    me = bpy.data.meshes.new('rock')
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material or m_rock())
    o = bpy.data.objects.new('rock', me)
    o.location = Vector(p) + Vector((0, 0, r * squash * 0.55))
    bpy.context.collection.objects.link(o)
    r_ = o.modifiers.new('r', 'REMESH')
    r_.mode, r_.voxel_size, r_.use_smooth_shade = 'VOXEL', r * 0.07, True
    s_ = o.modifiers.new('s', 'SMOOTH')
    s_.factor, s_.iterations = 0.5, 9
    return o


def puff(c, r, material, lobes=13, amp=0.2):
    """Clump of foliage: a ball swollen into big soft lobes, so its contour is scalloped."""
    c, r = Vector(c), Vector(r if not isinstance(r, (int, float)) else (r, r, r))
    turn, tops = j(3), []
    for i in range(lobes):
        z = 1 - 2 * (i + 0.5) / lobes
        q, a = math.sqrt(1 - z * z), i * 2.39996 + turn + j(0.25)
        tops.append(Vector((q * math.cos(a), q * math.sin(a), z)))
    reach = 4.4 / lobes
    rows, cols = 40, 80
    verts, faces = [], []
    for i in range(rows + 1):
        for k in range(cols):
            t, a = math.pi * i / rows, TAU * k / cols
            d = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
            near = min((d - p).length_squared for p in tops)
            s = 1 - amp * min(1.4, near / reach)
            verts.append(c + Vector((d.x * r.x, d.y * r.y, d.z * r.z)) * s)
    for i in range(rows):
        for k in range(cols):
            k2 = (k + 1) % cols
            faces.append((i * cols + k, (i + 1) * cols + k, (i + 1) * cols + k2, i * cols + k2))
    return mesh(verts, faces, material)


def flake(p, deg, length, width, material, bend=0.0):
    """Flat pointed leaf or blade facing the camera. `deg` is its angle on the screen."""
    n, a = 12, math.radians(deg)
    sides, q = ([], []), Vector((0, 0))
    for i in range(n + 1):
        t = i / n
        d = Vector((math.cos(a + bend * t), math.sin(a + bend * t)))
        w = width * math.sin(math.pi * (0.12 + 0.88 * t) ** 0.8) if i < n else 0
        for s in (0, 1):
            sides[s].append(q + Vector((-d.y, d.x)) * w * (0.5 - s))
        q = q + d * length / n
    rim = sides[0] + sides[1][-2::-1]
    k = len(rim)
    v = [Vector(p) + Vector((x, 0.5 * y, UP * y)) + Vector((0, -UP, 0.5)) * z for z in (0, 0.12) for x, y in rim]
    return mesh(v, [tuple(range(k)), tuple(range(k, 2 * k))] + [(i, (i + 1) % k, (i + 1) % k + k, i + k) for i in range(k)], material, smooth=False)


def leaves(c, r, angles, size, material):
    """Big leaves poking out of a clump at `angles` round its contour as the camera sees it."""
    for deg in angles:
        a = math.radians(deg)
        p = Vector(c) + (Vector((1, 0, 0)) * math.cos(a) + Vector((0, 0.5, UP)) * math.sin(a)) * r * 0.86
        flake(p, deg + 32, size, size * 0.6, material, -0.5)
        flake(p + Vector((0, -0.3, 0.17)), deg - 28, size * 0.85, size * 0.55, material, 0.4)


def blossom(c, petal, eye, size, face=(-0.15, -0.8, 0.6), petals=6):
    """Big simple flower turned to `face`."""
    c, f = Vector(c), Vector(face).normalized()
    ax = f.cross(Vector((0, 0, 1))).normalized()
    ay = ax.cross(f)
    for i in range(petals):
        a = TAU * i / petals + 0.3
        d = ax * math.cos(a) + ay * math.sin(a)
        rot = Matrix((d, f.cross(d), f)).transposed().to_euler()
        ball(c + d * size * 0.62, (size * 0.44, size * 0.36, size * 0.14), petal, rot, seg=16)
    ball(c + f * size * 0.12, (size * 0.36, size * 0.36, size * 0.2), eye, f.to_track_quat('Z', 'Y').to_euler(), seg=18)


def grass(p, size, material=None, count=3):
    """Clump of fat blades, leaning apart."""
    for i in range(count):
        s = (i - (count - 1) / 2) / max(1, (count - 1) / 2)
        flake(Vector(p) + Vector((s * size * 0.22, 0.05 * abs(s), 0)), 90 - 38 * s, size * (1 - 0.25 * abs(s)) * rnd.uniform(0.9, 1.1), size * 0.34, material or m_stem(), -0.6 * s)


def shingles(top, eave, y0, y1, rows, cols, materials, sag=0.0):
    """Roof slope from the ridge `top` (x, z) to the `eave`, laid with big uneven shingles."""
    top, eave = Vector((top[0], 0, top[1])), Vector((eave[0], 0, eave[1]))
    slope = eave - top
    n = Vector((-slope.z, 0, slope.x)) * (1 if slope.x > 0 else -1)
    n.normalize()
    for r in range(rows):
        half = r % 2 / 2
        for c in range(cols + r % 2):
            a, b = max(0, c - half), min(cols, c + 1 - half)
            y = y0 + (y1 - y0) * (a + b) / 2 / cols
            down = Vector((0, y, -sag * (1 - (2 * (y - y0) / (y1 - y0) - 1) ** 2)))
            p = top + slope * (r / rows) + down + n * 0.12
            q = top + slope * ((r + 1.18 + j(0.05)) / rows) + down + n * 0.34
            beam(p, q, (y1 - y0) / cols * (b - a) * 0.97, 0.3, materials[rnd.randrange(len(materials))], n, 0.12)


def window(c, face, w, h, frame):
    """Warm lit window on a wall with outward normal `face`."""
    c, f = Vector(c), Vector(face)
    side, up = Vector((0, 0, 1)).cross(f), Vector((0, 0, 1))
    beam(c - up * h / 2, c + up * h / 2, w, 0.3, m_glow(), f, 0)
    for s in (-1, 1):
        beam(c + side * s * w / 2 - up * h / 2, c + side * s * w / 2 + up * h / 2, 0.32, 0.6, frame, f)
    beam(c - up * h / 2, c + up * h / 2, 0.2, 0.45, frame, f)
    beam(c - side * w / 2, c + side * w / 2, 0.2, 0.45, frame, f)
    beam(c + up * h / 2 - side * (w / 2 + 0.2), c + up * h / 2 + side * (w / 2 + 0.2), 0.36, 0.65, frame, f)
    beam(c - up * h / 2 - side * (w / 2 + 0.3), c - up * h / 2 + side * (w / 2 + 0.3), 0.36, 0.95, frame, f)


# ------------------------------------------------------------------ plants


def trunk(h, r, lean=0.0):
    m = mat('#8a5228', '#b87a44', rough=0.9)
    parts = [tube([(0, 0, -0.1), (0, 0, 0.5), (lean * 0.3, 0, h * 0.45), (lean, 0, h)], [r * 1.5, r * 1.15, r * 0.9, r * 0.85], m, seg=20)]
    for a in (-2.7, -1.45, -0.3):
        d = Vector((math.cos(a), math.sin(a), 0))
        parts.append(tube([d * r * 0.6 + Vector((0, 0, 0.75)), d * r * 1.5 + Vector((0, 0, 0.25)), d * r * 2.3], [r * 0.55, r * 0.42, r * 0.12], m, seg=12))
    fuse(parts, m, 0.1, 6)


def tree():
    trunk(6.0, 0.95, 0.3)
    tube([(0.2, -0.1, 3.6), (-1.0, -0.4, 4.9), (-2.0, -0.5, 6.4)], [0.5, 0.42, 0.35], mat('#8a5228', '#b87a44', rough=0.9), seg=14)
    lit, back = m_foliage(0), m_foliage(1)
    for c, r, m, n in (((1.0, 1.6, 8.6), (4.3, 3.2, 3.2), back, 15), ((3.5, 0.2, 7.6), (2.7, 2.4, 2.4), back, 11), ((-3.4, 0.2, 7.5), (2.9, 2.5, 2.5), lit, 12),
                       ((0.4, -1.4, 6.9), (3.0, 2.3, 2.3), lit, 12), ((2.3, 0.3, 10.4), (2.7, 2.4, 2.4), lit, 11), ((-1.2, -0.7, 11.2), (3.1, 2.6, 2.7), lit, 13)):
        puff(c, r, m, n)
    leaves((-3.4, 0, 7.5), 2.7, (190,), 1.3, lit)
    leaves((-1.2, -0.7, 11.2), 2.6, (115,), 1.4, lit)
    leaves((3.5, 0, 7.6), 2.5, (-15,), 1.3, back)
    leaves((2.3, 0.3, 10.4), 2.5, (30,), 1.3, lit)
    red = mat('#ac271e', '#d63c2c', rough=0.4, coat=0.8)
    for p in ((-4.2, -2.5, 7.4), (-2.1, -3.1, 10.6), (0.7, -3.9, 7.0), (2.5, -2.6, 9.9), (4.2, -2.2, 7.3)):
        ball(p, (0.72, 0.72, 0.66), red, seg=24)
        tube([Vector(p) + Vector((0, 0, 0.55)), Vector(p) + Vector((0.12, 0, 1.0))], 0.11, m_beam(), seg=8)
    group(everything(), (0.25, 0, 0))
    shadow_catcher(30, True)


def tier(z, r, h, points, material, shift):
    """One skirt of a fir tree: a cone whose hem ends in fat drooping points."""
    rows, cols = 14, points * 10
    turn = j(3)
    verts, faces = [], []
    for i in range(rows + 1):
        t = i / rows
        for k in range(cols):
            a = TAU * k / cols
            wave = abs(math.cos(points * a / 2 + turn)) ** 0.7
            q = r * (0.03 + 0.97 * t ** 0.85) * (1 - 0.2 * t * t * (1 - wave))
            verts.append((shift + math.cos(a) * q, math.sin(a) * q, z + h * (1 - t) - 0.16 * r * t ** 4 * (wave - 0.6)))
    top = len(verts)
    verts += [(shift, 0, z + h), (shift, 0, z + 0.25 * h)]
    for i in range(rows):
        for k in range(cols):
            k2 = (k + 1) % cols
            faces.append((i * cols + k, (i + 1) * cols + k, (i + 1) * cols + k2, i * cols + k2))
    for k in range(cols):
        faces.append((top, k, (k + 1) % cols))
        faces.append((top + 1, rows * cols + (k + 1) % cols, rows * cols + k))
    mesh(verts, faces, material)


def pine():
    trunk(3.4, 0.85)
    for k, (z, r, h) in enumerate(((2.9, 4.3, 4.6), (5.3, 3.7, 4.2), (7.7, 3.0, 3.8), (9.9, 2.25, 3.4), (11.9, 1.45, 3.4))):
        tier(z, r, h, 11 - k, mat('#2f7a48', '#63a857', rough=0.8), 0.05 * k)
    shadow_catcher(30, True)


def bush():
    lit, back = m_foliage(0), m_foliage(1)
    for c, r, m, n in (((0.5, 0.9, 2.3), (2.5, 1.9, 1.9), back, 11), ((2.2, -0.2, 1.3), (1.9, 1.7, 1.5), back, 10), ((-2.0, -0.1, 1.4), (2.1, 1.8, 1.7), lit, 11), ((0.2, -1.2, 1.3), (1.9, 1.5, 1.4), lit, 10)):
        puff(c, r, m, n)
    leaves((-2.0, 0, 1.5), 1.8, (140,), 1.0, lit)
    leaves((0.5, 0, 2.3), 2.1, (60,), 1.0, back)
    pink, eye = mat('#f07fa8', '#ffb0c8'), mat('#f0a21a', '#ffdc4e')
    for p, s in (((-2.6, -1.9, 1.9), 0.85), ((-0.7, -1.9, 3.1), 0.8), ((0.5, -2.8, 1.3), 0.9), ((2.6, -1.8, 1.9), 0.8)):
        blossom(p, pink, eye, s)
    shadow_catcher(30, True)


def flowers():
    white, pink, gold = mat('#f3e6d2', '#ffffff'), mat('#f07fa8', '#ffb0c8'), mat('#f0a21a', '#ffdc4e')
    brown = mat('#a8632a', '#d08a3c')
    for x, y in ((-1.6, 0.2), (0.0, -0.5), (1.5, 0.2)):
        flake((x, y, 0.1), 150, 1.5, 0.6, m_stem(), 0.5)
        flake((x, y, 0.1), 30, 1.5, 0.6, m_stem(), -0.5)
    for x, y, h, p, e, s in ((-1.9, 0.4, 2.1, pink, gold, 0.95), (-0.35, 0.7, 3.0, white, gold, 1.05), (1.5, 0.5, 2.3, gold, brown, 1.0), (0.45, -0.7, 1.2, pink, gold, 0.85), (-1.3, -0.9, 0.9, gold, brown, 0.75), (2.1, -0.7, 0.9, white, gold, 0.75)):
        tube([(x * 0.7, y, 0), (x * 0.85, y, h * 0.6), (x, y - 0.1, h)], 0.13, m_stem(), seg=8)
        blossom((x, y - 0.2, h), p, e, s, (x * 0.12 - 0.1, -0.75, 0.65))
    shadow_catcher(30, True)


def tuft():
    ink_width(0, 0.15)
    grass((0, 0, 0), 1.7, mat('#6f9f3c', '#84b048', rough=0.9), 5)


def sunflowers():
    petal, heart = mat('#f0a21a', '#ffdc4e', rough=0.6), mat('#6b3d1c', '#935a2c', rough=0.9)
    for x, y, h, lean, s in ((-1.4, 0.6, 5.1, -0.3, 1.4), (0.7, 0.0, 7.0, 0.15, 1.7), (2.6, -0.3, 4.4, 0.55, 1.4)):
        top = Vector((x + lean, y, h))
        tube([(x * 0.6, y, 0), (x * 0.8, y, h * 0.5), top], [0.26, 0.22, 0.2], m_stem(), seg=10)
        for z, deg, bend in ((0.12, 145, 0.7), (0.24, 40, -0.8)):
            flake((x * 0.7, y - 0.25, h * z), deg, 2.0, 1.1, m_stem(), bend)
        f = Vector((lean * 0.35 - 0.12, -0.9, 0.35)).normalized()
        ax = f.cross(Vector((0, 0, 1))).normalized()
        ay = ax.cross(f)
        for i in range(11):
            a = TAU * i / 11 + j(0.06)
            d = ax * math.cos(a) + ay * math.sin(a)
            rot = Matrix((d, f.cross(d), f)).transposed().to_euler()
            ball(top + f * 0.2 + d * s * 0.72, (s * 0.46, s * 0.21, 0.13), petal, rot, seg=16)
        ball(top + f * 0.3, (s * 0.52, s * 0.52, 0.32), heart, f.to_track_quat('Z', 'Y').to_euler(), seg=28)
    shadow_catcher(30, True)


def stones():
    rock((-0.9, 0.3, 0), 1.45, 0.85)
    rock((1.05, -0.1, 0), 0.95, 0.75)
    rock((-0.1, -1.4, 0), 0.6, 0.7)
    grass((-1.9, -0.8, 0), 1.2)
    grass((1.6, -1.1, 0), 1.0)
    group(everything(), (0.45, 0, 0))
    shadow_catcher(30, True)


def pond():
    ink_width(0.6, 0.6)
    n = 96

    def rim(a):
        return 1 + 0.09 * math.sin(2 * a + 0.6) + 0.06 * math.sin(3 * a + 1)

    def disc(k, z, m, dx=0.0, dy=0.0):
        mesh([(dx + math.cos(a) * 7.0 * k * rim(a), dy + math.sin(a) * 5.8 * k * rim(a), z) for a in [TAU * i / n for i in range(n)]], [tuple(range(n))], m, smooth=False)
    disc(1.0, 0.02, mat('#d3ab6c', '#e8c88c', rough=0.95))
    disc(0.88, 0.05, mat('#3a90b0', '#3a90b0', rough=0.9))
    disc(0.82, 0.07, mat('#60b2c9', '#60b2c9', rough=0.9), 0.1, -0.35)
    disc(0.5, 0.09, mat('#78c4d4', '#78c4d4', rough=0.9), -0.9, -0.5)
    foam = mat('#d8f4f6', '#ffffff')
    for x, y, w in ((-3.2, 0.9, 1.5), (-2.0, 1.7, 0.8), (1.6, -2.6, 1.3)):
        tube([(x + w * t, y + 0.25 * math.cos(3 * t), 0.13) for t in [i / 6 - 1 for i in range(13)]], [0.02 + 0.12 * math.sin(math.pi * i / 12) for i in range(13)], foam, seg=8)
    for deg, r in ((20, 0.9), (75, 1.0), (100, 0.7), (150, 1.1), (172, 0.75), (215, 0.95), (262, 1.15), (285, 0.75), (330, 1.0)):
        a = math.radians(deg)
        rock((math.cos(a) * 6.7 * rim(a), math.sin(a) * 5.5 * rim(a), 0), r, 0.7)
    pad = mat('#4a9a3c', '#8ac74c', rough=0.8)
    for x, y, r, a0 in ((-2.3, -1.9, 1.25, 0.6), (-0.2, -2.6, 0.85, 2.4), (2.9, 0.5, 1.15, 3.6)):
        arc = [Vector((x, y, 0))] + [Vector((x + math.cos(a) * r, y + math.sin(a) * r, 0)) for a in [a0 + 0.35 + (TAU - 0.7) * i / 26 for i in range(27)]]
        k = len(arc)
        mesh([p + Vector((0, 0, z)) for z in (0.1, 0.28) for p in arc], [tuple(range(k, 2 * k))] + [(i, (i + 1) % k, (i + 1) % k + k, i + k) for i in range(k)], pad, smooth=False)
    pink = mat('#f07fa8', '#ffd0de')
    for ring, (count, up) in enumerate(((7, 0.35), (5, 0.95))):
        for i in range(count):
            leaf((2.9, 0.5, 0.3), TAU * i / count + ring, 1.15 - 0.2 * ring, 0.34, pink, rise=up + 0.2, droop=-0.4, n=8, fold=0.4)
    ball((2.9, 0.5, 0.75), 0.25, mat('#f0a21a', '#ffdc4e'), seg=14)
    for x, y, h, lean in ((4.6, 3.7, 3.7, 0.2), (5.6, 3.3, 2.9, 0.5), (3.6, 4.0, 2.7, -0.3)):
        tube([(x, y, 0), (x + lean * 0.4, y, h * 0.6), (x + lean, y, h)], 0.14, m_stem(), seg=8)
        ball((x + lean, y, h), (0.36, 0.36, 0.85), mat('#7a4520', '#a5662f', rough=0.9), seg=18)
        flake((x, y - 0.2, 0), 90 - 60 * lean, h * 0.75, 0.55, m_stem(), -lean)
    shadow_catcher(30, True)


# ------------------------------------------------------------------ buildings


def barn():
    red, red2 = mat('#c23a2e', '#e0523f', rough=0.7), mat('#b8322a', '#d44836', rough=0.7)
    white = m_cream()
    roof = [mat('#8f5a34', '#b97c4b', rough=0.8), mat('#9a643b', '#c98a56', rough=0.8), mat('#855230', '#ad7043', rough=0.8)]
    w, d, h = 3.7, 3.7, 4.0  # half width, half depth, wall height
    side = [(-w, 0), (-w - 0.25, h), (-w * 0.66, h + 2.5), (0, h + 3.7), (w * 0.66, h + 2.5), (w + 0.25, h), (w, 0)]
    prism(side, -d, d, red2)

    def top(x):
        x = abs(x)
        return h + (2.5 * (w - x) / (w * 0.34) if x > w * 0.66 else 3.7 - 1.2 * x / (w * 0.66))
    n = 7
    for i in range(n):  # wide planks on the gable, wall to the right
        x0, x1 = -w + 2 * w * i / n, -w + 2 * w * (i + 1) / n
        z = min(top(x0), top(x1), h + 3.4)
        beam((x0 + w / n, -d - 0.05, 0), (x0 + w / n + j(0.07), -d - 0.05, z), 2 * w / n * 0.95, 0.3, red if i % 2 else red2, (0, -1, 0))
        y = -d + 2 * d * (i + 0.5) / n
        beam((w + 0.05, y, 0), (w + 0.28, y + j(0.05), h), 2 * d / n * 0.95, 0.3, red2 if i % 2 else red, (1, 0, 0))
    for s in (-1, 1):
        a, b, c = (0, h + 3.95), (s * w * 0.68, h + 2.65), (s * (w + 0.75), h - 0.35)
        shingles(a, b, -d - 0.7, d + 0.7, 2, 5, roof, 0.25)
        shingles(b, c, -d - 0.7, d + 0.7, 2, 5, roof, 0.2)
        for p, q in ((a, b), (b, c)):  # thick white edge of the gable
            beam((p[0], -d - 0.75, p[1] - 0.1), (q[0], -d - 0.75, q[1] - 0.1), 0.62, 0.4, white, (0, -1, 0), 0.12)
        beam((s * w * 0.98, -d - 0.25, 0), (s * (w + 0.15), -d - 0.25, h), 0.65, 0.5, white, (0, -1, 0), 0.12)
    beam((w + 0.2, d - 0.2, 0), (w + 0.35, d - 0.2, h), 0.6, 0.4, white, (1, 0, 0), 0.12)
    for k in range(4):
        y = -d - 0.85 + (2 * d + 1.7) * k / 4
        beam((0, y, h + 4.3 - 0.12 * (k % 3 > 0)), (0, y + (2 * d + 1.7) / 4 + 0.05, h + 4.3 - 0.12 * (k % 3 < 2 and k < 3)), 0.9, 0.42, roof[1], (0, 0, 1), 0.14)
    y = -d - 0.3
    beam((0, y, 0), (0, y, 3.3), 3.3, 0.3, mat('#a5662f', '#c98a4a', rough=0.8), (0, -1, 0))  # double door
    for a, b in (((-1.7, 0), (-1.7, 3.4)), ((1.7, 0), (1.7, 3.4)), ((0, 0), (0.03, 3.3)), ((-2.0, 3.45), (2.0, 3.55)), ((-1.6, 0.3), (-0.1, 3.1)), ((1.6, 0.3), (0.1, 3.1))):
        beam((a[0], y - 0.2, a[1]), (b[0], y - 0.2, b[1]), 0.42, 0.34, white, (0, -1, 0), 0.1)
    window((0, y, 5.35), (0, -1, 0), 1.5, 1.3, white)
    window((w + 0.3, -0.2, 1.95), (1, 0, 0), 1.9, 1.3, white)
    group(everything(), (0, 0, 0), -0.72)
    bale((-5.3, -3.6), 1.15, 0.5)
    grass((-0.9, -5.6, 0), 1.3)
    grass((4.2, -3.8, 0), 1.5)
    shadow_catcher(30, True)


def house():
    wall, wood, trim = m_cream(), m_beam(), mat('#a86a35', '#d49a58', rough=0.7)
    roof = [mat('#3d7286', '#568f9f', rough=0.8), mat('#437c90', '#609ca9', rough=0.8), mat('#376a7e', '#4e8798', rough=0.8)]
    w, d, h = 3.3, 4.1, 4.3
    prism([(-w, 0), (-w - 0.1, h), (0, h + 3.9), (w + 0.1, h), (w, 0)], -d, d, wall)
    for s in (-1, 1):
        for k in (-1, 1):
            beam((s * w, k * d, 0), (s * (w + 0.12), k * d, h), 0.6, 0.6, wood, (s, 0, 0), 0.14)
        a, b = (0, h + 4.2), (s * (w + 0.8), h - 0.55)
        shingles(a, b, -d - 0.8, d + 0.8, 4, 6, roof, 0.3)
        beam((a[0], -d - 0.85, a[1] - 0.1), (b[0], -d - 0.85, b[1] - 0.05), 0.65, 0.42, trim, (0, -1, 0), 0.12)
    beam((0, -d - 0.95, h + 4.55), (0, -0.1, h + 4.25), 0.95, 0.45, roof[1], (0, 0, 1), 0.14)
    beam((0, -0.1, h + 4.25), (0, d + 0.95, h + 4.55), 0.95, 0.45, roof[1], (0, 0, 1), 0.14)
    beam((-w, -d - 0.1, h - 0.1), (w, -d - 0.1, h + 0.05), 0.5, 0.4, wood, (0, -1, 0))
    # stone footing and chimney
    for k in range(6):
        rock((w + 0.05, -d + 0.8 + k * 1.35, -0.1), 0.75, 0.7)
    cx, cy = 1.7, 1.6
    box((cx, cy, h + 3.3), (1.5, 1.5, 4.4), mat('#b56a4a', '#d28a63', rough=0.9), 0.15, (0, 0.04, 0))
    box((cx + 0.1, cy, h + 5.4), (2.0, 2.0, 0.55), m_rock(), 0.15, (0, 0.04, 0))
    for x, z in ((-0.3, 4.5), (0.35, 3.6), (0.3, 4.9)):  # a few bricks
        beam((cx + x - 0.35, cy - 0.78, h + z), (cx + x + 0.35, cy - 0.78, h + z), 0.36, 0.14, mat('#9c5238', '#b5684a', rough=0.9), bevel=0.04)
    window((w + 0.12, 1.6, 2.1), (1, 0, 0), 1.6, 1.4, wood)
    window((w + 0.12, -1.7, 2.1), (1, 0, 0), 1.6, 1.4, wood)
    window((0, -d - 0.1, h + 1.5), (0, -1, 0), 1.4, 1.3, wood)
    # porch: deck, step, posts and a little roof over the door
    y = -d - 0.1
    for k in range(3):
        beam((-w + 0.1, y - 0.3 - 0.62 * k, 0.35), (w - 0.1, y - 0.3 - 0.62 * k, 0.35), 0.58, 0.6, trim, (0, 0, 1))
    beam((-1.1, y - 2.2, 0.12), (1.1, y - 2.2, 0.12), 0.8, 0.4, trim, (0, 0, 1))
    door = mat('#b8322a', '#e8543f', rough=0.7)
    beam((0, y, 0.6), (0, y, 3.0), 1.7, 0.35, door, (0, -1, 0), 0.12)
    beam((-1.0, y - 0.05, 0.6), (-1.0, y - 0.05, 3.1), 0.34, 0.5, wood)
    beam((1.0, y - 0.05, 0.6), (1.0, y - 0.05, 3.1), 0.34, 0.5, wood)
    ball((0.5, y - 0.35, 1.7), 0.17, mat('#f0a21a', '#ffdc4e'), seg=12)
    for s in (-1, 1):
        beam((s * 2.75, y - 1.5, 0.5), (s * 2.7, y - 1.5, 3.7), 0.42, 0.42, wood)
        beam((s * 2.75, y - 1.5, 1.55), (s * 1.35, y - 1.5, 1.5), 0.32, 0.26, wood)
        beam((s * 1.35, y - 1.5, 0.5), (s * 1.35, y - 1.5, 1.65), 0.32, 0.32, wood)
    for k in range(5):
        x = -2.64 + 1.32 * k
        beam((x, y, 4.5), (x + j(0.03), y - 2.05, 3.7), 1.28, 0.32, roof[k % 3], (0, -0.35, 1), 0.12)
    group(everything(), (0.3, 1.2, 0), -0.72)
    lit, back = m_foliage(0), m_foliage(1)
    puff((5.0, -2.2, 0.8), (1.2, 1.0, 1.0), back, 9)
    puff((-1.2, -4.8, 0.7), (1.1, 0.9, 0.9), lit, 9)
    blossom((-1.3, -5.7, 1.0), mat('#f07fa8', '#ffb0c8'), mat('#f0a21a', '#ffdc4e'), 0.6)
    shadow_catcher(30, True)


def bale(p, r=1.5, turn=0.5, z=0.0):
    """Round straw bale lying on its side, with a bold spiral on the end."""
    before = set(everything())
    straw, dark = mat('#d9a03a', '#f6d272', rough=0.9), mat('#b87a2a', '#cf9238', rough=0.9)
    n = 40
    tube([(0, y * r, r) for y in (-0.92, -0.84, -0.6, 0.6, 0.84, 0.92)], [r * k for k in (0.86, 0.95, 1, 1, 0.95, 0.86)], straw, seg=n)
    spiral = [(a / 15.5 * r * 0.74 * math.cos(a), -0.93 * r, r + a / 15.5 * r * 0.74 * math.sin(a)) for a in [0.5 + i * 0.25 for i in range(61)]]
    tube(spiral, 0.065 * r, dark, seg=8)
    for y in (-0.4, 0.4):
        tube([(math.cos(a) * r, y * r, r + math.sin(a) * r) for a in [TAU * i / 40 for i in range(41)]], 0.07 * r, dark, seg=8)
    group([o for o in everything() if o not in before], (p[0], p[1], z), turn)


def hay():
    bale((-1.9, 0.5), 1.75, -0.5)
    bale((1.9, 0.1), 1.65, -0.35)
    bale((0.1, 0.4), 1.5, -0.45, 2.85)
    shadow_catcher(30, True)


def windmill():
    wall, wood = m_cream(), m_beam()

    def radius(z):
        return 3.5 - 1.1 * (z / 8.6) ** 0.8

    def on_wall(a, z, out=0.0):
        q = radius(z) + out
        return Vector((math.sin(a) * q, -math.cos(a) * q, z))
    zs = [8.8 * i / 8 for i in range(9)]
    tube([(0, 0, z) for z in zs], [radius(max(0.01, z)) for z in zs], wall, seg=48)
    for i in range(16):
        a = TAU * i / 16
        rock(on_wall(a, 0.05, -0.1) - Vector((0, 0, 0.1)), rnd.uniform(0.8, 1.0), 0.8)
    for a in (-1.25, 1.25):  # half-timbering
        beam(on_wall(a, 1.0, 0.02), on_wall(a * 0.92, 8.6, 0.05), 0.5, 0.45, wood, (math.sin(a), -math.cos(a), 0))
    tube([(math.cos(a) * (radius(4.6) + 0.02), math.sin(a) * (radius(4.6) + 0.02), 4.6) for a in [TAU * i / 48 for i in range(49)]], 0.24, wood, seg=8)
    roof = [mat('#b8322a', '#dc4f3c', rough=0.8), mat('#c23a2e', '#e8604a', rough=0.8), mat('#a92f28', '#cf4736', rough=0.8)]
    rows = ((8.35, 3.45, 9.9, 2.75), (9.5, 2.95, 11.0, 1.95), (10.6, 2.15, 12.1, 0.95), (11.6, 1.25, 13.1, 0.08))
    tube([(0, 0, 8.4), (0, 0, 9.8), (0, 0, 12.8)], [3.0, 2.6, 0.1], roof[2], seg=32)
    for r, (z0, r0, z1, r1) in enumerate(rows):
        n = (12, 11, 9, 6)[r]
        for i in range(n):
            a = TAU * (i + r % 2 / 2) / n
            d = Vector((math.cos(a), math.sin(a), 0))
            lo, hi = d * r0 + Vector((0, 0, z0 + j(0.08))), d * r1 + Vector((0, 0, z1))
            s = d.cross(Vector((0, 0, 1)))
            nrm = (hi - lo).cross(s).normalized()
            nrm = nrm if nrm.dot(d) > 0 else -nrm
            wl, wh = TAU * r0 / n * 0.54, TAU * r1 / n * 0.54
            v = [lo + nrm * 0.3 - s * wl, lo + nrm * 0.3 + s * wl, hi - nrm * 0.15 + s * wh, hi - nrm * 0.15 - s * wh]
            o = mesh([p + nrm * t for t in (-0.25, 0) for p in v], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], roof[(i + r) % 3], smooth=False)
            b = o.modifiers.new('b', 'BEVEL')
            b.width, b.segments = 0.1, 2
    ball((0, 0, 13.2), 0.42, mat('#f0a21a', '#ffdc4e'), seg=20)
    a = -0.42
    f = Vector((math.sin(a), -math.cos(a), 0))
    p = on_wall(a, 0.1, 0.05)
    beam(p, p + Vector((0, 0, 2.9)) - f * 0.35, 1.8, 0.5, mat('#a5662f', '#c98a4a', rough=0.8), f, 0.2)
    side = Vector((0, 0, 1)).cross(f)
    for s in (-1, 1):
        beam(p + side * s, p + side * s * 0.95 + Vector((0, 0, 3.0)) - f * 0.35, 0.42, 0.75, wood, f)
    beam(p - side * 1.3 + Vector((0, 0, 3.1)) - f * 0.3, p + side * 1.3 + Vector((0, 0, 3.2)) - f * 0.3, 0.5, 0.95, wood, f)
    ball(p + side * 0.5 + f * 0.35 + Vector((0, 0, 1.4)), 0.16, mat('#f0a21a', '#ffdc4e'), seg=12)
    a = 0.62
    window(on_wall(a, 3.0, 0.0), (math.sin(a), -math.cos(a), 0), 1.2, 1.4, wood)
    tube([(0, -1.5, 9.0), (0, -3.3, 9.0)], 0.45, wood, seg=16)
    grass((3.7, -2.9, 0), 1.5)
    grass((-3.4, -3.2, 0), 1.4)
    shadow_catcher(30, True)


def sails():
    """Seen from the front; the game turns them on the windmill hub."""
    wood, cloth = m_beam(), m_cream()
    for k in range(4):
        a = k * TAU / 4 + 0.3
        d, s = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        beam(d * 0.2, d * 5.9, 0.42, 0.42, wood)
        beam(d * 1.5 + s * 0.85, d * 5.7 + s * 0.98, 1.5, 0.14, cloth, bevel=0.04)
        for t in (1.5, 2.9, 4.3, 5.7):
            beam(d * t - s * 0.05 + Vector((0, -0.12, 0)), d * t + s * (1.65 + 0.035 * t) + Vector((0, -0.12, 0)), 0.3, 0.25, wood)
        beam(d * 1.35 + s * 1.65 + Vector((0, -0.1, 0)), d * 5.85 + s * 1.82 + Vector((0, -0.1, 0)), 0.3, 0.28, wood)
    ball((0, -0.2, 0), (0.85, 0.5, 0.85), wood, seg=28)
    ball((0, -0.65, 0), (0.38, 0.25, 0.38), mat('#f0a21a', '#ffdc4e'), seg=20)
    bpy.context.view_layer.update()
    for o in everything():  # turn the wheel square to the camera
        o.matrix_world = Matrix.Rotation(math.radians(-30), 4, 'X') @ o.matrix_world


# ------------------------------------------------------------------ yard


def fence():
    """Two spans on one tile edge (62 units wide), so copies set edge to edge join at the posts."""
    along = Vector((1, 1, 0)).normalized()
    face = Vector((1, -1, 0)).normalized()
    ends = 3.1 * math.sqrt(2)
    wood = m_beam()
    for t, h, lean in ((-ends, 2.7, 0.0), (0, 2.9, 0.12), (ends, 2.7, 0.0)):
        p = along * t
        beam(p, p + along * lean + Vector((0, 0, h)), 0.8, 0.7, wood, face, 0.2)
    rail = mat('#a86a35', '#dca05a', rough=0.7)
    for a, b, za, zb in ((-ends - 0.45, 0.05, 1.85, 2.1), (0.05, ends + 0.4, 2.1, 1.85), (-ends - 0.4, -0.05, 1.0, 0.85), (-0.05, ends + 0.45, 0.85, 1.0)):
        beam(along * a + face * 0.42 + Vector((0, 0, za)), along * b + face * 0.42 + Vector((0, 0, zb)), 0.6, 0.3, rail, face, 0.12)
    shadow_catcher(30, True)


def crate():
    wood, slat = m_beam(), mat('#b87a40', '#dca05a', rough=0.7)
    w, d, h = 1.75, 1.3, 1.7
    box((0, 0, 0.7), (2 * w - 0.2, 2 * d - 0.2, 1.3), mat('#6b4023', rough=0.9), 0)
    for z in (0.4, 1.25):
        for s in (-1, 1):
            beam((-w, s * d, z), (w, s * d, z + 0.05), 0.72, 0.22, slat)
            beam((s * w, -d, z), (s * w, d, z + 0.03), 0.72, 0.22, slat, (s, 0, 0))
    for x in (-1, 1):
        for y in (-1, 1):
            beam((x * w, y * (d + 0.05), 0), (x * w, y * (d + 0.05), h), 0.45, 0.4, wood)
    tomato, orange, leafy = mat('#c8372c', '#ea5a44', coat=0.8), mat('#e07a1c', '#ff9f3c'), mat('#5fa83f', '#a8d468')
    for x, y in ((-1.0, -0.6), (-0.1, -0.75)):
        ball((x, y, 1.95), (0.62, 0.62, 0.55), tomato, seg=24)
        for i in range(5):
            leaf((x, y, 2.48), TAU * i / 5, 0.38, 0.1, leafy, rise=0.2, droop=0.6, n=5)
    puff((-0.7, 0.55, 2.2), (0.95, 0.85, 0.8), leafy, 8, 0.24)
    for x, y in ((0.85, -0.35), (1.15, 0.35)):
        tube([(x + 0.15, y - 0.3, 1.5), (x, y, 2.2), (x - 0.05, y + 0.1, 2.5)], [0.3, 0.46, 0.25], orange, seg=18)
        for a in (0.2, 1.6, 3.0):
            leaf((x - 0.05, y + 0.1, 2.45), a, 1.0, 0.24, m_stem(), rise=1.3, droop=0.8, n=8)
    group(everything(), (-1.1, 0.5, 0), -0.5)
    tin, rimm = mat('#4f93b5', '#86c4d8', rough=0.6), mat('#3f7d9c', '#6fb0c8', rough=0.6)
    c = Vector((2.7, -0.9, 0))
    tube([c + Vector((0, 0, z)) for z in (0, 0.15, 1.5, 1.6)], [1.0, 1.05, 0.85, 0.75], tin, seg=32)
    tube([c + Vector((math.cos(a) * 0.86, math.sin(a) * 0.86, 1.55)) for a in [TAU * i / 32 for i in range(33)]], 0.13, rimm, seg=8)
    tube([c + Vector(p) for p in ((-0.8, -0.2, 0.5), (-1.35, -0.35, 1.05), (-1.8, -0.5, 1.9))], [0.3, 0.22, 0.18], tin, seg=14)
    tube([c + Vector(p) for p in ((-1.72, -0.47, 1.75), (-1.98, -0.57, 2.1))], [0.2, 0.5], rimm, seg=18)
    tube([c + Vector((0.55 + 0.95 * math.cos(a), 0.15, 1.35 + 0.85 * math.sin(a))) for a in [-1.2 + i * 0.27 for i in range(14)]], 0.14, rimm, seg=8)
    group(everything(), (0.15, 0, 0), 0, 0.88)
    shadow_catcher(30, True)


SPRITES = {
    'decor_tree': (tree, (224, 164), (70, 144), (896, 656)),
    'decor_pine': (pine, (188, 176), (48, 150), (752, 704)),
    'decor_bush': (bush, (116, 76), (46, 54), (464, 304)),
    'decor_flowers': (flowers, (92, 60), (34, 44), (368, 240)),
    'decor_tuft': (tuft, (52, 28), (18, 20), (208, 112)),
    'decor_barn': (barn, (224, 164), (90, 120), (896, 656)),
    'decor_house': (house, (224, 176), (90, 130), (896, 704)),
    'decor_hay': (hay, (136, 88), (46, 64), (544, 352)),
    'decor_pond': (pond, (188, 112), (86, 66), (752, 448)),
    'decor_windmill': (windmill, (184, 164), (52, 140), (736, 656)),
    'decor_sails': (sails, (128, 128), (64, 64), (512, 512)),
    'decor_sunflowers': (sunflowers, (128, 96), (36, 82), (512, 384)),
    'decor_stones': (stones, (72, 44), (28, 30), (288, 176)),
    'decor_fence': (fence, (96, 72), (40, 52), (384, 288)),
    'decor_crate': (crate, (92, 64), (36, 44), (368, 256)),
}
