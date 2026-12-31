"""Export the two Blender exam scenes and bake their scan volumes for Godot."""

import json
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree


ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "models"
TARGETS = json.loads((MODELS / "targets.json").read_text(encoding="utf-8"))
ORGANS = [name.title().replace(" ", "") for name in TARGETS]
BODY = ("Torso", "Head", "Legs", "Tail")
CELL = 64


def surface(objects):
    vertices, faces = [], []
    for obj in objects:
        if not np.allclose(obj.matrix_local.to_3x3(), np.eye(3)):
            raise ValueError(f"Apply rotation and scale on {obj.name} before baking")
        mesh = obj.data
        offset = len(vertices)
        # glTF Y-up: the positive lateral axis is the patient's right.
        vertices.extend((v.co.x, v.co.z, -v.co.y) for v in mesh.vertices)
        if not offset:
            low = np.min(vertices, axis=0)
            high = np.max(vertices, axis=0)
        faces.extend(tuple(offset + i for i in face.vertices) for face in mesh.polygons)
    return BVHTree.FromPolygons(vertices, faces), low, high, min(v[0] for v in vertices) - 1


def bake(objects, block, bounds=None):
    tree, low, high, outside = surface(objects)
    if bounds is not None:
        low, high = bounds
    xs, ys, zs = [np.linspace(a, b, n) for a, b, n in zip(low, high, block.shape[::-1])]
    for k, z in enumerate(zs):
        for j, y in enumerate(ys):
            # Count surface crossings from outside, including concave lobes.
            hits = []
            start = outside
            while True:
                hit = tree.ray_cast((start, y, z), (1, 0, 0))[0]
                if hit is None:
                    break
                hits.append(hit.x)
                start = hit.x + 0.00001
            if len(hits) % 2:
                # A ray grazing a vertex can miss its exit. Use face orientation on this row.
                for i, x in enumerate(xs):
                    point = Vector((x, y, z))
                    nearest, normal, _, distance = tree.find_nearest(point)
                    block[k, j, i] = distance if normal.dot(point - nearest) >= 0 else -distance
            else:
                distances = [tree.find_nearest((x, y, z))[3] for x in xs]
                inside = np.searchsorted(hits, xs) % 2 == 1
                block[k, j] = np.where(inside, np.negative(distances), distances)
    if block.min() >= 0:
        raise ValueError(f"No interior found for {objects[0].name}")
    # Distance is 0 at the deepest interior, 1 at the surface, 2 in free space.
    block[:] = np.clip(0.5 - 0.5 * block / block.min(), 0, 1)
    return low, high


def export_fields(scene, name):
    # A 4x4x2 atlas. The final two cells hold the longer torso.
    if len(ORGANS) != 30 or set(ORGANS) != {part.name for part in scene.objects["Organs"].children}:
        raise ValueError(f"{name}: scan targets and organ meshes do not match")
    field = np.empty((CELL * 2, CELL * 4, CELL * 4), dtype=np.float32)
    for i, organ in enumerate(ORGANS):
        z, y, x = ((i >> bit & 3) * CELL for bit in (4, 2, 0))
        block = field[z:z+CELL, y:y+CELL, x:x+CELL]
        bounds = bake([scene.objects[organ]], block)
        if organ == "Heart":
            # Reserve the inner 68% of the value range for the four blood pools.
            chambers = np.empty_like(block)
            bake([scene.objects["Chambers"]], chambers, bounds)
            block[:] = np.maximum(block, np.minimum(0.41, 0.68 * chambers))
    bake([scene.objects[part] for part in BODY], field[CELL:, 3*CELL:, 2*CELL:])

    # Store the 128 slices losslessly in a single grayscale image.
    sheet = field.reshape(8, 16, 256, 256).transpose(0, 2, 1, 3).reshape(2048, 4096)
    image = bpy.data.images.new("Scan fields", 4096, 2048, float_buffer=True, is_data=True)
    pixels = np.ones((*sheet.shape, 4), dtype=np.float32)
    pixels[:, :, :3] = sheet[::-1, :, None]
    image.pixels.foreach_set(pixels.ravel())
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "BW"
    scene.render.image_settings.color_depth = "8"
    scene.view_settings.view_transform = "Raw"
    image.save_render(str(MODELS / f"{name}_fields.png"), scene=scene)


def export_patient(name):
    source = ROOT / "art" / "patients" / f"{name}.blend"
    bpy.ops.wm.open_mainfile(filepath=str(source), use_scripts=False)
    scene = bpy.context.scene
    scene.frame_set(1)
    export_fields(scene, name.lower())
    bpy.data.objects.remove(scene.objects["Chambers"], do_unlink=True)

    # Keep the high-resolution maps in the master, not in the web download.
    material = scene.objects["Torso"].data.materials[0]
    nodes = material.node_tree.nodes
    for node in list(nodes):
        if node.type == "TEX_IMAGE":
            if node.image.name.endswith("_diffuse"):
                node.image.scale(1024, 1024)
            else:
                nodes.remove(node)
        elif node.type in ("NORMAL_MAP", "SEPARATE_COLOR"):
            nodes.remove(node)
    shader = nodes.get("Principled BSDF")
    shader.inputs["Metallic"].default_value = 0.0
    shader.inputs["Roughness"].default_value = 0.85
    bpy.ops.export_scene.gltf(
        filepath=str(MODELS / f"{name.lower()}.glb"), export_format="GLB",
        export_image_format="JPEG", export_jpeg_quality=90, export_animations=False, export_morph=False,
        export_current_frame=True,
    )


for patient in ("Dog", "Cat"):
    export_patient(patient)
