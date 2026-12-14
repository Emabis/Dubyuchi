#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const dressRoot = path.join(root, 'assets/clothing/dresses');
const manifest = JSON.parse(fs.readFileSync(path.join(dressRoot, 'manifest.json'), 'utf8'));
const errors = [];
const details = {};

function readPng(file) {
  return PNG.sync.read(fs.readFileSync(file));
}

function pixel(image, x, y) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return [0, 0, 0, 0];
  const offset = (y * image.width + x) * 4;
  return [image.data[offset], image.data[offset + 1], image.data[offset + 2], image.data[offset + 3]];
}

function hex(color) {
  return color.slice(0, 3).map((value) => value.toString(16).padStart(2, '0')).join('').toUpperCase();
}

function countHex(image, wanted) {
  let count = 0;
  for (let y = 0; y < image.height; y += 1) {
    for (let x = 0; x < image.width; x += 1) {
      const color = pixel(image, x, y);
      if (color[3] !== 0 && hex(color) === wanted) count += 1;
    }
  }
  return count;
}

function colorRows(image, wanted) {
  const rows = [];
  for (let y = 0; y < image.height; y += 1) {
    let found = false;
    for (let x = 0; x < image.width; x += 1) {
      const color = pixel(image, x, y);
      if (color[3] !== 0 && hex(color) === wanted) {
        found = true;
        break;
      }
    }
    if (found) rows.push(y);
  }
  return rows;
}

function image(designId, view, pose) {
  return readPng(path.join(dressRoot, designId, view, `${pose}.png`));
}

// 07: reference has wraparound blue stripes on front and back, including the
// sleeve-height rows, plus a pink bow and a purple waist band on the front.
for (const pose of manifest.poses) {
  for (const view of manifest.views) {
    const current = image('d07_blue_stripe_bow', view, pose);
    const blueRows = colorRows(current, '80B0E0');
    if (blueRows.length < 3) errors.push(`d07/${view}/${pose}: fewer than 3 blue stripe rows`);
    if (pose.startsWith('0') && Number.parseInt(pose.slice(0, 2), 10) <= 5) {
      const poseIndex = Number.parseInt(pose.slice(0, 2), 10);
      if (poseIndex <= 4 && blueRows.length && Math.min(...blueRows) > 31) {
        errors.push(`d07/${view}/${pose}: stripes do not reach sleeve/upper-body height`);
      }
      if (view === 'front' && countHex(current, 'EC5C8C') < 2) {
        errors.push(`d07/front/${pose}: pink bow missing`);
      }
      if (countHex(current, '9C63C5') < 2) {
        errors.push(`d07/${view}/${pose}: purple waist band missing`);
      }
    }
  }
}

// 19: striped pinafore reference has white sleeves, blue straps/bib/skirt,
// wraparound white bands, and a front bib pocket.
for (const view of manifest.views) {
  const current = image('d19_blue_stripe_pinafore_pocket', view, '01_walk_center');
  details[`d19_${view}_white_pixels`] = countHex(current, 'FFFFFF') + countHex(current, 'F8F8F6');
  if (details[`d19_${view}_white_pixels`] < 20) errors.push(`d19/${view}: white undershirt/stripes missing`);
  if (countHex(current, '89B7E6') < 100) errors.push(`d19/${view}: blue pinafore body missing`);
}

// 23: exact reference construction requires white sleeves, pink straps/bib,
// gold strap fasteners, a front pocket, waist seam, and skirt polka dots.
const d23Front = image('d23_pink_polka_pocket', 'front', '01_walk_center');
const d23Back = image('d23_pink_polka_pocket', 'back', '01_walk_center');
for (const [name, current] of [['front', d23Front], ['back', d23Back]]) {
  const whiteCount = countHex(current, 'FFFFFF') + countHex(current, 'F8F8F6');
  const goldCount = countHex(current, 'FFD84D');
  const shadowCount = countHex(current, 'D64E7B');
  details[`d23_${name}`] = { whiteCount, goldCount, shadowCount };
  if (whiteCount < 15) errors.push(`d23/${name}: white sleeves/dots missing`);
  if (goldCount < 2) errors.push(`d23/${name}: two gold strap fasteners missing`);
  if (shadowCount < 20) errors.push(`d23/${name}: straps/bib/waist construction missing`);
}
const d23FrontPocketOpening = Array.from({ length: 9 }, (_, index) => 28 + index)
  .filter((x) => hex(pixel(d23Front, x, 30)) === 'D64E7B').length;
const d23BackPocketOpening = Array.from({ length: 9 }, (_, index) => 28 + index)
  .filter((x) => hex(pixel(d23Back, x, 30)) === 'D64E7B').length;
details.d23_pocket_opening = { front: d23FrontPocketOpening, back: d23BackPocketOpening };
if (d23FrontPocketOpening < 5 || d23BackPocketOpening > 2) {
  errors.push('d23/front: dedicated front bib pocket opening is not distinguishable from back');
}

// Pattern and trim classes that must wrap onto the back.
const wrapChecks = [
  ['d03_lavender_flower_hem', 'FFFFFF'],
  ['d04_blue_daisy', 'FFFFFF'],
  ['d08_yellow_lace_collar', 'FFFFFF'],
  ['d09_purple_polkas', 'FFFFFF'],
  ['d28_mint_fair_isle', 'FFFFFF'],
  ['d29_cream_pink_hearts', 'F08BA8'],
  ['d34_blue_turtleneck_hem', 'FFFFFF'],
  ['d37_red_pearl_bow', 'FFFFFF'],
  ['d40_pink_tiered', 'D45E8E'],
  ['d41_navy_heart_hem', 'FFFFFF'],
  ['d42_yellow_pearl_lace', 'FFFFFF'],
  ['d43_blue_side_bow_flowers', 'FFFFFF'],
  ['d44_purple_ruffle_hem', 'FFFFFF'],
  ['d45_mint_collar_bow', 'FFFFFF'],
  ['d46_magenta_pearl_bow', 'FFFFFF'],
  ['d48_royal_blue_collar', 'FFFFFF'],
];
for (const [designId, color] of wrapChecks) {
  const back = image(designId, 'back', '01_walk_center');
  if (countHex(back, color) === 0) errors.push(`${designId}: wraparound back detail missing`);
}

const report = {
  status: errors.length ? 'failed' : 'passed',
  exactTargets: ['d07_blue_stripe_bow', 'd19_blue_stripe_pinafore_pocket', 'd23_pink_polka_pocket'],
  wraparoundPatternsChecked: wrapChecks.length,
  details,
  errors,
};
fs.writeFileSync(
  path.join(root, 'previews/toddler_dresses_reference_rebuild/reference_fidelity_validation.json'),
  `${JSON.stringify(report, null, 2)}\n`,
);
console.log(JSON.stringify(report, null, 2));
if (errors.length) process.exit(1);
