# BrainBeam Vet

A browser-first Godot 4.8 simulator for practicing probe positioning and comparing a moving 3D patient with a synthetic ultrasound slice. BrainBeam is fictional, not a reproduction of a commercial scanner.

**Simulation only.** The models, measurements and echoes are illustrative, not validated against patients or equipment. Do not use them to diagnose, choose settings for real animals or learn unsupervised scanning. For actual equipment, use the manufacturer's manual and supervised veterinary training.

## Run

- [Open the published build](https://mango-beach-0b4c92a10.3.azurestaticapps.net) in a WebGL 2 browser. Use landscape orientation on tablets. The published version may differ from the working tree.
- To try local changes, open `project.godot` in Godot 4.8 and press **F5**, or [build and serve the web release](docs/deployment.md#run-locally).

## First exercise

1. Pick **Dog / 15 kg** or **Cat / 4 kg**, then choose a probe. Use **English / Español** at any time without losing a frozen measurement.
2. Click **Bladder** below the patient to open the color-coded picker. Choose **Left kidney** and press **Show position**. Amber guidance means an adjustment is needed; teal confirms alignment.
3. Switch to **Layers** and **Beam view**. Point at a band to see its tissue name and depth. **Isolate target** hides neighboring organs in 3D but leaves the full scan intact.
4. Return to **Top view**. Drag or tap on the torso to move the probe. Right-drag to orbit; scroll or pinch to zoom. **R** or the zoom percentage resets the camera.
5. Rotate the probe with **Q / E**, freeze with **Space** and use **Measure** to mark two points. Resume and select **B-mode** to adjust gain, focus or TGC.

## Documentation

- [Mechanics and practice exercises](docs/mechanics.md)
- [Development and verification](docs/development.md)
- [Art assets and model limitations](docs/art-assets.md)
- [Model credits, anatomical references and licenses](art/SOURCES.md)
- [Web export, GitHub Actions and Azure deployment](docs/deployment.md)
