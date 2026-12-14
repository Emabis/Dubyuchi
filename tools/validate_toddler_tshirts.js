#!/usr/bin/env node

const fs=require('fs');
const path=require('path');
const crypto=require('crypto');
const {PNG}=require('pngjs');

const root=path.resolve(__dirname,'..');
const source=path.resolve(root,'../toddler_tshirts_in_game');
const templateRoot=path.join(root,'assets/clothing/tshirts/_approved_red_template');
const manifest=JSON.parse(fs.readFileSync(path.join(root,'assets/clothing/tshirts/manifest.json'),'utf8'));
const poses=manifest.poses;
const bases=['human_boy','human_girl','elf_boy','elf_girl'];
const errors=[];
const collarChecks={
  front:{'00_walk_left':[34,23,27],'01_walk_center':[33,23,27],'02_walk_right':[32,24,28]},
  back:{'00_walk_left':[34,23,27],'01_walk_center':[33,23,27],'02_walk_right':[32,24,28]},
};
const sha=p=>crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const png=p=>PNG.sync.read(fs.readFileSync(p));

function walk(dir){return fs.readdirSync(dir,{withFileTypes:true}).flatMap(e=>e.isDirectory()?walk(path.join(dir,e.name)):[path.join(dir,e.name)]);}

let checkedPngs=0;
for(const d of manifest.designs)for(const view of ['front','back'])for(const pose of poses){
  const rel=path.join('assets/clothing/tshirts',d.id,view,`${pose}.png`),p=path.join(root,rel),im=png(p),templatePath=path.join(templateRoot,view,`${pose}.png`),template=png(templatePath);
  if(im.width!==64||im.height!==64)errors.push(`${rel}: not 64x64`);
  const allowed=new Set(['000000',d.base.slice(1).toUpperCase(),d.shadow.slice(1).toUpperCase(),(d.sleeve||'').slice(1).toUpperCase(),(d.sleeveShadow||'').slice(1).toUpperCase(),'FCE531','F8F8F8','FEC82C','5EB261','FAC732','FE8114','FCD844','84BEF6',...(d.fidelity_palette||[]).map(color=>color.slice(1).toUpperCase())].filter(Boolean));
  for(let i=0;i<im.data.length;i+=4){
    const a=im.data[i+3];if(a!==0&&a!==255){errors.push(`${rel}: non-binary alpha ${a}`);break;}
    if(a!==template.data[i+3]){errors.push(`${rel}: alpha mask differs from approved fit at ${i/4}`);break;}
    if(a===0)continue;
    const hex=[im.data[i],im.data[i+1],im.data[i+2]].map(v=>v.toString(16).padStart(2,'0')).join('').toUpperCase();
    if(!allowed.has(hex)){errors.push(`${rel}: unexpected color #${hex}`);break;}
  }
  for(const base of bases){
    const ep=path.join(root,'exports/toddler_tshirts_by_base',base,d.id,view,`${pose}.png`);
    if(sha(ep)!==sha(p))errors.push(`${base}/${d.id}/${view}/${pose}: export differs`);
  }
  if(collarChecks[view][pose]){
    const [cx,openingY,rimY]=collarChecks[view][pose];
    const opening=(openingY*im.width+cx)*4;
    const rim=(rimY*im.width+cx)*4;
    if(im.data[opening+3]!==0)errors.push(`${rel}: collar opening is not transparent`);
    if(im.data[rim]!==0||im.data[rim+1]!==0||im.data[rim+2]!==0||im.data[rim+3]!==255){
      errors.push(`${rel}: collar bottom rim is not pure black`);
    }
  }
  if(pose==='06_catch'){
    let minX=64,maxX=-1;
    for(let y=0;y<64;y++)for(let x=0;x<64;x++){
      if(im.data[(y*64+x)*4+3]!==0){minX=Math.min(minX,x);maxX=Math.max(maxX,x);}
    }
    if(minX>11||maxX<42)errors.push(`${rel}: catch shirt is not the restored wide fit`);
  }
  if(pose==='07_fallen'){
    let minX=64,maxX=-1;
    for(let y=0;y<64;y++)for(let x=0;x<64;x++){
      if(im.data[(y*64+x)*4+3]!==0){minX=Math.min(minX,x);maxX=Math.max(maxX,x);}
    }
    if(minX>10||maxX<50)errors.push(`${rel}: fallen shirt is not the restored wide fit`);
    for(const [x,y] of [[21,52],[31,52],[41,52],[20,53],[42,54],[21,55],[41,55]]){
      if(im.data[(y*64+x)*4+3]!==255)errors.push(`${rel}: fallen under-face band is open at ${x},${y}`);
    }
  }
  checkedPngs++;
}

// The approved body, diaper, hair, eyes, and mouth assets must remain untouched.
for(const rel of (fs.existsSync(path.join(source,'assets'))?walk(path.join(source,'assets')):[]).map(p=>path.relative(source,p))){
  if(rel.startsWith('assets/clothing/tshirts'))continue;
  const a=path.join(source,rel),b=path.join(root,rel);
  if(!fs.existsSync(b))errors.push(`missing inherited asset ${rel}`);
  else if(sha(a)!==sha(b))errors.push(`inherited asset changed ${rel}`);
}

// Resolve every res:// dependency referenced by scenes and SpriteFrames files.
let resourceRefs=0;
for(const p of walk(root).filter(p=>/\.(tscn|tres)$/.test(p))){
  const text=fs.readFileSync(p,'utf8');
  for(const m of text.matchAll(/path="res:\/\/([^"]+)"/g)){
    resourceRefs++;if(!fs.existsSync(path.join(root,m[1])))errors.push(`${path.relative(root,p)} -> missing ${m[1]}`);
  }
}

const playerScene=fs.readFileSync(path.join(root,'scenes/player_character.tscn'),'utf8');
const clothingOrder=['DiaperBase','SocksLayer','BottomsLayer','ShirtLayer','ShirtHemLayer','OverallTopLayer','FootwearLayer','OnePieceLayer','OuterwearLayer'];
const clothingOffsets=clothingOrder.map(name=>playerScene.indexOf(`[node name="${name}"`));
if(clothingOffsets.some(value=>value<0)||clothingOffsets.some((value,index)=>index&&value<clothingOffsets[index-1])){
  errors.push(`clothing layer order is incorrect: ${clothingOrder.join(' -> ')}`);
}
const playerScript=fs.readFileSync(path.join(root,'scripts/player_character.gd'),'utf8');
for(const token of ['set_tshirt_style','front_frames','back_frames','_sync_diaper_animation'])if(!playerScript.includes(token))errors.push(`player script missing ${token}`);
if(!playerScript.includes('Vector2(20.2, 50.8)'))errors.push('fallen head anchor does not preserve the under-face shirt band');
const testScript=fs.readFileSync(path.join(root,'scripts/player_test.gd'),'utf8');
for(const token of ['KEY_C','next_tshirt_style','_cycle_tshirt_style','_update_outfit_label'])if(!testScript.includes(token))errors.push(`test-room script missing ${token}`);
const testScene=fs.readFileSync(path.join(root,'scenes/player_test.tscn'),'utf8');
for(const token of ['C: OUTFIT','OutfitLabel'])if(!testScene.includes(token))errors.push(`test-room scene missing ${token}`);

const report={status:errors.length?'failed':'passed',checkedSharedPngs:checkedPngs,checkedExplicitBaseCopies:checkedPngs*bases.length,approvedAlphaMaskMatches:checkedPngs,collarChecks:manifest.designs.length*6,restoredWideCatchAndFallenChecks:manifest.designs.length*4,fallenUnderFaceBandChecks:manifest.designs.length*2*7,fallFaceLayering:'BottomsLayer below ShirtLayer; category hem and overall-upper layers above shirt; footwear, one-piece, and outerwear retain their required order; final head anchor Vector2(20.2, 50.8)',changeClothesKey:'C',designs:manifest.designs.length,posesPerView:poses.length,views:2,bases,resourceRefs,errors};
const out=path.join(root,'previews/toddler_tshirts/validation_report.json');
fs.writeFileSync(out,JSON.stringify(report,null,2)+'\n');
console.log(JSON.stringify(report,null,2));
if(errors.length)process.exit(1);
