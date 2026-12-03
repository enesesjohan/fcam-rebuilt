// R61: uji pemblokir gesture browser — predikat murni + pasang/bongkar listener
// pada dokumen palsu (tanpa DOM nyata).
import { describe, expect, it } from 'vitest';
import { installNativeFeel, isZoomWheel } from '../src/lib/nativefeel';

/** Dokumen palsu pencatat listener. */
function docPalsu() {
  const map = new Map<string, Array<{ fn: any; opt: any }>>();
  return {
    map,
    addEventListener(t: string, fn: any, opt?: any) { (map.get(t) ?? map.set(t, []).get(t)!).push({ fn, opt }); },
    removeEventListener(t: string, fn: any) { const l = map.get(t); if (l) map.set(t, l.filter((x) => x.fn !== fn)); },
    panggil(t: string, ev: any) { for (const { fn } of map.get(t) ?? []) fn(ev); },
    jumlah(t: string) { return (map.get(t) ?? []).length; },
  };
}

describe('R61 nativefeel — predikat', () => {
  it('isZoomWheel: ctrl ATAU cmd = zoom halaman', () => {
    expect(isZoomWheel({ ctrlKey: true, metaKey: false })).toBe(true);
    expect(isZoomWheel({ ctrlKey: false, metaKey: true })).toBe(true);
    expect(isZoomWheel({ ctrlKey: false, metaKey: false })).toBe(false);
  });
});

describe('R61 nativefeel — pasang/bongkar', () => {
  it('memasang gesturestart + gesturechange + wheel, semuanya non-passive', () => {
    const d: any = docPalsu();
    installNativeFeel(d);
    expect(d.jumlah('gesturestart')).toBe(1);
    expect(d.jumlah('gesturechange')).toBe(1);
    expect(d.jumlah('wheel')).toBe(1);
    expect(d.map.get('wheel')![0].opt).toEqual({ passive: false });
    expect(d.map.get('gesturestart')![0].opt).toEqual({ passive: false });
  });

  it('gesturestart/gesturechange DICEGAH (preventDefault dipanggil)', () => {
    const d: any = docPalsu();
    installNativeFeel(d);
    let dicegah = 0;
    d.panggil('gesturestart', { preventDefault: () => dicegah++ });
    d.panggil('gesturechange', { preventDefault: () => dicegah++ });
    expect(dicegah).toBe(2);
  });

  it('wheel + ctrl dicegah; wheel biasa (gulir) TIDAK dicegah', () => {
    const d: any = docPalsu();
    installNativeFeel(d);
    let dicegah = 0;
    d.panggil('wheel', { ctrlKey: true, metaKey: false, preventDefault: () => dicegah++ });
    d.panggil('wheel', { ctrlKey: false, metaKey: true, preventDefault: () => dicegah++ });
    d.panggil('wheel', { ctrlKey: false, metaKey: false, preventDefault: () => dicegah++ });
    expect(dicegah).toBe(2); // dua zoom dicegah, satu gulir dibiarkan
  });

  it('idempoten per dokumen — dua kali pasang = listener tunggal', () => {
    const d: any = docPalsu();
    installNativeFeel(d);
    installNativeFeel(d);
    expect(d.jumlah('gesturestart')).toBe(1);
    expect(d.jumlah('wheel')).toBe(1);
  });

  it('bongkar membersihkan semua listener + boleh pasang ulang', () => {
    const d: any = docPalsu();
    const bongkar = installNativeFeel(d);
    bongkar();
    expect(d.jumlah('gesturestart')).toBe(0);
    expect(d.jumlah('gesturechange')).toBe(0);
    expect(d.jumlah('wheel')).toBe(0);
    installNativeFeel(d); // pasang ulang boleh
    expect(d.jumlah('wheel')).toBe(1);
  });

  it('dokumen berbeda = pemasangan terpisah (tak saling makan)', () => {
    const a: any = docPalsu(), b: any = docPalsu();
    installNativeFeel(a);
    installNativeFeel(b);
    expect(a.jumlah('wheel')).toBe(1);
    expect(b.jumlah('wheel')).toBe(1);
  });

  it('tanpa dokumen (lingkungan uji helper) = no-op aman', () => {
    expect(() => installNativeFeel(undefined as any)).not.toThrow();
  });
});
