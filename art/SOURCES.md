# Patient art and scan data

## Body meshes and coat textures

The editable `patients/Dog.blend` and `patients/Cat.blend` use Mint's static
[German Shepherd Dog](https://mint.gg/free-3d-models/german-shepherd-dog)
and [British Shorthair Cat](https://mint.gg/free-3d-models/british-shorthair-cat)
under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
We reshaped both meshes, narrowed the cat's trunk and waist, adjusted its
limbs and tail, posed both patients belly up and split them for editing.
The shoulders, elbows, wrists, thighs and hocks were sculpted in the exam pose,
with shared normals across the body seams.
The breed names describe the source art, not additional patient options.
The weights (15 kg dog, 4 kg cat) are design references, not clinical data.

## Organs

Each adult female patient has 30 selectable structures or groups under `Organs`.
This is a reconstructed teaching model, not a complete segmentation of one
animal. Neither the body weight nor a given position, contour or motion is a
clinical reference. See [the target list](../models/targets.json).

Source: [Vet Atlas contributors, visceral layers](https://github.com/Ketbome/vet-atlas/tree/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb/public/models),
with [source records](https://github.com/Ketbome/vet-atlas/blob/bdd9439cb8384e54a0644916c8dcb2d1fb11dedb/content/sources.json).
The atlas processes, registers and simplifies segmentations and adds illustrative organs.
We used organ surfaces and landmarks, removed separate duct components, repaired
mesh defects, rotated the anatomy into the exam frame, fitted and reshaped the
organs, chose interior scan targets and baked distance fields.
The adapted organ meshes and derived scan fields are distributed under
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
Preserve attribution, license links and change notices, and share adaptations
of the BY-SA material under the same license. This does not relicense the game code.

Original CT-derived material by Pixelbeaker, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/):

- [3D Canine Anatomy: Normal Abdomen](https://sketchfab.com/3d-models/3d-canine-anatomy-normal-abdomen-962de878d2e94b75b10075931f0edaa3): liver and kidneys.
- [Normal Canine Heart Anatomy](https://sketchfab.com/3d-models/normal-canine-heart-anatomy-5b4dec17040248948059e998b46f0b86): heart.
- [Normal Feline Anatomy - Digestive System](https://sketchfab.com/3d-models/normal-feline-anatomy-digestive-system-ab92a2a9d9024447b0ed4c080ad17106): liver, kidneys and bladder, using the atlas's corrected labels.

The canine bladder and feline heart started from Vet Atlas procedural organs
(CC BY-SA 4.0). The spleens and the additional structures are new illustrations
fitted around those surfaces, using the atlas as a spatial reference. The liver
lobes, renal hila and cardiac bases have been remodeled; do not interpret them
as unmodified CT data. Four illustrative blood pools sit inside the heart shell.
Blender actions and gut shape keys preview the motion in the editable files;
Godot animates the exported resting surfaces and the corresponding scan fields.

## Anatomical and motion references

These publications informed the design. No figures or text from them are bundled.

- [ACVR/ECVDI abdominal ultrasound consensus](https://europepmc.org/article/med/36189784):
  scope of abdominal targets, including adrenals, lymph nodes and reproductive tract.
- University of Minnesota, *Dissection Lab Guide for Dog and Cat Anatomy*:
  [abdominal viscera](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-2-abdominal-viscera/),
  [heart and vessels](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-5-heart-and-major-vessels/),
  [lungs and bronchi](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-2-lungs-and-bronchi/),
  [female anatomy](https://open.lib.umn.edu/dogcatanatomylabguide/chapter/part-2-female-genitalia/).
  See also the [thoracic limb](https://vanat.ahc.umn.edu/vanatpdf/CVM6903TermsPerLab.pdf)
  and [abdominal vessels](https://vanat.ahc.umn.edu/carnLabs/Lab18/Lab18.html) notes.
- [Comparative ultrasound review](https://todaysveterinarypractice.com/radiology-imaging/ultrasonographic-differences-between-dogs-and-cats/),
  [adrenal shape](https://todaysveterinarypractice.com/radiology-imaging/imaging-essentialsultrasonography-adrenal-glands/),
  [feline sectional anatomy](https://pmc.ncbi.nlm.nih.gov/articles/PMC7871740/) and
  [nonpregnant feline reproductive anatomy](https://pmc.ncbi.nlm.nih.gov/articles/PMC11149021/):
  species differences, vessel relationships, positions and proportions.
- [Canine respiratory displacement on CT](https://pmc.ncbi.nlm.nih.gov/articles/PMC4526260/),
  [gastroduodenal motility](https://europepmc.org/article/MED/8874718) and
  [GI wall imaging review](https://pmc.ncbi.nlm.nih.gov/articles/PMC12888347/):
  motion patterns and the alternating appearance of bowel wall layers. Timing,
  displacement and echogenicity in the simulation are illustrative, not measured traces.
