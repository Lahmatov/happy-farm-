"""Modelling and rendering helpers for the sprite pipeline (Blender as a Python module).

Units: 1 Blender unit = 10 sprite pixels of the 128x128 tile canvas. The camera is orthographic,
looks along +Y and is raised 30 degrees, which makes the projection exactly 2:1:
    screen right = X,  screen up = Y * 0.5 + Z * 0.866
so a tile is a square turned by 45 degrees, with corners at distance 6.2 from its centre.
"""
import math
import os
import random

import bpy  # must come first: it provides bmesh and mathutils
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageFilter

UP = math.cos(math.radians(30))  # sprite pixels (x10) per unit of height
HALF = 6.2  # half diagonal of a tile
rnd = random.Random(1)


def ground(dx, dy):
    """Ground point for an offset in sprite pixels from the tile centre (dy grows downwards)."""
    return Vector((dx / 10, -dy / 5, 0))


def iso(u, v):
    """Tile coordinates (-0.5..0.5 along the two edges) to a ground point."""
    return Vector(((u - v) * HALF, -(u + v) * HALF, 0))


# ------------------------------------------------------------------ scene and render


def reset(seed=1):
    global _mats
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats = {}
    rnd.seed(seed)
    ink_width()
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = int(os.environ.get('SAMPLES', 96))
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 6
    s.cycles.transparent_max_bounces = 8
    s.cycles.seed = 3
    s.render.film_transparent = True
    s.view_settings.view_transform = 'Standard'
    s.render.image_settings.file_format = 'PNG'
    s.render.image_settings.color_mode = 'RGBA'
    s.render.image_settings.compression = 100
    w = bpy.data.worlds.new('w')
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.78, 0.88, 1.0, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 0.75
    # Warm key light from the upper left: shadows fall to the right on every sprite.
    _sun((-0.75, -0.62, 1.05), 2.5, (1.0, 0.95, 0.84), 2)
    _sun((0.9, -0.8, 0.5), 0.35, (0.80, 0.84, 1.0), 60)


def _sun(frm, energy, color, angle):
    d = bpy.data.lights.new('sun', 'SUN')
    d.energy, d.color, d.angle = energy, color, math.radians(angle)
    o = bpy.data.objects.new('sun', d)
    o.rotation_euler = Vector(frm).to_track_quat('Z', 'Y').to_euler()
    bpy.context.collection.objects.link(o)


def render(path, canvas=(128, 128), anchor=(64, 88), px=(512, 512)):
    """Renders the scene so that the world origin lands on `anchor` of a `canvas` (sprite pixels)."""
    s = bpy.context.scene
    cam = bpy.data.cameras.new('cam')
    cam.type = 'ORTHO'
    cam.ortho_scale = max(canvas) / 10
    cam.clip_end = 400
    o = bpy.data.objects.new('cam', cam)
    o.rotation_euler = (math.radians(60), 0, 0)
    up, back = Vector((0, 0.5, UP)), Vector((0, -UP, 0.5))
    o.location = Vector(((canvas[0] / 2 - anchor[0]) / 10, 0, 0)) + up * ((anchor[1] - canvas[1] / 2) / 10) + back * 150
    bpy.context.collection.objects.link(o)
    s.camera = o
    s.render.resolution_x, s.render.resolution_y = px
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    clean_shadow(path)
    ink(path, px[0] / canvas[0])


def clean_shadow(path, floor=0.16):
    """The shadow catcher leaves a faint veil everywhere; drop it so that shadows end softly."""
    im = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32)
    a = im[..., 3] / 255
    im[..., 3] = np.clip((a - floor) / (1 - floor), 0, 1) * 255
    im[im[..., 3] < 1] = 0
    Image.fromarray(im.round().astype(np.uint8), 'RGBA').save(path, optimize=True)


def shadow_catcher(size=HALF, round_=False):
    """Invisible ground that keeps only the shadows, so layers sit on whatever is drawn below."""
    if round_:
        bpy.ops.mesh.primitive_circle_add(vertices=64, radius=size, fill_type='NGON')
    else:
        bpy.ops.mesh.primitive_circle_add(vertices=4, radius=size, fill_type='NGON')
    o = bpy.context.object
    o.is_shadow_catcher = True
    return o


# ------------------------------------------------------------------ materials

_mats = {}


def rgb(h):
    """'#rrggbb' (sRGB) to the linear RGBA Blender expects."""
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c) + (1,)


def mat(low, high=None, rough=0.55, coat=0.0, noise=0.0, scale=1.0, sss=0.0, rib=None, glow=0.0, metal=0.0, bump=0.0):
    """Plastic-soft material. `low`..`high` is a vertical gradient over the object; `noise` breaks
    it up; `rib` lightens the middle of a leaf (needs the UVs made by `leaf`)."""
    key = (low, high, rough, coat, noise, scale, sss, rib, glow, metal, bump)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new('m')
    m.use_nodes = True
    nt = m.node_tree
    n, link = nt.nodes, nt.links.new
    b = n['Principled BSDF']
    b.inputs['Roughness'].default_value = rough
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Coat Roughness'].default_value = 0.12
    b.inputs['Metallic'].default_value = metal
    if sss:
        b.inputs['Subsurface Weight'].default_value = sss
        b.inputs['Subsurface Radius'].default_value = (0.5, 0.35, 0.2)
        b.inputs['Subsurface Scale'].default_value = 0.5
    ramp = n.new('ShaderNodeMix')
    ramp.data_type = 'RGBA'
    ramp.inputs['A'].default_value = rgb(low)
    ramp.inputs['B'].default_value = rgb(high or low)
    tc = n.new('ShaderNodeTexCoord')
    sep = n.new('ShaderNodeSeparateXYZ')
    link(tc.outputs['Generated'], sep.inputs[0])
    fac = sep.outputs['Z']
    tex = None
    if noise or bump:
        tex = n.new('ShaderNodeTexNoise')
        tex.inputs['Scale'].default_value = scale
        tex.inputs['Detail'].default_value = 4
        geo = n.new('ShaderNodeNewGeometry')
        link(geo.outputs['Position'], tex.inputs['Vector'])
    if noise:
        add = n.new('ShaderNodeMath')
        add.operation = 'MULTIPLY_ADD'
        add.use_clamp = True
        sub = n.new('ShaderNodeMath')
        sub.operation = 'SUBTRACT'
        sub.inputs[1].default_value = 0.5
        link(tex.outputs[0], sub.inputs[0])
        link(sub.outputs[0], add.inputs[0])
        add.inputs[1].default_value = noise * 3
        link(fac, add.inputs[2])
        fac = add.outputs[0]
    link(fac, ramp.inputs['Factor'])
    out = ramp.outputs['Result']
    if rib:
        uv = n.new('ShaderNodeSeparateXYZ')
        link(tc.outputs['UV'], uv.inputs[0])
        r = n.new('ShaderNodeMapRange')
        r.inputs[1].default_value, r.inputs[2].default_value = 0.05, 0.20
        r.inputs[3].default_value, r.inputs[4].default_value = 0.8, 0.0
        link(uv.outputs['X'], r.inputs[0])
        mx = n.new('ShaderNodeMix')
        mx.data_type = 'RGBA'
        link(r.outputs[0], mx.inputs['Factor'])
        link(out, mx.inputs['A'])
        mx.inputs['B'].default_value = rgb(rib)
        out = mx.outputs['Result']
    if not metal and not glow:
        t = n.new('ShaderNodeBsdfToon')
        t.inputs['Size'].default_value, t.inputs['Smooth'].default_value = 0.78, 0.06
        link(out, t.inputs['Color'])
        d = n.new('ShaderNodeBsdfDiffuse')
        link(out, d.inputs['Color'])
        ms = n.new('ShaderNodeMixShader')
        ms.inputs[0].default_value = 0.35
        link(t.outputs[0], ms.inputs[1])
        link(d.outputs[0], ms.inputs[2])
        if coat:
            g = n.new('ShaderNodeBsdfToon')
            g.component = 'GLOSSY'
            g.inputs['Size'].default_value, g.inputs['Smooth'].default_value = 0.12, 0.02
            m2 = n.new('ShaderNodeMixShader')
            m2.inputs[0].default_value = 0.10
            link(ms.outputs[0], m2.inputs[1])
            link(g.outputs[0], m2.inputs[2])
            ms = m2
        # A little own light keeps the shaded side coloured instead of black.
        em = n.new('ShaderNodeEmission')
        em.inputs['Strength'].default_value = 0.14
        link(out, em.inputs['Color'])
        add2 = n.new('ShaderNodeAddShader')
        link(ms.outputs[0], add2.inputs[0])
        link(em.outputs[0], add2.inputs[1])
        link(add2.outputs[0], n['Material Output'].inputs['Surface'])
    link(out, b.inputs['Base Color'])
    if bump:
        bn = n.new('ShaderNodeBump')
        bn.inputs['Strength'].default_value = bump
        bn.inputs['Distance'].default_value = 0.2
        link(tex.outputs[0], bn.inputs['Height'])
        link(bn.outputs[0], b.inputs['Normal'])
    if glow:
        link(out, b.inputs['Emission Color'])
        b.inputs['Emission Strength'].default_value = glow
    _mats[key] = m
    return m


# ------------------------------------------------------------------ geometry


def mesh(verts, faces, material, uvs=None, smooth=True, loc=(0, 0, 0)):
    me = bpy.data.meshes.new('o')
    me.from_pydata([tuple(v) for v in verts], [], faces)
    if uvs:
        layer = me.uv_layers.new()
        for poly in me.polygons:
            for li in poly.loop_indices:
                layer.data[li].uv = uvs[me.loops[li].vertex_index]
    if smooth:
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    me.materials.append(material)
    o = bpy.data.objects.new('o', me)
    o.location = loc
    bpy.context.collection.objects.link(o)
    return o


_ball = None


def ball(loc, r, material, rot=(0, 0, 0), seg=28):
    """Sphere or ellipsoid; `r` is a number or (rx, ry, rz)."""
    r = (r, r, r) if isinstance(r, (int, float)) else r
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(8, seg // 2), radius=1)
    me = bpy.data.meshes.new('b')
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    me.materials.append(material)
    o = bpy.data.objects.new('b', me)
    o.location, o.scale, o.rotation_euler = loc, r, rot
    bpy.context.collection.objects.link(o)
    return o


def box(loc, size, material, bevel=0.1, rot=(0, 0, 0)):
    x, y, z = (s / 2 for s in size)
    v = [(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    fc = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    o = mesh(v, fc, material, smooth=False, loc=loc)
    o.rotation_euler = rot
    if bevel:
        md = o.modifiers.new('b', 'BEVEL')
        md.width, md.segments = bevel, 3
        md.harden_normals = False
        o.data.polygons.foreach_set('use_smooth', [True] * 6)
        o.modifiers.new('w', 'WEIGHTED_NORMAL')
    return o


def tube(points, radii, material, seg=10):
    """Round tube through `points`; `radii` is one number or one per point."""
    pts = [Vector(p) for p in points]
    if isinstance(radii, (int, float)):
        radii = [radii] * len(pts)
    verts, faces = [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(Vector((0.3, 0.9, 0.1))).normalized()
        b = d.cross(a)
        for k in range(seg):
            t = 2 * math.pi * k / seg
            verts.append(p + (a * math.cos(t) + b * math.sin(t)) * radii[i])
    for i in range(len(pts) - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            faces.append((i * seg + k, i * seg + k2, (i + 1) * seg + k2, (i + 1) * seg + k))
    faces.append(tuple(range(seg)))
    faces.append(tuple(range((len(pts) - 1) * seg, len(pts) * seg)))
    return mesh(verts, faces, material)


def leaf(base, az, length, width, material, rise=1.2, droop=1.6, ruffle=0.0, fold=0.25, teeth=0.0, tip=0.8, n=14):
    """A leaf growing from `base` towards azimuth `az`: starts at angle `rise` above the ground and
    bends down by `droop` radians along its length. Returns the tip position."""
    base = Vector(base)
    out = Vector((math.cos(az), math.sin(az), 0))
    side = Vector((-math.sin(az), math.cos(az), 0))
    verts, uvs, faces = [], [], []
    p, m = base.copy(), 6
    for i in range(n + 1):
        t = i / n
        ang = rise - droop * t
        d = out * math.cos(ang) + Vector((0, 0, math.sin(ang)))
        nrm = Vector((0, 0, math.cos(ang))) - out * math.sin(ang)
        if i:
            p = p + d * (length / n)
        w = width * (math.sin(math.pi * min(1, t ** tip)) ** 0.75 if 0 < t < 1 else 0.02) + 0.01
        if teeth and i % 2:
            w *= 1 - teeth
        for j in range(m + 1):
            s = j / m * 2 - 1
            wave = ruffle * width * math.sin(t * 17 + s * 2) * abs(s)
            verts.append(p + side * (s * w) + nrm * (abs(s) * w * fold + wave))
            uvs.append((abs(s), t))
    for i in range(n):
        for j in range(m):
            a = i * (m + 1) + j
            faces.append((a, a + 1, a + m + 2, a + m + 1))
    mesh(verts, faces, material, uvs)
    return p


def fuse(objs, material, voxel=0.12, smooth=8):
    """Melts overlapping balls into one soft body."""
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    r = o.modifiers.new('r', 'REMESH')
    r.mode, r.voxel_size, r.use_smooth_shade = 'VOXEL', voxel, True
    s = o.modifiers.new('s', 'SMOOTH')
    s.factor, s.iterations = 0.5, smooth
    o.data.materials.clear()
    o.data.materials.append(material)
    return o


def group(objs, loc=(0, 0, 0), rot_z=0.0, scale=1.0):
    """Moves a finished model as a whole."""
    m = Matrix.Translation(loc) @ Matrix.Rotation(rot_z, 4, 'Z') @ Matrix.Scale(scale, 4)
    bpy.context.view_layer.update()
    for o in objs:
        o.matrix_world = m @ o.matrix_world


def everything():
    return [o for o in bpy.context.scene.objects if o.type == 'MESH']


def j(a):
    """Random jitter in -a..a."""
    return rnd.uniform(-a, a)



# ------------------------------------------------------------------ ink lines

INK = '#4a2a16'
_ink = {'outer': 0.9, 'crease': 0.75}


def ink_width(outer=0.9, crease=0.75):
    """Call from a builder: contour width in sprite pixels and strength of the inner lines.
    Zero switches a line off (soft ground has no contour). `reset` restores the defaults."""
    _ink.update(outer=outer, crease=crease)


def ink(path, k):
    """Draws dark brown lines over a render: a thick one around the silhouette and thin ones at
    creases, found in a second render that shows only the surface direction. `k` = pixels per unit."""
    s = bpy.context.scene
    m = bpy.data.materials.new('normals')
    m.use_nodes = True
    n, link = m.node_tree.nodes, m.node_tree.links.new
    e, g, v = n.new('ShaderNodeEmission'), n.new('ShaderNodeNewGeometry'), n.new('ShaderNodeVectorMath')
    v.operation = 'MULTIPLY_ADD'
    v.inputs[1].default_value = v.inputs[2].default_value = (0.5, 0.5, 0.5)
    link(g.outputs['Normal'], v.inputs[0])
    link(v.outputs[0], e.inputs[0])
    link(e.outputs[0], n['Material Output'].inputs['Surface'])
    for o in everything():
        if o.is_shadow_catcher:  # still hides what is under the ground
            o.is_shadow_catcher, o.is_holdout = False, True
    bpy.context.view_layer.material_override = m
    s.cycles.samples, s.cycles.use_denoising = 16, False
    s.render.filepath = path + '.normals.png'
    bpy.ops.render.render(write_still=True)
    nm = np.asarray(Image.open(s.render.filepath).convert('RGBA')).astype(np.float32) / 255
    os.remove(s.render.filepath)

    def filtered(x, f):
        return np.asarray(Image.fromarray((np.clip(x, 0, 1) * 255).astype(np.uint8)).filter(f)).astype(np.float32) / 255

    solid = nm[..., 3]
    outer = np.zeros_like(solid)
    if _ink['outer']:
        outer = filtered(filtered(solid, ImageFilter.MaxFilter(2 * max(1, round(_ink['outer'] * k)) + 1)), ImageFilter.GaussianBlur(1.0))
    nr = nm[..., :3] * solid[..., None]
    edge = sum(np.abs(np.roll(nr, 1, ax) - np.roll(nr, -1, ax)).sum(-1) for ax in (0, 1))
    crease = (filtered((edge - 0.75) * 1.6, ImageFilter.GaussianBlur(0.8)) * _ink['crease'] * solid)[..., None]
    im = np.asarray(Image.open(path)).astype(np.float32) / 255
    line = np.array([int(INK[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    behind = line * outer[..., None] + im[..., :3] * (1 - outer[..., None])
    rgb_ = im[..., :3] * solid[..., None] + behind * (1 - solid[..., None])
    rgb_ = rgb_ * (1 - 0.65 * crease) + line * 0.15 * crease
    alpha = np.maximum(outer + im[..., 3] * (1 - outer), im[..., 3])
    Image.fromarray((np.clip(np.dstack([rgb_, alpha]), 0, 1) * 255).round().astype(np.uint8), 'RGBA').save(path, optimize=True)
