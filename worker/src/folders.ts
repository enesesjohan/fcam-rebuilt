// R22: Folder galeri — organisasi foto di sisi staf (album berbagi R17 tetap
// terpisah: folder = meja kerja pribadi, album = tautan publik).
// Konvensi: photos.folder_id NULL = foto di galeri akar; folders.parent_id ''
// = folder akar. Menghapus folder TIDAK menghapus foto — isinya naik ke
// induk folder yang dihapus. Perubahan folder foto ikut tersinkron antar
// perangkat lewat trigger photo_changes (UPDATE photos menyalakan trigger).
import { requireAuth, requireWriteAuth } from './auth'; // R63: + requireWriteAuth (gerbang perangkat)
import { HttpError, audit, json, now, readJson, route, uuid } from './util';
import type { Env } from './env';
import { isUuid, nameKey } from '../../shared/validation';

const MAX_DEPTH = 8; // kedalaman maksimal folder bersarang
const MAX_MOVE = 500; // foto maksimal per permintaan pindah
const CHUNK = 90; // D1 membatasi jumlah parameter per statement (aman < 100)
const MAX_NOTE = 280; // R59: catatan folder — cermin klien (src/lib/folders.ts MAX_FOLDER_NOTE)

type R = { ok: true; value: string } | { ok: false; error: string };

function validateFolderName(raw: unknown): R {
  if (typeof raw !== 'string') return { ok: false, error: 'Nama folder wajib diisi.' };
  const v = raw.normalize('NFC').replace(/\s+/g, ' ').trim();
  if (v.length < 1) return { ok: false, error: 'Nama folder wajib diisi.' };
  if (v.length > 60) return { ok: false, error: 'Nama folder maksimal 60 karakter.' };
  if (/[\u0000-\u001f\u007f<>]/.test(v)) return { ok: false, error: 'Nama folder berisi karakter tidak valid.' };
  return { ok: true, value: v };
}

/** R59: validasi catatan folder — teks bebas maks 280 karakter; baris baru
 *  diizinkan, karakter kendali lain dibuang; string kosong = hapus catatan. */
function validateFolderNote(raw: unknown): R {
  if (typeof raw !== 'string') return { ok: false, error: 'Catatan folder tidak valid.' };
  const v = raw.normalize('NFC').replace(/[\u0000-\u0009\u000b-\u001f\u007f]/g, '').trim();
  if (v.length > MAX_NOTE) return { ok: false, error: 'Catatan folder maksimal 280 karakter.' };
  return { ok: true, value: v };
}

/** Rantai leluhur folder (folder akar = []). Berhenti jujur bila siklus/tak wajar. */
async function parentChain(env: Env, accountId: string, folderId: string): Promise<string[]> {
  const chain: string[] = [];
  let cur = folderId;
  for (let hop = 0; cur && cur !== ''; hop++) {
    if (hop > MAX_DEPTH + 2) throw new HttpError(400, 'folder_cycle', 'Struktur folder tidak wajar (mungkin siklus).');
    const row = await env.DB.prepare('SELECT parent_id AS p FROM folders WHERE account_id=?1 AND id=?2')
      .bind(accountId, cur).first<{ p: string }>();
    if (!row) throw new HttpError(404, 'folder_not_found', 'Folder tidak ditemukan.');
    const p = row.p ?? '';
    if (p === '') break;
    chain.push(p);
    cur = p;
  }
  return chain;
}

const SEL = 'SELECT id,name,parent_id AS parentId,created_at AS createdAt,note AS note FROM folders';

export const folderRoutes = [
  route('GET', '/api/folders', async (c) => {
    const a = await requireAuth(c);
    const r = await c.env.DB.prepare(
      "SELECT f.id AS id, f.name AS name, f.parent_id AS parentId, f.created_at AS createdAt, f.note AS note, " +
      '(SELECT COUNT(*) FROM photos p WHERE p.account_id=f.account_id AND p.folder_id=f.id) AS photoCount ' +
      'FROM folders f WHERE f.account_id=?1 ORDER BY f.name_key LIMIT 2000',
    ).bind(a.id).all();
    return json({ folders: r.results });
  }),

  route('POST', '/api/folders', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ name?: unknown; parentId?: unknown }>(c.req);
    const n = validateFolderName(b.name);
    if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
    let parent = '';
    if (b.parentId != null && b.parentId !== '') {
      if (!isUuid(b.parentId)) throw new HttpError(400, 'invalid_parent', 'Folder induk tidak valid.');
      parent = b.parentId;
      const d = (await parentChain(c.env, a.id, parent)).length; // 404 bila induk tak ada
      if (d + 1 > MAX_DEPTH) throw new HttpError(400, 'folder_too_deep', 'Folder sudah berada di kedalaman maksimal (8 tingkat).');
    }
    const id = uuid();
    const t = now();
    await c.env.DB.prepare(
      'INSERT INTO folders(id,account_id,name,name_key,parent_id,created_at,updated_at) VALUES(?1,?2,?3,?4,?5,?6,?6) ' +
      'ON CONFLICT(account_id,parent_id,name_key) DO NOTHING',
    ).bind(id, a.id, n.value, nameKey(n.value), parent, t).run();
    const row = await c.env.DB.prepare(SEL + ' WHERE account_id=?1 AND parent_id=?2 AND name_key=?3')
      .bind(a.id, parent, nameKey(n.value)).first();
    if (!row) throw new HttpError(500, 'insert_failed', 'Folder gagal dibuat. Coba lagi.');
    await audit(c.env, a.id, 'folder_create', n.value.slice(0, 60));
    return json({ folder: row }, 201);
  }),

  route('PATCH', '/api/folders/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    if (!isUuid(c.params.id)) throw new HttpError(400, 'invalid_id', 'ID folder tidak valid.');
    const cur = await c.env.DB.prepare('SELECT id,name,parent_id AS p,note AS n FROM folders WHERE account_id=?1 AND id=?2')
      .bind(a.id, c.params.id).first<{ id: string; name: string; p: string; n: string }>();
    if (!cur) throw new HttpError(404, 'not_found', 'Folder tidak ditemukan.');
    const b = await readJson<{ name?: unknown; parentId?: unknown; note?: unknown }>(c.req);
    const hasName = Object.prototype.hasOwnProperty.call(b, 'name') && b.name != null;
    const hasParent = Object.prototype.hasOwnProperty.call(b, 'parentId');
    const hasNote = Object.prototype.hasOwnProperty.call(b, 'note') && typeof b.note === 'string'; // R59
    if (!hasName && !hasParent && !hasNote) throw new HttpError(400, 'empty_update', 'Tidak ada yang diubah.');
    let newName = cur.name;
    let newKey = nameKey(cur.name);
    let newParent = cur.p;
    let newNote = cur.n ?? ''; // R59: '' = tanpa catatan (kolom NOT NULL DEFAULT '')
    if (hasName) {
      const n = validateFolderName(b.name);
      if (!n.ok) throw new HttpError(400, 'invalid_name', n.error);
      newName = n.value;
      newKey = nameKey(n.value);
    }
    if (hasParent) {
      const pv = b.parentId;
      if (pv == null || pv === '') {
        newParent = '';
      } else {
        if (!isUuid(pv)) throw new HttpError(400, 'invalid_parent', 'Folder induk tidak valid.');
        if (pv === cur.id) throw new HttpError(400, 'folder_cycle', 'Folder tidak bisa menjadi induk dirinya sendiri.');
        if ((await parentChain(c.env, a.id, pv)).includes(cur.id))
          throw new HttpError(400, 'folder_cycle', 'Tidak bisa memindahkan folder ke dalam dirinya sendiri.');
        if ((await parentChain(c.env, a.id, pv)).length + 1 > MAX_DEPTH)
          throw new HttpError(400, 'folder_too_deep', 'Folder sudah berada di kedalaman maksimal (8 tingkat).');
        newParent = pv;
      }
    }
    if (hasNote) { // R59: catatan folder ('' = hapus)
      const n = validateFolderNote(b.note);
      if (!n.ok) throw new HttpError(400, 'invalid_note', n.error);
      newNote = n.value;
    }
    let res;
    try {
      res = await c.env.DB.prepare('UPDATE folders SET name=?1,name_key=?2,parent_id=?3,note=?4,updated_at=?5 WHERE account_id=?6 AND id=?7')
        .bind(newName, newKey, newParent, newNote, now(), a.id, cur.id).run();
    } catch (e) {
      const msg = String((e as Error)?.message || e);
      if (/UNIQUE/i.test(msg)) throw new HttpError(409, 'folder_exists', 'Sudah ada folder dengan nama itu di lokasi tujuan.');
      throw e;
    }
    if (!res.meta.changes) throw new HttpError(404, 'not_found', 'Folder tidak ditemukan.');
    // R59: peristiwa audit mengikuti perubahan dominan (pindah > nama > catatan)
    const ev = hasParent ? 'folder_move' : hasName ? 'folder_rename' : 'folder_note';
    const det = hasParent || hasName ? newName.slice(0, 60) : (newNote ? 'catatan: ' + newNote.slice(0, 50) : 'catatan dihapus');
    await audit(c.env, a.id, ev, det);
    const row = await c.env.DB.prepare(SEL + ' WHERE account_id=?1 AND id=?2').bind(a.id, cur.id).first();
    return json({ folder: row });
  }),

  route('DELETE', '/api/folders/:id', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    if (!isUuid(c.params.id)) throw new HttpError(400, 'invalid_id', 'ID folder tidak valid.');
    const cur = await c.env.DB.prepare('SELECT id,parent_id AS p FROM folders WHERE account_id=?1 AND id=?2')
      .bind(a.id, c.params.id).first<{ id: string; p: string }>();
    if (!cur) throw new HttpError(404, 'not_found', 'Folder tidak ditemukan.');
    const t = now();
    const up = cur.p ?? ''; // isi naik ke induk folder yang dihapus
    const cnt = await c.env.DB.prepare('SELECT COUNT(*) AS n FROM photos WHERE account_id=?1 AND folder_id=?2')
      .bind(a.id, cur.id).first<{ n: number }>();
    try {
      await c.env.DB.batch([
        c.env.DB.prepare("UPDATE photos SET folder_id=NULLIF(?1,''),updated_at=?2,version=version+1 WHERE account_id=?3 AND folder_id=?4")
          .bind(up, t, a.id, cur.id),
        c.env.DB.prepare('UPDATE folders SET parent_id=?1,updated_at=?2 WHERE account_id=?3 AND parent_id=?4')
          .bind(up, t, a.id, cur.id),
        c.env.DB.prepare('DELETE FROM folders WHERE account_id=?1 AND id=?2').bind(a.id, cur.id),
      ]);
    } catch (e) {
      const msg = String((e as Error)?.message || e);
      if (/UNIQUE/i.test(msg))
        throw new HttpError(409, 'folder_exists', 'Sudah ada folder dengan nama yang sama di lokasi tujuan. Ubah nama dulu.');
      throw e;
    }
    await audit(c.env, a.id, 'folder_delete', 'naik=' + (up === '' ? 'akar' : up));
    return json({ ok: true, movedPhotos: cnt?.n ?? 0 });
  }),

  // Pindah banyak foto sekaligus (folderId null / '' = kembalikan ke galeri akar).
  route('POST', '/api/folders/move-photos', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ photoIds?: unknown; folderId?: unknown }>(c.req);
    if (!Array.isArray(b.photoIds) || b.photoIds.length === 0)
      throw new HttpError(400, 'invalid_photos', 'Pilih foto yang ingin dipindah.');
    const list = b.photoIds as unknown[];
    if (list.length > MAX_MOVE) throw new HttpError(400, 'too_many', 'Maksimal 500 foto per pemindahan.');
    if (list.some((x) => !isUuid(x))) throw new HttpError(400, 'invalid_photos', 'Ada ID foto yang tidak valid.');
    const ids = Array.from(new Set(list.filter((x): x is string => isUuid(x))));
    let target: string | null = null;
    if (b.folderId != null && b.folderId !== '') {
      if (!isUuid(b.folderId)) throw new HttpError(400, 'invalid_folder', 'Folder tujuan tidak valid.');
      const f = await c.env.DB.prepare('SELECT id FROM folders WHERE account_id=?1 AND id=?2')
        .bind(a.id, b.folderId).first();
      if (!f) throw new HttpError(404, 'folder_not_found', 'Folder tujuan tidak ditemukan.');
      target = b.folderId;
    }
    const t = now();
    const stmts = [];
    for (let i = 0; i < ids.length; i += CHUNK) {
      const part = ids.slice(i, i + CHUNK);
      const ph = part.map((_, j) => '?' + (j + 4)).join(',');
      stmts.push(c.env.DB.prepare(
        'UPDATE photos SET folder_id=?1,updated_at=?2,version=version+1 ' +
        'WHERE account_id=?3 AND folder_id IS NOT ?1 AND id IN (' + ph + ')',
      ).bind(target, t, a.id, ...part));
    }
    const results = await c.env.DB.batch(stmts);
    let moved = 0;
    for (const r of results) moved += Number(r.meta && r.meta.changes ? r.meta.changes : 0);
    await audit(c.env, a.id, 'photos_move', (target ?? 'akar') + ' n=' + moved);
    return json({ ok: true, moved });
  }),
];
