#!/usr/bin/env bash
# =============================================================================
# R102 INSTAN-JEPRET — "Memproses… 5 detik" + "zoom sendiri masih kembali"
#
# AKAR (lapangan, R101 gagal memperbaiki keluhan): R101 hanya MENUTUPI tunggu
# (frame beku + chip) tanapa memendekkannya — dan menambah antrean timeout
# worker 2 dtk SECARA BERURUTAN. Di HP lambat: sensor (takePhoto/bump 1–3 dtk)
# + timeout worker (2 dtk) + encode JPEG 12MP (0,5–2 dtk) = 5 dtk+ chip
# "Memproses…". Zoom "masih kembali": beku diangkat 420 ms setelah pipeline
# selesai — ekor pemulihan HAL (FOV masih melompat) tetap terlihat di jalur
# tanpa navigasi; dan di jalur biasa pengguna menunggu FORM, bukan beku.
#
# SOLUSI (arsitektur "jepret instan"):
#   1) Rana ditekan → hasil SEKETIKA dari FRAME PRATINJAU (±100–300 dtk):
#      geometri TERJAMIN by construction (R88 — baseC). Draf tersimpan,
#      form ulas TERBUKA TANPA menunggu sensor/encode apa pun.
#   2) Pipeline TAJAM (sensor penuh + NCC WYSIWYG + encode) berjalan DI
#      BELAKANG, lalu MENGGANTI isi draf (blob, ukuran, thumbnail) via
#      upgradeDraft — emitChange membuat layar ulas menyegarkan sendiri.
#   3) Lompatan sensor ("zoom sendiri") TAK PERNAH terlihat: layar kamera
#      sudah pindah ke form saat bump berjalan; frame beku + chip kini
#      bertahan sampai pipeline BENAR-BENAR selesai (bukan 420 ms) untuk
#      jalur tanpa navigasi (pra-jepret R47 / remote R54).
#   4) JAMINAN: unggahan/finalisasi selalu menunggu versi tajam
#      (awaitUpgrade di sync.ts + ReviewScreen + jalur remote/pra-jepret);
#      kegagalan pipeline tajam TIDAK PERNAH membatalkan draf (draf instan
#      tetap — foto tidak pernah hilang); worker macet → NCC thread-utama
#      (paritas pra-R101, tak ada lagi 'timeout' → null).
#
# IDEMPOTEN: boleh dijalankan berulang — tiap langkah [OK]/[SKIP].
# GATE: tsc + vitest merah → deploy DIBATALKAN otomatis.
# =============================================================================
set -u
cd /opt/fcam-rebuilt || exit 1

DIE(){ echo "   [STOP] $1 — deploy DIBATALKAN"; exit 1; }

echo "== 1. tulis berkas baru: photoupgrade.ts + uji murni =="
mkdir -p src/lib tests
cat > src/lib/photoupgrade.ts <<'R102EOF'
// R102 INSTAN-JEPRET: "upgrade diam-diam" draf.
// Rana ditekan → draf SEKETIKA dari frame pratinjau (geometri terjamin R88)
// → layar ulas/form langsung terbuka. Versi TAJAM (sensor penuh + NCC +
// encode) menyusul di belakang dan MENGGANTI isi draf: blob, ukuran,
// thumbnail (emitChange → layar yang terbuka menyegarkan sendiri).
// Jaminan: (1) unggahan/finalisasi menunggu versi tajam lewat awaitUpgrade
// (dipanggil sync.ts sebelum kirim; jalur remote/pra-jepret sebelum kirim;
// ReviewScreen sebelum finalisasi); (2) kegagalan pipeline tajam TIDAK
// PERNAH membatalkan draf — draf instan tetap; (3) satu rencana per id.
// Modul ini SENGAJA murni (tanpa impor IndexedDB) supaya teruji penuh.
const pending = new Map<string, Promise<unknown>>();

/** Daftarkan rencana: tunggu `sharp`; bila menghasilkan blob berisi,
 *  terapkan lewat `apply` (mis. upgradeDraft). Semua galat ditelan — draf
 *  sudah aman di tangan pemanggil sejak panggilan ini; ini hanya penyempurna. */
export function planUpgrade(id: string, sharp: Promise<Blob | null>, apply: (id: string, blob: Blob) => Promise<unknown>): void {
  if (pending.has(id)) return;
  const run = (async () => {
    let b: Blob | null = null;
    try { b = await sharp; } catch { b = null; }
    if (b && b.size > 0) { try { await apply(id, b); } catch { /* draf tetap */ } }
  })().catch(() => { /* draf tetap */ });
  pending.set(id, run);
  void run.finally(() => { if (pending.get(id) === run) pending.delete(id); });
}

/** Tunggu rencana (bila ada) selesai — dipakai sebelum unggah/finalisasi
 *  agar yang terkirim selalu versi tajam. Tanpa rencana → selesai seketika. */
export async function awaitUpgrade(id: string): Promise<void> {
  while (pending.has(id)) {
    const p = pending.get(id);
    if (!p) return;
    await p;
  }
}
R102EOF
[ $? -eq 0 ] || DIE "gagal menulis photoupgrade.ts"

cat > tests/r102-instan.test.ts <<'R102EOF'
// R102: uji murni "upgrade diam-diam" (tanpa DOM/IndexedDB) — photoupgrade
// sengaja murni supaya perilaku penantian/penelanan galat teruji penuh:
//  (1) blob tajam diterapkan TEPAT SETELAH siap (bukan sebelum);
//  (2) sharp gagal / null / 0-byte → draf instan tetap, tanpa lemparan;
//  (3) apply melempar → ditelan, awaitUpgrade tetap selesai;
//  (4) awaitUpgrade tanpa rencana → seketika;
//  (5) satu rencana per id (pendaftaran dobel diabaikan).
import { describe, expect, it } from 'vitest';
import { awaitUpgrade, planUpgrade } from '../src/lib/photoupgrade';

const tick = () => new Promise((r) => setTimeout(r, 0));

describe('R102 photoupgrade (draf instan → versi tajam menyusul)', () => {
  it('blob tajam diterapkan tepat setelah siap', async () => {
    const calls: string[] = [];
    let resolveSharp: ((b: Blob | null) => void) | null = null;
    const sharp = new Promise<Blob | null>((res) => { resolveSharp = res; });
    planUpgrade('id-a', sharp, async (id) => { calls.push(id); });
    await tick();
    expect(calls).toEqual([]); // belum diterapkan sebelum tajam siap
    resolveSharp!(new Blob(['x'], { type: 'image/jpeg' }));
    await awaitUpgrade('id-a');
    expect(calls).toEqual(['id-a']); // diterapkan setelah siap
  });

  it('sharp gagal / null / 0-byte → draf instan tetap, tanpa lemparan', async () => {
    const a: string[] = []; const b: string[] = []; const c: string[] = [];
    planUpgrade('id-err', Promise.reject(new Error('sensor gagal')), async (id) => { a.push(id); });
    planUpgrade('id-null', Promise.resolve(null), async (id) => { b.push(id); });
    planUpgrade('id-nol', Promise.resolve(new Blob([])), async (id) => { c.push(id); });
    await awaitUpgrade('id-err'); await awaitUpgrade('id-null'); await awaitUpgrade('id-nol');
    expect(a).toEqual([]); expect(b).toEqual([]); expect(c).toEqual([]);
  });

  it('apply melempar → ditelan; awaitUpgrade tetap selesai', async () => {
    planUpgrade('id-aplfail', Promise.resolve(new Blob(['y'])), async () => { throw new Error('db sibuk'); });
    await awaitUpgrade('id-aplfail'); // tidak melempar
  });

  it('awaitUpgrade tanpa rencana → selesai seketika', async () => {
    await awaitUpgrade('id-takada');
  });

  it('satu rencana per id — pendaftaran dobel diabaikan', async () => {
    const calls: number[] = [];
    const apply = async () => { calls.push(Date.now()); };
    let res1: ((b: Blob | null) => void) | null = null;
    planUpgrade('id-dobel', new Promise<Blob | null>((r) => { res1 = r; }), apply);
    planUpgrade('id-dobel', Promise.resolve(new Blob(['z'])), apply); // dobel — diabaikan
    res1!(new Blob(['z']));
    await awaitUpgrade('id-dobel');
    expect(calls.length).toBe(1);
  });
});
R102EOF
[ $? -eq 0 ] || DIE "gagal menulis tests/r102-instan.test.ts"
echo "   [OK] photoupgrade.ts + tests/r102-instan.test.ts"

echo "== 2. pasang R102 (berancker): photos + useCamera + CameraScreen + sync + ReviewScreen =="
rm -rf .r102-work && mkdir -p .r102-work

# ---- ph-1: photos.ts + upgradeDraft (inti penggantian isi draf) ----
cat > .r102-work/ph-1.old <<'R102EOF'
  return rec;
}

export interface Meta { childName: string; className: string; activityName: string; note?: string; extraNames?: string[] } // R47: foto bersama
R102EOF
cat > .r102-work/ph-1.new <<'R102EOF'
  return rec;
}

/** R102 INSTAN-JEPRET: ganti isi draf dengan versi TAJAM (frame pratinjau →
 *  still sensor penuh). Dipanggil photoupgrade dari belakang layar; putPhoto
 *  → emitChange membuat layar yang sedang terbuka (ulas/galeri) menyegarkan
 *  sendiri. DILEWATI bila rekaman sedang/telah terkirim — tak boleh menarik
 *  karpet di tengah unggahan. Galat melempar → pemanggil menelan (draf tetap). */
export async function upgradeDraft(id: string, blob: Blob): Promise<PhotoRec | null> {
  const r = await getPhoto(id);
  if (!r) return null;
  if (r.state === 'uploading' || r.state === 'synced' || r.state === 'delete_pending') return r;
  const loc = await putBlob(id, blob);
  const th = await makeThumb(blob);
  const next: PhotoRec = { ...r, size: blob.size, mime: (blob.type || r.mime).split(';')[0], loc };
  await putPhoto(next);
  if (th) await putThumb(id, th).catch(() => {});
  return next;
}

export interface Meta { childName: string; className: string; activityName: string; note?: string; extraNames?: string[] } // R47: foto bersama
R102EOF

# ---- uc-a: useCamera — fondasi modul (penghitung tajam + video bayangan) ----
cat > .r102-work/uc-a.old <<'R102EOF'
function canvasBlob(c: HTMLCanvasElement, q: number): Promise<Blob> {
R102EOF
cat > .r102-work/uc-a.new <<'R102EOF'
// ---- R102 INSTAN-JEPRET: pipeline tajam lintas-layar ------------------------
// Rana ditekan → hasil SEKETIKA dari frame pratinjau (draf) → layar kamera
// boleh pindah ke form ulas; still resolusi penuh dikerjakan DI BELAKANG dan
// hasilnya menggantikan isi draf (upgradeDraft). Untuk itu trek & elemen video
// harus tetap hidup sesaat PASCA-unmount layar kamera — dijaga penghitung &
// video bayangan di bawah.
let sharpRun = 0; // pipeline tajam aktif (lintas instance hook / navigasi)
const sharpWaiters: (() => void)[] = [];
function sharpEnter() { sharpRun += 1; }
function sharpLeave() {
  sharpRun = Math.max(0, sharpRun - 1);
  if (sharpRun === 0) sharpWaiters.splice(0).forEach((f) => f());
}
/** R102: pipeline tajam sedang berjalan? (dibaca layar kamera SAAT rana —
 *  instance hook yang baru terpasang belum punya state; ini sumber
 *  kebenaran tunggal lintas navigasi.) */
export function shotPipelineBusy(): boolean { return sharpRun > 0; }
/** R102: tunggu pipeline tajam sepi — jalur capture() lama tak boleh
 *  menabrak bump yang sedang berjalan di belakang layar. */
export function shotPipelineIdle(): Promise<void> {
  if (sharpRun === 0) return Promise.resolve();
  return new Promise<void>((res) => sharpWaiters.push(res));
}
/** Generasi stop — pemati yang DITUNDA batal bila trek dibuka/dimatikan
 *  ulang di antaranya (jangan bunuh stream baru karena tunda yang basi). */
let stopGen = 0;
/** R102: video bayangan — elemen video 2px di luar pohon layar yang tetap
 *  memutar trek kamera selama pipeline tajam berjalan pasca-unmount. Tanpa
 *  elemen yang masih memutar, drawImage membeku/gagal di belakang layar. */
let shadowV: HTMLVideoElement | null = null;
function shadowVideo(s: MediaStream): HTMLVideoElement | null {
  try {
    if (!shadowV) {
      shadowV = document.createElement('video');
      shadowV.playsInline = true;
      shadowV.muted = true;
      shadowV.autoplay = true;
      shadowV.setAttribute('aria-hidden', 'true');
      shadowV.style.cssText = 'position:fixed;left:-4px;top:-4px;width:2px;height:2px;opacity:.002;pointer-events:none;z-index:-1';
      document.body.appendChild(shadowV);
    }
    if (shadowV.srcObject !== s) shadowV.srcObject = s;
    void shadowV.play().catch(() => { /* best-effort */ });
    return shadowV;
  } catch { return null; }
}

function canvasBlob(c: HTMLCanvasElement, q: number): Promise<Blob> {
R102EOF

# ---- uc-b: state overlay beku + pipeline ----
cat > .r102-work/uc-b.old <<'R102EOF'
  // R85: waktu penyelamatan terakhir (buka-ulang sesi bila trek gagal pulih
  // pasca-bump) — dijeda 10 dtk agar tidak berulang tanpa henti.
  const bumpRescueRef = useRef(0);
R102EOF
cat > .r102-work/uc-b.new <<'R102EOF'
  // R85: waktu penyelamatan terakhir (buka-ulang sesi bila trek gagal pulih
  // pasca-bump) — dijeda 10 dtk agar tidak berulang tanpa henti.
  const bumpRescueRef = useRef(0);
  // R102 INSTAN-JEPRET: frame beku (overlay) + status pipeline tajam.
  // Setelah layar kamera unmount, instance hook ini mati — kebenaran
  // lintas-navigasi ada di penghitung modul (shotPipelineBusy); state ini
  // hanya relevan selama layar kamera terpasang.
  const [shotOverlay, setShotOverlay] = useState<HTMLCanvasElement | null>(null);
  const [shotBusy, setShotBusy] = useState(false);
R102EOF

# ---- uc-c: stop() + generasi + lepas bayangan ----
cat > .r102-work/uc-c.old <<'R102EOF'
  const stop = useCallback(() => {
    stream.current?.getTracks().forEach((t) => t.stop());
    stream.current = null;
    if (videoRef.current) videoRef.current.srcObject = null;
  }, [videoRef]);
R102EOF
cat > .r102-work/uc-c.new <<'R102EOF'
  const stop = useCallback(() => {
    stopGen += 1; // R102: pemati-ditunda yang lebih lama batal otomatis
    stream.current?.getTracks().forEach((t) => t.stop());
    stream.current = null;
    if (videoRef.current) videoRef.current.srcObject = null;
    try { if (shadowV) shadowV.srcObject = null; } catch { /* bayangan ikut lepas */ } // R102
  }, [videoRef]);
R102EOF

# ---- uc-d: unmount → TUNDA pematian trek selama pipeline tajam berjalan ----
cat > .r102-work/uc-d.old <<'R102EOF'
    return () => { cancelled = true; document.removeEventListener('visibilitychange', vis); discardRec(); stop(); };
R102EOF
cat > .r102-work/uc-d.new <<'R102EOF'
    return () => {
      cancelled = true; document.removeEventListener('visibilitychange', vis); discardRec();
      // R102: TUNDA pematian trek selama pipeline tajam belakang-layar masih
      // berjalan (layar ulas sudah terbuka; still resolusi penuh masih butuh
      // trek ±2–5 dtk). Pembukaan/pematian trek lain membatalkan tunda ini
      // (stopGen) supaya stream BARU tidak ikut dibunuh.
      const gen = ++stopGen;
      (async () => {
        const dl = Date.now() + 12000;
        while (sharpRun > 0 && Date.now() < dl) await sleep(150);
        if (gen === stopGen) stop();
      })();
    };
R102EOF

# ---- uc-e: capture() lama tak boleh menabrak bump belakang-layar ----
cat > .r102-work/uc-e.old <<'R102EOF'
    const t = stream.current?.getVideoTracks()[0];
    const v = videoRef.current;
    // R87: aspek stream dicatat SEBELUM stillCanvas (bump bisa mengubah
R102EOF
cat > .r102-work/uc-e.new <<'R102EOF'
    await shotPipelineIdle(); // R102: jangan menabrak bump tajam yang sedang berjalan di belakang layar
    const t = stream.current?.getVideoTracks()[0];
    const v = videoRef.current;
    // R87: aspek stream dicatat SEBELUM stillCanvas (bump bisa mengubah
R102EOF

# ---- uc-f: captureTwo — jantung jepret instan ----
cat > .r102-work/uc-f.old <<'R102EOF'
  }, [nat, videoRef, stillCanvas]);

  /** Ambil frame saat merekam — kualitas mengikuti tingkat kompresi workspace.
R102EOF
cat > .r102-work/uc-f.new <<'R102EOF'
  }, [nat, videoRef, stillCanvas]);

  /** R102 INSTAN-JEPRET — jantung alur baru. Rana → DUA hasil:
   *  quick  : blob SEKETIKA dari frame pratinjau (±100–300 ms; geometri
   *           pratinjau TERJAMIN by construction — R88). Ini yang disimpan
   *           sebagai draf & membuka form ulas TANPA menunggu sensor/encode.
   *  sharp  : blob TAJAM (sensor penuh + NCC WYSIWYG + encode) yang selesai
   *           belakangan; null bila tak terbukti menambah — draf instan
   *           menang. Pemanggil mendaftarkannya ke planUpgrade (photoupgrade).
   *  Selama pipeline berjalan: frame beku menutupi pratinjau (lompatan
   *  bump/takePhoto — akar "zoom sendiri" — tak pernah terlihat) dan baru
   *  diangkat SETELAH pipeline benar-benar selesai + 500 ms ekor pemulihan
   *  HAL (bukan 420 ms seperti R101 — itulah "zoom masih kembali").
   *  Jalur native / video-belum-siap: quick = jalur lama (tanpa upgrade). */
  const captureTwo = useCallback((opts?: { aspect?: AspectOpt; watermark?: string }): { quick: Promise<Blob>; sharp: Promise<Blob | null> } => {
    const q = tierSpec().jpegQ;
    const aspect = opts?.aspect ?? 'free';
    const watermark = opts?.watermark ?? '';
    if (nat) { const p = capture({ aspect, watermark }); return { quick: p, sharp: Promise.resolve(null) }; }
    const s = stream.current;
    const v = videoRef.current;
    const baseC = v && v.videoWidth ? viewfinderCanvas(v) : null;
    if (!baseC) { const p = capture({ aspect, watermark }); return { quick: p, sharp: Promise.resolve(null) }; }
    setShotOverlay(baseC);
    setShotBusy(true);
    const quick = canvasBlob(finishCanvas(baseC, aspect, watermark), q);
    const sharp = (async () => {
      sharpEnter();
      try {
        const t = s?.getVideoTracks()[0];
        const sv = t && s ? shadowVideo(s) : null;
        if (!t || !sv || !sv.videoWidth) return null;
        const c = await stillCanvas(t, sv);
        if (!c) return null;
        // R102: pipeline ini berjalan LEPAS dari layar kamera — asumsi lama
        // "still = frame stream ini (dimensi sama)" TAK berlaku; SELALU
        // verifikasi ISI terhadap baseC (NCC). Tak terbukti → null → draf
        // instan menang (hasil tidak pernah lebih sempit dari pratinjau).
        const geo = await stillViaMatch(baseC, c);
        if (!geo || geo === baseC) return null;
        const fin = finishCanvas(geo, aspect, watermark);
        return (await workerEncodeBlob(fin, q)) ?? canvasBlob(fin, q);
      } catch { return null; }
      finally { sharpLeave(); }
    })();
    void sharp.finally(() => { window.setTimeout(() => { setShotBusy(false); setShotOverlay(null); }, 500); });
    return { quick, sharp };
  }, [nat, videoRef, capture, stillCanvas]);

  /** Ambil frame saat merekam — kualitas mengikuti tingkat kompresi workspace.
R102EOF

# ---- uc-g: ekspor captureTwo + state ke layar ----
cat > .r102-work/uc-g.old <<'R102EOF'
    mode, setMode, status, info, torchOk, torchOn, toggleTorch, capture, capturePoster, grabFrame,
R102EOF
cat > .r102-work/uc-g.new <<'R102EOF'
    mode, setMode, status, info, torchOk, torchOn, toggleTorch, capture, captureTwo, capturePoster, grabFrame,
    shotOverlay, shotBusy, // R102: frame beku + status pipeline tajam (lihat captureTwo)
R102EOF

# ---- uc-h: worker macet → NCC thread-utama (bukan null — jangan buang tajam) ----
cat > .r102-work/uc-h.old <<'R102EOF'
      const m: MatchReply | null = w === 'unavailable' ? nccMainThread(baseC, stillC) : w === 'timeout' ? null : w;
R102EOF
cat > .r102-work/uc-h.new <<'R102EOF'
      const m: MatchReply | null = w === 'unavailable' || w === 'timeout' ? nccMainThread(baseC, stillC) : w; // R102: worker macet → NCC thread-utama (distrust dipasang — tak macet dua kali)
R102EOF

# ---- cs-a1: impor shotPipelineBusy ----
cat > .r102-work/cs-a1.old <<'R102EOF'
import { useCamera, nativeVideoQuality, quickZoomSteps, zoomStepActive, type ApplyResult, type ProKey } from '../camera/useCamera';
R102EOF
cat > .r102-work/cs-a1.new <<'R102EOF'
import { useCamera, nativeVideoQuality, quickZoomSteps, shotPipelineBusy, zoomStepActive, type ApplyResult, type ProKey } from '../camera/useCamera';
R102EOF

# ---- cs-a2: impor upgradeDraft + photoupgrade ----
cat > .r102-work/cs-a2.old <<'R102EOF'
import { finalizeDraft, saveDraft } from '../lib/photos';
R102EOF
cat > .r102-work/cs-a2.new <<'R102EOF'
import { finalizeDraft, saveDraft, upgradeDraft } from '../lib/photos';
import { awaitUpgrade, planUpgrade } from '../lib/photoupgrade'; // R102: draf instan → versi tajam menyusul
R102EOF

# ---- cs-b: lepas state freeze lokal (kini dari useCamera, lintas navigasi) ----
cat > .r102-work/cs-b.old <<'R102EOF'
  const [flash, setFlash] = useState(0);
  // R101 FREEZE-SHOT: frame bekuan yang ditampilkan sesaat rana ditekan —
  // menutupi rekonfigurasi sensor (bump/takePhoto) yang tadinya terlihat
  // seperti "kamera zoom sendiri ±2 dtk". Diangkat setelah simpan (atau saat
  // layar berganti ke form ulas).
  const [freeze, setFreeze] = useState<HTMLCanvasElement | null>(null);
  // R101: panaskan worker pasca-jepret + chunk layar ulas — biaya muat pertama
  // (start worker / unduh modul form) tak boleh kena di momen rana ditekan.
  useEffect(() => {
    void import('../camera/stillpipe').then((m) => m.prewarmWorker()).catch(() => { /* abaikan */ });
    void import('./ReviewScreen').catch(() => { /* abaikan */ });
  }, []);
  const [busy, setBusy] = useState(false);
R102EOF
cat > .r102-work/cs-b.new <<'R102EOF'
  const [flash, setFlash] = useState(0);
  // R101→R102: pemanasan worker + chunk layar ulas tetap (biaya muat pertama
  // jangan kena di momen rana). Frame beku & chip proses kini datang dari
  // useCamera (shotOverlay/shotBusy) — bertahan sampai pipeline tajam
  // BENAR-BENAR selesai + ekor pemulihan HAL, bukan sekadar 420 ms.
  useEffect(() => {
    void import('../camera/stillpipe').then((m) => m.prewarmWorker()).catch(() => { /* abaikan */ });
    void import('./ReviewScreen').catch(() => { /* abaikan */ });
  }, []);
  const [busy, setBusy] = useState(false);
R102EOF

# ---- cs-c: simpanShot menerima janji tajam ----
cat > .r102-work/cs-c.old <<'R102EOF'
  async function simpanShot(blob: Blob): Promise<void> {
R102EOF
cat > .r102-work/cs-c.new <<'R102EOF'
  async function simpanShot(blob: Blob, sharp?: Promise<Blob | null>): Promise<void> {
R102EOF

# ---- cs-d: daftarkan upgrade diam-diam + jalur remote/pra-jepret menunggu ----
cat > .r102-work/cs-d.old <<'R102EOF'
    setFlash((n) => n + 1);
    navigator.vibrate?.(15);
    // R54: jepretan remote — form Ruang Kendali menang utk jepretan ini,
R102EOF
cat > .r102-work/cs-d.new <<'R102EOF'
    setFlash((n) => n + 1);
    navigator.vibrate?.(15);
    // R102: daftarkan upgrade diam-diam — versi tajam menyusul menggantikan
    // isi draf (blob, ukuran, thumbnail) saat siap; layar ulas menyegarkan
    // sendiri lewat emitChange. Jalur REMOTE & pra-jepret MENUNGGU versi
    // tajam (hasil yang terkirim/terunggah harus final); jalur biasa
    // langsung ke form — itulah "instan".
    if (sharp) planUpgrade(rec.id, sharp, upgradeDraft);
    if (sharp && (rf || armed)) await awaitUpgrade(rec.id);
    // R54: jepretan remote — form Ruang Kendali menang utk jepretan ini,
R102EOF

# ---- cs-e: doShoot — jepret instan (form tanpa menunggu sensor/encode) ----
cat > .r102-work/cs-e.old <<'R102EOF'
  async function doShoot() {
    if (busy || cam.status !== 'live') return;
    await warnStorage();
    setBusy(true);
    try {
      // R101: onFreeze — frame beku dipasang SEBELUM sensor direkonfigurasi,
      // sehingga lompatan bump/takePhoto ("zoom sendiri") tak terlihat. Yang
      // dilihat pengguna: jepret → foto beku → form ulas muncul.
      const blob = await cam.capture({
        aspect: proRef.current.aspect,
        watermark: proRef.current.wmOn ? proRef.current.watermark : '',
        onFreeze: (fc) => setFreeze(fc),
      });
      await simpanShot(blob);
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`Foto TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally {
      setBusy(false);
      // R101: angkat beku setelah rasa "jepret" — saat menuju form ulas layar
      // berganti lebih dulu (beku hilang bersama unmount); jalur autosave
      // (tanpa navigasi) kembali ke pratinjau hidup dengan halus.
      window.setTimeout(() => setFreeze(null), 420);
    }
  }
R102EOF
cat > .r102-work/cs-e.new <<'R102EOF'
  async function doShoot() {
    if (busy || cam.status !== 'live') return;
    // R102: pipeline tajam jepretan sebelumnya masih berjalan di belakang
    // (mis. pengguna kembali ke kamera <2–4 dtk)? Larang menabrak — sensor
    // tak boleh di-bump dua kali sekaligus.
    if (cam.shotBusy || shotPipelineBusy()) {
      toast('Foto sebelumnya masih difinalisasi — sesaat lagi…', 'info', 1600);
      return;
    }
    await warnStorage();
    setBusy(true);
    try {
      // R102 INSTAN-JEPRET: quick = frame pratinjau → JPEG (±100–300 ms) →
      // draf + form ulas TERBUKA SEKETIKA. sharp = still sensor penuh +
      // pencocokan ISI + encode, dikerjakan di belakang; hasilnya menyusul
      // menggantikan isi draf (planUpgrade di simpanShot). Lompatan sensor
      // ("zoom sendiri") tak terlihat: layar kamera sudah pindah ke form —
      // dan frame beku menutupinya bila pengguna balik lebih cepat.
      const two = cam.captureTwo({
        aspect: proRef.current.aspect,
        watermark: proRef.current.wmOn ? proRef.current.watermark : '',
      });
      const blob = await two.quick;
      await simpanShot(blob, two.sharp);
    } catch (e: any) {
      remoteFormRef.current = null;
      toast(`Foto TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);
    } finally { setBusy(false); }
  }
R102EOF

# ---- cs-f: overlay beku dari useCamera (bukan state lokal) ----
cat > .r102-work/cs-f.old <<'R102EOF'
        {freeze && <FreezeShot canvas={freeze} mirror={cam.facing === 'user'} />}
        {busy && freeze && <div className="procchip" role="status">Memproses…</div>}
R102EOF
cat > .r102-work/cs-f.new <<'R102EOF'
        {cam.shotOverlay && <FreezeShot canvas={cam.shotOverlay} mirror={cam.facing === 'user'} />}
        {cam.shotBusy && cam.shotOverlay && <div className="procchip" role="status">Memproses…</div>}
R102EOF

# ---- sy-1: sync menunggu versi tajam (impor) ----
cat > .r102-work/sy-1.old <<'R102EOF'
import { getBlob, deleteBlob } from './blobstore';
R102EOF
cat > .r102-work/sy-1.new <<'R102EOF'
import { getBlob, deleteBlob } from './blobstore';
import { awaitUpgrade } from './photoupgrade'; // R102: draf instan → pastikan versi tajam sebelum kirim
R102EOF

# ---- sy-2: sync menunggu versi tajam sebelum kirim ----
cat > .r102-work/sy-2.old <<'R102EOF'
    const blob = await getBlob(rec.id, rec.loc);
R102EOF
cat > .r102-work/sy-2.new <<'R102EOF'
    await awaitUpgrade(rec.id); // R102: tunggu versi tajam bila masih diproses — jangan kirim frame pratinjau
    const blob = await getBlob(rec.id, rec.loc);
R102EOF

# ---- rs-1: ReviewScreen impor awaitUpgrade ----
cat > .r102-work/rs-1.old <<'R102EOF'
import { discardDraft, ensureThumb, exportVideoFrame, finalizeDraft, updateMeta } from '../lib/photos';
R102EOF
cat > .r102-work/rs-1.new <<'R102EOF'
import { discardDraft, ensureThumb, exportVideoFrame, finalizeDraft, updateMeta } from '../lib/photos';
import { awaitUpgrade } from '../lib/photoupgrade'; // R102: pastikan versi tajam sebelum finalisasi
R102EOF

# ---- rs-2: versi tajam masuk → gambar besar ikut menyegarkan ----
cat > .r102-work/rs-2.old <<'R102EOF'
  useEffect(() => { if (rec) getBlob(rec.id, rec.loc).then((b) => (b ? setBlob(b) : ensureThumb(rec.id).then(setBlob))); }, [rec?.id]); // eslint-disable-line
R102EOF
cat > .r102-work/rs-2.new <<'R102EOF'
  useEffect(() => { if (rec) getBlob(rec.id, rec.loc).then((b) => (b ? setBlob(b) : ensureThumb(rec.id).then(setBlob))); }, [rec?.id, rec?.size, rec?.loc]); // R102: size/loc berubah = versi tajam masuk — segarkan gambar // eslint-disable-line
R102EOF

# ---- rs-3: finalisasi menunggu versi tajam ----
cat > .r102-work/rs-3.old <<'R102EOF'
      if (editing) { await updateMeta(id, meta, nameRequired); toast('Perubahan disimpan', 'ok'); back(); return; }
      await finalizeDraft(id, meta, nameRequired);
R102EOF
cat > .r102-work/rs-3.new <<'R102EOF'
      if (editing) { await updateMeta(id, meta, nameRequired); toast('Perubahan disimpan', 'ok'); back(); return; }
      await awaitUpgrade(id); // R102: jangan finalkan versi pratinjau bila versi tajam masih diproses
      await finalizeDraft(id, meta, nameRequired);
R102EOF

cat > .r102-work/terapkan.mjs <<'R102EOF'
import fs from 'node:fs';
// [berkas, id, penanda-skip] — penanda ada = sudah dipasang → SKIP.
const REPLACE = [
  ['src/lib/photos.ts', 'ph-1', 'export async function upgradeDraft'],
  ['src/camera/useCamera.ts', 'uc-a', 'let sharpRun = 0;'],
  ['src/camera/useCamera.ts', 'uc-b', 'const [shotOverlay, setShotOverlay]'],
  ['src/camera/useCamera.ts', 'uc-c', 'stopGen += 1; // R102'],
  ['src/camera/useCamera.ts', 'uc-d', 'const gen = ++stopGen;'],
  ['src/camera/useCamera.ts', 'uc-e', 'await shotPipelineIdle(); // R102'],
  ['src/camera/useCamera.ts', 'uc-f', 'const captureTwo = useCallback'],
  ['src/camera/useCamera.ts', 'uc-g', 'captureTwo, capturePoster'],
  ['src/camera/useCamera.ts', 'uc-h', "w === 'unavailable' || w === 'timeout'"],
  ['src/screens/CameraScreen.tsx', 'cs-a1', 'quickZoomSteps, shotPipelineBusy,'],
  ['src/screens/CameraScreen.tsx', 'cs-a2', "from '../lib/photoupgrade'"],
  ['src/screens/CameraScreen.tsx', 'cs-b', 'R101→R102: pemanasan worker'],
  ['src/screens/CameraScreen.tsx', 'cs-c', 'sharp?: Promise<Blob | null>'],
  ['src/screens/CameraScreen.tsx', 'cs-d', 'if (sharp) planUpgrade(rec.id, sharp, upgradeDraft);'],
  ['src/screens/CameraScreen.tsx', 'cs-e', 'cam.captureTwo({'],
  ['src/screens/CameraScreen.tsx', 'cs-f', 'cam.shotOverlay && <FreezeShot'],
  ['src/lib/sync.ts', 'sy-1', "from './photoupgrade'"],
  ['src/lib/sync.ts', 'sy-2', 'awaitUpgrade(rec.id); // R102'],
  ['src/screens/ReviewScreen.tsx', 'rs-1', "from '../lib/photoupgrade'"],
  ['src/screens/ReviewScreen.tsx', 'rs-2', 'rec?.size, rec?.loc'],
  ['src/screens/ReviewScreen.tsx', 'rs-3', 'await awaitUpgrade(id); // R102'],
];
let gagal = 0;
for (const [file, id, marker] of REPLACE) {
  let s;
  try { s = fs.readFileSync(file, 'utf8'); } catch { console.log(`   [GAGAL] ${id}: berkas ${file} tidak ada`); gagal++; continue; }
  if (s.includes(marker)) { console.log(`   [SKIP] ${id}`); continue; }
  const old = fs.readFileSync(`.r102-work/${id}.old`, 'utf8');
  const neu = fs.readFileSync(`.r102-work/${id}.new`, 'utf8');
  if (!s.includes(old)) { console.log(`   [GAGAL] ${id}: anchor tidak ditemukan di ${file}`); gagal++; continue; }
  fs.writeFileSync(file, s.replace(old, neu));
  console.log(`   [OK] ${id}`);
}
process.exit(gagal ? 1 : 0);
R102EOF

node .r102-work/terapkan.mjs || DIE "ada anchor yang gagal — kirim output ini ke asisten"
rm -rf .r102-work

echo "== 3. tsc (pintu cepat — sama dengan build) =="
npx tsc --noEmit -p tsconfig.json || DIE "tsc app merah"
npx tsc --noEmit -p worker/tsconfig.json || DIE "tsc worker merah"
echo "   [OK] tsc bersih"

echo "== 4. vitest seluruh suite (sekitar 1-3 menit) =="
npx vitest run > .r102-uji.log 2>&1
UJI=$?
tail -5 .r102-uji.log
[ $UJI -eq 0 ] || DIE "uji merah — lihat .r102-uji.log"
echo "   [OK] uji hijau"

echo "== 5. bersih-bersih sisa berkas kerja lama =="
rm -f .r101-uji.log .r100-2-uji.log .r102-uji.log .r99*.log 2>/dev/null
rm -rf .r100-frag .gh-pak 2>/dev/null
echo "   [OK] bersih"

echo "== 6. build + deploy =="
npm run deploy || DIE "deploy gagal"
echo "   [OK] deploy selesai — versi 2.96 + jepret instan R102 aktif"

echo "== 7. push snapshot bersih ke GitHub =="
echo "    (jawab 'y' saat konfirmasi scan rahasia)"
chmod +x up-gh.sh 2>/dev/null || true
bash up-gh.sh || { echo "   [STOP] push GitHub gagal — deploy TETAP AKTIF; ulangi nanti cukup: bash up-gh.sh"; exit 1; }

echo ""
echo "[SELESAI] R102 instan-jepret terpasang: rana → form SEKETIKA (±0,3 dtk);"
echo "versi tajam menyusul diam-diam di belakang; 'zoom sendiri' & chip 5 dtk hilang."
