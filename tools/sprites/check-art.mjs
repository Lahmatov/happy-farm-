// Checks a folder of new sprites against the contract in tools/sprites/README.md before they go
// into app/assets/sprites. No dependencies:  node tools/sprites/check-art.mjs <folder>
import { existsSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { inflateSync } from 'node:zlib';

const CROPS = ['radish', 'wheat', 'carrot', 'tomato', 'strawberry', 'corn', 'sunflower', 'pumpkin', 'watermelon'];
// Layers drawn in the same rect: all must be square and the same size.
const TILES = [
  'soil_dry', 'soil_wet', 'soil_locked', 'soil_locked_b', 'soil_locked_c', 'soil_next', 'pen',
  ...CROPS.flatMap((c) => [0, 1, 2, 3].map((s) => `crop_${c}_${s}`)),
  'animal_chicken', 'animal_sheep', 'animal_cow', 'dog', 'doghouse',
];
// Everything else: required width:height (see _decorSizes in app/lib/src/iso.dart).
const RATIO = {
  decor_tree: 224 / 164, decor_pine: 188 / 176, decor_bush: 116 / 76, decor_flowers: 92 / 60, decor_tuft: 52 / 28,
  decor_cow: 168 / 108, decor_chicken: 124 / 88, decor_barn: 224 / 164, decor_hay: 136 / 88, decor_pond: 188 / 112, decor_windmill: 184 / 164, decor_sails: 1,
  decor_sunflowers: 128 / 96, decor_stones: 72 / 44, decor_house: 224 / 176, decor_fence: 96 / 72, decor_crate: 92 / 64, ground_grass: 1,
  ...Object.fromEntries([...CROPS, 'egg', 'wool', 'milk'].flatMap((k) => [[`bubble_${k}`, 1], [`item_${k}`, 1]])),
  icon_coin: 1, icon_star: 1, icon_friends: 1, icon_basket: 1, icon_lock: 1, icon_plus: 1, icon_unfriend: 1,
  icon_journal: 1, icon_gift: 1, icon_water: 1, icon_talk: 1, fx_sparkle: 1,
};
// Slabs whose diamond centre (50%, 68.75%) must be painted.
const SOLID = ['soil_dry', 'soil_wet', 'soil_locked', 'soil_locked_b', 'soil_locked_c', 'soil_next', 'pen'];
const MAX_BYTES = 400 * 1024;

/** Decodes an 8-bit RGBA, non-interlaced PNG. Returns { width, height, alpha(x, y) }. */
function readPng(file) {
  const b = readFileSync(file);
  if (b.readUInt32BE(0) !== 0x89504e47) throw new Error('не PNG');
  const width = b.readUInt32BE(16), height = b.readUInt32BE(20);
  if (b[24] !== 8 || b[25] !== 6) throw new Error('нужен PNG RGBA 8 бит (с прозрачностью)');
  if (b[28] !== 0) throw new Error('interlaced PNG не поддерживается: сохраните без interlace');
  const idat = [];
  for (let p = 8; p < b.length;) {
    const len = b.readUInt32BE(p);
    if (b.toString('latin1', p + 4, p + 8) === 'IDAT') idat.push(b.subarray(p + 8, p + 8 + len));
    p += 12 + len;
  }
  const raw = inflateSync(Buffer.concat(idat));
  const stride = width * 4;
  const px = Buffer.alloc(stride * height);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (stride + 1)];
    for (let i = 0; i < stride; i++) {
      const x = raw[y * (stride + 1) + 1 + i];
      const a = i >= 4 ? px[y * stride + i - 4] : 0;
      const up = y ? px[(y - 1) * stride + i] : 0;
      const c = y && i >= 4 ? px[(y - 1) * stride + i - 4] : 0;
      const pa = Math.abs(up - c), pb = Math.abs(a - c), pc = Math.abs(a + up - 2 * c);
      const paeth = pa <= pb && pa <= pc ? a : pb <= pc ? up : c;
      px[y * stride + i] = (x + [0, a, up, (a + up) >> 1, paeth][filter]) & 255;
    }
  }
  return { width, height, alpha: (x, y) => px[Math.min(height - 1, y) * stride + Math.min(width - 1, x) * 4 + 3] };
}

const dir = process.argv[2];
if (!dir) {
  console.error('Использование: node tools/sprites/check-art.mjs <папка с новыми PNG>');
  process.exit(2);
}
const problems = [];
let tileSize = null;
for (const name of [...TILES, ...Object.keys(RATIO)]) {
  const file = join(dir, `${name}.png`);
  const bad = (msg) => problems.push(`${name}.png: ${msg}`);
  if (!existsSync(file)) { bad('файла нет'); continue; }
  let png;
  try { png = readPng(file); } catch (e) { bad(e.message); continue; }
  const { width: w, height: h } = png;
  const bytes = statSync(file).size;
  if (bytes > MAX_BYTES) bad(`больше 400 КБ (${Math.round(bytes / 1024)} КБ)`);
  // An opaque or checkerboard "transparent" background shows up in the corners.
  const corners = [[0, 0], [w - 1, 0], [0, h - 1], [w - 1, h - 1]].filter(([x, y]) => png.alpha(x, y) > 8);
  if (corners.length && name !== 'ground_grass') bad('фон не прозрачный (углы картинки закрашены)');
  if (TILES.includes(name)) {
    if (w !== h) bad(`холст не квадратный (${w}x${h})`);
    tileSize ??= w;
    if (w !== tileSize) bad(`размер ${w}x${h}, а у остальных плиток ${tileSize}x${tileSize}: все должны совпадать`);
    if (SOLID.includes(name) && png.alpha(Math.round(w * 0.5), Math.round(h * 0.6875)) < 200) {
      bad('центр ромба (50 %, 68,75 %) прозрачный: плитка стоит не на месте');
    }
  }
  if (name.startsWith('decor_')) {
    // A picture or shadow that runs into the edge of the canvas looks cut off in the game.
    let edge = 0;
    for (let x = 0; x < w; x++) edge = Math.max(edge, png.alpha(x, 0), png.alpha(x, h - 1));
    for (let y = 0; y < h; y++) edge = Math.max(edge, png.alpha(0, y), png.alpha(w - 1, y));
    if (edge > 8) bad(`рисунок или тень обрезаны краем холста (непрозрачность на краю ${edge} из 255)`);
  }
  if (!TILES.includes(name) && Math.abs(w / h - RATIO[name]) > 0.02) {
    bad(`пропорции ${w}x${h} = ${(w / h).toFixed(3)}, нужно ${RATIO[name].toFixed(3)}`);
  }
}
if (problems.length) {
  console.log(problems.join('\n'));
  console.log(`\nПроблем: ${problems.length}. Геометрию ромба и стиль скрипт не проверяет: смотрите глазами.`);
  process.exit(1);
}
console.log(`Все ${TILES.length + Object.keys(RATIO).length} файлов на месте: имена, размеры, пропорции и прозрачный фон в порядке.`);
console.log('Геометрию ромба и стиль скрипт не проверяет: наложите шаблон и посмотрите глазами.');
