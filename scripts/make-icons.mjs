// Membuat ikon PNG (cincin aperture oranye) tanpa dependensi eksternal.
import { deflateSync } from 'node:zlib';
import { writeFileSync, mkdirSync } from 'node:fs';

const crcT = new Uint32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = (b) => { let c = 0xffffffff; for (const x of b) c = crcT[(c ^ x) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const td = Buffer.concat([Buffer.from(t), d]); const c = Buffer.alloc(4); c.writeUInt32BE(crc(td)); return Buffer.concat([l, td, c]); };

function png(size, maskable) {
  const raw = Buffer.alloc((size * 4 + 1) * size);
  const s = maskable ? 0.62 : 0.8;
  const R = (size / 2) * s;
  for (let y = 0; y < size; y++) {
    raw[y * (size * 4 + 1)] = 0;
    for (let x = 0; x < size; x++) {
      let a = 0;
      for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) {
        const dx = x + (i + 0.5) / 3 - size / 2, dy = y + (j + 0.5) / 3 - size / 2;
        const d = Math.hypot(dx, dy);
        if ((d <= R && d >= R * 0.78) || d <= R * 0.38) a++;
      }
      const t = a / 9, o = y * (size * 4 + 1) + 1 + x * 4;
      raw[o] = Math.round(255 * t); raw[o + 1] = Math.round(77 * t); raw[o + 2] = 0; raw[o + 3] = 255;
    }
  }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(size, 0); ihdr.writeUInt32BE(size, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
mkdirSync('public/icons', { recursive: true });
writeFileSync('public/icons/icon-192.png', png(192, false));
writeFileSync('public/icons/icon-512.png', png(512, false));
writeFileSync('public/icons/maskable-512.png', png(512, true));
console.log('Ikon dibuat di public/icons');
