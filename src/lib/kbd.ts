// R62: KEYBOARD DALAM APLIKASI — QWERTY + angka + simbol dasar.
// Masalah (permintaan user, fitur 5/5): keyboard bawaan Android menyusutkan
// viewport saat muncul -> seluruh UI bergeser/loncat saat mengetik — terasa
// "web", bukan aplikasi terpasang.
// Solusi: inputmode="none" pada semua kolom isian (keyboard OS TIDAK muncul)
// + papan tombol sendiri yang MELAYANG DI ATAS layar (position:fixed, z 90)
// -> viewport NOL perubahan; UI diam sempurna selama mengetik.
//
// KEPUTUSAN DESAIN (analisa batch 6a/6b, disetujui):
//  - Hanya perangkat sentuh (pointer: coarse = HP/tablet). PC/laptop tetap
//    memakai keyboard fisik — nol perubahan di desktop; ketikan keyboard
//    fisik/bluetooth di HP tetap jalan (inputmode=none tak memblokirnya).
//  - Dua papan: TEKS (QWERTY huruf + 123 angka + #+= simbol dasar + shift
//    sekali/kunci-kaps) dan PIN (papan angka besar utk kolom PIN/kuota).
//  - Pemasangan TERPUSAT di main.tsx — TANPA menyentuh layar mana pun:
//    sapuan DOM + MutationObserver menandai semua input/textarea
//    inputmode="none" (aslinya disimpan di data-kbd-om). Fokus masuk kolom
//    -> papan muncul; fokus pindah/keluar -> papan sembunyi.
//  - Nilai TETAP di elemen asli (bukan state ganda): tiap ketukan menulis
//    lewat setter ASLI prototype .value lalu event 'input' menggelembung ->
//    React onChange tetap menyala (pola "native setter" utk controlled
//    input); caret diletakkan di posisi sisipan.
//  - ↵ = Enter (dialog OK / tambah anak / buat proyek tetap jalan lewat
//    keydown sintetis; textarea = baris baru). "Selesai" = tutup papan +
//    lepas fokus. ⌫ ditahan = hapus berulang.
//  - Batas maxLength & sifat numerik kolom PIN (saring [0-9.]) dipatuhi
//    seperti ketikan biasa; autoCapitalize="characters" (kode workspace)
//    -> papan mulai terkunci huruf besar.
//  - Admin (admin.html) TIDAK dipasangi sengaja (PC-first) — bisa ditambah
//    kemudian bila diminta.
// Arbitrase gesture R61: tombol papan memakai touch-action:manipulation +
// preventDefault pointerdown -> tidak bentrok dgn larangan pinch halaman.

// ============================ BAGIAN MURNI (teruji) ============================

export type Shift = 'off' | 'once' | 'lock';
export type Layout = 'abc' | '123' | 'sym';
export type Kind = 'text' | 'pin';

/** Deskripsi kolom isian sebelum dinetralkan (dibaca dari atribut asli). */
export interface FieldDesc {
  tagName?: string;
  type?: string;
  inputMode?: string;
  autoCapitalize?: string;
}

export interface Sel { start: number; end: number }

/** Tipe <input> yang BUKAN isian teks (tak boleh diberi inputmode=none / papan). */
const INPUT_NON_TEKS = new Set([
  'checkbox', 'radio', 'file', 'range', 'hidden',
  'button', 'submit', 'reset', 'image', 'color',
  'date', 'month', 'week', 'time', 'datetime-local', // R98: pemilih native, bukan papan teks
]);

/** Apakah elemen ini kolom isian teks (input teks / textarea)? Murni. */
export function isTextEntryEl(el: FieldDesc | null | undefined): boolean {
  if (!el) return false;
  const tag = String(el.tagName ?? '').toUpperCase();
  if (tag === 'TEXTAREA') return true;
  if (tag !== 'INPUT') return false;
  const t = String(el.type ?? 'text').toLowerCase();
  return !INPUT_NON_TEKS.has(t);
}

/** Jenis papan utk kolom: numerik (inputmode numeric/tel/decimal) -> PIN;
 *  selain itu -> TEKS penuh. (Semua kolom PIN app ini numerik.) */
export function fieldKind(d: FieldDesc): Kind {
  const im = String(d.inputMode ?? '').toLowerCase();
  const ty = String(d.type ?? 'text').toLowerCase();
  const numerik = im === 'numeric' || im === 'tel' || im === 'decimal' || ty === 'tel';
  return numerik ? 'pin' : 'text';
}

/** Shift awal: autoCapitalize="characters" (kode workspace) -> kunci besar. */
export function initialShift(d: FieldDesc): Shift {
  return String(d.autoCapitalize ?? '').toLowerCase() === 'characters' ? 'lock' : 'off';
}

/** Apakah elemen adalah <textarea> (↵ = baris baru, bukan Enter)? */
export function isTextArea(el: { tagName?: string }): boolean {
  return String(el.tagName ?? '').toUpperCase() === 'TEXTAREA';
}

/** Sisipkan teks pada posisi caret (ganti seleksi bila ada), hormati
 *  maxLength (muat = max − kepala − ekor) & sisa charset. Murni. */
export function insertText(
  value: string, sel: Sel, text: string,
  opts?: { max?: number; charset?: RegExp },
): { value: string; caret: number } {
  const charset = opts?.charset;
  const t = charset ? Array.from(text).filter((ch) => charset.test(ch)).join('') : text;
  if (!t) return { value, caret: sel.start };
  const kepala = value.slice(0, sel.start);
  const ekor = value.slice(sel.end);
  const max = opts?.max && opts.max > 0 ? opts.max : Infinity;
  const muat = max - kepala.length - ekor.length;
  if (muat <= 0) return { value, caret: sel.start };
  const sisip = t.length > muat ? t.slice(0, muat) : t;
  return { value: kepala + sisip + ekor, caret: sel.start + sisip.length };
}

/** Hapus 1 karakter di kiri caret (atau seluruh seleksi). Murni. */
export function backspace(value: string, sel: Sel): { value: string; caret: number } {
  if (sel.end > sel.start) return { value: value.slice(0, sel.start) + value.slice(sel.end), caret: sel.start };
  if (sel.start <= 0) return { value, caret: 0 };
  return { value: value.slice(0, sel.start - 1) + value.slice(sel.start), caret: sel.start - 1 };
}

/** Siklus tombol geser: mati -> sekali -> kunci -> mati. */
export function cycleShift(s: Shift): Shift {
  return s === 'off' ? 'once' : s === 'once' ? 'lock' : 'off';
}

/** Terapkan shift ke satu karakter; 'sekali' kembali mati setelahnya. */
export function applyShift(ch: string, s: Shift): { ch: string; next: Shift } {
  return { ch: s === 'off' ? ch.toLowerCase() : ch.toUpperCase(), next: s === 'once' ? 'off' : s };
}

/** Layout berikutnya pada siklus abc -> 123 -> #+= -> abc. */
export function nextLayout(l: Layout): Layout {
  return l === 'abc' ? '123' : l === '123' ? 'sym' : 'abc';
}

/** Label tombol pengalih layout (menunjukkan TUJUAN berikutnya). */
export function layoutLabel(l: Layout): string {
  return l === 'abc' ? 'ABC' : l === '123' ? '123' : '#+=';
}

/** Label tombol geser: ⇧ biasa / ⇪ saat terkunci. */
export function shiftLabel(s: Shift): string {
  return s === 'lock' ? '⇪' : '⇧';
}

/** Karakter yang diizinkan di papan PIN. */
export const PIN_CHARSET = /^[0-9.]$/;

// ---- R98: preferensi papan (tinggi + mode apung; localStorage 'sl.kbdpref') ----
export interface KbdPref { tinggi: 'rendah' | 'normal' | 'tinggi'; apung: boolean }
export function readKbdPref(): KbdPref {
  try {
    const s = typeof localStorage !== 'undefined' ? localStorage.getItem('sl.kbdpref') : null;
    if (s) {
      const j = JSON.parse(s) as Partial<KbdPref>;
      return { tinggi: j.tinggi === 'rendah' || j.tinggi === 'tinggi' ? j.tinggi : 'normal', apung: j.apung === true };
    }
  } catch { /* penyimpanan tak tersedia */ }
  return { tinggi: 'normal', apung: false };
}
export function writeKbdPref(p: KbdPref): void {
  try { if (typeof localStorage !== 'undefined') localStorage.setItem('sl.kbdpref', JSON.stringify(p)); } catch { /* opsional */ }
}

/** Definisi satu tombol: k = aksi/karakter; label tampil; cls kelas CSS. */
export interface KeyDef { k: string; label?: string; cls?: string; lab?: string }
export interface RowDef { cls?: string; keys: KeyDef[] }

const hapus: KeyDef = { k: 'back', label: '⌫', cls: 'mod', lab: 'Hapus' };

/** Baris tombol papan TEKS sesuai layout + keadaan shift. Murni. */
export function textRows(layout: Layout, shift: Shift): RowDef[] {
  const tampil = (c: string): KeyDef => ({ k: c, label: shift === 'off' ? c : c.toUpperCase() });
  const geser: KeyDef = {
    k: 'shift', label: shiftLabel(shift), cls: 'mod' + (shift !== 'off' ? ' on' : ''), lab: 'Huruf besar/kecil',
  };
  const bawah: KeyDef[] = [
    { k: 'layout', label: layoutLabel(nextLayout(layout)), cls: 'mod' },
    { k: 'space', label: 'spasi', cls: 'space', lab: 'Spasi' },
    { k: 'enter', label: '↵', cls: 'go', lab: 'Enter' },
    { k: 'done', label: 'Selesai', cls: 'done' },
  ];
  if (layout === 'abc') {
    return [
      { keys: 'qwertyuiop'.split('').map(tampil) },
      { keys: 'asdfghjkl'.split('').map(tampil) },
      { keys: [geser, ...'zxcvbnm'.split('').map(tampil), hapus] },
      { keys: bawah },
    ];
  }
  if (layout === '123') {
    return [
      { keys: '1234567890'.split('').map(tampil) },
      { keys: ['-','/',':',';','(',')','&','@','"',"'"].map(tampil) },
      { keys: ['.',',','?','!'].map(tampil).concat([hapus]) },
      { keys: bawah },
    ];
  }
  return [
    { keys: ['[',']','{','}','#','%','*','+','=','_'].map(tampil) },
    { keys: ['\\','|','~','<','>','£','€','¥','^'].map(tampil) },
    { keys: ['`','…','—','•'].map(tampil).concat([hapus]) },
    { keys: bawah },
  ];
}

/** Baris tombol papan PIN (angka besar; baris aksi normal). Murni. */
export function pinRows(): RowDef[] {
  const angka = (c: string): KeyDef => ({ k: c });
  return [
    { cls: 'pinr', keys: ['1', '2', '3'].map(angka) },
    { cls: 'pinr', keys: ['4', '5', '6'].map(angka) },
    { cls: 'pinr', keys: ['7', '8', '9'].map(angka) },
    { cls: 'pinr', keys: [angka('.'), angka('0'), { k: 'back', label: '⌫', cls: 'mod', lab: 'Hapus' }] },
    { keys: [
      { k: 'enter', label: '↵', cls: 'go', lab: 'Enter' },
      { k: 'done', label: 'Selesai', cls: 'done' },
    ] },
  ];
}

// ========================= PASANG (DOM; teruji dgn dokumen palsu) =========================

const dipasangPada = new WeakSet<object>();

/**
 * Pasang keyboard aplikasi sekali per dokumen (idempoten). Hanya aktif di
 * perangkat sentuh (pointer coarse). Mengembalikan fungsi bongkar (dipakai
 * uji unit; aplikasi nyata memasang sekali di main.tsx tanpa membongkar).
 */
export function installKbd(
  doc: any = (typeof document !== 'undefined' ? document : (undefined as unknown as Document)),
): () => void {
  if (!doc || typeof doc.addEventListener !== 'function') return () => { /* lingkungan tanpa DOM */ };
  if (dipasangPada.has(doc)) return () => { /* sudah terpasang — jangan dobel */ };
  const view: any = doc.defaultView;
  const mm = view && typeof view.matchMedia === 'function' ? view.matchMedia('(pointer: coarse)') : null;
  if (!mm || !mm.matches) return () => { /* PC: keyboard fisik, nol perubahan */ };
  dipasangPada.add(doc);

  interface Aktif { el: any; kind: Kind; layout: Layout; shift: Shift }
  let aktif: Aktif | null = null;
  let ui: { root: any; grid: any } | null = null;
  let jedaUlang: any = null;
  let intervalUlang: any = null;
  let jedaTutup: any = null; // R100[5]: tunda tutup panel setelah 'Selesai'
  let jedaPasti: any[] = []; // R100[4]: pengecekan ulang posisi setelah animasi

  // R98: terapkan preferensi papan (tinggi/apung) ke elemen root papan.
  const terapkanPrefer = (r: any): void => {
    try {
      const pr = readKbdPref();
      r.className = 'kbd' + (pr.apung ? ' apung' : '') + (pr.tinggi === 'rendah' ? ' t-rendah' : pr.tinggi === 'tinggi' ? ' t-tinggi' : '');
    } catch { /* biarkan bawaan */ }
  };

  // --- netralkan: inputmode="none" (asli disimpan di data-kbd-om) ---
  const netralkan = (el: any): void => {
    // R98: contenteditable juga dinetralkan (keyboard Android tak boleh naik),
    // tapi TIDAK dibuka papan sendiri (nilainya tak bisa ditulis lewat setter).
    const ce = typeof el.getAttribute === 'function' && el.getAttribute('contenteditable') === 'true';
    if (!ce && (!isTextEntryEl(el) || el.disabled || el.readOnly)) return;
    if (typeof el.getAttribute === 'function' && el.getAttribute('inputmode') === 'none') return;
    const asli = typeof el.getAttribute === 'function' ? String(el.getAttribute('inputmode') ?? '') : String(el.inputMode ?? '');
    if (typeof el.setAttribute === 'function') {
      el.setAttribute('data-kbd-om', asli || 'text');
      el.setAttribute('inputmode', 'none');
    }
  };

  const sapu = (ctx: any): void => {
    if (!ctx) return;
    if (ctx.nodeType === 1 || ctx.tagName) netralkan(ctx);
    if (typeof ctx.querySelectorAll === 'function') {
      for (const el of ctx.querySelectorAll('input,textarea')) netralkan(el);
    }
  };

  // --- baca/tulis nilai lewat setter ASLI prototype (pola React-safe) ---
  const bacaSel = (el: any): { value: string; sel: Sel } => {
    const v = String(el.value ?? '');
    const s = typeof el.selectionStart === 'number' ? el.selectionStart : v.length;
    const e = typeof el.selectionEnd === 'number' ? el.selectionEnd : s;
    return { value: v, sel: { start: s, end: e } };
  };

  const tulis = (el: any, v: string, caret: number): void => {
    try {
      const proto = isTextArea(el) && typeof HTMLTextAreaElement !== 'undefined'
        ? HTMLTextAreaElement.prototype
        : typeof HTMLInputElement !== 'undefined' ? HTMLInputElement.prototype : null;
      const d = proto ? Object.getOwnPropertyDescriptor(proto, 'value') : null;
      if (d && d.set) d.set.call(el, v);
      else el.value = v;
    } catch { el.value = v; }
    try { el.dispatchEvent(new Event('input', { bubbles: true })); } catch { /* dokumen palsu */ }
    try { el.setSelectionRange(caret, caret); } catch { /* type=number dsb. */ }
  };

  // --- aksi tombol ---
  const tekan = (k: string): void => {
    if (!aktif) return;
    const el = aktif.el;
    if (!el || el.isConnected === false) { sembunyi(); return; }
    const { value, sel } = bacaSel(el);
    const max = typeof el.maxLength === 'number' && el.maxLength > 0 ? el.maxLength : undefined;
    if (k === 'back') {
      const r = backspace(value, sel);
      tulis(el, r.value, r.caret);
    } else if (k === 'shift') {
      aktif.shift = cycleShift(aktif.shift);
      gambar();
    } else if (k === 'layout') {
      aktif.layout = nextLayout(aktif.layout);
      aktif.shift = 'off';
      gambar();
    } else if (k === 'space') {
      const r = insertText(value, sel, ' ', { max });
      tulis(el, r.value, r.caret);
    } else if (k === 'enter') {
      if (isTextArea(el)) {
        const r = insertText(value, sel, '\n', { max });
        tulis(el, r.value, r.caret);
      } else {
        try {
          el.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', code: 'Enter', bubbles: true, cancelable: true }));
        } catch { /* lingkungan uji */ }
      }
    } else if (k === 'done') {
    const kolom = el; // R100[5]: tunda tutup+blur ±90 ms — klik yang menyusul pointerup tak menembus ke elemen di belakang
    if (jedaTutup) { try { clearTimeout(jedaTutup); } catch { /* */ } }
    jedaTutup = setTimeout(() => { sembunyi(); try { kolom.blur(); } catch { /* opsional */ } }, 90);
    } else if (k) {
      const { ch, next } = applyShift(k, aktif.shift);
      const r = insertText(value, sel, ch, { max, charset: aktif.kind === 'pin' ? PIN_CHARSET : undefined });
      tulis(el, r.value, r.caret);
      if (aktif.shift !== next) { aktif.shift = next; gambar(); }
    }
    if (k && view && view.navigator && typeof view.navigator.vibrate === 'function') {
      try { view.navigator.vibrate(8); } catch { /* diabaikan */ }
    }
  };

  const stopUlang = (): void => {
    if (jedaUlang) { clearTimeout(jedaUlang); jedaUlang = null; }
    if (intervalUlang) { clearInterval(intervalUlang); intervalUlang = null; }
  };

  // --- UI papan (dibuat malas; hanya dokumen dgn createElement) ---
  const buatUi = (): void => {
    if (ui || typeof doc.createElement !== 'function' || !doc.body) return;
    const root = doc.createElement('div');
    root.className = 'kbd';
    terapkanPrefer(root); // R98: kelas tinggi/apung sejak penciptaan
    root.setAttribute('hidden', '');
    root.setAttribute('aria-label', 'Keyboard aplikasi');
    root.addEventListener('pointerdown', (ev: any) => {
      if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();
      if (ev && typeof ev.stopPropagation === 'function') ev.stopPropagation(); // R100[5]: sentuhan tak jatuh ke elemen di belakang panel
      const btn = ev && ev.target && typeof ev.target.closest === 'function' ? ev.target.closest('.kbdk') : null;
      if (btn && btn.dataset) {
        const k = String(btn.dataset.k ?? '');
        if (k === 'done' || k === 'enter') return; // R100[5]: eksekusi dipindah ke pointerup (jari diangkat)
        tekan(k);
        if (k === 'back') { // tahan = hapus berulang
          stopUlang();
          jedaUlang = setTimeout(() => { intervalUlang = setInterval(() => tekan('back'), 70); }, 420);
        }
      }
    });
    root.addEventListener('pointerup', (ev: any) => { // R100[5]: 'Selesai'/'↵' diproses saat jari diangkat
      stopUlang();
      try {
        if (ev && typeof ev.stopPropagation === 'function') ev.stopPropagation();
        const btn = ev && ev.target && typeof ev.target.closest === 'function' ? ev.target.closest('.kbdk') : null;
        if (btn && btn.dataset && String(btn.dataset.k ?? '') === 'done') tekan('done');
        else if (btn && btn.dataset && String(btn.dataset.k ?? '') === 'enter') tekan('enter');
      } catch { /* lingkungan uji */ }
    });
    root.addEventListener('pointercancel', stopUlang);
    root.addEventListener('click', (ev: any) => { // R100[5]: klik dari dalam panel tidak pernah sampai ke belakangnya
      try { if (ev && typeof ev.stopPropagation === 'function') ev.stopPropagation(); } catch { /* */ }
    }, true);
    doc.addEventListener('pointerup', stopUlang, true); // R100[5]: jari terangkat di mana pun -> henti hapus-berulang
    doc.addEventListener('pointercancel', stopUlang, true); // R100[5]
    root.addEventListener('contextmenu', (ev: any) => { if (ev && typeof ev.preventDefault === 'function') ev.preventDefault(); });
    const grid = doc.createElement('div');
    root.appendChild(grid);
    // R98: gagang seret — hanya tampil pada mode apung; anak KEDUA agar
    // kisi tetap anak pertama (struktur lama tak berubah).
    const grip = doc.createElement('div');
    grip.className = 'kbdgrip';
    grip.setAttribute('aria-label', 'Seret keyboard');
    grip.addEventListener('pointerdown', (ev: any) => {
      try {
        if (ev && typeof ev.preventDefault === 'function') ev.preventDefault();
        const rr = typeof root.getBoundingClientRect === 'function' ? root.getBoundingClientRect() : null;
        if (!rr) return;
        const sx = ev.clientX || 0, sy = ev.clientY || 0;
        root.style.transform = 'none';
        root.style.left = rr.left + 'px';
        root.style.top = rr.top + 'px';
        root.style.bottom = 'auto';
        const move = (e2: any): void => {
          try {
            root.style.left = (rr.left + (e2.clientX || 0) - sx) + 'px';
            root.style.top = (rr.top + (e2.clientY || 0) - sy) + 'px';
          } catch { /* diabaikan */ }
        };
        const up = (): void => {
          doc.removeEventListener('pointermove', move, true);
          doc.removeEventListener('pointerup', up, true);
        };
        doc.addEventListener('pointermove', move, true);
        doc.addEventListener('pointerup', up, true);
      } catch { /* lingkungan uji */ }
    });
    root.appendChild(grip);
    doc.body.appendChild(root);
    ui = { root, grid };
  };

  const gambar = (): void => {
    if (!ui || !aktif || typeof doc.createElement !== 'function') return;
    const g = ui.grid;
    while (g.firstChild) g.removeChild(g.firstChild);
    const baris = aktif.kind === 'pin' ? pinRows() : textRows(aktif.layout, aktif.shift);
    for (const b of baris) {
      const r = doc.createElement('div');
      r.className = 'kbdr' + (b.cls ? ' ' + b.cls : '');
      for (const key of b.keys) {
        const btn = doc.createElement('button');
        btn.type = 'button';
        btn.className = 'kbdk' + (key.cls ? ' ' + key.cls : '');
        btn.dataset.k = key.k;
        btn.textContent = key.label ?? key.k;
        if (key.lab) btn.setAttribute('aria-label', key.lab);
        r.appendChild(btn);
      }
      g.appendChild(r);
    }
  };

  // --- tampil / sembunyi ---
  const sembunyi = (): void => {
    stopUlang();
    for (const t of jedaPasti) { try { clearTimeout(t); } catch { /* */ } } jedaPasti = []; // R100[4]: batal pengecekan ulang
    try { if (doc.documentElement && doc.documentElement.style) doc.documentElement.style.removeProperty('--kbd-h'); } catch { /* R100[4] */ }
    if (ui) ui.root.setAttribute('hidden', '');
    aktif = null;
  };

  const pastiTerlihat = (el: any): void => {
    // papan menutupi bawah layar -> gulirkan kolom ke tengah agar tak tersembunyi
    if (!ui || !el || typeof el.getBoundingClientRect !== 'function' || typeof el.scrollIntoView !== 'function') return;
    try {
      const rr = ui.root.getBoundingClientRect(); // R100[4]: ukur sekali — posisi + tinggi panel
      if (rr.height > 0 && doc.documentElement && doc.documentElement.style) doc.documentElement.style.setProperty('--kbd-h', Math.ceil(rr.height) + 'px'); // R100[4]: umumkan tinggi panel
      const atasPapan = rr.top;
      const r = el.getBoundingClientRect();
      if (r.bottom > atasPapan - 12) el.scrollIntoView({ block: 'center' });
    } catch { /* usaha terbaik */ }
  };

  // R100[4]: ulangi pengecekan SETELAH animasi panel selesai (posisi akhir,
  // bukan posisi saat animasi) — ±200/400 ms.
  const jadwalkanPasti = (el: any): void => {
    for (const t of jedaPasti) { try { clearTimeout(t); } catch { /* */ } }
    jedaPasti = [];
    jedaPasti.push(setTimeout(() => { if (aktif && aktif.el === el) pastiTerlihat(el); }, 200));
    jedaPasti.push(setTimeout(() => { if (aktif && aktif.el === el) pastiTerlihat(el); }, 400));
  };
  const descOf = (el: any): FieldDesc => ({
    tagName: el.tagName,
    type: el.type,
    inputMode: (typeof el.getAttribute === 'function' ? el.getAttribute('data-kbd-om') : null) || el.inputMode || '',
    autoCapitalize: el.autocapitalize
      || (typeof el.getAttribute === 'function' ? el.getAttribute('autocapitalize') : null)
      || '',
  });

  const tampil = (el: any): void => {
    buatUi();
    if (!ui) return;
    const d = descOf(el);
    aktif = { el, kind: fieldKind(d), layout: 'abc', shift: initialShift(d) };
    terapkanPrefer(ui.root); // R98: baca ulang preferensi tiap kolom difokuskan
    ui.root.removeAttribute('hidden');
    gambar();
    pastiTerlihat(el);
    jadwalkanPasti(el); // R100[4]: ukur ulang setelah panel berhenti beranimasi
  };

  // --- fokus masuk/keluar (fokus tetap di kolom; tombol papan tak mencuri fokus) ---
  const onFocusIn = (ev: any): void => {
    const el = ev && ev.target;
    if (!el) return;
    if (isTextEntryEl(el) && !el.disabled && !el.readOnly) {
      netralkan(el); // juga menutup celah autoFocus yang lolos sapuan
      if (!aktif || aktif.el !== el) tampil(el);
      else pastiTerlihat(el);
    } else if (aktif) {
      sembunyi(); // fokus pindah ke tombol/latar -> tutup papan
    }
  };

  const onFocusOut = (ev: any): void => {
    const ke = ev && ev.relatedTarget;
    if (ke && isTextEntryEl(ke)) return; // focusin berikutnya yang mengurus
    if (aktif) sembunyi();
  };

  // R98: pra-fokus (pointerdown fase tangkap) — pasang inputmode=none SEBELUM
  // fokus masuk; menutup celah kolom baru dirender lalu langsung disentuh.
  const onPraFokus = (ev: any): void => {
    const el = ev && ev.target;
    if (el && isTextEntryEl(el) && !el.disabled && !el.readOnly) netralkan(el);
  };

  // --- pasang ---
  doc.addEventListener('focusin', onFocusIn, true);
  doc.addEventListener('focusout', onFocusOut, true);
  doc.addEventListener('pointerdown', onPraFokus, true); // R98: GBoard tak sempat naik
  sapu(doc.body || doc);

  // amati input baru yang dirender React (dialog/muncul belakangan)
  let pengamat: any = null;
  if (typeof MutationObserver !== 'undefined' && doc.body) {
    pengamat = new MutationObserver((daftar: any) => {
      for (const m of daftar ?? []) {
        if (!m) continue;
        if (m.type === 'attributes') { // R98: atribut dikembalikan pihak lain (remount dsb.) → paksa ulang inputmode=none
          const n: any = m.target;
          if (n && n.nodeType === 1) netralkan(n);
          continue;
        }
        if (m.type !== 'childList') continue;
        for (const n of m.addedNodes ?? []) if (n && n.nodeType === 1) sapu(n);
        if (aktif) {
          for (const n of m.removedNodes ?? []) {
            if (n && n.nodeType === 1 && typeof n.contains === 'function' && n.contains(aktif.el)) { sembunyi(); break; }
          }
        }
      }
    });
    pengamat.observe(doc.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['inputmode', 'contenteditable'] }); // R98: atribut ikut diawasi
  }

  return () => {
    doc.removeEventListener('focusin', onFocusIn, true);
    doc.removeEventListener('focusout', onFocusOut, true);
    doc.removeEventListener('pointerdown', onPraFokus, true);
    doc.removeEventListener('pointerup', stopUlang, true); // R100[5]
    doc.removeEventListener('pointercancel', stopUlang, true); // R100[5]
    if (pengamat && typeof pengamat.disconnect === 'function') pengamat.disconnect();
    sembunyi();
    if (ui && ui.root && ui.root.parentNode && typeof ui.root.parentNode.removeChild === 'function') {
      ui.root.parentNode.removeChild(ui.root);
    }
    ui = null;
    dipasangPada.delete(doc);
  };
}
