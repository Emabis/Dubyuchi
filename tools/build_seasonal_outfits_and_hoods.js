#!/usr/bin/env node

const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

const ROOT = path.resolve(__dirname, '..');
const ASSET_ROOT = path.join(ROOT, 'assets/clothing/seasonal');
const EXPORT_ROOT = path.join(ROOT, 'exports/toddler_seasonal_by_base');
const PREVIEW_ROOT = path.join(ROOT, 'previews/toddler_seasonal_hoods');
const SHIRT_ROOT = path.join(ROOT, 'assets/clothing/tshirts/01_red');
const BODY_ROOT = path.join(ROOT, 'assets/animations/toddler_walk_fall');
const DIAPER_ROOT = path.join(ROOT, 'assets/clothing/diaper');
const HUMAN_HEAD_PATH = path.join(ROOT, 'assets/body_parts/01_head_round_human.png');
const HUMAN_HAIR_BACK_PATH = path.join(ROOT, 'assets/hair/hair_style_01_back.png');
const HUMAN_HAIR_FRONT_PATH = path.join(ROOT, 'assets/hair/hair_style_01_front.png');
const HOOD_HAIR_PROOF_PATHS = [
  ['straight', path.join(ROOT, 'assets/hair/human_modulate_52/sprites_43x64/straight/front_layer/human_straight_style_01_front.png')],
  ['wavy', path.join(ROOT, 'assets/hair/human_modulate_52/sprites_43x64/wavy/front_layer/human_wavy_style_01_front.png')],
  ['curly', path.join(ROOT, 'assets/hair/human_modulate_52/sprites_43x64/curly/front_layer/human_curly_style_01_front.png')],
  ['coily', path.join(ROOT, 'assets/hair/human_modulate_52/sprites_43x64/coily/front_layer/human_coily_style_01_front.png')],
];
const EYE_SKIN_ATLAS_PATH = path.join(ROOT, 'assets/eyes/image_24be5e_skin_mask.png');
const EYE_DETAIL_ATLAS_PATH = path.join(ROOT, 'assets/eyes/image_24be5e_details.png');
const MOUTH_DETAIL_PATH = path.join(ROOT, 'assets/mouths/detail_frames/mouth_detail_23.png');

const POSES = [
  '00_walk_left', '01_walk_center', '02_walk_right', '03_overstep',
  '04_stumble', '05_kneel', '06_catch', '07_fallen',
];
const VIEWS = ['front', 'back'];
const GIRL_BASES = ['human_girl', 'elf_girl'];
const ALL_BASES = ['human_girl', 'human_boy', 'elf_girl', 'elf_boy'];
const BLACK = [0, 0, 0, 255];
const TRANSPARENT = [0, 0, 0, 0];
const WHITE = [255, 255, 255, 255];
const SHIRT_BASE = [219, 59, 50, 255];
const SHIRT_SHADOW = [176, 38, 29, 255];

const POSE_SPECS = {
  '00_walk_left': { index: 0, center: 34, neckY: 23, waistY: 34, skirt: [[24,34],[44,34],[49,49],[45,53],[21,53],[17,50]] },
  '01_walk_center': { index: 1, center: 32, neckY: 23, waistY: 34, skirt: [[22,34],[43,34],[48,50],[44,53],[20,53],[16,50]] },
  '02_walk_right': { index: 2, center: 32, neckY: 24, waistY: 34, skirt: [[22,34],[42,34],[47,50],[43,53],[18,53],[15,50]] },
  '03_overstep': { index: 3, center: 29, neckY: 25, waistY: 35, skirt: [[20,35],[40,36],[42,50],[37,54],[15,54],[12,51]] },
  '04_stumble': { index: 4, center: 30, neckY: 28, waistY: 38, skirt: [[21,38],[41,39],[41,52],[35,56],[13,55],[10,52]] },
  '05_kneel': { index: 5, center: 28, neckY: 37, waistY: 43, skirt: [[19,43],[40,44],[39,54],[32,59],[12,58],[9,54]] },
  '06_catch': { index: 6, center: 25, neckY: 41, waistY: 48, skirt: [[12,47],[37,49],[45,57],[41,61],[8,61],[4,58]] },
  '07_fallen': { index: 7, center: 31, neckY: 45, waistY: 49, skirt: [[18,49],[43,49],[54,57],[50,61],[11,61],[7,57]] },
};

const OUTFITS = [
  // Image 1: twelve summer outfits. Image 2 presents alternate versions of
  // the same twelve slots, so every unique reference is kept as a variant.
  o('su01_pink_daisy_short_set', 'PINK DAISY SHORT SET', 'summer_set', '#F15B8D', '#C83869', '#FFFFFF', 'daisy,shorts,double_pockets'),
  o('su02_yellow_heart_denim_set', 'YELLOW HEART DENIM SET', 'summer_set', '#FFD34D', '#DCA52E', '#4E91D8', 'heart,shorts,double_pockets'),
  o('su03_mint_bow_white_bloomers', 'MINT BOW WHITE BLOOMERS', 'summer_set', '#74DDBB', '#43B593', '#FFFFFF', 'chest_bow,bloomers'),
  o('su04_lavender_daisy_sundress', 'LAVENDER DAISY SUNDRESS', 'summer_dress', '#CAA4EA', '#9D73C5', '#FFFFFF', 'daisies,ruffle_hem'),
  o('su05_orange_citrus_short_set', 'ORANGE CITRUS SHORT SET', 'summer_set', '#FF9E25', '#D77512', '#FFD24A', 'citrus,shorts,double_pockets'),
  o('su06_strawberry_pink_bloomers', 'STRAWBERRY PINK BLOOMERS', 'summer_set', '#F45F87', '#C93F68', '#FFFFFF', 'strawberry,bloomers'),
  o('su07_blue_stripe_denim_set', 'BLUE STRIPE DENIM SET', 'summer_set', '#76AEEA', '#397BC2', '#FFFFFF', 'stripes,shorts,double_pockets'),
  o('su08_coral_bow_bloomers', 'CORAL BOW BLOOMERS', 'summer_set', '#FF766C', '#D54E4B', '#FFB19E', 'chest_bow,bloomers'),
  o('su09_yellow_bow_sundress', 'YELLOW BOW SUNDRESS', 'summer_dress', '#FFD44F', '#D7A92D', '#B64B9B', 'chest_bow,ruffle_hem'),
  o('su10_mint_star_purple_shorts', 'MINT STAR PURPLE SHORT SET', 'summer_set', '#74DDC1', '#42B59C', '#A778DA', 'star,shorts,double_pockets'),
  o('su11_pink_flower_sundress', 'PINK FLOWER SUNDRESS', 'summer_dress', '#F36D9D', '#C84879', '#FFFFFF', 'flowers,ruffle_hem'),
  o('su12_lime_daisy_bloomers', 'LIME DAISY BLOOMERS', 'summer_set', '#A7D83F', '#78A923', '#FFFFFF', 'daisy,bloomers'),
  o('sv01_white_heart_pink_shorts', 'WHITE HEART PINK SHORT SET', 'summer_set', '#FAFAF4', '#DADAD4', '#F46291', 'heart,shorts,double_pockets'),
  o('sv02_yellow_daisy_blue_shorts', 'YELLOW DAISY BLUE SHORT SET', 'summer_set', '#FFD04B', '#D4A52A', '#51A5E8', 'daisy,shorts,double_pockets'),
  o('sv03_pink_stripe_mint_shorts', 'PINK STRIPE MINT SHORT SET', 'summer_set', '#F27AA0', '#CC4E79', '#56CDB7', 'stripes,shorts,drawstring'),
  o('sv04_lavender_bow_bloomers', 'LAVENDER BOW BLOOMERS', 'summer_set', '#B888DF', '#8B5FBA', '#D7B2F0', 'chest_bow,bloomers'),
  o('sv05_cherry_red_short_set', 'CHERRY RED SHORT SET', 'summer_set', '#F9F9F4', '#D6D6D2', '#F2534B', 'cherries,shorts,polka,double_pockets'),
  o('sv06_mint_ruffle_yellow_shorts', 'MINT RUFFLE YELLOW SHORT SET', 'summer_set', '#83E0C4', '#51BA9D', '#FFD353', 'ruffle_collar,shorts,double_pockets'),
  o('sv07_yellow_bow_sundress', 'YELLOW BOW RUFFLE SUNDRESS', 'summer_dress', '#FFD84E', '#DBA92A', '#ED6A99', 'chest_bow,ruffle_hem'),
  o('sv08_coral_daisy_sundress', 'CORAL DAISY SUNDRESS', 'summer_dress', '#FF756B', '#D54C49', '#FFFFFF', 'daisies,ruffle_hem'),
  o('sv09_blue_lace_pocket_sundress', 'BLUE LACE POCKET SUNDRESS', 'summer_dress', '#72B8EE', '#498CC8', '#FFFFFF', 'lace_collar,flower_pocket,ruffle_hem'),
  o('sv10_lavender_bow_sundress', 'LAVENDER BOW SUNDRESS', 'summer_dress', '#BE93E4', '#9267BB', '#6E3EA0', 'chest_bow,ruffle_hem'),
  o('sv11_teal_stripe_sundress', 'TEAL STRIPE SUNDRESS', 'summer_dress', '#53C6C5', '#2A9699', '#FFFFFF', 'stripes,ruffle_hem'),
  o('sv12_pink_polka_sundress', 'PINK POLKA SUNDRESS', 'summer_dress', '#F4689A', '#CA4776', '#FFFFFF', 'polka,ruffle_hem'),

  // Images 1 and 2: all twenty-four one-piece swimsuits. Similar designs
  // remain separate because their colors, trim, and motifs differ.
  o('sm01_pink_daisy_swimsuit', 'PINK DAISY SWIMSUIT', 'swimsuit', '#F15B96', '#C43C72', '#FFFFFF', 'daisy'),
  o('sm02_yellow_bow_polka_swimsuit', 'YELLOW BOW POLKA SWIMSUIT', 'swimsuit', '#FFD34A', '#D5A32B', '#FFFFFF', 'chest_bow,polka'),
  o('sm03_teal_tie_swimsuit', 'TEAL TIE SWIMSUIT', 'swimsuit', '#45C6B8', '#239489', '#FFFFFF', 'tie,ruffle_collar'),
  o('sm04_lavender_stripe_swimsuit', 'LAVENDER STRIPE SWIMSUIT', 'swimsuit', '#A778DA', '#7652AE', '#FFFFFF', 'stripes,ruffle_hip'),
  o('sm05_coral_heart_swimsuit', 'CORAL HEART SWIMSUIT', 'swimsuit', '#F06862', '#C53E42', '#FFFFFF', 'heart'),
  o('sm06_blue_polka_swimsuit', 'BLUE POLKA SWIMSUIT', 'swimsuit', '#5599E4', '#3170B7', '#FFFFFF', 'polka'),
  o('sm07_mint_bow_swimsuit', 'MINT BOW SWIMSUIT', 'swimsuit', '#8EDDBB', '#5BAB8B', '#FFFFFF', 'chest_bow,lace_collar'),
  o('sm08_orange_citrus_swimsuit', 'ORANGE CITRUS SWIMSUIT', 'swimsuit', '#FF9820', '#D36B08', '#FFFFFF', 'citrus'),
  o('sm09_pink_ruffle_swimsuit', 'PINK RUFFLE SWIMSUIT', 'swimsuit', '#F16C98', '#C14672', '#FFFFFF', 'ruffle_collar'),
  o('sm10_yellow_stripe_swimsuit', 'YELLOW STRIPE SWIMSUIT', 'swimsuit', '#FFD34C', '#D5A52C', '#FFFFFF', 'stripes,ruffle_collar'),
  o('sm11_lavender_bow_swimsuit', 'LAVENDER BOW SWIMSUIT', 'swimsuit', '#B385DA', '#825AAF', '#FFFFFF', 'chest_bow'),
  o('sm12_teal_ruffle_swimsuit', 'TEAL RUFFLE SWIMSUIT', 'swimsuit', '#43C3B7', '#238F88', '#FFFFFF', 'ruffle_collar'),
  o('sx01_pink_daisy_swimsuit', 'ROSE DAISY SWIMSUIT', 'swimsuit', '#F45B91', '#C63B6C', '#FFFFFF', 'daisy'),
  o('sx02_orange_polka_swimsuit', 'ORANGE POLKA SWIMSUIT', 'swimsuit', '#FF8D20', '#D45E08', '#FFFFFF', 'polka'),
  o('sx03_yellow_bow_swimsuit', 'YELLOW BOW SWIMSUIT', 'swimsuit', '#FFD349', '#D4A028', '#EF4F8A', 'chest_bow'),
  o('sx04_teal_heart_swimsuit', 'TEAL HEART SWIMSUIT', 'swimsuit', '#42C1BA', '#228E8A', '#FFFFFF', 'heart'),
  o('sx05_lavender_stripe_swimsuit', 'LAVENDER WHITE STRIPE SWIMSUIT', 'swimsuit', '#A879D6', '#7650A9', '#FFFFFF', 'stripes,ruffle_hip'),
  o('sx06_strawberry_swimsuit', 'STRAWBERRY SWIMSUIT', 'swimsuit', '#EF5147', '#B92F31', '#73A83B', 'strawberry'),
  o('sx07_mint_star_swimsuit', 'MINT STAR SWIMSUIT', 'swimsuit', '#72D5BC', '#43A48D', '#FFE05B', 'star'),
  o('sx08_blue_sailboat_swimsuit', 'BLUE SAILBOAT SWIMSUIT', 'swimsuit', '#4F98DD', '#2F6EAB', '#FFFFFF', 'sailboat'),
  o('sx09_pink_lace_swimsuit', 'PINK LACE SWIMSUIT', 'swimsuit', '#F16B98', '#C34371', '#FFFFFF', 'lace_collar'),
  o('sx10_yellow_sailor_stripe_swimsuit', 'YELLOW SAILOR STRIPE SWIMSUIT', 'swimsuit', '#FFD34A', '#D3A027', '#FFFFFF', 'stripes'),
  o('sx11_blue_shell_swimsuit', 'BLUE SHELL SWIMSUIT', 'swimsuit', '#68ADE8', '#3C7DB8', '#FFFFFF', 'shell'),
  o('sx12_lavender_rainbow_swimsuit', 'LAVENDER RAINBOW SWIMSUIT', 'swimsuit', '#B48ADB', '#825FB0', '#FFFFFF', 'rainbow'),

  // Image 3: spring dresses and coat/cardigan looks.
  o('sp01_yellow_tulip_dress', 'YELLOW TULIP SPRING DRESS', 'spring_dress', '#FFD96A', '#D7A73C', '#F06C93', 'peter_pan,tulips,long_sleeve'),
  o('sp02_mint_cardigan_pink_pants', 'MINT CARDIGAN PINK PANTS', 'spring_set', '#A8D9BA', '#73AA89', '#F18DA7', 'cardigan,double_pockets,pants,long_sleeve'),
  o('sp03_lavender_daisy_dress', 'LAVENDER DAISY SPRING DRESS', 'spring_dress', '#C8A3E9', '#9B75C2', '#FFFFFF', 'peter_pan,daisies,long_sleeve'),
  o('sp04_coral_flower_coat_dress', 'CORAL FLOWER COAT DRESS', 'spring_coat_dress', '#F28F78', '#C86656', '#FFFFFF', 'peter_pan,buttons,double_pockets,flower_pockets,long_sleeve'),
  o('sp05_blue_cardigan_flower_dress', 'BLUE CARDIGAN FLOWER DRESS', 'spring_coat_dress', '#8FC3EC', '#5E91C2', '#FFFFFF', 'cardigan,buttons,double_pockets,flowers,long_sleeve'),
  o('sp06_pink_flower_bow_dress', 'PINK FLOWER BOW DRESS', 'spring_dress', '#F4A6BB', '#CB708C', '#F25D8E', 'peter_pan,chest_bow,tulips,long_sleeve'),
  o('sp07_yellow_coat_blue_dress', 'YELLOW COAT BLUE DRESS', 'spring_coat_dress', '#F3C85C', '#C69A33', '#85B6E8', 'peter_pan,buttons,double_pockets,flowers,long_sleeve'),
  o('sp08_mint_flower_dress', 'MINT FLOWER SPRING DRESS', 'spring_dress', '#A8D8B7', '#78AC8B', '#FFFFFF', 'peter_pan,flowers,long_sleeve'),
  o('sp09_cream_tulip_coat_dress', 'CREAM TULIP COAT DRESS', 'spring_coat_dress', '#F2E1C3', '#C9AE82', '#F17E9B', 'peter_pan,buttons,double_pockets,flower_pockets,long_sleeve'),
  o('sp10_lilac_cardigan_blue_pants', 'LILAC CARDIGAN BLUE PANTS', 'spring_set', '#B79ADD', '#886CAD', '#6C9ED2', 'cardigan,double_pockets,pants,long_sleeve'),
  o('sp11_blue_daisy_dress', 'BLUE DAISY SPRING DRESS', 'spring_dress', '#8BC0EB', '#5D8FBD', '#FFFFFF', 'peter_pan,daisies,long_sleeve'),
  o('sp12_pink_heart_coat_dress', 'PINK HEART COAT DRESS', 'spring_coat_dress', '#F082A6', '#C14E78', '#FFFFFF', 'peter_pan,buttons,double_pockets,heart_pockets,long_sleeve'),

  // Image 5: sleepwear.
  o('sl01_lavender_star_pajamas', 'LAVENDER STAR PAJAMAS', 'pajama_set', '#B18CE2', '#8362B7', '#FFFFFF', 'peter_pan,buttons,stars,pants,long_sleeve'),
  o('sl02_pink_heart_nightgown', 'PINK HEART NIGHTGOWN', 'nightgown', '#F49AB6', '#C86889', '#FFFFFF', 'peter_pan,tie,hearts,long_sleeve,ruffle_hem'),
  o('sl03_blue_cloud_moon_footie', 'BLUE CLOUD MOON FOOTIE', 'footie', '#8DBAE9', '#5C8FC3', '#FFF0A0', 'buttons,clouds,moons,long_sleeve'),
  o('sl04_peach_stripe_pajamas', 'PEACH STRIPE PAJAMAS', 'pajama_set', '#F1A27F', '#C67559', '#FFFFFF', 'peter_pan,buttons,stripes,pants,long_sleeve'),
  o('sl05_mint_bunny_nightgown', 'MINT BUNNY NIGHTGOWN', 'nightgown', '#A7DDC7', '#73AA94', '#FFFFFF', 'peter_pan,tie,bunnies,long_sleeve,ruffle_hem'),
  o('sl06_cream_bear_footie', 'CREAM BEAR FOOTIE', 'footie', '#FFE4A8', '#D6B577', '#9E6741', 'buttons,bears,stars,long_sleeve'),
  o('sl07_purple_moon_pajamas', 'PURPLE MOON PAJAMAS', 'pajama_set', '#AE87DE', '#8061B3', '#FFF3A5', 'peter_pan,stars,moons,pants,long_sleeve'),
  o('sl08_pink_heart_footie', 'PINK HEART FOOTIE', 'footie', '#F58FB2', '#C85F84', '#FFFFFF', 'buttons,hearts,long_sleeve'),
  o('sl09_blue_stripe_pajamas', 'BLUE STRIPE PAJAMAS', 'pajama_set', '#9BC7EF', '#6597C9', '#FFFFFF', 'peter_pan,buttons,stripes,pants,long_sleeve'),
  o('sl10_pink_star_nightgown', 'PINK STAR NIGHTGOWN', 'nightgown', '#F29AAF', '#C66B84', '#FFE46A', 'peter_pan,tie,stars,long_sleeve,ruffle_hem'),
  o('sl11_mint_sheep_footie', 'MINT SHEEP FOOTIE', 'footie', '#94D7BE', '#61A88F', '#FFFFFF', 'buttons,sheep,stars,long_sleeve'),
  o('sl12_cream_moon_nightgown', 'CREAM MOON NIGHTGOWN', 'nightgown', '#FFF0CB', '#D6C098', '#EE6D99', 'peter_pan,tie,stars,moons,long_sleeve,ruffle_hem'),

  // Images 6 and 9: unique winter reference items. The duplicated sheet is
  // used as visual confirmation, not added twice.
  o('wi01_pink_heart_fur_coat', 'PINK HEART FUR COAT', 'winter_coat', '#F06F98', '#C54D75', '#FFF2DE', 'hooded,fur,heart_buttons,double_pockets,heart_pockets,long_sleeve'),
  o('wi02_blue_snowflake_snowsuit', 'BLUE SNOWFLAKE SNOWSUIT', 'winter_snowsuit', '#86C7EE', '#4F94C5', '#FFF2DE', 'hooded,fur,zip,double_pockets,snowflake_pockets,long_sleeve,pants'),
  o('wi03_purple_toggle_fur_coat', 'PURPLE TOGGLE FUR COAT', 'winter_coat', '#A27AD4', '#744FA6', '#FFF2DE', 'hooded,fur,toggles,double_pockets,heart_pockets,long_sleeve'),
  o('wi04_green_daisy_fur_coat', 'GREEN DAISY FUR COAT', 'winter_coat', '#2F8054', '#185B39', '#FFF2DE', 'hooded,fur,zip,double_pockets,flower_pockets,long_sleeve'),
  o('wi05_navy_double_breasted_coat', 'NAVY DOUBLE BREASTED COAT', 'winter_coat', '#23558C', '#103664', '#F2C147', 'hooded,fur,buttons,double_pockets,long_sleeve'),
  o('wi06_cream_snowflake_sweater_set', 'CREAM SNOWFLAKE SWEATER SET', 'winter_set', '#F4E3C0', '#C9AD7A', '#F06D96', 'turtleneck,snowflake,pants,long_sleeve'),
  o('wi07_red_bear_snowsuit', 'RED BEAR SNOWSUIT', 'winter_snowsuit', '#E64639', '#B62B29', '#FFF2DE', 'hooded,bear_ears,fur,zip,double_pockets,heart_pockets,long_sleeve,pants'),
  o('wi08_pink_heart_sweater_set', 'PINK HEART SWEATER SET', 'winter_set', '#E96E9E', '#B94A77', '#FFFFFF', 'turtleneck,fair_isle,hearts,pants,long_sleeve'),
  o('wi09_lightblue_snowflake_coat', 'LIGHT BLUE SNOWFLAKE COAT', 'winter_coat', '#7BBCEA', '#4D8BBE', '#FFF2DE', 'hooded,fur,buttons,double_pockets,snowflake_pockets,long_sleeve'),
  o('wi10_purple_bow_pocket_coat', 'PURPLE BOW POCKET COAT', 'winter_coat', '#8E61C2', '#623B92', '#FFF2DE', 'hooded,fur,buttons,double_pockets,bow_pockets,long_sleeve'),
  o('wi11_teal_fairisle_sweater_set', 'TEAL FAIR ISLE SWEATER SET', 'winter_set', '#58C8C1', '#2A9693', '#FFFFFF', 'turtleneck,fair_isle,pants,long_sleeve'),
  o('wi12_cream_bear_heart_snowsuit', 'CREAM BEAR HEART SNOWSUIT', 'winter_snowsuit', '#F5E5C9', '#C8AD83', '#E96991', 'hooded,bear_ears,fur,zip,double_pockets,heart_pockets,long_sleeve,pants'),

  // Images 7 and 8: paired hood-down / hood-up raincoats for every base.
  o('rc01_yellow_button_raincoat', 'YELLOW BUTTON RAINCOAT', 'raincoat', '#FFD21E', '#D69E00', '#A77D00', 'hooded,buttons,double_pockets,long_sleeve', 'all'),
  o('rc02_pink_heart_raincoat', 'PINK HEART RAINCOAT', 'raincoat', '#F36EAC', '#C44280', '#9B245E', 'hooded,heart_buttons,double_pockets,heart_pockets,long_sleeve', 'all'),
  o('rc03_red_toggle_raincoat', 'RED TOGGLE RAINCOAT', 'raincoat', '#F14533', '#C32222', '#FFC63D', 'hooded,toggles,double_pockets,long_sleeve', 'all'),
  o('rc04_cyan_zip_raincoat', 'CYAN ZIP RAINCOAT', 'raincoat', '#45D4D8', '#159FA8', '#0B6D77', 'hooded,zip,double_pockets,heart_pockets,long_sleeve', 'all'),
  o('rc05_teal_button_raincoat', 'TEAL BUTTON RAINCOAT', 'raincoat', '#26BDB8', '#118985', '#FFFFFF', 'hooded,buttons,double_pockets,long_sleeve', 'all'),
  o('rc06_blue_button_raincoat', 'BLUE BUTTON RAINCOAT', 'raincoat', '#74B8F0', '#4286C3', '#FFFFFF', 'hooded,buttons,double_pockets,long_sleeve', 'all'),
  o('rc07_mint_daisy_raincoat', 'MINT DAISY RAINCOAT', 'raincoat', '#91E29D', '#5FB66C', '#FFFFFF', 'hooded,zip,double_pockets,flower_pockets,long_sleeve', 'all'),
  o('rc08_hot_pink_heart_raincoat', 'HOT PINK HEART RAINCOAT', 'raincoat', '#EF4A99', '#BD2870', '#FFFFFF', 'hooded,buttons,double_pockets,heart_pockets,long_sleeve', 'all'),
  o('rc09_orange_zip_raincoat', 'ORANGE ZIP RAINCOAT', 'raincoat', '#FF8C19', '#D45A00', '#FFFFFF', 'hooded,zip,double_pockets,long_sleeve', 'all'),
  o('rc10_lime_toggle_raincoat', 'LIME TOGGLE RAINCOAT', 'raincoat', '#A7E321', '#6EA90A', '#166D43', 'hooded,toggles,double_pockets,long_sleeve', 'all'),
  o('rc11_lavender_heart_raincoat', 'LAVENDER HEART RAINCOAT', 'raincoat', '#B484E1', '#8358B3', '#FFFFFF', 'hooded,buttons,double_pockets,heart_pockets,long_sleeve', 'all'),
  o('rc12_aqua_stripe_raincoat', 'AQUA STRIPE RAINCOAT', 'raincoat', '#54D5D8', '#229DA5', '#FFFFFF', 'hooded,buttons,double_pockets,stripe_hem,long_sleeve', 'all'),
];

function o(id, label, kind, base, shadow, accent, details, allowed = 'girl') {
  return { id, label, kind, base, shadow, accent, details: details.split(','), allowed };
}

function ensureDir(p) { fs.mkdirSync(p, { recursive: true }); }
function readPng(p) { return PNG.sync.read(fs.readFileSync(p)); }
function writePng(p, image) { ensureDir(path.dirname(p)); fs.writeFileSync(p, PNG.sync.write(image)); }
function blank(w = 64, h = 64, color = TRANSPARENT) {
  const out = new PNG({ width: w, height: h, colorType: 6, inputColorType: 6, inputHasAlpha: true });
  for (let i = 0; i < out.data.length; i += 4) {
    out.data[i] = color[0]; out.data[i+1] = color[1]; out.data[i+2] = color[2]; out.data[i+3] = color[3];
  }
  return out;
}
function clone(image) { return PNG.sync.read(PNG.sync.write(image)); }
function hex(value) { const v = value.replace('#', ''); return [parseInt(v.slice(0,2),16),parseInt(v.slice(2,4),16),parseInt(v.slice(4,6),16),255]; }
function get(image,x,y) { if (x<0||y<0||x>=image.width||y>=image.height) return TRANSPARENT; const i=(y*image.width+x)*4; return [image.data[i],image.data[i+1],image.data[i+2],image.data[i+3]]; }
function set(image,x,y,c) { if (x<0||y<0||x>=image.width||y>=image.height) return; const i=(y*image.width+x)*4; image.data[i]=c[0]; image.data[i+1]=c[1]; image.data[i+2]=c[2]; image.data[i+3]=c[3]; }
function opaque(image,x,y) { return get(image,x,y)[3] !== 0; }
function same(a,b) { return a[0]===b[0]&&a[1]===b[1]&&a[2]===b[2]&&a[3]===b[3]; }
function fillRect(image,x,y,w,h,c) { for(let yy=y;yy<y+h;yy+=1) for(let xx=x;xx<x+w;xx+=1) set(image,xx,yy,c); }
function line(image,x0,y0,x1,y1,c) { let x=x0,y=y0; const dx=Math.abs(x1-x0),sx=x0<x1?1:-1,dy=-Math.abs(y1-y0),sy=y0<y1?1:-1; let e=dx+dy; while(true){set(image,x,y,c);if(x===x1&&y===y1)break;const e2=2*e;if(e2>=dy){e+=dy;x+=sx;}if(e2<=dx){e+=dx;y+=sy;}} }
function inPoly(x,y,p){let inside=false;for(let i=0,j=p.length-1;i<p.length;j=i++){const [xi,yi]=p[i],[xj,yj]=p[j];if(((yi>y)!==(yj>y))&&(x<((xj-xi)*(y-yi))/((yj-yi)||1)+xi))inside=!inside;}return inside;}
function polygon(image,p,c){const minX=Math.floor(Math.min(...p.map(q=>q[0]))),maxX=Math.ceil(Math.max(...p.map(q=>q[0]))),minY=Math.floor(Math.min(...p.map(q=>q[1]))),maxY=Math.ceil(Math.max(...p.map(q=>q[1])));for(let y=minY;y<=maxY;y++)for(let x=minX;x<=maxX;x++)if(inPoly(x+.5,y+.5,p))set(image,x,y,c);for(let i=0;i<p.length;i++)line(image,p[i][0],p[i][1],p[(i+1)%p.length][0],p[(i+1)%p.length][1],c);}
function alphaOver(dst,src,ox=0,oy=0){for(let y=0;y<src.height;y++)for(let x=0;x<src.width;x++){const c=get(src,x,y);if(c[3]===0)continue;set(dst,x+ox,y+oy,c);}}
function recolor(source,base,shadow){const out=clone(source);for(let i=0;i<out.data.length;i+=4){const c=[out.data[i],out.data[i+1],out.data[i+2],out.data[i+3]];if(c[3]===0||same(c,BLACK))continue;const r=same(c,SHIRT_SHADOW)?shadow:base;out.data[i]=r[0];out.data[i+1]=r[1];out.data[i+2]=r[2];out.data[i+3]=255;}return out;}
function outline(image){const src=clone(image);for(let y=0;y<64;y++)for(let x=0;x<64;x++){if(!opaque(src,x,y))continue;if(!opaque(src,x-1,y)||!opaque(src,x+1,y)||!opaque(src,x,y-1)||!opaque(src,x,y+1))set(image,x,y,BLACK);}}
function iconHeart(image,x,y,c){set(image,x-1,y-1,c);set(image,x+1,y-1,c);line(image,x-2,y,x,y+2,c);line(image,x+2,y,x,y+2,c);set(image,x,y,c);}
function iconFlower(image,x,y,c=WHITE){set(image,x,y,c);set(image,x-1,y,c);set(image,x+1,y,c);set(image,x,y-1,c);set(image,x,y+1,c);set(image,x,y,[255,205,50,255]);}
function iconStar(image,x,y,c){set(image,x,y-2,c);set(image,x,y+2,c);set(image,x-2,y,c);set(image,x+2,y,c);set(image,x,y,c);set(image,x-1,y-1,c);set(image,x+1,y-1,c);}
function iconSnowflake(image,x,y,c){line(image,x-3,y,x+3,y,c);line(image,x,y-3,x,y+3,c);line(image,x-2,y-2,x+2,y+2,c);line(image,x-2,y+2,x+2,y-2,c);}
function iconBow(image,x,y,c){fillRect(image,x-3,y-1,2,3,c);fillRect(image,x+2,y-1,2,3,c);set(image,x,y,c);set(image,x+1,y,c);set(image,x,y+2,c);}
function iconSailboat(image,x,y,c){line(image,x,y-3,x,y+2,c);polygon(image,[[x-1,y-3],[x-1,y+1],[x-4,y+1]],c);polygon(image,[[x+1,y-2],[x+1,y+1],[x+4,y+1]],WHITE);line(image,x-4,y+3,x+4,y+3,hex('#E74C45'));}
function iconShell(image,x,y,c){line(image,x-4,y+2,x+4,y+2,c);line(image,x-3,y+1,x-2,y-2,c);line(image,x+3,y+1,x+2,y-2,c);line(image,x,y+1,x,y-3,c);set(image,x-1,y-2,c);set(image,x+1,y-2,c);}
function iconRainbow(image,x,y){for(let dx=-4;dx<=4;dx++){const h=Math.round(Math.sqrt(Math.max(0,16-dx*dx)));set(image,x+dx,y-h,hex('#F05B76'));set(image,x+dx,y-h+1,hex('#FFD34D'));}fillRect(image,x-5,y,3,2,WHITE);fillRect(image,x+3,y,3,2,WHITE);}
function pocket(image,x,y,base,icon=''){fillRect(image,x-3,y-2,7,5,BLACK);fillRect(image,x-2,y-1,5,3,base);set(image,x-2,y+2,TRANSPARENT);set(image,x+2,y+2,TRANSPARENT);if(icon==='heart')iconHeart(image,x,y,hex('#F0568A'));if(icon==='flower')iconFlower(image,x,y);if(icon==='snowflake')iconSnowflake(image,x,y,WHITE);if(icon==='bow')iconBow(image,x,y,WHITE);}
function bodyRemainder(body,shirt,diaper){const ok=new Array(4096).fill(false);for(let y=0;y<64;y++)for(let x=0;x<64;x++)ok[y*64+x]=opaque(body,x,y)&&!opaque(shirt,x,y)&&!opaque(diaper,x,y);const seen=new Array(4096).fill(false),parts=[];for(let s=0;s<4096;s++){if(!ok[s]||seen[s])continue;const q=[s],pts=[];seen[s]=true;while(q.length){const v=q.pop();pts.push(v);const x=v%64,y=Math.floor(v/64);for(const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){const nx=x+dx,ny=y+dy,n=ny*64+nx;if(nx<0||nx>=64||ny<0||ny>=64||seen[n]||!ok[n])continue;seen[n]=true;q.push(n);}}parts.push(pts);}return parts;}
function longSleeves(image,body,diaper,spec,base,shadow){if(spec.index>=6)return;const shirt=clone(image);for(const pts of bodyRemainder(body,shirt,diaper)){if(pts.length<12)continue;const xs=pts.map(v=>v%64),ys=pts.map(v=>Math.floor(v/64)),minY=Math.min(...ys),cx=(Math.min(...xs)+Math.max(...xs))/2;if(minY>spec.waistY+5||Math.abs(cx-spec.center)<5)continue;const setPts=new Set(pts),dist=new Map(),q=[];for(const v of pts){const x=v%64,y=Math.floor(v/64);if([[1,0],[-1,0],[0,1],[0,-1]].some(([dx,dy])=>opaque(shirt,x+dx,y+dy))){dist.set(v,1);q.push(v);}}for(let i=0;i<q.length;i++){const v=q[i],d=dist.get(v),x=v%64,y=Math.floor(v/64);for(const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){const n=(y+dy)*64+x+dx;if(!setPts.has(n)||dist.has(n))continue;dist.set(n,d+1);q.push(n);}}if(!dist.size)continue;const end=Math.max(2,Math.max(...dist.values())-2);for(const [v,d] of dist){if(d>end)continue;set(image,v%64,Math.floor(v/64),d>=end-1?shadow:base);}}}
function exposeLimbs(image,body,shirt,diaper,spec){if(spec.index<5)return;for(const pts of bodyRemainder(body,shirt,diaper)){if(pts.length<5)continue;for(const v of pts)set(image,v%64,Math.floor(v/64),TRANSPARENT);}}
function makeSleeveless(image,spec){if(spec.index>=6)return;const source=clone(image);for(let y=spec.neckY;y<=spec.waistY+2;y++)for(let x=0;x<64;x++){if(!opaque(source,x,y))continue;const t=Math.max(0,Math.min(1,(y-spec.neckY)/Math.max(1,spec.waistY-spec.neckY)));const half=Math.round(7+t*4);if(Math.abs(x-spec.center)>half)set(image,x,y,TRANSPARENT);}}
function skirtFor(spec,kind){let p=spec.skirt.map(q=>[...q]);if(kind==='swimsuit'){const c=spec.center;if(spec.index<=4){const b=Math.min(61,spec.waistY+15);return [[c-10,spec.waistY],[c+10,spec.waistY],[c+8,spec.waistY+7],[c+4,b-2],[c+2,b],[c-2,b],[c-4,b-2],[c-8,spec.waistY+7]];}return p.map(([x,y],i)=>i<2?[x,y]:[Math.round(c+(x-c)*.45),Math.max(spec.waistY+8,y-3)]);}if(['summer_set','spring_set','pajama_set','footie','winter_set','winter_snowsuit'].includes(kind)){const c=spec.center;p=p.map(([x,y],i)=>i<2?[x,y]:[x+(x<c?6:-6),Math.max(spec.waistY+9,y-5)]);}if(['winter_coat','raincoat','spring_coat_dress'].includes(kind)){const c=spec.center;p=p.map(([x,y],i)=>i<2?[x,y]:[x+(x<c?3:-3),Math.max(spec.waistY+12,y-1)]);}return p;}
function addHemShadow(image,p,shadow){for(let x=Math.min(...p.map(q=>q[0]));x<=Math.max(...p.map(q=>q[0]));x++){const ys=[];for(let y=0;y<64;y++)if(opaque(image,x,y))ys.push(y);if(ys.length<3)continue;const b=Math.max(...ys);for(const y of [b-2,b-1]){const c=get(image,x,y);if(c[3]&& !same(c,BLACK))set(image,x,y,shadow);}}}
function drawCollar(image,spec,c,type='peter'){if(spec.index>5)return;const x=spec.center,y=spec.neckY+1;if(type==='turtle'){line(image,x-5,y,x+5,y,c);line(image,x-5,y+1,x+5,y+1,c);return;}line(image,x-5,y,x-2,y+3,c);line(image,x+5,y,x+2,y+3,c);set(image,x-4,y+1,c);set(image,x+4,y+1,c);}
function drawBands(image,spec,c,period=6){const src=clone(image);for(let y=spec.neckY;y<64;y++)for(let x=0;x<64;x++){if(!opaque(src,x,y)||same(get(src,x,y),BLACK))continue;if((((y-spec.neckY)+Math.round((x-spec.center)*(spec.index>=3?.15:0)))%period+period)%period<2)set(image,x,y,c);}}
function drawDots(image,spec,c){for(let y=spec.neckY+5;y<61;y+=7)for(let x=10+(((y-spec.neckY)/7)%2?3:0);x<55;x+=7)if(opaque(image,x,y)&&!same(get(image,x,y),BLACK))set(image,x,y,c);}
function drawDetails(image,spec,d,view){const base=hex(d.base),shadow=hex(d.shadow),accent=hex(d.accent),x=spec.center;const has=t=>d.details.includes(t);if(has('peter_pan')||has('cardigan')||has('lace_collar'))drawCollar(image,spec,WHITE);if(has('turtleneck'))drawCollar(image,spec,shadow,'turtle');if(has('stripes'))drawBands(image,spec,WHITE);if(has('polka'))drawDots(image,spec,WHITE);if(has('fair_isle')&&spec.index<=5){drawBands(image,spec,WHITE,8);}if((has('daisies')||has('flowers'))&&spec.index<=5){for(const [dx,dy] of [[-5,8],[4,11],[0,18]])if(opaque(image,x+dx,spec.neckY+dy))iconFlower(image,x+dx,spec.neckY+dy);}if(has('hearts')&&spec.index<=5){for(const [dx,dy] of [[-5,8],[4,11],[0,18]])if(opaque(image,x+dx,spec.neckY+dy))iconHeart(image,x+dx,spec.neckY+dy,accent);}if(has('stars')&&spec.index<=5){for(const [dx,dy] of [[-5,8],[4,12],[0,19]])if(opaque(image,x+dx,spec.neckY+dy))iconStar(image,x+dx,spec.neckY+dy,accent);}if(has('moons')&&spec.index<=5){set(image,x+5,spec.neckY+8,accent);set(image,x+6,spec.neckY+8,accent);set(image,x+6,spec.neckY+7,TRANSPARENT);}if(has('snowflake')&&view==='front'&&spec.index<=5)iconSnowflake(image,x,spec.neckY+8,accent);if(has('daisy')&&view==='front'&&spec.index<=5)iconFlower(image,x,spec.neckY+7);if(has('heart')&&view==='front'&&spec.index<=5)iconHeart(image,x,spec.neckY+7,accent);if(has('star')&&view==='front'&&spec.index<=5)iconStar(image,x,spec.neckY+7,accent);if(has('sailboat')&&view==='front'&&spec.index<=5)iconSailboat(image,x,spec.neckY+8,accent);if(has('shell')&&view==='front'&&spec.index<=5)iconShell(image,x,spec.neckY+8,accent);if(has('rainbow')&&view==='front'&&spec.index<=5)iconRainbow(image,x,spec.neckY+9);if((has('chest_bow')||has('tie'))&&view==='front'&&spec.index<=5)iconBow(image,x,spec.neckY+7,accent);if(has('citrus')&&view==='front'&&spec.index<=5){iconFlower(image,x,spec.neckY+7,WHITE);}if(has('strawberry')&&view==='front'&&spec.index<=5){iconHeart(image,x,spec.neckY+7,hex('#E94354'));set(image,x,spec.neckY+4,hex('#5EA342'));}if(has('cherries')&&view==='front'&&spec.index<=5){set(image,x-1,spec.neckY+7,hex('#D93642'));set(image,x+2,spec.neckY+7,hex('#D93642'));line(image,x,spec.neckY+6,x+1,spec.neckY+4,hex('#4C9B46'));}if(has('bunnies')&&spec.index<=5){iconHeart(image,x,spec.neckY+10,WHITE);}if(has('bears')&&spec.index<=5){fillRect(image,x-2,spec.neckY+7,5,4,hex('#A86D45'));}if(has('sheep')&&spec.index<=5){fillRect(image,x-2,spec.neckY+7,5,3,WHITE);set(image,x,spec.neckY+9,hex('#66584C'));}
  if(view==='front'&&spec.index<=5){if(has('buttons')||has('heart_buttons'))for(const yy of [spec.neckY+6,spec.neckY+10,spec.neckY+14]){if(has('heart_buttons'))iconHeart(image,x,yy,accent);else set(image,x,yy,accent);}if(has('zip'))line(image,x,spec.neckY+4,x,Math.min(57,spec.waistY+15),accent);if(has('toggles'))for(const yy of [spec.neckY+7,spec.neckY+12,spec.neckY+17])line(image,x-2,yy,x+2,yy,accent);if(has('double_pockets')){const py=Math.min(56,spec.waistY+10);const icon=has('heart_pockets')?'heart':has('flower_pockets')?'flower':has('snowflake_pockets')?'snowflake':has('bow_pockets')?'bow':'';pocket(image,x-7,py,base,icon);pocket(image,x+7,py,base,icon);}if(has('flower_pocket'))pocket(image,x+5,Math.min(56,spec.waistY+9),base,'flower');}
  if(has('ruffle_hem')||has('stripe_hem')){const y=Math.min(60,Math.max(...skirtFor(spec,d.kind).map(q=>q[1]))-2);for(let xx=6;xx<57;xx++)if(opaque(image,xx,y)&&!same(get(image,xx,y),BLACK))set(image,xx,y,accent);}if(has('ruffle_hip')){const y=spec.waistY+5;for(let xx=Math.max(0,x-10);xx<=Math.min(63,x+10);xx++)if(opaque(image,xx,y)&&!same(get(image,xx,y),BLACK))set(image,xx,y,accent);}
}
function buildLayer(d,view,pose){const spec=POSE_SPECS[pose],base=hex(d.base),shadow=hex(d.shadow),body=readPng(path.join(BODY_ROOT,`${pose}.png`)),diaper=readPng(path.join(DIAPER_ROOT,view,`${pose}.png`)),shirt=readPng(path.join(SHIRT_ROOT,view,`${pose}.png`));const top=recolor(shirt,base,shadow);if(d.kind==='swimsuit')makeSleeveless(top,spec);if(d.details.includes('long_sleeve'))longSleeves(top,body,diaper,spec,base,shadow);const p=skirtFor(spec,d.kind);polygon(top,p,base);addHemShadow(top,p,shadow);drawDetails(top,spec,d,view);exposeLimbs(top,body,shirt,diaper,spec);outline(top);return top;}
function frameResource(d,view){const lines=['[gd_resource type="SpriteFrames" load_steps=9 format=3]',''];POSES.forEach((pose,i)=>lines.push(`[ext_resource type="Texture2D" path="res://assets/clothing/seasonal/${d.id}/${view}/${pose}.png" id="${i+1}_${view}_${pose}"]`));lines.push('','[resource]','animations = [{','"frames": [{');for(let i=3;i<=7;i++){if(i>3)lines.push('}, {');lines.push('"duration": 1.0,',`"texture": ExtResource("${i+1}_${view}_${POSES[i]}")`);}lines.push('}],','"loop": false,','"name": &"fall",','"speed": 7.0','}, {','"frames": [{','"duration": 1.0,',`"texture": ExtResource("2_${view}_01_walk_center")`,'}],','"loop": true,','"name": &"idle",','"speed": 1.0','}, {','"frames": [{');[0,1,2,1].forEach((pi,i)=>{if(i)lines.push('}, {');lines.push('"duration": 1.0,',`"texture": ExtResource("${pi+1}_${view}_${POSES[pi]}")`);});lines.push('}],','"loop": true,','"name": &"walk",','"speed": 6.0','}]','');return lines.join('\n');}

// Hoods are a dedicated rear shell. The shell stays behind the modular head;
// hood_up narrows the visible head to the face opening instead of painting a
// detached blue ring across the face.
function hoodShape(d,state,view,stage=state==='up'?3:0){
  const image=blank(),base=hex(d.base),shadow=hex(d.shadow);
  const trim=d.details.includes('fur')?hex(d.accent):shadow,cx=32;
  if(view==='back'){
    // Rear hoods are viewed from outside: no face opening, no front trim
    // ring. The lowered hood is a filled folded flap on the upper back; the
    // raised hood is one filled coat-color shell over the entire rear head.
    const rearSpecs=[
      [[18,27],[21,25],[26,27],[32,29],[38,27],[43,25],[46,27],[47,31],[44,36],[38,37],[32,35],[26,37],[20,36],[17,31]],
      [[18,34],[16,30],[17,24],[20,20],[23,21],[25,27],[32,30],[39,27],[41,21],[44,20],[47,24],[48,30],[46,34],[40,36],[32,33],[24,36]],
      [[20,34],[16,31],[14,25],[14,18],[17,12],[22,7],[27,4],[32,3],[37,4],[42,7],[47,12],[50,18],[50,25],[48,31],[44,34],[38,36],[32,34],[26,36]],
      [[20,35],[16,32],[14,27],[14,17],[17,10],[22,5],[27,1],[32,0],[37,1],[42,5],[47,10],[50,17],[50,27],[48,32],[44,35],[38,37],[32,35],[26,37]],
    ];
    polygon(image,rearSpecs[stage],base);
    if(stage===0){
      line(image,20,29,26,33,shadow);line(image,26,33,32,34,shadow);
      line(image,32,34,38,33,shadow);line(image,38,33,44,29,shadow);
      line(image,21,35,27,36,trim);line(image,37,36,43,35,trim);
    }else if(stage===1){
      line(image,18,26,22,22,shadow);line(image,46,26,42,22,shadow);
      line(image,24,33,32,31,shadow);line(image,32,31,40,33,shadow);
    }else{
      line(image,22,10,27,7,shadow);line(image,27,7,32,6,shadow);
      line(image,32,6,37,7,shadow);line(image,37,7,42,10,shadow);
      line(image,16,27,20,32,shadow);line(image,48,27,44,32,shadow);
    }
    if(d.details.includes('bear_ears')&&stage>=2){
      fillRect(image,16,4,6,6,base);fillRect(image,42,4,6,6,base);
      fillRect(image,18,6,2,2,trim);fillRect(image,44,6,2,2,trim);
    }
    // Both rear collar hinges remain physically connected in every frame.
    line(image,20,35,22,35,base);line(image,42,35,44,35,base);
    if(stage===3)line(image,27,0,37,0,base);
    outline(image);return image;
  }
  // Every frame shares the same two collar anchors (20,35) and (44,35).
  // The hood rises as one connected back-and-side fabric shell. At hood_up,
  // the shell hides the entire hairstyle and leaves only a tight face hole.
  const outerSpecs=[
    [[20,28],[17,30],[16,34],[20,36],[26,34],[32,31],[38,34],[44,36],[48,34],[47,30],[44,28]],
    null,
    [[20,35],[17,33],[15,28],[15,20],[17,13],[21,8],[27,4],[32,3],[37,4],[43,8],[47,13],[49,20],[49,28],[47,33],[44,35],[38,32],[32,29],[26,32]],
    [[20,35],[17,33],[15,28],[15,17],[17,10],[21,5],[27,1],[32,0],[37,1],[43,5],[47,10],[49,17],[49,28],[47,33],[44,35],[38,32],[32,29],[26,32]],
  ];
  if(stage===1){
    // Side fabric rises from the fixed collar while the center remains a
    // connected back panel behind the hair. No part floats independently.
    const left=[[20,35],[17,33],[17,28],[19,23],[22,20],[24,22],[25,27],[24,32]];
    const right=left.map(([x,y])=>[64-x,y]).reverse();
    polygon(image,left,base);polygon(image,right,base);
    polygon(image,[[20,34],[26,31],[32,30],[38,31],[44,34],[42,36],[36,33],[32,32],[28,33],[22,36]],base);
    line(image,22,20,24,22,trim);line(image,24,22,25,27,trim);line(image,25,27,24,32,trim);
    line(image,42,20,40,22,trim);line(image,40,22,39,27,trim);line(image,39,27,40,32,trim);
    line(image,24,31,32,30,trim);line(image,32,30,40,31,trim);
    line(image,18,29,20,34,shadow);line(image,46,29,44,34,shadow);
    outline(image);return image;
  }
  const outer=JSON.parse(JSON.stringify(outerSpecs[stage]));
  polygon(image,outer,base);
  if(stage>=2){
    line(image,15,20,15,27,shadow);line(image,49,20,49,27,shadow);
    line(image,17,30,20,34,shadow);line(image,47,30,44,34,shadow);
  }
  if(stage===0){
    line(image,18,31,25,35,trim);line(image,46,31,39,35,trim);
    line(image,25,35,31,33,trim);line(image,33,33,39,35,trim);
    for(let y=28;y<=33;y++)for(let x=24;x<=40;x++)if(y<31+Math.abs(x-cx)*.22)set(image,x,y,TRANSPARENT);
    line(image,16,32,20,35,shadow);line(image,48,32,44,35,shadow);
  }else if(view==='front'&&stage>=2){
    // This remains a solid rear hood panel. The head/face is composited in
    // front of it, so the hood has real back fabric and never becomes a
    // floating hollow ring. A narrow seam marks the fabric opening.
    const seam=stage===2
      ? [[21,29],[18,25],[18,18],[20,12],[24,8],[28,5],[32,4],[36,5],[40,8],[44,12],[46,18],[46,25],[43,29]]
      : [[21,31],[18,27],[17,18],[19,11],[23,6],[27,3],[32,2],[37,3],[41,6],[45,11],[47,18],[47,27],[43,31]];
    for(let i=0;i<seam.length-1;i++)line(image,seam[i][0],seam[i][1],seam[i+1][0],seam[i+1][1],trim);
  }
  if(d.details.includes('bear_ears')&&stage>=2){fillRect(image,17,5,5,5,base);fillRect(image,42,5,5,5,base);fillRect(image,19,6,2,2,trim);fillRect(image,43,6,2,2,trim);}
  if(stage===3){
    // Keep the crown fabric filled all the way to the 43x64 canvas edge.
    // The adjacent y=1 outline is still the thick black top contour.
    line(image,27,0,37,0,base);
  }
  outline(image);return image;
}
function hoodFramesResource(d,view){const dir=`res://assets/clothing/seasonal/${d.id}/hood`;const lines=['[gd_resource type="SpriteFrames" load_steps=5 format=3]',''];for(let i=0;i<4;i++)lines.push(`[ext_resource type="Texture2D" path="${dir}/${view}_stage_${i}.png" id="${i+1}_${view}_stage_${i}"]`);lines.push('','[resource]','animations = [{','"frames": [{');for(let i=3;i>=0;i--){if(i<3)lines.push('}, {');lines.push('"duration": 1.0,',`"texture": ExtResource("${i+1}_${view}_stage_${i}")`);}lines.push('}],','"loop": false,','"name": &"hood_down",','"speed": 8.0','}, {','"frames": [{');for(let i=0;i<4;i++){if(i)lines.push('}, {');lines.push('"duration": 1.0,',`"texture": ExtResource("${i+1}_${view}_stage_${i}")`);}lines.push('}],','"loop": false,','"name": &"hood_up",','"speed": 8.0','}]','');return lines.join('\n');}
function tintedBody(pose='01_walk_center'){const body=clone(readPng(path.join(BODY_ROOT,`${pose}.png`))),tone=hex('#B87145');for(let i=0;i<body.data.length;i+=4){if(!body.data[i+3])continue;body.data[i]=Math.round(body.data[i]*tone[0]/255);body.data[i+1]=Math.round(body.data[i+1]*tone[1]/255);body.data[i+2]=Math.round(body.data[i+2]*tone[2]/255);}return body;}
function blit(dst,src,ox,oy,scale=1){for(let y=0;y<src.height;y++)for(let x=0;x<src.width;x++){const c=get(src,x,y);if(!c[3])continue;for(let yy=0;yy<scale;yy++)for(let xx=0;xx<scale;xx++)set(dst,ox+x*scale+xx,oy+y*scale+yy,c);}}
function crop(source,x,y,w,h){const out=blank(w,h);for(let yy=0;yy<h;yy++)for(let xx=0;xx<w;xx++)set(out,xx,yy,get(source,x+xx,y+yy));return out;}
function tintSource(source,color,shader=false){const out=clone(source);for(let i=0;i<out.data.length;i+=4){if(!out.data[i+3])continue;const brightness=shader?(out.data[i]*.299+out.data[i+1]*.587+out.data[i+2]*.114)/255:null;out.data[i]=Math.round(shader?color[0]*brightness:out.data[i]*color[0]/255);out.data[i+1]=Math.round(shader?color[1]*brightness:out.data[i+1]*color[1]/255);out.data[i+2]=Math.round(shader?color[2]*brightness:out.data[i+2]*color[2]/255);}return out;}
function hoodBangOnly(source){const out=blank(source.width,source.height);for(let y=0;y<out.height;y++)for(let x=0;x<out.width;x++){const u=x/Math.max(1,out.width-1),v=y/Math.max(1,out.height-1),halfWidth=Math.max(.12,Math.min(.225,.12+(v-.34)*.85));if(Math.abs(u-.5)>halfWidth)continue;const openingTop=.34+Math.abs(u-.5)*.08,fringeX=(u-.25)/.5,lockEdge=Math.abs(((fringeX*5)%1)-.5)*2,bangBottom=.49+(1-lockEdge)*.025;if(v<openingTop||v>bangBottom)continue;const sourceY=Math.max(0,Math.min(source.height-1,Math.round(y-5)));set(out,x,y,get(source,x,sourceY));}return out;}
function blendPixel(dst,x,y,c){if(!c[3])return;const d=get(dst,x,y),sa=c[3]/255,da=d[3]/255,oa=sa+da*(1-sa);if(oa<=0){set(dst,x,y,TRANSPARENT);return;}set(dst,x,y,[Math.round((c[0]*sa+d[0]*da*(1-sa))/oa),Math.round((c[1]*sa+d[1]*da*(1-sa))/oa),Math.round((c[2]*sa+d[2]*da*(1-sa))/oa),Math.round(oa*255)]);}
function blitCenteredScaled(dst,src,cx,cy,sx,sy){const dw=Math.max(1,Math.round(src.width*sx)),dh=Math.max(1,Math.round(src.height*sy)),ox=Math.round(cx-dw/2),oy=Math.round(cy-dh/2);for(let y=0;y<dh;y++)for(let x=0;x<dw;x++){const c=get(src,Math.min(src.width-1,Math.floor(x*src.width/dw)),Math.min(src.height-1,Math.floor(y*src.height/dh)));blendPixel(dst,ox+x,oy+y,c);}}
function quantizeStrictProof(source,d){const palette=[BLACK,WHITE,hex('#D8D8D8'),hex('#004893'),hex('#001F58'),hex('#342528'),hex('#B87145'),hex('#78442A'),hex('#D9B45B'),hex('#8C6827'),hex(d.base),hex(d.shadow),hex(d.accent)];const out=clone(source);for(let y=0;y<out.height;y++)for(let x=0;x<out.width;x++){const c=get(out,x,y);if(c[3]<128){set(out,x,y,TRANSPARENT);continue;}let best=palette[0],bestDistance=Infinity;for(const candidate of palette){const distance=(c[0]-candidate[0])**2+(c[1]-candidate[1])**2+(c[2]-candidate[2])**2;if(distance<bestDistance){bestDistance=distance;best=candidate;}}set(out,x,y,best);}return out;}
function faceAndFeatures(image,skin,hoodUp=false,cx=32,cy=13.5){const head=tintSource(readPng(HUMAN_HEAD_PATH),skin);if(hoodUp){for(let y=0;y<head.height;y++)for(let x=0;x<head.width;x++){const u=x/Math.max(1,head.width-1),v=y/Math.max(1,head.height-1),dx=(u-.5)/.34,dy=(v-.53)/.36;if(v<.42||dx*dx+dy*dy>1)set(head,x,y,TRANSPARENT);}}blitCenteredScaled(image,head,cx,cy,.674419,.642857);const eyeSkin=crop(readPng(EYE_SKIN_ATLAS_PATH),0,0,16,8),eyeDetail=crop(readPng(EYE_DETAIL_ATLAS_PATH),0,0,16,8);blitCenteredScaled(image,tintSource(eyeSkin,skin),cx,cy+1.5,1.5,1.5);blitCenteredScaled(image,eyeDetail,cx,cy+1.5,1.5,1.5);blitCenteredScaled(image,readPng(MOUTH_DETAIL_PATH),cx,cy+10.5,1,1);}
function assembledFront(d,stage=null,showBackHair=true,showFrontHair=true,maskHead=false,showHoodBangs=false,frontHairPath=HUMAN_HAIR_FRONT_PATH){const image=tintedBody(),skin=hex('#B87145'),hair=hex('#D9B45B'),diaper=readPng(path.join(DIAPER_ROOT,'front','01_walk_center.png')),layer=readPng(path.join(ASSET_ROOT,d.id,'front','01_walk_center.png')),hood=stage!==null?readPng(path.join(ASSET_ROOT,d.id,'hood',`front_stage_${stage}.png`)):null,hooded=d.details.includes('hooded');if(showBackHair)blitCenteredScaled(image,tintSource(readPng(HUMAN_HAIR_BACK_PATH),hair,true),32,13.5,1.45,1);if(stage!==null)alphaOver(image,hood,0,-1);alphaOver(image,diaper);alphaOver(image,layer,0,hooded?1:0);faceAndFeatures(image,skin,maskHead);const frontHair=tintSource(readPng(frontHairPath),hair,true);if(showFrontHair)blitCenteredScaled(image,frontHair,32,13.5,1.45,1);else if(showHoodBangs)blitCenteredScaled(image,hoodBangOnly(frontHair),32,13.5,1.45,1);return image;}
function assembledBack(d,stage=0){const image=tintedBody(),hair=hex('#D9B45B'),diaper=readPng(path.join(DIAPER_ROOT,'back','01_walk_center.png')),layer=readPng(path.join(ASSET_ROOT,d.id,'back','01_walk_center.png')),hood=readPng(path.join(ASSET_ROOT,d.id,'hood',`back_stage_${stage}.png`));alphaOver(image,diaper);alphaOver(image,layer,0,d.details.includes('hooded')?1:0);if(stage<2)blitCenteredScaled(image,tintSource(readPng(HUMAN_HAIR_BACK_PATH),hair,true),32,13.5,1.45,1);alphaOver(image,hood);return image;}
function assembledFallenFront(d){const image=tintedBody('07_fallen'),skin=hex('#B87145'),hair=hex('#D9B45B'),cx=30.7,cy=39.3,diaper=readPng(path.join(DIAPER_ROOT,'front','07_fallen.png')),layer=readPng(path.join(ASSET_ROOT,d.id,'front','07_fallen.png')),hood=readPng(path.join(ASSET_ROOT,d.id,'hood','front_stage_0.png'));blitCenteredScaled(image,tintSource(readPng(HUMAN_HAIR_BACK_PATH),hair,true),cx,cy,1.45,1);alphaOver(image,hood,-2,25);alphaOver(image,diaper);alphaOver(image,layer,0,1);faceAndFeatures(image,skin,false,cx,cy);blitCenteredScaled(image,tintSource(readPng(HUMAN_HAIR_FRONT_PATH),hair,true),cx,cy,1.45,1);return image;}
function makePreviews(hooded){ensureDir(PREVIEW_ROOT);const summary=blank(960,Math.ceil(OUTFITS.length/6)*130,hex('#07111F'));OUTFITS.forEach((d,i)=>{const cellX=(i%6)*160,cellY=Math.floor(i/6)*130,body=assembledFront(d,d.details.includes('hooded')?0:null,true);blit(summary,body,cellX+16,cellY+4,2);fillRect(summary,cellX,cellY,160,1,hex('#17D4E4'));fillRect(summary,cellX,cellY,1,130,hex('#17D4E4'));});writePng(path.join(PREVIEW_ROOT,'all_new_outfits_actual_game_layers.png'),summary);
  const proof=blank(640,hooded.length*150,hex('#07111F'));hooded.forEach((d,row)=>{for(let stage=0;stage<4;stage++){const showHair=stage<2,showBangs=stage>=2,body=assembledFront(d,stage,showHair,showHair,stage>=2,showBangs);blit(proof,body,stage*150+11,row*150+8,2);}fillRect(proof,0,row*150,640,1,hex('#17D4E4'));});writePng(path.join(PREVIEW_ROOT,'all_hooded_items_four_states.png'),proof);
  const sample=hooded.find(d=>d.id==='wi02_blue_snowflake_snowsuit'),up=blank(172,64),down=blank(172,64);for(let frame=0;frame<4;frame++){const upShowHair=frame<2,upBody=quantizeStrictProof(assembledFront(sample,frame,upShowHair,upShowHair,frame>=2,frame>=2),sample),downStage=3-frame,downShowHair=frame>=2,downBody=quantizeStrictProof(assembledFront(sample,downStage,downShowHair,downShowHair,downStage>=2,downStage>=2),sample);for(let y=0;y<64;y++)for(let x=11;x<54;x++){set(up,frame*43+(x-11),y,get(upBody,x,y));set(down,frame*43+(x-11),y,get(downBody,x,y));}}writePng(path.join(PREVIEW_ROOT,'winter_hood_up_4x43x64_strip.png'),up);writePng(path.join(PREVIEW_ROOT,'winter_hood_down_4x43x64_strip.png'),down);
  const pink=hooded.find(d=>d.id==='rc02_pink_heart_raincoat'),pinkProof=blank(192,64);const pinkStates=[assembledFront(pink,0,true,true,false,false),assembledFront(pink,3,false,false,true,true),assembledFallenFront(pink)];pinkStates.forEach((body,slot)=>{const strict=quantizeStrictProof(body,pink);for(let y=0;y<64;y++)for(let x=0;x<64;x++)set(pinkProof,slot*64+x,y,get(strict,x,y));});writePng(path.join(PREVIEW_ROOT,'pink_raincoat_bangs_shoulders_fall_proof_3x64x64.png'),pinkProof);
  const fourHairTypes=blank(HOOD_HAIR_PROOF_PATHS.length*64,64),allHoodsAllHair=blank(HOOD_HAIR_PROOF_PATHS.length*64,hooded.length*64);HOOD_HAIR_PROOF_PATHS.forEach(([,frontHairPath],column)=>{const pinkBody=quantizeStrictProof(assembledFront(pink,3,false,false,true,true,frontHairPath),pink);for(let y=0;y<64;y++)for(let x=0;x<64;x++)set(fourHairTypes,column*64+x,y,get(pinkBody,x,y));hooded.forEach((d,row)=>{const body=quantizeStrictProof(assembledFront(d,3,false,false,true,true,frontHairPath),d);for(let y=0;y<64;y++)for(let x=0;x<64;x++)set(allHoodsAllHair,column*64+x,row*64+y,get(body,x,y));});});writePng(path.join(PREVIEW_ROOT,'hair_types_straight_wavy_curly_coily_hood_up_4x64x64.png'),fourHairTypes);writePng(path.join(PREVIEW_ROOT,'all_21_hoodies_straight_wavy_curly_coily_hood_up_proof.png'),allHoodsAllHair);}

for(const d of OUTFITS){for(const view of VIEWS){for(const pose of POSES)writePng(path.join(ASSET_ROOT,d.id,view,`${pose}.png`),buildLayer(d,view,pose));fs.writeFileSync(path.join(ASSET_ROOT,d.id,`${view}_frames.tres`),frameResource(d,view));}if(d.details.includes('hooded')){for(const view of VIEWS){for(let stage=0;stage<4;stage++)writePng(path.join(ASSET_ROOT,d.id,'hood',`${view}_stage_${stage}.png`),hoodShape(d,stage===3?'up':'down',view,stage));fs.writeFileSync(path.join(ASSET_ROOT,d.id,'hood',`${view}_hood_frames.tres`),hoodFramesResource(d,view));}}const bases=d.allowed==='all'?ALL_BASES:GIRL_BASES;for(const base of bases)for(const view of VIEWS)for(const pose of POSES){const src=path.join(ASSET_ROOT,d.id,view,`${pose}.png`),dst=path.join(EXPORT_ROOT,base,d.id,view,`${pose}.png`);ensureDir(path.dirname(dst));fs.copyFileSync(src,dst);}}
const manifest={poses:POSES,views:VIEWS,counts:{girl_only:OUTFITS.filter(d=>d.allowed==='girl').length,all_gender:OUTFITS.filter(d=>d.allowed==='all').length,hooded:OUTFITS.filter(d=>d.details.includes('hooded')).length},outfits:OUTFITS};ensureDir(ASSET_ROOT);fs.writeFileSync(path.join(ASSET_ROOT,'manifest.json'),JSON.stringify(manifest,null,2)+'\n');makePreviews(OUTFITS.filter(d=>d.details.includes('hooded')));
// Rear-view proof uses the live game order: body -> back coat -> rear hair
// when down -> rear hood over both. The raised state intentionally contains
// no head, face, eyes, mouth, or hair.
const rearSample=OUTFITS.find(d=>d.id==='rc04_cyan_zip_raincoat'),rearProof=blank(128,64);for(const [slot,stage] of [[0,0],[1,3]]){const body=quantizeStrictProof(assembledBack(rearSample,stage),rearSample);for(let y=0;y<64;y++)for(let x=0;x<64;x++)set(rearProof,slot*64+x,y,get(body,x,y));}writePng(path.join(PREVIEW_ROOT,'raincoat_back_hood_down_up_2x64x64.png'),rearProof);
console.log(JSON.stringify({status:'built',outfits:OUTFITS.length,girl_only:manifest.counts.girl_only,all_gender:manifest.counts.all_gender,hooded:manifest.counts.hooded,pose_layers:OUTFITS.length*2*8,hood_frames:manifest.counts.hooded*2*4},null,2));
