# Patient models and anatomy

The simulator has two patients: a **15 kg dog** and a **4 kg cat**. These are illustrative builds, not a clinical model of body mass. Both use 10 simulated centimeters per Godot unit. Their proportions and internal anatomy differ; the cat is not a uniformly scaled dog. The top camera spans 106 cm at rest, and the 10 cm reference and probe do not change when switching patients.

![Patient and anatomy previews](../art/patients/Patients.png)

See [sources, modifications and licenses](../art/SOURCES.md). The Blender masters are excluded from Godot. The runtime models use the GLBs, scan images and their import settings in `models/`; no Blender, MCP or access to asset websites is needed to run or export the game.

## Editing the patients

Open [Dog.blend](../art/patients/Dog.blend) or [Cat.blend](../art/patients/Cat.blend) in Blender 5.3. Use Material Preview to see the packed coat. Hide the `Body` collection and press **Space** over the timeline to preview the animated `Anatomy` collection. The 550-frame study runs at 25 fps. Work at frame 1 for the resting pose. Inspect `Heart/Chambers` by hiding the heart shell. The four separate cavities are baked into the heart's scan field, not rendered as an additional target.

The 30 direct children of `Organs` use the [target names](../models/targets.json) in PascalCase. Their origins are guided landmarks inside the meshes, not necessarily the box centers. Keep the target order stable: the material classifications and the packed field layout use these indices. Keep the `Organs` collection's keyframes aligned with geometry edits. The game runs its own copy of the motion, not the Blender timeline.

Keep `Torso`, `Head`, `Legs` and `Tail` at the shared origin, with matching edges and outward normals. Together they form one closed surface. Apply mesh rotations and scales, keep the `Organs` parent at identity, and keep the scan area clear of the limbs. Godot X increases toward the tail, Y points up from the table, and Z points to patient right; Blender coordinates are `(x, -z, y)`.

Save changes to the masters, then run from the project root:

```powershell
& 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe' -b --factory-startup --disable-autoexec --python-exit-code 1 --python art\export_patients.py
```

This rebuilds both GLBs and both `*_fields.png` images without saving over the masters. Keep the scan sheets imported as **Image** (lossless 8-bit grayscale), not as color textures. The GLB import settings use mesh compression, automatic levels of detail and Basis Universal coat textures. Do not enable animation import, baked lighting or duplicate shadow meshes. Blender retains the full-resolution maps and preview actions.

Reimport in Godot and run the [simulator checks](development.md#verification). Moving or scaling an organ along its axes in Godot moves its field too, but sculpting, rotating or changing the topology requires a new bake.

## How the scan is registered

The probe contacts the actual torso triangles. The exporter packs 30 separate 64³ fields and a double-width body field into a 4 × 4 × 2 grid. The resulting 256 × 256 × 128 volume is stored as 128 slices on a 16 × 8 sheet. Each field spans its mesh's local bounding box. The 3D beam and scan share `scripts/section.gdshaderinc`; cursor labels sample the same data in `scripts/patient.gd`. A normalized distance of 1 marks the surface. Values below 0.68 in the heart field mark the four blood pools. Renal and digestive wall bands are schematic.

`advance_motion` computes every pose from rest, not from the previous frame. Both image shaders receive the updated box centers and radii. The stomach, duodenum and small intestine also deform in `gut.gdshader`; the inverse deformation in the field lookup keeps the beam and pointer registered. Pulse periods are 0.8 s (dog) and 0.48 s (cat), respiration periods 3.6 s and 2.8 s, and digestive wave periods 13, 12 and 22 s. These are design choices, not normal ranges.

The [anatomical references](../art/SOURCES.md) inform shape and position, not clinical accuracy. This is not an exhaustive atlas. Branching vessels and ducts are simplified, only representative bowel loops and nodal groups are included, and body-wall bands do not model individual muscles or ribs. B-mode simulates brightness and speckle, not acoustic propagation, lung or gas artifacts, pressure, pathology or Doppler.

## Probes

The convex probe uses `art/convex_base.blend`. Regenerating it with `blender -b --factory-startup --python-exit-code 1 --python art/convex.py` overwrites **only** the convex master and GLB. Save hand edits separately. Keep `Lens` and `Grip` at the origin with active `Coat` vertex colors. One probe unit represents 8 simulated cm; the convex lens spans 4.32 cm and pivots at the contact point. The other probes are Godot scenes.
