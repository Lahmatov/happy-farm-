"""Ground: soil beds, locked plots, pen, meadow texture.

Turf is painted flat (no light on it), so plots, pens and the meadow texture share the same greens.
Beds have no slab: they lie on the meadow with a strip of turf between them."""
import math

import bpy
from mathutils import Vector, noise

from kit import ball, box, everything, group, ink_width, iso, j, mat, mesh, rgb, tube
from shapes import TAU, TILE

GRASS, GRASS_LIGHT, GRASS_DARK, TUFT = '#94c353', '#9bc95b', '#8ebf4d', '#7aad42'
GROUND = -0.3  # beds start a little below the tile plane so that crops stand on the crests


def smooth(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def no_ink(o):
    """Soft ground gets no contour: it is hidden once the colour pass is done."""
    bpy.app.handlers.render_post.append(lambda *_: setattr(o, 'hide_render', True))
    return o


def paint():
    """Flat colour with transparency, both taken from the vertex colours."""
    m = bpy.data.materials.get('paint')
    if m:
        return m
    m = bpy.data.materials.new('paint')
    m.use_nodes = True
    n, link = m.node_tree.nodes, m.node_tree.links.new
    c, e, t, mix = (n.new('ShaderNode' + k) for k in ('VertexColor', 'Emission', 'BsdfTransparent', 'MixShader'))
    c.layer_name = 'c'
    link(c.outputs['Color'], e.inputs['Color'])
    link(c.outputs['Alpha'], mix.inputs[0])
    link(t.outputs[0], mix.inputs[1])
    link(e.outputs[0], mix.inputs[2])
    link(mix.outputs[0], n['Material Output'].inputs['Surface'])
    return m


def painted(verts, faces, colours):
    """Flat ground shape; `colours` holds one (hex, alpha) or ((hex, hex, mix), alpha) per vertex."""
    o = mesh(verts, faces, paint())
    layer = o.data.color_attributes.new('c', 'FLOAT_COLOR', 'POINT')
    for d, (c, a) in zip(layer.data, colours):
        if not isinstance(c, str):
            lo, hi = rgb(c[0]), rgb(c[1])
            c = [x + (y - x) * c[2] for x, y in zip(lo, hi)]
        else:
            c = rgb(c)
        d.color = (*c[:3], a)
    return no_ink(o)


def grid(point, n):
    """Vertices and faces of an n x n patch; `point(u, v)` with u, v in -0.5..0.5."""
    verts = [point(a / n - 0.5, b / n - 0.5) for a in range(n + 1) for b in range(n + 1)]
    faces = [(k, k + 1, k + n + 2, k + n + 1) for a in range(n) for k in range(a * (n + 1), a * (n + 1) + n)]
    return verts, faces


def rim(u, v, half, radius):
    """Distance inside (positive) the edge of a square with rounded corners, in tile units."""
    x, y = abs(u) - half + radius, abs(v) - half + radius
    return radius - math.hypot(max(x, 0), max(y, 0)) - min(max(x, y), 0)


def turf(colour, z=0.0):
    """Painted diamond; `colour(u, v)` gives (hex, alpha)."""
    verts, faces = grid(lambda u, v: iso(u, v) + Vector((0, 0, z)), 70)
    return painted(verts, faces, [colour(a / 70 - 0.5, b / 70 - 0.5) for a in range(71) for b in range(71)])


def shadow(du, dv, half, z=GROUND):
    """Flat darker turf under a bed or a pen, shifted away from the light."""
    turf(lambda u, v: ('#6f9f3c', 0.75 * smooth(0, 0.03, rim(u - du, v - dv, half, 0.1))), z)


def tuft(p, size=1.0, colour=TUFT):
    """Three fat blades of grass, painted flat."""
    for lean, h in ((-0.75, 0.75), (0.7, 0.85), (0.05, 1.2)):
        verts = []
        for t in (0, 0.35, 0.7, 1):
            x, w = lean * t * t + lean * 0.25, 0.2 * (1 - t ** 1.6) + 0.02
            verts += [Vector(p) + Vector(((x + s * w) * size, 0, h * t * size)) for s in (-1, 1)]
        painted(verts, [(i, i + 1, i + 3, i + 2) for i in (0, 2, 4)], [(colour, 1)] * 8)


def daisy(p, size=0.42, petal='#fffaea'):
    """Small flat flower facing the viewer."""
    c = Vector(p) + Vector((0, 0, 0.35))
    for i in range(5):
        a = TAU * i / 5 + 0.3
        no_ink(ball(c + Vector((math.cos(a), 0, math.sin(a))) * size * 0.6, (size * 0.42, 0.05, size * 0.42), mat(petal), seg=12))
    no_ink(ball(c + Vector((0, -0.1, 0)), size * 0.36, mat('#ffc93a'), seg=12))


def soil(wet):
    """Three fat furrows; their crests are where crops.py plants (v = -0.278, 0, 0.278)."""
    ink_width(0.7, 0.35)
    low, high = ('#2f170a', '#8d5831') if wet else ('#5e3515', '#d09c60')
    shadow(0.012, -0.012, 0.485)

    def place(u, v):
        x, y = 2 * u, 2 * v
        inside = 0.5 - max(abs(u), abs(v))
        row = 0.5 + 0.5 * math.cos(v / 0.31 * TAU)
        lump = noise.noise(Vector((u * 9, v * 5, 2))) + 0.55 * noise.noise(Vector((u * 21, v * 21, 5)))
        end = smooth(0, 0.10, 0.5 - abs(u))
        z = GROUND + 0.10 * smooth(0, 0.02, inside) + end * smooth(0, 0.05, 0.5 - abs(v)) * (0.68 * row + (0.10 + 0.2 * row) * lump)
        bulge = 1 + 0.035 * row * smooth(0.36, 0.5, abs(u))  # the ends of the furrows stick out a little
        p = iso(u * 0.92 * math.sqrt(1 - 0.2 * y ** 6) * bulge, v * 0.92 * math.sqrt(1 - 0.2 * x ** 6))
        return p + Vector((0, 0, z))

    soil_mat = mat(low, high)
    mesh(*grid(place, 120), soil_mat)
    for u, v, r in ((-0.33, 0.165, 0.45), (0.05, 0.17, 0.32), (0.28, 0.15, 0.42), (-0.12, -0.15, 0.4),
                    (-0.04, -0.17, 0.26), (0.22, -0.15, 0.3), (-0.37, -0.16, 0.26), (0.40, -0.15, 0.36)):
        ball(place(u, v) + Vector((0, 0, r * 0.3)), (r, r * 0.8, r * 0.75), soil_mat, (0, 0, j(3)))


def locked(variant):
    """An unopened plot is just meadow: a soft patch of turf that fades out before the edge."""
    turf(lambda u, v: ((GRASS, GRASS_LIGHT, 0.4), smooth(0.0, 0.22, rim(u, v, 0.48, 0.3))))
    for u, v, s in [((-0.18, 0.1, 1.1), (0.2, -0.05, 0.9)), ((0.1, 0.2, 1.1),), ((-0.05, -0.2, 0.9), (0.02, 0.18, 1.1))][variant]:
        tuft(iso(u, v), s)
    if variant == 1:
        daisy(iso(-0.18, -0.08))
        daisy(iso(-0.02, -0.14), 0.36)


def soil_next():
    turf(lambda u, v: ('#a9d466', 0.9 * smooth(0.0, 0.03, rim(u, v, 0.42, 0.04))))
    wood, plank, rope = mat('#8a5226', '#c08243'), mat('#b06f35', '#dca05a'), mat('#d9bd8a', '#f3e2bb')
    corners = [iso(u, v) for u, v in ((-0.42, -0.42), (0.42, -0.42), (0.42, 0.42), (-0.42, 0.42))]
    for a, b in zip(corners, corners[1:] + corners[:1]):
        tube([a, a + Vector((0, 0, 1.15))], [0.34, 0.3], wood, seg=14)
        tube([a.lerp(b, i / 12) + Vector((0, 0, 0.85 - 0.2 * math.sin(math.pi * i / 12))) for i in range(13)], 0.11, rope)
    old = everything()
    spot(1.3, 0.9, 1.7)
    box((0, 0.15, 2.1), (0.9, 0.6, 4.2), wood, 0.16)
    box((0.05, -0.3, 5.45), (5.6, 0.55, 1.75), plank, 0.3, (0, 0.03, 0))
    box((-0.05, -0.34, 3.7), (5.2, 0.55, 1.7), mat('#a4642e', '#d1934f'), 0.3, (0, -0.035, 0))
    steel, gold = mat('#a9b4bf', '#dfe6ec'), mat('#f0a21a', '#ffdc4e')
    arc = [Vector((0.78 * math.cos(a), -1.0, 5.2 + 0.95 * math.sin(a))) for a in [math.pi * i / 14 for i in range(15)]]
    tube([arc[0] - Vector((0, 0, 0.6))] + arc + [arc[-1] - Vector((0, 0, 0.6))], 0.25, steel, seg=14)
    box((0, -1.05, 4.1), (2.7, 0.8, 2.1), gold, 0.42)
    ball((0, -1.46, 4.35), (0.34, 0.12, 0.34), mat('#6b4023'))
    box((0, -1.46, 3.9), (0.26, 0.14, 0.75), mat('#6b4023'), 0.04)
    group([o for o in everything() if o not in old], (0, 0, 0), 0.10)


def spot(x, y, r):
    """Flat shadow of an upright thing."""
    verts = [(x, y, 0.03)] + [(x + r * math.cos(TAU * i / 40), y + r * 0.8 * math.sin(TAU * i / 40), 0.03) for i in range(40)]
    painted(verts, [(0, i + 1, (i + 1) % 40 + 1) for i in range(40)], [('#6f9f3c', 0.8)] * 41)


def pen():
    shadow(0.02, -0.02, 0.48, 0)

    def straw(u, v):
        patch = noise.noise(Vector((u * 2.6 + 3, v * 2.6, 4)))
        return ('#ecc974', '#f5da8e', smooth(-0.12, 0.10, patch)), 1

    verts, faces = grid(lambda u, v: iso(u * 0.93 - 0.015, v * 0.93 - 0.015) + Vector((0, 0, 0.02)), 90)
    painted(verts, faces, [straw(a / 90 - 0.5, b / 90 - 0.5) for a in range(91) for b in range(91)])
    for u, v, turn in ((-0.28, -0.10, 0.5), (0.02, -0.30, 2.5), (0.30, -0.18, 0.3), (-0.24, 0.30, 2.8), (0.26, 0.24, 0.6)):
        for k in (-1, 0, 1):  # a wisp of straw: three strokes side by side
            d = Vector((math.cos(turn + 0.2 * k), 2 * math.sin(turn + 0.2 * k), 0)) * (0.75 - 0.2 * abs(k))
            c = iso(u, v) + Vector((0.25 * k, 0.75 * k, 0.05))
            no_ink(tube([c - d, c, c + d], [0.04, 0.12, 0.04], mat('#dcb052')))
    wood, plank = mat('#8a5226', '#c08243'), mat('#b06f35', '#dca05a')
    for turn in (0, 1):
        at = (lambda t, k: iso(-k, t)) if turn else (lambda t, k: iso(t, -k))
        d = at(0.5, 0.45) - at(-0.5, 0.45)
        angle = math.atan2(d.y, d.x)
        for z, tilt in ((0.95, 0.025), (2.05, -0.02)):
            box(at(0, 0.44) + Vector((0, 0, z)), (d.length * 0.88, 0.3, 0.75), plank, 0.14, (0, tilt, angle))
        for t in (-0.44, 0, 0.44):
            if turn and t == -0.44:
                continue  # the corner post is shared
            box(at(t, 0.44) + Vector((0, 0, 1.5)), (0.9, 0.9, 3.0 + j(0.2)), wood, 0.24, (j(0.04), j(0.04), math.pi / 4 + j(0.1)))
        box(at(0, -0.445) + Vector((0, 0, 0.25)), (d.length * 0.9, 0.5, 0.5), plank, 0.16, (0, 0, angle))


def lawn():
    """Seamless meadow texture, 256 x 256 sprite pixels: everything wraps around the edges."""
    bpy.context.scene.cycles.use_denoising = False  # it discolours the outermost pixels, which shows as a seam
    w, d, n = 25.6, 51.2, 128

    def colour(u, v):
        s = sum(math.sin(TAU * (a * u + b * v) + f) for a, b, f in ((1, 0, 0.4), (1, 1, 2.1), (-1, 2, 4.0), (2, -1, 1.0)))
        return ((GRASS, GRASS_LIGHT, smooth(0.2, 1.8, s)) if s > 0 else (GRASS, GRASS_DARK, smooth(0.2, 1.8, -s))), 1

    verts, faces = grid(lambda u, v: (u * w * 1.1, v * d * 1.1, 0), n)
    painted(verts, faces, [colour((a / n - 0.5) * 1.1, (b / n - 0.5) * 1.1) for a in range(n + 1) for b in range(n + 1)])
    for x, y, s in ((-9, 17, 1.1), (4, 21, 0.9), (9.5, 6, 1.1), (-3, 3, 0.9), (-10, -9, 1.0), (5.5, -10, 1.1), (-2, -20, 1.0)):
        tuft((x, y, 0.1), s, '#82b549')


SPRITES = {
    'soil_dry': (lambda: soil(False), *TILE),
    'soil_wet': (lambda: soil(True), *TILE),
    'soil_locked': (lambda: locked(0), *TILE),
    'soil_locked_b': (lambda: locked(1), *TILE),
    'soil_locked_c': (lambda: locked(2), *TILE),
    'soil_next': (soil_next, *TILE),
    'pen': (pen, *TILE),
    'ground_grass': (lawn, (256, 256), (128, 128), (512, 512)),
}
