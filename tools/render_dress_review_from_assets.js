#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const dressRoot = path.join(root, 'assets/clothing/dresses');
const bodyRoot = path.join(root, 'assets/animations/toddler_walk_fall');
const diaperRoot = path.join(root, 'assets/clothing/diaper');
const previewRoot = path.join(root, 'previews/toddler_dresses_reference_rebuild');
const manifest = JSON.parse(fs.readFileSync(path.join(dressRoot, 'manifest.json'), 'utf8'));
const WHITE = [255, 255, 255, 255];
const CYAN = [88, 224, 232, 255];
const BACKGROUND = [7, 17, 31, 255];
const SKIN = [184, 113, 69, 255];

function ensureDir(directory) {
  fs.mkdirSync(directory, { recursive: true });
}

function readPng(file) {
  return PNG.sync.read(fs.readFileSync(file));
}

function clonePng(image) {
  return PNG.sync.read(PNG.sync.write(image));
}

function blank(width, height, color = [0, 0, 0, 0]) {
  const image = new PNG({ width, height, colorType: 6, inputColorType: 6, inputHasAlpha: true });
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

function getPixel(image, x, y) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return [0, 0, 0, 0];
  const offset = (y * image.width + x) * 4;
  return [image.data[offset], image.data[offset + 1], image.data[offset + 2], image.data[offset + 3]];
}

function setPixel(image, x, y, color) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return;
  const offset = (y * image.width + x) * 4;
  image.data[offset] = color[0];
  image.data[offset + 1] = color[1];
  image.data[offset + 2] = color[2];
  image.data[offset + 3] = color[3];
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

function tintBody(body) {
  const output = clonePng(body);
  for (let offset = 0; offset < output.data.length; offset += 4) {
    if (output.data[offset + 3] === 0) continue;
    output.data[offset] = Math.round(output.data[offset] * SKIN[0] / 255);
    output.data[offset + 1] = Math.round(output.data[offset + 1] * SKIN[1] / 255);
    output.data[offset + 2] = Math.round(output.data[offset + 2] * SKIN[2] / 255);
  }
  return output;
}

function character(design, view, pose) {
  const output = tintBody(readPng(path.join(bodyRoot, `${pose}.png`)));
  alphaOver(output, readPng(path.join(diaperRoot, view, `${pose}.png`)));
  alphaOver(output, readPng(path.join(dressRoot, design.id, view, `${pose}.png`)));
  return output;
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

function fillRect(image, x, y, width, height, color) {
  for (let yy = y; yy < y + height; yy += 1) {
    for (let xx = x; xx < x + width; xx += 1) setPixel(image, xx, yy, color);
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

function renderAllIdle() {
  const panelWidth = 320;
  const panelHeight = 220;
  const proof = blank(panelWidth * 4, panelHeight * 12, BACKGROUND);
  manifest.designs.forEach((design, index) => {
    const panelX = (index % 4) * panelWidth;
    const panelY = Math.floor(index / 4) * panelHeight;
    drawText(proof, `${String(index + 1).padStart(2, '0')} ${design.label}`, panelX + 8, panelY + 8, WHITE, 1);
    drawText(proof, 'FRONT', panelX + 22, panelY + 30, CYAN, 1);
    drawText(proof, 'BACK', panelX + 190, panelY + 30, CYAN, 1);
    blit(proof, character(design, 'front', '01_walk_center'), panelX + 6, panelY + 28, 3);
    blit(proof, character(design, 'back', '01_walk_center'), panelX + 166, panelY + 28, 3);
    fillRect(proof, panelX, panelY, panelWidth, 1, CYAN);
    fillRect(proof, panelX, panelY, 1, panelHeight, CYAN);
  });
  writePng(path.join(previewRoot, 'all_48_rebuilt_actual_idle_layers.png'), proof);
}

function renderFocused() {
  const ids = ['d07_blue_stripe_bow', 'd23_pink_polka_pocket'];
  const designs = ids.map((id) => manifest.designs.find((item) => item.id === id));
  const scale = 3;
  const labelWidth = 176;
  const frameWidth = 64 * scale;
  const rowHeight = 64 * scale;
  const designHeight = rowHeight * 2 + 36;
  const proof = blank(labelWidth + frameWidth * manifest.poses.length, designHeight * designs.length, BACKGROUND);
  designs.forEach((design, designIndex) => {
    const top = designIndex * designHeight;
    drawText(proof, design.id.replaceAll('_', ' '), 8, top + 8, WHITE, 1);
    drawText(proof, 'FRONT', 8, top + 42, CYAN, 1);
    drawText(proof, 'BACK', 8, top + 42 + rowHeight, CYAN, 1);
    for (let poseIndex = 0; poseIndex < manifest.poses.length; poseIndex += 1) {
      const pose = manifest.poses[poseIndex];
      blit(proof, character(design, 'front', pose), labelWidth + poseIndex * frameWidth, top + 24, scale);
      blit(proof, character(design, 'back', pose), labelWidth + poseIndex * frameWidth, top + 24 + rowHeight, scale);
    }
  });
  writePng(path.join(previewRoot, 'd07_d23_rebuilt_actual_64px_layers.png'), proof);
}

ensureDir(previewRoot);
renderAllIdle();
renderFocused();
console.log(JSON.stringify({ status: 'rendered-from-installed-review-assets', designs: 48 }, null, 2));
