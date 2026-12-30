# Procedural art and anatomy

The Border Collie and convex transducer use original Blender models. The other three patients, three probes, table and six illustrative organ volumes still use Godot primitives. The committed GLBs are sufficient for playing, testing and exporting. No external assets, scanner images, Blender installation or MCP connector are required at runtime.

## Editing the pilot

From the project root, run `blender --background --factory-startup --python-exit-code 1 --python art/pilot.py` with Blender 4.5 LTS to regenerate both `art/*_base.blend` masters and `models/*.glb` pilot exports. Save hand edits under a different name before regenerating. The `art` folder is excluded from Godot. Export manual revisions as GLB with Y up, active vertex colors and no animations. Paint uses the `Coat` vertex color attribute instead of texture maps. Keep the four patient objects (`Torso`, `Head`, `Legs`, `Tail`) and two probe objects (`Lens`, `Grip`) at the origin with identity transforms.

Append `-- --collie-only` to the Blender command to rebuild the patient without overwriting the probe.

Authoring coordinates are Godot X (head to tail), Y (up), Z (across). The generator maps these to Blender `(x, -z, y)`. Probe units represent 8 simulated cm; the convex lens spans 4.32 cm and touches the skin at its local origin. The probe pivots around that point, not a pressure-deformed footprint.

`models/collie.json` defines the torso half-length and three sections as `[center_y, vertical_radius, lateral_radius]`. Blend chest to waist over X = -0.55 to 0.85 and waist to hips over 0.85 to 1.75, then taper both radii by `sqrt(1 - (x / half_length)^2)`. Change the profile and regenerate rather than sculpting the scan surface independently. The simulator checks sampled triangle centers against the projected skin with a 1 simulated mm tolerance. This checks alignment, not medical accuracy.

| Profile | Simulated cm per model unit | Starting depth |
| --- | ---: | ---: |
| Chihuahua | 5 | 6 cm |
| Border Collie | 10 | 12 cm |
| German Shepherd | 13 | 16 cm |
| Domestic cat | 6 | 8 cm |

These are game design values, not veterinary presets. The Collie has a shaped abdomen; the other profiles use constant sections yielding an ellipsoid. All four still share the same illustrative organ layout. The default top camera spans 97 simulated centimeters and widens when orbiting toward the ends of the table. In normalized coordinates, both camera width and probe geometry scale inversely with centimeters per model unit, keeping the physical probe size constant. The projected skin, organ overlay and shader use the same model coordinates.

The cardiac exercise scales a single ellipsoid on a repeating 0.8-second cycle. The same factor drives the 3D heart, section, hover labels and grayscale image. Freeze pauses this animation. This illustrates motion, not cardiac physiology.

`scripts/collie.gdshader` shades the Collie's vertex paint and draws the torso markings in local coordinates. `scripts/coat.gdshader` shades the remaining procedural patients.

`scripts/section.gdshaderinc` classifies sampled positions for both the 3D fan (`scripts/beam.gdshader`) and the sector display (`scripts/scan.gdshader`). The overlay remains visible through intervening geometry for teaching. Wall bands and concentric kidney regions are illustrations. B-mode assigns synthetic brightness to boundaries, tissue, fluid and kidney centers and adds spatial speckle. There is no wave propagation, acoustic shadowing, pressure, breathing, pathology, Doppler or calibrated measurement. Replacing visible meshes alone will not update the scan geometry.
