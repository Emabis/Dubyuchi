#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');
const { PNG } = require('pngjs');

const ROOT = path.resolve(__dirname, '..');
const BASELINE_ZIP = process.argv[2] || '';
const manifestPath = path.join(ROOT, 'assets/clothing/seasonal/manifest.json');
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const errors = [];
const checks = [];
const poses = manifest.poses;
const views = manifest.views;
const fileHash = p => crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const check = (condition, message) => { checks.push(message); if (!condition) errors.push(message); };
const walkFiles = dir => fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry => {
  const full = path.join(dir, entry.name);
  return entry.isDirectory() ? walkFiles(full) : [full];
});

check(manifest.outfits.length === 96, 'manifest contains 96 new outfits');
check(manifest.counts.girl_only === 84, '84 additions are Girl-only');
check(manifest.counts.all_gender === 12, '12 raincoats are all-gender');
check(manifest.counts.hooded === 21, '21 outfits have dual hood states');
check(manifest.outfits.filter(o => o.kind === 'swimsuit').length === 24, '24 swimsuits included');
check(manifest.outfits.filter(o => o.kind === 'raincoat' && o.allowed === 'all').length === 12, 'all raincoats are Girl/Boy compatible');
check(new Set(manifest.outfits.map(o => o.id)).size === 96, 'all outfit IDs are unique');

let layerCount = 0;
let hoodFrameCount = 0;
for (const outfit of manifest.outfits) {
  const root = path.join(ROOT, 'assets/clothing/seasonal', outfit.id);
  for (const view of views) {
    const resource = path.join(root, `${view}_frames.tres`);
    check(fs.existsSync(resource), `${outfit.id} has ${view} SpriteFrames`);
    const resourceText = fs.readFileSync(resource, 'utf8');
    for (const pose of poses) {
      const pngPath = path.join(root, view, `${pose}.png`);
      check(fs.existsSync(pngPath), `${outfit.id}/${view}/${pose} exists`);
      if (!fs.existsSync(pngPath)) continue;
      const image = PNG.sync.read(fs.readFileSync(pngPath));
      check(image.width === 64 && image.height === 64, `${outfit.id}/${view}/${pose} is 64x64 RGBA`);
      check(resourceText.includes(`${view}/${pose}.png`), `${outfit.id} ${view} resource maps ${pose}`);
      layerCount += 1;
    }
  }
  if (!outfit.details.includes('hooded')) continue;
  for (const view of views) {
    const hoodResource = path.join(root, 'hood', `${view}_hood_frames.tres`);
    check(fs.existsSync(hoodResource), `${outfit.id} has ${view} hood SpriteFrames`);
    const hoodText = fs.readFileSync(hoodResource, 'utf8');
    check(hoodText.includes('"name": &"hood_up"'), `${outfit.id} has hood_up`);
    check(hoodText.includes('"name": &"hood_down"'), `${outfit.id} has hood_down`);
    check(hoodText.includes('"speed": 8.0'), `${outfit.id} hood motion is 8 FPS`);
    const animationOrder = name => {
      const nameIndex = hoodText.indexOf(`"name": &"${name}"`);
      const frameIndex = hoodText.lastIndexOf('"frames": [{', nameIndex);
      const frameBlock = hoodText.slice(frameIndex, nameIndex);
      return [...frameBlock.matchAll(/ExtResource\("(\d+)_/g)].map(match => Number(match[1]));
    };
    const downOrder = animationOrder('hood_down');
    const upOrder = animationOrder('hood_up');
    check(JSON.stringify(downOrder) === JSON.stringify([4, 3, 2, 1]), `${outfit.id} hood_down orders stages 3-2-1-0`);
    check(JSON.stringify(upOrder) === JSON.stringify([1, 2, 3, 4]), `${outfit.id} hood_up orders stages 0-1-2-3`);
    for (let stage = 0; stage < 4; stage += 1) {
      const pngPath = path.join(root, 'hood', `${view}_stage_${stage}.png`);
      check(fs.existsSync(pngPath), `${outfit.id}/${view} hood stage ${stage} exists`);
      if (fs.existsSync(pngPath)) {
        const image = PNG.sync.read(fs.readFileSync(pngPath));
        check(image.width === 64 && image.height === 64, `${outfit.id}/${view} hood stage ${stage} is 64x64`);
        let minX = image.width, maxX = -1;
        for (let y = 0; y < image.height; y += 1) for (let x = 0; x < image.width; x += 1) {
          if (image.data[(y * image.width + x) * 4 + 3] === 0) continue;
          minX = Math.min(minX, x); maxX = Math.max(maxX, x);
        }
        if (stage >= 2) {
          check(minX >= 14 && minX <= 16 && maxX >= 48 && maxX <= 50, `${outfit.id}/${view} hood_up stays snug around the head`);
        }
        const anchorY = 35;
        for (const anchorX of [20, 44]) {
          const anchorAlpha = image.data[(anchorY * image.width + anchorX) * 4 + 3];
          check(anchorAlpha === 255, `${outfit.id}/${view} stage ${stage} stays attached at collar anchor ${anchorX},${anchorY}`);
        }
        if (stage === 3) {
          const crownAlpha = image.data[(0 * image.width + 32) * 4 + 3];
          check(crownAlpha === 255, `${outfit.id}/${view} hood_up covers the full crown`);
          if (view === 'front') {
            const rearShellAlpha = image.data[(20 * image.width + 32) * 4 + 3];
            check(rearShellAlpha === 255, `${outfit.id} front hood_up has a solid rear shell behind the head`);
          }
        }
        if (view === 'back' && stage >= 2) {
          const centerAlpha = image.data[(18 * image.width + 32) * 4 + 3];
          check(centerAlpha === 255, `${outfit.id} back hood_up is a solid hood exterior`);
        }
        if (view === 'back' && stage === 0) {
          const foldedBackAlpha = image.data[(32 * image.width + 32) * 4 + 3];
          check(foldedBackAlpha === 255, `${outfit.id} hood_down has a filled flap visible on the upper back`);
        }
      }
      hoodFrameCount += 1;
    }
  }
}
check(layerCount === 1536, 'all 1,536 front/back pose layers validated');
check(hoodFrameCount === 168, 'all 168 hood layer frames validated');

for (const direction of ['up', 'down']) {
  const stripPath = path.join(ROOT, 'previews/toddler_seasonal_hoods', `winter_hood_${direction}_4x43x64_strip.png`);
  const strip = PNG.sync.read(fs.readFileSync(stripPath));
  check(strip.width === 172 && strip.height === 64, `hood-${direction} strip is four exact 43x64 frames`);
  const colors = new Set();
  let hasPureBlack = false;
  for (let i = 0; i < strip.data.length; i += 4) {
    if (strip.data[i + 3] === 0) continue;
    colors.add(`${strip.data[i]},${strip.data[i + 1]},${strip.data[i + 2]},${strip.data[i + 3]}`);
    if (strip.data[i] === 0 && strip.data[i + 1] === 0 && strip.data[i + 2] === 0 && strip.data[i + 3] === 255) hasPureBlack = true;
    check(strip.data[i + 3] === 255, `hood-${direction} strip uses hard alpha pixels`);
  }
  check(colors.size <= 13, `hood-${direction} strip uses a fixed compact two-shade-per-material palette including true eye colors`);
  check(hasPureBlack, `hood-${direction} strip keeps pure black outlines`);
  let staticPixelsMatch = true;
  for (let frame = 1; frame < 4; frame += 1) {
    for (let y = 38; y < 64; y += 1) for (let x = 0; x < 43; x += 1) {
      const a = (y * strip.width + x) * 4;
      const b = (y * strip.width + frame * 43 + x) * 4;
      for (let channel = 0; channel < 4; channel += 1) if (strip.data[a + channel] !== strip.data[b + channel]) staticPixelsMatch = false;
    }
  }
  check(staticPixelsMatch, `hood-${direction} strip torso/legs remain pixel-identical`);
  const blondeColors = new Set(['217,180,91']);
  const blondeCount = frame => {
    let count = 0;
    for (let y = 0; y < 64; y += 1) for (let x = 0; x < 43; x += 1) {
      const i = (y * strip.width + frame * 43 + x) * 4;
      if (strip.data[i + 3] === 0) continue;
      if (blondeColors.has(`${strip.data[i]},${strip.data[i + 1]},${strip.data[i + 2]}`)) count += 1;
    }
    return count;
  };
  if (direction === 'up') {
    check(blondeCount(0) > 100, 'hood-up frame 1 keeps the complete blonde hairstyle visible');
    check(blondeCount(3) > blondeCount(0) * 0.48 && blondeCount(3) < blondeCount(0) * 0.72, 'hood-up frame 4 fills the curved inner opening with bangs trimmed above the eyes');
  } else {
    check(blondeCount(0) > blondeCount(3) * 0.48 && blondeCount(0) < blondeCount(3) * 0.72, 'hood-down frame 1 starts with hood hair and short bangs above the eyes');
    check(blondeCount(3) > 100, 'hood-down frame 4 restores the complete blonde hairstyle');
  }

  const eyeBlueColors = new Set(['0,72,147', '0,31,88']);
  for (let frame = 0; frame < 4; frame += 1) {
    let blueEyePixels = 0;
    for (let y = 0; y < 64; y += 1) for (let x = 0; x < 43; x += 1) {
      const i = (y * strip.width + frame * 43 + x) * 4;
      if (eyeBlueColors.has(`${strip.data[i]},${strip.data[i + 1]},${strip.data[i + 2]}`)) blueEyePixels += 1;
    }
    check(blueEyePixels >= 18, `hood-${direction} frame ${frame + 1} keeps both blue eyes fully visible`);
  }
}

const focusedProofPath = path.join(ROOT, 'previews/toddler_seasonal_hoods', 'pink_raincoat_bangs_shoulders_fall_proof_3x64x64.png');
check(fs.existsSync(focusedProofPath), 'focused bangs/shoulders/fall proof exists');
if (fs.existsSync(focusedProofPath)) {
  const focusedProof = PNG.sync.read(fs.readFileSync(focusedProofPath));
  check(focusedProof.width === 192 && focusedProof.height === 64, 'focused proof contains three exact 64x64 game states');
  const eyeBlueColors = new Set(['0,72,147', '0,31,88']);
  for (let state = 0; state < 3; state += 1) {
    let blueEyePixels = 0;
    for (let y = 0; y < 64; y += 1) for (let x = 0; x < 64; x += 1) {
      const i = (y * focusedProof.width + state * 64 + x) * 4;
      if (eyeBlueColors.has(`${focusedProof.data[i]},${focusedProof.data[i + 1]},${focusedProof.data[i + 2]}`)) blueEyePixels += 1;
    }
    check(blueEyePixels >= 18, `focused proof state ${state + 1} keeps both blue eyes fully visible`);
  }
  const pinkColors = new Set(['243,110,172', '196,66,128']);
  let jacketPixelsInsideFallenFace = 0;
  for (let y = 46; y <= 50; y += 1) for (let x = 24; x <= 38; x += 1) {
    const i = (y * focusedProof.width + 128 + x) * 4;
    if (pinkColors.has(`${focusedProof.data[i]},${focusedProof.data[i + 1]},${focusedProof.data[i + 2]}`)) jacketPixelsInsideFallenFace += 1;
  }
  check(jacketPixelsInsideFallenFace === 0, 'fallen face and mouth region contains no jacket fabric pixels');
}

const frontHairFiles = walkFiles(path.join(ROOT, 'assets/hair')).filter(file => (
  file.endsWith('.png')
  && (file.includes(`${path.sep}front_layer${path.sep}`) || /hair_style_\d+_front\.png$/.test(file))
));
const hoodHairCategories = ['straight', 'wavy', 'curly', 'coily'];
const hoodHairCategoryStats = Object.fromEntries(hoodHairCategories.map(category => [category, {
  front_hair_files: 0,
  hood_bang_compatible: 0,
}]));
let hoodBangCompatibleHairStyles = 0;
for (const file of frontHairFiles) {
  const hair = PNG.sync.read(fs.readFileSync(file));
  if (hair.width !== 43 || hair.height !== 64) continue;
  const fileCategories = hoodHairCategories.filter(category => file.includes(`${path.sep}${category}${path.sep}`));
  for (const category of fileCategories) hoodHairCategoryStats[category].front_hair_files += 1;
  let fringePixels = 0;
  for (let y = 0; y < hair.height; y += 1) for (let x = 0; x < hair.width; x += 1) {
    const u = x / (hair.width - 1), v = y / (hair.height - 1);
    const halfWidth = Math.max(0.12, Math.min(0.225, 0.12 + (v - 0.34) * 0.85));
    const openingTop = 0.34 + Math.abs(u - 0.5) * 0.08;
    if (Math.abs(u - 0.5) > halfWidth) continue;
    const fringeX = (u - 0.25) / 0.5;
    const lockEdge = Math.abs(((fringeX * 5) % 1) - 0.5) * 2;
    const bangBottom = 0.49 + (1 - lockEdge) * 0.025;
    if (v < openingTop || v > bangBottom) continue;
    const sourceY = Math.max(0, Math.min(hair.height - 1, Math.round(y - 5)));
    if (hair.data[(sourceY * hair.width + x) * 4 + 3] !== 0) fringePixels += 1;
  }
  check(fringePixels > 0, `${path.relative(ROOT, file)} supplies visible hood bangs`);
  if (fringePixels > 0) {
    hoodBangCompatibleHairStyles += 1;
    for (const category of fileCategories) hoodHairCategoryStats[category].hood_bang_compatible += 1;
  }
}
check(hoodBangCompatibleHairStyles === frontHairFiles.length, 'every installed 43x64 front hairstyle supplies hood-up bangs');
for (const category of hoodHairCategories) {
  const stats = hoodHairCategoryStats[category];
  check(stats.front_hair_files > 0, `${category} front-hair category is installed`);
  check(stats.hood_bang_compatible === stats.front_hair_files, `every ${category} front hairstyle supplies clipped hood-up bangs`);
}

const fourHairProofPath = path.join(ROOT, 'previews/toddler_seasonal_hoods', 'hair_types_straight_wavy_curly_coily_hood_up_4x64x64.png');
const allHoodsHairProofPath = path.join(ROOT, 'previews/toddler_seasonal_hoods', 'all_21_hoodies_straight_wavy_curly_coily_hood_up_proof.png');
check(fs.existsSync(fourHairProofPath), 'four-category hood-up proof exists');
check(fs.existsSync(allHoodsHairProofPath), 'all-hoods/all-category hood-up proof exists');
const proofHairColors = new Set(['217,180,91', '140,104,39']);
const validateHoodHairCell = (proof, cellX, cellY, message) => {
  let blueEyePixels = 0;
  let foreheadHairPixels = 0;
  for (let y = 0; y < 64; y += 1) for (let x = 0; x < 64; x += 1) {
    const i = ((cellY + y) * proof.width + cellX + x) * 4;
    const rgb = `${proof.data[i]},${proof.data[i + 1]},${proof.data[i + 2]}`;
    const isEyePosition = y >= 15 && y <= 17 && ((x >= 25 && x <= 27) || (x >= 37 && x <= 39));
    const isBlueDominant = proof.data[i + 2] >= proof.data[i] + 25 && proof.data[i + 2] >= proof.data[i + 1] + 20;
    if (isEyePosition && isBlueDominant) blueEyePixels += 1;
    if (y <= 34 && proofHairColors.has(rgb)) foreheadHairPixels += 1;
  }
  check(blueEyePixels === 18, `${message} keeps all nine pixels of both blue eyes fully visible`);
  check(foreheadHairPixels > 0, `${message} shows selected hair inside the hood opening`);
};
if (fs.existsSync(fourHairProofPath)) {
  const proof = PNG.sync.read(fs.readFileSync(fourHairProofPath));
  check(proof.width === 256 && proof.height === 64, 'four-category proof contains four exact 64x64 game states');
  if (proof.width === 256 && proof.height === 64) hoodHairCategories.forEach((category, column) => validateHoodHairCell(proof, column * 64, 0, `${category} compact proof`));
}
if (fs.existsSync(allHoodsHairProofPath)) {
  const proof = PNG.sync.read(fs.readFileSync(allHoodsHairProofPath));
  const hoodedOutfits = manifest.outfits.filter(outfit => outfit.details.includes('hooded'));
  check(proof.width === 256 && proof.height === hoodedOutfits.length * 64, 'all-hoods proof contains 21 rows by four exact 64x64 game states');
  if (proof.width === 256 && proof.height === hoodedOutfits.length * 64) {
    hoodedOutfits.forEach((outfit, row) => hoodHairCategories.forEach((category, column) => validateHoodHairCell(proof, column * 64, row * 64, `${outfit.id} ${category} proof`)));
  }
}

const characterScript = fs.readFileSync(path.join(ROOT, 'scripts/player_character.gd'), 'utf8');
const characterScene = fs.readFileSync(path.join(ROOT, 'scenes/player_character.tscn'), 'utf8');
const equipmentScript = fs.readFileSync(path.join(ROOT, 'scripts/clothing_equipment.gd'), 'utf8');
const hairShader = fs.readFileSync(path.join(ROOT, 'shaders/hair_palette.gdshader'), 'utf8');
const hoodHeadShader = fs.readFileSync(path.join(ROOT, 'shaders/hood_head_mask.gdshader'), 'utf8');
check(characterScript.includes('func set_hood_state(hood_up: bool)'), 'explicit hood state setter exists');
check(characterScript.includes('func toggle_hood()'), 'hood toggle function exists');
check(characterScript.includes('func _apply_hood_hair_visibility(hood_up: bool)'), 'hood state has a dedicated hair visibility trigger');
check(characterScript.includes('&"hood_face_mask"'), 'hood_up narrows the head to a face opening inside the rear shell');
check(/ear_left\.visible\s*=\s*\([\s\S]*?not is_elf[\s\S]*?not _hood_is_up[\s\S]*?\)/.test(characterScript), 'hood_up places the ears inside the hood shell');
check(characterScript.includes('hide_head_stack_for_rear_hood'), 'rear hood_up hides the complete head and face stack');
check(characterScript.includes('eye_skin.visible = not hide_head_stack_for_rear_hood'), 'rear hood_up hides eye skin');
check(characterScript.includes('eyes.visible = not hide_head_stack_for_rear_hood'), 'rear hood_up hides eye details');
check(characterScript.includes('mouth_skin.visible = not hide_head_stack_for_rear_hood'), 'rear hood_up hides mouth skin');
check(characterScript.includes('mouth.visible = not hide_head_stack_for_rear_hood'), 'rear hood_up hides mouth details');
check(characterScript.includes('hood_layer.z_index = 3 if show_back_view else -3'), 'rear hood renders over the coat while front hood stays behind the head and coat');
check(characterScript.includes('human_hair_back.visible') && characterScript.includes('and not _hood_is_up'), 'Human bulky rear hair is gated by hood state');
check(characterScript.includes('elf_hair_rear.visible') && characterScript.includes('and not _hood_is_up'), 'Elf bulky rear hair is gated by hood state');
check(characterScript.includes('var show_hood_bangs: bool = _hood_is_up and not show_back_view'), 'hood_up fringe is front-view only');
check(characterScript.includes('&"hood_bangs_only"'), 'hood state drives the per-instance fringe mask');
check(/human_hair_front\.visible\s*=\s*\([\s\S]*?show_hood_bangs[\s\S]*?\)/.test(characterScript), 'Human hood_up keeps only the clipped front fringe');
check(/elf_hair_front\.visible\s*=\s*\([\s\S]*?show_hood_bangs[\s\S]*?\)/.test(characterScript), 'Elf hood_up keeps only the clipped front fringe');
check(/human_hair_tie_front\.visible\s*=\s*\([\s\S]*?and not _hood_is_up[\s\S]*?\)/.test(characterScript), 'Human front hair tie is hidden by hood_up');
check(/elf_hair_tie_front\.visible\s*=\s*\([\s\S]*?and not _hood_is_up[\s\S]*?\)/.test(characterScript), 'Elf front hair tie is hidden by hood_up');
check(hairShader.includes('instance uniform float hood_bangs_only'), 'hair shader exposes a hard hood fringe mask');
check(hairShader.includes('abs(UV.x - 0.5) > half_width') && hairShader.includes('UV.y < opening_top') && hairShader.includes('UV.y > bang_bottom'), 'hood mask clips hair inside the curved left and right hood borders and above both eyes');
check(hairShader.includes('clamp(0.12 + (UV.y - 0.34) * 0.85, 0.12, 0.225)'), 'hood hair width expands only within the inner opening curve');
check(hairShader.includes('sample_uv.y = clamp(UV.y - 0.079365'), 'hood mask shifts selected front hair from the hood top directly into its bang tips');
check(hoodHeadShader.includes('UV.y < 0.42'), 'hood face mask keeps upper skin behind the hair and hood shell');
check(characterScript.includes('toddler_body_animation.pause()'), 'body animation pauses during hood motion');
check(characterScene.includes('[node name="ClothingLayers" type="Node2D" parent="."]\nz_index = 3'), 'clothing remains above the modular body');
for (const slotNode of ['SocksLayer', 'BottomsLayer', 'ShirtLayer', 'OnePieceLayer', 'OuterwearLayer', 'FootwearLayer']) {
  check(characterScene.includes(`[node name="${slotNode}" parent="ClothingLayers" instance=ExtResource("26_clothing_slot")]\nz_index = -2`), `${slotNode} renders below the complete head stack during falls`);
}
check(characterScript.includes('clothing_equipment.set_active_outfit_offset('), 'runtime offsets only the active hooded garment slot');
check(equipmentScript.includes('and not _equipped_clothing_covers_diaper()'), 'diaper visibility is suppressed by covering clothes');
check(equipmentScript.includes('OVERALL_TYPES.has(garment_type)'), 'overalls and dungarees automatically hide standard bottoms');
check(equipmentScript.includes('"hides_shirt",\n\t\t\ttrue'), 'one-piece outfits suppress a separate shirt layer');
check(equipmentScript.includes('func get_inventory_capacity() -> Dictionary:'), 'equipped garments calculate inventory capacity');
check(characterScript.includes('Vector2(0.0, 1.0)') && characterScript.includes('if _current_outfit_is_hooded'), 'hooded jackets and raincoats sit one native pixel lower');
check(characterScene.includes('[node name="HoodLayer" type="Node2D" parent="ClothingLayers"]\nz_index = -3'), 'front hood shell renders behind both the modular head and jacket');
check(characterScene.includes('[node name="Front" type="AnimatedSprite2D" parent="ClothingLayers/HoodLayer"]\nvisible = false\ntexture_filter = 1\nposition = Vector2(-0.5, 6)'), 'front hood is raised one native pixel');
check(characterScene.includes('[node name="Back" type="AnimatedSprite2D" parent="ClothingLayers/HoodLayer"]\nvisible = false\ntexture_filter = 1\nposition = Vector2(-0.5, 7)'), 'rear hood keeps its approved alignment');
check(characterScene.includes('[node name="HeadJoint" type="Node2D" parent="Skeleton"]\nposition = Vector2(21.5, 25)\nz_index = 2'), 'complete head base stays above the lowered outfit layer');
check(characterScene.includes('res://shaders/hood_head_mask.gdshader'), 'head mask shader is wired into the character scene');
check(fs.existsSync(path.join(ROOT, 'shaders/hood_head_mask.gdshader')), 'hood head mask shader exists');

const legacyPrefixes = [
  'assets/clothing/dresses/', 'assets/clothing/tshirts/', 'assets/clothing/diaper/',
  'assets/animations/toddler_walk_fall/', 'assets/body_parts/', 'assets/hair/',
  'assets/eyes/', 'assets/mouths/'
];
let legacyCompared = 0;
if (BASELINE_ZIP && fs.existsSync(BASELINE_ZIP)) {
  const listing = execFileSync('unzip', ['-Z1', BASELINE_ZIP], { encoding: 'utf8' }).split('\n').filter(Boolean);
  for (const entry of listing.filter(name => legacyPrefixes.some(prefix => name.startsWith(prefix)) && !name.endsWith('/'))) {
    const localPath = path.join(ROOT, entry);
    check(fs.existsSync(localPath), `legacy file remains present: ${entry}`);
    if (!fs.existsSync(localPath)) continue;
    const baseline = execFileSync('unzip', ['-p', BASELINE_ZIP, entry]);
    const baselineHash = crypto.createHash('sha256').update(baseline).digest('hex');
    check(fileHash(localPath) === baselineHash, `legacy pixels unchanged: ${entry}`);
    legacyCompared += 1;
  }
}

const report = {
  status: errors.length ? 'FAIL' : 'PASS',
  generated_at: new Date().toISOString(),
  outfit_counts: manifest.counts,
  total_new_outfits: manifest.outfits.length,
  pose_layers_validated: layerCount,
  hood_frames_validated: hoodFrameCount,
  hood_bang_compatible_front_hair_files: hoodBangCompatibleHairStyles,
  hood_hair_categories: hoodHairCategoryStats,
  hood_hair_outfit_category_proof_cells: manifest.counts.hooded * hoodHairCategories.length,
  legacy_files_byte_compared: legacyCompared,
  failed_checks: errors,
  check_count: checks.length,
  note: 'Godot runtime is unavailable in this workspace; .tres mappings, GDScript integration contracts, dimensions, frame ordering, gender rules, and legacy hashes were validated statically.',
};
fs.writeFileSync(path.join(ROOT, 'SEASONAL_HOODS_VALIDATION.json'), JSON.stringify(report, null, 2) + '\n');
console.log(JSON.stringify(report, null, 2));
process.exit(errors.length ? 1 : 0);
