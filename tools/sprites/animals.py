"""Farm animals."""
import math

from mathutils import Vector, noise  # noqa: F401

from kit import (HALF, UP, ball, box, everything, fuse, ground, group, ink_width, iso, j, leaf, mat, mesh, rgb, rnd, shadow_catcher, tube)  # noqa: F401
from shapes import *  # noqa: F401,F403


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


SPRITES = {
    'animal_chicken': (chicken, *TILE),
    'animal_sheep': (sheep, *TILE),
    'animal_cow': (cow, *TILE),
    'decor_cow': (lambda: on_meadow(cow), (168, 108), (56, 80), (672, 432)),
    'decor_chicken': (lambda: on_meadow(chicken), (124, 88), (46, 68), (496, 352)),
}
