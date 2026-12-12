// R72: uji fondasi deteksi native — isNativeApp() harus:
//   - false di browser/PWA biasa (tidak ada Capacitor global tersuntik),
//   - true di dalam APK (runtime Capacitor menyuntik isNativePlatform),
//   - false untuk objek Capacitor palsu (tanpa isNativePlatform),
//   - false bila isNativePlatform ada tapi balik bukan true.
// Memakai globalThis (bukan window) supaya jalan di vitest lingkungan
// node — di browser globalThis === window, jadi perilaku sama.
import { afterEach, describe, expect, it } from 'vitest';
import { isNativeApp } from '../src/lib/native';

describe('R72 native.ts — deteksi APK (fondasi hybrid)', () => {
  afterEach(() => { delete (globalThis as { Capacitor?: unknown }).Capacitor; });

  it('browser/PWA biasa: false (tidak ada globalThis.Capacitor)', () => {
    expect(isNativeApp()).toBe(false);
  });

  it('di dalam APK (Capacitor menyuntik jembatan): true', () => {
    (globalThis as { Capacitor?: unknown }).Capacitor = { isNativePlatform: () => true };
    expect(isNativeApp()).toBe(true);
  });

  it('objek Capacitor palsu (tanpa isNativePlatform): false', () => {
    (globalThis as { Capacitor?: unknown }).Capacitor = { hello: 1 };
    expect(isNativeApp()).toBe(false);
  });

  it('isNativePlatform ada tapi balik bukan true: false', () => {
    (globalThis as { Capacitor?: unknown }).Capacitor = { isNativePlatform: () => 'yes' };
    expect(isNativeApp()).toBe(false);
  });
});
