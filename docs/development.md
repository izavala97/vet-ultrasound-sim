# Development

Use Godot 4.8 with the GL Compatibility renderer. Keep identifiers, source UI strings, comments and documentation in English. Import `project.godot` in the Project Manager, then press F5. The 1280 × 720 canvas preserves its aspect ratio.

## Editing the exam

**F5** runs the project's configured main scene, `res://scenes/main.tscn`. **F6** runs the active scene tab instead. If the tab says `[empty](*)`, the asterisk belongs to an unsaved scene, not necessarily to the script displayed in the Script workspace. Double-click `scenes/main.tscn` in the FileSystem dock to open the saved scene. Do not save the empty tab over it.

Open `scenes/main.tscn`, not just a script. The root is a `Control`, so Godot may open the **2D** workspace first.

- **3D:** Select `Exam/Patient/Dog/Head`, switch to **3D** and press **F** to frame the selection. Use **W** to move, **E** to rotate and **Ctrl+S** to save scene overrides. The parts share seams. For a new pose or a different silhouette, [edit the Blender master and rebuild the scan](art-assets.md).
- Move `Exam/Patient` to reposition the animal and scan together. `Exam/Table`, `Exam/KeyLight` and `Exam/Camera` are independent. Each animal has its own `Cushion` and `Organs`. To inspect the cat, hide `Dog` and reveal `Cat`. To inspect a transducer, toggle the eye icons under `Patient/Probe`. The `Profiles` and `Probes` selections determine the runtime models, not the editor visibility toggles.
- Move `Probe` along X/Z to set its starting point. At runtime it is constrained to the scan region; contact height, probe scale and orientation are simulation-controlled. To edit internal targets, hide `Torso` and reveal `Organs` under the same patient. Organ positions and axis-aligned scales feed both the 3D overlay and scan. Keep organ axes, torso geometry and lens origins calibrated.
- **2D:** Move buttons, sliders, labels and panels directly. The live patient image, scan, beam and measurement graphics appear during play. Keep bound node names and paths intact. If resizing the two image rectangles, update `VIEW`, `SCREEN`, the rulers and the shader's aspect ratio together.

Maintain Spanish UI translations in `translations/es.po`. Godot translates static control text automatically. For dynamic messages, translate the format string before substituting values. Use `--language es_MX` to check Spanish startup or `--language en` for English. The verification script exercises both languages and checks that switching keeps frozen measurements intact.

## Web rendering

- `scenes/main.tscn` stores the editable console and exam. `ui/console.tres` shares the control styles; `ui/controls.svg` provides the small button icons. The target picker groups buttons visually without reordering `models/targets.json`. The order in that file is part of the scan format.
- `scripts/main.gd` renders the patient at 592 × 338 and the sector at 592 × 370. The browser scales the surrounding UI independently. Live organ updates run at up to 30 Hz, using elapsed time, not one motion step per monitor refresh. Camera and probe input request a redraw immediately.
- A stationary patient with anatomy hidden reuses its last frame. Freeze retains both images. Cursor marks and rulers are separate overlays; moving the 3D cursor or camera while frozen refreshes only the patient. While the TGC panel covers the patient, the 3D view does not redraw.
- `scripts/patient.gd` loads the active grayscale sheet and reuses the 3D texture on patient changes. Before sending a scan to the shaders it rejects boxes that cannot intersect the beam rectangle, preserving atlas order. Keep the candidate test conservative: even a grazing slice through a thin structure matters.
- The cursor samples the [same geometry](art-assets.md) as `scripts/scan.gdshader` and `scripts/beam.gdshader`. Keep the inverse projection and tissue descriptions aligned with `scripts/section.gdshaderinc`. Distant mesh levels only affect display, not the contact mesh or field resolution.

## Verification

From the project root in PowerShell:

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --import
& $godot --headless --script res://tools/verify_simulator.gd --quit-after 120
```

Look for `PASS` and no script errors. Tests cover both languages, patient geometry, 60 guided landmarks, 8 patient-probe combinations, the grouped picker, oblique scan culling, isolation, live motion, cached view invalidation, camera input, TGC and calipers. Headless checks cannot inspect rendered pixels. Run the [web build and browser checks](deployment.md#run-locally) after rendering changes. Keep `.godot` and generated builds out of version control.
