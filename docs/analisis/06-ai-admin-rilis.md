# 06 — AI di Perangkat, Admin & Konvensi Rilis

> Analisa menyeluruh FOKAS / sekolah-lens-v2 — Tahap 06. Ditulis 2026-11-13.
> Sumber: src/lib/{cutout 271L, denoise 637L, ocr 198L, semantic 366L, ocrcorpus 95L,
> phash 208L, slabels 137L}.ts, worker/src/models.ts, public/sw.js v17 (186L),
> src/admin/AdminApp.tsx (1112L), src/lib/{devicelock,devicegate}.ts, scripts/r76 (pola
> patcher), kronologi revisi.

## 1. Filosofi AI: semuanya di perangkat, self-host, tanpa bundel

Tiga prinsip yang dijaga konsisten di SEMUA modul AI:

1. **Privasi** — foto, audio, teks OCR, hash, vektor: TIDAK SATU PUN diunggah.
   Semua komputasi di browser perangkat staf (janji sejak R26/R31).
2. **Self-host** — mesin + model di-host sendiri di R2 via rute publik `/api/models/*`
   (Cache HTTP immutable 1 tahun). TANPA CDN pihak ketiga, TANPA dependensi npm baru.
   Manifest `worker/src/models.ts` memakai daftar putih nama + dukungan Range.
3. **Tanpa membengkakkan bundel** — mesin (`ort`, `transformers`, `tesseract`)
   di-`import()` dinamis saat fitur pertama dipakai; model besar disimpan Cache API /
   IndexedDB supaya unduhan besar hanya sekali per perangkat.

Pola berkas berulang di setiap modul: **fungsi murni teruji unit** di atas + **bagian
DOM** di bawah (import dinamis, progress jujur, penyimpanan opsional yang gagalnya
ditelan). IndexedDB AI selalu TERPISAH dari DB utama (`sekolah-lens-slabels`,
`sekolah-lens-phash`, `sekolah-lens-ocr`, `r27-smart`) agar migrasi DB utama tak
tersentuh dan rollback revisi bersih tanpa jejak.

## 2. Tabel modul AI

| Fitur (revisi) | Mesin & model | Unduhan pertama | Cache | Input → output | Batas |
|---|---|---|---|---|---|
| Potong latar (R24) | ONNX Runtime Web 1.30 wasm 1-utas; MODNet-fp16 512 (13 MB, HP) / BiRefNet-1024-fp16 (115 MB, WebGPU saja) | ±27 / ±143 MB | Cache API `r24-cutout-models-v1` | foto → PNG latar transparan (SALINAN baru) | PNG hasil ≤ 24 MB (dikecilkan bertahap 1→0.75→0.56→0.42) |
| Bersihkan suara (R25) | DeepFilterNet3 via AudioWorklet + wasm-bindgen (dfn3-bg.wasm + model tar.gz, ±24 MB) | ±24 MB | Cache API `r25-denoise-v1` | audio/video → WAV mono 32 kHz SALINAN baru | sumber ≤ 300 dtk; WAV ≤ batas MAX_WAV_BYTES; 3 tingkat 12/24/40 dB |
| Baca teks OCR (R26) | tesseract.js 7 LSTM-only SIMD (core 3,9 MB) + `ind.traineddata` 1,2 MB | ±5,3 MB | IndexedDB oleh tesseract sendiri | foto → teks (tampil & salin; tidak diunggah) | sisi terpanjang ≤ 2200 px (foto 12 MP ±3× lebih cepat) |
| Pencarian pintar (R27/R28) | transformers.js 4.3.1 + e5-small q8 (118 MB) + tokenizer 17 MB + wasm ORT asyncify 26,5 MB | ±163 MB | IndexedDB `r27-smart` (vektor per item, kunci hash teks FNV-1a dua lapis) | teks item → vektor 384-d; kosinus vs `query:` | ambang SEM_MIN_SIM 0,55; wasm 1 utas (tanpa COOP/COEP) |
| Korpus OCR (R30) | tanpa mesin — penyimpanan teks OCR | 0 | IndexedDB `sekolah-lens-ocr` | teks OCR → ikut dicari kotak pencarian | 8.000 karakter/foto; bulk 200/putaran |
| Foto kembar (R31) | tanpa mesin — pHash 32×32 abu + DCT 8×8 + median → 64-bit hex | 0 (tanpa unduhan) | IndexedDB `sekolah-lens-phash` | foto → sidik jari; union-find pasangan hamming ≤ 6 → grup kembar | bulk 200/putaran; hash tak pernah diunggah |
| Label pintar (R32) | memakai ulang mesin E5 R27 (vektor `passage:` foto vs `query:` tiap label kosakata) | 0 (memakai mesin Pintar) | IndexedDB `sekolah-lens-slabels` | teks metadata + OCR (maks 1.200 char) → ≤ 4 saran label dari 30 kosakata tetap | ambang 0,55; bulk 200/putaran; tanpa unduhan foto |

### 2.1 Alur muat & fallback per modul

- **cutout.ts**: `ensureOrt()` import dinamis `/api/models/ort.min.mjs` → `getSession(model)`
  membaca Cache API (`sessBox` satu sesi, model fp16 single-thread wasm). Pilih model
  otomatis: `pickDefaultModel` = pointer halus + `'gpu' in navigator` → BiRefNet, lainnya
  MODNet. Preproses: NCHW dengan mean/std (MODNet=0.5; BiRefNet=ImageNet). Mask alpha
  digambar di kanvas kecil lalu `destination-in` komposit skala penuh. Hasil disimpan
  `saveCutoutPhoto` — rekaman `ready_to_upload` baru (metadata disalin, nama unik
  `_potonglatar`), thumbnail PNG alpha dijaga, `kick()` sinkron.
- **denoise.ts**: kode worklet = **string `WORKLET_SRC` verbatim** dari paket
  `deepfilternet3-noise-filter 1.3.0` (diekspor agar uji sandbox bisa memverifikasi
  byte-per-byte). Pipeline: decode → mono 48 kHz (OfflineAudioContext) → render lewat
  worklet DFN3 → **deteksi bypass**: 64 sampel pertama identik bit-per-bit = worklet
  passthrough (browser terlalu tua) → gagal JUJUR, bukan hasil palsu. Pemangkas jeda
  mesin `ENGINE_DELAY_48K = 1952` sampel (terukur lewat uji impuls) + ekor 4096.
  Hasil → WAV 32 kHz → `saveDenoisedAudio` (`ready_to_upload`, ikut antre unggah).
- **ocr.ts**: rantai 4 berkas same-origin; worker OCR dibuat sekali per sesi dan dipakai
  ulang; `activeProgress` meneruskan logger ke UI sesi aktif. `prepareImage` membakar
  orientasi EXIF + dasar putih untuk PNG transparan. Hasil kosong = error dengan saran
  ("teks CETAK yang jelas"). Fungsi murni: `mapOcrStatus`, `ocrTargetSize`,
  `cleanOcrText`, `countWords`.
- **semantic.ts**: tiga perbaikan R28 terdokumentasi di kepala berkas — (1) `remoteHost`
  WAJIB absolut (transformers.js 4.3.1 menolak relatif — pemeriksa berkasnya diam-diam
  menganggap tak ada), (2) konfigurasi wasm di `env.backends.onnx.wasm` (bukan `.env`
  di tengah), (3) keluaran tokenizer v4 = Tensor dengan `.data`, model menerima keluaran
  tokenizer langsung. Indeks per item: `textHash` FNV-1a 32-bit dua lapis sebagai
  penanda kedaluwarsa; cache hit = hash cocok. `rankByMeaning` mengembalikan SEMUA item
  terurut kemiripan (ambang diterapkan pemanggil via `applySimCut`). R32 membuka dua
  pembungkus minimal: `embedForLabels` & `embedLabelQueries` tanpa membocorkan Engine.
- **slabels.ts / phash.ts / ocrcorpus.ts**: pola identik — DB terpisah, bus EventTarget
  (`onXChange`), fungsi murni (plan/pick/target), `prune` yatim dibatasi akun sendiri
  (aman lintas akun), semua kegagalan ditelan karena fitur opsional.

### 2.2 Saklar per perangkat (R35)

Pengaturan → modul AI: tiap modul bisa dimatikan per perangkat (localStorage). Tombol UI
disembunyikan + pengaman `if (!ai.x) return` di handler. Alasan: HP lemah tak harus
memuat mesin; unduhan besar hanya untuk yang memang memakai.

## 3. Service worker v17 (`public/sw.js`, R70)

Masalah lama (v16): shell hanya di-precache saat instalasi PERTAMA; isi sw.js tak berubah
antar deploy → browser tak pernah memasang ulang → offline membuka build purba, dan bila
aset build lama dibuang browser → LAYAR KOSONG. Fallback navigasi selalu `/` (offline
`/admin` dibalas aplikasi staf — salah aplikasi).

Algoritma v17 (prinsip: **html baru hanya dipasang bila SEMUA asetnya siap**):
1. **Segarkan shell** (`/` dan `/admin`) saat: install, tiap navigasi sukses
   (throttle 30 menit), dan pesan `refresh-shell` dari halaman (R46 cek pembaruan).
2. **GC aset**: aset build lama yang tak lagi dirujuk oleh shell terbaru dipangkas;
   URL berquery (`/?slupd=...`) tak pernah disimpan.
3. **Fallback navigasi PER-PATH**: `/admin` → shell admin, lainnya → shell staf.
4. Yang bisa masuk cache: hanya `/api/branding*` (dinamis, dipakai offline); SEMUA
   `/api/*` lain tidak di-cache (media & data selalu jaringan/antrean sync).

## 4. Halaman admin (src/admin/AdminApp.tsx, 1112 baris)

Aplikasi kedua (rute `/admin`, shell terpisah) — boot: `GET /api/admin/session`; login
username+sandi. **5 tab** (UI1), tab aktif diingat sessionStorage:

| Tab | Isi |
|---|---|
| Ringkasan | Dasbor kartu angka (R51 #2): workspace aktif/total, foto+favorit, kuota terpakai + meter, perangkat 24 jam, percobaan masuk 24 jam; banner kuota ≥80% kuning / ≥95% merah (R51 #4, sinkron dengan toast staf); panel status sistem & pemulihan (gudang ok/down, jumlah berkas darurat R2, tombol "Pulihkan sekarang") — auto-refresh 30 dtk |
| Workspace | Buat workspace (nama + PIN opsional + kuota GB; kode & PIN ditampilkan SEKALI); tabel workspace: kunci/buka (kick semua sesi), reset PIN, ubah kuota, **kompresi media** (tier original→extreme R40), **profil video A/B/C** (batas atas perangkat R40 + tabel estimasi MB/menit per tier×profil), ekspor CSV (R51); panel Perangkat masuk: kick satuan/semua, **Project per perangkat** (R44: checkbox penetapan), **Delegasi capture** (R49: bebas/foto/video/blokir), **Ban total** (R51 #3) |
| Keamanan | Daftar perangkat diblokir total + buka blokir; laporan percobaan masuk staf & admin (R51 #3: filter "hanya gagal", kursor muat-lagi, ringkasan 24 jam, ekspor CSV); log aktivitas audit (label ramah AUDIT_LABEL ~30 jenis, kursor) |
| Tampilan & Sistem | Branding nama + ikon (dipotong persegi & diubah ke 192/512 px DI BROWSER admin); penjelasan kompresi & profil video; pemeliharaan penyimpanan manual (berkas yatim + reservasi kedaluwarsa) |
| Media (R64) | **Hanya super admin** — lihat & salin media lintas workspace: pilih workspace sumber + filter folder, kisi thumbnail lazy, detail media (pemutar + metadata lengkap), salin maks 10 berkas/250 MB ke workspace tujuan (kuota tujuan, metadata ikut, sumber utuh, tercatat audit) |

Pola UX admin: `confirm()`/`prompt()` bawaan (beda dengan aplikasi staf yang pakai
DialogHost), pesan sukses/gagal satu baris atas, semua aksi → refresh data terkait.

## 5. Kunci perangkat & gerbang (klien)

- **devicelock.ts (R43)**: kunci layar per perangkat — overlay PIN 6 digit + WebAuthn
  sidik jari; snapshot lock `getLockSnap` via `useSyncExternalStore`; isi aplikasi tetap
  hidup di balik overlay (sinkron lanjut).
- **devicegate.ts (R63)**: cermin kebijakan server — mode terbatas (konten media
  diblokir: galeri kabur, kelas `.gated`) / timer tamu (hitung mundur `gate_deadline`);
  `refreshGate` melapor nama perangkat + status PWA terpasang; lolos gerbang →
  `retryAll()` otomatis. Gerbang tidak berlaku di konsol admin (halaman web PC lembaga).

## 6. Konvensi rilis rXX (patcher)

Setiap revisi = folder `scripts/rXX/` berisi: `rXX_patch.mjs` (patcher), payload sumber,
side-file hash, `rXX-patch-report.txt`. Patcher bekerja jujur & idempoten:

1. **Gerbang 0** — sanitas root (pohon sekolah-lens-v2).
2. **Gerbang 1** — integritas payload (hash & ukuran side file).
3. **Gerbang 2a** — GUARD daftar berkas: status luar berkas yang dipatch harus v(N-1)
   (menjamin tidak ada pihak lain yang mengubah berkas lain).
4. **Gerbang 2b/2c** — precheck basis: berkas kunci harus v(N-1); sudah v(N) → skip
   (idempoten, aman re-run). Berkas di luar dugaan yang berubah = forensik + timpa.
5. **Pasang** → **vitest** (seluruh suite) → **build** → **deploy** → **ASAP 11 titik**
   (pemeriksaan pasca-deploy). Env skip per langkah (`R76_SKIP_*`), backup `.rXX`
   otomatis sebelum edit.

Contoh R76 (kamera native APK): 6 berkas (nativecam.ts baru, useCamera, CameraScreen,
livecast, settings versi 2.74, test 23 uji), gerbang 62 berkas, browser/PWA NOL
perubahan perilaku.

### 6.1 Kronologi revisi (ringkas)

| Revisi | Isi |
|---|---|
| R17 | Album berbagi publik (modul worker mandiri + halaman `/s`) |
| R22–R23 | Folder galeri; pindah logis vs salin fisik |
| R24–R28 | Potong latar; bersihkan suara; OCR; pencarian pintar + perbaikan rutin R28 |
| R29–R35 | Mode tampilan; korpus OCR; foto kembar pHash; label pintar; dasbor penyimpanan; bersih salinan lokal; saklar AI; dasbor UI admin |
| R39–R46 | Editor foto; profil video A/B/C; editor video; kunci layar; project per perangkat; bagikan folder; cek pembaruan otomatis |
| R49–R53 | Delegasi capture; favorit; dasbor+ban+laporan masuk; kolase & A4; live view |
| R55–R62 | ControlRoom; modal Detail; WebM→MP4; Quick Look; catatan folder; arbitrasi zoom; keyboard in-app |
| R63–R64 | Gerbang perangkat (mode terbatas/tamu); super admin lintas workspace |
| R67–R71 | Kunci lanskap; SW v17 shell selalu segar; kunci lanskap lanjutan |
| R74–R77i | CORS shell native (APK); penulisan ulang kamera web; kamera full native APK #4; varian perbaikan r77a–r77i |
| **R78** | (revisi ini) code splitting per layar + vendor chunk + fast path pencarian — startup JS 755→382 KB, ketikan pencarian 10k foto 290→27 ms |

## 7. Risiko & tech-debt (tahap ini)

1. **Modnet q8 rusak** (terbukti di sandbox) → MODNet-fp16 dipakai; komentar R24
   memperingatkan agar tidak kembali ke q8. Model besar BiRefNet hanya berguna di
   Chrome/Edge terbaru — di HP nyaris pasti tak terpakai (benar, tapi 115 MB aset
   tetap di-host).
2. **semantic.ts single-thread wasm** (tanpa COOP/COEP): indeks 1.000 foto = 1.000
   forward pass e5 berurutan di utas utama — bisa beberapa menit di HP lemah; sudah
   ada cache + progres, tapi tak ada antrean latar. Kandidat: Web Worker + proxy.
3. **denoise decode seluruh berkas ke AudioBuffer** — video 5 menit = ratusan MB PCM
   di memori; gerbang 300 dtk + batas WAV melindungi, tapi HP RAM kecil tetap bisa
   kehabisan sebelum gerbang (decode dulu baru tahu durasi).
4. **AdminApp masih `confirm()`/`prompt()` bawaan** — tak konsisten dengan DialogHost
   aplikasi staf; prompt blokir total tanpa validasi panjang alasan.
5. **AdminApp 1.112 baris satu komponen** (~50 useState) — pola sama dengan
   GalleryScreen; kandidat pecah per tab.
6. **Tidak ada kunci rate-limit di admin UI** — mengandalkan server (rate limit login
   ada); logout tak membersihkan sessionStorage tab aktif (kecil).
7. **Kronologi revisi hanya hidup di komentar + folder scripts** — dokumen ini kini
   memetakan ringkasannya; tanpa docs/ resmi, pengetahuan R55–R77 rawan hilang.
8. **sw.js hanya caching branding** — shell refresh bergantung navigasi/throttle 30
   menit; pemakai yang jarang membuka aplikasi bisa tetap jumpa build lama sekali
   (namun GC aset mencegah layar kosong — risiko inti sudah ditutup).

## 8. Catatan performa AI (relevan R78)

- Semua mesin AI di-import dinamis → tidak satu pun masuk chunk awal; chunk galeri
  (220 KB lazy) memuat TANPA mesin AI.
- Unduhan pertama besar (163 MB Pintar) adalah pengalaman terburuk — mitigasi UI:
  dialog "jujur soal biaya" sebelum mengaktifkan + progres per berkas + saklar R35.
- pHash & OCR-bulk adalah operasi paling murah (tanpa mesin / mesin 5 MB); ideal
  dijalankan dulu sebelum Pintar.
