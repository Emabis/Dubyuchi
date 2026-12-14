#!/usr/bin/env node

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const workRoot = path.resolve(root, '..', '..');
const baselineRoot = path.join(workRoot, 'toddler_dresses_all_48_installed');
const dressRoot = path.join(root, 'assets/clothing/dresses');
const exportRoot = path.join(root, 'exports/toddler_dresses_by_base');
const reportRoot = path.join(root, 'previews/toddler_dresses_surgical_retry');
const reportPath = path.join(reportRoot, 'surgical_change_report.json');
const manifest = JSON.parse(
  fs.readFileSync(path.join(dressRoot, 'manifest.json'), 'utf8'),
);
const changeReport = JSON.parse(fs.readFileSync(reportPath, 'utf8'));

function sha256(file) {
  return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

function alphaMaskMatches(firstFile, secondFile) {
  const first = PNG.sync.read(fs.readFileSync(firstFile));
  const second = PNG.sync.read(fs.readFileSync(secondFile));
  if (first.width !== second.width || first.height !== second.height) return false;
  for (let index = 3; index < first.data.length; index += 4) {
    if (first.data[index] !== second.data[index]) return false;
  }
  return true;
}

function assert(condition, message) {
  if (!condition) throw new Error(message);
}

function collectFiles(directory, relative = '') {
  const output = [];
  const current = path.join(directory, relative);
  for (const entry of fs.readdirSync(current, { withFileTypes: true })) {
    const next = path.join(relative, entry.name);
    if (entry.isDirectory()) output.push(...collectFiles(directory, next));
    else if (entry.isFile()) output.push(next.replaceAll(path.sep, '/'));
  }
  return output;
}

const changedAssetRecords = changeReport.changes.filter((entry) => entry.changedPixels > 0);
const changedAssetPaths = new Set(changedAssetRecords.map((entry) => entry.file));
assert(changeReport.changedPixelsOutsideAllowedMasks === 0, 'A pixel changed outside an approved mask.');
assert(manifest.designs.length === 48, `Expected 48 dresses; found ${manifest.designs.length}.`);
assert(manifest.allowed_bases.join(',') === 'human_girl,elf_girl', 'Girl-only base filter changed.');

let baseAssetCount = 0;
let unchangedBaseAssets = 0;
let changedBaseAssets = 0;
for (const design of manifest.designs) {
  for (const view of manifest.views) {
    for (const pose of manifest.poses) {
      const relative = `assets/clothing/dresses/${design.id}/${view}/${pose}.png`;
      const baseline = path.join(baselineRoot, relative);
      const output = path.join(root, relative);
      assert(fs.existsSync(output), `Missing dress asset: ${relative}`);
      baseAssetCount += 1;
      if (changedAssetPaths.has(relative)) {
        assert(sha256(output) !== sha256(baseline), `Expected changed asset still matches baseline: ${relative}`);
        changedBaseAssets += 1;
      } else {
        // Later fidelity passes are allowed to restore construction details and
        // patterns inside the already-approved fit. The alpha mask remains the
        // authoritative no-redesign/no-resize contract.
        assert(alphaMaskMatches(output, baseline), `Unapproved dress silhouette change: ${relative}`);
        unchangedBaseAssets += 1;
      }
    }
  }
}
assert(baseAssetCount === 768, `Expected 768 dress assets; found ${baseAssetCount}.`);

let exportCount = 0;
for (const base of manifest.allowed_bases) {
  for (const design of manifest.designs) {
    for (const view of manifest.views) {
      for (const pose of manifest.poses) {
        const installed = path.join(dressRoot, design.id, view, `${pose}.png`);
        const exported = path.join(exportRoot, base, design.id, view, `${pose}.png`);
        assert(fs.existsSync(exported), `Missing ${base} export: ${design.id}/${view}/${pose}`);
        assert(sha256(installed) === sha256(exported), `Export mismatch: ${base}/${design.id}/${view}/${pose}`);
        exportCount += 1;
      }
    }
  }
}
assert(exportCount === 1536, `Expected 1536 girl exports; found ${exportCount}.`);

const silhouetteReport = JSON.parse(
  fs.readFileSync(path.join(root, 'CLOTHING_FIDELITY_SILHOUETTE_VALIDATION.json'), 'utf8'),
);
assert(silhouetteReport.status === 'passed', 'Global clothing silhouette lock failed.');
assert(
  (silhouetteReport.accepted_documented_exceptions || []).length === 0,
  'Global clothing silhouette lock contains an exception.',
);

const inventory = fs.readFileSync(path.join(root, 'scripts/clothing_inventory.gd'), 'utf8');
const playerTest = fs.readFileSync(path.join(root, 'scripts/player_test.gd'), 'utf8');
assert((inventory.match(/"has_pockets": true/g) || []).length === 9, 'Pocket outfit count changed.');
assert(inventory.includes('max_item_count') && inventory.includes('max_weight_capacity'), 'Pocket limits missing.');
assert(playerTest.includes('KEY_C') && playerTest.includes('KEY_G') && playerTest.includes('KEY_E'), 'C/G/E controls changed.');

const validation = {
  status: 'passed',
  sourceCheckpoint: changeReport.sourceCheckpoint,
  dresses: manifest.designs.length,
  installedDressAssets: baseAssetCount,
  unchangedDetailedDressAssets: unchangedBaseAssets,
  surgicallyChangedDressAssets: changedBaseAssets,
  changedPixelsOutsideAllowedMasks: changeReport.changedPixelsOutsideAllowedMasks,
  girlExports: exportCount,
  unchangedDressSilhouettes: unchangedBaseAssets,
  globalClothingSilhouetteFilesChecked: silhouetteReport.checked_files,
  pocketOutfits: 9,
  controls: ['C clothes', 'G gender', 'E species'],
  targetPinafore: changeReport.targetPinafore,
  targetWinterSleeves: changeReport.targetWinterSleeves,
  targetFormalSleeves: changeReport.targetFormalSleeves,
};

fs.writeFileSync(
  path.join(reportRoot, 'validation_report.json'),
  `${JSON.stringify(validation, null, 2)}\n`,
);
console.log(JSON.stringify(validation, null, 2));
