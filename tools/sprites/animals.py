"""Farm animals. Each one is built facing -Y with the feet at z = 0, then turned to the lower left;
the head is a separate part turned towards the viewer."""
import math

import bpy
from mathutils import Matrix, Vector

from kit import HALF, INK, UP, ball, everything, fuse, ground, group, mat, rgb, shadow_catcher, tube
from scenery import beam, m_cream, prism, shingles
from shapes import TILE


def inked(loc, r, material, rot=(0, 0, 0)):
    """A ball that gets its own ink line where it overlaps other parts (see `animal_done`)."""
    o = ball(loc, r, material, rot, seg=48)
    o['inked'] = True
    return o


def placed(build, loc, yaw=0.0, nod=0.0, tilt=0.0):
    """Runs `build` and moves what it made. Negative `nod` looks up, `tilt` leans the head."""
    old = set(everything())
    build()
    m = Matrix.Translation(loc) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(nod, 4, 'X') @ Matrix.Rotation(tilt, 4, 'Y')
    bpy.context.view_layer.update()
    for o in everything():
        if o not in old:
            o.matrix_world = m @ o.matrix_world


def on(c, r, yaw, pitch):
    """Point and normal on the ellipsoid (c, r); yaw and pitch in degrees, 0 is straight ahead."""
    a, b = math.radians(yaw), math.radians(pitch)
    d = Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b)))
    n = Vector(d[i] / r[i] for i in range(3)).normalized()
    return Vector(c) + Vector(d[i] * r[i] for i in range(3)), n


def spot(c, r, yaw, pitch, size, material, thick):
    """Flat oval lying on the ellipsoid (c, r)."""
    p, n = on(c, r, yaw, pitch)
    return ball(p, (size[0], size[1], thick), material, n.to_track_quat('Z', 'Y').to_euler())


def smile(c, r, pitch, w, h, width):
    """Ink curve drawn on the ellipsoid (c, r)."""
    tube([on(c, r, w * i / 6, pitch + h * (i / 6) ** 2)[0] for i in range(-6, 7)], width, mat(INK), seg=8)


def eyes(c, r, yaw, pitch, size):
    """Two big eyes: dark rim, white, large pupil and one highlight, all looking the same way."""
    for s in (-1, 1):
        p, n = on(c, r, s * yaw, pitch)
        q = n.to_track_quat('Z', 'Y')
        for (x, y), k, thick, colour in (((0, 0), 1.0, 0.10, '#3a1f12'), ((0, -0.02), 0.86, 0.15, '#ffffff'),
                                         ((-s * 0.08, -0.04), 0.72, 0.20, '#3a1f12'), ((-s * 0.08 - 0.2, 0.34), 0.28, 0.26, '#ffffff')):
            ball(p + q @ Vector((x * size, y * size, 0)), (size * k, size * k * 1.25, thick), mat(colour, rough=0.9, glow=0.75), q.to_euler())


def animal_done(turn, scale=1.0, at=(0, 0)):
    """Turns the animal and adds its shadow, which stays inside the pen."""
    p = ground(*at)
    group(everything(), (p.x, p.y, 0.38), turn, scale)
    # Ink lines between parts: a slightly larger dark copy just behind each marked ball.
    bpy.context.view_layer.update()
    for o in everything():
        if o.get('inked'):
            back = ball((0, 0, 0), 1, mat('#3a1f12', rough=0.9, glow=0.75))
            back.matrix_world = Matrix.Translation(Vector((0, UP, -0.5)) * 0.4) @ o.matrix_world @ Matrix.Diagonal([1 + 0.07 / s for s in o.scale] + [1])
    shadow_catcher(HALF * 0.88).location.z = 0.38


def on_meadow(animal):
    """The same animal outside a pen (login screen): the whole shadow falls on flat grass."""
    animal()
    for o in everything():
        if o.is_shadow_catcher:
            bpy.data.objects.remove(o)
    shadow_catcher(30, True).location.z = 0.38


def chicken(scale=0.98):
    white, honey = mat('#f3dfba', '#fffaea'), mat('#e39a3c', '#ffd074')
    red, gold = mat('#c9352b', '#f0583f'), mat('#ee9418', '#ffc23c')
    fuse([ball((0, 0.2, 2.75), (2.3, 2.5, 1.95), white), ball((0, -0.9, 3.1), (1.9, 1.7, 1.9), white),
          ball((0, 2.0, 3.5), (1.2, 1.3, 1.2), white), ball((0, -0.8, 4.4), (1.5, 1.4, 1.5), white)], white, 0.11, 14)
    # Tail: a fan of five big feathers, the middle one in front.
    for i, a in enumerate((0.8, 0.4, 1.2, 0.0, 1.6)):
        d = Vector((0, math.sin(a), math.cos(a)))
        inked(Vector((0.5 - 0.22 * i, 2.1, 3.6)) + d * 1.8, (0.35, 0.85, 1.9 - 0.1 * i), (white, honey, honey, white, white)[i], (-a, 0, 0))
    for s in (-1, 1):
        for i, (y, z, r) in enumerate(((1.75, 2.45, 0.8), (1.25, 2.75, 1.0), (0.45, 3.1, 1.2))):
            inked((s * (2.0 + 0.16 * i), y, z), (0.4, r * 1.25, r * 0.8), white if i == 2 else honey, (0.4, 0, 0))
        tube([(s * 0.85, 0.1, 1.2), (s * 0.85, 0, 0.2)], 0.22, gold)
        for a in (-0.65, 0, 0.65):
            tube([(s * 0.85, 0.05, 0.2), (s * 0.85 + math.sin(a) * 0.9, -math.cos(a) * 0.9, 0.16)], [0.22, 0.18], gold)

    def head():
        c, r = (0, 0, 0), (1.8, 1.75, 1.7)
        inked(c, r, white)
        eyes(c, r, 25, 12, 0.53)
        for s in (-1, 1):
            spot(c, r, s * 45, -14, (0.36, 0.25), mat('#ff9d86'), 0.06)
            inked((s * 0.3, -1.6, -1.35), (0.3, 0.22, 0.48), red, (0, s * 0.2, 0))
        ball((0, -1.75, -0.45), (0.42, 0.5, 0.25), mat('#a5262a'))
        inked((0, -1.8, -0.68), (0.36, 0.55, 0.18), gold, (0.45, 0, 0))
        inked((0, -1.95, -0.1), (0.56, 0.85, 0.33), gold, (0.18, 0, 0))
    placed(head, (0, -1.0, 5.2), 0.85, -0.2, 0.14)
    fuse([ball((0, y, z), (0.4, q, q * 1.2), red) for y, z, q in ((-1.85, 6.95, 0.55), (-1.05, 7.35, 0.7), (-0.15, 6.95, 0.6), (-1.0, 6.6, 0.85))], red, 0.07, 4)
    animal_done(-1.1, scale, (-5, 1))


def sheep():
    wool, dark = mat('#ecd8b2', '#fffaea'), mat('#74493a', '#a07058')
    ball((0, 0.9, 3.2), (1.9, 2.3, 1.6), wool)
    for x, y, z, r in ((0, -0.5, 4.5, 1.2), (0.3, 1.3, 4.9, 1.3), (0, 2.9, 4.3, 1.15), (1.6, -0.5, 3.4, 1.15), (1.75, 1.2, 3.7, 1.25),
                       (1.5, 2.8, 3.2, 1.1), (1.5, 0.5, 2.3, 1.0), (1.3, 2.2, 2.1, 0.9), (-1.6, 0, 3.4, 1.2), (-1.5, 2.2, 3.4, 1.2), (0.2, 3.9, 3.3, 0.7)):
        inked((x, y, z), r, wool)
    for x in (-0.95, 0.95):
        for y in (-0.5, 2.1):
            tube([(x, y, 2), (x, y, 0.35)], [0.55, 0.46], dark, seg=16)
            ball((x, y - 0.08, 0.3), (0.55, 0.6, 0.34), mat(INK, '#6a4536'))

    def head():
        c, r = (0, 0, 0), (1.6, 1.45, 1.7)
        m, q = (0, -0.8, -0.8), (1.25, 1.05, 0.95)
        fuse([ball(c, r, dark), ball(m, q, dark)], dark, 0.09, 10)
        eyes(c, r, 30, 14, 0.58)
        spot(m, q, 0, 22, (0.4, 0.26), mat('#f39a90', '#ffb9a8'), 0.14)
        smile(m, q, -12, 28, 18, 0.09)
        for s in (-1, 1):
            spot(c, r, s * 52, -16, (0.34, 0.24), mat('#e88877'), 0.08)
            inked((s * 2.1, -0.35, 0.1), (1.0, 0.3, 0.52), dark, (0, s * 0.4, 0))
            ball((s * 2.13, -0.62, 0.07), (0.7, 0.15, 0.31), mat('#f39a90'), (0, s * 0.4, 0))
        for x, y, z, k in ((-0.95, 0.05, 1.45, 0.8), (0.95, 0.05, 1.45, 0.8), (0.1, 0.1, 2.3, 0.75), (0, -0.4, 1.6, 0.8)):
            inked((x, y, z), k, wool)
    placed(head, (0, -2.7, 4.0), 0.72, -0.2, -0.16)
    animal_done(-1.0, 0.9, (3, 0))


def patched(base, colour, patches):
    """`base` with round-edged patches where the surface is inside the given spheres (x, y, z, r)."""
    m = base.copy()
    nt = m.node_tree
    tc, old = nt.nodes.new('ShaderNodeTexCoord'), nt.nodes['Mix'].outputs['Result']
    targets = [l.to_socket for l in old.links]
    for *p, r in patches:
        d = nt.nodes.new('ShaderNodeVectorMath')
        d.operation = 'DISTANCE'
        d.inputs[1].default_value = p
        inside = nt.nodes.new('ShaderNodeMath')
        inside.operation = 'LESS_THAN'
        inside.inputs[1].default_value = r
        mix = nt.nodes.new('ShaderNodeMix')
        mix.data_type = 'RGBA'
        mix.inputs['B'].default_value = rgb(colour)
        nt.links.new(tc.outputs['Object'], d.inputs[0])
        nt.links.new(d.outputs['Value'], inside.inputs[0])
        nt.links.new(inside.outputs[0], mix.inputs['Factor'])
        nt.links.new(old, mix.inputs['A'])
        old = mix.outputs['Result']
    for t in targets:
        nt.links.new(old, t)
    return m


def cow():
    white, brown, pink = mat('#f1dfc0', '#fffaea'), mat('#6f412c', '#8a543a'), mat('#ee8f8c', '#ffb9ae')
    hide = patched(white, '#80492f', [(2.2, 1.6, 4.3, 1.6), (-1.0, 0.2, 5.4, 1.5), (1.9, -1.3, 2.6, 1.0), (0, 3.6, 2.9, 1.2)])
    legs = [(x, y) for x in (-1.0, 1.0) for y in (-1.0, 2.3)]
    fuse([ball((0, -0.4, 3.4), (1.8, 1.8, 1.75), hide), ball((0, 0.8, 3.35), (1.9, 2.0, 1.75), hide), ball((0, 1.8, 3.45), (1.8, 1.7, 1.75), hide),
          ball((0, -1.4, 4.0), (1.3, 1.3, 1.4), hide)] + [ball((x, y, 1.4), (0.66, 0.66, 1.3), hide) for x, y in legs], hide, 0.11, 10)
    for x, y in legs:
        ball((x, y - 0.05, 0.36), (0.68, 0.7, 0.42), brown)
    ball((0, 1.3, 1.75), (0.9, 0.9, 0.6), pink)
    swing = [math.pi * i / 10 for i in range(11)]
    tube([(0, 3.2 + 0.18 * i, 4.2 + 0.75 * math.sin(1.35 * a)) for i, a in enumerate(swing)], 0.18, white)
    inked((0, 5.15, 3.2), (0.42, 0.42, 0.7), brown, (0.3, 0, 0))

    def head():
        c, r = (0, 0, 0), (1.75, 1.6, 1.75)
        m, q = (0, -0.95, -1.0), (1.7, 1.2, 1.05)
        face = patched(white, '#80492f', [(1.65, -0.8, 0.9, 1.3)])
        fuse([ball(c, r, face), ball((0, -0.5, -0.6), (1.45, 1.2, 1.1), face)], face, 0.09, 8)
        inked(m, q, pink)
        eyes(c, r, 28, 20, 0.56)
        for s in (-1, 1):
            spot(m, q, s * 21, 26, (0.2, 0.26), mat('#b4505a'), 0.06)
            ear = brown if s > 0 else white
            inked((s * 2.3, 0.2, 0.8), (1.05, 0.32, 0.6), ear, (0, s * 0.2, 0))
            ball((s * 2.32, -0.08, 0.77), (0.72, 0.16, 0.36), pink, (0, s * 0.2, 0))
            tube([(s * (0.85 + 0.35 * math.sin(0.4 * i)), 0.1, 1.3 + 0.17 * i) for i in range(8)], [0.4, 0.39, 0.37, 0.34, 0.31, 0.27, 0.2, 0.08], mat('#e0b878', '#fff0c8'), seg=14)
        smile(m, q, -14, 36, 20, 0.09)
        for x, z, k in ((-0.42, 1.72, 0.48), (0.42, 1.76, 0.5), (0, 1.6, 0.55)):
            inked((x, -0.5, z), (k, 0.4, k), brown)
    placed(head, (0, -2.2, 5.0), 0.6, -0.15, 0.13)
    tube([(1.42 * math.cos(a), -1.75 + 1.0 * math.sin(a), 3.75 + 0.75 * math.sin(a)) for a in [math.pi * i / 12 for i in range(25)]], 0.24, mat('#c9352b', '#f0583f'))
    inked((0.75, -2.7, 2.35), (0.6, 0.6, 0.66), mat('#f0a21a', '#ffdc4e'))
    animal_done(-1.0, 0.88, (0, 2))


def dog():
    fur, cream, dark = mat('#c08f58', '#e6c08a'), mat('#f1dfc0', '#fffaea'), mat('#6f412c', '#8a543a')
    coat = patched(fur, '#fff0d4', [(0, -1.9, 3.1, 1.15)])
    fuse([ball((0, -0.3, 3.2), (1.35, 1.25, 1.5), coat), ball((0, 0.7, 2.1), (1.55, 1.6, 1.8), coat), ball((0, 0.2, 4.2), (1.0, 1.0, 1.0), coat)]
         + [ball((s * (0.6 + 0.03 * i), -0.9 - 0.1 * i, 2.7 - 0.45 * i), 0.66 - 0.02 * i, coat) for s in (-1, 1) for i in range(6)], coat, 0.09, 8)
    # Tail: thick, curled up, with a light tip.
    tube([(0.3 + 0.1 * i, 1.9 + 1.5 * math.sin(0.28 * i), 1.0 + 0.32 * i) for i in range(9)], [0.55 - 0.02 * i for i in range(9)], fur, seg=20)
    inked((1.15, 3.0, 3.75), (0.5, 0.52, 0.72), cream, (0.4, 0, 0))
    for s in (-1, 1):
        inked((s * 1.25, 0.8, 1.25), (0.8, 1.25, 1.2), fur)
        inked((s * 1.5, -0.55, 0.36), (0.55, 0.85, 0.38), cream)
        inked((s * 0.74, -1.6, 0.38), (0.6, 0.78, 0.4), cream)
    tube([(1.2 * math.cos(a), -0.15 + 1.25 * math.sin(a), 4.0 + 0.3 * math.sin(a)) for a in [math.pi * i / 12 for i in range(25)]], 0.3, mat('#c9352b', '#f0583f'))
    inked((0, -1.75, 3.25), (0.45, 0.2, 0.5), mat('#f0a21a', '#ffdc4e'))

    def head():
        c, r = (0, 0, 0), (1.85, 1.65, 1.65)
        m, q = (0, -1.25, -0.65), (1.15, 1.05, 0.85)
        face = patched(fur, '#80492f', [(1.35, -1.0, 0.75, 1.05)])
        fuse([ball(c, r, face), ball((0, -0.4, -0.7), (1.5, 1.2, 0.95), face)], face, 0.09, 8)
        inked(m, q, cream)
        eyes(c, r, 27, 14, 0.52)
        spot(m, q, 0, 38, (0.46, 0.34), mat('#4a2a16', '#6a4536'), 0.24)
        smile(m, q, -12, 40, 26, 0.09)
        for s in (-1, 1):
            spot(c, r, s * 24, 50, (0.3, 0.17), cream, 0.08)
        # One ear up, the other folded over.
        def ear():
            for k, y, m in ((1.0, 0, dark), (0.6, -0.28, mat('#ee8f8c', '#ffb9ae'))):
                fuse([ball((-0.05 * i * k, y, 0.17 * i * k), (k * (0.92 - 0.075 * i), 0.36, k * (0.6 - 0.03 * i)), m) for i in range(9)], m, 0.06, 4)
        placed(ear, (-1.05, 0.1, 1.15), 0, 0, -0.3)
        ball((1.3, 0.15, 1.35), (0.65, 0.4, 0.7), dark, (0, 0.4, 0))
        inked((1.95, -0.25, 1.15), (0.62, 0.35, 1.0), dark, (0, -0.45, 0))
    placed(head, (0, -0.5, 5.4), 0.4, -0.2, 0.12)
    animal_done(-0.8, 0.88, (-5, 3))


def doghouse():
    wood = [mat('#b0713a', '#d99a58'), mat('#a06431', '#c98a4a')]
    red = [mat('#c23a2e', '#e0523f'), mat('#b8322a', '#d44836'), mat('#cc4636', '#e8604a')]
    cream, ink_ = m_cream(), mat(INK)
    w, d, h, top = 2.1, 2.3, 2.7, 5.0  # half width, half depth, wall height, ridge
    prism([(-w, 0), (-w, h), (0, top), (w, h), (w, 0)], -d, d, wood[1])
    for i in range(5):
        x = -w + 2 * w * (i + 0.5) / 5
        beam((x, -d - 0.05, 0), (x + 0.06 * (-1) ** i, -d - 0.05, top - 0.35 - abs(x) * (top - h) / w), 0.8, 0.25, wood[i % 2], (0, -1, 0))
    for i in range(4):
        z = h * (i + 0.5) / 4
        beam((w + 0.05, -d, z), (w + 0.05, d, z + 0.06 * (-1) ** i), 0.62, 0.25, wood[i % 2], (1, 0, 0))
    arch = [(-1.1, 0), (-1.1, 1.5)] + [(-1.1 * math.cos(math.pi * i / 12), 1.5 + 1.05 * math.sin(math.pi * i / 12)) for i in range(1, 12)] + [(1.1, 1.5), (1.1, 0)]
    prism(arch, -d - 0.25, -d, ink_)
    tube([(x, -d - 0.25, z) for x, z in arch], 0.2, cream)
    for s in (-1, 1):
        a, b = (0, top + 0.3), (s * (w + 0.65), h - 0.45)
        shingles(a, b, -d - 0.6, d + 0.6, 3, 4, red, 0.12)
        beam((0, -d - 0.65, a[1] - 0.1), (b[0], -d - 0.65, b[1] - 0.1), 0.5, 0.35, cream, (0, -1, 0), 0.1)
    beam((0, -d - 0.75, top + 0.5), (0, d + 0.75, top + 0.38), 0.7, 0.36, red[1], (0, 0, 1), 0.12)
    # Bone over the opening.
    y, z = -d - 0.6, 3.3
    tube([(-0.6, y, z - 0.08), (0.6, y, z + 0.08)], 0.2, cream)
    for s in (-1, 1):
        for e in (-1, 1):
            inked((s * 0.68, y, z + s * 0.08 + e * 0.2), (0.3, 0.22, 0.3), cream)
    group(everything(), (0, 0, 0), -0.5)
    lean = Matrix.Identity(4)
    lean[0][2] = -0.07
    bpy.context.view_layer.update()
    for o in everything():
        o.matrix_world = lean @ o.matrix_world
    blue = mat('#3a82b4', '#62b2dc')
    tube([(2.2, -4.2, 0), (2.2, -4.2, 0.7)], [1.05, 0.85], blue, seg=32)
    ball((2.2, -4.2, 0.7), (0.7, 0.7, 0.32), mat('#8a543a', '#a86c48'))
    animal_done(0, 1, (-10, -2))


SPRITES = {
    'animal_chicken': (chicken, *TILE),
    'animal_sheep': (sheep, *TILE),
    'animal_cow': (cow, *TILE),
    'decor_cow': (lambda: on_meadow(cow), (168, 108), (56, 80), (672, 432)),
    'decor_chicken': (lambda: on_meadow(lambda: chicken(0.88)), (124, 88), (46, 68), (496, 352)),
    'dog': (lambda: on_meadow(dog), *TILE),
    'doghouse': (lambda: on_meadow(doghouse), *TILE),
}
