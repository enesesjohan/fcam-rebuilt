import { nameKey, validateClass, validateName } from './validation';

export interface ParsedChild { name: string; className: string }
export interface ImportReport { added: ParsedChild[]; duplicates: string[]; invalid: Array<{ line: number; text: string; reason: string }>; skippedHeaders: number }

const HEADERS = new Set(['nama', 'nama anak', 'nama lengkap', 'nama siswa', 'siswa', 'kelas', 'class', 'no', 'no.', 'nomor']);

/**
 * Mengurai tempelan teks (Excel/WhatsApp): satu anak per baris, kelas opsional di kolom kedua
 * (pemisah: koma, tab, titik-koma, pipa) atau dalam kurung di akhir ("Ahmad (6A)").
 */
export function parseChildLines(text: string): ImportReport {
  const added: ParsedChild[] = [];
  const duplicates: string[] = [];
  const invalid: ImportReport['invalid'] = [];
  const seen = new Set<string>();
  let skippedHeaders = 0;
  const lines = text.split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    let raw = lines[i].trim();
    if (!raw) continue;
    raw = raw.replace(/^\d{1,3}[.)]\s+/, '').replace(/^[-•*]\s+/, '').trim(); // buang penomoran daftar
    if (!raw) continue;
    if (HEADERS.has(raw.toLowerCase())) { skippedHeaders++; continue; }
    let className = '';
    const pm = raw.match(/\(([^()]{1,12})\)\s*$/); // kelas dalam kurung di akhir
    if (pm) { className = pm[1].trim(); raw = raw.slice(0, pm.index).trim(); }
    const parts = raw.split(/[\t;|,]/).map((s) => s.trim());
    const name = parts[0] ?? '';
    const cls = className || parts[1] || '';
    const v = validateName(name);
    if (!v.ok) { invalid.push({ line: i + 1, text: lines[i].trim(), reason: v.error }); continue; }
    const k = validateClass(cls);
    if (!k.ok) { invalid.push({ line: i + 1, text: lines[i].trim(), reason: `Kelas: ${k.error}` }); continue; }
    const key = nameKey(v.value);
    if (seen.has(key)) { duplicates.push(v.value); continue; }
    seen.add(key);
    added.push({ name: v.value, className: k.value });
  }
  return { added, duplicates, invalid, skippedHeaders };
}
