import { useMemo, useState } from 'react';
import { editDistance, nameKey, validateName, type ProjectType } from '../../shared/validation';
import { MAX_EXTRA_NAMES } from '../../shared/validation';
import type { ChildRec, ProjectRec } from '../lib/types';
import { loadPreCapHist, rememberPreCap, type PreCapHist } from '../lib/precaphist'; // R50: Pakai lagi (riwayat per perangkat)

/**
 * R47: FORMULIR BARU "Data anak / Judul kegiatan" — SATU form untuk dua tempat:
 * (a) pra-jepret di layar kamera (persenjataan sebelum memotret), dan
 * (b) mode edit/ulas (menggantikan dua tab R38 — semua isian tampil sekaligus).
 * Satu halaman: nama anak (multi / foto bersama) + kelas + project + catatan.
 * R49: JUDUL KEGIATAN WAJIB — nama kegiatan tidak boleh kosong, termasuk mode
 * dokumentasi umum (yang memang melewatkan nama anak). Permintaan lapangan:
 * "Kegiatan / Dokumentasi Umum harus tetap diminta user untuk menentukan nama
 * kegiatannya — jangan dibiarkan kosong".
 * R50: PAKAI LAGI — 20 isian terakhir di perangkat ini tampil sebagai chip di
 * atas form; satu ketuk mengisi ulang seluruh form (nama + kelas + kegiatan +
 * catatan). Riwayat hanya di perangkat ini (tidak diunggah).
 */
export interface PreCapValue { names: string[]; className: string; activityName: string; note: string }

interface P {
  roster: ChildRec[];
  projects: ProjectRec[];
  initial: PreCapValue;
  submitLabel: string;
  cancelLabel?: string;
  busy?: boolean;
  err?: string;
  projectLimited?: boolean;
  onSubmit: (v: PreCapValue) => void;
  onCancel?: () => void;
}

export function PreCapForm({ roster, projects, initial, submitLabel, cancelLabel, busy, err, projectLimited, onSubmit, onCancel }: P) {
  const names0 = initial.names.filter(Boolean);
  const [first, setFirst] = useState(names0[0] ?? '');
  const [extras, setExtras] = useState<string[]>(names0.slice(1));
  const [cls, setCls] = useState(initial.className);
  const [act, setAct] = useState(initial.activityName);
  const [note, setNote] = useState(initial.note);
  const [focus, setFocus] = useState(false);
  const [addName, setAddName] = useState('');
  const [addFocus, setAddFocus] = useState(false);
  // R50: riwayat "Pakai lagi" (per perangkat; terisi ulang setiap submit).
  const [hist, setHist] = useState<PreCapHist[]>(() => loadPreCapHist());

  const ptype: ProjectType = projects.find((p) => p.name === act)?.type || 'per_anak';
  const isUmum = ptype === 'umum';
  const showNote = ptype === 'per_anak_catatan' || isUmum;

  const q = nameKey(first);
  const suggestions = useMemo(() => {
    const list = [...roster].sort((a, b) => b.lastUsedAt - a.lastUsedAt);
    const f = q ? list.filter((c) => nameKey(c.name).includes(q)) : list;
    return f.slice(0, 6);
  }, [roster, q]);
  const exact = roster.find((c) => nameKey(c.name) === q);
  const similar = !exact && q.length >= 3 ? roster.find((c) => editDistance(nameKey(c.name), q) <= 1) : undefined;
  const vname = validateName(first);

  const picked = useMemo(() => new Set([q, ...extras.map(nameKey)].filter(Boolean)), [q, extras]);
  const addSuggestions = useMemo(() => {
    const list = [...roster].sort((a, b) => b.lastUsedAt - a.lastUsedAt)
      .filter((c) => !picked.has(nameKey(c.name)));
    const k = nameKey(addName);
    const f = k ? list.filter((c) => nameKey(c.name).includes(k)) : list;
    return f.slice(0, 6);
  }, [roster, addName, picked]);
  const addV = validateName(addName);
  const addDup = picked.has(nameKey(addName));

  const extraBad = extras.find((n) => !validateName(n).ok);

  // R49: judul kegiatan (project) WAJIB — di semua mode, termasuk dokumentasi umum.
  const actOk = act.trim().length > 0;
  const valid = actOk && (isUmum ? true : vname.ok && !extraBad);

  function addExtra(name: string) {
    const v = validateName(name);
    if (!v.ok || picked.has(nameKey(v.value)) || extras.length >= MAX_EXTRA_NAMES) return;
    setExtras((x) => [...x, v.value]);
    setAddName('');
  }

  function applyHist(h: PreCapHist) {
    setFirst(h.names[0] ?? '');
    setExtras(h.names.slice(1));
    setCls(h.className);
    setAct(h.activityName);
    setNote(h.note);
  }

  function submit() {
    if (!valid || busy) return;
    const v = {
      names: isUmum ? [] : [first, ...extras].filter(Boolean),
      className: isUmum ? '' : cls,
      activityName: act,
      note,
    };
    setHist(rememberPreCap(v)); // R50: catat isian untuk "Pakai lagi" berikutnya
    onSubmit(v);
  }

  const actSuggests = useMemo(() => { // R50: saran kegiatan = project + kegiatan terakhir (unik)
    const out: string[] = [];
    for (const p of projects) if (!out.includes(p.name)) out.push(p.name);
    for (const h of hist) if (!out.includes(h.activityName)) out.push(h.activityName);
    return out;
  }, [projects, hist]);

  return (
    <div className="panel" style={{ marginTop: 12 }}>
      <p className="hint" style={{ margin: '0 0 10px', letterSpacing: '.08em', textTransform: 'uppercase', opacity: 0.75 }}>Data anak</p>
      {hist.length > 0 && (
        <div className="field" style={{ marginBottom: 12 }}>
          <label htmlFor="pc-hist0">Pakai lagi (isian terakhir di perangkat ini)</label>
          <div id="pc-hist0" style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
            {hist.slice(0, 6).map((h) => (
              <button key={`${h.at}-${h.activityName}`} className="chip" style={{ maxWidth: 'none' }}
                title={`Isi ulang: ${[h.names.join(', '), h.className].filter(Boolean).join(' · ') || 'dokumentasi umum'}${h.note ? ` — ${h.note}` : ''}`}
                onClick={() => applyHist(h)}>
                {h.activityName.length > 20 ? `${h.activityName.slice(0, 19)}…` : h.activityName}{h.names[0] ? ` · ${h.names[0]}` : ''}
              </button>
            ))}
          </div>
          <p className="hint">Ketuk untuk mengisi form sekaligus. Riwayat hanya tersimpan di perangkat ini (maks. 20).</p>
        </div>
      )}
      {!isUmum ? (<>
        <div className="field">
          <label htmlFor="pc-name">Nama anak</label>
          <input id="pc-name" className="input big" value={first} autoComplete="off" enterKeyHint="done"
            onChange={(e) => setFirst(e.target.value)} onFocus={() => setFocus(true)} onBlur={() => setTimeout(() => setFocus(false), 150)} placeholder="Ketik atau pilih nama" />
          {focus && suggestions.length > 0 && !exact && (
            <div className="suggest">
              {suggestions.map((c) => (
                <button key={c.id} onMouseDown={(e) => e.preventDefault()} onClick={() => { setFirst(c.name); if (c.className && !cls) setCls(c.className); }}>
                  <span>{c.name}</span><span className="dim">{c.className}</span>
                </button>
              ))}
            </div>
          )}
          {similar && <p className="hint">Mirip dengan <button className="chip" onClick={() => { setFirst(similar.name); if (similar.className && !cls) setCls(similar.className); }}>{similar.name}</button> — pakai nama ini?</p>}
          {first && !valid && <p className="err-text">{vname.ok ? '' : vname.error}</p>}
          {valid && first && !exact && <p className="hint">Nama baru akan ditambahkan ke daftar.</p>}
        </div>

        {extras.length > 0 && (
          <div className="field">
            <label>Anak lain dalam foto ini ({extras.length})</label>
            <div style={{ display: 'flex', flexWrap: 'wrap', gap: 6 }}>
              {extras.map((n, i) => (
                <button key={n + i} className="chip sel" style={{ maxWidth: 'none' }} title={n}
                  onClick={() => setExtras((x) => x.filter((_, j) => j !== i))}>{n} ✕</button>
              ))}
            </div>
            <p className="hint">Ketuk nama untuk melepas. Nama file memakai gabungan semua nama.</p>
          </div>
        )}

        <div className="field">
          <label htmlFor="pc-add">{extras.length >= MAX_EXTRA_NAMES ? `Maksimal ${MAX_EXTRA_NAMES + 1} nama anak` : 'Tambah anak lain (foto bersama — opsional)'}</label>
          <input id="pc-add" className="input" value={addName} autoComplete="off" enterKeyHint="done" disabled={extras.length >= MAX_EXTRA_NAMES}
            onChange={(e) => setAddName(e.target.value)} onFocus={() => setAddFocus(true)} onBlur={() => setTimeout(() => setAddFocus(false), 150)}
            onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); addExtra(addName); } }}
            placeholder={extras.length >= MAX_EXTRA_NAMES ? '— penuh —' : 'Ketik nama, Enter untuk menambah'} />
          {addFocus && addName && addSuggestions.length > 0 && (
            <div className="suggest">
              {addSuggestions.map((c) => (
                <button key={c.id} onMouseDown={(e) => e.preventDefault()} onClick={() => addExtra(c.name)}>
                  <span>{c.name}</span><span className="dim">{c.className}</span>
                </button>
              ))}
            </div>
          )}
          {addName && addDup && <p className="hint">Nama itu sudah terpilih di foto ini.</p>}
          {addName && !addDup && !addV.ok && addV.error && <p className="err-text">{addV.error}</p>}
        </div>

        <div className="field"><label htmlFor="pc-cls">Kelas (opsional)</label>
          <input id="pc-cls" className="input" value={cls} onChange={(e) => setCls(e.target.value)} placeholder="6A" /></div>
      </>) : (
        <p className="hint" style={{ marginBottom: 12 }}>Project dokumentasi umum — tanpa nama anak. Semua isian nama dilewati; nama kegiatan tetap wajib.</p>
      )}

      <p className="hint" style={{ margin: '14px 0 10px', letterSpacing: '.08em', textTransform: 'uppercase', opacity: 0.75 }}>Judul kegiatan</p>
      <div className="field"><label htmlFor="pc-act">Nama kegiatan (wajib)</label>
        <input id="pc-act" className="input" list="pc-acts" value={act} onChange={(e) => setAct(e.target.value)} placeholder="cth: Kegiatan Air" />
        <datalist id="pc-acts">{actSuggests.map((n) => <option key={n} value={n} />)}</datalist>
        {!actOk && <p className="err-text">Judul kegiatan wajib diisi — ketik nama kegiatan atau pilih dari daftar. Tidak boleh kosong.</p>}
        {projectLimited && <p className="hint">Perangkat ini dibatasi admin — hanya project yang diizinkan yang bisa dipakai.</p>}</div>
      {showNote && (
        <div className="field"><label htmlFor="pc-note">{isUmum ? 'Judul / keterangan (opsional)' : 'Catatan (mis. cita-cita)'}</label>
          <input id="pc-note" className="input" value={note} maxLength={200} onChange={(e) => setNote(e.target.value)}
            placeholder={isUmum ? 'cth: Upacara 17 Agustus' : 'cth: Ingin jadi pilot'} /></div>
      )}
      {err && <p className="err-text" role="alert">{err}</p>}
      <div style={{ display: 'flex', gap: 8, marginTop: 4 }}>
        {onCancel && <button className="btn" onClick={onCancel} disabled={busy}>{cancelLabel ?? 'Batal'}</button>}
        <button className="btn primary" style={{ flex: 1 }} disabled={!valid || busy} onClick={submit}>{submitLabel}</button>
      </div>
    </div>
  );
}
