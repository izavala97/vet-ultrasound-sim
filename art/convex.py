"""Build the editable convex probe and its Godot-ready GLB."""

from math import cos, pi, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "models"
objects = []


def surface(name, rings, paint):
    count = len(rings[0])
    points = [p for ring in rings for p in ring]
    faces = [tuple(range(count)), tuple(range(len(points) - count, len(points)))]
    for k in range(0, len(points) - count, count):
        for i in range(count):
            a, b = k + i, k + (i + 1) % count
            faces.append((a, b, b + count, a + count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in points], [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    colors = mesh.color_attributes.new(name="Coat", type="BYTE_COLOR", domain="POINT")
    tint = (*[c / 255 for c in bytes.fromhex(paint)], 1)
    for vertex in colors.data:
        vertex.color_srgb = tint
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    objects.append(obj)


def loft(name, axis, controls, paint, sides=24, steps=4, power=1):
    # Each station is (x, y, z, radius along next axis, radius along last axis).
    knots = [Vector(c) for c in controls]
    rings = []
    for n in range((len(knots) - 1) * steps + 1):
        j = min(n // steps, len(knots) - 2)
        t = n / steps - j
        a, b, c, d = [knots[min(max(i, 0), len(knots) - 1)] for i in range(j - 1, j + 3)]
        v = b + .5 * t * ((c - a) + t * ((2*a - 5*b + 4*c - d) + t * (3*(b-c) + d-a)))
        ring = []
        for i in range(sides):
            p = list(v[:3])
            for offset, f in enumerate((cos, sin)):
                u = f(tau * i / sides)
                p[(axis + offset + 1) % 3] += max(.001, v[3 + offset]) * u * max(abs(u), 1e-8)**(power - 1)
            ring.append(p)
        rings.append(ring)
    surface(name, rings, paint)


def oval(name, x, y, z, rx, ry, rz, tint):
    loft(name, 0, [(x-rx*cos(t), y, z, ry*sin(t), rz*sin(t))
                   for t in [pi*i/10 for i in range(11)]], tint, 16, 1)


def shell(name, stations, color):
    loft(name,1,[(0,y,0,z,x) for y,x,z in stations],color,40,3,.72)


def lens():
    shell("Lens",[(0,.002,.05),(.009,.085,.083),(.035,.162,.097),
                  (.078,.234,.109),(.112,.27,.11)],"253244")


def convex():
    shell("Handle",[(.107,.269,.111),(.138,.28,.122),(.225,.269,.123),
                    (.367,.186,.114),(.516,.136,.102),(.807,.132,.098),
                    (1.007,.11,.092),(1.08,.071,.067)],"e4ebee")
    shell("Seal",[(.123,.28,.124),(.14,.284,.126),(.157,.281,.125)],"5a7384")
    shell("Grip",[(.46,.151,.108),(.53,.138,.107),(.77,.137,.103),(.825,.132,.1)],"306377")
    for i in range(5):
        y = .548+i*.049
        shell("Rib",[(y,.135,.104),(y+.009,.14,.109),(y+.018,.134,.103)],"50899a")
    shell("Boot",[(1.035,.096,.083),(1.092,.077,.07),(1.25,.042,.042)],"344958")
    for i in range(4):
        y = 1.085+i*.034
        r = .081-i*.007
        shell("Flex",[(y,r,r*.91),(y+.012,r+.003,r*.95),(y+.02,r-.005,r*.87)],"597380")
    oval("Marker",-.254,.233,0,.034,.045,.045,"00ffd2")


def build(name, groups):
    global material
    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = bpy.data.materials.new("Paint")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .74
    color = nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Coat"
    material.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    for group, draw in groups:
        objects.clear()
        draw()
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        objects[0].name = group
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "art" / (name + "_base.blend")), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(MODELS / (name + ".glb")), export_format="GLB",
                              export_vertex_color="ACTIVE", export_animations=False)


build("convex", [("Lens", lens), ("Grip", convex)])
