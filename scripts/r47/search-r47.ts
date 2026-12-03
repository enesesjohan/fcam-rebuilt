import { editDistance } from '../../shared/validation';
import type { PhotoRec } from './types';

export const norm = (s: string) => s.toLowerCase().replace(/\s+/g, ' ').trim();

/** Penanda khusus filter "tanpa project" (karakter yang tak mungkin diketik pengguna). */
export const NOPROJ = '\u0000';

export function tokenize(q: string): string[] {
  return norm(q).split(' ').filter(Boolean);
}

export interface Filters {
  tokens: string[];
  className: string;   // '' = semua
  project: string;     // '' = semua; NOPROJ = tanpa project
  device: string;      // deviceId; '' = semua
  from: number | null; // inklusif (ms)
  to: number | null;   // eksklusif (ms)
}

function fields(p: PhotoRec): string[] {
  return [p.childName, ...(p.extraNames ?? []), p.className, p.activityName, p.note ?? '', p.deviceLabel, p.filename].map(norm).filter(Boolean); // R47: nama tambahan ikut dicari
}

function tokenInField(t: string, f: string): boolean {
  if (f.includes(t)) return true;
  if (t.length < 3) return false;
  const maxd = t.length >= 5 ? 2 : 1; // toleransi salah ketik: 1–2 huruf
  for (const w of f.split(' ')) {
    if (w.length < 3 || Math.abs(w.length - t.length) > maxd) continue;
    if (editDistance(w, t) <= maxd) return true;
  }
  return false;
}

export function tokensMatch(p: PhotoRec, tokens: string[], ocrText?: string): boolean {
  if (!tokens.length) return true;
  const fs = fields(p);
  if (ocrText) fs.push(norm(ocrText)); // R30: teks OCR foto ikut dicari
  return tokens.every((t) => fs.some((f) => tokenInField(t, f)));
}

export function photoMatches(p: PhotoRec, f: Filters, ocrTexts?: Map<string, string>): boolean {
  if (f.className && p.className !== f.className) return false;
  if (f.project === NOPROJ) { if (p.activityName) return false; }
  else if (f.project && p.activityName !== f.project) return false;
  if (f.device && p.deviceId !== f.device) return false;
  if (f.from != null && p.capturedAt < f.from) return false;
  if (f.to != null && p.capturedAt >= f.to) return false;
  return tokensMatch(p, f.tokens, ocrTexts?.get(p.id));
}

const STATUS_RANK: Record<PhotoRec['state'], number> = {
  upload_failed: 0, quota_blocked: 1, needs_review: 2, ready_to_upload: 3, uploading: 4, synced: 5, delete_pending: 6,
};

export type SortKey = 'captured' | 'name' | 'class' | 'size' | 'device' | 'status';
export type SortDir = 'asc' | 'desc';

const cmpStr = (a: string, b: string) => a.localeCompare(b, 'id');

export function sortPhotos(list: PhotoRec[], key: SortKey, dir: SortDir): PhotoRec[] {
  const mul = dir === 'asc' ? 1 : -1;
  return [...list].sort((a, b) => {
    let r = 0;
    switch (key) {
      case 'captured': r = a.capturedAt - b.capturedAt; break;
      case 'name': r = cmpStr(a.childName || a.activityName || '~~', b.childName || b.activityName || '~~'); break;
      case 'class': r = cmpStr(a.className, b.className) || cmpStr(a.childName, b.childName); break;
      case 'size': r = a.size - b.size; break;
      case 'device': r = cmpStr(a.deviceLabel || a.deviceId, b.deviceLabel || b.deviceId); break;
      case 'status': r = STATUS_RANK[a.state] - STATUS_RANK[b.state]; break;
    }
    if (r === 0) r = a.capturedAt - b.capturedAt; // pemecah seri yang stabil
    return r * mul;
  });
}
