#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const dressRoot = path.join(root, 'assets/clothing/dresses');
const poseRoot = path.join(root, 'assets/animations/toddler_walk_fall');
const diaperRoot = path.join(root, 'assets/clothing/diaper');
const candidateRoot = path.join(root, 'reference_rebuild_candidates');
const previewRoot = path.join(root, 'previews/toddler_dresses_reference_rebuild');
const manifest = JSON.parse(
  fs.readFileSync(path.join(dressRoot, 'manifest.json'), 'utf8'),
);

const POSES = manifest.poses;
const VIEWS = manifest.views;
const TARGET_IDS = [
  'd01_pink_collar',
  'd07_blue_stripe_bow',
  'd19_blue_stripe_pinafore_pocket',
  'd23_pink_polka_pocket',
];
const DESIGNS = manifest.designs;

const TRANSPARENT = [0, 0, 0, 0];
const BLACK = [0, 0, 0, 255];
const WHITE = [255, 255, 255, 255];
const UNDERSHIRT = [248, 248, 246, 255];
const UNDERSHIRT_SHADOW = [216, 216, 213, 255];
const BLUE_STRIPE = [128, 176, 224, 255];
const PINK_BOW = [236, 92, 140, 255];
const BUTTON_GOLD = [255, 216, 77, 255];
const SKIN = '#B87145';
const shirtRoot = path.join(root, 'assets/clothing/tshirts/01_red');

const POSE_SPECS = {
  '00_walk_left': {
    index: 0, center: 34, neckY: 23, waistY: 34, tilt: 0.00,
    skirt: [[24, 34], [44, 34], [49, 49], [45, 53], [21, 53], [17, 50]],
  },
  '01_walk_center': {
    index: 1, center: 32, neckY: 23, waistY: 34, tilt: 0.00,
    skirt: [[22, 34], [43, 34], [48, 50], [44, 53], [20, 53], [16, 50]],
  },
  '02_walk_right': {
    index: 2, center: 32, neckY: 24, waistY: 34, tilt: 0.00,
    skirt: [[22, 34], [42, 34], [47, 50], [43, 53], [18, 53], [15, 50]],
  },
  '03_overstep': {
    index: 3, center: 29, neckY: 25, waistY: 35, tilt: 0.16,
    skirt: [[20, 35], [40, 36], [42, 50], [37, 54], [15, 54], [12, 51]],
  },
  '04_stumble': {
    index: 4, center: 30, neckY: 28, waistY: 38, tilt: 0.22,
    skirt: [[21, 38], [41, 39], [41, 52], [35, 56], [13, 55], [10, 52]],
  },
  '05_kneel': {
    index: 5, center: 28, neckY: 37, waistY: 43, tilt: 0.12,
    skirt: [[19, 43], [40, 44], [39, 54], [32, 59], [12, 58], [9, 54]],
  },
  '06_catch': {
    index: 6, center: 25, neckY: 41, waistY: 48, tilt: 0.05,
    skirt: [[12, 47], [37, 49], [45, 57], [41, 61], [8, 61], [4, 58]],
  },
  '07_fallen': {
    index: 7, center: 31, neckY: 45, waistY: 49, tilt: 0.00,
    skirt: [[18, 49], [43, 49], [54, 57], [50, 61], [11, 61], [7, 57]],
  },
};

function ensureDir(directory) {
  fs.mkdirSync(directory, { recursive: true });
}

function readPng(file) {
  return PNG.sync.read(fs.readFileSync(file));
}

function clonePng(image) {
  return PNG.sync.read(PNG.sync.write(image));
}

function blank(width, height, color = TRANSPARENT) {
  const image = new PNG({
    width,
    height,
    colorType: 6,
    inputColorType: 6,
    inputHasAlpha: true,
  });
  for (let offset = 0; offset < image.data.length; offset += 4) {
    image.data[offset] = color[0];
    image.data[offset + 1] = color[1];
    image.data[offset + 2] = color[2];
    image.data[offset + 3] = color[3];
  }
  return image;
}

function writePng(file, image) {
  ensureDir(path.dirname(file));
  fs.writeFileSync(file, PNG.sync.write(image, { colorType: 6 }));
}

function hexColor(hex, alpha = 255) {
  const value = hex.replace('#', '');
  return [
    Number.parseInt(value.slice(0, 2), 16),
    Number.parseInt(value.slice(2, 4), 16),
    Number.parseInt(value.slice(4, 6), 16),
    alpha,
  ];
}

function getPixel(image, x, y) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return TRANSPARENT;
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

function sameRgb(first, second) {
  return first[0] === second[0]
    && first[1] === second[1]
    && first[2] === second[2];
}

function isBlack(color) {
  return color[3] !== 0 && color[0] < 16 && color[1] < 16 && color[2] < 16;
}

function hasAlpha(image, x, y) {
  return getPixel(image, x, y)[3] !== 0;
}

function isBoundary(mask, x, y) {
  if (!hasAlpha(mask, x, y)) return false;
  return !hasAlpha(mask, x - 1, y)
    || !hasAlpha(mask, x + 1, y)
    || !hasAlpha(mask, x, y - 1)
    || !hasAlpha(mask, x, y + 1);
}

function paintInside(image, mask, x, y, color, allowBoundary = false) {
  if (!hasAlpha(mask, x, y)) return;
  if (!allowBoundary && (isBoundary(mask, x, y) || isBlack(getPixel(image, x, y)))) return;
  setPixel(image, x, y, color);
}

function drawInsideLine(image, mask, x0, y0, x1, y1, color) {
  let x = x0;
  let y = y0;
  const dx = Math.abs(x1 - x0);
  const sx = x0 < x1 ? 1 : -1;
  const dy = -Math.abs(y1 - y0);
  const sy = y0 < y1 ? 1 : -1;
  let error = dx + dy;
  while (true) {
    paintInside(image, mask, x, y, color);
    if (x === x1 && y === y1) break;
    const doubled = 2 * error;
    if (doubled >= dy) {
      error += dy;
      x += sx;
    }
    if (doubled <= dx) {
      error += dx;
      y += sy;
    }
  }
}

function spanAtRow(mask, y, predicate = null) {
  const xs = [];
  for (let x = 0; x < mask.width; x += 1) {
    if (!hasAlpha(mask, x, y)) continue;
    if (predicate && !predicate(x, y)) continue;
    xs.push(x);
  }
  if (!xs.length) return null;
  return [Math.min(...xs), Math.max(...xs)];
}

function skirtPoint(mask, spec, u, v) {
  const hemY = Math.max(...spec.skirt.map((point) => point[1]));
  const y = Math.round(spec.waistY + (hemY - spec.waistY) * v);
  const span = spanAtRow(mask, y) || [spec.center - 5, spec.center + 5];
  return [Math.round(span[0] + (span[1] - span[0]) * u), y];
}

function rowCenter(mask, y, fallback) {
  const span = spanAtRow(mask, y);
  return span ? Math.round((span[0] + span[1]) / 2) : fallback;
}

function bounds(mask) {
  const xs = [];
  const ys = [];
  for (let y = 0; y < mask.height; y += 1) {
    for (let x = 0; x < mask.width; x += 1) {
      if (!hasAlpha(mask, x, y)) continue;
      xs.push(x);
      ys.push(y);
    }
  }
  return {
    minX: Math.min(...xs),
    maxX: Math.max(...xs),
    minY: Math.min(...ys),
    maxY: Math.max(...ys),
  };
}

function resetSingleFabric(image, base, shadow) {
  const output = clonePng(image);
  const mask = clonePng(image);
  const box = bounds(mask);
  for (let y = box.minY; y <= box.maxY; y += 1) {
    for (let x = box.minX; x <= box.maxX; x += 1) {
      const current = getPixel(output, x, y);
      if (current[3] === 0 || isBlack(current)) continue;
      const nearHem = y >= box.maxY - 3;
      setPixel(output, x, y, nearHem ? shadow : base);
    }
  }
  return { output, mask };
}

function localBandCoordinate(spec, x, y) {
  return Math.round((y - spec.neckY) + (x - spec.center) * spec.tilt);
}

function applyStripes(output, mask, spec, predicate, stripeColor, period = 6, width = 2) {
  for (let y = 0; y < 64; y += 1) {
    for (let x = 0; x < 64; x += 1) {
      if (!predicate(x, y)) continue;
      const current = getPixel(output, x, y);
      if (current[3] === 0 || isBlack(current) || isBoundary(mask, x, y)) continue;
      const band = ((localBandCoordinate(spec, x, y) % period) + period) % period;
      if (band < width) setPixel(output, x, y, stripeColor);
    }
  }
}

function drawBow(output, mask, centerX, centerY, color, knot = BLACK) {
  const points = [
    [-3, -1], [-3, 0], [-2, -2], [-2, 1], [-1, -1],
    [3, -1], [3, 0], [2, -2], [2, 1], [1, -1],
  ];
  for (const [dx, dy] of points) paintInside(output, mask, centerX + dx, centerY + dy, color);
  paintInside(output, mask, centerX, centerY - 1, knot);
  paintInside(output, mask, centerX, centerY, knot);
}

function drawHeart(output, centerX, centerY, color) {
  for (const [dx, dy] of [[-1, -1], [1, -1], [-1, 0], [0, 0], [1, 0], [0, 1]]) {
    if (hasAlpha(output, centerX + dx, centerY + dy) && !isBoundary(output, centerX + dx, centerY + dy)) {
      setPixel(output, centerX + dx, centerY + dy, color);
    }
  }
}

function drawFlower(output, centerX, centerY, petal, flowerCenter = [255, 204, 40, 255]) {
  for (const [dx, dy] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) {
    if (hasAlpha(output, centerX + dx, centerY + dy) && !isBoundary(output, centerX + dx, centerY + dy)) {
      setPixel(output, centerX + dx, centerY + dy, petal);
    }
  }
  if (hasAlpha(output, centerX, centerY) && !isBoundary(output, centerX, centerY)) {
    setPixel(output, centerX, centerY, flowerCenter);
  }
}

function drawHemTrace(output, mask, spec, color) {
  const box = bounds(mask);
  for (let x = box.minX + 2; x <= box.maxX - 2; x += 1) {
    let bottom = -1;
    for (let y = box.maxY; y >= Math.max(spec.waistY + 2, box.minY); y -= 1) {
      if (hasAlpha(mask, x, y)) {
        bottom = y;
        break;
      }
    }
    if (bottom < 0) continue;
    const y = bottom - 3;
    paintInside(output, mask, x, y, color);
  }
}

function drawFrontCollarAndButtons(output, mask, spec) {
  if (spec.index > 5) return;
  const y = spec.neckY + 2;
  const center = rowCenter(mask, y, spec.center);
  const collar = [
    [-5, -1], [-4, 0], [-3, 1], [-2, 2], [-1, 2],
    [1, 2], [2, 2], [3, 1], [4, 0], [5, -1],
    [-4, 1], [4, 1],
  ];
  for (const [dx, dy] of collar) paintInside(output, mask, center + dx, y + dy, WHITE);
  for (const buttonY of [y + 5, y + 7]) {
    paintInside(output, mask, rowCenter(mask, buttonY, center), buttonY, WHITE);
  }
}

function isPinaforeRegion(mask, spec, x, y) {
  if (!hasAlpha(mask, x, y)) return false;
  if (y >= spec.waistY) return true;
  const center = rowCenter(mask, Math.min(y, spec.waistY), spec.center);
  const top = spec.neckY + 1;
  const bibTop = spec.neckY + 5;
  if (y >= bibTop && y <= spec.waistY + 1 && Math.abs(x - center) <= 7) return true;
  if (y >= top && y <= bibTop + 2) {
    const half = spec.index <= 2 ? 6 : 5;
    return Math.abs(x - (center - half)) <= 1 || Math.abs(x - (center + half)) <= 1;
  }
  return false;
}

function bodyRemainderComponents(body, shirt, diaper) {
  const available = new Array(64 * 64).fill(false);
  for (let y = 0; y < 64; y += 1) {
    for (let x = 0; x < 64; x += 1) {
      available[y * 64 + x] = hasAlpha(body, x, y)
        && !hasAlpha(shirt, x, y)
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

function outlineAlpha(image) {
  const snapshot = clonePng(image);
  for (let y = 0; y < image.height; y += 1) {
    for (let x = 0; x < image.width; x += 1) {
      if (!hasAlpha(snapshot, x, y)) continue;
      if (!hasAlpha(snapshot, x - 1, y)
        || !hasAlpha(snapshot, x + 1, y)
        || !hasAlpha(snapshot, x, y - 1)
        || !hasAlpha(snapshot, x, y + 1)) {
        setPixel(image, x, y, BLACK);
      }
    }
  }
}

function resetPinafore(image, spec, base, shadow) {
  const output = clonePng(image);
  const mask = clonePng(image);
  for (let y = 0; y < 64; y += 1) {
    for (let x = 0; x < 64; x += 1) {
      const current = getPixel(output, x, y);
      if (current[3] === 0 || isBlack(current)) continue;
      if (isPinaforeRegion(mask, spec, x, y)) {
        setPixel(output, x, y, y >= bounds(mask).maxY - 3 ? shadow : base);
      } else {
        setPixel(output, x, y, sameRgb(current, UNDERSHIRT_SHADOW) ? UNDERSHIRT_SHADOW : UNDERSHIRT);
      }
    }
  }
  return { output, mask };
}

function drawPinaforeConstruction(output, mask, spec, view, design) {
  if (spec.index > 5) return;
  const base = hexColor(design.base);
  const shadow = hexColor(design.shadow);
  const top = spec.neckY + 2;
  const bibTop = spec.neckY + 5;
  const center = rowCenter(mask, Math.min(bibTop, 63), spec.center);
  const half = spec.index <= 2 ? 6 : 5;

  for (const strapX of [center - half, center + half]) {
    drawInsideLine(output, mask, strapX, top, strapX, bibTop + 1, base);
    const buttonY = Math.min(bibTop + 1, spec.waistY - 1);
    paintInside(output, mask, strapX, buttonY, BUTTON_GOLD);
  }

  const seamY = Math.min(spec.waistY + 1, 62);
  const seamSpan = spanAtRow(mask, seamY, (x, y) => isPinaforeRegion(mask, spec, x, y));
  if (seamSpan) {
    drawInsideLine(output, mask, seamSpan[0] + 2, seamY, seamSpan[1] - 2, seamY, shadow);
  }

  if (view !== 'front') return;

  const pocketCenterY = Math.min(spec.waistY - 2, bibTop + 4);
  const pocketHalf = spec.index <= 2 ? 3 : 2;
  const pocketTop = pocketCenterY - 2;
  const pocketBottom = pocketCenterY + 2;
  for (let x = center - pocketHalf; x <= center + pocketHalf; x += 1) {
    paintInside(output, mask, x, pocketTop, shadow);
    paintInside(output, mask, x, pocketBottom, shadow);
  }
  for (let y = pocketTop; y <= pocketBottom; y += 1) {
    paintInside(output, mask, center - pocketHalf, y, shadow);
    paintInside(output, mask, center + pocketHalf, y, shadow);
  }
  for (let y = pocketTop + 1; y < pocketBottom; y += 1) {
    for (let x = center - pocketHalf + 1; x < center + pocketHalf; x += 1) {
      paintInside(output, mask, x, y, base);
    }
  }
}

function drawPolkas(output, mask, spec, view) {
  const rows = spec.index <= 4
    ? [spec.waistY + 5, spec.waistY + 10]
    : [spec.waistY + 4];
  for (let rowIndex = 0; rowIndex < rows.length; rowIndex += 1) {
    const y = rows[rowIndex];
    const span = spanAtRow(mask, y, (x, yy) => isPinaforeRegion(mask, spec, x, yy));
    if (!span) continue;
    const positions = rowIndex % 2 === 0 ? [0.30, 0.70] : [0.20, 0.50, 0.80];
    for (const position of positions) {
      const x = Math.round(span[0] + (span[1] - span[0]) * position);
      paintInside(output, mask, x, y, WHITE);
    }
  }
  void view;
}

function buildPinkCollar(source, view, pose) {
  const spec = POSE_SPECS[pose];
  const { output, mask } = resetSingleFabric(source, hexColor('#FF90C0'), hexColor('#F0709E'));
  if (view === 'front') drawFrontCollarAndButtons(output, mask, spec);
  drawHemTrace(output, mask, spec, WHITE);
  return output;
}

function buildStripeDress(source, view, pose) {
  const spec = POSE_SPECS[pose];
  const { output, mask } = resetSingleFabric(source, hexColor('#F8F8F6'), hexColor('#D8E4EC'));
  applyStripes(
    output,
    mask,
    spec,
    (x, y) => hasAlpha(mask, x, y),
    BLUE_STRIPE,
    6,
    2,
  );
  // The reference has a narrow purple waist band beneath the pink bow.
  if (spec.index <= 5) {
    const waistY = Math.min(spec.waistY + 1, 62);
    const span = spanAtRow(mask, waistY);
    if (span) drawInsideLine(output, mask, span[0] + 2, waistY, span[1] - 2, waistY, hexColor('#9C63C5'));
  }
  if (view === 'front' && spec.index <= 5) {
    const y = Math.min(spec.waistY + 1, 62);
    drawBow(output, mask, rowCenter(mask, y, spec.center), y, PINK_BOW, hexColor('#C64476'));
  }
  return output;
}

function buildStripePinafore(source, view, pose, design) {
  const spec = POSE_SPECS[pose];
  const { output, mask } = resetPinafore(
    source,
    spec,
    hexColor(design.base),
    hexColor(design.shadow),
  );
  applyStripes(
    output,
    mask,
    spec,
    (x, y) => isPinaforeRegion(mask, spec, x, y),
    WHITE,
    6,
    2,
  );
  drawPinaforeConstruction(output, mask, spec, view, design);
  return output;
}

function buildPinkPolkaPinafore(source, view, pose, design) {
  const spec = POSE_SPECS[pose];
  const { output, mask } = resetPinafore(
    source,
    spec,
    hexColor(design.base),
    hexColor(design.shadow),
  );
  drawPinaforeConstruction(output, mask, spec, view, design);
  drawPolkas(output, mask, spec, view);
  return output;
}

function detailPresent(output, spec, design, view) {
  if (view !== 'front' || spec.index > 5) return;
  const accent = hexColor(design.accent || '#FFFFFF');
  const shadow = hexColor(design.shadow);
  const x = rowCenter(output, Math.min(spec.neckY + 6, 63), spec.center);

  function insideSet(px, py, color) {
    if (!hasAlpha(output, px, py) || isBoundary(output, px, py)) return;
    setPixel(output, px, py, color);
  }

  if (design.detail.includes('bib_heart')) {
    drawHeart(output, x, Math.min(spec.neckY + 9, spec.waistY - 2), accent);
  }
  if (design.detail.includes('bib_flower')) {
    drawFlower(output, x, Math.min(spec.neckY + 9, spec.waistY - 2), accent);
  }
  if (design.detail.includes('bib_daisy')) {
    drawFlower(output, x, Math.min(spec.neckY + 9, spec.waistY - 2), WHITE);
  }
  if (design.detail.includes('bib_buttons')) {
    insideSet(x, spec.neckY + 8, accent);
    insideSet(x, spec.neckY + 10, accent);
  }
  if (design.detail.includes('chest_bow')) {
    drawBow(output, output, x, spec.neckY + 8, accent, shadow);
  }
  if (design.detail.includes('white_collar_bow')) {
    drawBow(output, output, x, spec.neckY + 8, accent, shadow);
  }
  if (design.detail.includes('pink_bow')) {
    drawBow(output, output, x, spec.neckY + 8, hexColor('#EC5C8C'), shadow);
  }
  if (design.detail.includes('snowflake')) {
    const y = Math.min(spec.neckY + 9, spec.waistY - 1);
    for (const [dx, dy] of [[-2, 0], [-1, 0], [0, 0], [1, 0], [2, 0], [0, -2], [0, -1], [0, 1], [0, 2]]) {
      insideSet(x + dx, y + dy, accent);
    }
  }
  if (design.detail.includes('pompom')) {
    insideSet(x - 1, spec.neckY + 9, accent);
    insideSet(x + 1, spec.neckY + 11, accent);
  }
  if (design.detail.includes('gold_buttons')) {
    insideSet(x, spec.neckY + 7, accent);
    insideSet(x, spec.neckY + 9, accent);
  }
  if (design.detail.includes('belt') || design.detail.includes('gathered_waist')) {
    const y = Math.min(spec.waistY + 1, 62);
    const span = spanAtRow(output, y);
    if (span) drawInsideLine(output, output, span[0] + 2, y, span[1] - 2, y, accent);
  }
  if (design.detail.includes('bow')
    && !design.detail.includes('chest_bow')
    && !design.detail.includes('pink_bow')) {
    const y = design.detail.includes('belt') ? Math.min(spec.waistY + 1, 62) : spec.neckY + 8;
    const bowX = design.detail.includes('side_bow') ? x + 5 : x;
    drawBow(output, output, bowX, y, accent, shadow);
  }
}

function rebuildEveryDesign(source, view, pose, design) {
  const spec = POSE_SPECS[pose];
  const base = hexColor(design.base);
  const shadow = hexColor(design.shadow);
  const { output, mask } = design.group === 'pinafore'
    ? resetPinafore(source, spec, base, shadow)
    : resetSingleFabric(source, base, shadow);

  if (design.group === 'pinafore') {
    drawPinaforeConstruction(output, mask, spec, view, design);
    if (design.detail.includes('striped')) {
      applyStripes(output, mask, spec, (x, y) => isPinaforeRegion(mask, spec, x, y), WHITE, 6, 2);
    }
    if (design.detail.includes('polka')) drawPolkas(output, mask, spec, view);
  }

  const accent = hexColor(design.accent || '#FFFFFF');
  const allFabric = (x, y) => hasAlpha(mask, x, y);
  if (design.detail.includes('blue_stripes')) {
    applyStripes(output, mask, spec, allFabric, accent, 6, 2);
  }
  if (design.detail.includes('polka') && design.group !== 'pinafore') {
    for (const y of [spec.waistY + 5, spec.waistY + 10]) {
      const span = spanAtRow(mask, y);
      if (!span) continue;
      for (const u of [0.25, 0.50, 0.75]) {
        paintInside(output, mask, Math.round(span[0] + (span[1] - span[0]) * u), y, accent);
      }
    }
  }
  if (design.detail.includes('heart_pattern')) {
    for (const [u, v] of [[0.28, 0.30], [0.68, 0.30], [0.48, 0.56], [0.25, 0.75], [0.72, 0.75]]) {
      const [px, py] = skirtPoint(mask, spec, u, v);
      drawHeart(output, px, py, accent);
    }
  }
  if (design.detail.includes('daisies')) {
    for (const [u, v] of [[0.32, 0.28], [0.68, 0.48], [0.42, 0.70]]) {
      const [px, py] = skirtPoint(mask, spec, u, v);
      drawFlower(output, px, py, WHITE);
    }
  }
  if (design.detail.includes('fair_isle') && spec.index <= 5) {
    const y = spec.neckY + 7;
    const span = spanAtRow(mask, y);
    if (span) {
      drawInsideLine(output, mask, span[0] + 2, y, span[1] - 2, y, accent);
      for (let px = span[0] + 3; px <= span[1] - 3; px += 3) paintInside(output, mask, px, y + 2, accent);
    }
  }
  if (design.detail.includes('flower_hem') || design.detail.includes('heart_hem')
    || design.detail.includes('ruffle') || design.detail.includes('lace')
    || design.detail.includes('zigzag') || design.detail.includes('fur_hem')) {
    const maxY = Math.max(...spec.skirt.map((point) => point[1]));
    const hemY = maxY - 3;
    const span = spanAtRow(mask, hemY);
    if (span) {
      for (let px = span[0] + 2; px <= span[1] - 2; px += 2) {
        paintInside(output, mask, px, hemY + (design.detail.includes('ruffle') && px % 4 ? 1 : 0), accent);
      }
    }
  }
  if ((design.detail.includes('collar') || design.detail.includes('peter_pan')) && spec.index <= 5) {
    const center = rowCenter(mask, spec.neckY + 2, spec.center);
    for (const [dx, dy] of [[-5, 0], [-4, 1], [-3, 2], [-2, 3], [2, 3], [3, 2], [4, 1], [5, 0]]) {
      paintInside(output, mask, center + dx, spec.neckY + 2 + dy, accent);
    }
  }
  if (design.detail.includes('pearl_neck') && spec.index <= 5) {
    const center = rowCenter(mask, spec.neckY + 2, spec.center);
    for (const [dx, dy] of [[-4, 0], [-3, 1], [-1, 2], [1, 2], [3, 1], [4, 0]]) {
      paintInside(output, mask, center + dx, spec.neckY + 2 + dy, accent);
    }
  }
  if (design.detail.includes('tiers')) {
    for (const y of [spec.waistY + 6, spec.waistY + 11]) {
      const span = spanAtRow(mask, y);
      if (span) drawInsideLine(output, mask, span[0] + 2, y, span[1] - 2, y, shadow);
    }
  }

  detailPresent(output, spec, design, view);
  return output;
}

function buildCandidate(design, view, pose) {
  const source = readPng(path.join(dressRoot, design.id, view, `${pose}.png`));
  let output;
  if (design.id === 'd01_pink_collar') output = buildPinkCollar(source, view, pose);
  else if (design.id === 'd07_blue_stripe_bow') output = buildStripeDress(source, view, pose);
  else if (design.id === 'd19_blue_stripe_pinafore_pocket') {
    output = buildStripePinafore(source, view, pose, design);
  } else if (design.id === 'd23_pink_polka_pocket') {
    output = buildPinkPolkaPinafore(source, view, pose, design);
  } else {
    output = rebuildEveryDesign(source, view, pose, design);
  }

  const spec = POSE_SPECS[pose];
  if (spec.index >= 5) {
    const body = readPng(path.join(poseRoot, `${pose}.png`));
    const shirt = readPng(path.join(shirtRoot, view, `${pose}.png`));
    const diaper = readPng(path.join(diaperRoot, view, `${pose}.png`));
    const components = bodyRemainderComponents(body, shirt, diaper);
    for (const points of components) {
      if (points.length < 5) continue;
      for (const value of points) {
        setPixel(output, value % 64, Math.floor(value / 64), TRANSPARENT);
      }
    }
  }
  outlineAlpha(output);
  return output;
}

function alphaOver(destination, source) {
  for (let offset = 0; offset < destination.data.length; offset += 4) {
    if (source.data[offset + 3] === 0) continue;
    destination.data[offset] = source.data[offset];
    destination.data[offset + 1] = source.data[offset + 1];
    destination.data[offset + 2] = source.data[offset + 2];
    destination.data[offset + 3] = source.data[offset + 3];
  }
}

function tintBody(body, skinHex = SKIN) {
  const tint = hexColor(skinHex);
  const output = clonePng(body);
  for (let offset = 0; offset < output.data.length; offset += 4) {
    if (output.data[offset + 3] === 0) continue;
    output.data[offset] = Math.round(output.data[offset] * tint[0] / 255);
    output.data[offset + 1] = Math.round(output.data[offset + 1] * tint[1] / 255);
    output.data[offset + 2] = Math.round(output.data[offset + 2] * tint[2] / 255);
  }
  return output;
}

function renderedCharacter(design, view, pose, candidate = true) {
  const body = tintBody(readPng(path.join(poseRoot, `${pose}.png`)));
  const diaper = readPng(path.join(diaperRoot, view, `${pose}.png`));
  const clothing = readPng(
    candidate
      ? path.join(candidateRoot, design.id, view, `${pose}.png`)
      : path.join(dressRoot, design.id, view, `${pose}.png`),
  );
  alphaOver(body, diaper);
  alphaOver(body, clothing);
  return body;
}

function blit(destination, source, offsetX, offsetY, scale = 1) {
  for (let y = 0; y < source.height; y += 1) {
    for (let x = 0; x < source.width; x += 1) {
      const color = getPixel(source, x, y);
      if (color[3] === 0) continue;
      for (let yy = 0; yy < scale; yy += 1) {
        for (let xx = 0; xx < scale; xx += 1) {
          setPixel(destination, offsetX + x * scale + xx, offsetY + y * scale + yy, color);
        }
      }
    }
  }
}

const FONT = {
  A: ['010', '101', '111', '101', '101'], B: ['110', '101', '110', '101', '110'],
  C: ['011', '100', '100', '100', '011'], D: ['110', '101', '101', '101', '110'],
  E: ['111', '100', '110', '100', '111'], F: ['111', '100', '110', '100', '100'],
  G: ['011', '100', '101', '101', '011'], H: ['101', '101', '111', '101', '101'],
  I: ['111', '010', '010', '010', '111'], J: ['001', '001', '001', '101', '010'],
  K: ['101', '101', '110', '101', '101'], L: ['100', '100', '100', '100', '111'],
  M: ['10001', '11011', '10101', '10101', '10101'], N: ['101', '111', '111', '111', '101'],
  O: ['010', '101', '101', '101', '010'], P: ['110', '101', '110', '100', '100'],
  R: ['110', '101', '110', '101', '101'], S: ['011', '100', '010', '001', '110'],
  T: ['111', '010', '010', '010', '010'], U: ['101', '101', '101', '101', '111'],
  V: ['101', '101', '101', '101', '010'], W: ['10101', '10101', '10101', '11011', '10001'],
  Y: ['101', '101', '010', '010', '010'],
  ' ': ['0', '0', '0', '0', '0'], '-': ['0', '0', '111', '0', '0'],
  '0': ['111', '101', '101', '101', '111'], '1': ['010', '110', '010', '010', '111'],
  '2': ['110', '001', '010', '100', '111'], '3': ['110', '001', '010', '001', '110'],
  '7': ['111', '001', '010', '100', '100'], '9': ['010', '101', '011', '001', '110'],
};

function drawText(image, text, x, y, color, scale = 1) {
  let cursor = x;
  for (const character of text.toUpperCase()) {
    const glyph = FONT[character] || FONT[' '];
    const width = Math.max(...glyph.map((row) => row.length));
    for (let yy = 0; yy < glyph.length; yy += 1) {
      for (let xx = 0; xx < glyph[yy].length; xx += 1) {
        if (glyph[yy][xx] !== '1') continue;
        for (let sy = 0; sy < scale; sy += 1) {
          for (let sx = 0; sx < scale; sx += 1) {
            setPixel(image, cursor + xx * scale + sx, y + yy * scale + sy, color);
          }
        }
      }
    }
    cursor += (width + 1) * scale;
  }
}

function makeEveryPoseProof() {
  const designs = DESIGNS.filter((design) => TARGET_IDS.includes(design.id));
  const scale = 3;
  const labelWidth = 176;
  const frameWidth = 64 * scale;
  const rowHeight = 64 * scale;
  const designHeight = rowHeight * 2 + 36;
  const proof = blank(labelWidth + frameWidth * POSES.length, designHeight * designs.length, hexColor('#07111F'));

  designs.forEach((design, designIndex) => {
    const top = designIndex * designHeight;
    drawText(proof, design.id.replaceAll('_', ' '), 8, top + 8, WHITE, 1);
    drawText(proof, 'FRONT', 8, top + 42, hexColor('#58E0E8'), 1);
    drawText(proof, 'BACK', 8, top + 42 + rowHeight, hexColor('#58E0E8'), 1);
    for (let poseIndex = 0; poseIndex < POSES.length; poseIndex += 1) {
      const pose = POSES[poseIndex];
      blit(proof, renderedCharacter(design, 'front', pose), labelWidth + poseIndex * frameWidth, top + 24, scale);
      blit(proof, renderedCharacter(design, 'back', pose), labelWidth + poseIndex * frameWidth, top + 24 + rowHeight, scale);
    }
  });
  writePng(path.join(previewRoot, 'reference_rebuild_4_designs_all_16_actual_layers.png'), proof);
}

function makeBeforeAfterProof() {
  const designs = DESIGNS.filter((design) => TARGET_IDS.includes(design.id));
  const scale = 6;
  const cellWidth = 64 * scale;
  const labelHeight = 44;
  const proof = blank(cellWidth * designs.length, labelHeight + cellWidth * 2, hexColor('#07111F'));
  designs.forEach((design, index) => {
    const left = index * cellWidth;
    drawText(proof, design.id.replaceAll('_', ' '), left + 8, 8, WHITE, 1);
    drawText(proof, 'BEFORE', left + 8, labelHeight + 8, hexColor('#FF8C8C'), 1);
    drawText(proof, 'REBUILT', left + 8, labelHeight + cellWidth + 8, hexColor('#77F29A'), 1);
    blit(proof, renderedCharacter(design, 'front', '01_walk_center', false), left, labelHeight, scale);
    blit(proof, renderedCharacter(design, 'front', '01_walk_center', true), left, labelHeight + cellWidth, scale);
  });
  writePng(path.join(previewRoot, 'reference_rebuild_before_after_actual_layers.png'), proof);
}

for (const design of DESIGNS) {
  for (const view of VIEWS) {
    for (const pose of POSES) {
      const candidate = buildCandidate(design, view, pose);
      writePng(path.join(candidateRoot, design.id, view, `${pose}.png`), candidate);
    }
  }
}

ensureDir(previewRoot);
makeEveryPoseProof();
makeBeforeAfterProof();

console.log(JSON.stringify({
  status: 'reference-test-rebuild-complete',
  designs: DESIGNS.map((design) => design.id),
  pngLayers: DESIGNS.length * VIEWS.length * POSES.length,
  gameProjectChanged: false,
  output: candidateRoot,
}, null, 2));
