"""Build editable Blender masters and Godot-ready GLBs from hand-shaped sections."""

import json
import sys
from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "models"
FORM = json.loads((MODELS / "collie.json").read_text())
INK, SLATE, PEARL = "171b25", "373d49", "f7f3e7"
objects = []


def smooth(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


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
    for i, point in enumerate(points):
        tint = paint(*point) if callable(paint) else paint
        colors.data[i].color_srgb = (*[c / 255 for c in bytes.fromhex(tint)], 1)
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


def torso():
    rings = []
    for i in range(81):
        angle = pi * (.001 + .998*i/80)
        x = -FORM["half_length"] * cos(angle)
        rib = Vector(FORM["chest"]).lerp(Vector(FORM["waist"]), smooth(-.55, .85, x))
        y, height, width = rib.lerp(Vector(FORM["hips"]), smooth(.85, 1.75, x))
        rings.append([(x, y+height*sin(angle)*cos(tau*j/64), width*sin(angle)*sin(tau*j/64))
                      for j in range(64)])

    def coat(x, y, z):
        edge = .045*sin(z*36 + y*6) + .015*cos(z*81)
        if x < -1.32 + .55*y + edge or (y > .27 and abs(z) < .24 + edge - .13*x):
            return PEARL
        if y > .14 and abs(z) < .41 + edge - .09*x:
            return "d6d2cc"
        return SLATE if sin(40*z+3*x) + sin(27*y-2*x) > 1.44 else "242935"

    surface("Torso", rings, coat)


def eye(side):
    center = Vector((-3.18, .377, .293*side))
    normal = Vector((-.46, .69, .56*side)).normalized()
    up = Vector((.69, .46, 0)).normalized()
    across = up.cross(normal) * side
    rings = []
    for i in range(25):
        u = (i - 12) / 12
        radius = max(.001, 1 - u*u)
        mid = center + across * (.105*u) + up * (.012*u) - normal * (.012*u*u)
        rings.append([mid + up * (.049*radius*cos(tau*j/20))
                      + normal * (.021*radius*sin(tau*j/20)) for j in range(20)])
    surface("Eyelids", rings, "131319")
    for name, offset, size, tint in [
        ("Iris", (0, 0, .019), (.043, .037, .009), "805032"),
        ("Pupil", (-.004, 0, .026), (.027, .029, .006), "101118"),
        ("Reflection", (-.014, .016, .032), (.009, .008, .004), "fffcf0"),
    ]:
        oval(name, 0, 0, 0, *size, tint)
        for vertex in objects[-1].data.vertices:
            x, z, y = vertex.co
            p = center + across*(side*x+offset[0]) + up*(y+offset[1]) + normal*(-z+offset[2])
            vertex.co = (p.x, -p.z, p.y)


def cushion_height(x, z):
    return -.84 + .21 * sqrt(max(0, 1 - ((x + 2.8) / 1.03)**2 - (z / 1.38)**2))


def head():
    loft("Ruff", 0, [(-2.94,-.1,0,.28,.34),(-2.48,-.04,0,.51,.53),
                     (-1.96,-.06,0,.62,.66),(-1.63,0,0,.46,.49)], PEARL)

    fixed = len(objects)

    def blaze(x, y, z):
        stripe = .09 + .085*cos(5*(x+3.14)) + .012*sin(x*52)
        if x < -3.38 + .17*y or (abs(z) < stripe and y > 0) or y < -.48:
            return PEARL
        return INK if abs(z) > .36 or y < .16 else SLATE

    loft("Skull", 0, [(-3.94,.38,0,.07,.15),(-3.81,.31,0,.19,.25),
         (-3.52,.19,0,.27,.32),(-3.31,.08,0,.34,.4),(-3.13,-.04,0,.54,.5),
         (-2.88,-.095,0,.57,.56),(-2.63,-.12,0,.48,.48),(-2.4,-.17,0,.21,.26)], blaze, 56, 8)
    loft("Nose", 0, [(-4.015,.45,0,.045,.09),(-3.98,.46,0,.098,.151),
                      (-3.89,.455,0,.105,.16),(-3.835,.437,0,.073,.114)], "26242b", power=.76)
    loft("Chin", 0, [(-3.88,.265,0,.045,.11),(-3.72,.153,0,.087,.214),
                     (-3.48,.004,0,.143,.27),(-3.22,-.187,0,.191,.34),
                     (-2.95,-.29,0,.174,.35),(-2.65,-.24,0,.14,.28)], PEARL)
    for side in (-1, 1):
        oval("Nostril",-3.971,.529,.081*side,.04,.021,.044,"090910")
        loft("Lip",0,[(-3.92,.31,.17*side,.008,.009),(-3.81,.27,.245*side,.014,.013),
                      (-3.66,.221,.289*side,.014,.014),(-3.55,.153,.319*side,.013,.013),
                      (-3.39,.085,.373*side,.005,.006)], INK, 8)
        for i in range(4):
            oval("Freckle",-3.78+i*.064,.385-.021*(i%2),side*(.231+i*.015),.014,.013,.013,"574e50")
        eye(side)
        loft("Brow",0,[(-3.15,.361,.365*side,.006,.01),(-3.08,.396,.33*side,.024,.045),
                       (-2.99,.338,.39*side,.009,.02)], "393946", 12)
    # The skull is authored upright. In dorsal recumbency the chin faces up.
    pivot = Vector((-2.89, 0, -.095))
    turn = Matrix.Rotation(.92, 3, "Y") @ Matrix.Rotation(pi-.19, 3, "X")
    for part in objects[fixed:]:
        for vertex in part.data.vertices:
            p = vertex.co.copy()
            p.z -= .39 * smooth(3.14, 3.98, -p.x)
            vertex.co = pivot + turn @ (p - pivot)
    gap = min(v.co.z - cushion_height(v.co.x, -v.co.y)
              for v in objects[fixed].data.vertices)
    for part in objects[fixed:]:
        for vertex in part.data.vertices:
            vertex.co.z -= gap
    for side in (-1, 1):
        loft("Ear",2,[(-2.85,-.28,.31*side,.28,.15),(-2.86,-.49,.56*side,.335,.16),
             (-2.92,-.575,.82*side,.267,.104),(-3.09,-.65,1.055*side,.119,.062),
             (-3.19,-.707,1.12*side,.014,.017)], INK)
        loft("Ear lining",2,[(-2.88,-.321,.503*side,.047,.015),(-2.88,-.385,.68*side,.181,.026),
             (-2.99,-.505,.888*side,.112,.024),(-3.097,-.585,1.01*side,.01,.014)],"754f58")
        for i in range(6):
            x = -2.62 + i*.148
            loft("Feather",2,[(x,.02,.29*side,.21,.25),(x+.1,-.014,.52*side,.14,.16),
                 (x+.29,-.17,(.72+.06*sin(i*2))*side,.004,.009)], PEARL, 12, 3)


def limbs():
    for s in (-1, 1):
        for e in (-1, 1):
            rear = e > 0
            x = 1.44 if rear else -1.49
            paw = 2.45 if rear else -2.54
            loft("Haunch" if rear else "Foreleg",2,[
                (x,-.16,s*.38,.42,.4),(x,-.14,s*.7,.49 if rear else .35,.4),
                (x-.16,.06,s*.97,.33 if rear else .255,.27),
                (x-.16,.15,s*1.1,.211,.185),(x-.16,.15,s*1.21,.1,.1)], INK)
            loft("Sock",0,[(x-.16-e*.14,.12,s*1.07,.115,.11),
                 (x-.16,.15,s*1.1,.186,.182),(paw-e*.52,.21,s*1.25,.137,.14),
                 (paw-e*.19,.285,s*1.34,.129,.128),(paw,.32,s*1.38,.13,.13)],
                 lambda x,y,z: PEARL if abs(x)>1.94+.04*sin(25*z) else INK)
            oval("Paw",paw,.34,1.38*s,.26,.157,.209,PEARL)
            oval("Pad",paw,.486,1.38*s,.127,.025,.137,"463840")
            for t in (-1.5,-.5,.5,1.5):
                toe = paw + e*(.235-.044*abs(t))
                oval("Toe",toe,.357,1.38*s+t*.102,.136,.108,.072,PEARL)
                oval("Toe pad",toe,.452,1.38*s+t*.102,.068,.019,.043,"57434b")


def tail():
    loft("Plume",0,[(1.55,-.41,0,.13,.123),(2.08,-.59,.016,.195,.21),
         (2.58,-.58,.105,.233,.252),(3.04,-.575,.308,.205,.246),
         (3.38,-.534,.52,.144,.175),(3.65,-.46,.59,.011,.013)],
         lambda x,y,z: PEARL if x>3.07+.092*sin(32*z) else SLATE)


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


build("collie", [("Torso", torso), ("Head", head), ("Legs", limbs), ("Tail", tail)])
if "--collie-only" not in sys.argv:
    build("convex", [("Lens", lens), ("Grip", convex)])
