# Development

Use Godot 4.8 with the GL Compatibility renderer. Keep identifiers, source UI strings, comments and documentation in English. Import `project.godot` in the Project Manager, then press F5. The 1280 × 720 canvas preserves its aspect ratio.

### Opening the simulator in the editor

**F5** runs the project's configured main scene, `res://scenes/main.tscn`. **F6** runs the active scene tab instead. If the tab says `[empty](*)`, the asterisk belongs to an unsaved scene, not necessarily to the script displayed in the Script workspace. Double-click `scenes/main.tscn` in the FileSystem dock to open the saved scene. Do not save the empty tab over it.

The saved scene contains a `Simulator` root with `scripts/main.gd` attached. The console and 3D patient are created at runtime, so the editor canvas is not a preview of the running simulator. Opening a script alone does not open its scene.

Maintain Spanish UI translations in `translations/es.po`. Godot translates static control text automatically. For dynamic messages, translate the format string before substituting values. Use `--language es_MX` to check Spanish startup or `--language en` for English. The verification script exercises both languages and checks that switching keeps frozen measurements intact.

- `scenes/main.tscn` loads `scripts/main.gd`, which creates the console and routes controls to the patient and scan.
- `scripts/patient.gd` owns the camera, patient geometry and skin intersection. The viewport converts pointer coordinates into a ray. Model X increases toward the tail, Y toward the belly and Z toward patient right.
- `scripts/scan.gdshader` draws the sector from the contact, beam direction, lateral axis and [shared organ geometry](art-assets.md). Keep the cursor inverse mapping and tissue descriptions in `scripts/main.gd` aligned with the shader mapping and `scripts/section.gdshaderinc`.

From the project root in PowerShell:

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --import
& $godot --headless --script res://tools/verify_simulator.gd --quit-after 120
```

Look for `PASS` and no script errors. The check exercises all 24 patient-target and 16 patient-probe combinations, projected body and tip widths, camera picking, rotation, tilt, heartbeat freeze, beam alignment, linked samples, mirroring, compensation and calipers. Headless checks do not verify shader output; repeat the [browser smoke test](deployment.md) after rendering changes. Keep `.godot` and generated builds out of version control.
