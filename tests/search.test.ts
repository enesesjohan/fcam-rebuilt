import { describe, expect, it } from 'vitest';
import { NOPROJ, photoMatches, sortPhotos, tokenize, type Filters } from '../src/lib/search';
import type { PhotoRec } from '../src/lib/types';

const photo = (over: Partial<PhotoRec> = {}): PhotoRec => ({
  id: 'p1', accountId: 'A', kind: 'photo',
  childName: 'Ahmad Fauzan', className: '6A', activityName: 'Pembaruan Data', note: 'Ingin jadi pilot',
  capturedAt: 1000, savedAt: 1000, mime: 'image/jpeg', size: 100,
  filename: '20260101_090000_Ahmad_Fauzan_6A_001.jpg',
  deviceId: 'dev-1', deviceLabel: 'HP Ustaz Ahmad',
  state: 'synced', loc: 'none', attempts: 0, nextRetryAt: 0,
  ...over,
});
const NO: Filters = { tokens: [], className: '', project: '', device: '', from: null, to: null };

describe('tokenize', () => {
  it('kecilkan huruf, pecah per kata, buang kosong', () => {
    expect(tokenize('  Ahmad   FAUZAN ')).toEqual(['ahmad', 'fauzan']);
    expect(tokenize('')).toEqual([]);
  });
});

describe('omni search', () => {
  it('mencari di nama anak', () => expect(photoMatches(photo(), { ...NO, tokens: ['ahmad'] })).toBe(true));
  it('mencari di kelas', () => expect(photoMatches(photo(), { ...NO, tokens: ['6a'] })).toBe(true));
  it('mencari di project', () => expect(photoMatches(photo(), { ...NO, tokens: ['pembaruan'] })).toBe(true));
  it('mencari di catatan', () => expect(photoMatches(photo(), { ...NO, tokens: ['pilot'] })).toBe(true));
  it('mencari di perangkat', () => expect(photoMatches(photo(), { ...NO, tokens: ['ustaz'] })).toBe(true));
  it('mencari di nama file', () => expect(photoMatches(photo(), { ...NO, tokens: ['fauzan_6a'] })).toBe(true));
  it('toleran salah ketik pendek (ahmd → ahmad)', () => expect(photoMatches(photo(), { ...NO, tokens: ['ahmd'] })).toBe(true));
  it('toleran salah ketik panjang (pembaruang → pembaruan)', () => expect(photoMatches(photo(), { ...NO, tokens: ['pembaruang'] })).toBe(true));
  it('beberapa kata: semua harus cocok (AND)', () => {
    expect(photoMatches(photo(), { ...NO, tokens: ['ahmad', '6a'] })).toBe(true);
    expect(photoMatches(photo(), { ...NO, tokens: ['ahmad', '7b'] })).toBe(false);
  });
  it('tidak cocok → false', () => expect(photoMatches(photo(), { ...NO, tokens: ['zebra'] })).toBe(false));
});

describe('saringan', () => {
  it('kelas', () => {
    expect(photoMatches(photo(), { ...NO, className: '6A' })).toBe(true);
    expect(photoMatches(photo(), { ...NO, className: '5B' })).toBe(false);
  });
  it('project & tanpa project', () => {
    expect(photoMatches(photo(), { ...NO, project: 'Pembaruan Data' })).toBe(true);
    expect(photoMatches(photo({ activityName: '' }), { ...NO, project: NOPROJ })).toBe(true);
    expect(photoMatches(photo(), { ...NO, project: NOPROJ })).toBe(false);
  });
  it('perangkat pengambil', () => {
    expect(photoMatches(photo(), { ...NO, device: 'dev-1' })).toBe(true);
    expect(photoMatches(photo(), { ...NO, device: 'dev-9' })).toBe(false);
  });
  it('rentang tanggal (from inklusif, to eksklusif)', () => {
    expect(photoMatches(photo(), { ...NO, from: 500, to: 1500 })).toBe(true);
    expect(photoMatches(photo(), { ...NO, from: 1000 })).toBe(true);
    expect(photoMatches(photo(), { ...NO, to: 1000 })).toBe(false);
    expect(photoMatches(photo(), { ...NO, from: 2000 })).toBe(false);
  });
});

describe('urutan', () => {
  const a = photo({ id: 'a', childName: 'Budi', capturedAt: 300, size: 50, state: 'synced' });
  const b = photo({ id: 'b', childName: 'Siti', capturedAt: 100, size: 300, state: 'upload_failed' });
  const c = photo({ id: 'c', childName: 'Ahmad', capturedAt: 200, size: 100, state: 'synced' });
  it('waktu ambil naik/turun', () => {
    expect(sortPhotos([a, b, c], 'captured', 'asc').map((p) => p.id)).toEqual(['b', 'c', 'a']);
    expect(sortPhotos([a, b, c], 'captured', 'desc').map((p) => p.id)).toEqual(['a', 'c', 'b']);
  });
  it('nama anak naik', () => expect(sortPhotos([a, b, c], 'name', 'asc').map((p) => p.id)).toEqual(['c', 'a', 'b']));
  it('ukuran naik', () => expect(sortPhotos([a, b, c], 'size', 'asc').map((p) => p.id)).toEqual(['a', 'c', 'b']));
  it('status naik: yang bermasalah duluan', () => expect(sortPhotos([a, b, c], 'status', 'asc').map((p) => p.id)).toEqual(['b', 'c', 'a']));
});
