// ZIP mode "store" (tanpa kompresi): foto JPEG sudah terkompresi.
const T = new Uint32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
export function crc32(b: Uint8Array): number { let c = 0xffffffff; for (let i = 0; i < b.length; i++) c = T[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }

function dos(ms: number): [number, number] {
  const d = new Date(ms);
  const y = Math.max(1980, d.getFullYear());
  return [(d.getHours() << 11) | (d.getMinutes() << 5) | (d.getSeconds() >> 1), ((y - 1980) << 9) | ((d.getMonth() + 1) << 5) | d.getDate()];
}

export interface ZipEntry { name: string; data: Blob; mtime?: number }

export async function buildZip(entries: ZipEntry[]): Promise<Blob> {
  const enc = new TextEncoder();
  const parts: BlobPart[] = [];
  const central: Uint8Array[] = [];
  const used = new Set<string>();
  let offset = 0;
  for (const e of entries) {
    let name = e.name, i = 1;
    while (used.has(name.toLowerCase())) name = e.name.replace(/(\.[^.]*)?$/, `_${++i}$1`);
    used.add(name.toLowerCase());
    const nb = enc.encode(name);
    const crc = crc32(new Uint8Array(await e.data.arrayBuffer())); // satu file per satu waktu → memori terjaga
    const [t, d] = dos(e.mtime ?? Date.now());
    const lh = new DataView(new ArrayBuffer(30));
    lh.setUint32(0, 0x04034b50, true); lh.setUint16(4, 20, true); lh.setUint16(6, 0x0800, true); lh.setUint16(8, 0, true);
    lh.setUint16(10, t, true); lh.setUint16(12, d, true); lh.setUint32(14, crc, true);
    lh.setUint32(18, e.data.size, true); lh.setUint32(22, e.data.size, true); lh.setUint16(26, nb.length, true); lh.setUint16(28, 0, true);
    parts.push(lh.buffer as ArrayBuffer, nb as BlobPart, e.data);
    const ch = new DataView(new ArrayBuffer(46 + nb.length));
    ch.setUint32(0, 0x02014b50, true); ch.setUint16(4, 20, true); ch.setUint16(6, 20, true); ch.setUint16(8, 0x0800, true); ch.setUint16(10, 0, true);
    ch.setUint16(12, t, true); ch.setUint16(14, d, true); ch.setUint32(16, crc, true);
    ch.setUint32(20, e.data.size, true); ch.setUint32(24, e.data.size, true); ch.setUint16(28, nb.length, true);
    ch.setUint32(42, offset, true);
    new Uint8Array(ch.buffer).set(nb, 46);
    central.push(new Uint8Array(ch.buffer as ArrayBuffer));
    offset += 30 + nb.length + e.data.size;
  }
  const cdSize = central.reduce((s, c) => s + c.length, 0);
  const end = new DataView(new ArrayBuffer(22));
  end.setUint32(0, 0x06054b50, true); end.setUint16(8, entries.length, true); end.setUint16(10, entries.length, true);
  end.setUint32(12, cdSize, true); end.setUint32(16, offset, true);
  return new Blob([...parts, ...(central as BlobPart[]), end.buffer as ArrayBuffer], { type: 'application/zip' });
}
