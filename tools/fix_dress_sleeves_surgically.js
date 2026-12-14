#!/usr/bin/env node

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const workRoot = path.resolve(root, '..', '..');
const baselineRoot = path.join(workRoot, 'toddler_dresses_all_48_installed');
const donorRoot = path.join(workRoot, 'toddler_dresses_full_fidelity_fix', 'project');

const dressRoot = path.join(root, 'assets/clothing/dresses');
const baselineDressRoot = path.join(baselineRoot, 'assets/clothing/dresses');
const donorDressRoot = path.join(donorRoot, 'assets/clothing/dresses');
const bodyRoot = path.join(root, 'assets/animations/toddler_walk_fall');
const shirtRoot = path.join(root, 'assets/clothing/tshirts/01_red');
const diaperRoot = path.join(root, 'assets/clothing/diaper');
const exportRoot = path.join(root, 'exports/toddler_dresses_by_base');
const reportRoot = path.join(root, 'previews/toddler_dresses_surgical_retry');

const manifest = JSON.parse(
  fs.readFileSync(path.join(dressRoot, 'manifest.json'), 'utf8'),
);

const TARGET_PINAFORE = 'd13_pink_pinafore_pocket';
const TARGET_WINTER = manifest.designs
  .filter((design) => design.group === 'winter')
  .map((design) => design.id);
const TARGET_FORMAL = manifest.designs
  .filter((design) => ['d37_red_pearl_bow', 'd38_lilac_collar_bow'].includes(design.id))
  .map((design) => design.id);
const TARGET_SLEEVES = [...TARGET_WINTER, ...TARGET_FORMAL];
// The two arms are separately visible in the five walking/stumble poses.
// In kneel/catch/fallen, one arm merges into the crouched body component, and
// the detailed baseline already has the correct occlusion. Do not touch it.
const SLEEVE_POSES = manifest.poses.slice(0, 5);
const PINAFORE_POSES = manifest.poses.slice(0, 6);

const POSE_SPECS = {
  '00_walk_left': { index: 0, center: 34, neckY: 23, waistY: 34 },
  '01_walk_center': { index: 1, center: 32, neckY: 23, waistY: 34 },
  '02_walk_right': { index: 2, center: 32, neckY: 24, waistY: 34 },
  '03_overstep': { index: 3, center: 29, neckY: 25, waistY: 35 },
  '04_stumble': { index: 4, center: 30, neckY: 28, waistY: 38 },
  '05_kneel': { index: 5, center: 28, neckY: 37, waistY: 43 },
  '06_catch': { index: 6, center: 25, neckY: 41, waistY: 48 },
  '07_fallen': { index: 7, center: 31, neckY: 45, waistY: 49 },
};

function ensureDir(directory) {
  fs.mkdirSync(directory, { recursive: true });
}

function readPng(file) {
  return PNG.sync.read(fs.readFileSync(file));
}

function writePng(file, image) {
  ensureDir(path.dirname(file));
  fs.writeFileSync(file, PNG.sync.write(image, { colorType: 6 }));
}

function getPixel(image, x, y) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) {
    return [0, 0, 0, 0];
  }
  const offset = (y * image.width + x) * 4;
  return [
    image.data[offset],
    image.data[offset + 1],
    image.data[offset + 2],
    image.data[offset + 3],
  ];
}

function setPixel(image, x, y, color) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return;
  const offset = (y * image.width + x) * 4;
  image.data[offset] = color[0];
  image.data[offset + 1] = color[1];
  image.data[offset + 2] = color[2];
  image.data[offset + 3] = color[3];
}

function hasAlpha(image, x, y) {
  return getPixel(image, x, y)[3] !== 0;
}

function samePixel(first, second) {
  return first[0] === second[0]
    && first[1] === second[1]
    && first[2] === second[2]
    && first[3] === second[3];
}

function sha256(file) {
  return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

function bodyRemainderComponents(body, approvedShirt, diaper) {
  const available = new Array(64 * 64).fill(false);
  for (let y = 0; y < 64; y += 1) {
    for (let x = 0; x < 64; x += 1) {
      available[y * 64 + x] = hasAlpha(body, x, y)
        && !hasAlpha(approvedShirt, x, y)
        && !hasAlpha(diaper, x, y);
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

function componentBounds(points) {
  const xs = points.map((value) => value % 64);
  const ys = points.map((value) => Math.floor(value / 64));
  return {
    minX: Math.min(...xs),
    maxX: Math.max(...xs),
    minY: Math.min(...ys),
    maxY: Math.max(...ys),
    centerX: (Math.min(...xs) + Math.max(...xs)) / 2,
  };
}

function selectArmComponents(body, approvedShirt, diaper, spec) {
  const allComponents = bodyRemainderComponents(body, approvedShirt, diaper)
    .map((points) => ({ points, ...componentBounds(points) }));
  const candidates = allComponents
    .filter((component) => component.points.length >= 4)
    .filter((component) => component.minY <= spec.waistY + 6)
    .filter((component) => Math.abs(component.centerX - spec.center) >= 5)
    .filter((component) => component.maxY <= spec.waistY + 12);

  const selected = [];
  for (const side of ['left', 'right']) {
    const sideCandidates = candidates.filter((component) => (
      side === 'left'
        ? component.centerX < spec.center - 4
        : component.centerX > spec.center + 4
    ));
    sideCandidates.sort((first, second) => (
      second.points.length - first.points.length
      || first.minY - second.minY
    ));
    if (!sideCandidates.length) {
      const summary = allComponents.map((component) => ({
        points: component.points.length,
        minX: component.minX,
        maxX: component.maxX,
        minY: component.minY,
        maxY: component.maxY,
        centerX: component.centerX,
      }));
      throw new Error(
        `Could not identify ${side} arm for pose ${spec.index}: ${JSON.stringify(summary)}`,
      );
    }
    selected.push({ side, ...sideCandidates[0] });
  }
  return selected;
}

function dilatedArmMask(arms, radius = 1) {
  const mask = new Set();
  for (const arm of arms) {
    for (const value of arm.points) {
      const x = value % 64;
      const y = Math.floor(value / 64);
      for (let dy = -radius; dy <= radius; dy += 1) {
        for (let dx = -radius; dx <= radius; dx += 1) {
          const nextX = x + dx;
          const nextY = y + dy;
          if (nextX < 0 || nextX >= 64 || nextY < 0 || nextY >= 64) continue;
          mask.add(nextY * 64 + nextX);
        }
      }
    }
  }
  return mask;
}

function pinaforeRepairMask(spec) {
  const mask = new Set();
  const top = spec.neckY + 1;
  const bottom = spec.waistY + 1;
  for (let y = top; y <= bottom; y += 1) {
    const poseLean = spec.index >= 3 ? Math.round((y - top) * 0.08) : 0;
    const center = spec.center + poseLean;
    for (let x = center - 9; x <= center + 9; x += 1) {
      if (x >= 0 && x < 64 && y >= 0 && y < 64) mask.add(y * 64 + x);
    }
  }
  return mask;
}

function copyDonorWithinMask(baseline, donor, mask) {
  let changedPixels = 0;
  for (const value of mask) {
    const x = value % 64;
    const y = Math.floor(value / 64);
    const before = getPixel(baseline, x, y);
    const after = getPixel(donor, x, y);
    if (!samePixel(before, after)) changedPixels += 1;
    setPixel(baseline, x, y, after);
  }
  return changedPixels;
}

function countDifferences(first, second, allowedMask) {
  let total = 0;
  let outsideMask = 0;
  for (let y = 0; y < first.height; y += 1) {
    for (let x = 0; x < first.width; x += 1) {
      if (samePixel(getPixel(first, x, y), getPixel(second, x, y))) continue;
      total += 1;
      if (!allowedMask.has(y * 64 + x)) outsideMask += 1;
    }
  }
  return { total, outsideMask };
}

function copyToGirlExports(designId, view, pose, source) {
  for (const base of manifest.allowed_bases) {
    const destination = path.join(exportRoot, base, designId, view, `${pose}.png`);
    ensureDir(path.dirname(destination));
    fs.copyFileSync(source, destination);
  }
}

const changes = [];
const armSelections = [];

for (const view of manifest.views) {
  for (const pose of SLEEVE_POSES) {
    const spec = POSE_SPECS[pose];
    const body = readPng(path.join(bodyRoot, `${pose}.png`));
    const approvedShirt = readPng(path.join(shirtRoot, view, `${pose}.png`));
    const diaper = readPng(path.join(diaperRoot, view, `${pose}.png`));
    const arms = selectArmComponents(body, approvedShirt, diaper, spec);
    const sleeveMask = dilatedArmMask(arms, 1);
    armSelections.push({
      view,
      pose,
      arms: arms.map((arm) => ({
        side: arm.side,
        pointCount: arm.points.length,
        bounds: {
          minX: arm.minX,
          maxX: arm.maxX,
          minY: arm.minY,
          maxY: arm.maxY,
        },
      })),
      maskPixelCount: sleeveMask.size,
    });

    for (const designId of TARGET_SLEEVES) {
      const relative = path.join(designId, view, `${pose}.png`);
      const baselineFile = path.join(baselineDressRoot, relative);
      const donorFile = path.join(donorDressRoot, relative);
      const outputFile = path.join(dressRoot, relative);
      const baseline = readPng(baselineFile);
      const donor = readPng(donorFile);
      const output = readPng(baselineFile);
      const attempted = copyDonorWithinMask(output, donor, sleeveMask);
      const diff = countDifferences(baseline, output, sleeveMask);
      if (diff.outsideMask !== 0) {
        throw new Error(`Sleeve edit escaped its mask: ${relative}`);
      }
      writePng(outputFile, output);
      copyToGirlExports(designId, view, pose, outputFile);
      changes.push({
        kind: designId.startsWith('d3') && ['d37_red_pearl_bow', 'd38_lilac_collar_bow'].includes(designId)
          ? 'short_sleeve_match'
          : 'long_sleeve_match',
        file: path.relative(root, outputFile),
        changedPixels: diff.total,
        attemptedPixels: attempted,
        outsideAllowedMask: diff.outsideMask,
        baselineSha256: sha256(baselineFile),
        outputSha256: sha256(outputFile),
      });
    }
  }
}

for (const view of manifest.views) {
  for (const pose of PINAFORE_POSES) {
    const spec = POSE_SPECS[pose];
    const mask = pinaforeRepairMask(spec);
    const relative = path.join(TARGET_PINAFORE, view, `${pose}.png`);
    const baselineFile = path.join(baselineDressRoot, relative);
    const donorFile = path.join(donorDressRoot, relative);
    const outputFile = path.join(dressRoot, relative);
    const baseline = readPng(baselineFile);
    const donor = readPng(donorFile);
    const output = readPng(baselineFile);
    const attempted = copyDonorWithinMask(output, donor, mask);
    const diff = countDifferences(baseline, output, mask);
    if (diff.outsideMask !== 0) {
      throw new Error(`Pinafore edit escaped its mask: ${relative}`);
    }
    writePng(outputFile, output);
    copyToGirlExports(TARGET_PINAFORE, view, pose, outputFile);
    changes.push({
      kind: 'pinafore_straps_and_bib_only',
      file: path.relative(root, outputFile),
      changedPixels: diff.total,
      attemptedPixels: attempted,
      outsideAllowedMask: diff.outsideMask,
      baselineSha256: sha256(baselineFile),
      outputSha256: sha256(outputFile),
    });
  }
}

ensureDir(reportRoot);
const report = {
  status: 'surgical-dress-repair-complete',
  sourceCheckpoint: 'DubyuchiIntro_TODDLER_ALL_48_DRESSES_INSTALLED_IN_GAME.zip',
  policy: 'Every output begins from the detailed baseline. Only arm masks and the d13 bib/strap mask may change.',
  dressCount: manifest.designs.length,
  targetPinafore: TARGET_PINAFORE,
  targetWinterSleeves: TARGET_WINTER,
  targetFormalSleeves: TARGET_FORMAL,
  editableSleevePoses: SLEEVE_POSES,
  editablePinaforePoses: PINAFORE_POSES,
  untouchedSleevePoses: manifest.poses.slice(5),
  untouchedPinaforeFallPoses: manifest.poses.slice(6),
  changedAssetRecords: changes.filter((entry) => entry.changedPixels > 0).length,
  unchangedTargetRecords: changes.filter((entry) => entry.changedPixels === 0).length,
  changedPixels: changes.reduce((sum, entry) => sum + entry.changedPixels, 0),
  changedPixelsOutsideAllowedMasks: changes.reduce((sum, entry) => sum + entry.outsideAllowedMask, 0),
  changes,
  armSelections,
};
fs.writeFileSync(
  path.join(reportRoot, 'surgical_change_report.json'),
  `${JSON.stringify(report, null, 2)}\n`,
);

console.log(JSON.stringify({
  status: report.status,
  changedAssetRecords: report.changedAssetRecords,
  unchangedTargetRecords: report.unchangedTargetRecords,
  changedPixels: report.changedPixels,
  changedPixelsOutsideAllowedMasks: report.changedPixelsOutsideAllowedMasks,
}, null, 2));
