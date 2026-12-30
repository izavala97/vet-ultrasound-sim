# BrainBeam Vet

A browser-first Godot 4.8 prototype for exploring how patient size, transducer choice, position and console settings change synthetic abdominal and cardiac ultrasound images. BrainBeam is fictional. The interface and procedural artwork are original and are not a reproduction of a commercial scanner.

**Simulation only.** The models, measurements and echoes are illustrative, not validated against patients or equipment. Do not use them to diagnose, choose settings for real animals or learn unsupervised scanning. For actual equipment, use the manufacturer's manual and supervised veterinary training.

## Play

Open `project.godot` in Godot 4.8 and press **F5**, or [export and serve the web build](docs/deployment.md). Use a desktop browser with WebGL 2 and a mouse.

Use the **English / Español** selector beside Reset to switch languages without losing the current scan or measurements. Each launch starts in Spanish if the system or browser reports a Spanish locale, and in English otherwise.

The patient panel includes a shortcut guide. **Left-drag** on the torso to move the probe, **right-drag** in the 3D view to orbit, and **scroll or pinch with two fingers** to zoom. Use **Q / E** to rotate the probe and **Space** to freeze or resume. Press **R** or tap the zoom percentage to reset the camera.

1. Select a Chihuahua, Border Collie, German Shepherd or domestic cat.
2. Start with **Bladder** and press **Show position**. Look for a dark oval in the simulated sector. Toggle **Anatomy + beam** to compare the model with the image.
3. Drag the probe away, then try to center the target again without the overlay. Compare **Rotate** at 0° and 90°. Change **Depth** and **Gain** separately.
4. Choose **Left kidney**, press **Show position**, then select **Beam view** and **Layers**. Hover over the colored bands and compare the linked white marker with the slice. Switch back to **B-mode** to see the corresponding echoes.
5. Press **Space** to freeze or resume. Try **Measure** for two-point calipers, or open **TGC** in live B-mode to change brightness by depth.
6. Choose **Phased array / Cardiac** in the top bar to center a simplified pulsing heart. Compare **Beam view** with **Top view**. Switch between a Chihuahua and German Shepherd in top view: the 10 cm reference and probe stay the same size.

## Documentation

- [Mechanics and practice exercises](docs/mechanics.md)
- [Development and verification](docs/development.md)
- [Art assets and model limitations](docs/art-assets.md)
- [Web export, GitHub Actions and Azure deployment](docs/deployment.md)
