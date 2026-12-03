// R24 BLOK 2: hosting model AI potong-latar + mesin ONNX Runtime Web —
// rute publik baca-saja dari R2. BLOK 1 memasang versi awal (2 model);
// BLOK 2 memperluas: MODNet-q8 yang terbukti RUSAK di uji sandbox diganti
// MODNet-fp16 (kualitas ~= fp32, 13 MB), plus 5 berkas mesin ort 1.30.0
// supaya seluruh kebutuhan AI self-host di R2 (tanpa CDN pihak ketiga).
// R25 menambah mesin+model DeepFilterNet3 (Apache-2.0 OR MIT).
// R26 menambah mesin OCR tesseract.js 7.0.0 (Apache-2.0) + data bahasa
// Indonesia 'ind' (best_int, LSTM-only) — seluruhnya di-host sendiri.
// R27 menambah mesin transformers.js 4.3.1 (Apache-2.0; ONNX Runtime 1.30
// ter-embed di dalamnya — berkas wasm-nya memakai ort-wasm-simd-threaded
// R24 yang sudah ter-hosting) + model multilingual-e5-small q8 (MIT) +
// tokenizer + 2 config, untuk pencarian pintar galeri (semantik).
// R28: ternyata transformers.js 4.3.1 meminta varian wasm ASYNCIFY
// (ort-wasm-simd-threaded.asyncify.mjs + .wasm — BERBEDA dari varian
// non-asyncify R24) — ditambahkan ke daftar putih ini supaya mesin
// pencarian pintar R27 (yang diperbaiki R28) sepenuhnya self-host.
// Berkas terbuka: MODNet Apache-2.0, BiRefNet MIT, ONNX Runtime MIT, DeepFilterNet Apache-2.0 OR MIT, tesseract.js Apache-2.0, transformers.js Apache-2.0, e5-small MIT.
// Rute PUBLIK tanpa auth: ini bukan data pengguna, dan header cache
// immutable membuat unduhan besar cukup sekali per perangkat. Daftar putih
// NAMA mencegah pembacaan kunci R2 lain (foto tetap privat lewat rute
// media yang terlindungi auth). Dukungan Range sederhana (bytes=a-b /
// bytes=a-) dipakai verifikasi murah + unduhan parsial. MIME penting:
// .mjs WAJIB text/javascript (module import), .wasm application/wasm.
// R27: berkas model e5 beralamat ber-subdirektori ('e5/onnx/...') sehingga
// tak bisa lewat rute :name (satu segmen tanpa '/') — dilayani 4 rute
// eksplisit yang mendaftar SETELAH rute :name (urutan penting: rute
// spesifik lebih dulu dicocokkan pola penuhnya, rute :name tetap utk nama datar).
import { HttpError, route, type Ctx } from './util';
import type { Env } from './env';

interface ModelSpec { key: string; size: number; mime: string }

// size = byte persis berkas yang diunggah patcher (sha256 digerbang di sana)
const MODELS: Record<string, ModelSpec> = {
  'modnet-fp16.onnx': { key: 'models/modnet-fp16.onnx', size: 12984781, mime: 'application/octet-stream' },
  'birefnet-1024-fp16.onnx': { key: 'models/birefnet-1024-fp16.onnx', size: 114834127, mime: 'application/octet-stream' },
  // mesin ONNX Runtime Web 1.30.0 (ort.min.mjs di-import dinamis oleh klien)
  'ort.min.mjs': { key: 'models/ort.min.mjs', size: 367950, mime: 'text/javascript' },
  'ort-wasm-simd-threaded.mjs': { key: 'models/ort-wasm-simd-threaded.mjs', size: 24381, mime: 'text/javascript' },
  'ort-wasm-simd-threaded.jsep.mjs': { key: 'models/ort-wasm-simd-threaded.jsep.mjs', size: 46851, mime: 'text/javascript' },
  'ort-wasm-simd-threaded.wasm': { key: 'models/ort-wasm-simd-threaded.wasm', size: 14239897, mime: 'application/wasm' },
  'ort-wasm-simd-threaded.jsep.wasm': { key: 'models/ort-wasm-simd-threaded.jsep.wasm', size: 28312028, mime: 'application/wasm' },
  // mesin + model DeepFilterNet3 (R25 — peredam derau suara; wasm di-instantiate
  // di AudioWorklet klien, model tarball dibaca oleh wasm sendiri). Apache-2.0 OR MIT.
  'dfn3-bg.wasm': { key: 'models/dfn3-bg.wasm', size: 16418651, mime: 'application/wasm' },
  'dfn3-model.tar.gz': { key: 'models/dfn3-model.tar.gz', size: 7983136, mime: 'application/octet-stream' },
  // mesin OCR tesseract.js 7.0.0 (Apache-2.0) — R26 baca teks di foto.
  // esm = API utas-utama (di-import dinamis klien, pola R24 ort.min.mjs);
  // worker = skrip Web Worker; core = wasm leptonica+tesseract LSTM-only
  // (SIMD, wasm ter-embed base64 — satu berkas, tanpa unduhan .wasm lain);
  // lang = data bahasa Indonesia tessdata 4.0.0_best_int (LSTM int8).
  'tesseract.esm.min.js': { key: 'models/tesseract.esm.min.js', size: 63220, mime: 'text/javascript' },
  'tesseract-worker.js': { key: 'models/tesseract-worker.js', size: 111307, mime: 'text/javascript' },
  'tesseract-core-simd-lstm.wasm.js': { key: 'models/tesseract-core-simd-lstm.wasm.js', size: 3899472, mime: 'text/javascript' },
  'ind.traineddata.gz': { key: 'models/ind.traineddata.gz', size: 1194182, mime: 'application/gzip' },
  // R27: mesin transformers.js 4.3.1 (Apache-2.0) — pencarian pintar;
  // di-import dinamis klien (pola R24 ort.min.mjs / R26 tesseract.esm).
  'transformers.min.js': { key: 'models/transformers.min.js', size: 586230, mime: 'text/javascript' },
  // R28: wasm ORT 1.30 varian ASYNCIFY — diminta transformers.js 4.3.1
  // (mesin pencarian pintar). .mjs di-import dinamis oleh transformers,
  // .wasm diambil relatif terhadap wasmPaths ('/api/models/').
  'ort-wasm-simd-threaded.asyncify.mjs': { key: 'models/ort-wasm-simd-threaded.asyncify.mjs', size: 53057, mime: 'text/javascript' },
  'ort-wasm-simd-threaded.asyncify.wasm': { key: 'models/ort-wasm-simd-threaded.asyncify.wasm', size: 26781914, mime: 'application/wasm' },
};

// R27: model e5 — kunci R2 memakai subdirektori ('e5/onnx/...'), tak cocok
// untuk rute :name (satu segmen); dilayani 4 rute eksplisit di bawah.
const E5: Record<string, ModelSpec> = {
  'e5/config.json': { key: 'models/e5/config.json', size: 658, mime: 'application/json' },
  'e5/tokenizer_config.json': { key: 'models/e5/tokenizer_config.json', size: 443, mime: 'application/json' },
  'e5/tokenizer.json': { key: 'models/e5/tokenizer.json', size: 17082730, mime: 'application/json' },
  'e5/onnx/model_quantized.onnx': { key: 'models/e5/onnx/model_quantized.onnx', size: 118308185, mime: 'application/octet-stream' },
};

const CACHE = 'public, max-age=31536000, immutable';

/** R27: badan rute model yang dipakai bersama (nama datar maupun e5/*). */
async function serveModel(c: Ctx, m: ModelSpec): Promise<Response> {
  // Range: bytes=a-b atau bytes=a- (bentuk lain diabaikan -> GET penuh)
  const rm = /^bytes=(\d+)-(\d*)$/.exec(c.req.headers.get('range') ?? '');
  if (rm) {
    const off = Number(rm[1]);
    const len = rm[2] === '' ? undefined : Number(rm[2]) - off + 1;
    const robj = await c.env.PHOTOS.get(m.key, { range: { offset: off, length: len } }).catch(() => null);
    if (!robj || !robj.body) throw new HttpError(404, 'model_not_uploaded', 'Berkas model belum diunggah.');
    const end = Math.min(len === undefined ? robj.size - 1 : off + len - 1, robj.size - 1);
    return new Response(robj.body, {
      status: 206,
      headers: {
        'content-type': m.mime,
        'content-range': 'bytes ' + off + '-' + end + '/' + robj.size,
        'etag': robj.httpEtag,
        'cache-control': CACHE,
      },
    });
  }
  const obj = await c.env.PHOTOS.get(m.key).catch(() => null);
  if (!obj || !obj.body) throw new HttpError(404, 'model_not_uploaded', 'Berkas model belum diunggah.');
  return new Response(obj.body, {
    status: 200,
    headers: {
      'content-type': m.mime,
      'etag': obj.httpEtag,
      'cache-control': CACHE,
    },
  });
}

export const modelRoutes = [
  route('GET', '/api/models/:name', async (c) => {
    const m = MODELS[c.params.name];
    if (!m) throw new HttpError(404, 'model_not_found', 'Model tidak ditemukan.');
    return serveModel(c, m);
  }),
  // R27: 4 rute e5 — path multi-segmen; daftar putih eksplisit per rute.
  route('GET', '/api/models/e5/config.json', (c) => serveModel(c, E5['e5/config.json'])),
  route('GET', '/api/models/e5/tokenizer_config.json', (c) => serveModel(c, E5['e5/tokenizer_config.json'])),
  route('GET', '/api/models/e5/tokenizer.json', (c) => serveModel(c, E5['e5/tokenizer.json'])),
  route('GET', '/api/models/e5/onnx/model_quantized.onnx', (c) => serveModel(c, E5['e5/onnx/model_quantized.onnx'])),
];
