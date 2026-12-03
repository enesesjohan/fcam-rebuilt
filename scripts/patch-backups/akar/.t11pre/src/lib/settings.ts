export const APP_VERSION = '2.78'; // R82-apk Tahap 10: TAB KAMERA FULLSCREEN (immersif) di PWA & APK — kelas .camfull di root .app saat nav.screen==='camera' (BUKAN position:fixed — rapuh thd transform animasi .scr-enter): sembunyikan sidebar, nav bawah (.bnav), banner pasang PWA, bar atas & infobar kamera; padding-top app = 0 sehingga pratinjau mengisi seluruh layar sampai bawah; satu-satunya jalan ke Pengaturan = gear melayang (.cam-gear, kanan-atas, safe-area-top, latar gelap transparan) di kedua render portrait (native-full sheet & kamera pratinjau; tidak di lanskap). CSS @media ≤959.98px (ambang .bnav). APP_VERSION 2.77→2.78. R82-apk Tahap 9: UI KAMERA ONE UI di web & native (screenshot Samsung dari pengguna): WEB — modepill jadi teks polos terang/redup (tanpa pil gelap) pindah ke bawah pratinjau ala "Photo | More", rana jadi ring putih ala kamera bawaan (video/rekam tetap merah), pil zoom cepat 1×/2× di atas rana (tampil bila zoomRange.max ≥ 2, sinkron dgn cubit, applyZoom) portrait & lanskap; banner draf kembali ke atas. NATIVE — layar kamera full native dirancang ulang: bar atas hanya ✕ (lampu & ganti kamera pindah bawah), baris pil zoom 1×/2× tengah (observer ZoomState menyorot pil & menyembunyikan 2× bila lensa tak sanggup; setZoomTo mengisi userZoom agar resetAfterCapture konsisten), mode teks FOTO|VIDEO dgn switchKind() — ganti mode langsung di layar native + rebind use-case (ditolak saat merekam; inti rana merah/mengecil saat video/rekam via updateShutterLook), thumbnail jepretan terakhir kiri-bawah (SharedPreferences 'ncam.lastPhoto', decode 128px, bulat), bukaFull ikut r.kind (mode pilihan di layar native menang atas kind tombol pembuka). APP_VERSION 2.76→2.77. R78: OPTIMASI PERFORMA PWA — code splitting per layar (Gallery/Lists/Review/Settings/ControlRoom/ControlRoom lazy, Camera+Auth tetap eager), vendor manualChunks (react dsb cacheable terpisah), fast path pencarian (indeks teks per pool + cache fuzzy per token + editDistance banded di shared/validation.ts) — startup JS 755→382 KB, ketikan pencarian 10.000 foto 290→27 ms. R77i: HOTFIX LAPANGAN APK#5 vc5 ("viewfinder abu-abu, hasil foto ada" + "rekaman kosong", kamera depan & belakang sama — GALAXY NOTE20 ULTRA): akar = BALAPAN open() vs ResizeObserver — rect pratinjau pertama tiba di setFrame() SEBELUM PreviewView dibuat Java (dibuang), open() selesai dgn frame=null → PreviewView GONE 0×0 selamanya → permukaan tak pernah terpasang → sesi CameraX tak mengalir penuh (lubang transparan DOM memperlihatkan latar WebView = abu-abu; event Start perekam tak pernah datang → stopRec dijawab none → "Rekaman kosong"; foto tetap jalan krn ImageCapture tak butuh permukaan preview). FIX JAVA NativeCamPlugin: (1) PreviewView VISIBLE berukuran batas-WebView SEJAK diciptakan — permukaan terpasang saat bind, tak bergantung setFrame (WebView tetap pekat sampai frame tiba, tanpa kilat); (2) hideOverlay cukup pulihkan WebView pekat (GONE+0×0 dulu membunuh permukaan + rekonfigurasi sesi); (3) fallback otomatis: streamState masih IDLE 3 dtk setelah frame dipasang → PreviewView dipindah KE DEPAN WebView (setFrame menjawab above=true, sekali per sesi hidup plugin — kamera tetap terlihat di perangkat yang tak merender TextureView di belakang WebView transparan); (4) stopRec: rekaman ADA (walau Start belum tiba) dihentikan & tunggu Finalize — dulu dijawab none mentah (akar langsung "Rekaman kosong"); (5) startRec gagal dgn audio → retry sekali TANPA audio (HAL pemilih kombow); (6) generation counter event rekaman (Finalize basi tak menabrak take baru) + penanda build utk verifikasi dex. FIX WEB: CameraScreen kirim ulang rect saat status 'live' (menutup race), tangani jawaban above (lepas kelas natcam), toast "Rekaman kosong" kini menyebut ALASAN (perekam tidak pernah aktif / galat / 0 byte — diagnosa lapangan berdata); useCamera simpan hasil stopRec utk toast itu; app.css: html.natcam ikut transparan (latar kanvas dulu mewarisi body). Browser/PWA: NOL perubahan perilaku (semua di balik gerbang nativeCamOk()). R77a: PERBAIKAN 3 BUG LAPANGAN APK#4 (v2.74-r76): (1) UI TERTUTUP PRAATINJAU — PreviewView kini DI BELAKANG WebView (addView indeks 0 + WebView transparan + jendela DOM html.natcam; bringToFront dicabut) — semua kontrol web terlihat & tersentuh DI ATAS pratinjau; (2) VIDEO LANGSUNG BERHENTI/BUSY — tiga akar: poller JS mematikan rekaman baru sebelum event Start CameraX tiba (kini recTickDecision dgn grace 4 dtk + seenStart), open beruntun ditolak busy (kini ANTREAN dua sisi: natSessionQ JS + openQueue Java — pindah kamera cepat / keluar-masuk layar / jeda rekam suara aman; close-dobel basi dihapus — dulu membunuh sesi pengganti), rekaman basi menggantung aktifRecording (kini dibersihkan di startRec & fallback 4 dtk stopRec) + videoSupported kini dibaca JUJUR (videoOk — pil VIDEO dilumpuhkan dgn pesan jelas; Java: tangga fallback FHD→HD sebelum nyerah); (3) MIKROFON — izin RECORD_AUDIO kini diminta saat open kamera + metode ensureMic sebelum rekam suara (dialog Android di momen tepat), pesan izin-ditolak ala APLIKASI (bukan pengaturan Chrome), rekam video tanpa-suara diberi tahu jujur saat merekam. R76: KAMERA FULL NATIVE (permintaan pengguna: "malah nggak bisa record video sama foto" di APK — jalur WebView tak andal): BARU plugin Android NativeCam (Java/CameraX, dipasang blok R76-APK) + BARU src/lib/nativecam.ts (jembatan tanpa dependensi @capacitor/*, pola global Capacitor R72) + MODIF useCamera (backend native dgn API publik sama: open/close per facing/nonce, jepret still sensor cap 4096x3072 via readChunk per-bongkah, rekam MP4 H.264+AAC bitrate ladder profil A/B/C + watchdog 78MB/3mnt DUA LAPIS native+JS + auto-SIMPAN take yang berhenti otomatis — jalur web lama membuangnya diam-diam, web tak diubah), CameraScreen (overlay pratinjau native mengikuti rect <video> via ResizeObserver + ketukan tembus ke WebView, await startRec, fokus titik ketuk, pesan izin-ditolak ala aplikasi, LiveCast native = snapshot CCTV dari PreviewView — P2P WebRTC memang mustahil tanpa MediaStream, laptop otomatis fallback), livecast (param grab utk snapshot jalur native). Browser/PWA: NOL perubahan perilaku (jalur getUserMedia R75 utuh; semua gerbang nativeCamOk()). R75: KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur KUALITAS KAMERA (opsi A — analisis pengguna: "resolusi kamera/video tidak se asli native padahal sudah APK"): FOTO — capture() kini lewat stillCanvas() 3 jalur: (a) ImageCapture hanya bila kemampuan foto >=3200px (still sensor penuh — dulu diterima apa adanya walau hasil sekecil pratinjau), (b) BARU: bump momen-jepret — trek dinaikkan sesaat ke resolusi foto maksimum perangkat (photoBumpTarget, cap 4096x3072) -> tunggu frame berukuran baru (maks 900ms) -> ambil -> pulihkan pratinjau+torch+zoom (restoreAfterBump) — jalur utama di WebView Capacitor tempat ImageCapture sering tak tersedia (akar foto 1080p di APK), (c) fallback frame pratinjau (perilaku lama); VIDEO — mode video kini 1080p utk perangkat kuat + tier "Asli" (videoStartSize; dulu SELALU 720p — akar video tampak jauh di bawah native), bitrate tier Asli naik: profil A 4->6 Mbps, B 5->8 (C & tier kompresi tak disentuh — tuas penyimpanan admin); gubernur performa R69 dijeda saat bump (capBusyRef — CameraScreen tak mensampel frame beku). R74b: HOTFIX LOGIN APK — lapisan kedua origin: assertSameOrigin (cek CSRF worker) kini mengizinkan PERSIS origin shell native (https://localhost dkk) utk permintaan tulis — akar bug APK #2 "Permintaan ditolak." (403 bad_origin) saat login; lapisan CORS R74 sudah benar tapi lapisan ini terlupa disesuaikan; situs web lain tetap ditolak; web/PWA nol perubahan perilaku (hanya nomor versi). APK #2 (aset v2.71) TIDAK perlu dibangun ulang — perbaikan murni sisi server. BARU tests/native-origin.test.ts (9 uji: origin native lolos, asing/tanpa-origin/rusak ditolak, GET tetap bebas, ALLOWED_HOSTS dihormati). R74: KONEKTIVITAS NATIVE — APK kini bisa login (laporan lapangan APK #1: login gagal "Cannot read properties of null (reading 'gate')" karena path relatif di WebView Capacitor dijawab server lokal, bukan API; nama launcher juga masih 'Sekolah Lens' padahal branding admin sudah diganti): BARU worker/src/cors.ts (CORS minimal HANYA utk origin shell native https://localhost — ACAO eksplisit + allow-credentials + preflight OPTIONS 204; browser/PWA nol berubah), MODIF worker/src/index.ts (CORS dipasang di seluruh /api termasuk jalur error), MODIF worker/src/auth.ts (cookie sesi SameSite=None bila Origin native — Strict utk web), MODIF src/lib/native.ts (NATIVE_API_BASE + apiUrl() + apiCredentials()), MODIF src/lib/api.ts (semua panggilan via apiUrl; kredensial include di APK; FIX call(): jawaban 2xx non-JSON kini ApiError 'network' berpesan ramah — bukan TypeError null lagi; 204 = undefined sah), MODIF src/lib/branding.ts + albums.ts + cutout.ts + denoise.ts (apiUrl), MODIF src/main.tsx (service worker dilewati saat native), MODIF src/screens/AuthScreen.tsx + src/lib/devicegate.ts (pwaInstalled = standalone || isNativeApp — APK dihitung aplikasi terpasang oleh gerbang perangkat R63), BARU tests/native-api.test.ts (6 uji). Nama launcher APK diambil dari branding admin saat build (blok build aftek). R72: FONDASI HYBRID NATIVE (tahap H, jalur disetujui pengguna: R72 fondasi -> R73 toolchain Android di server-build 8GB -> R74 konektivitas native -> APK): BARU src/lib/native.ts (isNativeApp() — satu-satunya deteksi APK via globalThis.Capacitor suntikan runtime; browser/PWA selalu false; nol dependensi, BELUM dipanggil siapa pun = perilaku PWA nol berubah), BARU capacitor.config.ts (data polos utk npx cap mulai R73 di server-build: appId id.lazismu.sekolahlens, appName 'Sekolah Lens', webDir dist, androidScheme https; tak diimpor, tsc tak memeriksanya), BARU tests/native.test.ts (4 uji). R71: DUAL PANE LUAS (OPSI B, permintaan pengguna): ambang dual pane galeri diturunkan 960->800px (dualpane.ts + blok @media app.css — satu sumber) sehingga HP besar saat mendatar (812-844px) & tablet besar tegak (810-834px) kini dapat panel Detail menempel di Galeri; kunci lanskap R67 dilepas HANYA utk Galeri bila lebar layar >=800px (keputusan murni landBlockActive di orient.ts, dipakai App.tsx via useDualPane; HP kecil lanskap <800px tetap kartu "putar tegak"; layar daftar/pengaturan/ulas/kendali & PC tak tersentuh sama sekali); panel .sheet tetap bisa digulir di layar pendek. R70: OFFLINE RAPI — service worker v17: app shell ('/' & '/admin') disegarkan otomatis (install + tiap navigasi sukses di-throttle 30 menit + ketukan halaman), html baru hanya dipasang bila semua asetnya siap (membasmi layar kosong & rollback diam-diam ke build purba saat offline), fallback navigasi per-path (/admin -> admin; jalur lain -> halaman offline jujur), aset build lama dipangkas + URL berquery tak pernah disimpan (cache tak lagi menumpuk), ikon/manifest/nama aplikasi kini bisa offline; banner offline global satu baris (data aman di perangkat, sinkron otomatis); toast anti-banjir (pesan identik tak menumpuk, maks 4); pesan error jaringan jujur saat offline; sel galeri foto cloud tanpa pratinjau tampil kartu 'Di cloud' yang rapi. R69: GUBERNUR PERFORMA kamera (laporan tim lapangan: pratinjau patah-patah/ngelag di HP menengah-bawah saat acara outdoor) — badai re-render dibasmi: waterpass digerbang 100ms+geser 0,5 derajat (dulu setTilt di laju sensor 60Hz me-render ulang seluruh layar), jam perekam jadi RecClock baca-ref (dulu setState 250ms selama merekam); buffer analisis bingkai (kanvas statistik + Float32Array) dipakai ulang tanpa alokasi baru tiap 260ms; HP lemah memulai pratinjau 720p (foto tetap upaya resolusi penuh via ImageCapture); gubernur fps otomatis: analisis dilambatkan 520ms lalu pratinjau diturunkan 720p bila tetap berat — dijeda selama merekam, pemulihan tanpa flip-flop. R68: rel alat kamera lanskap (lampu/grid/info/PRO) pindah ke POJOK KIRI ATAS; rana tetap kanan-bawah; menu PRO lanskap = IKON-SAJA 3×3 tanpa teks (nilai = lencana kecil; teks penuh menunggu tegak) — permintaan pengguna: biar enak dilihat & tak mengganggu UI lanskap yang kecil. R67: mode lanskap ringkas — lanskap HP/tablet sentuh HANYA untuk memotret: layar Kamera tampil dengan tombol penting saja (rana, pilihan Foto/Video, grid, lampu, tombol info + dialog penjelas), SEMUA layar lain (galeri/daftar/pengaturan/ulas/kendali) diganti kartu "putar HP ke posisi tegak" + tombol Buka Kamera; nav bawah & sidebar disembunyikan saat mendatar; PC/laptop & posisi tegak tak tersentuh; menggantikan R65 (kunci galeri + lencana gembok) dan R66 (perapian tata letak lanskap kamera) yang dicabut kembali ke basis. R64: super admin lintas workspace (tab Media di /admin: satu akun super [admins.super, D1 0019, dibuat via make-super-admin.mjs] dapat melihat media semua workspace + menyalin lintas workspace scope EVERYTHING — berkas fisik baru di tujuan, kuota tujuan; admin biasa tetap tak bisa lihat media). R63: gerbang perangkat (perangkat BARU wajib: nama perangkat sah + PWA terpasang sebelum boleh menulis; selama belum: galeri thumbnail kabur + semua rute tulis 403 + sesi tamu 3 menit; perangkat lama dikecualikan; worker-side D1 0018 device_gate + sessions.gate_ok/gate_deadline). R62: keyboard dalam aplikasi (QWERTY+angka+simbol dasar via inputmode=none + papan overlay — viewport tak bergeser saat mengetik di Android; kolom numerik jadi papan PIN; PC tetap keyboard fisik; ↵=Enter, Selesai=tutup, ⌫ tahan=hapus berulang). R61: rasa native (zoom halaman browser dimatikan: pan-x/pan-y + meta + blok gesture Safari/ctrl-roda) + zoom gestural media Detail (pinch 2 jari, geser saat zoom, ketuk-dua-kali 1x↔2,5x, roda mouse, tombol +/−); usap antar-item tetap jalan saat belum zoom. R60: dual pane galeri (layar lebar ≥960px): Detail foto jadi panel kanan menempel — kisi galeri di kiri tetap hidup (klik kartu lain = item berganti, panah ‹› tetap jalan), kartu/baris aktif disorot; HP & tablet tegak tak berubah. 2.57 = R59: Quick Look (tahan kartu foto 0,4 dtk = pratinjau besar, 1 dtk = menu konteks — kini bisa juga di iPhone) + catatan folder (server D1 0017, strip + dialog sunting, tampil di semua perangkat); 2.56 = R58: lencana format MP4/WebM (grid/tabel/Detail), catatan jujur WebM + tombol Konversi ke MP4 (salinan baru _mp4, WebCodecs, hanya di perangkat sanggup); 2.55 = R57: UI ringkas masukan staf (kartu folder mendatar + elipsis, tombol folder/simpan ikon-saja, nama file di kepala Detail + info (i), editor+unduh 2 kolom, alat video jadi strip ikon, panah ‹› + usap antar item, meter puncak L/R saat rekam video, gelombang timeline saat rekam suara, menu sunting video disembunyikan di perangkat tanpa H.264); 2.54 = R56: PUTAR & BALIK ikon, cari di samping judul, mic di kamera + kamera mati saat rekam suara; 2.53 = R55: Ruang Kendali laptop; 2.52 = R54: mode siar HP; 2.51 = R52: HEIC + kolase + A4
export type Theme = 'dark' | 'light' | 'auto';
export interface PendingChild { name: string; className: string }
/** R47: persenjataan pra-jepret — pilihan anak & kegiatan SEBELUM memotret.
 * names kosong = sah (project umum); null = tidak dipersenjatai (hasil masuk draf ulas seperti dulu). */
export interface PreCap { names: string[]; className: string; note: string }

// ---- Rilis 18: Mode PRO ----
export type GridOpt = 'off' | 'thirds' | 'golden' | 'center' | 'level';
export type AspectOpt = 'free' | '4:3' | '16:9' | '1:1';
export type TimerOpt = 0 | 3 | 10;

/** Nilai preset — hanya hal yang relevan per adegan (geo & watermark tidak ikut preset). */
export interface ProPresetValues {
  grid: GridOpt;
  timer: TimerOpt;
  aspect: AspectOpt;
  histogram: boolean;
  peaking: boolean;
  expo: boolean;
  ev: number | null;   // null = otomatis
  iso: number | null;  // null = otomatis
  wbK: number | null;  // null = otomatis
}

// ---- Rilis 19: tema tampilan kamera ----
export type CamTheme = 'focas' | 'minimal' | 'dslr' | 'lumix';
export const CAM_THEMES: CamTheme[] = ['focas', 'minimal', 'dslr', 'lumix'];
export const CAM_THEME_LABEL: Record<CamTheme, string> = { focas: 'FOCAS', minimal: 'Minimal', dslr: 'DSLR', lumix: 'Lumix' };

export interface ProSettings extends ProPresetValues {
  preset: string;                 // id preset aktif ('standar' | 'potret' | 'aksi' | 'malam' | 'kustom')
  custom: ProPresetValues | null; // preset kustom tersimpan pengguna
  geo: boolean;                   // tanda lokasi (butuh izin lokasi browser)
  wmOn: boolean;                  // watermark aktif
  watermark: string;              // teks watermark (maks 40 kar.)
  camTheme: CamTheme;             // tema tampilan layar kamera (kosmetik saja)
}

// ---- Rilis 48: skala tampilan (per perangkat) ----
/** Tingkat skala UI — memperbesar/memperkecil teks, tombol, dan jarak di SELURUH aplikasi.
 * Hanya preferensi perangkat ini (layar & mata tiap perangkat berbeda), tidak ikut workspace. */
export type UiScale = 'kecil' | 'normal' | 'besar' | 'xl';
export const UI_SCALES: UiScale[] = ['kecil', 'normal', 'besar', 'xl'];
/** Faktor skala + label utk layar Pengaturan. 1 = tampilan bawaan selama ini. */
export const UI_SCALE_META: Record<UiScale, { k: number; label: string }> = {
  kecil: { k: 0.9, label: 'Kecil' },
  normal: { k: 1, label: 'Normal' },
  besar: { k: 1.15, label: 'Besar' },
  xl: { k: 1.3, label: 'XL' },
};
export const uiScaleFactor = (s: UiScale): number => (UI_SCALE_META[s] ?? UI_SCALE_META.normal).k;

// ---- Rilis 35: saklar modul AI (per perangkat) ----
/** Kunci saklar modul AI — nama kunci stabil, tersimpan di localStorage per perangkat. */
export interface AiModules { cutout: boolean; denoise: boolean; ocr: boolean; smart: boolean; twins: boolean; labels: boolean }
export type AiKey = keyof AiModules;
const DEFAULT_AI: AiModules = { cutout: true, denoise: true, ocr: true, smart: true, twins: true, labels: true };
/** Daftar modul utk layar Pengaturan (urutan tampil); desc jujur soal titik pancang & biaya. */
export const AI_MODULE_META: { key: AiKey; label: string; desc: string }[] = [
  { key: 'cutout', label: 'Potong latar', desc: 'Salinan foto baru dengan latar transparan — menu tiap foto & pilihan massal di galeri.' },
  { key: 'denoise', label: 'Bersihkan suara', desc: 'Redam derau audio/video jadi salinan WAV bersih — panel Detail media.' },
  { key: 'ocr', label: 'Baca teks (OCR)', desc: 'Ubah tulisan di foto jadi teks yang bisa dicari — panel Detail & tombol Indeks teks.' },
  { key: 'smart', label: 'Pencarian Pintar', desc: 'Cari foto berdasar makna, bukan kata persis — unduhan pertama ±136 MB (sekali saja).' },
  { key: 'twins', label: 'Cari kembar', desc: 'Tandai foto nyaris sama (retake/dobel) lewat sidik jari visual — tombol di galeri.' },
  { key: 'labels', label: 'Label pintar', desc: 'Saran label otomatis dari teks foto — berbagi mesin ±163 MB dengan Pencarian Pintar.' },
];
/** Saklar lama/rusak dianggap AKTIF — hanya false eksplisit yang mematikan (perilaku lama terjaga). */
function sanitizeAi(v: unknown): AiModules {
  const a = (v && typeof v === 'object' ? v : {}) as Record<string, unknown>;
  return {
    cutout: a.cutout !== false, denoise: a.denoise !== false, ocr: a.ocr !== false,
    smart: a.smart !== false, twins: a.twins !== false, labels: a.labels !== false,
  };
}

export interface Settings {
  theme: Theme; facing: 'environment' | 'user'; grid: boolean;
  activityName: string; lastCode: string;
  pendingChild: PendingChild | null;
  preCap: PreCap | null; // R47: persenjataan pra-jepret (null = hasil masuk draf ulas)
  seq: boolean;
  pro: ProSettings;
  ai: AiModules; // R35: saklar modul AI (per perangkat)
  videoProfile: 'a' | 'b' | 'c'; // R40: profil kompresi video per perangkat (dibatasi admin workspace)
  photoWebp: boolean; // R52: format foto hemat WebP per perangkat (kompresi foto jadi .webp, ±12-30% lebih kecil; server menerima image/webp)
  uiScale: UiScale; // R48: skala tampilan teks/tombol (per perangkat)
  adminShortcut: boolean; // UI1: tampilkan pintasan "Halaman Admin" di menu Lainnya (HP) & sidebar (PC) — khusus perangkat admin, default nonaktif
}
const KEY = 'sl.settings';

const GRID_OPTS: GridOpt[] = ['off', 'thirds', 'golden', 'center', 'level'];
const ASPECT_OPTS: AspectOpt[] = ['free', '4:3', '16:9', '1:1'];

export const DEFAULT_PRO: ProSettings = {
  grid: 'off', timer: 0, aspect: 'free', histogram: false, peaking: false, expo: true,
  ev: null, iso: null, wbK: null, preset: 'standar', custom: null,
  geo: false, wmOn: false, watermark: '', camTheme: 'focas',
};

const DEFAULTS: Settings = { theme: 'dark', facing: 'environment', grid: false, activityName: '', lastCode: '', pendingChild: null, preCap: null, seq: true, pro: DEFAULT_PRO, ai: { ...DEFAULT_AI }, videoProfile: 'a', photoWebp: false, uiScale: 'normal', adminShortcut: false };

/** R47: bersihkan persenjataan pra-jepret dari localStorage lama/rusak agar selalu valid. */
function sanitizePreCap(v: unknown): PreCap | null {
  if (!v || typeof v !== 'object') return null;
  const p = v as Record<string, unknown>;
  const names = Array.isArray(p.names) ? p.names.filter((x): x is string => typeof x === 'string' && x.trim().length >= 2).slice(0, 12) : [];
  const className = typeof p.className === 'string' ? p.className.slice(0, 12) : '';
  const note = typeof p.note === 'string' ? p.note.slice(0, 200) : '';
  if (!names.length && !note && !className) return null;
  return { names, className, note };
}

/** R40: bersihkan profil video dari luar (localStorage lama / rusak) — A bawaan. */
function sanitizeVideoProfile(v: unknown): 'a' | 'b' | 'c' {
  return v === 'b' || v === 'c' ? v : 'a';
}

/** UI1: bersihkan saklar pintasan admin dari luar (localStorage lama / rusak) — nonaktif bawaan. */
function sanitizeAdminShortcut(v: unknown): boolean {
  return v === true;
}

/** R52: bersihkan saklar WebP dari luar (localStorage lama / rusak) — nonaktif bawaan. */
function sanitizePhotoWebp(v: unknown): boolean {
  return v === true;
}

/** R48: bersihkan skala tampilan dari luar (localStorage lama / rusak) — Normal bawaan. */
function sanitizeUiScale(v: unknown): UiScale {
  return UI_SCALES.includes(v as UiScale) ? (v as UiScale) : 'normal';
}

/** Bersihkan nilai pro dari luar (localStorage lama / rusak) agar selalu valid. */
function sanitizePro(v: unknown): ProSettings {
  const p = (v && typeof v === 'object' ? v : {}) as Record<string, unknown>;
  const num = (x: unknown): number | null => (typeof x === 'number' && Number.isFinite(x) ? x : null);
  const timer: TimerOpt = p.timer === 3 || p.timer === 10 ? p.timer : 0;
  return {
    grid: GRID_OPTS.includes(p.grid as GridOpt) ? (p.grid as GridOpt) : 'off',
    timer,
    aspect: ASPECT_OPTS.includes(p.aspect as AspectOpt) ? (p.aspect as AspectOpt) : 'free',
    histogram: p.histogram === true,
    peaking: p.peaking === true,
    expo: p.expo !== false, // verifikasi eksposur aktif secara bawaan
    ev: num(p.ev),
    iso: num(p.iso),
    wbK: num(p.wbK),
    preset: typeof p.preset === 'string' && p.preset ? p.preset.slice(0, 20) : 'standar',
    custom: p.custom && typeof p.custom === 'object' ? sanitizePresetValues(p.custom) : null,
    geo: p.geo === true,
    wmOn: p.wmOn === true,
    watermark: typeof p.watermark === 'string' ? p.watermark.slice(0, 40) : '',
    camTheme: CAM_THEMES.includes(p.camTheme as CamTheme) ? (p.camTheme as CamTheme) : 'focas',
  };
}

function sanitizePresetValues(v: unknown): ProPresetValues {
  const s = sanitizePro({ ...DEFAULT_PRO, ...(v as object) });
  return { grid: s.grid, timer: s.timer, aspect: s.aspect, histogram: s.histogram, peaking: s.peaking, expo: s.expo, ev: s.ev, iso: s.iso, wbK: s.wbK };
}

export function loadSettings(): Settings {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) || '{}');
    return { ...DEFAULTS, ...raw, pro: sanitizePro(raw.pro), ai: sanitizeAi(raw.ai), videoProfile: sanitizeVideoProfile(raw.videoProfile), photoWebp: sanitizePhotoWebp(raw.photoWebp), preCap: sanitizePreCap(raw.preCap), uiScale: sanitizeUiScale(raw.uiScale), adminShortcut: sanitizeAdminShortcut(raw.adminShortcut) };
  } catch { return { ...DEFAULTS }; }
}
export function saveSettings(s: Settings) { try { localStorage.setItem(KEY, JSON.stringify(s)); } catch { /* */ } }

export const resolveTheme = (t: Theme, prefersLight: boolean): 'dark' | 'light' => (t === 'auto' ? (prefersLight ? 'light' : 'dark') : t);

export function applyTheme(t: Theme) {
  const mq = matchMedia('(prefers-color-scheme: light)');
  const apply = () => {
    const r = resolveTheme(t, mq.matches);
    document.documentElement.dataset.theme = r;
    document.querySelector('meta[name=theme-color]')?.setAttribute('content', r === 'dark' ? '#000000' : '#F8F9FA');
  };
  apply();
  if (t !== 'auto') return () => {};
  mq.addEventListener('change', apply);
  return () => mq.removeEventListener('change', apply);
}

const ACC = 'sl.account';
export interface CachedAccount { id: string; code: string; name: string; compression?: string; videoProfile?: string }
export const cacheAccount = (a: CachedAccount | null) => {
  try { a ? localStorage.setItem(ACC, JSON.stringify(a)) : localStorage.removeItem(ACC); } catch { /* */ }
};
export const loadCachedAccount = (): CachedAccount | null => {
  try { return JSON.parse(localStorage.getItem(ACC) || 'null'); } catch { return null; }
};

// ---- Identitas perangkat ----
export interface DeviceIdentity { id: string; label: string }
const DKEY = 'sl.device';
export function loadDevice(): DeviceIdentity {
  try {
    const d = JSON.parse(localStorage.getItem(DKEY) || 'null');
    if (d && typeof d.id === 'string' && d.id) return { id: d.id, label: typeof d.label === 'string' ? d.label : '' };
  } catch { /* */ }
  const d = { id: crypto.randomUUID(), label: '' };
  try { localStorage.setItem(DKEY, JSON.stringify(d)); } catch { /* */ }
  return d;
}
export function saveDeviceLabel(label: string): DeviceIdentity {
  const d = loadDevice();
  const n = { id: d.id, label: label.trim().slice(0, 40) };
  try { localStorage.setItem(DKEY, JSON.stringify(n)); } catch { /* */ }
  return n;
}
