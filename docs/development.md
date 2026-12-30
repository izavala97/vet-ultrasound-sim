# Development

Use Godot 4.8 with the GL Compatibility renderer. Keep identifiers, source UI strings, comments and documentation in English. Import `project.godot` in the Project Manager, then press F5. The 1280 × 720 canvas preserves its aspect ratio.

### Opening the simulator in the editor

**F5** runs the project's configured main scene, `res://scenes/main.tscn`. **F6** runs the active scene tab instead. If the tab says `[empty](*)`, the asterisk belongs to an unsaved scene, not necessarily to the script displayed in the Script workspace. Double-click `scenes/main.tscn` in the FileSystem dock to open the saved scene. Do not save the empty tab over it.

Open `scenes/main.tscn`, not just a script. The root is a `Control`, so Godot may open the **2D** workspace first.

- **3D:** Select `Exam/Patient/BorderCollie/Head`, switch to **3D** and press **F** to frame the selection. Use **W** to move, **E** to rotate and **Ctrl+S** to save. These are scene overrides; no Blender re-export is needed. The head is one mesh, so individual eyes still require [editing the model](art-assets.md).
- Move `Exam/Patient` to reposition the animal and scan together. `Exam/Table`, `Exam/Cushion`, `Exam/KeyLight` and `Exam/Camera` are independent. To inspect another animal or transducer, toggle the eye icons under `Patient` or `Patient/Probe`. For a subscene, use **Editable Children** or open its scene directly. The `Profiles` and `Probes` selections determine the runtime models, not the editor visibility toggles.
- Move `Probe` along X/Z to set its starting point. At runtime it is constrained to the scan region; contact height, probe scale and orientation are simulation-controlled. To edit internal targets, hide the animal and reveal `Organs`. Organ positions and axis-aligned scales feed both the 3D overlay and scan. Keep organ axes, torso geometry and lens origins calibrated.
- **2D:** Move buttons, sliders, labels and panels directly. Keep the two image rectangles at their authored sizes and move their overlays with them. The live patient image, scan, beam and measurement graphics appear during play. Keep bound node names and paths intact.

Maintain Spanish UI translations in `translations/es.po`. Godot translates static control text automatically. For dynamic messages, translate the format string before substituting values. Use `--language es_MX` to check Spanish startup or `--language en` for English. The verification script exercises both languages and checks that switching keeps frozen measurements intact.

- `scenes/main.tscn` stores the console and exam. `scripts/main.gd` connects the controls and moves the existing exam into a dedicated render viewport at startup.
- `scripts/patient.gd` owns the camera, patient geometry and skin intersection. The viewport converts pointer coordinates into a ray. Model X increases toward the tail, Y toward the belly and Z toward patient right.
- `scripts/scan.gdshader` draws the sector from the contact, beam direction, lateral axis and [shared organ geometry](art-assets.md). Keep the cursor inverse mapping and tissue descriptions in `scripts/main.gd` aligned with the shader mapping and `scripts/section.gdshaderinc`.

From the project root in PowerShell:

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --import
& $godot --headless --script res://tools/verify_simulator.gd --quit-after 120
```

Look for `PASS` and no script errors. The check exercises all 24 patient-target and 16 patient-probe combinations, projected body and tip widths, camera picking, rotation, tilt, heartbeat freeze, beam alignment, linked samples, mirroring, compensation and calipers. Headless checks do not verify shader output; repeat the [browser smoke test](deployment.md) after rendering changes. Keep `.godot` and generated builds out of version control.
