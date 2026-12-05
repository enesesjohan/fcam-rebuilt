// ============================================================================
// Rilis 18b — Tag momen video (penanda detik penting untuk lompat playback).
//
// Penyimpanan: localStorage (sl.moments), SATU kunci berisi peta
// { [photoId]: [{t, label}] }. Sengaja TIDAK disimpan ke IndexedDB/db.ts agar
// rilis ini tidak menyentuh skema database, dan TIDAK diunggah ke cloud —
// ini penanda pribadi per perangkat (jujur diberitahu di UI).
// ============================================================================

export interface MomentTag { t: number; label: string }

const KEY = 'sl.moments';
export const MAX_MOMENTS_PER_VIDEO = 60;
export const MAX_MOMENT_LABEL = 24;

function loadAll(): Record<string, MomentTag[]> {
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return {};
    const j = JSON.parse(raw);
    if (!j || typeof j !== 'object' || Array.isArray(j)) return {};
    const out: Record<string, MomentTag[]> = {};
    for (const k of Object.keys(j)) {
      if (Array.isArray(j[k])) out[k] = j[k].filter((x: any) => x && typeof x.t === 'number' && typeof x.label === 'string');
    }
    return out;
  } catch { return {}; }
}

function saveAll(m: Record<string, MomentTag[]>): boolean {
  try { localStorage.setItem(KEY, JSON.stringify(m)); return true; }
  catch { return false; } // kuota penuh — data lama tetap ada
}

export function getMoments(id: string): MomentTag[] {
  return loadAll()[id] ?? [];
}

function sanitize(tags: MomentTag[]): MomentTag[] {
  const seen = new Set<number>();
  const out: MomentTag[] = [];
  for (const t of tags) {
    const time = Math.max(0, Math.round(t.t * 10) / 10);
    if (seen.has(time)) continue; // dedup detik yang sama
    seen.add(time);
    out.push({ t: time, label: t.label.trim().slice(0, MAX_MOMENT_LABEL) });
    if (out.length >= MAX_MOMENTS_PER_VIDEO) break;
  }
  out.sort((a, b) => a.t - b.t);
  return out;
}

export function setMoments(id: string, tags: MomentTag[]): boolean {
  const all = loadAll();
  const clean = sanitize(tags);
  if (clean.length) all[id] = clean;
  else delete all[id];
  return saveAll(all);
}

export function addMoment(id: string, t: number, label: string): { ok: true; tags: MomentTag[] } | { ok: false; error: string } {
  const cur = getMoments(id);
  if (cur.length >= MAX_MOMENTS_PER_VIDEO) return { ok: false, error: `Maksimal ${MAX_MOMENTS_PER_VIDEO} tag per video.` };
  const time = Math.max(0, Math.round(t * 10) / 10);
  if (cur.some((m) => m.t === time)) return { ok: false, error: 'Posisi ini sudah ditandai.' };
  const tags = sanitize([...cur, { t: time, label }]);
  if (!setMoments(id, tags)) return { ok: false, error: 'Penyimpanan browser penuh — tag tidak tersimpan.' };
  return { ok: true, tags };
}

export function removeMoment(id: string, t: number): MomentTag[] {
  const tags = getMoments(id).filter((m) => m.t !== t);
  setMoments(id, tags);
  return tags;
}

/** Buang entri untuk foto yang sudah tidak ada — panggil saat galeri dimuat. */
export function pruneMoments(validIds: Iterable<string>): number {
  const all = loadAll();
  const valid = new Set(validIds);
  let removed = 0;
  for (const k of Object.keys(all)) {
    if (!valid.has(k)) { delete all[k]; removed++; }
  }
  if (removed) saveAll(all);
  return removed;
}

/** 75.4 → "1:15" ; 3675 → "1:01:15" */
export function fmtTs(t: number): string {
  const s = Math.max(0, Math.floor(t));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  const mm = h ? String(m).padStart(2, '0') : String(m);
  return `${h ? h + ':' : ''}${mm}:${String(sec).padStart(2, '0')}`;
}
