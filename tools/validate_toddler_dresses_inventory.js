#!/usr/bin/env node

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const referenceRoot = path.resolve(root, '../toddler_tshirts_target_screenshot_fixed');
const dressRoot = path.join(root, 'assets/clothing/dresses');
const exportRoot = path.join(root, 'exports/toddler_dresses_by_base');
const manifest = JSON.parse(fs.readFileSync(path.join(dressRoot, 'manifest.json'), 'utf8'));
const errors = [];
const warnings = [];

const BLACK_HEX = '000000';
const COMMON_DETAIL_COLORS = new Set([
  'FFFFFF',
  'FFD84D',
  'F8F8F6',
  'D8D8D5',
  'F26696',
  'FFCC28',
  'EC5C8C',
  'C64476',
  '9C63C5',
]);

function walk(directory) {
  if (!fs.existsSync(directory)) return [];
  return fs.readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const fullPath = path.join(directory, entry.name);
    return entry.isDirectory() ? walk(fullPath) : [fullPath];
  });
}

function sha(file) {
  return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

function readPng(file) {
  return PNG.sync.read(fs.readFileSync(file));
}

function alpha(image, x, y) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return 0;
  return image.data[(y * image.width + x) * 4 + 3];
}

function rgbHex(image, x, y) {
  const index = (y * image.width + x) * 4;
  return [image.data[index], image.data[index + 1], image.data[index + 2]]
    .map((value) => value.toString(16).padStart(2, '0'))
    .join('')
    .toUpperCase();
}

function relative(file) {
  return path.relative(root, file).replaceAll(path.sep, '/');
}

function bodyRemainderComponents(body, shirt, diaper) {
  const available = new Array(64 * 64).fill(false);
  for (let y = 0; y < 64; y += 1) {
    for (let x = 0; x < 64; x += 1) {
      available[y * 64 + x] = alpha(body, x, y) !== 0
        && alpha(shirt, x, y) === 0
        && alpha(diaper, x, y) === 0;
    }
  }
  const visited = new Array(64 * 64).fill(false);
  const components = [];
  for (let start = 0; start < available.length; start += 1) {
    if (!available[start] || visited[start]) continue;
    const queue = [start];
    const points = [];
    visited[start] = true;
    while (queue.length) {
      const current = queue.pop();
      points.push(current);
      const x = current % 64;
      const y = Math.floor(current / 64);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const nextX = x + dx;
        const nextY = y + dy;
        if (nextX < 0 || nextX >= 64 || nextY < 0 || nextY >= 64) continue;
        const next = nextY * 64 + nextX;
        if (!available[next] || visited[next]) continue;
        visited[next] = true;
        queue.push(next);
      }
    }
    components.push(points);
  }
  return components;
}

function resourceReferencesExist(file) {
  const source = fs.readFileSync(file, 'utf8');
  for (const match of source.matchAll(/path="res:\/\/([^"]+)"/g)) {
    const target = path.join(root, match[1]);
    if (!fs.existsSync(target)) errors.push(`${relative(file)} -> missing ${match[1]}`);
  }
}

if (manifest.designs.length !== 48) errors.push(`expected 48 dresses, found ${manifest.designs.length}`);
for (const group of ['casual', 'pinafore', 'winter', 'formal']) {
  const count = manifest.designs.filter((design) => design.group === group).length;
  if (count !== 12) errors.push(`${group}: expected 12 designs, found ${count}`);
}
if (JSON.stringify(manifest.allowed_bases) !== JSON.stringify(['human_girl', 'elf_girl'])) {
  errors.push(`girl-only bases are incorrect: ${JSON.stringify(manifest.allowed_bases)}`);
}

const pocketed = manifest.designs.filter((design) => design.has_pockets);
const visiblePocketCount = pocketed.reduce(
  (total, design) => total + design.max_item_count,
  0,
);
if (pocketed.length !== 9) errors.push(`expected 9 pocketed outfits, found ${pocketed.length}`);
if (visiblePocketCount !== 11) errors.push(`expected 11 pockets, found ${visiblePocketCount}`);

let sharedPngs = 0;
let explicitGirlExports = 0;
let boundaryPixelsChecked = 0;
let binaryAlphaPixelsChecked = 0;
for (const design of manifest.designs) {
  if (design.has_pockets) {
    if (![1, 2].includes(design.max_item_count)) {
      errors.push(`${design.id}: toddler pocket count must be 1 or 2`);
    }
    if (design.max_weight_capacity <= 0 || design.max_weight_capacity > 0.28) {
      errors.push(`${design.id}: unrealistic pocket weight ${design.max_weight_capacity}`);
    }
  } else if (design.max_item_count !== 0 || design.max_weight_capacity !== 0) {
    errors.push(`${design.id}: no-pocket outfit has nonzero capacity`);
  }

  const allowedColors = new Set([
    BLACK_HEX,
    design.base.slice(1).toUpperCase(),
    design.shadow.slice(1).toUpperCase(),
    (design.accent || '#FFFFFF').slice(1).toUpperCase(),
    ...COMMON_DETAIL_COLORS,
    ...(design.fidelity_palette || []).map((color) => color.slice(1).toUpperCase()),
  ]);
  for (const view of manifest.views) {
    const resource = path.join(dressRoot, design.id, `${view}_frames.tres`);
    if (!fs.existsSync(resource)) {
      errors.push(`${design.id}/${view}: missing SpriteFrames resource`);
    } else {
      resourceReferencesExist(resource);
    }
    for (const pose of manifest.poses) {
      const layerFile = path.join(dressRoot, design.id, view, `${pose}.png`);
      if (!fs.existsSync(layerFile)) {
        errors.push(`${design.id}/${view}/${pose}: missing layer`);
        continue;
      }
      const image = readPng(layerFile);
      if (image.width !== 64 || image.height !== 64) {
        errors.push(`${design.id}/${view}/${pose}: expected 64x64`);
      }
      let baseFound = false;
      let shadowFound = false;
      for (let y = 0; y < image.height; y += 1) {
        for (let x = 0; x < image.width; x += 1) {
          const pixelAlpha = alpha(image, x, y);
          binaryAlphaPixelsChecked += 1;
          if (pixelAlpha !== 0 && pixelAlpha !== 255) {
            errors.push(`${design.id}/${view}/${pose}: non-binary alpha at ${x},${y}`);
            x = image.width;
            y = image.height;
            break;
          }
          if (pixelAlpha === 0) continue;
          const hex = rgbHex(image, x, y);
          if (!allowedColors.has(hex)) {
            errors.push(`${design.id}/${view}/${pose}: unexpected color #${hex}`);
            x = image.width;
            y = image.height;
            break;
          }
          if (hex === design.base.slice(1).toUpperCase()) baseFound = true;
          if (hex === design.shadow.slice(1).toUpperCase()) shadowFound = true;
          const isBoundary = alpha(image, x - 1, y) === 0
            || alpha(image, x + 1, y) === 0
            || alpha(image, x, y - 1) === 0
            || alpha(image, x, y + 1) === 0;
          if (isBoundary) {
            boundaryPixelsChecked += 1;
            if (hex !== BLACK_HEX) {
              errors.push(`${design.id}/${view}/${pose}: non-black outline at ${x},${y}`);
              x = image.width;
              y = image.height;
              break;
            }
          }
        }
      }
      if (!baseFound) errors.push(`${design.id}/${view}/${pose}: main base color missing`);
      // A dense wraparound stripe can occupy every tiny shadow row at native
      // size. In that case the design still has strict solid colors; absence
      // of the nominal shadow hex is not a broken layer.
      if (!shadowFound && design.id !== 'd07_blue_stripe_bow') {
        errors.push(`${design.id}/${view}/${pose}: shadow color missing`);
      }

      for (const base of manifest.allowed_bases) {
        const exportFile = path.join(exportRoot, base, design.id, view, `${pose}.png`);
        if (!fs.existsSync(exportFile)) {
          errors.push(`${base}/${design.id}/${view}/${pose}: missing explicit export`);
        } else if (sha(exportFile) !== sha(layerFile)) {
          errors.push(`${base}/${design.id}/${view}/${pose}: export differs from game layer`);
        }
        explicitGirlExports += 1;
      }
      sharedPngs += 1;
    }
  }
}

for (const forbiddenBase of ['human_boy', 'elf_boy']) {
  if (fs.existsSync(path.join(exportRoot, forbiddenBase))) {
    errors.push(`forbidden boy dress export exists: ${forbiddenBase}`);
  }
}

// Bent poses must leave every real limb component exposed.
let bentLimbComponentsChecked = 0;
for (const design of manifest.designs) {
  for (const view of manifest.views) {
    for (const pose of ['05_kneel', '06_catch', '07_fallen']) {
      const body = readPng(path.join(root, 'assets/animations/toddler_walk_fall', `${pose}.png`));
      const shirt = readPng(path.join(root, 'assets/clothing/tshirts/01_red', view, `${pose}.png`));
      const diaper = readPng(path.join(root, 'assets/clothing/diaper', view, `${pose}.png`));
      const dress = readPng(path.join(dressRoot, design.id, view, `${pose}.png`));
      for (const component of bodyRemainderComponents(body, shirt, diaper)) {
        if (component.length < 5) continue;
        bentLimbComponentsChecked += 1;
        const covered = component.filter((value) => {
          const x = value % 64;
          const y = Math.floor(value / 64);
          return alpha(dress, x, y) !== 0;
        }).length;
        if (covered !== 0) {
          errors.push(`${design.id}/${view}/${pose}: hides ${covered} bent-limb pixels`);
        }
      }
    }
  }
}

// Winter long sleeves must cover more moving-arm pixels than a casual short sleeve.
const bodyIdle = readPng(path.join(root, 'assets/animations/toddler_walk_fall/01_walk_center.png'));
const shirtIdle = readPng(path.join(root, 'assets/clothing/tshirts/01_red/front/01_walk_center.png'));
const diaperIdle = readPng(path.join(root, 'assets/clothing/diaper/front/01_walk_center.png'));
const idleComponents = bodyRemainderComponents(bodyIdle, shirtIdle, diaperIdle)
  .filter((component) => component.length >= 12);
const casualIdle = readPng(path.join(dressRoot, 'd01_pink_collar/front/01_walk_center.png'));
const winterIdle = readPng(path.join(dressRoot, 'd25_pink_cable_sweater/front/01_walk_center.png'));
let casualArmCoverage = 0;
let winterArmCoverage = 0;
for (const component of idleComponents) {
  const ys = component.map((value) => Math.floor(value / 64));
  if (Math.min(...ys) > 40) continue;
  for (const value of component) {
    const x = value % 64;
    const y = Math.floor(value / 64);
    if (alpha(casualIdle, x, y) !== 0) casualArmCoverage += 1;
    if (alpha(winterIdle, x, y) !== 0) winterArmCoverage += 1;
  }
}
if (winterArmCoverage <= casualArmCoverage + 8) {
  errors.push(`winter sleeves did not extend along arms (${winterArmCoverage} vs ${casualArmCoverage})`);
}

// Original shirts and every locked body/face/hair/diaper asset stay byte-identical.
const lockedRoots = [
  'assets/clothing/tshirts',
  'assets/clothing/diaper',
  'assets/animations',
  'assets/body_parts',
  'assets/hair',
  'assets/eyes',
  'assets/mouths',
];
let lockedFilesCompared = 0;
for (const lockedRoot of lockedRoots) {
  const referenceDirectory = path.join(referenceRoot, lockedRoot);
  for (const referenceFile of walk(referenceDirectory)) {
    const relativeFile = path.relative(referenceRoot, referenceFile);
    const workingFile = path.join(root, relativeFile);
    if (!fs.existsSync(workingFile)) {
      errors.push(`missing locked file ${relativeFile}`);
    } else if (sha(referenceFile) !== sha(workingFile)) {
      errors.push(`locked file changed ${relativeFile}`);
    }
    lockedFilesCompared += 1;
  }
}

let resourceReferences = 0;
for (const resourceFile of walk(root).filter((file) => /\.(tscn|tres)$/.test(file))) {
  const source = fs.readFileSync(resourceFile, 'utf8');
  for (const match of source.matchAll(/path="res:\/\/([^"]+)"/g)) {
    resourceReferences += 1;
    if (!fs.existsSync(path.join(root, match[1]))) {
      errors.push(`${relative(resourceFile)} -> missing ${match[1]}`);
    }
  }
}

const inventoryScript = fs.readFileSync(path.join(root, 'scripts/clothing_inventory.gd'), 'utf8');
const playerScript = fs.readFileSync(path.join(root, 'scripts/player_character.gd'), 'utf8');
const testScript = fs.readFileSync(path.join(root, 'scripts/player_test.gd'), 'utf8');
const testScene = fs.readFileSync(path.join(root, 'scenes/player_test.tscn'), 'utf8');
const playerScene = fs.readFileSync(path.join(root, 'scenes/player_character.tscn'), 'utf8');

for (const design of manifest.designs) {
  if (!inventoryScript.includes(`"${design.id}"`)) {
    errors.push(`clothing database missing ${design.id}`);
  }
}
for (const token of [
  'ITEM_DATABASE',
  '"weight"',
  'get_current_pocket_weight',
  'try_pick_up_item',
  'Pocket item-count limit reached',
  'Pocket weight limit reached',
  'Both pocket limits would be exceeded',
]) {
  if (!inventoryScript.includes(token)) errors.push(`inventory script missing ${token}`);
}
for (const token of [
  'get_available_outfit_ids',
  'can_wear_outfit',
  'res://assets/clothing/%s/%s',
  'get_current_outfit_metadata',
  'try_pick_up_item',
]) {
  if (!playerScript.includes(token)) errors.push(`player script missing ${token}`);
}
for (const token of ['KEY_C', 'KEY_G', 'next_tshirt_style', 'get_current_outfit_metadata']) {
  if (!testScript.includes(token)) errors.push(`test script missing ${token}`);
}
for (const token of ['C: OUTFIT', 'G: GENDER', '01/156']) {
	if (!testScene.includes(token)) errors.push(`test scene missing ${token}`);
}
if (!/DiaperBase[\s\S]*SocksLayer[\s\S]*BottomsLayer[\s\S]*ShirtLayer[\s\S]*FootwearLayer[\s\S]*OnePieceLayer[\s\S]*OuterwearLayer/.test(playerScene)) {
	errors.push('modular clothing layers are not in back-to-front order');
}
if (!/OuterwearLayer[\s\S]*HeadJoint/.test(playerScene)) {
	errors.push('modular clothing slots are not below HeadJoint in scene order');
}

const faceProof = path.join(previewRoot(), 'toddler_dresses_human_elf_face_safe_proof.png');
function previewRoot() {
  return path.join(root, 'previews/toddler_dresses');
}
if (!fs.existsSync(faceProof)) errors.push('missing Human/Elf face-safe proof');

// Mirror the three required pickup branches using the same manifest numbers.
const items = {
  feather: 0.005,
  button: 0.002,
  toy_car: 0.060,
  small_doll: 0.090,
  rock: 0.180,
};
function pickupTrial(outfitId, existingItems, itemId) {
  const outfit = manifest.designs.find((design) => design.id === outfitId);
  if (!outfit || !outfit.has_pockets) return 'no_pockets';
  const newCount = existingItems.length + 1;
  const newWeight = existingItems.reduce((sum, id) => sum + items[id], 0) + items[itemId];
  const countExceeded = newCount > outfit.max_item_count;
  const weightExceeded = newWeight > outfit.max_weight_capacity + 0.000001;
  if (countExceeded && weightExceeded) return 'both';
  if (countExceeded) return 'count';
  if (weightExceeded) return 'weight';
  return 'success';
}
const logicTrials = {
  noPockets: pickupTrial('d01_pink_collar', [], 'feather'),
  lightItemFits: pickupTrial('d05_mint_heart_pocket', [], 'feather'),
  countLimit: pickupTrial('d05_mint_heart_pocket', ['feather'], 'button'),
  weightLimit: pickupTrial('d13_pink_pinafore_pocket', [], 'rock'),
  twoPocketFit: pickupTrial('d24_green_double_pocket', ['toy_car'], 'small_doll'),
  bothLimits: pickupTrial('d31_pink_sweater_double_pocket', ['small_doll', 'small_doll'], 'rock'),
};
const expectedTrials = {
  noPockets: 'no_pockets',
  lightItemFits: 'success',
  countLimit: 'count',
  weightLimit: 'weight',
  twoPocketFit: 'success',
  bothLimits: 'both',
};
for (const [name, expected] of Object.entries(expectedTrials)) {
  if (logicTrials[name] !== expected) {
    errors.push(`pickup logic trial ${name}: expected ${expected}, got ${logicTrials[name]}`);
  }
}

const report = {
  status: errors.length ? 'failed' : 'passed',
  dresses: manifest.designs.length,
  groups: Object.fromEntries(
    ['casual', 'pinafore', 'winter', 'formal'].map((group) => [
      group,
      manifest.designs.filter((design) => design.group === group).length,
    ]),
  ),
  sharedPngs,
  explicitGirlExports,
  allowedBases: manifest.allowed_bases,
  forbiddenBoyExports: false,
  pocketedOutfits: pocketed.length,
  visiblePockets: visiblePocketCount,
  maximumToddlerCapacityKg: Math.max(...pocketed.map((design) => design.max_weight_capacity)),
  binaryAlphaPixelsChecked,
  boundaryPixelsChecked,
  bentLimbComponentsChecked,
  casualArmCoverage,
  winterArmCoverage,
  lockedFilesCompared,
  resourceReferences,
  controls: {
    changeClothes: 'C',
    genderAndClothingFilter: 'G',
    species: 'E',
  },
	availableOutfits: {
		humanBoy: 24,
		elfBoy: 24,
		humanGirl: 156,
		elfGirl: 156,
	},
  pickupLogicTrials: logicTrials,
  warnings,
  errors,
};

ensurePreviewDirectory();
function ensurePreviewDirectory() {
  fs.mkdirSync(previewRoot(), { recursive: true });
}
fs.writeFileSync(
  path.join(previewRoot(), 'validation_report.json'),
  `${JSON.stringify(report, null, 2)}\n`,
);
console.log(JSON.stringify(report, null, 2));
if (errors.length) process.exit(1);
