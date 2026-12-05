// R24: Hosting model AI potong-latar (cutout) - rute publik baca-saja dari R2.
// Model adalah berkas terbuka (MODNet Apache-2.0; BiRefNet-lite MIT) yang
// diunduh dari HuggingFace oleh patcher lalu diunggah ke prefix models/ di
// bucket R2 (binding PHOTOS). Rute PUBLIK tanpa auth: model bukan data
// pengguna, dan header cache immutable membuat unduhan (6,6 MB / 115 MB)
// cukup sekali per perangkat. Daftar putih NAMA mencegah pembacaan kunci R2
// lain (foto tetap privat lewat rute media yang terlindungi auth).
// Dukungan Range sederhana (bytes=a-b / bytes=a-) dipakai pemeriksaan asap
// patcher supaya verifikasi berkas 115 MB hanya membaca 1 MB pertama.
import { HttpError, route } from './util';
import type { Env } from './env';

interface ModelSpec { key: string; size: number }

// size = byte persis berkas yang diunggah patcher (sha256 digerbang di sana)
const MODELS: Record<string, ModelSpec> = {
  'modnet-q8.onnx': { key: 'models/modnet-q8.onnx', size: 6632188 },
  'birefnet-1024-fp16.onnx': { key: 'models/birefnet-1024-fp16.onnx', size: 114834127 },
};

const CACHE = 'public, max-age=31536000, immutable';

export const modelRoutes = [
  route('GET', '/api/models/:name', async (c) => {
    const m = MODELS[c.params.name];
    if (!m) throw new HttpError(404, 'model_not_found', 'Model tidak ditemukan.');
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
          'content-type': 'application/octet-stream',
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
        'content-type': 'application/octet-stream',
        'etag': obj.httpEtag,
        'cache-control': CACHE,
      },
    });
  }),
];
