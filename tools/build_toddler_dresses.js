#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const dressRoot = path.join(root, 'assets/clothing/dresses');
const shirtRoot = path.join(root, 'assets/clothing/tshirts/01_red');
const poseRoot = path.join(root, 'assets/animations/toddler_walk_fall');
const diaperRoot = path.join(root, 'assets/clothing/diaper');
const exportRoot = path.join(root, 'exports/toddler_dresses_by_base');
const previewRoot = path.join(root, 'previews/toddler_dresses');
const manifestPath = path.join(dressRoot, 'manifest.json');
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));

const POSES = manifest.poses;
const VIEWS = manifest.views;
const GIRL_BASES = manifest.allowed_bases;
const DESIGNS = manifest.designs;
const BLACK = [0, 0, 0, 255];
const TRANSPARENT = [0, 0, 0, 0];
const SHIRT_RED_BASE = [219, 59, 50, 255];
const SHIRT_RED_SHADOW = [176, 38, 29, 255];

const POSE_SPECS = {
  '00_walk_left': {
    index: 0, center: 34, neckY: 23, waistY: 34,
    skirt: [[24, 34], [44, 34], [49, 49], [45, 53], [21, 53], [17, 50]],
  },
  '01_walk_center': {
    index: 1, center: 32, neckY: 23, waistY: 34,
    skirt: [[22, 34], [43, 34], [48, 50], [44, 53], [20, 53], [16, 50]],
  },
  '02_walk_right': {
    index: 2, center: 32, neckY: 24, waistY: 34,
    skirt: [[22, 34], [42, 34], [47, 50], [43, 53], [18, 53], [15, 50]],
  },
  '03_overstep': {
    index: 3, center: 29, neckY: 25, waistY: 35,
    skirt: [[20, 35], [40, 36], [42, 50], [37, 54], [15, 54], [12, 51]],
  },
  '04_stumble': {
    index: 4, center: 30, neckY: 28, waistY: 38,
    skirt: [[21, 38], [41, 39], [41, 52], [35, 56], [13, 55], [10, 52]],
  },
  '05_kneel': {
    index: 5, center: 28, neckY: 37, waistY: 43,
    skirt: [[19, 43], [40, 44], [39, 54], [32, 59], [12, 58], [9, 54]],
  },
  '06_catch': {
    index: 6, center: 25, neckY: 41, waistY: 48,
    skirt: [[12, 47], [37, 49], [45, 57], [41, 61], [8, 61], [4, 58]],
  },
  '07_fallen': {
    index: 7, center: 31, neckY: 45, waistY: 49,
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

function blank(width = 64, height = 64, color = TRANSPARENT) {
  const image = new PNG({
    width,
    height,
    colorType: 6,
    inputColorType: 6,
    inputHasAlpha: true,
  });
  for (let i = 0; i < image.data.length; i += 4) {
    image.data[i] = color[0];
    image.data[i + 1] = color[1];
    image.data[i + 2] = color[2];
    image.data[i + 3] = color[3];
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

function sameColor(first, second) {
  return first[0] === second[0]
    && first[1] === second[1]
    && first[2] === second[2]
    && first[3] === second[3];
}

function getPixel(image, x, y) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) {
    return TRANSPARENT;
  }
  const index = (y * image.width + x) * 4;
  return [
    image.data[index],
    image.data[index + 1],
    image.data[index + 2],
    image.data[index + 3],
  ];
}

function setPixel(image, x, y, color) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return;
  const index = (y * image.width + x) * 4;
  image.data[index] = color[0];
  image.data[index + 1] = color[1];
  image.data[index + 2] = color[2];
  image.data[index + 3] = color[3];
}

function hasAlpha(image, x, y) {
  return getPixel(image, x, y)[3] !== 0;
}

function fillRect(image, x, y, width, height, color) {
  for (let yy = y; yy < y + height; yy += 1) {
    for (let xx = x; xx < x + width; xx += 1) {
      setPixel(image, xx, yy, color);
    }
  }
}

function drawLine(image, x0, y0, x1, y1, color) {
  let x = x0;
  let y = y0;
  const dx = Math.abs(x1 - x0);
  const sx = x0 < x1 ? 1 : -1;
  const dy = -Math.abs(y1 - y0);
  const sy = y0 < y1 ? 1 : -1;
  let error = dx + dy;
  while (true) {
    setPixel(image, x, y, color);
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

function pointInPolygon(x, y, polygon) {
  let inside = false;
  for (let i = 0, j = polygon.length - 1; i < polygon.length; j = i, i += 1) {
    const xi = polygon[i][0];
    const yi = polygon[i][1];
    const xj = polygon[j][0];
    const yj = polygon[j][1];
    const crosses = ((yi > y) !== (yj > y))
      && (x < ((xj - xi) * (y - yi)) / ((yj - yi) || 1) + xi);
    if (crosses) inside = !inside;
  }
  return inside;
}

function fillPolygon(image, polygon, color) {
  const minX = Math.floor(Math.min(...polygon.map((point) => point[0])));
  const maxX = Math.ceil(Math.max(...polygon.map((point) => point[0])));
  const minY = Math.floor(Math.min(...polygon.map((point) => point[1])));
  const maxY = Math.ceil(Math.max(...polygon.map((point) => point[1])));
  for (let y = minY; y <= maxY; y += 1) {
    for (let x = minX; x <= maxX; x += 1) {
      if (pointInPolygon(x + 0.5, y + 0.5, polygon)) {
        setPixel(image, x, y, color);
      }
    }
  }
  for (let index = 0; index < polygon.length; index += 1) {
    const next = (index + 1) % polygon.length;
    drawLine(
      image,
      polygon[index][0],
      polygon[index][1],
      polygon[next][0],
      polygon[next][1],
      color,
    );
  }
}

function recolorApprovedShirt(source, base, shadow) {
  const output = clonePng(source);
  for (let i = 0; i < output.data.length; i += 4) {
    const color = [
      output.data[i],
      output.data[i + 1],
      output.data[i + 2],
      output.data[i + 3],
    ];
    if (color[3] === 0 || sameColor(color, BLACK)) continue;
    const replacement = sameColor(color, SHIRT_RED_SHADOW) ? shadow : base;
    output.data[i] = replacement[0];
    output.data[i + 1] = replacement[1];
    output.data[i + 2] = replacement[2];
    output.data[i + 3] = replacement[3];
  }
  return output;
}

function alphaOver(destination, source) {
  for (let i = 0; i < destination.data.length; i += 4) {
    if (source.data[i + 3] === 0) continue;
    destination.data[i] = source.data[i];
    destination.data[i + 1] = source.data[i + 1];
    destination.data[i + 2] = source.data[i + 2];
    destination.data[i + 3] = source.data[i + 3];
  }
}

function outlineAlpha(image) {
  const snapshot = clonePng(image);
  for (let y = 0; y < image.height; y += 1) {
    for (let x = 0; x < image.width; x += 1) {
      if (!hasAlpha(snapshot, x, y)) continue;
      const boundary = !hasAlpha(snapshot, x - 1, y)
        || !hasAlpha(snapshot, x + 1, y)
        || !hasAlpha(snapshot, x, y - 1)
        || !hasAlpha(snapshot, x, y + 1);
      if (boundary) setPixel(image, x, y, BLACK);
    }
  }
}

function addHemShadow(image, polygon, shadow) {
  const minX = Math.min(...polygon.map((point) => point[0]));
  const maxX = Math.max(...polygon.map((point) => point[0]));
  for (let x = minX; x <= maxX; x += 1) {
    const opaqueRows = [];
    for (let y = 0; y < 64; y += 1) {
      if (hasAlpha(image, x, y)) opaqueRows.push(y);
    }
    if (opaqueRows.length < 3) continue;
    const bottom = Math.max(...opaqueRows);
    for (const y of [bottom - 2, bottom - 1]) {
      const current = getPixel(image, x, y);
      if (current[3] !== 0 && !sameColor(current, BLACK)) setPixel(image, x, y, shadow);
    }
  }
}

function adjustedSkirt(spec, group) {
  if (group !== 'winter') return spec.skirt.map((point) => [...point]);
  const center = spec.center;
  return spec.skirt.map(([x, y], index) => {
    if (index < 2) return [x, y];
    const amount = x < center ? 2 : -2;
    return [x + amount, y];
  });
}

function makeSleeveless(image, spec) {
  const snapshot = clonePng(image);
  for (let y = spec.neckY; y <= spec.waistY + 1; y += 1) {
    const progress = Math.max(0, y - spec.neckY);
    const halfWidth = Math.min(11, 7 + Math.floor(progress * 0.34));
    const center = spec.center + Math.round(progress * (spec.index >= 3 ? 0.08 : 0));
    for (let x = 0; x < 64; x += 1) {
      if (hasAlpha(snapshot, x, y) && Math.abs(x - center) > halfWidth) {
        setPixel(image, x, y, TRANSPARENT);
      }
    }
  }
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
        const next = nextY * 64 + nextX;
        if (nextX < 0 || nextX >= 64 || nextY < 0 || nextY >= 64) continue;
        if (!available[next] || visited[next]) continue;
        visited[next] = true;
        queue.push(next);
      }
    }
    components.push(points);
  }
  return components;
}

function exposeBentPoseLimbs(image, body, approvedShirt, diaper, spec) {
  if (spec.index < 5) return;
  const components = bodyRemainderComponents(body, approvedShirt, diaper);
  for (const points of components) {
    if (points.length < 5) continue;
    for (const value of points) {
      const x = value % 64;
      const y = Math.floor(value / 64);
      setPixel(image, x, y, TRANSPARENT);
    }
  }
}

function extendLongSleeves(image, body, diaper, spec, base, shadow) {
  if (spec.index >= 6) return;
  const shirtSnapshot = clonePng(image);
  const components = bodyRemainderComponents(body, shirtSnapshot, diaper);
  for (const points of components) {
    if (points.length < 12) continue;
    const xs = points.map((value) => value % 64);
    const ys = points.map((value) => Math.floor(value / 64));
    const minY = Math.min(...ys);
    const maxY = Math.max(...ys);
    const centerX = (Math.min(...xs) + Math.max(...xs)) / 2;
    if (minY > spec.waistY + 5) continue;
    if (Math.abs(centerX - spec.center) < 5) continue;

    const pointSet = new Set(points);
    const distance = new Map();
    const queue = [];
    for (const value of points) {
      const x = value % 64;
      const y = Math.floor(value / 64);
      const touchesShirt = [[1, 0], [-1, 0], [0, 1], [0, -1]]
        .some(([dx, dy]) => hasAlpha(shirtSnapshot, x + dx, y + dy));
      if (touchesShirt) {
        distance.set(value, 1);
        queue.push(value);
      }
    }
    for (let cursor = 0; cursor < queue.length; cursor += 1) {
      const current = queue[cursor];
      const currentDistance = distance.get(current);
      const x = current % 64;
      const y = Math.floor(current / 64);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const next = (y + dy) * 64 + x + dx;
        if (!pointSet.has(next) || distance.has(next)) continue;
        distance.set(next, currentDistance + 1);
        queue.push(next);
      }
    }
    if (!distance.size) continue;
    const maxDistance = Math.max(...distance.values());
    const sleeveEnd = Math.max(2, maxDistance - 2);
    for (const [value, valueDistance] of distance.entries()) {
      if (valueDistance > sleeveEnd) continue;
      const x = value % 64;
      const y = Math.floor(value / 64);
      setPixel(image, x, y, valueDistance >= sleeveEnd - 1 ? shadow : base);
    }
    void maxY;
  }
}

function spanAtRow(image, y) {
  const values = [];
  for (let x = 0; x < image.width; x += 1) {
    if (hasAlpha(image, x, y)) values.push(x);
  }
  if (!values.length) return null;
  return [Math.min(...values), Math.max(...values)];
}

function skirtPoint(image, spec, u, v) {
  const hemY = Math.max(...spec.skirt.map((point) => point[1]));
  const y = Math.round(spec.waistY + (hemY - spec.waistY) * v);
  const span = spanAtRow(image, y) || [spec.center - 5, spec.center + 5];
  return [Math.round(span[0] + (span[1] - span[0]) * u), y];
}

function drawBow(image, x, y, color, centerColor = BLACK) {
  setPixel(image, x - 2, y, color);
  setPixel(image, x - 1, y - 1, color);
  setPixel(image, x - 1, y + 1, color);
  setPixel(image, x + 2, y, color);
  setPixel(image, x + 1, y - 1, color);
  setPixel(image, x + 1, y + 1, color);
  setPixel(image, x, y, centerColor);
}

function drawHeart(image, x, y, color) {
  setPixel(image, x - 1, y - 1, color);
  setPixel(image, x + 1, y - 1, color);
  setPixel(image, x - 1, y, color);
  setPixel(image, x, y, color);
  setPixel(image, x + 1, y, color);
  setPixel(image, x, y + 1, color);
}

function drawFlower(image, x, y, petal, center = [255, 204, 40, 255]) {
  setPixel(image, x - 1, y, petal);
  setPixel(image, x + 1, y, petal);
  setPixel(image, x, y - 1, petal);
  setPixel(image, x, y + 1, petal);
  setPixel(image, x, y, center);
}

function drawSnowflake(image, x, y, color) {
  drawLine(image, x - 2, y, x + 2, y, color);
  drawLine(image, x, y - 2, x, y + 2, color);
  setPixel(image, x - 1, y - 1, color);
  setPixel(image, x + 1, y - 1, color);
  setPixel(image, x - 1, y + 1, color);
  setPixel(image, x + 1, y + 1, color);
}

function isBlackPixel(color) {
  return color[3] !== 0
    && color[0] < 16
    && color[1] < 16
    && color[2] < 16;
}

function sameRgb(first, second) {
  return first[0] === second[0]
    && first[1] === second[1]
    && first[2] === second[2];
}

function isInteriorPixel(image, x, y) {
  if (!hasAlpha(image, x, y)) return false;
  if (isBlackPixel(getPixel(image, x, y))) return false;
  return hasAlpha(image, x - 1, y)
    && hasAlpha(image, x + 1, y)
    && hasAlpha(image, x, y - 1)
    && hasAlpha(image, x, y + 1);
}

function poseTilt(spec) {
  return {
    3: 0.16,
    4: 0.22,
    5: 0.12,
    6: 0.05,
  }[spec.index] || 0.0;
}

function localBandCoordinate(spec, x, y) {
  return Math.round((y - spec.neckY) + (x - spec.center) * poseTilt(spec));
}

function drawContinuousBands(image, spec, color, selector = null, period = 6, width = 2) {
  const snapshot = clonePng(image);
  for (let y = 0; y < image.height; y += 1) {
    for (let x = 0; x < image.width; x += 1) {
      if (!isInteriorPixel(snapshot, x, y)) continue;
      if (selector && !selector(getPixel(snapshot, x, y), x, y)) continue;
      const coordinate = ((localBandCoordinate(spec, x, y) % period) + period) % period;
      if (coordinate < width) setPixel(image, x, y, color);
    }
  }
}

function drawAllOverDots(image, spec, color, selector = null) {
  const snapshot = clonePng(image);
  const spacingX = 7;
  const spacingY = 7;
  for (let y = spec.neckY + 5; y < 61; y += spacingY) {
    const row = Math.round((y - spec.neckY) / spacingY);
    const offset = row % 2 === 0 ? 2 : 5;
    for (let x = offset; x < 64; x += spacingX) {
      if (!isInteriorPixel(snapshot, x, y)) continue;
      if (selector && !selector(getPixel(snapshot, x, y), x, y)) continue;
      setPixel(image, x, y, color);
    }
  }
}

function drawAllOverHearts(image, spec, color, selector = null) {
  const snapshot = clonePng(image);
  const points = [
    [0.28, 0.25], [0.68, 0.25],
    [0.48, 0.50],
    [0.24, 0.72], [0.72, 0.72],
  ];
  for (const [u, v] of points) {
    const [x, y] = skirtPoint(snapshot, spec, u, v);
    if (selector && !selector(getPixel(snapshot, x, y), x, y)) continue;
    drawHeart(image, x, y, color);
  }
}

function drawAllOverDaisies(image, spec, selector = null) {
  const snapshot = clonePng(image);
  const points = [
    [0.32, 0.22], [0.70, 0.35], [0.48, 0.52], [0.28, 0.73], [0.72, 0.76],
  ];
  for (const [u, v] of points) {
    const [x, y] = skirtPoint(snapshot, spec, u, v);
    if (selector && !selector(getPixel(snapshot, x, y), x, y)) continue;
    drawFlower(image, x, y, [255, 255, 255, 255]);
  }
}

function drawPearlNeckline(image, spec, color) {
  if (spec.index > 5) return;
  const y = spec.neckY + 2;
  const center = spec.center;
  for (const [dx, dy] of [[-4, 0], [-3, 1], [-1, 2], [1, 2], [3, 1], [4, 0]]) {
    if (isInteriorPixel(image, center + dx, y + dy)) {
      setPixel(image, center + dx, y + dy, color);
    }
  }
}

function drawScallopCollar(image, spec, color) {
  if (spec.index > 5) return;
  const center = spec.center;
  const y = spec.neckY + 2;
  for (const [dx, dy] of [
    [-5, 0], [-4, 1], [-3, 2], [-2, 1], [-1, 2],
    [1, 2], [2, 1], [3, 2], [4, 1], [5, 0],
  ]) {
    if (isInteriorPixel(image, center + dx, y + dy)) {
      setPixel(image, center + dx, y + dy, color);
    }
  }
}

function drawRibbedHem(image, spec, color) {
  const hemY = Math.max(...spec.skirt.map((point) => point[1])) - 3;
  const span = spanAtRow(image, hemY);
  if (!span) return;
  drawLine(image, span[0] + 2, hemY, span[1] - 2, hemY, color);
  for (let x = span[0] + 3; x <= span[1] - 3; x += 3) {
    if (isInteriorPixel(image, x, hemY - 1)) setPixel(image, x, hemY - 1, color);
  }
}

function drawTierBands(image, spec, color) {
  if (spec.index > 5) return;
  for (const v of [0.48, 0.72]) {
    const [left, y] = skirtPoint(image, spec, 0.08, v);
    const [right] = skirtPoint(image, spec, 0.92, v);
    drawLine(image, left, y, right, y, color);
    for (let x = left + 1; x < right; x += 3) {
      if (isInteriorPixel(image, x, y + 1)) setPixel(image, x, y + 1, color);
    }
  }
}

function drawFairIsleWrap(image, spec, color) {
  if (spec.index > 5) return;
  const y = spec.neckY + 7;
  const span = spanAtRow(image, y);
  if (!span) return;
  drawLine(image, span[0] + 2, y, span[1] - 2, y, color);
  for (let x = span[0] + 3; x <= span[1] - 3; x += 3) {
    if (isInteriorPixel(image, x, y + 2)) setPixel(image, x, y + 2, color);
  }
}

function drawCablePanel(image, spec, color, view) {
  if (spec.index > 5) return;
  const center = spec.center;
  const startY = spec.neckY + 5;
  const endY = Math.min(spec.waistY + 8, 58);
  if (view === 'front') {
    for (let y = startY; y <= endY; y += 1) {
      const offset = y % 4 < 2 ? -1 : 1;
      if (isInteriorPixel(image, center + offset, y)) setPixel(image, center + offset, y, color);
      if (y % 3 === 0) {
        if (isInteriorPixel(image, center - 3, y)) setPixel(image, center - 3, y, color);
        if (isInteriorPixel(image, center + 3, y)) setPixel(image, center + 3, y, color);
      }
    }
  } else {
    for (const offset of [-3, 0, 3]) {
      drawLine(image, center + offset, startY, center + offset, endY, color);
    }
  }
}

function drawPocket(image, x, y, fill, icon = null) {
  fillRect(image, x - 3, y - 2, 7, 5, BLACK);
  fillRect(image, x - 2, y - 1, 5, 3, fill);
  setPixel(image, x - 2, y + 2, TRANSPARENT);
  setPixel(image, x + 2, y + 2, TRANSPARENT);
  if (icon === 'heart') drawHeart(image, x, y, [242, 102, 150, 255]);
  if (icon === 'flower') drawFlower(image, x, y, [255, 255, 255, 255]);
}

function drawCollar(image, spec, color, kind = 'round') {
  if (spec.index > 5) return;
  const x = spec.center;
  const y = spec.neckY + 1;
  if (kind === 'turtleneck') {
    drawLine(image, x - 4, y, x + 4, y, color);
    drawLine(image, x - 4, y + 1, x + 4, y + 1, color);
    return;
  }
  drawLine(image, x - 5, y, x - 2, y + 3, color);
  drawLine(image, x + 5, y, x + 2, y + 3, color);
  setPixel(image, x - 4, y + 1, color);
  setPixel(image, x - 3, y + 2, color);
  setPixel(image, x + 4, y + 1, color);
  setPixel(image, x + 3, y + 2, color);
  if (kind === 'fur') {
    for (const offset of [-4, -2, 0, 2, 4]) {
      if (isInteriorPixel(image, x + offset, y + 3)) setPixel(image, x + offset, y + 3, color);
    }
  }
}

function drawWaistLine(image, spec, color) {
  const span = spanAtRow(image, spec.waistY + 1);
  if (!span) return;
  drawLine(image, span[0] + 2, spec.waistY + 1, span[1] - 2, spec.waistY + 1, color);
}

function drawHemMarks(image, spec, kind, color) {
  const hemY = Math.max(...spec.skirt.map((point) => point[1])) - 3;
  const span = spanAtRow(image, hemY);
  if (!span) return;
  const start = span[0] + 3;
  const end = span[1] - 3;
  if (kind === 'stripe') {
    drawLine(image, start, hemY, end, hemY, color);
  } else if (kind === 'ruffle') {
    for (let x = start; x <= end; x += 2) {
      setPixel(image, x, hemY + (x % 4 === 0 ? 0 : 1), color);
    }
  } else if (kind === 'flowers') {
    for (let x = start + 1; x <= end - 1; x += 5) drawFlower(image, x, hemY, color);
  } else if (kind === 'hearts') {
    for (let x = start + 1; x <= end - 1; x += 5) drawHeart(image, x, hemY, color);
  } else if (kind === 'zigzag') {
    for (let x = start; x <= end; x += 1) {
      setPixel(image, x, hemY + (x % 4 < 2 ? 0 : 1), color);
    }
  }
}

function drawPinafore(image, spec, design, view) {
  const base = hexColor(design.base);
  const shadow = hexColor(design.shadow);
  if (spec.index > 5) return;
  const x = spec.center;
  const top = spec.neckY + 3;
  const bottom = spec.waistY + 1;
  const half = spec.index <= 2 ? 6 : 5;
  fillRect(image, x - half, top + 2, half * 2 + 1, Math.max(2, bottom - top - 1), base);
  drawLine(image, x - half, top + 2, x - half, bottom, BLACK);
  drawLine(image, x + half, top + 2, x + half, bottom, BLACK);
  drawLine(image, x - half, bottom, x + half, bottom, shadow);
  for (const strapX of [x - half + 1, x + half - 1]) {
    drawLine(image, strapX - 1, top - 1, strapX - 1, top + 4, BLACK);
    drawLine(image, strapX, top - 1, strapX, top + 4, base);
    drawLine(image, strapX + 1, top - 1, strapX + 1, top + 4, BLACK);
    setPixel(image, strapX, top + 4, hexColor('#FFD84D'));
  }
  if (design.detail.includes('ruffled_straps')) {
    for (let y = top; y <= top + 4; y += 2) {
      setPixel(image, x - half - 1, y, base);
      setPixel(image, x + half + 1, y, base);
    }
  }

  drawWaistLine(image, spec, shadow);

  if (view === 'front') {
    if (design.detail.includes('bib_heart')) drawHeart(image, x, top + 5, hexColor(design.accent));
    if (design.detail.includes('bib_flower')) drawFlower(image, x, top + 5, hexColor(design.accent));
    if (design.detail.includes('bib_daisy')) drawFlower(image, x, top + 5, [255, 255, 255, 255]);
    if (design.detail.includes('bib_buttons')) {
      setPixel(image, x, top + 4, hexColor(design.accent));
      setPixel(image, x, top + 6, hexColor(design.accent));
    }
    if (design.detail.includes('bib_pocket') && spec.index <= 4) {
      drawPocket(image, x, Math.min(bottom - 3, top + 7), base);
    }
  }

  if (design.detail.includes('striped')) {
    const baseColor = hexColor(design.base);
    const shadowColor = hexColor(design.shadow);
    drawContinuousBands(
      image,
      spec,
      [255, 255, 255, 255],
      (color) => sameRgb(color, baseColor) || sameRgb(color, shadowColor),
      6,
      2,
    );
    if (view === 'front' && design.detail.includes('bib_pocket') && spec.index <= 4) {
      drawPocket(image, x, Math.min(bottom - 3, top + 7), base);
    }
  }

  if (design.detail.includes('polka')) {
    const baseColor = hexColor(design.base);
    const shadowColor = hexColor(design.shadow);
    drawAllOverDots(
      image,
      spec,
      [255, 255, 255, 255],
      (color, px, py) => py >= spec.waistY
        && (sameRgb(color, baseColor) || sameRgb(color, shadowColor)),
    );
  }
}

function drawDesignDetails(image, spec, design, view) {
  const accent = hexColor(design.accent || '#FFFFFF');
  const base = hexColor(design.base);
  const shadow = hexColor(design.shadow);
  const detail = design.detail;
  const x = spec.center;

  // Neck treatments are part of the garment construction and remain visible
  // from both sides. They are not front-only decals.
  if (detail.includes('turtleneck')) drawCollar(image, spec, shadow, 'turtleneck');
  if (detail.includes('fur') || detail.includes('white_collar') || detail.includes('peter_pan')) {
    drawCollar(image, spec, [255, 255, 255, 255], detail.includes('fur') ? 'fur' : 'round');
  } else if (detail.includes('collar') || detail.includes('lace_collar')) {
    drawCollar(image, spec, accent, 'round');
  }

  if (design.id === 'd03_lavender_flower_hem') {
    drawCollar(image, spec, [255, 255, 255, 255], 'round');
    drawWaistLine(image, spec, shadow);
  }

  // Fabric patterns wrap through sleeves, torso, skirt, side poses, and back.
  // This keeps stripes from restarting or disappearing between views.
  if (detail.includes('blue_stripes')) {
    drawContinuousBands(image, spec, accent, null, 6, 2);
  }
  if (detail.includes('polka') && design.group !== 'pinafore') {
    drawAllOverDots(image, spec, accent);
  }
  if (detail.includes('daisies')) drawAllOverDaisies(image, spec);
  if (detail.includes('heart_pattern')) drawAllOverHearts(image, spec, accent);
  if (detail.includes('fair_isle')) drawFairIsleWrap(image, spec, accent);
  if (detail.includes('cable')) drawCablePanel(image, spec, shadow, view);

  if (detail.includes('pearl_neck')) drawPearlNeckline(image, spec, accent);
  if (detail.includes('scallop_collar')) drawScallopCollar(image, spec, accent);
  if (detail.includes('belt')) drawWaistLine(image, spec, accent);
  if (detail.includes('gathered_waist')) {
    drawWaistLine(image, spec, shadow);
    if (spec.index <= 5) {
      for (const offset of [-4, 0, 4]) {
        if (isInteriorPixel(image, x + offset, spec.waistY + 3)) {
          setPixel(image, x + offset, spec.waistY + 3, shadow);
        }
      }
    }
  }

  if (detail.includes('flower_hem')) drawHemMarks(image, spec, 'flowers', accent);
  if (detail.includes('heart_hem')) drawHemMarks(image, spec, 'hearts', accent);
  if (detail.includes('ruffle')) drawHemMarks(image, spec, 'ruffle', accent);
  if (detail.includes('lace') || detail.includes('zigzag')) drawHemMarks(image, spec, 'zigzag', accent);
  if (detail.includes('fur_hem')) drawHemMarks(image, spec, 'stripe', [255, 255, 255, 255]);
  if (design.group === 'winter') drawRibbedHem(image, spec, detail.includes('fur_hem') ? accent : shadow);
  if (detail.includes('tiers')) drawTierBands(image, spec, shadow);
  if (design.id === 'd01_pink_collar') drawHemMarks(image, spec, 'stripe', [255, 255, 255, 255]);

  // Front-only closures, bows, icons, and functional pockets.
  if (view === 'back' || spec.index > 5) return;

  const torsoY = Math.min(spec.waistY - 2, spec.neckY + 7);
  if (detail.includes('buttons')) {
    setPixel(image, x, spec.neckY + 5, accent);
    setPixel(image, x, spec.neckY + 7, accent);
  }
  if (design.id === 'd12_lime_ruffle') {
    setPixel(image, x, spec.neckY + 5, [255, 255, 255, 255]);
    setPixel(image, x, spec.neckY + 7, [255, 255, 255, 255]);
  }
  if (detail.includes('bow')) {
    const bowY = detail.includes('belt') ? spec.waistY + 1 : spec.neckY + 6;
    const bowX = detail.includes('side_bow') ? x + 5 : x;
    drawBow(image, bowX, bowY, accent, shadow);
  }
  if (detail.includes('snowflake')) drawSnowflake(image, x, torsoY, accent);
  if (detail.includes('pompom')) {
    setPixel(image, x - 1, spec.neckY + 7, accent);
    setPixel(image, x + 1, spec.neckY + 9, accent);
  }
  if (detail.includes('blue_stripes')) {
    drawBow(image, x, spec.neckY + 7, [236, 92, 140, 255]);
  }
  if (detail.includes('heart_pocket')) {
    const [px, py] = skirtPoint(image, spec, 0.58, 0.55);
    drawPocket(image, px, py, [255, 255, 255, 255], 'heart');
  } else if (detail.includes('flower_pocket')) {
    const [px, py] = skirtPoint(image, spec, 0.58, 0.55);
    drawPocket(image, px, py, accent, 'flower');
  } else if (detail.includes('double_pockets')) {
    for (const u of [0.28, 0.72]) {
      const [px, py] = skirtPoint(image, spec, u, 0.5);
      drawPocket(image, px, py, hexColor(design.base));
    }
  }
}

function addShortSleeveCapShadows(image, spec, shadow) {
  if (spec.index > 5) return;
  const snapshot = clonePng(image);
  for (let y = spec.neckY; y <= Math.min(spec.neckY + 8, 63); y += 1) {
    const span = spanAtRow(snapshot, y);
    if (!span) continue;
    for (let x = span[0]; x <= span[1]; x += 1) {
      if (!isInteriorPixel(snapshot, x, y)) continue;
      if (Math.abs(x - spec.center) < 8) continue;
      const nearSide = x <= span[0] + 3 || x >= span[1] - 3;
      if (nearSide) setPixel(image, x, y, shadow);
    }
  }
}

function buildDressLayer(design, view, pose) {
  const spec = POSE_SPECS[pose];
  const base = hexColor(design.base);
  const shadow = hexColor(design.shadow);
  const body = readPng(path.join(poseRoot, `${pose}.png`));
  const diaper = readPng(path.join(diaperRoot, view, `${pose}.png`));
  const approvedShirt = readPng(path.join(shirtRoot, view, `${pose}.png`));
  const undershirtBase = design.group === 'pinafore' ? hexColor('#F8F8F6') : base;
  const undershirtShadow = design.group === 'pinafore' ? hexColor('#D8D8D5') : shadow;
  const output = recolorApprovedShirt(approvedShirt, undershirtBase, undershirtShadow);

  if (design.silhouette === 'sleeveless') makeSleeveless(output, spec);
  if (design.silhouette === 'long_sleeve') {
    extendLongSleeves(output, body, diaper, spec, base, shadow);
  }

  if (design.silhouette === 'short_sleeve') {
    addShortSleeveCapShadows(output, spec, shadow);
  }

  const skirt = adjustedSkirt(spec, design.group);
  fillPolygon(output, skirt, base);
  addHemShadow(output, skirt, shadow);
  if (design.group === 'pinafore') drawPinafore(output, spec, design, view);
  drawDesignDetails(output, spec, design, view);
  // Details are drawn before the final limb cutout. Otherwise a hem, stripe,
  // or trim pass can repaint fabric over a bent hand or foot.
  exposeBentPoseLimbs(output, body, approvedShirt, diaper, spec);
  outlineAlpha(output);
  return output;
}

function makeFrameResource(design, view) {
  const lines = ['[gd_resource type="SpriteFrames" load_steps=9 format=3]', ''];
  for (let index = 0; index < POSES.length; index += 1) {
    const pose = POSES[index];
    lines.push(
      `[ext_resource type="Texture2D" path="res://assets/clothing/dresses/${design.id}/${view}/${pose}.png" id="${index + 1}_${view}_${pose}"]`,
    );
  }
  lines.push('', '[resource]', 'animations = [{', '"frames": [{');
  for (let index = 3; index <= 7; index += 1) {
    if (index > 3) lines.push('}, {');
    lines.push('"duration": 1.0,');
    lines.push(`"texture": ExtResource("${index + 1}_${view}_${POSES[index]}")`);
  }
  lines.push('}],', '"loop": false,', '"name": &"fall",', '"speed": 7.0', '}, {');
  lines.push('"frames": [{', '"duration": 1.0,');
  lines.push(`"texture": ExtResource("2_${view}_01_walk_center")`);
  lines.push('}],', '"loop": true,', '"name": &"idle",', '"speed": 1.0', '}, {');
  lines.push('"frames": [{');
  const walkFrames = [0, 1, 2, 1];
  for (let index = 0; index < walkFrames.length; index += 1) {
    if (index > 0) lines.push('}, {');
    const poseIndex = walkFrames[index];
    lines.push('"duration": 1.0,');
    lines.push(`"texture": ExtResource("${poseIndex + 1}_${view}_${POSES[poseIndex]}")`);
  }
  lines.push('}],', '"loop": true,', '"name": &"walk",', '"speed": 6.0', '}]', '');
  return lines.join('\n');
}

function tintBody(body, skin = '#B87145') {
  const color = hexColor(skin);
  const output = clonePng(body);
  for (let i = 0; i < output.data.length; i += 4) {
    if (output.data[i + 3] === 0) continue;
    output.data[i] = Math.round(output.data[i] * color[0] / 255);
    output.data[i + 1] = Math.round(output.data[i + 1] * color[1] / 255);
    output.data[i + 2] = Math.round(output.data[i + 2] * color[2] / 255);
  }
  return output;
}

function renderedCharacter(design, view, pose) {
  const body = tintBody(readPng(path.join(poseRoot, `${pose}.png`)));
  const diaper = readPng(path.join(diaperRoot, view, `${pose}.png`));
  const dress = readPng(path.join(dressRoot, design.id, view, `${pose}.png`));
  alphaOver(body, diaper);
  alphaOver(body, dress);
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
  Q: ['010', '101', '101', '011', '001'], R: ['110', '101', '110', '101', '101'],
  S: ['011', '100', '010', '001', '110'], T: ['111', '010', '010', '010', '010'],
  U: ['101', '101', '101', '101', '111'], V: ['101', '101', '101', '101', '010'],
  W: ['10101', '10101', '10101', '11011', '10001'], X: ['101', '101', '010', '101', '101'],
  Y: ['101', '101', '010', '010', '010'], Z: ['111', '001', '010', '100', '111'],
  ' ': ['0', '0', '0', '0', '0'], '-': ['0', '0', '111', '0', '0'],
  '0': ['111', '101', '101', '101', '111'], '1': ['010', '110', '010', '010', '111'],
  '2': ['110', '001', '010', '100', '111'], '3': ['110', '001', '010', '001', '110'],
  '4': ['101', '101', '111', '001', '001'], '5': ['111', '100', '110', '001', '110'],
  '6': ['011', '100', '110', '101', '010'], '7': ['111', '001', '010', '100', '100'],
  '8': ['010', '101', '010', '101', '010'], '9': ['010', '101', '011', '001', '110'],
};

function drawText(image, text, x, y, color, scale = 1) {
  let cursor = x;
  for (const character of text.toUpperCase()) {
    const glyph = FONT[character] || FONT[' '];
    const width = Math.max(...glyph.map((row) => row.length));
    for (let yy = 0; yy < glyph.length; yy += 1) {
      for (let xx = 0; xx < glyph[yy].length; xx += 1) {
        if (glyph[yy][xx] !== '1') continue;
        fillRect(image, cursor + xx * scale, y + yy * scale, scale, scale, color);
      }
    }
    cursor += (width + 1) * scale;
  }
}

function makeIdlePreview() {
  const panelWidth = 240;
  const panelHeight = 150;
  const proof = blank(panelWidth * 4, panelHeight * 12, hexColor('#07111F'));
  DESIGNS.forEach((design, index) => {
    const panelX = (index % 4) * panelWidth;
    const panelY = Math.floor(index / 4) * panelHeight;
    drawText(proof, `${String(index + 1).padStart(2, '0')} ${design.label}`, panelX + 6, panelY + 7, hexColor('#FFFFFF'), 1);
    blit(proof, renderedCharacter(design, 'front', '01_walk_center'), panelX + 26, panelY + 26, 2);
    blit(proof, renderedCharacter(design, 'back', '01_walk_center'), panelX + 122, panelY + 26, 2);
    fillRect(proof, panelX, panelY, panelWidth, 1, hexColor('#17D4E4'));
    fillRect(proof, panelX, panelY, 1, panelHeight, hexColor('#17D4E4'));
  });
  writePng(path.join(previewRoot, 'toddler_dresses_all_48_front_back_idle.png'), proof);
}

function makeMasterPreview() {
  const panelWidth = 288;
  const panelHeight = 292;
  const proof = blank(panelWidth * 4, panelHeight * 12, hexColor('#07111F'));
  DESIGNS.forEach((design, index) => {
    const panelX = (index % 4) * panelWidth;
    const panelY = Math.floor(index / 4) * panelHeight;
    drawText(proof, `${String(index + 1).padStart(2, '0')} ${design.label}`, panelX + 6, panelY + 6, hexColor('#FFFFFF'), 1);
    for (let viewIndex = 0; viewIndex < VIEWS.length; viewIndex += 1) {
      const view = VIEWS[viewIndex];
      for (let poseIndex = 0; poseIndex < POSES.length; poseIndex += 1) {
        const pose = POSES[poseIndex];
        const column = poseIndex % 4;
        const row = viewIndex * 2 + Math.floor(poseIndex / 4);
        blit(
          proof,
          renderedCharacter(design, view, pose),
          panelX + column * 70 + 3,
          panelY + row * 66 + 23,
          1,
        );
      }
    }
    fillRect(proof, panelX, panelY, panelWidth, 1, hexColor('#17D4E4'));
    fillRect(proof, panelX, panelY, 1, panelHeight, hexColor('#17D4E4'));
  });
  writePng(path.join(previewRoot, 'toddler_dresses_all_48_every_pose_master.png'), proof);
}

function makePocketPreview() {
  const pocketed = DESIGNS.filter((design) => design.has_pockets);
  const panelWidth = 300;
  const panelHeight = 220;
  const proof = blank(panelWidth * 3, panelHeight * 3, hexColor('#07111F'));
  pocketed.forEach((design, index) => {
    const panelX = (index % 3) * panelWidth;
    const panelY = Math.floor(index / 3) * panelHeight;
    drawText(proof, design.label, panelX + 8, panelY + 8, hexColor('#FFFFFF'), 1);
    drawText(
      proof,
      `${design.max_item_count} ITEM  ${design.max_weight_capacity.toFixed(2)} KG`,
      panelX + 8,
      panelY + 24,
      hexColor('#FFD45C'),
      1,
    );
    blit(proof, renderedCharacter(design, 'front', '01_walk_center'), panelX + 58, panelY + 46, 2);
    blit(proof, renderedCharacter(design, 'front', '04_stumble'), panelX + 162, panelY + 46, 2);
    fillRect(proof, panelX, panelY, panelWidth, 1, hexColor('#17D4E4'));
    fillRect(proof, panelX, panelY, 1, panelHeight, hexColor('#17D4E4'));
  });
  writePng(path.join(previewRoot, 'toddler_dresses_9_pocket_outfits.png'), proof);
}

for (const design of DESIGNS) {
  for (const view of VIEWS) {
    for (const pose of POSES) {
      const layer = buildDressLayer(design, view, pose);
      writePng(path.join(dressRoot, design.id, view, `${pose}.png`), layer);
    }
    fs.writeFileSync(
      path.join(dressRoot, design.id, `${view}_frames.tres`),
      makeFrameResource(design, view),
    );
  }
}

for (const base of GIRL_BASES) {
  for (const design of DESIGNS) {
    for (const view of VIEWS) {
      const outputDirectory = path.join(exportRoot, base, design.id, view);
      ensureDir(outputDirectory);
      for (const pose of POSES) {
        fs.copyFileSync(
          path.join(dressRoot, design.id, view, `${pose}.png`),
          path.join(outputDirectory, `${pose}.png`),
        );
      }
    }
  }
}

ensureDir(previewRoot);
makeIdlePreview();
makeMasterPreview();
makePocketPreview();

console.log(JSON.stringify({
  status: 'built',
  designs: DESIGNS.length,
  groups: [...new Set(DESIGNS.map((design) => design.group))],
  layers: DESIGNS.length * VIEWS.length * POSES.length,
  explicitGirlExports: DESIGNS.length * VIEWS.length * POSES.length * GIRL_BASES.length,
  pocketedOutfits: DESIGNS.filter((design) => design.has_pockets).length,
  visiblePockets: DESIGNS.filter((design) => design.has_pockets)
    .reduce((total, design) => total + design.max_item_count, 0),
}, null, 2));
