# R81 — Unggah Berkelah (Chunked Upload) untuk Video Besar

Tanggal: 14 Nov 2026 · Status: TERDEPLOY (worker versi 64e4c558; gudang VPS di-restart)

## Latar
Batas unggahan 80 MB (MAX_VIDEO_BYTES) dibenturkan batas body request Cloudflare
(~100 MB). Akibatnya rekaman kualitas asli (12 Mbps) dipaksa berhenti ±51 detik.
R81 memecah batas itu: video besar diunggah BERKELAH 8 MB per permintaan.

## Perubahan

### shared/validation.ts
- MAX_VIDEO_BYTES 80 MB → 300 MB (kini batas kuota, bukan batas body).
- + MAX_SINGLE_PUT_BYTES = 80 MB (cap jalur tunggal lama).
- + MAX_CHUNK_BYTES = 10 MB, MAX_VIDEO_PARTS = 64.

### worker/src/uploads.ts
- reserve: flag `chunked` (khusus video); >80 MB tanpa flag → 413 use_chunks;
  TTL reservasi berkelah 60 menit (dulu 15).
- RUTE BARU: PUT /api/uploads/:id/chunk?part=n&offset=o
  - berurutan ketat; status kemajuan = objek kecil {r2_key}.cst di penyimpanan
    (tanpa migrasi DB); bongkah = {r2_key}.c{n}.
  - duplikat jujur: pengiriman ulang bongkah tercatat → ack tanpa tulis.
  - tidak berurutan → 409 chunk_out_of_order + expectPart/expectOff (klien
    bisa LANJUT dari posisi server, tak mengulang dari nol).
  - dest gudang dipilih SEKALI (bongkah 0: vps bila sehat, selain itu emerg)
    lalu konsisten — tidak ada bongkah tersebar dua tempat.
  - bongkah 0: deteksi mime (magic bytes) → content-type final disimpan di
    metadata bongkah 0.
- finalize: bila chunked → rakit bongkah jadi berkas final dulu, verifikasi
  ukuran rakitan == reserved_size persis, lalu alur lama (insert photos).
- cancel: membersihkan bongkah + berkas status.

### worker/src/mediastore.ts
- mediaPutDest / mediaDeleteDest / mediaBytesSmart (dest tetap 'vps'|'emerg').
- mediaAssembleSmart: jalur vps → POST /media/assemble (perakitan LOKAL di VPS,
  bongkah tidak lewat terowongan dua kali); jalur emerg → perakitan di worker.
- KUNCI: R2.put menuntut panjang pasti → FixedLengthStream(total dari HEAD).

### worker/src/media.ts (VPS)
- POST /media/{key}: body JSON {parts:[kunci]} → total = Σ HEAD → sambung
  berurutan lewat FixedLengthStream → put final → hapus bongkah → {ok,size}.

### Klien (src/lib/api.ts, sync.ts, compression.ts, photos.ts)
- api.putChunk (XHR PUT per bongkah, progres per bongkah, baca expectPart/
  expectOff dari data ApiError).
- sync.ts: blob video >50 MB → putChunked (8 MB/bongkah; negosiasi resume dari
  chunk_out_of_order; guard anti-lilit ≤8 kali).
- VIDEO_REC_SAFE_BYTES 78 MB → 290 MB → plafon 3 MENIT yang mengikat di semua
  kualitas (12 Mbps × 180 dtk ≈ 270 MB).
- photos.ts: pesan batas video dinamis.

## Uji
- tests/r81-chunk.test.ts (11 uji: parseChunkState, pola kunci, batas, watchdog).
- camera-quality.test.ts & video.test.ts diperbarui ke ekspektasi R81.
- E2E gudang: 2 bongkah di-PUT → POST assemble → ukuran & isi berurutan benar,
  bongkah terhapus (kunci uji photos/r81test/* — dihapus setelahnya).
- Suite penuh: 658/658 lolos (10 berkas gagal = sisa usang pre-existing di
  scripts/r*/payload, diabaikan sejak R78).

## Rollback
Salin .r81pre/{shared,worker,lib} balik ke tempatnya, `npm run deploy`, restart
sekolah-lens-v2.service. Klien lama (bundle lama) tetap jalan: batas 80 MB
lamanya masih diterima server (jalur tunggal ≤80 MB tak berubah).

## Catatan APK
APK vc9 membawa klien r81 + konstanta Java REC_SAFE_BYTES 290 MB
(NativeCamPlugin/NativeCamActivity). APK memakai sumber klien yang sama persis
(dicek md5 vs .r81pre).
