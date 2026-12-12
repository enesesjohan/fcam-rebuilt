import { requireAuth, requireWriteAuth } from './auth'; // R63: + requireWriteAuth (gerbang perangkat)
import { HttpError, json, now, readJson, route, uuid } from './util';

const TTL = 60_000; // perintah hangus setelah 1 menit tak terpakai
const PRECAP_MAX = 180_000; // R53: pratinjau jepretan maks 180 KB (data URL, di bawah batas readJson)

export const shutterRoutes = [
  // Kirim perintah jepret ke perangkat dalam mode Remote (workspace ini).
  // Hanya satu perintah menunggu: perintah baru MENGGANTIKAN yang lama (anti penumpukan).
  // R53: boleh membawa data form Ruang Kendali (nama anak + kelas + kegiatan)
  //      dari laptop; HP memakainya untuk satu jepretan itu. Tanpa data =
  //      perilaku lama (setelan pra-jepret di HP tidak tersentuh).
  //      Balas dengan id perintah agar laptop bisa mem-poll pratinjau (precap).
  route('POST', '/api/shutter', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ childName?: string; childClass?: string; activity?: string }>(c.req);
    const childName = typeof b.childName === 'string' ? b.childName.slice(0, 120) : null;
    const childClass = typeof b.childClass === 'string' ? b.childClass.slice(0, 60) : null;
    const activity = typeof b.activity === 'string' ? b.activity.slice(0, 160) : null;
    const id = uuid();
    await c.env.DB.batch([
      c.env.DB.prepare('DELETE FROM shutter_commands WHERE account_id=?1').bind(a.id),
      c.env.DB.prepare(
        'INSERT INTO shutter_commands(id,account_id,child_name,child_class,activity,created_at,expires_at) VALUES(?1,?2,?3,?4,?5,?6,?7)',
      ).bind(id, a.id, childName, childClass, activity, now(), now() + TTL),
    ]);
    return json({ ok: true, id });
  }),

  // Dipoll perangkat Remote. Sekali konsumsi: pembaca pertama yang mendapatkannya.
  // R53: bawa id perintah (untuk melampirkan precap) + data form bila ada
  //      (null = perintah dari jalur lama, preset HP dipertahankan).
  route('GET', '/api/shutter/pending', async (c) => {
    const a = await requireAuth(c);
    const row = await c.env.DB.prepare(
      'SELECT id,child_name,child_class,activity FROM shutter_commands WHERE account_id=?1 AND taken=0 AND expires_at>?2 ORDER BY created_at DESC LIMIT 1',
    ).bind(a.id, now()).first<{ id: string; child_name: string | null; child_class: string | null; activity: string | null }>();
    if (!row) return json({ pending: false });
    const r = await c.env.DB.prepare('UPDATE shutter_commands SET taken=1 WHERE id=?1 AND taken=0').bind(row.id).run();
    if (r.meta.changes === 0) return json({ pending: false });
    return json({ pending: true, id: row.id, childName: row.child_name, childClass: row.child_class, activity: row.activity });
  }),

  // R53: HP melaporkan pratinjau kecil segera setelah memicu jepretan remote,
  // menempel pada baris perintah yang sama (id dari /api/shutter/pending).
  route('POST', '/api/shutter/precap', async (c) => {
    const a = await requireWriteAuth(c); // R63: gerbang perangkat
    const b = await readJson<{ id?: string; data?: string }>(c.req);
    const id = typeof b.id === 'string' ? b.id : '';
    const data = typeof b.data === 'string' ? b.data : '';
    if (!id || !data.startsWith('data:image/') || data.length > PRECAP_MAX)
      throw new HttpError(400, 'invalid_precap', 'Pratinjau tidak valid (data URL gambar, maks 180 KB).');
    const r = await c.env.DB.prepare('UPDATE shutter_commands SET precap=?3 WHERE id=?1 AND account_id=?2')
      .bind(id, a.id, data).run();
    return json({ ok: true, matched: r.meta.changes > 0 });
  }),

  // R53: laptop mem-poll pratinjau hasil jepretannya (kosong = HP belum melaporkan).
  route('GET', '/api/shutter/precap', async (c) => {
    const a = await requireAuth(c);
    const id = c.url.searchParams.get('id') ?? '';
    if (!id) throw new HttpError(400, 'invalid_id', 'Parameter id wajib.');
    const row = await c.env.DB.prepare('SELECT precap FROM shutter_commands WHERE id=?1 AND account_id=?2')
      .bind(id, a.id).first<{ precap: string }>();
    return json({ precap: row?.precap ?? '' });
  }),
];
