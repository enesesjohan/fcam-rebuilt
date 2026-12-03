# 03 — Kamera & Media

> Analisa menyeluruh FOKAS / sekolah-lens-v2 — Tahap 03. Ditulis 2026-11-13.
> Sumber: src/camera/{useCamera,promode,recorder}.ts, src/screens/CameraScreen.tsx,
> src/components/{AudioRecorder,PreCapForm,FrameStrip}.tsx, src/lib/{compression,perf,
> waveform,nativecam,heic,frameName,livecast,orient,dualpane,kbd,nativefeel,deviceinfo}.ts.

## 1. Dua backend kamera, satu API

`useCamera` adalah lapisan abstraksi: di browser/PWA backend **getUserMedia/MediaRecorder**;
di APK backend **plugin native CameraX** (deteksi `nativeCamOk()`). Semua keputusan kualitas
berbagi sumber kebenaran murni yang diuji unit (`camera-quality.test.ts`): `videoStartSize`,
`photoBumpTarget`, `nativeVideoQuality`.

## 2. Siklus hidup kamera web

- Efek utama (dep: facing, nonce, mode) → `start()`: bersihkan dulu (`discardRec`, `stop`),
  cek `getUserMedia` + secure context, pilih resolusi (HP lemah 720p via `isLowEndDevice`:
  deviceMemory ≤ 3 GB atau core ≤ 4), minta stream; video mode minta audio sekaligus,
  fallback tanpa audio bila izin ditolak.
- `visibilitychange`: sembunyikan tab = `discardRec` + stop; kembali = start ulang
  (kecuali sedang mode rekam suara — `suspended`).
- Cleanup: stop semua track + `srcObject = null`.
- Status jujur: starting/live/paused/denied/unavailable/busy/unsupported/error.
- Retry (`nonce++`) dipakai semua jalur pemulihan.

## 3. Pipeline jepretan foto (3 jalur, R75)

`capture()` → `stillCanvas()`:
1. **ImageCapture** bila `imageMaxWidth ≥ 3200` (still sensor penuh) — syarat ukuran jujur
   agar hasil sekecil pratinjau tidak menyamar "penuh".
2. **Bump momen-jepret** (jalur utama WebView/APK): naikkan trek ke resolusi maksimum
   (cap 4096×3072), tunggu frame berukuran baru (maks 900ms) + 130ms exposure settle,
   ambil, lalu `restoreAfterBump` (resolusi, torch, zoom). Dijaga `capBusyRef` agar
   gubernur performa menjauh.
3. **Frame pratinjau** — fallback terakhir (dan satu-satunya saat merekam).

Pasca-proses `finishCanvas`: potong rasio (center-crop `cropRect`) + watermark
(`drawWatermark`), kualitas JPEG dari tier workspace. Native: sama persis dari still JPEG
sensor (dibaca per-bongkah → `nativeReadFile`).

## 4. Pipeline video

- **Codec**: MP4 (avc1+aac) dulu demi iPhone, fallback WebM VP9/VP8 (`pickRecorderMime`).
- **Bitrate ladder** (compression.ts): profil A/B/C (batas atas admin) × tier workspace
  (Asli/…/Ekstrem). Contoh: A+Asli = 6 Mbps; cap resolusi video terpisah dari foto.
- **Batas rekam dinamis** `videoMaxRecMs`: min(plafon 3 menit, 78 MB ÷ bitrate) — hasil
  selalu lolos batas unggah 80 MB.
- **Watchdog**: timeout otomatis stopRec; web jam di REF (`recMsRef`, 250ms, nol re-render);
  native poller 250ms (`pollNativeRec`) + watchdog dua lapis (native 78MB/3mnt + JS),
  `recTickDecision` dengan grace 4 dtk agar rekaman baru tidak dipatikan sebelum event
  Start CameraX tiba (akar bug R77a "video langsung berhenti").
- **Anti dobel simpan native**: `natFinishRef` single-flight + `natUserStopRef`;
  hasil watchdog otomatis disimpan via `onRecordingAutoFinished`.
- **Rekam suara (R56)**: kamera disuspend (trek distop, sensor benar-benar mati), dialihkan
  ke AudioRecorder; kembali via `unsuspend()`.

## 5. Pipeline audio

`AudioRecorder.tsx`: izin APK via plugin dulu (`nativeEnsureMic`), getUserMedia audio,
pilih mime audio yang didukung, MediaRecorder 96 kbps, batas durasi (MAX_REC_SEC) dengan
toast, waveform `WaveMeter` (attach saat rec/paused, detach di cleanup, AudioContext
ditutup + rAF dibatalkan — disiplin), blob → URL revoke lama dulu (tidak bocor),
validasi "rekaman terlalu pendek".

## 6. Mode PRO (promode.ts)

- Analisis frame: `processFrame` tiap 260ms (adaptif 520ms saat governor level ≥1),
  statistik luminansi/histogram 64 bin/Laplacian ke buffer **yang dipakai ulang**
  (tanpa alokasi baru — tekanan GC diredam R69).
- Panel: zoom (applyConstraints, dibulatkan ke step), fokus ketuk (single-shot), EV/ISO/
  WB-K/fokus-manual dengan **verifikasi jujur** (`applyPro` membaca ulang `getSettings`,
  toleransi step/2%) — hasil 'applied'/'rejected'/'unsupported'; `resetPro` ke otomatis.
- Preset bawaan (Standar/Potret/Aksi/Malam) + preset kustom per perangkat.
- Grid (thirds/golden/center/waterpass), timer 0/3/10, rasio 4:3/16:9/1:1.

## 7. Governor performa (R69, perf.ts — murni + diuji)

Empat sumber jank dulu dibasmi: waterpass 60Hz re-render (gerbang `tiltShouldUpdate`:
100ms + 0,5°), jam rekam setState (kini ref), alokasi buffer analisis (kini reuse),
pratinjau 1080p dipaksa (kini 720p di HP lemah). Gubernur runtime: sampel fps tiap detik
(`getVideoPlaybackQuality`) → level 0→1 perketat (520ms) → level 2 turunkan pratinjau ke
720p (HANYA saat tidak merekam); pemulihan hanya melonggarkan kadens, resolusi tidak
dinaikkan otomatis (tanpa flip-flop). Dijeda saat bump & merekam & tab tersembunyi.

## 8. Jalur native APK (R72–R77i, nativecam.ts)

- Deteksi `isNativeApp()` via global Capacitor suntik runtime; nol dependensi npm.
- **Antrean sesi `natSessionQ`** (JS) + openQueue Java: open/close/open beruntun tidak
  pernah balapan (akar "kamera mati" R77a).
- R77i hotfix Galaxy Note20 Ultra: PreviewView dibuat VISIBLE berukuran penuh sejak awal
  (dulu GONE 0×0 → permukaan tak terpasang → "viewfinder abu-abu"), fallback pemindahan
  ke depan WebView bila streamState IDLE 3 dtk; `setFrame` dari ResizeObserver.
- Video native: MP4 H.264+AAC, ladder bitrate, fallback FHD→HD, retry startRec tanpa
  audio bila HAL menolak, generation counter event (Finalize basi tidak menabrak take baru).
- EV tersedia; ISO/WB/fokus manual jujur 'unsupported' di native.

## 9. Pra-jepret (PreCap) & alur ke Review

`PreCapForm` menyenjatai pilihan anak/kelas/catatan SEBELUM memotret (settings.preCap).
`doShoot` → capture → kompresi (tier) → `saveDraft` (state `needs_review`) → thumbnail
(poster video) → opsional `sendPrecap` ke laptop (R53 remote shutter preview) →
navigasi ReviewScreen untuk penamaan; checklist "anak berikutnya" (R47) disiapkan di
`advanceChecklist` — memotret per anak jadi satu gerakan.

## 10. Risiko, bug potensial, tech-debt

1. **Bump foto memblokir ≤ 1 detik di jalur tunggal UI** (while + sleep 60ms) — di HP lemah
   terasa kaku sekali jepret; kandidat: potong tunggu bila frame tidak tumbuh.
2. `stillCanvas` membaca `rec.current` untuk keputusan, tapi native jalur capture saat
   merekam memanggil `capturePhoto()` CameraX — aman di Java, tapi perilaku beda web
   (web menolak bump saat rekam). Tidak bug, tapi beda kualitas hasil per platform.
3. `applyZoom` membulatkan ke step lalu `setZoomState` lokal — bila perangkat diam-diam
   menolak, label zoom bisa lebih optimis dari kenyataan (tidak diverifikasi seperti PRO).
4. Chunk video menumpuk di `chunks` ref sampai stop (78 MB maks) — memori puncak ~2× ukuran
   video saat onstop membentuk Blob; masih aman di bawah batas 78 MB, tapi di HP RAM kecil
   bersama pratinjau 1080p, dekat batas.
5. `start()` dijalankan ulang penuh saat ganti mode photo↔video (stream dibuka ulang) —
   kedip sesaat; disengaja demi constraints audio, catatan UX saja.
6. Watermark/rasio diterapkan saat jepret (bukan editable) — sesuai prinsip "jangan ubah
   berkas tanpa seizin", tapi berarti salah seting = jepretan ulang.

## 11. Catatan performa & memori

Kode kamera saat ini **sangat disiplin**: semua listener/track/interval dibersihkan di
cleanup tiap efek; jam & tilt tidak lagi memicu re-render; buffer analisis reuse; suspend
benar-benar mematikan sensor. Beban runtime yang tersisa sebagian besar tak terhindarkan
(decode/encode canvas) dan sudah dikurung di jendela `capBusyRef`.
