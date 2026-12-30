# Procedural art and anatomy

`scripts/patient.gd` builds the table, patient, six organ volumes and four transducers from Godot primitives and materials. No external models, scanner images, Blender installation or MCP connector are required. Coat, muzzle, ears, tail and facial details distinguish the profiles.

| Profile | Simulated cm per model unit | Starting depth |
| --- | ---: | ---: |
| Chihuahua | 5 | 6 cm |
| Border Collie | 10 | 12 cm |
| German Shepherd | 13 | 16 cm |
| Domestic cat | 6 | 8 cm |

These are game design values, not veterinary presets. All four patients share a normalized ellipsoid layout; the cat is not a separate feline anatomy atlas. The default top camera spans 97 simulated centimeters and widens when orbiting toward the ends of the table. In normalized coordinates, both camera width and probe geometry scale inversely with centimeters per model unit, keeping the physical probe size constant. The projected skin, organ overlay and shader use the same model coordinates.

The cardiac exercise scales a single ellipsoid on a repeating 0.8-second cycle. The same factor drives the 3D heart, section, hover labels and grayscale image. Freeze pauses this animation. This illustrates motion, not cardiac physiology.

`scripts/coat.gdshader` shades the head and torso with procedural markings. The paws, ears, probe grip and curved tail are assembled in `scripts/patient.gd`.

`scripts/section.gdshaderinc` classifies sampled positions for both the 3D fan (`scripts/beam.gdshader`) and the sector display (`scripts/scan.gdshader`). The overlay remains visible through intervening geometry for teaching. Wall bands and concentric kidney regions are illustrations. B-mode assigns synthetic brightness to boundaries, tissue, fluid and kidney centers and adds spatial speckle. There is no wave propagation, acoustic shadowing, pressure, breathing, pathology, Doppler or calibrated measurement. Replacing visible meshes alone will not update the scan geometry.
