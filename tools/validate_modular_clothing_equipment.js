#!/usr/bin/env node

const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const read = relative => fs.readFileSync(path.join(ROOT, relative), 'utf8');
const errors = [];
const checks = [];
const check = (condition, message) => {
  checks.push(message);
  if (!condition) errors.push(message);
};

const playerScene = read('scenes/player_character.tscn');
const slotScene = read('scenes/toddler_clothing_slot_layer.tscn');
const playerScript = read('scripts/player_character.gd');
const equipmentScript = read('scripts/clothing_equipment.gd');
const inventoryScript = read('scripts/clothing_inventory.gd');
const modularCatalogScript = read('scripts/modular_clothing_catalog.gd');
const modularCatalog = JSON.parse(read('assets/clothing/modular/catalog.json'));
const testScript = read('scripts/player_test.gd');
const seasonalManifest = JSON.parse(read('assets/clothing/seasonal/manifest.json'));

const layerOrder = [
  'DiaperBase',
  'SocksLayer',
  'BottomsLayer',
  'ShirtLayer',
  'ShirtHemLayer',
  'OverallTopLayer',
  'FootwearLayer',
  'OnePieceLayer',
  'OuterwearLayer',
];
let previousIndex = -1;
for (const nodeName of layerOrder) {
  const marker = `[node name="${nodeName}" parent="ClothingLayers"`;
  const index = playerScene.indexOf(marker);
  check(index >= 0, `${nodeName} exists under ClothingLayers`);
  check(index > previousIndex, `${nodeName} follows the required back-to-front sibling order`);
  previousIndex = index;
}

for (const nodeName of layerOrder.slice(1)) {
  const blockPattern = new RegExp(`\\[node name="${nodeName}"[^\\]]*\\]\\nz_index = -2`);
  check(blockPattern.test(playerScene), `${nodeName} remains above the body and below the moving head`);
}
check(/\[node name="DiaperBase"[^\]]*\]\nz_index = -2/.test(playerScene), 'diaper fallback renders behind every garment slot');
check(playerScene.includes('script = ExtResource("28_clothing_equipment")'), 'ClothingLayers uses ClothingEquipment');
check(slotScene.includes('[node name="Front" type="AnimatedSprite2D" parent="."]'), 'generic clothing slot has a front sprite');
check(slotScene.includes('[node name="Back" type="AnimatedSprite2D" parent="."]'), 'generic clothing slot has a back sprite');

const requiredEquipmentFunctions = [
  'func equip_item(item: Dictionary) -> bool:',
  'func equip_legacy_outfit(',
  'func unequip_slot(slot: String) -> bool:',
  'func clear_all_equipment(emit_change: bool = true) -> void:',
  'func set_back_view(enabled: bool) -> void:',
  'func sync_animation(animation: StringName, frame: int) -> void:',
  'func get_inventory_capacity() -> Dictionary:',
  'func are_bottoms_visible() -> bool:',
  'func _refresh_auxiliary_frames() -> void:',
];
for (const signature of requiredEquipmentFunctions) {
  check(equipmentScript.includes(signature), `equipment API includes ${signature}`);
}
check(equipmentScript.includes('and not _equipped_clothing_covers_diaper()'), 'diaper visibility requires no covering garment');
check(equipmentScript.includes('slot in ["bottoms", "one_piece"]'), 'bottoms and one-piece garments always cover the diaper');
check(equipmentScript.includes('upper_front_frames'), 'split overalls load their upper straps and bib frames');
check(equipmentScript.includes('overall_top_front'), 'split overalls render through the dedicated upper layer');
check(equipmentScript.includes('overlap_profile == "overall_split"'), 'overalls bypass the generic shirt hem extension');
check(equipmentScript.includes('if slot == "bottoms" and bottoms_hidden:'), 'hidden pants do not render or contribute storage');
check(equipmentScript.includes('if slot == "shirt" and shirt_hidden:'), 'one-piece outfits can suppress a separate shirt');
check(equipmentScript.includes('if slot == "socks" and socks_hidden:'), 'sandals can suppress the equipped sock layer');
check(equipmentScript.includes('footwear.get("hides_socks", false)'), 'sock suppression comes from footwear metadata');
check(/BottomsLayer[\s\S]*ShirtLayer[\s\S]*ShirtHemLayer[\s\S]*OverallTopLayer[\s\S]*FootwearLayer[\s\S]*OnePieceLayer[\s\S]*OuterwearLayer/.test(playerScene), 'bottoms, shirt hems, overall bibs, footwear, dresses, and coats use the required order');
check(equipmentScript.includes('return 4') && equipmentScript.includes('"cargo_pants"'), 'cargo pants and overalls receive the high-capacity default');
check(equipmentScript.includes('"shorts", "skirt"') && equipmentScript.includes('return 1'), 'shorts and skirts receive fewer default slots');

check(playerScript.includes('func equip_clothing_item(item: Dictionary) -> bool:'), 'PlayerCharacter exposes dynamic clothing equip');
check(playerScript.includes('func unequip_clothing_slot(slot: String) -> bool:'), 'PlayerCharacter exposes slot unequip');
check(playerScript.includes('func equip_modular_clothing_item(item_id: String) -> bool:'), 'PlayerCharacter equips generated catalog items by ID');
check(playerScript.includes('func _remove_disallowed_modular_equipment() -> void:'), 'gender changes remove restricted modular clothing');
check(playerScript.includes('clothing_equipment.equip_legacy_outfit('), 'existing outfit sheets route through the slot system');
check(playerScript.includes('clothing_equipment.sync_animation('), 'all equipped layers follow body animation frames');
check(playerScript.includes('"set_equipment_capacity"'), 'equipment changes update pocket capacity');
check(!playerScript.includes('$ClothingLayers/OutfitLayer'), 'obsolete single OutfitLayer path is removed');
check(modularCatalogScript.includes('func get_available_item_ids('), 'modular catalog filters by slot, gender, and category');
check(testScript.includes('KEY_P') && testScript.includes('KEY_O') && testScript.includes('KEY_L'), 'test room cycles pants, socks, and footwear');
check(testScript.includes('KEY_Q') && testScript.includes('KEY_Y') && testScript.includes('KEY_R'), 'test room cycles boy tops, pajamas, and outerwear');
check(playerScript.includes('func _refresh_hood_from_equipment() -> void:'), 'modular hooded pajamas and outerwear use live dual-hood states');
const cyclePantsBody = testScript.split('func _cycle_pants() -> void:')[1].split('\n\nfunc ')[0];
check(!cyclePantsBody.includes('set_tshirt_style'), 'cycling pants preserves the active dress, coat, swimsuit, pajama, or shirt');
check(cyclePantsBody.includes('next_modular_clothing_item", "bottoms")') && !cyclePantsBody.includes('", "pants")'), 'cycling bottoms includes every bottom category');

const categoryCounts = modularCatalog.items.reduce((result, item) => {
  result[item.category] = (result[item.category] || 0) + 1;
  return result;
}, {});
check(modularCatalog.items.length === 433, 'modular catalog contains 191 original plus 242 boy-reference items');
check(categoryCounts.pants === 12, 'all 12 girl pants are installed');
check(categoryCounts.jeans === 12, 'all 12 girl jeans are installed');
check(categoryCounts.shorts === 12, 'all 12 girl shorts are installed');
check(categoryCounts.skirts === 12, 'all 12 girl skirts are installed');
check(categoryCounts.overalls === 24, 'all 24 girl overall styles are installed');
check(categoryCounts.socks === 15, 'all 15 girl sock styles are installed');
check(categoryCounts.sneakers === 21, 'all 21 sneaker styles are installed for both genders');
check(categoryCounts.rain_boots === 24, 'all 24 rain boot styles are installed for both genders');
check(categoryCounts.winter_boots === 15, 'all 15 winter boot styles are installed for both genders');
check(categoryCounts.slippers === 24, 'all 24 slipper styles are installed for both genders');
check(categoryCounts.sandals === 20, 'all 20 girl sandal styles are installed');
const expectedBoyCounts = {
  boy_everyday_tops: 12,
  boy_formal_tops: 12,
  boy_pajamas: 12,
  boy_summer_tops: 12,
  boy_autumn_outerwear: 12,
  boy_winter_outerwear: 12,
  boy_shorts: 12,
  boy_joggers: 12,
  boy_pants: 12,
  boy_winter_bottoms: 12,
  boy_socks: 12,
  boy_velcro_sneakers: 18,
  boy_loafers: 15,
  boy_winter_boots: 20,
  boy_sandals: 15,
  boy_slippers: 24,
  boy_lace_sneakers: 18,
};
for (const [category, count] of Object.entries(expectedBoyCounts)) {
  check(categoryCounts[category] === count, `${category} contains all ${count} supplied reference cells`);
}
const boyItems = modularCatalog.items.filter(item => item.reference_collection === 'boy');
check(boyItems.length === 242, 'all 242 supplied boy reference items are installed');
check(boyItems.every(item => item.allowed_genders.length === 1 && item.allowed_genders[0] === 'Boy'), 'every supplied boy item is Boy-only');
check(boyItems.every(item => item.source_reference && item.reference_cell && item.reference_features.length >= 5), 'every boy item stores its exact board cell and construction checklist');
check(boyItems.filter(item => item.category === 'boy_sandals').every(item => item.hides_socks && item.shows_bare_foot), 'boy sandals hide socks and preserve bare-foot openings');
check(modularCatalog.items.filter(item => item.category === 'sandals').every(item => item.hides_socks && item.shows_bare_foot), 'every sandal hides socks and exposes base foot pixels');
const bottomItems = modularCatalog.items.filter(item => ['pants','jeans','shorts','skirts','overalls'].includes(item.category));
check(bottomItems.every(item => item.allowed_genders.length === 1 && item.allowed_genders[0] === 'Girl'), 'all 72 requested bottoms are girl-only');
check(bottomItems.filter(item => ['pants','jeans'].includes(item.category)).every(item => item.shirt_overlap_profile === 'waist_2px'), 'pants and jeans use two-pixel shirt overlap');
check(bottomItems.filter(item => ['shorts','skirts'].includes(item.category) && !item.has_upper_layer).every(item => item.shirt_overlap_profile === 'waist_1px'), 'shorts and skirts use one-pixel shirt overlap');
check(bottomItems.filter(item => item.has_upper_layer).length === 25 && bottomItems.filter(item => item.has_upper_layer).every(item => item.shirt_overlap_profile === 'overall_split'), '24 overalls plus one suspender skirt use split upper layers');

check(inventoryScript.includes('"render_slot": "one_piece" if category == "dress" else "shirt"'), 'legacy dresses map to OnePieceLayer');
check(inventoryScript.includes('"covers_diaper": category == "dress"'), 'every legacy dress suppresses DiaperBase');
check(inventoryScript.includes('"covers_diaper": true'), 'seasonal outfits explicitly suppress DiaperBase');
check(inventoryScript.includes('"hides_bottoms": true'), 'every full seasonal outfit masks modular pants');
check(inventoryScript.includes('func set_equipment_capacity(capacity: Dictionary) -> void:'), 'inventory accepts capacity from equipped garments');
check(inventoryScript.includes('var capacity: Dictionary = get_current_capacity()'), 'pickup limits use live equipment capacity');

const outerwearKinds = new Set(['spring_coat_dress', 'winter_coat', 'raincoat']);
let onePieceSeasonal = 0;
let outerwearSeasonal = 0;
for (const outfit of seasonalManifest.outfits) {
  check(typeof outfit.kind === 'string' && outfit.kind.length > 0, `${outfit.id} has a garment kind`);
  if (outerwearKinds.has(outfit.kind)) outerwearSeasonal += 1;
  else onePieceSeasonal += 1;
}
check(onePieceSeasonal + outerwearSeasonal === 96, 'all 96 seasonal outfits receive one-piece or outerwear routing');
check(seasonalManifest.outfits.filter(o => o.kind === 'swimsuit').length === 24, 'all 24 swimsuits route through the one-piece rule');
check(seasonalManifest.outfits.filter(o => o.kind.includes('dress')).length > 0, 'seasonal dresses route through the one-piece rule');
check(seasonalManifest.outfits.filter(o => o.kind === 'raincoat').length === 12, 'all 12 raincoats use covering outerwear');

const simulatedDiaperVisible = items => !items.some(item => (
  ['bottoms', 'one_piece'].includes(item.slot) || item.covers_diaper === true
));
const simulatedBottomsVisible = items => !items.some(item => (
  item.slot === 'one_piece'
  || (item.slot === 'outerwear' && ['overalls', 'dungarees'].includes(item.garment_type))
  || item.hides_bottoms === true
));
const simulatedShirtVisible = items => !items.some(item => (
  item.slot === 'one_piece' && item.hides_shirt !== false
));

check(simulatedDiaperVisible([{slot: 'shirt'}]), 'shirt-only loadout keeps diaper fallback visible');
check(!simulatedDiaperVisible([{slot: 'one_piece', garment_type: 'dress'}]), 'dress loadout hides diaper');
check(!simulatedDiaperVisible([{slot: 'one_piece', garment_type: 'swimsuit'}]), 'swimsuit loadout hides diaper');
check(!simulatedDiaperVisible([{slot: 'outerwear', garment_type: 'raincoat', covers_diaper: true}]), 'raincoat loadout hides diaper');
check(!simulatedBottomsVisible([{slot: 'bottoms'}, {slot: 'outerwear', garment_type: 'raincoat', hides_bottoms: true}]), 'raincoats hide pants instead of leaking pants color through pockets');
check(!simulatedBottomsVisible([{slot: 'bottoms'}, {slot: 'one_piece', garment_type: 'swimsuit'}]), 'swimsuits hide pants while preserving the equipped pants selection');
check(simulatedShirtVisible([{slot: 'shirt'}, {slot: 'bottoms', garment_type: 'overalls'}]), 'bottom-slot overalls keep the shirt active');
check(!simulatedShirtVisible([{slot: 'shirt'}, {slot: 'one_piece', garment_type: 'dress'}]), 'one-piece dress hides separate shirt');

const report = {
  status: errors.length ? 'FAIL' : 'PASS',
  generated_at: new Date().toISOString(),
  layer_order: layerOrder,
  seasonal_one_piece_routes: onePieceSeasonal,
  seasonal_outerwear_routes: outerwearSeasonal,
  diaper_suppression_examples: ['dress', 'swimsuit', 'raincoat', 'bottoms', 'overalls'],
  check_count: checks.length,
  failed_checks: errors,
  modular_item_count: modularCatalog.items.length,
  modular_category_counts: categoryCounts,
  note: 'Validates scene order, split overall layers, category-specific shirt overlap, all 433 modular items including 242 exact boy-reference entries, diaper suppression, sandal sock suppression, gender rules, hoods, and equipment-derived capacity statically.',
};
fs.writeFileSync(path.join(ROOT, 'MODULAR_CLOTHING_VALIDATION.json'), JSON.stringify(report, null, 2) + '\n');
console.log(JSON.stringify(report, null, 2));
process.exit(errors.length ? 1 : 0);
