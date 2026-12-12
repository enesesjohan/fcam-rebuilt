import { openDB, type DBSchema, type IDBPDatabase } from 'idb';
import type { ActivityRec, ChildRec, PhotoRec, ProjectRec } from './types';

interface Schema extends DBSchema {
  photos: { key: string; value: PhotoRec; indexes: { byAccount: string } };
  children: { key: string; value: ChildRec; indexes: { byAccount: string } };
  activities: { key: string; value: ActivityRec; indexes: { byAccount: string } }; // warisan rilis lama
  projects: { key: string; value: ProjectRec; indexes: { byAccount: string } };
  blobs: { key: string; value: Blob };
  thumbs: { key: string; value: Blob };
  thumbUse: { key: string; value: number }; // terakhir dipakai (ms) — untuk pemangkasan LRU
}

let dbp: Promise<IDBPDatabase<Schema>> | null = null;
export const getDb = () => (dbp ??= openDB<Schema>('sekolah-lens', 3, {
  upgrade(db, oldVersion) {
    if (oldVersion < 1) {
      db.createObjectStore('photos', { keyPath: 'id' }).createIndex('byAccount', 'accountId');
      db.createObjectStore('children', { keyPath: 'id' }).createIndex('byAccount', 'accountId');
      db.createObjectStore('activities', { keyPath: 'id' }).createIndex('byAccount', 'accountId');
      db.createObjectStore('blobs');
      db.createObjectStore('thumbs');
    }
    if (oldVersion < 2) db.createObjectStore('projects', { keyPath: 'id' }).createIndex('byAccount', 'accountId');
    if (oldVersion < 3) db.createObjectStore('thumbUse');
  },
}));

const bus = new EventTarget();
export const emitChange = () => bus.dispatchEvent(new Event('change'));
export function onChange(fn: () => void) { bus.addEventListener('change', fn); return () => bus.removeEventListener('change', fn); }

export async function putPhoto(r: PhotoRec) { await (await getDb()).put('photos', r); emitChange(); }
export async function getPhoto(id: string) { return (await getDb()).get('photos', id); }
export async function listPhotos(accountId: string) {
  const all = await (await getDb()).getAllFromIndex('photos', 'byAccount', accountId);
  return all.sort((a, b) => b.capturedAt - a.capturedAt);
}
export async function putThumb(id: string, b: Blob) { await (await getDb()).put('thumbs', b, id); }
export async function getThumb(id: string) { return (await getDb()).get('thumbs', id); }

export async function putChild(c: ChildRec) { await (await getDb()).put('children', c); emitChange(); }
export async function listChildren(accountId: string) { return (await getDb()).getAllFromIndex('children', 'byAccount', accountId); }
export async function deleteChild(id: string) { await (await getDb()).delete('children', id); emitChange(); }
export async function putActivity(a: ActivityRec) { await (await getDb()).put('activities', a); emitChange(); }
export async function listActivities(accountId: string) { return (await getDb()).getAllFromIndex('activities', 'byAccount', accountId); }
export async function deleteActivity(id: string) { await (await getDb()).delete('activities', id); emitChange(); }
export async function putProject(p: ProjectRec) { await (await getDb()).put('projects', p); emitChange(); }
export async function listProjects(accountId: string) { return (await getDb()).getAllFromIndex('projects', 'byAccount', accountId); }
export async function deleteProject(id: string) { await (await getDb()).delete('projects', id); emitChange(); }

// ---- Cache thumbnail pintar (LRU) ----
export async function touchThumbUse(id: string, at = Date.now()) {
  try { await (await getDb()).put('thumbUse', at, id); } catch { /* */ }
}

/** Buang thumbnail yang paling lama tidak dipakai bila melebihi batas. Aman: bisa dibuat ulang. */
export async function pruneThumbs(max = 3000): Promise<number> {
  try {
    const db = await getDb();
    const keys = await db.getAllKeys('thumbs');
    if (keys.length <= max) return 0;
    // Waktu terakhir dipakai dibaca satu per satu (cara standar pustaka idb).
    const at = new Map<string, number>();
    for (const k of await db.getAllKeys('thumbUse')) {
      const v = await db.get('thumbUse', k);
      if (typeof v === 'number') at.set(String(k), v);
    }
    const items = keys.map((k) => ({ k: String(k), at: at.get(String(k)) ?? 0 })).sort((a, b) => a.at - b.at);
    const toDelete = items.slice(0, keys.length - max);
    const tx = db.transaction(['thumbs', 'thumbUse'], 'readwrite');
    for (const it of toDelete) {
      void tx.objectStore('thumbs').delete(it.k);
      void tx.objectStore('thumbUse').delete(it.k);
    }
    await tx.done;
    return toDelete.length;
  } catch { return 0; }
}
