import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { toast, getToasts, subscribeToasts } from '../src/lib/toast';

// R70: antrean toast jujur — dedup pesan identik + batas tumpukan.
// (toast.ts murni tanpa DOM, jadi bisa diuji langsung dengan timer palsu.)
describe('R70: toast — dedup & batas tumpukan', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.runAllTimers(); // bersihkan sisa antrean dari uji sebelumnya
  });
  afterEach(() => {
    vi.runAllTimers();
    vi.useRealTimers();
  });

  it('toast dasar tampil lalu hilang sendiri sesuai waktunya', () => {
    toast('Halo', 'ok', 1000);
    expect(getToasts().length).toBe(1);
    expect(getToasts()[0].msg).toBe('Halo');
    vi.advanceTimersByTime(999);
    expect(getToasts().length).toBe(1);
    vi.advanceTimersByTime(2);
    expect(getToasts().length).toBe(0);
  });

  it('pesan identik berulang TIDAK menumpuk (tetap satu entri)', () => {
    toast('Tidak dapat terhubung.', 'err');
    toast('Tidak dapat terhubung.', 'err');
    toast('Tidak dapat terhubung.', 'err');
    expect(getToasts().length).toBe(1);
  });

  it('pesan sama tapi JENIS beda tetap entri terpisah (info vs err)', () => {
    toast('Perhatian', 'info');
    toast('Perhatian', 'err');
    expect(getToasts().length).toBe(2);
    expect(getToasts().map((t) => t.kind).sort()).toEqual(['err', 'info']);
  });

  it('pesan identik diperpanjang umurnya: tak hilang di waktu lama, hilang di waktu baru', () => {
    toast('Sedang offline', 'err', 1000);
    vi.advanceTimersByTime(900);
    toast('Sedang offline', 'err', 2000); // perpanjang 2 dtk dari sekarang
    vi.advanceTimersByTime(1000); // lewat batas lama (900+1000 > 1000)
    expect(getToasts().length).toBe(1); // masih tampil
    vi.advanceTimersByTime(1000); // batas baru terlampaui
    expect(getToasts().length).toBe(0);
  });

  it('batas tumpukan 4: banjir toast -> terlama terdorong keluar, terbaru tetap', () => {
    for (let i = 1; i <= 7; i++) toast(`Pesan ${i}`, 'info', 60_000);
    const t = getToasts();
    expect(t.length).toBe(4);
    expect(t.map((x) => x.msg)).toEqual(['Pesan 4', 'Pesan 5', 'Pesan 6', 'Pesan 7']);
  });

  it('yang terdorong keluar oleh banjir juga mati pengatur waktunya (tak bangkit lagi)', () => {
    for (let i = 1; i <= 6; i++) toast(`Pesan ${i}`, 'info', 60_000);
    vi.runAllTimers(); // semua harus bersih — tak ada toast zombi dari entri terdorong
    expect(getToasts().length).toBe(0);
  });

  it('subscribe dipanggil saat toast muncul dan saat hilang', () => {
    let kali = 0;
    const off = subscribeToasts(() => { kali++; });
    toast('A', 'ok', 500);
    expect(kali).toBe(1);
    vi.advanceTimersByTime(501);
    expect(kali).toBe(2);
    off();
    toast('B', 'ok', 500);
    expect(kali).toBe(2); // berhenti setelah unsub
  });

  it('dedup tidak memanggil subscribe lagi (tak ada re-render sia-sia)', () => {
    let kali = 0;
    subscribeToasts(() => { kali++; });
    toast('Sama', 'err', 500);
    toast('Sama', 'err', 500);
    expect(kali).toBe(1);
  });
});
