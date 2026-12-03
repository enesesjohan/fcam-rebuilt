# 02 — Data & Sinkronisasi

> Analisa menyeluruh FOKAS / sekolah-lens-v2 — Tahap 02. Ditulis 2026-11-13.
> Sumber: src/lib/{types,db,blobstore,sync,merge,photos,bulk,api}.ts, src/lib/phash.ts,
> shared/{states,backoff,quota,filename}.ts, worker/migrations/0001–0019.sql.

## 1. Gambaran umum: offline-first tiga lapis

```
Kamera → OPFS/IDB (blob lokal) → state machine foto → antrean unggah → D1+gudang media
   ↑                                                        ↓
   └──────── pull perubahan (cursor) ← photo_changes ←──────┘
```

Prinsip desain yang dibaca dari kode: **data tidak pernah hilang saat offline**. Blob disimpan
lokal dulu (OPFS, fallback IndexedDB `blobs`), metadata di IndexedDB `photos`, unggah adalah
proses asinkron berantre, dan perangkat lain menarik perubahan lewat feed berurutan (cursor).
Server tidak pernah sumber tunggal kebenaran sampai foto `synced`.

## 2. Skema data

### IndexedDB `sekolah-lens` (versi 3)
| Store | Isi | Catatan |
|---|---|---|
| `photos` | PhotoRec (metadata) | index `byAccount` |
| `children` / `activities` / `projects` | daftar anak / warisan kegiatan / project | index `byAccount` |
| `blobs` | Blob media (fallback) | OPFS dipilih dulu (pemakai: blobstore.ts) |
| `thumbs` | JPEG 240px (0.7) | bisa dibuat ulang kapan pun |
| `thumbUse` | timestamp LRU | dasar `pruneThumbs(3000)` |

DB terpisah: `sekolah-lens-slabels` (label AI R32) + Cache API (mesin/model AI) + localStorage
(pengaturan, momen video, momen R18b, indeks pHash R31, kursor sinkron, status pembatasan).

### D1 Cloudflare (dari migrasi 0001–0019)
`accounts, sessions, children, activities, projects, photos, upload_reservations
(unique aktif per foto), login_attempts, audit_events, photo_changes` + trigger
INSERT/UPDATE/DELETE photos → `photo_changes` (feed antar-perangkat), `admins/admin_sessions`
(0002), `sessions.gate_ok/gate_deadline` (0018 gerbang), `live_state/live_signals` (0016),
tabel device/project policy (0011, 0013), `starred` (0014), `folder notes` (0017), super admin (0019).

### PhotoRec (field kunci)
`state` (mesin status), `loc` ('opfs'|'idb'|'none'), `version` (versi server utk merge),
`metaDirty` (edit lokal belum terkirim), `thumbSynced`, `sha256` (anti dobel unggah),
`dupHold/dupOf/dupOk/uploadSkip` (anti-dobel R50), `folderId` (R22), `starred` (R50),
`extraNames` (foto bersama R47), `attempts/nextRetryAt/lastError`.

## 3. State machine foto (shared/states.ts)

```
needs_review → ready_to_upload → uploading → synced → delete_pending
                     ↑   ↓ (upload_failed ⇄ ready_to_upload)
                     |   quota_blocked ⇄ ready_to_upload
```

Transisi dipaksa `canTransition()` — penyimpanan apa pun yang melanggar akan ditolak
(photos.ts melempar; sync.ts menyimpan diam-diam). `uploading` bisa kembali ke
`ready_to_upload` (aplikasi ditutup di tengah unggah → dikembalikan antrean saat startSync).

## 4. Engine sinkronisasi (sync.ts)

- **Pemicu**: interval 30 detik + event `online` + kembali terlihat. Single-flight (`running`).
- **Urutan siklus `run()`**: `syncLists` → `pullChanges` → loop unggah (satu per satu, urut
  `capturedAt`): delete_pending → metaDirty PATCH → upload antre → kirim thumbnail
  (`thumbSynced`) → selesai.
- **Policy refresh**: tiap siklus `/api/projects` memperbarui `deviceRestricted` (R44) dan
  `capturePolicy` (R49) — disimpan localStorage supaya layar langsung tahu sebelum sinkron.
  Perangkat terbatas: project luar penetapan dihapus LOKAL saja (foto tetap aman), project
  aktif dikosongkan + toast jujur.
- **Anti-dobel (R50)**: sebelum unggah, pHash dihitung di perangkat (tidak pernah diunggah —
  janji privasi R31); kembar (Hamming ≤ 6) → `dupHold`, menunggu keputusan staf di galeri.
- **Kesalahan unggah** (uploadOne): 401 → kembalikan antrean + sesi kedaluwarsa;
  `quota_exceeded` → `quota_blocked` (berkas aman lokal); `capture_blocked`/`device_gate`
  → berhenti mencoba dengan pesan jujur (gate = stop seluruh antrean); jaringan (status 0)
  → stop siklus + backoff; lainnya → backoff lanjut. Backoff: eksponensial 5s×2^n (maks
  12 percobaan, maks 15 menit, jitter ±25%).
- **Progres**: `upload` (loaded/total per foto) dipublikasikan ke UI via store langganan.
- **Upload 3 langkah server**: `reserve` (cek kuota/anti dobel sha256, dapat `uploadId`,
  atau `already_synced`) → `putContent` (blob, timeout 10 menit) → `finalize`; gagal di
  tengah → `cancel(uploadId)` bila bukan galat jaringan.

## 5. Merge dua arah (merge.ts) — aturan per perubahan server

1. Perubahan milik akun lain → skip.
2. `deleted`: hapus lokal HANYA bila state `synced`/`delete_pending` — draft/antrean kebal.
3. Baru di server (lokal tak ada) → `put` dengan `state:'synced', loc:'none'` (foto cloud
   tanpa blob lokal; thumbnail diambil dari server bila ada).
4. Ada lokal tapi `state ≠ 'synced'` → **skip** (never touch in-flight data — aturan emas).
5. `metaDirty` → skip (edit lokal menang sampai terkirim).
6. `version` lokal ≥ server → skip; else timpa metadata + naikkan version.
   Field opsional (`folderId`, `starred`) hanya diterapkan bila hadir di payload (data lama).

## 6. `photos.ts` — gerbang data klien

`saveDraft` (blob → OPFS/IDB dulu, metadata; video pakai poster thumbnail), `finalizeDraft`
/`updateMeta` (validasi nama/kelas/project shared/validation), `resolveDup`/`unskipUpload`
(keputusan anti-dobel), bulk (star/edit/remove), `ensureThumb` (buat dari blob penuh bila
perlu), `exportAllZip` (progress), `importMediaFile` (HEIC→JPEG, audio normalisasi),
`clearSyncedLocal` (kosongkan ruang: hapus blob yang sudah synced). Cache ekspor dalam
memori dengan TTL + batas byte (EXPORT_MAX_BYTES) — LRU manual.

## 7. API client (api.ts)

Satu fungsi `call()` → `fetch(apiUrl(path))` (absolute URL khusus APK R74), credentials
include, timeout 20s (600s untuk konten), pesan offline jujur (R70), `ApiError{status,code}`.
Rute yang dipakai klien: auth (session/activate/login/logout/change-pin), device gate,
storage, children/activities/projects, folders (+note/move), photos copy/reserve/finalize/
cancel/patch/delete/changes/thumb, shutter (pending/precap), live (hello/signal/poll/
snapshot/bye) — detail server di tahap 04.

## 8. Risiko, bug potensial, tech-debt

1. **`syncLists` unidirektional per nama** — dua perangkat menambah anak dengan nama sama
   tapi `id` berbeda tidak pernah terdedup (server punya dua baris). Edit nama anak di
   perangkat lain tidak tertarik (pull hanya foto).
2. **`pullChanges` membatasi 1000 halaman** per siklus — bila antrean perubahan sangat besar,
   siklus berhenti tanpa menyelesaikan (idempoten, lanjut siklus berikut — aman tapi lambat).
3. **Kursor di localStorage** — menghapus data situs = kursor hilang → pull dari 0 (idempoten
   karena merge skip bila version ≥, tapi blob delete bisa salah bila existing sudah tidak
   `synced`... aman; namun penghapusan lama tak terulang — foto cloud yang sudah dihapus
   tidak akan muncul lagi). Perilaku masih benar, hanya catatan.
4. **`run()` membaca `listPhotos` penuh setiap iterasi loop** — biaya O(n) per foto diunggah;
   untuk galeri 10k foto dan antrean besar ini berat (terukur ~1,8–2ms per list di Node;
   di HP ~x5). Kandidat optimasi: kandidat di-cache per siklus.
5. **pHash dihitung ulang tiap unggah** dan membandingkan dengan `phAll()` penuh — biaya
   O(n) hamming per unggah; ok untuk ratusan, bertambah linear dengan galeri.
6. **Tidak ada retry untuk `putThumb` gagal selain siklus berikut** — fine (thumbSynced
   tidak ditandai bila gagal, kecuali error non-API… lihat catch yang hanya rethrow 0/401:
   error lain dibiarkan dan `thumbSynced` tetap false → dicoba lagi. Benar).
7. `deleteProject` lokal saat perangkat dibatasi tidak memberi tahu server → server masih
   punya project itu (memang disengaja — hanya perangkat bebas boleh push).
8. `exportCache` di memori (photos.ts) — batas byte sudah ada; baik.

## 9. Catatan performa

- Pola `listPhotos` penuh di banyak titik (run loop, syncLists, uploadOne anti-dobel) adalah
  hot path utama data; sudah mitigasi R78 untuk pencarian, belum untuk loop sinkron.
- Semua penulisan metadata lewat `putPhoto` → `emitChange` → re-render pelanggan; selama
  unggahan beruntun, tiap foto memicu 2–3 event. OK; perhatikan bila galeri dibuka bersamaan.
