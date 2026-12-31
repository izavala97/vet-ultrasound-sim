# Practice console

The patient lies belly up, with the head on the left in the default top view. Patient left is at the top of that view. A click beyond the scan area keeps the last valid contact. The teal marker on the probe corresponds to the marked side of the image.

Choose **Dog / 15 kg** or **Cat / 4 kg**. The weights identify two reference builds, not a weight-to-size formula. The dog starts at 12 cm depth and the cat at 8 cm. These are exercise defaults, not clinical presets. **Credits** lists the source models and licenses.

## Shortcut bar

| Input | Action |
| --- | --- |
| Left drag / one finger | Move the probe over the visible torso in the live patient view. Tap to place it. |
| Right drag | Orbit horizontally and vertically in either 3D view. The probe stays in place, even while frozen. |
| Wheel / two-finger pinch | In the 3D panel, scroll up or spread two fingers to zoom in. Scroll down or pinch together to zoom out. Camera zoom ranges from 100% to 400% and does not change scan depth. |
| Q / E | Rotate the live probe by -5° / +5° per step, wrapping through 360°. Hold to repeat. |
| R / zoom percentage | Restore the current view's default angle and 100% zoom without changing probe position, scan settings or freeze state. |
| Space | Freeze or resume acquisition. |

The shortcut guide stays in the patient panel. Orientation labels hide when orbiting or zooming. The scale bar tracks magnification. In Beam view the orbit angle is relative to the moving scan plane; **R** returns to a face-on slice.

## Transducers

Choose a probe next to the patient selector. The widths are fictional model dimensions, not hardware specifications. Changing probes resumes scanning and clears measurements. The selected probe stays attached across patient changes.

| Probe | Tip | Projection |
| --- | ---: | --- |
| Convex | 4.32 cm | Broad curved near edge and expanding fan. |
| Microconvex | 2.24 cm | Smaller curved face, tighter near edge and wider sweep. |
| Linear | 4.8 cm | Flat face and parallel rays. The field stays 4.8 cm wide, so it looks narrower when depth increases. |
| Phased array | 1.6 cm | Small flat tip and a wide sector opening from an apex. Selecting it centers the Heart exercise and restores default controls. |

The heart has two atrial and two ventricular blood pools separated by tissue. Which ones appear depends on the slice. They contract with the heart shell, without valve dynamics, flow or standard diagnostic views. Switching away from the phased array preserves the current position for comparison.

## Anatomy and motion

Open the colored target button below the patient. The picker shows all 30 targets at once, grouped by anatomy. Each dot matches a structure's 3D color. Tap a name to select it or press **Esc** to cancel. Selecting a target does not move the probe. Press **Show position** to jump to its current location.

Both patients represent nonpregnant adult females. Some small landmarks may not normally be visible on a real ultrasound. There is no male or pregnancy preset.

| Region | Targets |
| --- | --- |
| Thorax | Heart, left and right lungs, diaphragm, trachea, esophagus |
| Abdomen and digestion | Liver, gallbladder, spleen, stomach, pancreas, duodenum, small intestine (jejunal and ileal loops), cecum, colon |
| Urinary and endocrine | Left and right kidneys, left and right adrenal glands, left and right ureters, bladder, urethra |
| Vascular and lymphatic | Aorta, vena cava, portal vein, jejunal nodes, iliac nodes |
| Reproductive | Uterus with two horns, ovaries |

Inspiration expands the lungs and moves the diaphragm toward the tail. The liver and nearby organs follow, with less motion near the pelvis. The heart and vessels pulse at a different rhythm. Slower waves travel through the stomach, duodenum and small intestine. These motions are illustrative. The transducer stays on the skin as tissue moves through its plane.

## Controls

| Control | Effect in this simulation |
| --- | --- |
| Anatomy + beam | Makes the torso translucent and draws the scan sector through it. Liver: red; kidneys: orange; spleen: pink; bladder: blue. The moving arc illustrates direction, not sound speed. |
| Isolate target / Show all | Available with anatomy visible. Isolates the current 3D structure and dims unrelated parts of the fan. The 2D sector and hover labels still include neighboring tissues. |
| Beam view / Top view | Follows the plane as it rotates or tilts. The coat and limbs fade in this cutaway. Return to top view to slide the probe. The 3D sector starts at a point; curved probes expand the displayed near edge for readability. |
| Layers / B-mode | Switch between a color section and synthetic grayscale echoes. In Layers the color key identifies skin, fat and muscle. Point inside the sector to replace the key with the tissue and depth at that point. With anatomy visible, the white dot marks the same point in 3D. |
| Practice target | Changes the feedback goal, not the image. Distance is measured to the central beam line, not the skin. |
| Show position | Resumes scanning, aims at the selected structure's current interior landmark and restores defaults. For a deep landmark it extends the starting depth to include the target. |
| Rotate | Turns the slice around the vertical axis. At 0° the marker points toward the head; at 90° it points toward patient right. |
| Tilt | Steers the beam out of the original plane without moving the contact point. |
| Depth | Changes the displayed range in simulated centimeters. Increasing it shrinks the same object on screen. |
| Gain | Scales echo brightness, including speckle. It does not move the probe or change the field of view. |
| Rotate 90° | Advances a quarter turn. Two turns reverse the marker direction. |
| Focus | Emphasizes contrast around the teal depth marker. This is a visual approximation, not acoustic focusing. |
| Dyn. range | Adjusts contrast around a fixed gray level. The dB label is illustrative. |
| TGC | Eight sliders interpolate brightness from the near edge to the far edge. Click Done to close. |
| Smooth | Reduces synthetic speckle amplitude. |
| Auto | Sets gain to 50%, range to 60 dB, flattens TGC, enables smoothing and places focus at the selected target's projected depth. It does not analyze real images. |
| L / R | Mirrors the displayed sector and marker without rotating the probe. |
| Measure | Freezes and accepts two in-sector clicks. The straight-line distance uses the sampled model coordinates, not screen pixels. A third click starts over. Resume clears calipers. |
| Freeze / Space | The status changes from teal **LIVE** to amber **FROZEN**. Both panels stop at the same instant. Anatomy, layer display, camera controls and target selection remain available. Use **Resume** or **Space** to continue. |
| Reset | Returns to the off-center bladder exercise or, with the phased array, the centered heart exercise. Changing patients also resets the exercise. |

## Experiments

1. Center the bladder. Turn gain down to zero and restore it to 50%. Compare that with moving the probe away: only movement changes the alignment feedback.
2. Select a kidney and use **Show position**. Rotate through 90° to compare the long and short sections of the model. Tilt until the bright central region disappears, then reverse the change.
3. Compare the two patients with the same probe in **Top view**. The 10 cm bar and tip stay fixed while the body size, kidney contours and spleen position change. The console resets depth by patient; manually select the same depth to compare image scale. **Beam view** zooms to the selected depth.
4. With a kidney centered, select **Beam view** and **Layers**. Trace the middle line from skin through fat and muscle into soft tissue. Hover across the kidney boundary, cortex, medulla and sinus. Rotate 90° and watch how the section changes. The concentric layers are schematic, not anatomically accurate.
5. Compare **B-mode** with **Layers** at the same position. Open **TGC**, move one slider and observe which depth band changes brightness. **Auto** restores neutral compensation.
6. Center the **Duodenum**, choose **Layers** and watch for a contraction. Freeze and hover from the lumen outward to compare the mucosal surface, mucosa, submucosa, muscularis and serosa. Bands represent normalized distances, not measured wall thickness.

The feedback tests geometric centering, not diagnostic image quality. It does not score real scanning technique. Image-processing controls are unavailable in Layers mode. The console uses generic functions also listed in the [Vetus E3 product datasheet](https://echomedic.be/media/pages/veterinary/producten/nieuw-vetus-e3/2534202079-1755697532/echomedic-technische-fiche-vetus-e3.pdf); the layout, algorithms and settings are fictional.
