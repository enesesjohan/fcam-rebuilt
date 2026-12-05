# patch_core — inti patch R77-a (diuji lokal sebelum dikirim ke Esyer)
# Filosofi: BUKTI-DULU-BATAL-TOTAL. Semua operasi diverifikasi dulu di memori;
# satu saja gagal -> TIDAK ADA berkas yang ditulis.
import sys, pathlib

SRC = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '/opt/fcam-rebuilt/src')

files = {}   # relpath -> isi (string, dimodifikasi di memori)
errors = []
applied = []  # catatan operasi sukses (untuk log)

def F(rel):
    if rel not in files:
        p = SRC / rel
        if not p.is_file():
            errors.append(f'{rel}: berkas tidak ada'); return ''
        files[rel] = p.read_text(encoding='utf-8')
    return files[rel]

def brief(s):
    s = s.strip().splitlines()[0] if s.strip() else '(kosong)'
    return s[:78]

# ---------- 1) operasi pas-persis: old harus muncul TEPAT 1x ----------
def exact(rel, old, new, tag):
    s = F(rel)
    if s == '': return
    n = s.count(old)
    if n != 1:
        errors.append(f'[{tag}] {rel}: pola muncul {n}x (harus 1x): {brief(old)!r}')
        return
    files[rel] = s.replace(old, new)
    applied.append(f'[{tag}] {rel}: ok')

# ---------- 2) ganti substring unik (indentasi tak diketahui) ----------
def line_sub(rel, needle_sub, new_sub, tag):
    s = F(rel)
    if s == '': return
    n = s.count(needle_sub)
    if n != 1:
        errors.append(f'[{tag}] {rel}: substring muncul {n}x (harus 1x): {needle_sub[:70]!r}')
        return
    files[rel] = s.replace(needle_sub, new_sub)
    applied.append(f'[{tag}] {rel}: ok')

# ---------- 3) ganti satu baris penuh, padanan strip(), indentasi dipertahankan ----------
def replace_line(rel, needle_stripped, new_stripped, tag):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    hit = [i for i, l in enumerate(lines) if l.strip() == needle_stripped]
    if len(hit) != 1:
        errors.append(f'[{tag}] {rel}: baris ditemukan {len(hit)}x (harus 1x): {needle_stripped[:70]!r}')
        return
    i = hit[0]
    ind = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    lines[i] = ind + new_stripped
    files[rel] = '\n'.join(lines)
    applied.append(f'[{tag}] {rel}: ok (baris {i+1})')

# ---------- 4) sisip baris setelah baris ber-strip tertentu ----------
def insert_after(rel, needle_stripped, new_lines_stripped, extra_indent=0, tag=''):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    hit = [i for i, l in enumerate(lines) if l.strip() == needle_stripped]
    if len(hit) != 1:
        errors.append(f'[{tag}] {rel}: baris anchor {len(hit)}x (harus 1x): {needle_stripped[:70]!r}')
        return
    i = hit[0]
    ind = lines[i][:len(lines[i]) - len(lines[i].lstrip())] + ' ' * extra_indent
    ins = [(ind + nl) if nl else '' for nl in new_lines_stripped]
    lines[i+1:i+1] = ins
    files[rel] = '\n'.join(lines)
    applied.append(f'[{tag}] {rel}: ok (sisip {len(ins)} baris setelah baris {i+1})')

# ---------- 5) ganti BLOK baris: start..end (strip-match), interior diverifikasi ----------
def replace_block(rel, start_stripped, end_stripped, expect_stripped, new_text, tag):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    st = [i for i, l in enumerate(lines) if l.strip() == start_stripped]
    if len(st) != 1:
        errors.append(f'[{tag}] {rel}: awal blok {len(st)}x (harus 1x): {start_stripped[:70]!r}')
        return
    i = st[0]; j = None
    for k in range(i + 1, len(lines)):
        if lines[k].strip() == end_stripped: j = k; break
    if j is None:
        errors.append(f'[{tag}] {rel}: akhir blok tidak ketemu: {end_stripped[:50]!r}')
        return
    got = [l.strip() for l in lines[i:j+1]]
    if got != expect_stripped:
        errors.append(f'[{tag}] {rel}: isi blok (baris {i+1}-{j+1}) TIDAK cocok bukti — batal.')
        for a, b in zip(got, expect_stripped):
            if a != b:
                errors.append(f'    dipunyai : {a[:90]!r}')
                errors.append(f'    diharap  : {b[:90]!r}')
                break
        return
    ind = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    new_lines = [(ind + nl) if nl else '' for nl in new_text.split('\n')]
    files[rel] = '\n'.join(lines[:i] + new_lines + lines[j+1:])
    applied.append(f'[{tag}] {rel}: ok (blok {i+1}-{j+1} -> {len(new_lines)} baris)')

# ---------- 6) cari baris ber-strip, lalu cari ")}" berikutnya, sisip setelahnya ----------
def insert_after_blockend(rel, anchor_stripped, new_lines_stripped, tag):
    s = F(rel)
    if s == '': return
    lines = s.split('\n')
    hit = [i for i, l in enumerate(lines) if l.strip() == anchor_stripped]
    if len(hit) != 1:
        errors.append(f'[{tag}] {rel}: anchor {len(hit)}x: {anchor_stripped[:60]!r}')
        return
    i = hit[0]; j = None
    for k in range(i + 1, min(i + 9, len(lines))):
        if lines[k].strip() == ')}': j = k; break
    if j is None:
        errors.append(f'[{tag}] {rel}: penutup ")}})" blok tidak ketemu setelah baris {i+1}')
        return
    ind = lines[j][:len(lines[j]) - len(lines[j].lstrip())]  # indent baris ")}" = level pernyataan
    ins = [(ind + nl) if nl else '' for nl in new_lines_stripped]
    lines[j+1:j+1] = ins
    files[rel] = '\n'.join(lines)
    applied.append(f'[{tag}] {rel}: ok (sisip setelah baris {j+1})')

# ====================================================================
# OPERASI PATCH R77-a (semua jangkar diverifikasi dulu; batal-total bila tak cocok)
# ====================================================================


# =====================================================================
# 1. settings.ts — versi 2.74 -> 2.75 + catatan R77-a
# =====================================================================
exact('lib/settings.ts',
  "export const APP_VERSION = '2.74'; // R76:",
  "export const APP_VERSION = '2.75'; // R77-a: RINGAN+JUJUR APK#4 (balasan laporan lapangan: kontrol ketimpa pratinjau native, video langsung gagal, mic mati; permintaan: \"dibuat makin ringan nggak patah-patah pas record video/audio/ambil foto\" — sisi JAVA DITUNDA atas keputusan pengguna, rilis ini MURNI WEB): MODIF CameraScreen (mode native: pratinjau dikecilkan ke pita tengah via .cam-native — pita atas/bawah/kiri menampung modepill/PRO/banner/REC/waterpas/countdown supaya TERLIHAT, karena PreviewView native digambar sistem DI ATAS WebView dan z-index CSS tak berlaku; overlay disingkirkan saat dialog PRO/pra-jepret/mik/pesan status terbuka; rasio foto WYSIWYG via letterbox pratinjau; jujur sejak awal saat perangkat tak mendukung rekam video; penanda TANPA SUARA + toast izin mic saat merekam tanpa audio; pil progres Menyimpan video saat MP4 dibaca lintas jembatan), MODIF useCamera (videoSupported & audio dari jawaban plugin yang dulu dibuang diam-diam kini dibaca & diekspos; progres baca berkas via onRecSaveProgress; JALUR CEPAT jepret tier Asli tanpa potong & tanpa watermark = JPEG sensor apa adanya, nol decode/re-encode 12MP di WebView; tier kompresi tetap canvas — tuas penyimpanan admin utuh), MODIF nativecam (NATIVE_CHUNK 1->2 MiB = maksimum CHUNK_MAX native, panggilan jembatan -50%), MODIF AudioRecorder (pesan izin mikrofon di APK mengarah ke pengaturan APLIKASI, bukan pengaturan situs), MODIF app.css (blok .cam-native — pita & letterbox). PWA/browser: NOL perubahan perilaku (semua di balik gerbang nat). Ditunda ke R77-b (Java): minta mic saat open(), bind ulang HD sebelum melepas video, reset flag opening. R76:",
  'S1')

# =====================================================================
# 2. nativecam.ts — bongkah 1 -> 2 MiB
# =====================================================================
exact('lib/nativecam.ts',
  "/** Ukuran bongkahan baca (1 MiB — keseimbangan laju jembatan vs jumlah panggilan). */\nexport const NATIVE_CHUNK = 1 << 20;",
  "/** Ukuran bongkahan baca (R77-a: 2 MiB — maksimum CHUNK_MAX native; panggilan\n *  jembatan berkurang setengahnya, video 78 MB hanya ±39 panggilan). */\nexport const NATIVE_CHUNK = 2 << 20;",
  'N1')

# =====================================================================
# 3. useCamera.ts
# =====================================================================
exact('camera/useCamera.ts',
  "export interface UseCameraOpts {\n  onRecordingAutoFinished?: (blob: Blob) => void;\n}",
  "export interface UseCameraOpts {\n  onRecordingAutoFinished?: (blob: Blob) => void;\n  /** R77-a: progres baca berkas hasil native lintas jembatan (0..100). */\n  onRecSaveProgress?: (pct: number) => void;\n}",
  'U1')

exact('camera/useCamera.ts',
  "  /** Batas durasi rekaman native utk tick ini (dihitung saat startRec). */\n  const natMaxMsRef = useRef(0);",
  "  /** Batas durasi rekaman native utk tick ini (dihitung saat startRec). */\n  const natMaxMsRef = useRef(0);\n  /** R77-a: perangkat mendukung perekaman native (bind VideoCapture lolos saat open). */\n  const [vidSup, setVidSup] = useState(true);\n  /** R77-a: audio aktif pada rekaman berjalan — false = TANPA SUARA (izin mic ditolak). */\n  const [recAudio, setRecAudio] = useState(true);\n  const recAudioRef = useRef(true);",
  'U2')

exact('camera/useCamera.ts',
  "      setStatus('starting'); setTorchOn(false); setCaps(null); setProActual(null);",
  "      setStatus('starting'); setTorchOn(false); setCaps(null); setProActual(null); setVidSup(true);",
  'U3')

exact('camera/useCamera.ts',
  "        setInfo(`${kualitas === 'fhd' ? '1080p' : '720p'} · native`);\n        setTorchOk(r?.hasFlash === true);",
  "        setInfo(`${kualitas === 'fhd' ? '1080p' : '720p'} · native`);\n        setTorchOk(r?.hasFlash === true);\n        setVidSup(r?.videoSupported !== false); // R77-a: jawaban plugin dulu dibuang diam-diam",
  'U4')

exact('camera/useCamera.ts',
  "          const blob = await nativeReadFile(r.path, 'video/mp4', r.bytes);",
  "          const blob = await nativeReadFile(r.path, 'video/mp4', r.bytes,\n            (pct) => optsRef.current?.onRecSaveProgress?.(pct)); // R77-a: progres jujur",
  'U5')

exact('camera/useCamera.ts',
  "      const shot = (await p.capturePhoto()) as NativeShot;\n      if (!shot?.path) throw new Error('Jepretan gagal.');\n      try {\n        const raw = await nativeReadFile(shot.path, 'image/jpeg', shot.bytes);",
  "      const shot = (await p.capturePhoto()) as NativeShot;\n      if (!shot?.path) throw new Error('Jepretan gagal.');\n      try {\n        // R77-a: JALUR CEPAT — tier Asli + tanpa potong rasio + tanpa watermark:\n        // JPEG sensor (q95, EXIF sudah bersih dari sisi native) dipakai APA\n        // ADANYA — nol decode & re-encode 12 MP di WebView = jepretan instan.\n        // Tier kompresi tetap menempuh canvas (tuas penyimpanan admin utuh).\n        if (aspect === 'free' && !watermark.trim() && q >= 0.95) {\n          return await nativeReadFile(shot.path, 'image/jpeg', shot.bytes);\n        }\n        const raw = await nativeReadFile(shot.path, 'image/jpeg', shot.bytes);",
  'U6')

exact('camera/useCamera.ts',
  "      try {\n        await p.startRec({ audio: true, maxBytes: VIDEO_REC_SAFE_BYTES });\n      } catch (e: any) {",
  "      try {\n        const r0 = (await p.startRec({ audio: true, maxBytes: VIDEO_REC_SAFE_BYTES })) as { audio?: boolean } | undefined;\n        recAudioRef.current = r0?.audio !== false; // R77-a: jawaban native dibaca, tak dibuang\n        setRecAudio(recAudioRef.current);\n      } catch (e: any) {",
  'U7')

exact('camera/useCamera.ts',
  "    recording, recMs, recMsRef, startRec, stopRec, maxRecMs,",
  "    recording, recMs, recMsRef, startRec, stopRec, maxRecMs,\n    videoSupported: nat ? vidSup : true, recAudio, recAudioRef, // R77-a",
  'U8')

# =====================================================================
# 4. AudioRecorder.tsx — pesan izin mic jujur di APK
# =====================================================================
exact('components/AudioRecorder.tsx',
  "import { mimeBase } from '../camera/recorder';",
  "import { mimeBase } from '../camera/recorder';\n// R77-a: pesan izin mikrofon jujur di APK (pengaturan aplikasi, bukan situs).\nimport { nativeCamOk } from '../lib/nativecam';",
  'A1')

exact('components/AudioRecorder.tsx',
  "      if (e?.name === 'NotAllowedError' || e?.name === 'SecurityError') {\n        setErr('Izin mikrofon ditolak. Izinkan mikrofon untuk situs ini di pengaturan browser, lalu coba lagi.');\n      } else if (e?.name === 'NotFoundError') {",
  "      if (e?.name === 'NotAllowedError' || e?.name === 'SecurityError') {\n        // R77-a: di APK tak ada \"pengaturan situs\" — arahkan ke pengaturan aplikasi.\n        setErr(nativeCamOk()\n          ? 'Izin mikrofon ditolak. Buka Pengaturan HP → Aplikasi → aplikasi ini → Izin → Izinkan Mikrofon, lalu buka lagi layar ini.'\n          : 'Izin mikrofon ditolak. Izinkan mikrofon untuk situs ini di pengaturan browser, lalu coba lagi.');\n      } else if (e?.name === 'NotFoundError') {",
  'A2')

# =====================================================================
# 5. CameraScreen.tsx — operasi pas-persis
# =====================================================================
exact('screens/CameraScreen.tsx',
  "  const nat = nativeCamOk();\n  const cam = useCamera(videoRef, settings.facing, nat ? {\n    onRecordingAutoFinished: (blob) => {",
  "  const nat = nativeCamOk();\n  // R77-a: progres baca berkas video native → pil \"Menyimpan video… N%\".\n  const [savePct, setSavePct] = useState<number | null>(null);\n  const cam = useCamera(videoRef, settings.facing, nat ? {\n    onRecSaveProgress: setSavePct, // R77-a\n    onRecordingAutoFinished: (blob) => {",
  'C1')

exact('screens/CameraScreen.tsx',
  "        try { await simpanVideo(blob, true); }\n        catch (e: any) { toast(`Video otomatis TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000); }",
  "        try { await simpanVideo(blob, true); }\n        catch (e: any) { toast(`Video otomatis TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000); }\n        finally { setSavePct(null); } // R77-a",
  'C3')

exact('screens/CameraScreen.tsx',
  "  const upPct = sync.upload && sync.upload.total > 0 ? Math.min(100, Math.floor((sync.upload.loaded / sync.upload.total) * 100)) : 0;",
  "  const upPct = sync.upload && sync.upload.total > 0 ? Math.min(100, Math.floor((sync.upload.loaded / sync.upload.total) * 100)) : 0;\n\n  // R77-a: jujur sejak awal — perangkat menolak mode rekam (bind VideoCapture\n  // gagal saat open) → beri tahu SEKALI, bukan menunggu tombol rekam ditekan.\n  useEffect(() => {\n    if (nat && cam.status === 'live' && cam.videoSupported === false) toast('Perangkat ini tidak mendukung perekaman video — tombol video dinonaktifkan, foto tetap bisa.', 'info', 5200);\n    // eslint-disable-next-line react-hooks/exhaustive-deps\n  }, [cam.status, cam.videoSupported]);",
  'C4')

exact('screens/CameraScreen.tsx',
  "    if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49\n    await warnStorage();",
  "    if (vidBlocked) { toast(policy === 'blokir' ? BLOKIR_MSG : 'Perangkat Anda didelegasikan Untuk Foto', 'info', 4200); return; } // R49\n    // R77-a: jujur sejak awal — perangkat menolak mode rekam (bind VideoCapture gagal).\n    if (nat && cam.videoSupported === false) { toast('Perekaman video tidak didukung perangkat ini (kamera menolak mode rekam) — foto tetap bisa.', 'err', 5200); return; }\n    await warnStorage();",
  'C5')

exact('screens/CameraScreen.tsx',
  "      if (!(await cam.startRec())) throw new Error('Perekaman tidak dapat dimulai di perangkat ini.'); // R76: kini async (native)\n      posterRef.current = poster;",
  "      if (!(await cam.startRec())) throw new Error('Perekaman tidak dapat dimulai di perangkat ini.'); // R76: kini async (native)\n      if (cam.recAudioRef.current === false) toast('Merekam TANPA SUARA — izinkan mikrofon: Pengaturan HP → Aplikasi → aplikasi ini → Izin → Mikrofon.', 'info', 6500); // R77-a\n      posterRef.current = poster;",
  'C6')

exact('screens/CameraScreen.tsx',
  "      toast(`Video TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);\n    } finally { setBusy(false); }",
  "      toast(`Video TIDAK tersimpan. ${e?.message ?? ''}`, 'err', 6000);\n    } finally { setSavePct(null); setBusy(false); } // R77-a: pil progres ditutup",
  'C7')

# =====================================================================
# 6. CameraScreen.tsx — operasi tahan-indentasi
# =====================================================================
line_sub('screens/CameraScreen.tsx',
  "className={land ? 'cam cam-land' : 'cam'}",
  "className={(land ? 'cam cam-land' : 'cam') + (nat ? ' cam-native' : '')}",
  'E1')

line_sub('screens/CameraScreen.tsx',
  "className={`preview ${pro.histogram ? 'with-hist' : ''}`}",
  "className={`preview ${pro.histogram ? 'with-hist' : ''}${nat && pro.aspect !== 'free' ? ` na${pro.aspect.replace(':', '')}` : ''}`}",
  'E2')

replace_block('screens/CameraScreen.tsx',
  '// ---- R76: LAPORKAN POSISI AREA PRATINJAU ke overlay native (PreviewView) ----',
  '}, [nat]);',
  [
    '// ---- R76: LAPORKAN POSISI AREA PRATINJAU ke overlay native (PreviewView) ----',
    '// Overlay mengikuti elemen <video>: ResizeObserver menangkap perubahan tata',
    '// letak (mode lanskap R67, banner draf, dsb) tanpa re-render. Ketukan tetap',
    '// tembus ke WebView (overlay tidak clickable) — semua kontrol web hidup.',
    'useEffect(() => {',
    'if (!nat) return;',
    'const v = videoRef.current;',
    'if (!v) return;',
    'const kirim = () => {',
    'const r = v.getBoundingClientRect();',
    'if (r.width > 0 && r.height > 0) void nativeSetFrame({ x: r.left, y: r.top, w: r.width, h: r.height });',
    '};',
    'kirim();',
    'const ro = new ResizeObserver(kirim);',
    'ro.observe(v);',
    "window.addEventListener('resize', kirim);",
    'return () => {',
    'ro.disconnect();',
    "window.removeEventListener('resize', kirim);",
    'void nativeSetFrame(null); // sembunyikan overlay saat layar kamera ditutup',
    '};',
    '// eslint-disable-next-line react-hooks/exhaustive-deps',
    '}, [nat]);',
  ],
  '// ---- R76: LAPORKAN POSISI AREA PRATINJAU ke overlay native (PreviewView) ----\n'
  '// Overlay mengikuti elemen <video>: ResizeObserver menangkap perubahan tata\n'
  '// letak (mode lanskap R67, banner draf, dsb) tanpa re-render. Ketukan tetap\n'
  '// tembus ke WebView (overlay tidak clickable) — semua kontrol web hidup.\n'
  '// R77-a: overlay juga DISINGKIRKAN (frame null) saat dialog/panel/pesan status\n'
  '// terbuka — PreviewView native digambar DI ATAS WebView oleh sistem, z-index\n'
  '// CSS tak berlaku; menutup overlay adalah satu-satunya cara modal terlihat.\n'
  'const overlayBlockRef = useRef(false);\n'
  'const kirimFrame = useRef<() => void>(() => {});\n'
  'useEffect(() => {\n'
  '  if (!nat) return;\n'
  '  const v = videoRef.current;\n'
  '  if (!v) return;\n'
  '  const kirim = () => {\n'
  '    if (overlayBlockRef.current) return;\n'
  '    const r = v.getBoundingClientRect();\n'
  '    if (r.width > 0 && r.height > 0) void nativeSetFrame({ x: r.left, y: r.top, w: r.width, h: r.height });\n'
  '  };\n'
  '  kirimFrame.current = kirim;\n'
  '  kirim();\n'
  '  const ro = new ResizeObserver(kirim);\n'
  '  ro.observe(v);\n'
  "  window.addEventListener('resize', kirim);\n"
  '  return () => {\n'
  '    ro.disconnect();\n'
  "    window.removeEventListener('resize', kirim);\n"
  '    kirimFrame.current = () => {};\n'
  '    void nativeSetFrame(null); // sembunyikan overlay saat layar kamera ditutup\n'
  '  };\n'
  '  // eslint-disable-next-line react-hooks/exhaustive-deps\n'
  '}, [nat]);\n'
  '// R77-a: gerbang overlay — tertutup dialog/status = overlay disingkirkan.\n'
  'useEffect(() => {\n'
  '  if (!nat) return;\n'
  "  overlayBlockRef.current = proOpen || preCapOpen || recOpen || landInfo || cam.status !== 'live';\n"
  '  if (overlayBlockRef.current) void nativeSetFrame(null);\n'
  '  else kirimFrame.current();\n'
  '  // eslint-disable-next-line react-hooks/exhaustive-deps\n'
  '}, [nat, proOpen, preCapOpen, recOpen, landInfo, cam.status]);',
  'E3')

insert_after('screens/CameraScreen.tsx',
  '<div className="recpill" role="status">',
  ["{!cam.recAudio && <span className=\"mutetag\" title=\"Izin mikrofon belum diberikan — video ini merekam TANPA SUARA\">🔇 TANPA SUARA</span>}"],
  extra_indent=2, tag='E4')

replace_line('screens/CameraScreen.tsx',
  "{cam.status === 'live' && !cam.recording && (",
  "{cam.status === 'live' && !cam.recording && savePct == null && (",
  'E5')

insert_after_blockend('screens/CameraScreen.tsx',
  '<div className="recpill" role="status">',
  ["{savePct != null && (",
   "  <div className=\"recpill savepill\" role=\"status\">Menyimpan video… {savePct}%</div>",
   ")}"],
  'E6')

# =====================================================================
# 7. app.css — blok R77-a di akhir
# =====================================================================
CSS_R77A = '''

/* ==============================================================
   R77-a: MODE NATIVE (APK) — kontrol di pita luar jendela overlay
   PreviewView native (CameraX) digambar oleh sistem DI ATAS seluruh
   WebView — z-index CSS tak bisa mengalahkannya. Maka di mode native
   rect <video> (yang diikuti jendela overlay) dikecilkan ke pita
   tengah, dan semua kontrol (mode, PRO, banner, REC, waterpas,
   hitung-mundur) hidup di pita atas/bawah/kiri yang tak pernah
   tertimpa. Browser/PWA: kelas .cam-native tak pernah dipasang —
   nol perubahan tampilan.
   ============================================================== */
/* Pita tegak: atas 112px (modepill + draft-banner / PRO + waterpas / REC),
   bawah 64px (banner pra-jepret). */
.cam-native .preview > video { position: absolute; left: 0; right: 0; top: 112px; bottom: 64px; }
/* Rasio WYSIWYG: pratinjau di-letterbox ke rasio pilihan — yang terlihat
   = yang tersimpan (pemandu aspectov web tak terlihat di balik overlay). */
.cam-native .preview.na43 > video,
.cam-native .preview.na169 > video,
.cam-native .preview.na11 > video {
  left: 50%; right: auto; top: 50%; bottom: auto; transform: translate(-50%, -50%);
  width: auto; height: auto; max-width: 100%; max-height: calc(100% - 176px);
}
.cam-native .preview.na43 > video { aspect-ratio: 3 / 4; }
.cam-native .preview.na169 > video { aspect-ratio: 16 / 9; }
.cam-native .preview.na11 > video { aspect-ratio: 1 / 1; }
/* Analisis/dekorasi yang tak bermakna di balik overlay — disembunyikan
   (histogram & peaking memang tak berjalan di jalur native). */
.cam-native .histchip, .cam-native .grid-ov, .cam-native .aspectov,
.cam-native .zoomchip, .cam-native .focusring, .cam-native .peakmet { display: none; }
.cam-native .preview.with-hist .draft-banner { top: 62px; } /* histogram tak tampil di native */
/* Waterpas: garis tak terlihat di balik overlay; nilainya tetap jujur
   sebagai lencana derajat di pita atas, di bawah chip PRO. */
.cam-native .levelov { inset: auto; top: 52px; left: 12px; width: 130px; height: 34px; }
.cam-native .levelline, .cam-native .lvlhint { display: none; }
.cam-native .lvlbadge { top: 50%; transform: translate(-50%, -50%); }
/* Hitung-mundur dipindah ke pita atas (angka + hint muat di 112px). */
.cam-native .cdov { inset: auto; top: 0; left: 0; right: 0; height: 112px; background: none; justify-content: flex-end; padding-bottom: 8px; }
/* Pil simpan video (progres baca MP4 lintas jembatan) & penanda tanpa-suara. */
.recpill .mutetag { color: #ffb224; letter-spacing: .04em; }
.recpill.savepill { border-color: rgba(255, 178, 36, .55); }
/* Pita lanskap: atas 54px (modepill/REC), kiri 70px (rel alat), bawah 92px
   (rana) — semua kontrol lanskap keluar dari jendela overlay. */
.cam.cam-land.cam-native .preview > video {
  top: calc(54px + var(--safe-t, 0px));
  bottom: calc(92px + var(--safe-b, 0px));
  left: calc(70px + env(safe-area-inset-left, 0px));
  right: 0;
}
.cam.cam-land.cam-native .cdov { height: calc(54px + var(--safe-t, 0px)); padding-bottom: 4px; }
.cam.cam-land.cam-native .cdnum { font-size: 40px; }
.cam.cam-land.cam-native .cdhint { display: none; }
.cam.cam-land.cam-native .levelov { display: none; }
'''

_css = F('styles/app.css')
if _css:
    if 'R77-a: MODE NATIVE' in _css:
        errors.append('[CSS] styles/app.css: blok R77-a sudah ada — jangan dijalankan dua kali.')
    else:
        files['styles/app.css'] = _css + CSS_R77A
        applied.append('[CSS] styles/app.css: ok (blok R77-a ditambah)')

# =====================================================================
# eksekusi: batal-total bila ada error
# =====================================================================
if errors:
    print('GERBANG FATAL — R77-a BATAL TOTAL (tidak ada berkas yang diubah):')
    for e in errors:
        print('  ' + e)
    sys.exit(8)

for rel, content in files.items():
    (SRC / rel).write_text(content, encoding='utf-8')
    print(f'OK  {rel} ({len(content)} byte)')

print()
print(f'{len(applied)} operasi sukses:')
for a in applied:
    print('  ' + a)
