#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const root = path.resolve(__dirname, '..');
const shirtRoot = path.join(root, 'assets/clothing/tshirts');
const templateRoot = path.join(shirtRoot, '_approved_red_template');
const poseRoot = path.join(root, 'assets/animations/toddler_walk_fall');
const diaperRoot = path.join(root, 'assets/clothing/diaper');
const exportRoot = path.join(root, 'exports/toddler_tshirts_by_base');
const previewRoot = path.join(root, 'previews/toddler_tshirts');
const manifestPath = path.join(shirtRoot, 'manifest.json');

const POSES = [
  '00_walk_left',
  '01_walk_center',
  '02_walk_right',
  '03_overstep',
  '04_stumble',
  '05_kneel',
  '06_catch',
  '07_fallen',
];
const VIEWS = ['front', 'back'];
const BASES = ['human_boy', 'human_girl', 'elf_boy', 'elf_girl'];
const RED_BASE = [219, 59, 50, 255];
const RED_SHADOW = [176, 38, 29, 255];
const BLACK = [0, 0, 0, 255];
const TRANSPARENT = [0, 0, 0, 0];

// The shirt sits partly behind the modular head.  These fixed native-pixel
// anchors follow the neck through the walking and early fall poses.  The
// floor poses are intentionally omitted: the head covers their neckline and
// the OutfitLayer is kept below the head in the scene.
const COLLAR_SPECS = {
  front: {
    '00_walk_left':   { cx: 34, y: 23, tilt: 0.0, deep: true },
    '01_walk_center': { cx: 33, y: 23, tilt: 0.0, deep: true },
    '02_walk_right':  { cx: 32, y: 24, tilt: 0.0, deep: true },
    '03_overstep':    { cx: 34, y: 26, tilt: 0.15, deep: true },
    '04_stumble':     { cx: 36, y: 29, tilt: 0.20, deep: false },
    '05_kneel':       { cx: 34, y: 38, tilt: 0.20, deep: false },
  },
  back: {
    '00_walk_left':   { cx: 34, y: 23, tilt: 0.0, deep: true },
    '01_walk_center': { cx: 33, y: 23, tilt: 0.0, deep: true },
    '02_walk_right':  { cx: 32, y: 24, tilt: 0.0, deep: true },
    '03_overstep':    { cx: 34, y: 26, tilt: 0.15, deep: true },
    '04_stumble':     { cx: 36, y: 30, tilt: 0.20, deep: false },
    '05_kneel':       { cx: 34, y: 39, tilt: 0.20, deep: false },
  },
};

const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const DESIGNS = manifest.designs;

function ensureDir(dir) {
  fs.mkdirSync(dir, { recursive: true });
}

function readPng(file) {
  return PNG.sync.read(fs.readFileSync(file));
}

function clonePng(png) {
  return PNG.sync.read(PNG.sync.write(png));
}

function writePng(file, png) {
  ensureDir(path.dirname(file));
  fs.writeFileSync(file, PNG.sync.write(png, { colorType: 6 }));
}

function hexToRgba(hex) {
  const value = hex.replace('#', '');
  return [
    Number.parseInt(value.slice(0, 2), 16),
    Number.parseInt(value.slice(2, 4), 16),
    Number.parseInt(value.slice(4, 6), 16),
    255,
  ];
}

function pixel(png, index) {
  return [
    png.data[index],
    png.data[index + 1],
    png.data[index + 2],
    png.data[index + 3],
  ];
}

function setPixel(png, index, color) {
  png.data[index] = color[0];
  png.data[index + 1] = color[1];
  png.data[index + 2] = color[2];
  png.data[index + 3] = color[3];
}

function sameColor(a, b) {
  return a[0] === b[0] && a[1] === b[1] &&
    a[2] === b[2] && a[3] === b[3];
}

function plainMappedColor(sourceColor, design) {
  if (sourceColor[3] === 0) return TRANSPARENT;
  if (sameColor(sourceColor, RED_BASE)) return hexToRgba(design.base);
  if (sameColor(sourceColor, RED_SHADOW)) return hexToRgba(design.shadow);
  if (sameColor(sourceColor, BLACK)) return BLACK;
  return sourceColor;
}

function buildDesignLayer(template, legacyRed, legacyDesign, design) {
  const output = clonePng(template);

  for (let i = 0; i < output.data.length; i += 4) {
    const templateColor = pixel(template, i);
    setPixel(output, i, plainMappedColor(templateColor, design));
  }

  // Preserve only a design's intentional interior differences (decals,
  // stripes, or raglan sleeve colors), then clip them to the exact approved
  // short-sleeve alpha mask. The rejected outer silhouette cannot survive.
  for (let i = 0; i < output.data.length; i += 4) {
    const templateColor = pixel(template, i);
    if (templateColor[3] === 0 || sameColor(templateColor, BLACK)) continue;

    const legacyRedColor = pixel(legacyRed, i);
    const legacyDesignColor = pixel(legacyDesign, i);
    if (legacyRedColor[3] === 0 || legacyDesignColor[3] === 0) continue;
    if (sameColor(legacyRedColor, BLACK)) continue;

    const expectedPlainColor = plainMappedColor(legacyRedColor, design);
    if (!sameColor(legacyDesignColor, expectedPlainColor)) {
      setPixel(output, i, legacyDesignColor);
    }
  }

  return output;
}

function blank(width, height) {
  return new PNG({
    width,
    height,
    colorType: 6,
    inputColorType: 6,
    inputHasAlpha: true,
  });
}

function rgba(hex, alpha = 255) {
  const color = hexToRgba(hex);
  color[3] = alpha;
  return color;
}

function setXY(png, x, y, color) {
  if (x < 0 || y < 0 || x >= png.width || y >= png.height) return;
  setPixel(png, (y * png.width + x) * 4, color);
}

function collarY(spec, u, v) {
  return spec.y + Math.round(u * spec.tilt) + v;
}

function applyCrewNeck(png, spec) {
  // A real open crew neck: transparent skin opening with a one-pixel black
  // inner rim.  It is deliberately a U, not a straight cut across the chest.
  const openingRows = spec.deep
    ? [3, 2, 2, 1]
    : [2, 1];

  for (let v = 0; v < openingRows.length; v += 1) {
    const radius = openingRows[v];
    for (let u = -radius; u <= radius; u += 1) {
      setXY(png, spec.cx + u, collarY(spec, u, v), TRANSPARENT);
    }
    setXY(
      png,
      spec.cx - radius - 1,
      collarY(spec, -radius - 1, v),
      BLACK,
    );
    setXY(
      png,
      spec.cx + radius + 1,
      collarY(spec, radius + 1, v),
      BLACK,
    );
  }

  const bottomV = openingRows.length;
  for (let u = -1; u <= 1; u += 1) {
    setXY(png, spec.cx + u, collarY(spec, u, bottomV), BLACK);
  }
}

function applyFallenUnderFaceBand(png) {
  // The final backward-fall frame keeps a narrow torso band visible directly
  // beneath the chin, as in the approved in-game screenshot. The wide side
  // sections remain the short sleeves; this center fill does not enter the
  // face area.
  for (let x = 21; x <= 41; x += 1) setXY(png, x, 52, RED_BASE);
  for (let x = 20; x <= 42; x += 1) setXY(png, x, 53, RED_BASE);
  for (let x = 20; x <= 42; x += 1) setXY(png, x, 54, RED_SHADOW);
  for (let x = 21; x <= 41; x += 1) setXY(png, x, 55, BLACK);
  setXY(png, 19, 53, BLACK);
  setXY(png, 19, 54, BLACK);
  setXY(png, 43, 53, BLACK);
  setXY(png, 43, 54, BLACK);
}

function fillRect(png, x, y, width, height, color) {
  for (let yy = y; yy < y + height; yy += 1) {
    for (let xx = x; xx < x + width; xx += 1) setXY(png, xx, yy, color);
  }
}

function composite(base, overlay) {
  const output = clonePng(base);
  for (let i = 0; i < output.data.length; i += 4) {
    if (overlay.data[i + 3] === 0) continue;
    output.data[i] = overlay.data[i];
    output.data[i + 1] = overlay.data[i + 1];
    output.data[i + 2] = overlay.data[i + 2];
    output.data[i + 3] = overlay.data[i + 3];
  }
  return output;
}

function tintBody(body, skin = '#B87145') {
  const color = hexToRgba(skin);
  const output = clonePng(body);
  for (let i = 0; i < output.data.length; i += 4) {
    if (output.data[i + 3] === 0) continue;
    output.data[i] = Math.round(output.data[i] * color[0] / 255);
    output.data[i + 1] = Math.round(output.data[i + 1] * color[1] / 255);
    output.data[i + 2] = Math.round(output.data[i + 2] * color[2] / 255);
  }
  return output;
}

function blit(destination, source, offsetX, offsetY, scale = 1) {
  for (let y = 0; y < source.height; y += 1) {
    for (let x = 0; x < source.width; x += 1) {
      const sourceIndex = (y * source.width + x) * 4;
      if (source.data[sourceIndex + 3] === 0) continue;
      const color = pixel(source, sourceIndex);
      for (let sy = 0; sy < scale; sy += 1) {
        for (let sx = 0; sx < scale; sx += 1) {
          setXY(
            destination,
            offsetX + x * scale + sx,
            offsetY + y * scale + sy,
            color,
          );
        }
      }
    }
  }
}

const FONT = {
  A:['010','101','111','101','101'], B:['110','101','110','101','110'],
  C:['011','100','100','100','011'], D:['110','101','101','101','110'],
  E:['111','100','110','100','111'], F:['111','100','110','100','100'],
  G:['011','100','101','101','011'], H:['101','101','111','101','101'],
  I:['111','010','010','010','111'], J:['001','001','001','101','010'],
  K:['101','101','110','101','101'], L:['100','100','100','100','111'],
  M:['10001','11011','10101','10101','10101'], N:['101','111','111','111','101'],
  O:['010','101','101','101','010'], P:['110','101','110','100','100'],
  Q:['010','101','101','011','001'], R:['110','101','110','101','101'],
  S:['011','100','010','001','110'], T:['111','010','010','010','010'],
  U:['101','101','101','101','111'], V:['101','101','101','101','010'],
  W:['10101','10101','10101','11011','10001'], X:['101','101','010','101','101'],
  Y:['101','101','010','010','010'], Z:['111','001','010','100','111'],
  ' ':['0','0','0','0','0'], '-':['0','0','111','0','0'],
  '0':['111','101','101','101','111'], '1':['010','110','010','010','111'],
  '2':['110','001','010','100','111'], '3':['110','001','010','001','110'],
  '4':['101','101','111','001','001'], '5':['111','100','110','001','110'],
  '6':['011','100','110','101','010'], '7':['111','001','010','010','010'],
  '8':['010','101','010','101','010'], '9':['010','101','011','001','110'],
};

function drawText(png, text, x, y, color, scale = 1) {
  let cursorX = x;
  for (const character of text.toUpperCase()) {
    const glyph = FONT[character] || FONT[' '];
    const width = Math.max(...glyph.map((row) => row.length));
    for (let yy = 0; yy < glyph.length; yy += 1) {
      for (let xx = 0; xx < glyph[yy].length; xx += 1) {
        if (glyph[yy][xx] === '1') {
          fillRect(png, cursorX + xx * scale, y + yy * scale, scale, scale, color);
        }
      }
    }
    cursorX += (width + 1) * scale;
  }
}

function renderedCharacter(designId, view, pose) {
  const body = tintBody(readPng(path.join(poseRoot, `${pose}.png`)));
  const diaper = readPng(path.join(diaperRoot, view, `${pose}.png`));
  const shirt = readPng(path.join(shirtRoot, designId, view, `${pose}.png`));
  return composite(composite(body, diaper), shirt);
}

function makePaletteProof() {
  const proof = blank(800, 570);
  fillRect(proof, 0, 0, proof.width, proof.height, rgba('#07111F'));
  for (let index = 0; index < DESIGNS.length; index += 1) {
    const design = DESIGNS[index];
    const column = index % 4;
    const row = Math.floor(index / 4);
    const originX = column * 200;
    const originY = row * 190;
    drawText(proof, design.label, originX + 6, originY + 8, rgba('#FFFFFF'), 2);
    blit(proof, renderedCharacter(design.id, 'front', '01_walk_center'), originX + 12, originY + 38, 2);
    blit(proof, renderedCharacter(design.id, 'back', '01_walk_center'), originX + 104, originY + 38, 2);
  }
  writePng(path.join(previewRoot, 'toddler_tshirts_APPROVED_FIT_C_KEY_palette.png'), proof);
  writePng(path.join(previewRoot, 'toddler_tshirts_all_12_palette_front_back.png'), proof);
}

function makeSequenceProof(design) {
  const proof = blank(704, 624);
  fillRect(proof, 0, 0, proof.width, proof.height, rgba('#07111F'));
  for (let viewIndex = 0; viewIndex < VIEWS.length; viewIndex += 1) {
    const view = VIEWS[viewIndex];
    for (let poseIndex = 0; poseIndex < POSES.length; poseIndex += 1) {
      const pose = POSES[poseIndex];
      const column = poseIndex % 4;
      const row = viewIndex * 2 + Math.floor(poseIndex / 4);
      const originX = column * 176;
      const originY = row * 156;
      drawText(proof, `${view} ${pose.slice(0, 2)}`, originX + 6, originY + 6, rgba('#BDEFFF'), 2);
      blit(proof, renderedCharacter(design.id, view, pose), originX + 24, originY + 24, 2);
    }
  }
  writePng(path.join(previewRoot, `${design.id}_all_poses_front_back.png`), proof);
  if (design.id === '01_red') {
    writePng(path.join(previewRoot, '01_red_APPROVED_FIT_all_poses_front_back.png'), proof);
  }
}

function makeMasterProof() {
  const panelWidth = 352;
  const panelHeight = 312;
  const proof = blank(panelWidth * 3, panelHeight * 4);
  fillRect(proof, 0, 0, proof.width, proof.height, rgba('#07111F'));
  for (let index = 0; index < DESIGNS.length; index += 1) {
    const design = DESIGNS[index];
    const panelX = (index % 3) * panelWidth;
    const panelY = Math.floor(index / 3) * panelHeight;
    drawText(proof, `${String(index + 1).padStart(2, '0')} ${design.label}`, panelX + 8, panelY + 7, rgba('#FFFFFF'), 2);
    for (let viewIndex = 0; viewIndex < VIEWS.length; viewIndex += 1) {
      const view = VIEWS[viewIndex];
      for (let poseIndex = 0; poseIndex < POSES.length; poseIndex += 1) {
        const pose = POSES[poseIndex];
        const column = poseIndex % 4;
        const row = viewIndex * 2 + Math.floor(poseIndex / 4);
        blit(
          proof,
          renderedCharacter(design.id, view, pose),
          panelX + column * 88 + 12,
          panelY + row * 72 + 24,
          1,
        );
      }
    }
    fillRect(proof, panelX, panelY, panelWidth, 2, rgba('#17D4E4'));
    fillRect(proof, panelX, panelY, 2, panelHeight, rgba('#17D4E4'));
  }
  writePng(path.join(previewRoot, 'toddler_tshirts_all_12_every_pose_master.png'), proof);
}

for (const view of VIEWS) {
  for (const pose of POSES) {
    const templateFile = path.join(templateRoot, view, `${pose}.png`);
    if (!fs.existsSync(templateFile)) {
      throw new Error(`Missing approved template: ${templateFile}`);
    }
    const collarSpec = COLLAR_SPECS[view][pose];
    if (collarSpec) {
      const template = readPng(templateFile);
      applyCrewNeck(template, collarSpec);
      writePng(templateFile, template);
    }
    if (pose === '07_fallen') {
      const template = readPng(templateFile);
      applyFallenUnderFaceBand(template);
      writePng(templateFile, template);
    }
  }
}

// Snapshot the legacy design pixels before replacing anything. Those pixels
// supply only decals/stripes/raglan colors; their rejected silhouettes are
// clipped away by the approved template.
const legacy = {};
for (const design of DESIGNS) {
  legacy[design.id] = {};
  for (const view of VIEWS) {
    legacy[design.id][view] = {};
    for (const pose of POSES) {
      legacy[design.id][view][pose] = readPng(
        path.join(shirtRoot, design.id, view, `${pose}.png`),
      );
    }
  }
}

for (const view of VIEWS) {
  for (const pose of POSES) {
    const template = readPng(path.join(templateRoot, view, `${pose}.png`));
    const legacyRed = legacy['01_red'][view][pose];
    for (const design of DESIGNS) {
      const output = design.id === '01_red'
        ? template
        : buildDesignLayer(template, legacyRed, legacy[design.id][view][pose], design);
      writePng(path.join(shirtRoot, design.id, view, `${pose}.png`), output);
    }
  }
}

for (const base of BASES) {
  for (const design of DESIGNS) {
    for (const view of VIEWS) {
      const outputDir = path.join(exportRoot, base, design.id, view);
      ensureDir(outputDir);
      for (const pose of POSES) {
        fs.copyFileSync(
          path.join(shirtRoot, design.id, view, `${pose}.png`),
          path.join(outputDir, `${pose}.png`),
        );
      }
    }
  }
}

manifest.fitTemplate = 'approved short-sleeve fit with open crew-neck collar';
manifest.collar = 'rounded transparent skin opening with pure-black inner rim';
manifest.fallFaceRule = 'wide short sleeves and a solid torso band remain beneath the chin; OutfitLayer stays below HeadJoint';
manifest.fallenTarget = 'matches the user-approved screenshot: shirt band below the face with diaper visible below';
manifest.changeClothesKey = 'C';
fs.writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);

ensureDir(previewRoot);
makePaletteProof();
for (const design of DESIGNS) makeSequenceProof(design);
makeMasterProof();

console.log(JSON.stringify({
  status: 'built',
  designs: DESIGNS.length,
  posesPerView: POSES.length,
  views: VIEWS.length,
  approvedFitLayers: DESIGNS.length * POSES.length * VIEWS.length,
  changeClothesKey: 'C',
}, null, 2));
