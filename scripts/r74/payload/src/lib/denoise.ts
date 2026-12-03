// R25: bersihkan suara (peredam derau) — DeepFilterNet3 berjalan DI PERANGKAT
// lewat AudioWorklet + WebAssembly (SIMD). Mesin (df_bg.wasm — wasm-bindgen
// dari libDF DeepFilterNet) dan model (DeepFilterNet3_onnx.tar.gz) dimuat
// dari rute publik /api/models/* (R2, cache immutable) dan disimpan di Cache
// API supaya unduhan besar (±24 MB) hanya sekali per perangkat, TANPA
// membebani bundel aplikasi. Kode worklet di bawah adalah berkas
// DeepFilterWorklet dari paket deepfilternet3-noise-filter 1.3.0
// (github.com/mezonai/mezon-noise-suppression, Apache-2.0 OR MIT); model &
// wasm berasal dari DeepFilterNet (github.com/Rikorose/DeepFilterNet,
// Apache-2.0 OR MIT) — model identik byte-per-byte dengan rilis resmi
// upstream (diverifikasi sha). Dirancang untuk SUARA BICARA: pidato,
// sambutan, wawancara. Hasil pemrosesan = SALINAN BARU WAV mono 32 kHz —
// media asli tidak berubah.
import { deleteBlob, putBlob } from './blobstore';
import { listPhotos, putPhoto } from './db';
import { kick } from './sync';
import { sanitizeSegment } from '../../shared/filename';
import { apiUrl } from './native'; // R74: URL absolut worker di APK
import { encodeWav, fmtRecDur, MAX_WAV_BYTES, wavBytesFor, WAV_RATE } from './audiostudio';
import type { PhotoRec } from './types';

// ---- konstanta & tingkat peredaman ------------------------------------------

/** Batas durasi sumber (detik) — demi memori perangkat (decode + 2 render). */
export const MAX_DENOISE_SEC = 300;

/** Perkiraan unduhan pertama (mesin + model), MB — utk keterangan jujur di UI. */
export const DENOISE_FIRST_MB = 24;

/**
 * Jeda keluaran mesin (sampel @48 kHz) — TERUKUR di sandbox lewat uji impuls
 * terhadap build wasm yang di-pin sha (440b5d12…). Dipakai memangkas sunyi
 * di awal hasil render. Bila meleset sedikit, efeknya hanya geser ±40 ms.
 */
export const ENGINE_DELAY_48K = 1952;
/** Bantalan ekor render (sampel @48 kHz) supaya sinyal akhir sempat terproses. */
export const TAIL_PAD_48K = 4096;
/** Laju pemrosesan mesin DFN3 (Hz) — WAJIB 48 kHz, jangan diubah. */
const ENGINE_RATE = 48000;

export type DenoiseLevel = 'ringan' | 'sedang' | 'kuat';
export interface DenoiseLevelInfo { id: DenoiseLevel; db: number; label: string; note: string }

export const DENOISE_LEVELS: readonly DenoiseLevelInfo[] = [
  { id: 'ringan', db: 12, label: 'Ringan (12 dB)', note: 'Derau tipis diredam, suara asli paling terjaga — untuk ruangan relatif tenang.' },
  { id: 'sedang', db: 24, label: 'Sedang (24 dB)', note: 'Seimbang — cocok untuk kebanyakan rekaman acara (ruang kelas, aula sedang ramai).' },
  { id: 'kuat', db: 40, label: 'Kuat (40 dB)', note: 'Paling agresif — untuk tempat ramai/berdebum. Suara non-bicara (musik, tepuk tangan) ikut teredam.' },
];
export const DEFAULT_DENOISE_LEVEL: DenoiseLevel = 'sedang';

// ---- fungsi murni (ada unit test) --------------------------------------------

/** Batas redaman (dB) untuk sebuah tingkat — langsung jadi atten_lim mesin. */
export function dbFor(level: DenoiseLevel): number {
  const lv = DENOISE_LEVELS.find((x) => x.id === level);
  return lv ? lv.db : 24;
}

/** Rencanakan pembersihan: gerbang durasi + perkiraan ukuran hasil. */
export function planDenoise(durationSec: number): { ok: true; bytes: number } | { ok: false; error: string } {
  if (!Number.isFinite(durationSec) || durationSec <= 0) return { ok: false, error: 'Durasi media belum terbaca — tidak bisa membersihkan suaranya.' };
  if (durationSec > MAX_DENOISE_SEC) {
    return { ok: false, error: `Sumber ${fmtRecDur(durationSec)} terlalu panjang — maksimal ${MAX_DENOISE_SEC / 60} menit demi memori perangkat. Potong dulu medianya, lalu bersihkan potongannya.` };
  }
  const bytes = wavBytesFor(durationSec);
  if (bytes > MAX_WAV_BYTES) {
    return { ok: false, error: `Perkiraan WAV ${(bytes / 1e6).toFixed(1)} MB melebihi batas ${Math.floor(MAX_WAV_BYTES / 1e6)} MB.` };
  }
  return { ok: true, bytes };
}

/** Panjang render 48 kHz (sampel) utk durasi tertentu: inti + jeda + bantalan. */
export function renderFrames(durationSec: number): number {
  const d = Number.isFinite(durationSec) && durationSec > 0 ? durationSec : 0;
  return Math.max(1, Math.ceil(d * ENGINE_RATE)) + ENGINE_DELAY_48K + TAIL_PAD_48K;
}

/** Nama berkas hasil: nama-asli_bersih.wav (nomor naik bila bentrok, case-insensitive). */
export function denoiseFilename(srcFilename: string, taken: Iterable<string>, fallbackBase = 'audio'): string {
  const raw = (srcFilename || '').replace(/\.[^./\\]+$/, '').trim();
  const base = sanitizeSegment(raw || fallbackBase, 60, 'audio');
  const used = new Set([...taken].map((x) => x.toLowerCase()));
  for (let n = 1; n < 100000; n++) {
    const f = `${base}_bersih${n > 1 ? n : ''}.wav`;
    if (!used.has(f.toLowerCase())) return f;
  }
  return `${base}_bersih_${Date.now()}.wav`;
}

/** Apakah perangkat/browser bisa menjalankan fitur ini (AudioWorklet + WASM). */
export function denoiseSupported(): boolean {
  try {
    return typeof AudioWorkletNode !== 'undefined'
      && typeof WebAssembly !== 'undefined'
      && typeof OfflineAudioContext !== 'undefined';
  } catch { return false; }
}

// ---- kode worklet (DeepFilterWorklet 1.3.0 — utuh, tak diubah) ---------------
// Diekspor agar uji sandbox dapat memverifikasi byte-per-byte bahwa string
// yang dikirim = string yang diuji end-to-end dengan wasm+model sungguhan.

export const WORKLET_SRC = `(function () {
    'use strict';

    /* @ts-self-types="./df.d.ts" */

    // --- AudioWorklet polyfill ---------------------------------------------------
    // AudioWorkletGlobalScope has no TextDecoder/TextEncoder. wasm-bindgen 0.2.126
    // constructs \`new TextDecoder()\` at module top-level (unguarded), which throws
    // \`ReferenceError: TextDecoder is not defined\` inside a worklet and prevents
    // registerProcessor() from running. Provide minimal UTF-8 shims when absent.
    // (Only used for error/diagnostic strings; the audio path passes bytes/floats.)
    if (typeof TextDecoder === 'undefined') {
        globalThis.TextDecoder = class {
            decode(bytes) {
                if (!bytes) return '';
                const u8 = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes.buffer || bytes);
                let out = '';
                for (let i = 0; i < u8.length;) {
                    const c = u8[i++];
                    if (c < 0x80) out += String.fromCharCode(c);
                    else if (c < 0xE0) out += String.fromCharCode(((c & 0x1F) << 6) | (u8[i++] & 0x3F));
                    else if (c < 0xF0) out += String.fromCharCode(((c & 0x0F) << 12) | ((u8[i++] & 0x3F) << 6) | (u8[i++] & 0x3F));
                    else {
                        const cp = (((c & 0x07) << 18) | ((u8[i++] & 0x3F) << 12) | ((u8[i++] & 0x3F) << 6) | (u8[i++] & 0x3F)) - 0x10000;
                        out += String.fromCharCode(0xD800 + (cp >> 10), 0xDC00 + (cp & 0x3FF));
                    }
                }
                return out;
            }
        };
    }
    if (typeof TextEncoder === 'undefined') {
        globalThis.TextEncoder = class {
            encode(str) {
                const out = [];
                for (let i = 0; i < str.length; i++) {
                    let c = str.charCodeAt(i);
                    if (c < 0x80) out.push(c);
                    else if (c < 0x800) out.push(0xC0 | (c >> 6), 0x80 | (c & 0x3F));
                    else if (c >= 0xD800 && c < 0xDC00) {
                        const c2 = str.charCodeAt(++i);
                        c = 0x10000 + ((c & 0x3FF) << 10) + (c2 & 0x3FF);
                        out.push(0xF0 | (c >> 18), 0x80 | ((c >> 12) & 0x3F), 0x80 | ((c >> 6) & 0x3F), 0x80 | (c & 0x3F));
                    } else out.push(0xE0 | (c >> 12), 0x80 | ((c >> 6) & 0x3F), 0x80 | (c & 0x3F));
                }
                return new Uint8Array(out);
            }
            encodeInto(str, dst) {
                const enc = this.encode(str);
                dst.set(enc);
                return { read: str.length, written: enc.length };
            }
        };
    }

    /**
     * Create a DeepFilterNet Model
     *
     * Args:
     *     - path: File path to a DeepFilterNet tar.gz onnx model
     *     - atten_lim: Attenuation limit in dB.
     *
     * Returns:
     *     - DF state doing the full processing: stft, DNN noise reduction, istft.
     * @param {Uint8Array} model_bytes
     * @param {number} atten_lim
     * @returns {number}
     */
    function df_create(model_bytes, atten_lim) {
        const ptr0 = passArray8ToWasm0(model_bytes, wasm.__wbindgen_malloc_command_export);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.df_create(ptr0, len0, atten_lim);
        return ret >>> 0;
    }

    /**
     * Get DeepFilterNet frame size in samples.
     * @param {number} st
     * @returns {number}
     */
    function df_get_frame_length(st) {
        const ret = wasm.df_get_frame_length(st);
        return ret >>> 0;
    }

    /**
     * Processes a chunk of samples.
     *
     * Args:
     *     - df_state: Created via df_create()
     *     - input: Input buffer of length df_get_frame_length()
     *     - output: Output buffer of length df_get_frame_length()
     *
     * Returns:
     *     - Local SNR of the current frame.
     * @param {number} st
     * @param {Float32Array} input
     * @returns {Float32Array}
     */
    function df_process_frame(st, input) {
        const ptr0 = passArrayF32ToWasm0(input, wasm.__wbindgen_malloc_command_export);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.df_process_frame(st, ptr0, len0);
        return ret;
    }

    /**
     * Set DeepFilterNet attenuation limit.
     *
     * Args:
     *     - lim_db: New attenuation limit in dB.
     * @param {number} st
     * @param {number} lim_db
     */
    function df_set_atten_lim(st, lim_db) {
        wasm.df_set_atten_lim(st, lim_db);
    }
    function __wbg_get_imports() {
        const import0 = {
            __proto__: null,
            __wbg___wbindgen_throw_344f42d3211c4765: function(arg0, arg1) {
                throw new Error(getStringFromWasm0(arg0, arg1));
            },
            __wbg_getRandomValues_cc7f052a444bb2ce: function() { return handleError(function (arg0, arg1) {
                globalThis.crypto.getRandomValues(getArrayU8FromWasm0(arg0, arg1));
            }, arguments); },
            __wbg_new_from_slice_ddf8b82c4d6af38e: function(arg0, arg1) {
                const ret = new Float32Array(getArrayF32FromWasm0(arg0, arg1));
                return ret;
            },
            __wbindgen_init_externref_table: function() {
                const table = wasm.__wbindgen_externrefs;
                const offset = table.grow(4);
                table.set(0, undefined);
                table.set(offset + 0, undefined);
                table.set(offset + 1, null);
                table.set(offset + 2, true);
                table.set(offset + 3, false);
            },
        };
        return {
            __proto__: null,
            "./df_bg.js": import0,
        };
    }

    (typeof FinalizationRegistry === 'undefined')
        ? { }
        : new FinalizationRegistry(ptr => wasm.__wbg_dfstate_free(ptr, 1));

    function addToExternrefTable0(obj) {
        const idx = wasm.__externref_table_alloc_command_export();
        wasm.__wbindgen_externrefs.set(idx, obj);
        return idx;
    }

    function getArrayF32FromWasm0(ptr, len) {
        ptr = ptr >>> 0;
        return getFloat32ArrayMemory0().subarray(ptr / 4, ptr / 4 + len);
    }

    function getArrayU8FromWasm0(ptr, len) {
        ptr = ptr >>> 0;
        return getUint8ArrayMemory0().subarray(ptr / 1, ptr / 1 + len);
    }

    let cachedFloat32ArrayMemory0 = null;
    function getFloat32ArrayMemory0() {
        if (cachedFloat32ArrayMemory0 === null || cachedFloat32ArrayMemory0.byteLength === 0) {
            cachedFloat32ArrayMemory0 = new Float32Array(wasm.memory.buffer);
        }
        return cachedFloat32ArrayMemory0;
    }

    function getStringFromWasm0(ptr, len) {
        return decodeText(ptr >>> 0, len);
    }

    let cachedUint8ArrayMemory0 = null;
    function getUint8ArrayMemory0() {
        if (cachedUint8ArrayMemory0 === null || cachedUint8ArrayMemory0.byteLength === 0) {
            cachedUint8ArrayMemory0 = new Uint8Array(wasm.memory.buffer);
        }
        return cachedUint8ArrayMemory0;
    }

    function handleError(f, args) {
        try {
            return f.apply(this, args);
        } catch (e) {
            const idx = addToExternrefTable0(e);
            wasm.__wbindgen_exn_store_command_export(idx);
        }
    }

    function passArray8ToWasm0(arg, malloc) {
        const ptr = malloc(arg.length * 1, 1) >>> 0;
        getUint8ArrayMemory0().set(arg, ptr / 1);
        WASM_VECTOR_LEN = arg.length;
        return ptr;
    }

    function passArrayF32ToWasm0(arg, malloc) {
        const ptr = malloc(arg.length * 4, 4) >>> 0;
        getFloat32ArrayMemory0().set(arg, ptr / 4);
        WASM_VECTOR_LEN = arg.length;
        return ptr;
    }

    let cachedTextDecoder = new TextDecoder('utf-8', { ignoreBOM: true, fatal: true });
    cachedTextDecoder.decode();
    const MAX_SAFARI_DECODE_BYTES = 2146435072;
    let numBytesDecoded = 0;
    function decodeText(ptr, len) {
        numBytesDecoded += len;
        if (numBytesDecoded >= MAX_SAFARI_DECODE_BYTES) {
            cachedTextDecoder = new TextDecoder('utf-8', { ignoreBOM: true, fatal: true });
            cachedTextDecoder.decode();
            numBytesDecoded = len;
        }
        return cachedTextDecoder.decode(getUint8ArrayMemory0().subarray(ptr, ptr + len));
    }

    let WASM_VECTOR_LEN = 0;

    let wasm;
    function __wbg_finalize_init(instance, module) {
        wasm = instance.exports;
        cachedFloat32ArrayMemory0 = null;
        cachedUint8ArrayMemory0 = null;
        wasm.__wbindgen_start();
        return wasm;
    }

    function initSync(module) {
        if (wasm !== undefined) return wasm;


        if (module !== undefined) {
            if (Object.getPrototypeOf(module) === Object.prototype) {
                ({module} = module);
            } else {
                console.warn('using deprecated parameters for \`initSync()\`; pass a single object instead');
            }
        }

        const imports = __wbg_get_imports();
        if (!(module instanceof WebAssembly.Module)) {
            module = new WebAssembly.Module(module);
        }
        const instance = new WebAssembly.Instance(module, imports);
        return __wbg_finalize_init(instance);
    }

    const WorkletMessageTypes = {
        SET_SUPPRESSION_LEVEL: 'SET_SUPPRESSION_LEVEL',
        SET_BYPASS: 'SET_BYPASS'
    };

    class DeepFilterAudioProcessor extends AudioWorkletProcessor {
        constructor(options) {
            super();
            this.dfModel = null;
            this.inputWritePos = 0;
            this.inputReadPos = 0;
            this.outputWritePos = 0;
            this.outputReadPos = 0;
            this.bypass = false;
            this.isInitialized = false;
            this.tempFrame = null;
            this.bufferSize = 8192;
            this.inputBuffer = new Float32Array(this.bufferSize);
            this.outputBuffer = new Float32Array(this.bufferSize);
            try {
                // Initialize WASM from pre-compiled module
                initSync(options.processorOptions.wasmModule);
                const modelBytes = new Uint8Array(options.processorOptions.modelBytes);
                const handle = df_create(modelBytes, options.processorOptions.suppressionLevel ?? 50);
                const frameLength = df_get_frame_length(handle);
                this.dfModel = { handle, frameLength };
                this.bufferSize = frameLength * 4;
                this.inputBuffer = new Float32Array(this.bufferSize);
                this.outputBuffer = new Float32Array(this.bufferSize);
                // Pre-allocate temp frame buffer for processing
                this.tempFrame = new Float32Array(frameLength);
                this.isInitialized = true;
                this.port.onmessage = (event) => {
                    this.handleMessage(event.data);
                };
            }
            catch (error) {
                console.error('Failed to initialize DeepFilter in AudioWorklet:', error);
                this.isInitialized = false;
            }
        }
        handleMessage(data) {
            switch (data.type) {
                case WorkletMessageTypes.SET_SUPPRESSION_LEVEL:
                    if (this.dfModel && typeof data.value === 'number') {
                        const level = Math.max(0, Math.min(100, Math.floor(data.value)));
                        df_set_atten_lim(this.dfModel.handle, level);
                    }
                    break;
                case WorkletMessageTypes.SET_BYPASS:
                    this.bypass = Boolean(data.value);
                    break;
            }
        }
        getInputAvailable() {
            return (this.inputWritePos - this.inputReadPos + this.bufferSize) % this.bufferSize;
        }
        getOutputAvailable() {
            return (this.outputWritePos - this.outputReadPos + this.bufferSize) % this.bufferSize;
        }
        process(inputList, outputList) {
            const sourceLimit = Math.min(inputList.length, outputList.length);
            const input = inputList[0]?.[0];
            if (!input) {
                return true;
            }
            // Passthrough mode - copy input to all output channels
            if (!this.isInitialized || !this.dfModel || this.bypass || !this.tempFrame) {
                for (let inputNum = 0; inputNum < sourceLimit; inputNum++) {
                    const output = outputList[inputNum];
                    const channelCount = output.length;
                    for (let channelNum = 0; channelNum < channelCount; channelNum++) {
                        output[channelNum].set(input);
                    }
                }
                return true;
            }
            // Write input to ring buffer
            for (let i = 0; i < input.length; i++) {
                this.inputBuffer[this.inputWritePos] = input[i];
                this.inputWritePos = (this.inputWritePos + 1) % this.bufferSize;
            }
            const frameLength = this.dfModel.frameLength;
            while (this.getInputAvailable() >= frameLength) {
                // Extract frame from ring buffer
                for (let i = 0; i < frameLength; i++) {
                    this.tempFrame[i] = this.inputBuffer[this.inputReadPos];
                    this.inputReadPos = (this.inputReadPos + 1) % this.bufferSize;
                }
                const processed = df_process_frame(this.dfModel.handle, this.tempFrame);
                // Write to output ring buffer
                for (let i = 0; i < processed.length; i++) {
                    this.outputBuffer[this.outputWritePos] = processed[i];
                    this.outputWritePos = (this.outputWritePos + 1) % this.bufferSize;
                }
            }
            const outputAvailable = this.getOutputAvailable();
            if (outputAvailable >= 128) {
                for (let inputNum = 0; inputNum < sourceLimit; inputNum++) {
                    const output = outputList[inputNum];
                    const channelCount = output.length;
                    for (let channelNum = 0; channelNum < channelCount; channelNum++) {
                        const outputChannel = output[channelNum];
                        let readPos = this.outputReadPos;
                        for (let i = 0; i < 128; i++) {
                            outputChannel[i] = this.outputBuffer[readPos];
                            readPos = (readPos + 1) % this.bufferSize;
                        }
                    }
                }
                this.outputReadPos = (this.outputReadPos + 128) % this.bufferSize;
            }
            return true;
        }
    }
    registerProcessor('deepfilter-audio-processor', DeepFilterAudioProcessor);

})();
`;

// ---- unduh mesin & model via Cache API (besar cukup sekali) ------------------

const MCACHE = 'r25-denoise-v1';

async function assetBuffer(file: string): Promise<ArrayBuffer> {
  const url = apiUrl('/api/models/' + file); // R74: URL absolut di APK (Cache API menerima URL absolut)
  try {
    const r = await (await caches.open(MCACHE)).match(url);
    if (r) return r.arrayBuffer();
  } catch { /* tanpa Cache API (mode privat?) — lanjut fetch */ }
  const res = await fetch(url);
  if (!res.ok) throw new Error(`Berkas AI (${file}) tidak tersedia dari server (HTTP ${res.status}). Coba lagi beberapa saat.`);
  try { await (await caches.open(MCACHE)).put(url, res.clone()); } catch { /* cache penuh — unduhan tetap jalan */ }
  return res.arrayBuffer();
}

let wUrl: string | null = null;
function workletUrl(): string {
  if (wUrl === null) wUrl = URL.createObjectURL(new Blob([WORKLET_SRC], { type: 'text/javascript' }));
  return wUrl;
}

// ---- DOM: pipeline inti --------------------------------------------------------

/** Render buffer apa pun ke mono 48 kHz lewat OfflineAudioContext (resample+downmix). */
async function toMono48(buf: AudioBuffer, OAC: any): Promise<AudioBuffer> {
  if (buf.numberOfChannels === 1 && buf.sampleRate === ENGINE_RATE) return buf;
  const frames = Math.max(1, Math.ceil(buf.duration * ENGINE_RATE));
  const off = new OAC(1, frames, ENGINE_RATE);
  const s = off.createBufferSource();
  s.buffer = buf;
  s.connect(off.destination);
  s.start(0);
  return off.startRendering();
}

/**
 * Bersihkan derau satu media (audio ATAU video — suaranya dibaca browser).
 * Semua tahap jujur dilaporkan lewat onStage(label, pct?); tahap AI tidak
 * punya persentase sejati sehingga pct dikosongkan (bukan persen palsu).
 */
export async function denoiseToWav(src: Blob, level: DenoiseLevel, onStage?: (label: string, pct?: number) => void): Promise<{ blob: Blob; seconds: number }> {
  const AC = (window.AudioContext || (window as any).webkitAudioContext);
  const OAC = (window.OfflineAudioContext || (window as any).webkitOfflineAudioContext);
  if (!AC || !OAC) throw new Error('Browser ini tidak mendukung pengolahan audio.');

  onStage?.('Memuat mesin & model AI (sekali di awal — bisa lama)');
  const [wasmBytes, modelBytes] = await Promise.all([assetBuffer('dfn3-bg.wasm'), assetBuffer('dfn3-model.tar.gz')]);
  let wasmModule: WebAssembly.Module;
  try {
    wasmModule = await WebAssembly.compile(wasmBytes);
  } catch {
    throw new Error('Mesin AI tidak dapat dijalankan di browser ini (butuh Chrome/Edge 91+, Firefox 89+, atau Safari 16.4+).');
  }

  onStage?.('Membaca suara media… (berkas besar bisa lama)');
  const actx = new AC();
  let decoded: AudioBuffer;
  try {
    decoded = await actx.decodeAudioData(await src.arrayBuffer());
  } catch {
    try { await actx.close(); } catch { /* */ }
    throw new Error('Suara media tidak dapat dibaca — mungkin tanpa audio atau formatnya tidak dikenal browser ini.');
  }
  try { await actx.close(); } catch { /* */ }
  const plan = planDenoise(decoded.duration);
  if (!plan.ok) throw new Error(plan.error);

  // Tahap 1: pastikan mono 48 kHz (mesin DFN3 wajib 48k; stereo di-downmix).
  onStage?.('Menyiapkan suara (mono 48 kHz)…');
  const mono48 = await toMono48(decoded, OAC);

  // Tahap 2: render lewat worklet DFN3 di OfflineAudioContext (lebih cepat
  // dari waktu nyata di sebagian besar perangkat; tanpa persentase jujur).
  onStage?.('AI membersihkan suara… (kecepatan mengikuti perangkat)');
  const off = new OAC(1, renderFrames(mono48.duration), ENGINE_RATE);
  await off.audioWorklet.addModule(workletUrl());
  const node = new AudioWorkletNode(off, 'deepfilter-audio-processor', {
    channelCount: 1,
    channelCountMode: 'explicit',
    processorOptions: { wasmModule, modelBytes, suppressionLevel: dbFor(level) },
  });
  const s = off.createBufferSource();
  s.buffer = mono48;
  s.connect(node);
  node.connect(off.destination);
  s.start(0);
  let rendered: AudioBuffer;
  try {
    rendered = await off.startRendering();
  } catch (e) {
    throw new Error('Mesin AI gagal memproses suara ini (' + (e instanceof Error ? e.message : String(e)) + ').');
  } finally {
    try { node.disconnect(); } catch { /* */ }
  }
  const data = rendered.getChannelData(0);
  // Jaring pengaman: bila mesin gagal berjalan di worklet (browser terlalu
  // lama), worklet mengalihkan audio APA ADANYA — keluaran identik bit-per-bit
  // dengan masukan pada indeks sama. Deteksi itu -> gagal jujur, bukan hasil
  // palsu "bersih" yang sebenarnya tak diproses.
  {
    const idata = mono48.getChannelData(0);
    let start = -1;
    for (let i = 0; i + 64 < idata.length; i++) { if (Math.abs(idata[i]) > 0.01) { start = i; break; } }
    if (start >= 0) {
      let same = 0;
      for (let i = 0; i < 64; i++) if (data[start + i] === idata[start + i]) same++;
      if (same === 64) {
        throw new Error('Mesin AI tidak berjalan di browser ini (worklet mengalihkan tanpa memproses) — pakai Chrome/Edge 91+, Firefox 89+, atau Safari 16.4+.');
      }
    }
  }
  const take = Math.max(1, Math.ceil(mono48.duration * ENGINE_RATE));
  const trimmed = new Float32Array(take);
  trimmed.set(data.subarray(ENGINE_DELAY_48K, ENGINE_DELAY_48K + take));

  // Tahap 3: turunkan ke 32 kHz mono (konsisten dengan fitur Ambil suaranya).
  onStage?.('Menyesuaikan ke WAV mono 32 kHz…');
  const frames32 = Math.max(1, Math.ceil(mono48.duration * WAV_RATE));
  const off2 = new OAC(1, frames32, WAV_RATE);
  const buf2 = off2.createBuffer(1, trimmed.length, ENGINE_RATE);
  buf2.copyToChannel(trimmed, 0);
  const s2 = off2.createBufferSource();
  s2.buffer = buf2;
  s2.connect(off2.destination);
  s2.start(0);
  const r32 = await off2.startRendering();

  onStage?.('Menyusun WAV…', 0);
  const blob = encodeWav(r32.getChannelData(0), WAV_RATE, (pct) => onStage?.('Menyusun WAV…', pct));
  if (blob.size > MAX_WAV_BYTES) {
    throw new Error(`Hasil WAV ${(blob.size / 1e6).toFixed(1)} MB melebihi batas ${Math.floor(MAX_WAV_BYTES / 1e6)} MB.`);
  }
  return { blob, seconds: mono48.duration };
}

// ---- penyimpanan (meniru pola saveAudioCopy Rilis 20) --------------------------

/** Simpan hasil bersih sebagai PhotoRec BARU (metadata disalin dari sumber).
 *  State ready_to_upload → langsung ikut antre unggah. Tanpa thumbnail (audio). */
export async function saveDenoisedAudio(src: PhotoRec, wav: Blob): Promise<PhotoRec> {
  if (wav.size > MAX_WAV_BYTES) {
    throw new Error(`Hasil WAV ${(wav.size / 1e6).toFixed(1)} MB melebihi batas ${Math.floor(MAX_WAV_BYTES / 1e6)} MB.`);
  }
  const id = crypto.randomUUID();
  const loc = await putBlob(id, wav);
  const taken = (await listPhotos(src.accountId)).map((p) => p.filename);
  const fallback = sanitizeSegment(src.childName || src.activityName || 'Dokumentasi', 40);
  const filename = denoiseFilename(src.filename, taken, fallback);
  const rec: PhotoRec = {
    id, accountId: src.accountId, kind: 'audio',
    childName: src.childName, className: src.className, activityName: src.activityName, note: src.note ?? '',
    capturedAt: src.capturedAt, savedAt: Date.now(),
    mime: 'audio/wav', size: wav.size, filename,
    deviceId: src.deviceId, deviceLabel: src.deviceLabel,
    state: 'ready_to_upload', loc, attempts: 0, nextRetryAt: 0,
  };
  try { await putPhoto(rec); } catch (e) { await deleteBlob(id, loc); throw e; }
  kick();
  return rec;
}
