#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const outPath = path.join(
  root,
  'previews/toddler_tshirts/toddler_tshirt_TARGET_SCREENSHOT_installed_proof.png',
);
const skin = [51, 51, 51, 255];
const blond = [227, 188, 89, 255];
const poses = [
  { name: '01_walk_center', label: 'COLLAR OPEN', index: 1 },
  { name: '07_fallen', label: 'FALLEN - FACE CLEAR', index: 7 },
];
const headPositions = [
  [23.7, 25.0], [22.0, 25.0], [21.1, 25.2], [23.5, 33.0],
  [25.6, 35.6], [23.3, 42.8], [20.1, 50.8], [20.2, 50.8],
];
const headRotations = [0, 0, 0, 9, 10, 8, 6, 0];

function read(rel) {
  return PNG.sync.read(fs.readFileSync(path.join(root, rel)));
}

function blank(width, height, color = [0, 0, 0, 0]) {
  const image = new PNG({ width, height, colorType: 6 });
  for (let i = 0; i < image.data.length; i += 4) {
    image.data[i] = color[0];
    image.data[i + 1] = color[1];
    image.data[i + 2] = color[2];
    image.data[i + 3] = color[3];
  }
  return image;
}

function clone(image) {
  return PNG.sync.read(PNG.sync.write(image));
}

function crop(image, x, y, width, height) {
  const output = blank(width, height);
  for (let yy = 0; yy < height; yy += 1) {
    for (let xx = 0; xx < width; xx += 1) {
      const source = ((y + yy) * image.width + x + xx) * 4;
      const target = (yy * width + xx) * 4;
      for (let c = 0; c < 4; c += 1) output.data[target + c] = image.data[source + c];
    }
  }
  return output;
}

function tint(image, color) {
  const output = clone(image);
  for (let i = 0; i < output.data.length; i += 4) {
    if (output.data[i + 3] === 0) continue;
    output.data[i] = Math.round(output.data[i] * color[0] / 255);
    output.data[i + 1] = Math.round(output.data[i + 1] * color[1] / 255);
    output.data[i + 2] = Math.round(output.data[i + 2] * color[2] / 255);
  }
  return output;
}

function tintHair(image) {
  const output = clone(image);
  for (let i = 0; i < output.data.length; i += 4) {
    if (output.data[i + 3] === 0) continue;
    const value = Math.max(output.data[i], output.data[i + 1], output.data[i + 2]);
    if (value < 28) {
      output.data[i] = 0;
      output.data[i + 1] = 0;
      output.data[i + 2] = 0;
    } else {
      const shade = 0.55 + (value / 255) * 0.45;
      output.data[i] = Math.round(blond[0] * shade);
      output.data[i + 1] = Math.round(blond[1] * shade);
      output.data[i + 2] = Math.round(blond[2] * shade);
    }
  }
  return output;
}

function alphaOver(destination, source) {
  for (let i = 0; i < destination.data.length; i += 4) {
    const alpha = source.data[i + 3] / 255;
    if (alpha <= 0) continue;
    const inverse = 1 - alpha;
    destination.data[i] = Math.round(source.data[i] * alpha + destination.data[i] * inverse);
    destination.data[i + 1] = Math.round(source.data[i + 1] * alpha + destination.data[i + 1] * inverse);
    destination.data[i + 2] = Math.round(source.data[i + 2] * alpha + destination.data[i + 2] * inverse);
    destination.data[i + 3] = Math.round(255 * alpha + destination.data[i + 3] * inverse);
  }
}

function transformed(source, centerX, centerY, scaleX, scaleY, degrees) {
  const output = blank(64, 64);
  const radians = degrees * Math.PI / 180;
  const cosine = Math.cos(radians);
  const sine = Math.sin(radians);
  for (let y = 0; y < 64; y += 1) {
    for (let x = 0; x < 64; x += 1) {
      const dx = x + 0.5 - centerX;
      const dy = y + 0.5 - centerY;
      const localX = (cosine * dx + sine * dy) / scaleX + source.width / 2;
      const localY = (-sine * dx + cosine * dy) / scaleY + source.height / 2;
      const sx = Math.floor(localX);
      const sy = Math.floor(localY);
      if (sx < 0 || sy < 0 || sx >= source.width || sy >= source.height) continue;
      const sourceIndex = (sy * source.width + sx) * 4;
      if (source.data[sourceIndex + 3] === 0) continue;
      const targetIndex = (y * 64 + x) * 4;
      for (let c = 0; c < 4; c += 1) output.data[targetIndex + c] = source.data[sourceIndex + c];
    }
  }
  return output;
}

function rotatedOffset(x, y, degrees) {
  const radians = degrees * Math.PI / 180;
  return [
    x * Math.cos(radians) - y * Math.sin(radians),
    x * Math.sin(radians) + y * Math.cos(radians),
  ];
}

function nodeLayer(source, jointX, jointY, localX, localY, scaleX, scaleY, degrees) {
  const [offsetX, offsetY] = rotatedOffset(localX, localY, degrees);
  return transformed(source, jointX + offsetX, jointY + offsetY, scaleX, scaleY, degrees);
}

function renderCharacter(pose) {
  const jointX = headPositions[pose.index][0] + 10.5;
  const jointY = headPositions[pose.index][1];
  const degrees = headRotations[pose.index];
  const scene = blank(64, 64);

  const hairBack = tintHair(read('assets/hair/hair_style_01_back.png'));
  alphaOver(scene, nodeLayer(hairBack, jointX, jointY, 0, -11.5, 1.45, 1, degrees));

  alphaOver(scene, tint(read(`assets/animations/toddler_walk_fall/${pose.name}.png`), skin));
  alphaOver(scene, read(`assets/clothing/diaper/front/${pose.name}.png`));
  alphaOver(scene, read(`assets/clothing/tshirts/07_orange_flower/front/${pose.name}.png`));

  const head = tint(read('assets/body_parts/01_head_round_human.png'), skin);
  alphaOver(scene, nodeLayer(head, jointX, jointY, 0, -11.5, 0.674419, 0.642857, degrees));

  const eyeSkinAtlas = read('assets/eyes/image_24be5e_skin_mask.png');
  const eyeDetailsAtlas = read('assets/eyes/image_24be5e_details.png');
  alphaOver(scene, nodeLayer(tint(crop(eyeSkinAtlas, 0, 0, 16, 8), skin), jointX, jointY, 0, -10, 1.5, 1.5, degrees));
  alphaOver(scene, nodeLayer(crop(eyeDetailsAtlas, 0, 0, 16, 8), jointX, jointY, 0, -10, 1.5, 1.5, degrees));

  const mouthSkin = tint(read('assets/mouths/skin_frames/mouth_skin_23.png'), skin);
  const mouth = read('assets/mouths/detail_frames/mouth_detail_23.png');
  alphaOver(scene, nodeLayer(mouthSkin, jointX, jointY, 0, -1, 1, 1, degrees));
  alphaOver(scene, nodeLayer(mouth, jointX, jointY, 0, -1, 1, 1, degrees));

  const hairFront = tintHair(read('assets/hair/hair_style_01_front.png'));
  alphaOver(scene, nodeLayer(hairFront, jointX, jointY, 0, -11.5, 1.45, 1, degrees));
  return scene;
}

function setPixel(image, x, y, color) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return;
  const index = (y * image.width + x) * 4;
  for (let c = 0; c < 4; c += 1) image.data[index + c] = color[c];
}

function blitScaled(destination, source, offsetX, offsetY, scale) {
  for (let y = 0; y < source.height; y += 1) {
    for (let x = 0; x < source.width; x += 1) {
      const index = (y * source.width + x) * 4;
      if (source.data[index + 3] === 0) continue;
      const color = [source.data[index], source.data[index + 1], source.data[index + 2], source.data[index + 3]];
      for (let yy = 0; yy < scale; yy += 1) {
        for (let xx = 0; xx < scale; xx += 1) setPixel(destination, offsetX + x * scale + xx, offsetY + y * scale + yy, color);
      }
    }
  }
}

const font = {
  A:['010','101','111','101','101'], C:['011','100','100','100','011'],
  E:['111','100','110','100','111'], F:['111','100','110','100','100'],
  H:['101','101','111','101','101'], I:['111','010','010','010','111'],
  L:['100','100','100','100','111'], N:['101','111','111','111','101'],
  O:['010','101','101','101','010'], P:['110','101','110','100','100'],
  R:['110','101','110','101','101'], T:['111','010','010','010','010'],
  V:['101','101','101','101','010'], '-':['0','0','111','0','0'],
  ' ':['0','0','0','0','0'],
};

function drawText(image, text, x, y, scale) {
  let cursor = x;
  for (const character of text) {
    const glyph = font[character] || font[' '];
    const width = Math.max(...glyph.map((row) => row.length));
    for (let yy = 0; yy < glyph.length; yy += 1) {
      for (let xx = 0; xx < glyph[yy].length; xx += 1) {
        if (glyph[yy][xx] !== '1') continue;
        for (let sy = 0; sy < scale; sy += 1) {
          for (let sx = 0; sx < scale; sx += 1) setPixel(image, cursor + xx * scale + sx, y + yy * scale + sy, [255, 255, 255, 255]);
        }
      }
    }
    cursor += (width + 1) * scale;
  }
}

const proof = blank(840, 456, [7, 17, 31, 255]);
for (let index = 0; index < poses.length; index += 1) {
  const x = 24 + index * 408;
  drawText(proof, poses[index].label, x + 36, 18, 3);
  blitScaled(proof, renderCharacter(poses[index]), x, 54, 6);
}

fs.mkdirSync(path.dirname(outPath), { recursive: true });
fs.writeFileSync(outPath, PNG.sync.write(proof, { colorType: 6 }));
console.log(outPath);
