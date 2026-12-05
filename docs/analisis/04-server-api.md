# 04 — Server & API (Cloudflare Worker)

> Analisa menyeluruh FOKAS / sekolah-lens-v2 — Tahap 04. Ditulis 2026-11-13.
> Sumber: worker/src/{index,auth,gate,data,uploads,sync,folders,photocopy,supercopy,
> mediastore,admin,adminsystem,adminmedia,branding,models,share,sharepages,live,
> shutter,recovery,media,cors,util}.ts, wrangler.jsonc, worker/migrations/0001–0019.sql.

## 1. Bentuk server

Satu **Cloudflare Worker** (`worker/src/index.ts`, ~110 baris) yang menggabungkan 13 modul rute
menjadi satu daftar. Rute di-compile jadi `URLPattern` dan dicoba **berurutan** — urutan
pendaftaran penting dan diberi komentar di kode:

```
auth → admin → adminSystem → adminMedia → branding → shutter → live →
syncRoutes → copyRoutes → dataRoutes → folderRoutes → modelRoutes → uploadRoutes
```

Alasan urutan: `GET /api/photos/changes` dan `POST /api/photos/copy` harus kalah pola
sebelum `GET /api/photos/:id` (kalau tidak, "changes"/"copy" dianggap ID foto).

Fitur lintas-rute di `fetch`:
- **CORS shell native (R74)**: pra-terbang `OPTIONS /api/*` dijawab di paling depan; setiap
  jawaban (termasuk error) ditempeli header CORS bila asalnya WebView APK.
- **Pemicu pemulihan otomatis**: setiap `GET /api/photos/changes` (aplikasi dibuka staf)
  memanggil `runRecovery()` via `ctx.waitUntil` — R2 darurat ditarik balik ke gudang VPS
  secara opportunistic, tanpa menghalangi respons.
- `GET /api/system/status` publik ringan (kesehatan gudang + status pemulihan).
- **Cron `scheduled`** (wrangler.jsonc: `43 20 * * *` — harian 20:43 UTC): lihat §9.

## 2. Peta rute lengkap

### auth.ts (295 baris)
| Rute | Auth | Fungsi |
|---|---|---|
| POST /api/auth/activate | PIN bootstrap | Aktivasi pertama workspace: nama + PIN baru + perangkat; audit |
| POST /api/auth/login | kode+PIN | PBKDF2 (100k iter + pepper), rate limit, log login, cookie sesi |
| POST /api/auth/logout | sesi | Hapus sesi |
| GET /api/auth/session | sesi | `{account, gate}` — gerbang ikut dilaporkan |
| GET /api/device/gate | sesi | Baca kebijakan gerbang |
| POST /api/device/gate | sesi | Laporan perangkat (nama, PWA terpasang) |
| POST /api/auth/change-pin | sesi | Ganti PIN (verifikasi PIN lama) |

Sesi = cookie `sl_session` (token acak 32 byte, **hash SHA-256 disimpan di D1** — token
mentah tak pernah di DB), TTL, ikat `device_id` (R44). Rate limit `login_attempts`
(kunci user+IP). `audit_events` + `login_log` terpisah (R51 #3: log percobaan masuk staf+admin).
`requireWriteAuth` = `requireAuth` + cek gerbang perangkat R63 (dipakai SEMUA rute tulis).

### data.ts (281 baris) — data workspace
| Rute | Auth |
|---|---|
| GET /api/health · /api/account · /api/account/storage · /api/sync/status | baca |
| GET/POST/DELETE /api/children | tulis (POST/DELETE) |
| GET/POST/DELETE /api/activities | tulis (warisan, versi lama) |
| GET/POST/DELETE /api/projects | tulis (POST/DELETE ditolak utk perangkat dibatasi R44) |
| GET /api/photos (paginasi) · /api/photos/:id | baca |
| GET /api/photos/:id/content | **requireWriteAuth + assertWriteAllowed** (gerbang konten — tamu hanya thumbnail) |
| PATCH /api/photos/:id | tulis (SET dinamis: child/class/activity/filename/note/extraNames/starred; version++ → trigger feed) |
| DELETE /api/photos/:id | tulis (hapus media + baris + kuota turun + thumb yatim) |

Konten media: bila `mediaConfigured` → `mediaGetSmart` (proxy gudang VPS/R2 darurat, Range
didukung); jalur lama: R2 langsung dengan parsing Range manual (206/416).
PATCH membangun `SET` dinamis **hanya dari field yang hadir** (klien lama aman), dan menolak
perangkat dibatasi mengubah project foto ke luar penetapan admin (nama sama tidak terhalang).

### gate.ts (103 baris) — gerbang perangkat R63
- Tiga keadaan per sesi: bebas / **mode terbatas** (konten media diblokir — galeri kabur) /
  **timer tamu** (`gate_deadline` kedaluwarsa → blokir tulis+konten).
- `assertWriteAllowed(env, sesi)` dipanggil di rute konten asli; pesan jujur per keadaan.
- Pengecualian legacy: sesi tanpa `device_id` dianggap bebas (perilaku lama).

### uploads.ts — unggah 3 langkah (cermin klien sync.ts)
| Rute | Catatan |
|---|---|
| POST /api/uploads/reserve | Validasi kind/mime/ukuran (foto 12 MB / video 80 MB / audio), `isSafeFilename`, cek kuota atomik (`used+reserved+req ≤ quota`), cek capture policy R49 + project R44, anti-dobel `sha256` (sudah ada → `already_synced`), insert `upload_reservations` (status pending, `expires_at`) |
| PUT /api/uploads/:uploadId/content | Tulis blob ke `mediaPutSmart` (gudang VPS → R2 darurat); video stream: gagal di tengah = error (stream tak bisa dipakai ulang) |
| POST /api/uploads/:uploadId/finalize | Insert baris `photos` (trigger `photo_changes` → feed antar-perangkat), kuota reserved→used, thumbnail opsional |
| POST /api/uploads/:uploadId/cancel | Hapus reservasi + objek yang sudah terlanjur ditulis; refund reserved |

### sync.ts (server, ~110 baris)
| Rute | Catatan |
|---|---|
| GET /api/photos/changes?since=&limit= | Feed berurutan: `MAX(seq)` per foto, JOIN photos; baris `filename=NULL` = `deleted`; `cursor`/`head` untuk paginasi klien; **maks 500/siklus** |
| PUT /api/photos/:id/thumb | Maks 300 KB, `detectMime` wajib gambar; disimpan R2 |
| GET /api/photos/:id/thumb | R2 → gudang (migrasi malas: sekali ditarik dari gudang, ditulis permanen ke R2) → 204 bila kosong |

### folders.ts (R22)
GET/POST/PATCH/DELETE /api/folders (+ catatan folder R23), POST /api/folders/move-photos
(**pindah logis**: hanya `folder_id` berubah, trigger feed; berbeda dengan salin fisik).
Hapus folder = foto kembali ke akar (tidak ikut terhapus).

### photocopy.ts (R23) + supercopy.ts (R64) — salin fisik
- POST /api/photos/copy (staf): maks 10 item / 250 MB per permintaan; kuota naik atomik untuk
  batch, **refund** per item gagal; objek media baru + baris photos baru (version 1) +
  thumbnail ikut; `copyMedia` jalur stream gudang→gudang, R2 darurat→mediaPutSmart.
- supercopy.ts = **logika murni teruji unit** (tests/superadmin.test.ts): parse permintaan,
  total byte, `buildCopiedRow` (scope EVERYTHING: seluruh metadata ikut, perangkat =
  "Salinan admin", version 1), `isSuper`.

### admin.ts (449 baris) — panel lembaga
- POST /api/admin/login (username+sandi ≥10 karakter, PBKDF2 100k + pepper, rate limit,
  cookie `sl_admin` HttpOnly SameSite=Strict TTL 8 jam) / logout / session.
- GET/POST/PATCH /api/admin/workspaces (status locked+aktif menghapus semua sesi, kuota,
  **compression_level** R40, **video_profile** A/B/C R40).
- POST /api/admin/workspaces/:id/reset-pin (sesi workspace ikut dihapus).
- POST /api/admin/maintenance: lepaskan reservasi kedaluwarsa + sapu **berkas yatim** R2
  (listing 500/halaman, maks 20 halaman per sekali jalan, cutoff 1 jam).
- Perangkat: GET/DELETE /api/admin/workspaces/:id/devices (+ :sid) — kick satuan/semua;
  GET/PUT /api/admin/workspaces/:id/device-projects/:dev (R44: penetapan project, ganti
  seluruh); PUT /api/admin/workspaces/:id/device-policy/:dev (R49: foto/video/blokir/bebas).
- GET /api/admin/dashboard (R51 #2: agregat kartu), PUT/DELETE/GET /api/admin/device-bans/:dev
  (R51 #3: blokir TOTAL lintas workspace + kick semua sesi), GET /api/admin/login-log,
  GET /api/admin/audit (kursor id, 100/halaman).

### adminsystem.ts + recovery.ts — kesehatan gudang
- GET /api/admin/system: `warehouse: ok/down/unknown` + jumlah berkas darurat + status recovery.
- POST /api/admin/recovery: pemicu manual `runRecovery(force)`.
- `runRecovery`: single-flight (module-level `running`), jeda 5 menit antar jalan, hanya bila
  gudang sehat; batch 8 berkas; salin R2 `emerg:` → gudang, **verifikasi ukuran via mediaHead
  SEBELUM hapus salinan darurat**; berhenti bila gudang drop di tengah jalan.

### adminmedia.ts (R64) — super admin lintas workspace
GET photos/folders/thumb/content per workspace (super saja), POST /api/admin/cross-copy:
salin lintas workspace scope EVERYTHING, kuota workspace TUJUAN yang dibebani (atomik+refund),
rate limit 30/jendela. Invarian privasi ("admin biasa tak melihat foto anak") hanya dilonggar
untuk SATU akun super (kolom `admins.super`, migrasi 0019, promosi via script).

### branding.ts / models.ts
- GET /api/branding/manifest + /icon (dinamis — nama/ikon aplikasi diatur admin).
- GET /api/models/:model — hosting model AI (cutout) dari R2; klien cache via Cache API.

### share.ts (830 baris, R17) — album berbagi publik
Pusat staf `/s` (pakai cookie sesi aplikasi), halaman publik `/s/<id>` untuk wali murid.
- **Sesi staf dibaca independen**: mem-parse 6 nama cookie, mencocokkan token mentah ATAU
  hash-nya ke tabel `sessions` (query dinamis dari R17CFG — dikonfigurasi script patch r17).
  Ini modul mandiri yang sengaja tidak mengimpor auth.ts.
- API staf: list/create/revoke/extend/delete/candidates/candidates/:pid/img/debug.
  Aturan: durasi 1 menit–30 hari, ATAU tanpa batas waktu yang **wajib PIN 6 digit**; maks
  500 foto/album, 300 album/workspace; foto tidak pernah dipindah — album hanya referensi.
- API publik: album meta / unlock (PIN) / photos / photo byte.
- Keamanan: PIN = PBKDF2-SHA256 100k + salt; **8 salah PIN = kunci 15 menit**
  (`pin_locked_until`, `pin_attempts`); token akses = HMAC-SHA256(pepper, `albumId.exp`)
  TTL maks 12 jam, dipakai query `?t=`; `eqConst` perbandingan konstan; `x-robots-tag:
  noindex`; `originOk` (CSRF) di semua POST staf.
- Byte foto: delegasi ke `mediastore.mediaGet` (Range didukung — video bisa diputar),
  gudang mati → tile "tidak tersedia" di halaman publik (503 `media_offline`).

### live.ts + shutter.ts — semi real-time via D1
- **Live view (R53)**: 1 workspace = 1 sesi. Jalur 1: WebRTC P2P — offer/answer/ICE lewat
  bus `live_signals` (polling D1; **konsum-sekali atomik** via `UPDATE…RETURNING LIMIT 20`).
  Setelah jabat tangan, video mengalir langsung antar perangkat (tidak lewat Cloudflare).
  Jalur 2 fallback "CCTV jadul": HP mendorong JPEG data URL ≤180 KB ke `live_state.snapshot`,
  laptop mem-poll; hint laju (`kind:'rate'`) mengatur interval.
  Hemat tulis D1: detak jantung maks 1×/4 dtk (`TOUCH_MIN_MS`), sinyal TTL 10 menit +
  pemangkasan inkremental di setiap kirim, `bye` membersihkan seluruh keadaan workspace.
- **Remote shutter (R14/R53)**: POST /api/shutter (laptop minta jepret) / pending (HP poll) /
  precap (HP kirim pratinjau ke laptop sebelum menyimpan). Perintah kedaluwarsa dipangkas cron.

## 3. Penyimpanan media — mediastore.ts (smart warehouse)

```
mediaGet/Head/Put/Delete (mentah, fetch gudang VPS via MEDIA_BASE_URL + header x-media-token)
mediaHealthy  : HEAD .healthcheck, di-cache 15 detik; 404 dari gudang hidup = normal
mediaPutSmart : gudang sehat? tulis gudang : R2 dengan prefiks `emerg:`
                video (stream) gagal di tengah = lempar 502 (stream tak bisa dipakai ulang)
                foto (buffer) = jatuh ke R2 darurat otomatis + tandai gudang tidak sehat
mediaGetSmart : gudang → R2 darurat (Range didukung penuh, header x-emergency:1) → 404
mediaDeleteSmart: hapus di gudang DAN R2 darurat sekaligus
```
Kuota dihitung dari kolom `accounts.used_bytes/reserved_bytes` — dijaga atomik di reserve,
copy, dan cross-copy; dipulihkan cron/maintenance. Thumbnail hidup di R2 (`thumbs/<akun>/<id>`).

## 4. Feed antar-perangkat (photo_changes)

Tabel `photo_changes` diisi **trigger D1** (INSERT/UPDATE/DELETE photos). Feed klien
mengelompokkan per `photo_id` dengan `MAX(seq)`, JOIN photos untuk snapshot metadata terakhir;
`deleted=true` bila snapshot tak ada. Cron harian memangkas riwayat: hanya `MAX(seq)` per
foto yang disimpan (perubahan antara dua pull beruntun yang saling menimpa tak perlu semua).

## 5. Cron scheduled (harian, `43 20 * * *`)

1. Lepaskan kuota reservasi kedaluwarsa (`upload_reservations.expires_at` → status 'expired',
   `reserved_bytes` turun).
2. Pangkas `shutter_commands` kedaluwarsa (R53) + blob precap.
3. Pangkas `photo_changes`: simpan hanya baris terbaru per foto.
4. `runRecovery(env, true)` — tarik semua berkas darurat ke gudang (bila sehat).
5. Pangkas `live_signals` > 1 jam + kosongkan snapshot live mengendap > 1 jam.
Semua langkah idempoten dan `.catch(()=>{})` — cron tidak pernah gagal keras.

## 6. Skema D1 (ringkasan 19 migrasi)

0001 inti (accounts/sessions/children/activities/photos/upload_reservations/login_attempts/
audit_events/photo_changes + 3 trigger), 0002 admins+admin_sessions, 0010 gate sesi
(gate_ok/gate_deadline), 0011 device_projects, 0013 device_capture_policy, 0014 starred,
0015 folders+folder notes, 0016 live_state+live_signals, 0017 folder note, 0018 device_bans+
login_log, 0019 admins.super. (Detail per tabel sudah tercakup di 02-data-sinkron.md.)

## 7. Risiko, bug potensial, celah, tech-debt (spesifik)

1. **share.ts `getStaffSession` mencocokkan token mentah ATAU hash** — fleksibel untuk
   migrasi, tapi berarti kolom `sessions.id` (hash) dan sembarang kolom token mentah dua-duanya
   jadi kredensial. Saat ini aman (kolom token tak ada), tapi bila R17CFG diubah ke skema
   yang menyimpan token mentah, sesi jadi terekspos di DB. Dokumen intent: hash saja.
2. **share.ts `apiCandImg`/`apiPhoto` membaca `pc.key || pc.file` = filename sebagai kunci
   media** — di skema produksi `r2_key` adalah `photos/<akun>/<id>` dan filename bukan kunci
   gudang. Karena `pc.key` null → fallback filename; byte foto album diambil via
   `fetchPhotoBytes(key=filename)` yang kemungkinan besar 404 kecuali gudang memakai nama file
   sebagai path. Perlu verifikasi runtime (bisa jadi gudang menulis dengan nama file — jika
   tidak, album publik menampilkan "tidak tersedia"). **Kandidat pemeriksaan #1.**
3. **Urutan rute global** bergantung pada komentar manual — penambahan rute `/api/photos/xxx`
   baru berisiko tertelan `/api/photos/:id`. Terdokumentasi di kode; tetap rawan.
4. **`admin/maintenance` & `cross-copy` melakukan banyak subrequest berurutan** (loop per
   item, fetch per berkas) — mendekati batas subrequest Worker (50/permintaan berbayar,
   bawaan 50). Copy 10 item × (GET+PUT+head+thumb) ≈ 30–40 subrequest: dekat batas.
5. **Rate limit cross-copy hanya per admin username (30/jendela)** — tidak per IP; sesi
   admin yang dicuri bisa menyalin hingga 10 item/permintaan tanpa hambatan IP tambahan.
   Mitigasi: hanya 1 akun super; audit lengkap.
6. **`runRecovery` single-flight di module-level** — pada isolate Worker yang berbeda
   (multi-isolate) dua proses bisa jalan bersamaan; efeknya boros fetch, bukan korup
   (verifikasi sebelum hapus melindungi data).
7. **live.ts polling D1** — polling `GET /api/live/signal` tiap ~1 detik per klien =
   banyak pembacaan D1 saat sesi panjang. Sudah hemat (touch 4 dtk, konsum-sekali), tapi
   biaya D1 naik linear dengan durasi sesi live. Durable Objects akan lebih tepat.
8. **PATCH /api/photos/:id menaikkan `version=version+1` untuk SETIAP edit** termasuk
   `starred` toggle — feed memicu pull semua perangkat per perubahan kecil. Benar secara
   semantik, hanya berat bila staf membintangi banyak foto sekaligus (batch di sisi klien).
9. **`mediaHealthy` cache 15 detik module-level** — per isolate; isolate dingin = cek ulang
   (bagus), tapi isolate hangat lintas region bisa sedikit basi; aman.
10. **DELETE /api/photos/:id tidak menghapus baris photo_changes lama** — klien lama yang
    belum pernah pull akan menerima deleted=true pada pull berikutnya (benar); feed lama
    untuk foto itu tetap tersimpan hingga cron pangkas (hanya MAX(seq) yang disimpan — ok).

## 8. Keamanan — yang sudah baik

- Token sesi & admin selalu disimpan sebagai hash SHA-256; cookie HttpOnly+SameSite=Strict.
- PBKDF2 100k + pepper (`PIN_PEPPER` di .dev.vars, chmod 600) untuk PIN staf & album.
- `assertSameOrigin` (CSRF) di semua rute admin; `originOk` di rute share staf.
- Rate limit login (per user & per IP), percobaan PIN album dikunci 15 menit setelah 8 gagal.
- Audit event + login log lengkap dengan IP & device; dasbor admin menampilkannya.
- `noindex, nofollow` + `referrer-policy` di halaman publik album.
- Kuota divalidasi atomik di tiga jalur berbeda (reserve/copy/cross-copy) dengan refund.

## 9. Catatan performa & biaya

- Jalur konten media = proxy murni (stream) — memori worker rendah, tapi setiap foto/video
  yang dibuka = 1 fetch ke gudang VPS (tunnel). Latensi dominan = tunnel VPS, bukan Worker.
- Thumbnail di R2 (bukan gudang) = pembacaan cepat & murah; jalur "migrasi malas" menambah
  tulisan R2 sekali per thumb lama.
- `GET /api/photos/changes` melakukan 2 query (head + feed) tiap sinkron tiap perangkat —
  hemat; trigger D1 membuat feed murah di sisi tulis.
- Live view WebRTC: setelah handshake nol biaya Cloudflare (P2P); fallback CCTV = tulis D1
  per snapshot HP + baca per poll laptop — dibatasi 180 KB & interval dinamis.
- Biaya terbesar kemungkinan: fetch gudang per konten + subrequest copy; D1 polling live.
