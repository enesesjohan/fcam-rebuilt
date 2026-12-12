// ============================================================================
// Rilis 18b — Encoder QR mandiri (tanpa dependensi baru).
// Mode BYTE saja (UTF-8 via TextEncoder), pilih versi otomatis 1..10,
// koreksi kesalahan L/M/Q/H (bawaan M), pemilihan mask otomatis dengan
// skor penalti (algoritma sama dengan pustaka qrcode-generator agar
// mudah diuji banding matriks).
// Muat: versi 10 level M = 213 byte — cukup untuk URL album (±60-90 karakter).
// ============================================================================

export type EcLevel = 'L' | 'M' | 'Q' | 'H';
export interface QrOptions { ec?: EcLevel; maxVersion?: number }

// ---- GF(256) ----
const EXP = new Uint8Array(256);
const LOG = new Uint8Array(256);
(function initGf() {
  let x = 1;
  for (let i = 0; i < 255; i++) { EXP[i] = x; LOG[x] = i; x <<= 1; if (x & 0x100) x ^= 0x11d; }
  EXP[255] = EXP[0];
})();
const gmul = (a: number, b: number): number => (a === 0 || b === 0 ? 0 : EXP[(LOG[a] + LOG[b]) % 255]);

// ---- Tabel blok RS versi 1..10 — [ecPerBlock, blokGrup1, dataGrup1, blokGrup2, dataGrup2] ----
// Total codewords per versi: 26,44,70,100,134,172,196,242,292,346 (terverifikasi penjumlahan).
type RsEntry = [number, number, number, number, number];
const RS_TABLE: Record<EcLevel, RsEntry[]> = {
  L: [[7, 1, 19, 0, 0], [10, 1, 34, 0, 0], [15, 1, 55, 0, 0], [20, 1, 80, 0, 0], [26, 1, 108, 0, 0], [18, 2, 68, 0, 0], [20, 2, 78, 0, 0], [24, 2, 97, 0, 0], [30, 2, 116, 0, 0], [18, 2, 68, 2, 69]],
  M: [[10, 1, 16, 0, 0], [16, 1, 28, 0, 0], [26, 1, 44, 0, 0], [18, 2, 32, 0, 0], [24, 2, 43, 0, 0], [16, 4, 27, 0, 0], [18, 4, 31, 0, 0], [22, 2, 38, 2, 39], [22, 3, 36, 2, 37], [26, 4, 43, 1, 44]],
  Q: [[13, 1, 13, 0, 0], [22, 1, 22, 0, 0], [18, 2, 17, 0, 0], [26, 2, 24, 0, 0], [18, 2, 15, 2, 16], [24, 4, 19, 0, 0], [18, 2, 14, 4, 15], [22, 4, 18, 2, 19], [20, 4, 16, 4, 17], [24, 6, 19, 2, 20]],
  H: [[17, 1, 9, 0, 0], [28, 1, 16, 0, 0], [22, 2, 13, 0, 0], [16, 4, 9, 0, 0], [22, 2, 11, 2, 12], [28, 4, 15, 0, 0], [26, 4, 13, 1, 14], [26, 4, 14, 2, 15], [24, 4, 12, 4, 13], [28, 6, 15, 2, 16]],
};
const ALIGN: number[][] = [[], [6, 18], [6, 22], [6, 26], [6, 30], [6, 34], [6, 22, 38], [6, 24, 42], [6, 26, 46], [6, 28, 50]];

const G15 = 0x537;
const G18 = 0x1f25;
const G15_MASK = 0x5412;

function bchDigit(v: number): number { let d = 0; while (v !== 0) { d++; v >>>= 1; } return d; }
function bchTypeInfo(data5: number): number {
  let d = data5 << 10;
  while (bchDigit(d) - bchDigit(G15) >= 0) d ^= G15 << (bchDigit(d) - bchDigit(G15));
  return ((data5 << 10) | d) ^ G15_MASK;
}
function bchTypeNumber(v6: number): number {
  let d = v6 << 12;
  while (bchDigit(d) - bchDigit(G18) >= 0) d ^= G18 << (bchDigit(d) - bchDigit(G18));
  return (v6 << 12) | d;
}

const EC_BITS: Record<EcLevel, number> = { L: 1, M: 0, Q: 3, H: 2 };

function maskFn(pattern: number, i: number, j: number): boolean {
  switch (pattern) {
    case 0: return (i + j) % 2 === 0;
    case 1: return i % 2 === 0;
    case 2: return j % 3 === 0;
    case 3: return (i + j) % 3 === 0;
    case 4: return (Math.floor(i / 2) + Math.floor(j / 3)) % 2 === 0;
    case 5: return ((i * j) % 2) + ((i * j) % 3) === 0;
    case 6: return (((i * j) % 2) + ((i * j) % 3)) % 2 === 0;
    default: return (((i * j) % 3) + ((i + j) % 2)) % 2 === 0;
  }
}

function rsGenerator(ecLen: number): number[] {
  let g = [1];
  for (let i = 0; i < ecLen; i++) {
    const ng = new Array<number>(g.length + 1).fill(0);
    for (let j = 0; j < g.length; j++) { ng[j] ^= g[j]; ng[j + 1] ^= gmul(g[j], EXP[i]); }
    g = ng;
  }
  return g;
}
function rsRemainder(data: number[], g: number[], ecLen: number): number[] {
  const rem = new Array<number>(ecLen).fill(0);
  for (let i = 0; i < data.length; i++) {
    const factor = data[i] ^ rem[0];
    rem.shift(); rem.push(0);
    if (factor !== 0) for (let j = 0; j < ecLen; j++) rem[j] ^= gmul(g[j + 1], factor);
  }
  return rem;
}

function splitBlocks(bytes: number[], version: number, ec: EcLevel): { dataBlocks: number[][]; ecBlocks: number[][]; ecLen: number } {
  const e = RS_TABLE[ec][version - 1];
  const [ecLen, g1n, g1d, g2n, g2d] = e;
  const dataBlocks: number[][] = [];
  const specs: [number, number][] = [[g1n, g1d], [g2n, g2d]];
  let pos = 0;
  for (const [n, dlen] of specs) for (let i = 0; i < n; i++) { dataBlocks.push(bytes.slice(pos, pos + dlen)); pos += dlen; }
  const g = rsGenerator(ecLen);
  const ecBlocks = dataBlocks.map((b) => rsRemainder(b, g, ecLen));
  return { dataBlocks, ecBlocks, ecLen };
}

function byteCapacity(version: number, ec: EcLevel): number {
  const e = RS_TABLE[ec][version - 1];
  const dataCount = e[1] * e[2] + e[3] * e[4];
  const countBits = version <= 9 ? 8 : 16;
  return Math.floor((dataCount * 8 - 4 - countBits) / 8);
}

class BitBuffer {
  bits: number[] = [];
  put(value: number, length: number) { for (let i = length - 1; i >= 0; i--) this.bits.push((value >>> i) & 1); }
}

function encodeData(bytes: number[], version: number, ec: EcLevel): number[] {
  const e = RS_TABLE[ec][version - 1];
  const totalData = e[1] * e[2] + e[3] * e[4];
  const buf = new BitBuffer();
  buf.put(4, 4); // mode BYTE
  buf.put(bytes.length, version <= 9 ? 8 : 16);
  for (const b of bytes) buf.put(b, 8);
  if (buf.bits.length + 4 <= totalData * 8) buf.put(0, 4); // terminator (boleh absen bila tak muat)
  while (buf.bits.length % 8 !== 0) buf.bits.push(0);
  const out: number[] = [];
  for (let i = 0; i < buf.bits.length; i += 8) {
    let v = 0;
    for (let j = 0; j < 8; j++) v = (v << 1) | buf.bits[i + j];
    out.push(v);
  }
  let pad = 0xec;
  while (out.length < totalData) { out.push(pad); pad = pad === 0xec ? 0x11 : 0xec; }
  return out;
}

function interleave(bytes: number[], version: number, ec: EcLevel): number[] {
  const { dataBlocks, ecBlocks, ecLen } = splitBlocks(bytes, version, ec);
  const out: number[] = [];
  const maxData = Math.max(...dataBlocks.map((b) => b.length));
  for (let i = 0; i < maxData; i++) for (const b of dataBlocks) if (i < b.length) out.push(b[i]);
  for (let i = 0; i < ecLen; i++) for (const b of ecBlocks) out.push(b[i]);
  return out;
}

/** Pola fungsi (finder, timing, alignment) ditulis ke matriks; null = belum terisi. */
function buildBase(version: number): (boolean | null)[][] {
  const size = 17 + version * 4;
  const m: (boolean | null)[][] = Array.from({ length: size }, () => new Array<boolean | null>(size).fill(null));

  const probe = (row: number, col: number) => {
    for (let r = -1; r <= 7; r++) {
      if (row + r < 0 || size <= row + r) continue;
      for (let c = -1; c <= 7; c++) {
        if (col + c < 0 || size <= col + c) continue;
        m[row + r][col + c] = (r >= 0 && r <= 6 && (c === 0 || c === 6)) || (c >= 0 && c <= 6 && (r === 0 || r === 6)) || (r >= 2 && r <= 4 && c >= 2 && c <= 4);
      }
    }
  };
  probe(0, 0); probe(size - 7, 0); probe(0, size - 7);

  // PENTING: alignment digambar SEBELUM timing (sama seperti referensi) —
  // pola di tepi (mis. (6,22) untuk v7) harus menimpa jalur timing yang
  // belum digambar, lalu timing terputus di pola tersebut.
  for (const row of ALIGN[version - 1]) {
    for (const col of ALIGN[version - 1]) {
      if (m[row][col] !== null) continue;
      for (let r = -2; r <= 2; r++) for (let c = -2; c <= 2; c++) {
        m[row + r][col + c] = Math.abs(r) === 2 || Math.abs(c) === 2 || (r === 0 && c === 0);
      }
    }
  }

  for (let r = 8; r < size - 8; r++) if (m[r][6] === null) m[r][6] = r % 2 === 0;
  for (let c = 8; c < size - 8; c++) if (m[6][c] === null) m[6][c] = c % 2 === 0;

  // Reservasi area format-info, version-info, DAN modul gelap tetap
  // (nilai final ditulis placeInfo setelah mask dipilih; skor mask dihitung
  // pada matriks dengan area ini = false, sama seperti mode uji referensi).
  reserveInfo(m, version);
  return m;
}

/** Tandai semua posisi format-info (15+15) dan version-info (v>=7: 18+18) dengan placeholder. */
function reserveInfo(m: (boolean | null)[][], version: number) {
  const size = m.length;
  for (let i = 0; i < 15; i++) {
    if (i < 6) m[i][8] = false;
    else if (i < 8) m[i + 1][8] = false;
    else m[size - 15 + i][8] = false;
  }
  for (let i = 0; i < 15; i++) {
    if (i < 8) m[8][size - i - 1] = false;
    else if (i < 9) m[8][7] = false; // i=8 → 15-8-1+1 = kolom 7
    else m[8][15 - i - 1] = false;
  }
  // Modul gelap tetap juga direservasi (nilai final = true).
  m[size - 8][8] = false;
  if (version >= 7) {
    for (let i = 0; i < 18; i++) {
      m[Math.floor(i / 3)][(i % 3) + size - 8 - 3] = false;
      m[(i % 3) + size - 8 - 3][Math.floor(i / 3)] = false;
    }
  }
}

function placeInfo(m: (boolean | null)[][], version: number, ec: EcLevel, mask: number) {
  const size = m.length;
  const bits = bchTypeInfo((EC_BITS[ec] << 3) | mask);
  for (let i = 0; i < 15; i++) {
    const mod = ((bits >> i) & 1) === 1;
    if (i < 6) m[i][8] = mod;
    else if (i < 8) m[i + 1][8] = mod;
    else m[size - 15 + i][8] = mod;
  }
  for (let i = 0; i < 15; i++) {
    const mod = ((bits >> i) & 1) === 1;
    if (i < 8) m[8][size - i - 1] = mod;
    else if (i < 9) m[8][7] = mod; // i=8 → kolom 7
    else m[8][15 - i - 1] = mod;
  }
  if (version >= 7) {
    const vbits = bchTypeNumber(version);
    for (let i = 0; i < 18; i++) {
      const mod = ((vbits >> i) & 1) === 1;
      m[Math.floor(i / 3)][(i % 3) + size - 8 - 3] = mod;
      m[(i % 3) + size - 8 - 3][Math.floor(i / 3)] = mod;
    }
  }
  m[size - 8][8] = true; // modul gelap tetap
}

function placeData(base: (boolean | null)[][], codewords: number[], mask: number): boolean[][] {
  const size = base.length;
  const m = base.map((r) => r.slice());
  let inc = -1;
  let row = size - 1;
  let bitIndex = 7;
  let byteIndex = 0;
  for (let col = size - 1; col > 0; col -= 2) {
    if (col === 6) col--;
    for (;;) {
      for (let c = 0; c < 2; c++) {
        if (m[row][col - c] === null) {
          let dark = false;
          if (byteIndex < codewords.length) dark = ((codewords[byteIndex] >>> bitIndex) & 1) === 1;
          if (maskFn(mask, row, col - c)) dark = !dark;
          m[row][col - c] = dark;
          bitIndex--;
          if (bitIndex === -1) { byteIndex++; bitIndex = 7; }
        }
      }
      row += inc;
      if (row < 0 || size <= row) { row -= inc; inc = -inc; break; }
    }
  }
  return m as boolean[][];
}

function lostPoint(m: boolean[][]): number {
  const size = m.length;
  let lost = 0;
  // Tingkat 1: tetangga sama warna > 5
  for (let row = 0; row < size; row++) {
    for (let col = 0; col < size; col++) {
      let same = 0;
      const dark = m[row][col];
      for (let r = -1; r <= 1; r++) {
        if (row + r < 0 || size <= row + r) continue;
        for (let c = -1; c <= 1; c++) {
          if (col + c < 0 || size <= col + c) continue;
          if (r === 0 && c === 0) continue;
          if (dark === m[row + r][col + c]) same++;
        }
      }
      if (same > 5) lost += 3 + same - 5;
    }
  }
  // Tingkat 2: blok 2x2 seragam
  for (let row = 0; row < size - 1; row++) {
    for (let col = 0; col < size - 1; col++) {
      const count = (m[row][col] ? 1 : 0) + (m[row + 1][col] ? 1 : 0) + (m[row][col + 1] ? 1 : 0) + (m[row + 1][col + 1] ? 1 : 0);
      if (count === 0 || count === 4) lost += 3;
    }
  }
  // Tingkat 3: pola mirip finder
  for (let row = 0; row < size; row++) {
    for (let col = 0; col + 6 < size; col++) {
      if (m[row][col] && !m[row][col + 1] && m[row][col + 2] && m[row][col + 3] && m[row][col + 4] && !m[row][col + 5] && m[row][col + 6]) lost += 40;
    }
  }
  for (let col = 0; col < size; col++) {
    for (let row = 0; row + 6 < size; row++) {
      if (m[row][col] && !m[row + 1][col] && m[row + 2][col] && m[row + 3][col] && m[row + 4][col] && !m[row + 5][col] && m[row + 6][col]) lost += 40;
    }
  }
  // Tingkat 4: proporsi gelap
  let darkCount = 0;
  for (let row = 0; row < size; row++) for (let col = 0; col < size; col++) if (m[row][col]) darkCount++;
  lost += (Math.abs((100 * darkCount) / size / size - 50) / 5) * 10;
  return lost;
}

/**
 * Buat matriks QR (m[r][c] = true berarti modul gelap) untuk teks UTF-8.
 * Melempar Error bila teks lebih panjang dari kapasitas maxVersion.
 */
export function qrMatrix(text: string, opts: QrOptions = {}): boolean[][] {
  const ec = opts.ec ?? 'M';
  const maxVersion = Math.min(10, Math.max(1, opts.maxVersion ?? 10));
  const bytes = Array.from(new TextEncoder().encode(text));
  let version = 0;
  for (let v = 1; v <= maxVersion; v++) {
    if (bytes.length <= byteCapacity(v, ec)) { version = v; break; }
  }
  if (!version) throw new Error(`Teks terlalu panjang untuk QR (maks ${byteCapacity(maxVersion, ec)} karakter pada level ${ec}).`);
  const codewords = interleave(encodeData(bytes, version, ec), version, ec);
  const base = buildBase(version);
  let bestMask = 0;
  let bestScore = Infinity;
  for (let mask = 0; mask < 8; mask++) {
    // Skor dihitung pada matriks dengan area format-info masih placeholder (false)
    // — sama seperti mode uji pustaka referensi — agar pilihan mask identik.
    const score = lostPoint(placeData(base, codewords, mask));
    if (mask === 0 || score < bestScore) { bestScore = score; bestMask = mask; }
  }
  const out = placeData(base, codewords, bestMask);
  placeInfo(out, version, ec, bestMask);
  return out;
}
