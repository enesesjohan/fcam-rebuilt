# 05 — UI & Layar

> Analisa menyeluruh FOKAS / sekolah-lens-v2 — Tahap 05. Ditulis 2026-11-13.
> Sumber: src/App.tsx, src/main.tsx, src/screens/{Gallery 2813L, Review 156L, Lists 339L,
> Settings 617L, Auth 110L, ControlRoom 202L, Camera 1276L (tahap 03)}, src/components/* (21
> berkas, 3.417 L), src/lib/{dualpane,pinchzoom,quicklook,folders,copyclip,zip,a4export,
> kolase,videoeditor,audiostudio,...}.ts.

## 1. Kerangka aplikasi (App.tsx, 322 baris)

**Boot 3 fase**: `loading` → `api.session()` → `ready` (atau `auth` bila 401). Offline saat
boot: **akun cache di localStorage dipakai** (`loadCachedAccount`) — aplikasi tetap terbuka
penuh walau server tak terjangkau; ini pilar offline-first di level shell.

**Navigasi**: pushState + `popstate` — tombol mundur Android bekerja (depth counter);
`key={screen:id}` di div layar memaksa remount per layar (state layar tidak dibawa pindah).

**Lapisan global di atas layar** (urutan render):
1. Sidebar (≥ lebar tertentu) + BottomNav (HP, 5 tombol) — disembunyikan saat lock/lanskap.
2. `GateBanner` (R63) — mode terbatas: daftar syarat (nama perangkat ✓/•, app terpasang ✓/•)
   + hitung mundur sesi tamu; klik "Periksa ulang" → `refreshGate`. Gerbang baru lolos →
   `retryAll()` otomatis (antrean tertahan dicoba lagi).
3. `offban` (R70) — banner offline global satu baris.
4. `LockScreen` (R43) — PIN 6 digit + sidik jari (WebAuthn) overlay; isi di baliknya tetap hidup.
5. `DialogHost` + `Toaster` — dialog aplikasi (pengganti confirm/alert) & toast.

**Perilaku khusus**:
- R67/R71 lanskap: perangkat sentuh mendatar → semua layar non-kamera diganti `LandLockCard`
  ("putar HP tegak") TANPA membongkar state di belakangnya; galeri dibebaskan bila layar ≥800px.
- R46 cek pembaruan: 4 dtk setelah buka, tiap 6 jam, saat kembali visible ≥1 jam; toast sekali
  per build (penanda sessionStorage). R70: `refresh-shell` ke service worker v17.
- R51 #4: peringatan kuota ≥80% (sekali per hari; ≥95% = merah).
- R63 efek klien gerbang: deadline tamu dihitung mundur di klien; PWA standalone melapor otomatis.
- R78: 5 layar berat = `React.lazy` + `<Suspense>`; Camera + Auth tetap eager (jalur utama memotret).

**main.tsx**: tema & skala UI diterapkan SEBELUM render (tanpa kedip), `installNativeFeel`
(blok gesture zoom halaman), `installKbd` (R62: keyboard in-app Android), SW hanya PROD+non-APK.

## 2. Galeri (GalleryScreen, 2813 baris) — layar terdalam

### 2.1 Sumber data & pipeline tampilan
```
listPhotos(account) ──useDb──► photos (semua foto workspace, IndexedDB)
pool = filter per mode (galeri: semua | folder: ikut folder aktif)
index = buildSearchIndex(pool, ocrTextMap)        ← R78: dibangun SEKALI per pool
matched = pool → photoMatches(filters, index) → filter kembar → filter label pintar
filtered = matched → tab status + GPS + favorit + hasil Pintar (simMap)
sorted = urut kemiripan (Pintar) ATAU sortPhotos(sortKey, sortDir)
render = VirtualGrid (kisi) | tabel paginasi 200 | baris rincian paginasi 200
```
Semua tahap `useMemo` — ketikan pencarian hanya menyentuh tahap filter/sort terakhir.
`useDeferredValue(q)` menjaga ketikan tetap responsif; `rows` reset ke 200 saat filter berubah.

### 2.2 Tiga mode tampilan (R29, tersimpan localStorage)
- **Kisi** — `VirtualGrid` (komponen 65 L): absolute positioning per sel, rAF-throttled scroll,
  ResizeObserver, OVERSCAN 4 baris, minCell 110px HP/150px PC, kolom otomatis 3–16 manual (R22).
- **Tabel** — 10 kolom, paginasi +200.
- **Rincian** — kartu thumbnail + metadata + chip (kata OCR, kembar, favorit, label AI).

### 2.3 Pencarian & saringan
- Filter chips: project (dari `listProjects`, R44: device-limited ikut policy), kembar (R31),
  label pintar (R32, top-10 label terbanyak).
- Bar saringan: kelas / perangkat / GPS / favorit (R50) / periode preset.
- Urutkan: waktu-ambil / nama / kelas / ukuran / perangkat / status + arah.
- **Pintar (R27)**: tombol di kotak cari; Enter → `rankByMeaning` (e5-small di perangkat);
  hasil = `simMap` (id→kemiripan), urut kemiripan, cut `SEM_MIN_SIM`; dialog pertama kali
  menjelaskan biaya (±136 MB unduhan pertama) — "jujur soal biaya". Kata persis dimatikan saat
  Pintar aktif (`effTokens=[]`); saringan lain tetap bekerja.
- **R78 fast path**: `buildSearchIndex` per pool (blob teks + himpunan kata global); fuzzy
  per-token di-cache — 10k foto: ~27 ms/ketukan (dulu 290 ms).

### 2.4 Modal Detail (R57) — pemutar media + studio
Kepala ringkas: nama file + lencana WebM/MP4 + tombol (i) + panah ‹› (nav antar item mengikuti
urutan daftar aktif; keyboard ←→; usap 56px; **arbitrasi zoom R61**: usap di 1× = pindah item,
saat zoom = geser media — mesin `PinchZoom` + `hardReset` per item).
Strip alat ikon (akordeon, satu panel terbuka):
- Video: tag momen (R18b, localStorage) / potong (R19, re-encode + progres) / sunting
  (R41 WebCodecs, gerbang jujur `h264EncodeSupported`) / konversi WebM→MP4 (R58, perbaikan
  iPhone) / ambil suara WAV (Rilis 20) / bersihkan suara (R25 denoise AI).
- Audio: bersihkan suara.
- Foto: Editor (R39) + Unduh 2 kolom; OCR (R26) + simpan ke korpus; label pintar (R32) saran;
  foto kembar terdeteksi (R50) daftar pembanding.
Bawah: Ubah / Favorit / Coba lagi / Tetap-kirim-Lewati (dupHold) / Bagikan / Ekspor /
**Hapus salinan lokal** (R34, hanya `synced`) / Hapus (dengan teks jujur perangkat vs cloud).

### 2.5 Mode folder (R22–R23)
Breadcrumb akar→sub; bar aksi ikon: folder baru / Tempel / Bagikan (R45) / catatan (R59) /
ubah nama / hapus. Tampilan folder: baris ringkas (HP) atau kartu (PC).
**Pindah = logis** (`moveSelectedToFolder` → server PATCH folder_id); **Salin = fisik**
(papan salin `clip` + Tempel → POST /api/photos/copy → berkas baru).
**Tarik-lepas (R23)**: pointer manual penuh — tahan 320 ms → ghost elemen, `elementFromPoint`
→ droptarget breadcrumb/folder; klik disekat; semua listener dibersihkan (`dragCleanRef`).

### 2.6 Mode Pilih (massal)
Selbar: pilih-semua, Bagikan (maks 10), Ekspor ZIP (folder per kelas + CSV), pindah project,
ubah kelas, favorit ±, salin, **Kolase 1:1** (R52), **A4 300 DPI** (R52), potong latar (R24),
pindah folder, hapus (pesan jujur berapa yang ikut terhapus di cloud).

### 2.7 Alat AI massal (R30/R31/R32)
Tiga dialog dengan pola identik: rencana (`pickXTargets` + cap per putaran), jalankan satu
per satu, tiap hasil langsung tersimpan (kemajuan tak hangus), **5 gagal beruntun = berhenti
jujur**, tombol Hentikan. OCR butuh unduhan blob (cloud diunduh sementara); label pintar
TANPA unduhan foto (teks saja); pHash cepat 32×32+DCT tanpa mesin.

### 2.8 Quick Look (R59)
Tahan kartu ±0,4 dtk = pratinjau besar (lepaskan = tutup); ±1 dtk = menu konteks; geser >10px
= batal (maksud menggulir). Vibrate 12ms saat pratinjau. Nonaktif saat mode seret.

### 2.9 Komponen kisi
`Cell` (kisi, tombol bg-image + badge status/WebM/audio/OCR/kembar/favorit + "Di cloud"
placeholder + gerbang kabur via kelas `.gated`), `Row` (tabel), `DetailRow` (rincian).
Semua: `ensureThumb` + `useObjectUrl` (revoke disiplin), `active` → scrollIntoView (dual pane).

## 3. Layar lain

- **Review (156 L)**: satu draft → `PreCapForm` (nama/kelas/catatan/nama-bersama; validasi
  shared/validation; preset "anak berikutnya" dari checklist), aksi: Simpan (finalize →
  `ready_to_upload` → kick sinkron), Retake (discard → kamera), Buang (discard → galeri),
  ambil frame video. Sukses → toast + balik kamera untuk lanjut checklist.
- **Lists (339 L)**: 3 tab — Anak (impor massal `parseChildLines`, edit, hapus), Project
  (3 tipe: per_anak / per_anak_catatan / umum; buat/hapus; **Ekspor ZIP per project**),
  Checklist (progres pemotretan per anak). R44: perangkat dibatasi tak bisa buat/hapus project.
- **Settings (617 L)**: 6 tab — Kamera (identitas perangkat + pelapor gerbang, uji kamera,
  info sistem + probing kamera per perangkat, profil video perangkat dgn batas admin),
  Penyimpanan (kuota cloud + persen, estimasi lokal + mint persisten, **dasbor penyimpanan
  R33** (rincian: tak-terpetakan/komposisi cloud), modul AI saklar per perangkat (R35),
  unduh massal dua-langkah (R29), bersih salinan lokal massal (R34) + progres), Jaringan
  (URL/API, jalur native R74), Perangkat, Tampilan (tema, skala UI, kunci layar R43 + sidik
  jari), Akun (ganti PIN, keluar).
- **Auth (110 L)**: login kode+PIN / aktivasi bootstrap; kirim `device/deviceId/deviceName/
  pwaInstalled`; `setGate` dari respons (R63); label perangkat otomatis dari UA bila kosong.
- **ControlRoom (202 L, R55)**: mode laptop — live view HP (LiveWatch: WebRTC dulu, fallback
  snapshot CCTV), strip 12 pratinjau precap, tombol jepret remote (api.shutter + poll
  pending), pilih anak/checklist dari server, form mem-prefill kelas.

## 4. Komponen bersama (21 berkas)

| Komponen | Peran |
|---|---|
| VirtualGrid (65) | kisi ribuan foto — hanya sel terlihat |
| Dialog (98) + DialogHost | `appConfirm` antrean global (pengganti confirm/alert) |
| Toaster (11) | host toast; `toast()` lib |
| ContextMenu (48) | menu klik-kanan / tahan-lama, auto posisi aman |
| Bar (12), BottomNav (133), Sidebar (51) | navigasi; BottomNav punya shortcut admin |
| LockScreen (151) | PIN + WebAuthn; percobaan dibatasi |
| PreCapForm (206) | form pra-jepret + checklist |
| PhotoEditor (256) / VideoEditor (267) | editor penuh (putar/balik/lurus/pangkas/perbaikan/ukuran) — hasil SALINAN baru |
| FrameStrip (131) | strip film video (thumbnail per detik) |
| KolaseMaker (125), A4ExportDialog (89) | kolase 1:1 & lembar A4 300 DPI |
| AudioRecorder (222) | perekam suara + meter gelombang |
| SystemInfoModal (114), InfoDot (14) | info sistem; tooltip panjang → dialog |

Pola bersama: semua modal `<div className="modal" onClick={tutup}>` + `.sheet stopPropagation`
+ tombol × eksplisit + Esc; blob → `useObjectUrl` selalu revoke; async panjang selalu punya
progres + tombol Hentikan + pesan jujur ("layar harus tetap menyala").

## 5. Pemetaan fitur → kode

| Fitur | Tempat |
|---|---|
| Kisi virtual | components/VirtualGrid.tsx |
| Pencarian cepat | lib/search.ts (R78) + GalleryScreen §2.1 |
| Pintar semantik | lib/semantic.ts + GalleryScreen runSmart |
| OCR/label/kembar massal | lib/{ocrcorpus,slabels,phash}.ts + 3 dialog galeri |
| Folder CRUD/pindah | lib/folders.ts + api.folders |
| Salin fisik | lib/copyclip.ts + worker photocopy.ts |
| Bagikan folder | lib/albums.ts + ShareLinkModal + worker share.ts |
| ZIP / A4 / kolase / cetak | lib/{zip,a4export,kolase}.ts |
| Editor foto/video | components/{PhotoEditor,VideoEditor}.tsx + lib/{photoeditor,videoeditor}.ts |
| Studio audio | lib/audiostudio.ts + lib/denoise.ts |
| Live view | lib/{livecast,livewatch}.ts + ControlRoomScreen + worker live.ts |
| Gerbang mode terbatas | lib/devicegate.ts + App GateBanner + Settings panel |

## 6. Risiko, bug potensial, tech-debt UI (spesifik)

1. **GalleryScreen 2.813 baris = ~80 `useState`** di satu komponen — semuanya re-render
   satu layar saat satu state berubah. Mitigasi R78 (lazy chunk) mengurangi biaya muat, tapi
   biaya render runtime tetap; kandidat pecah: Detail, folder-browse, dialog AI massal.
2. **`Cell` fetch `ensureThumb` per sel** — saat gulir cepat, ribuan promise beruntun; sudah
   di-cache di db (thumbs) & di-prune 3000 (LRU), tapi pertama kali tetap decode banyak.
3. **`ctxItems` dibangun ulang per klik-kanan** dan `detailNav`/`openIdx` `findIndex` per
   render — O(n) pada daftar besar; kecil tapi konstan.
4. **dragStart memasang 5 listener window global per seretan** — dibersihkan disiplin
   (`finish`/`dragCleanRef`), tapi dua seretan hampir bersamaan ditolak (`dragRef` guard) — ok.
5. **`sorted.slice(0, rows)` untuk tabel/detail** — DOM 200 baris tetap berat di HP tua;
   kisi (VirtualGrid) sudah benar, tabel belum.
6. **`photos` penuh di memori (useDb listPhotos)** — 10k rekaman ok; 100k akan terasa di
   parse + memo berantai. Sudah diukur R78 (~1,8–2 ms/list di Node).
7. **Simpan preferensi via localStorage try/catch tersebar** (r22/r27/r29 keys) — berfungsi,
   tapi tak ada satu modul preferensi; migrasi keys berisiko lupa salah satu.
8. **`useDeferredValue` + Pintar**: runSmart dipicu Enter manual — bagus (tak auto), tapi
   `dq` berubah terus → smartLive true membuat `effTokens=[]` → sementara hasil kosong
   sebelum Enter (kolek transisi dipersepsi "hilang" bila pengguna tak tahu harus Enter;
   ada teks bantuan — mitigasi ada).

## 7. Catatan performa rendering

- Runtutan render paling panas: ketikan pencarian (deferred + index cache R78) dan gulir
  kisi (rAF throttle + OVERSCAN 4). Keduanya sudah dioptimalkan.
- Blob URL dibuat per sel yang terlihat — VirtualGrid membongkar sel tak terlihat →
  objectURL revoke via useObjectUrl cleanup; tanpa kebocoran.
- Re-render massal paling besar: syncTick (lastSyncAt berubah) — semua Cell punya
  `syncTick` prop; hanya perubahan nilai yang memicu (null → timestamp → null per siklus).
- CSS: semua ukuran UI melalui `--ui-k` (skala) + tokens.css — satu tempat; gelap/terang
  via `data-theme`.
