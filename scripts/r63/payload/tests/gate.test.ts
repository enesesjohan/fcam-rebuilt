// R63: uji gerbang perangkat — logika murni worker (worker/src/gate.ts) +
// toko status klien (src/lib/devicegate.ts).
// PENTING ANTI-BOCOR: aturan panjang nama TIDAK BOLEH muncul di pesan error/
// hint (hanya boolean). Uji "tanpa digit" menjaga itu.
import { describe, expect, it } from 'vitest';
import { GATE_MS, assertWriteAllowed, nameOkOf, resolveGate, sessionGate, GATE_MSG, type GateDb } from '../worker/src/gate';
import { clearGate, gateHints, getGateSnap, setGate, subscribeGate } from '../src/lib/devicegate';

/** DB palsu: SELECT mengembalikan `row`; semua query dicatat utk assert. */
function makeDb(row: Record<string, unknown> | null) {
  const calls: string[] = [];
  const db: GateDb = {
    prepare(q: string) {
      calls.push(q);
      return {
        bind(..._v: unknown[]) {
          return {
            async first<T>() { return row as T | null; },
            async run() { return { ok: true }; },
          };
        },
      };
    },
  };
  return { db, calls };
}

const NO_DIGITS = (s: string) => !/\d/.test(s);

describe('R63 gerbang — konstanta & nama (worker murni)', () => {
  it('timer mode terbatas = 3 menit (jawaban lapangan #2)', () => {
    expect(GATE_MS).toBe(180_000);
  });
  it('nama sah: cukup panjang, dipangkas spasi ganda', () => {
    expect(nameOkOf('HP Ustaz Ahmad — SMP')).toBe(true);
    expect(nameOkOf('  Laptop   Tata Usaha  ')).toBe(true);
    expect(nameOkOf('ab')).toBe(false);
    expect(nameOkOf('    ')).toBe(false);
    expect(nameOkOf('a b c d')).toBe(true); // 7 char pasca-normalisasi
  });
  it('nama sah: input bukan string ditolak jujur', () => {
    expect(nameOkOf(undefined)).toBe(false);
    expect(nameOkOf(12345 as unknown)).toBe(false);
  });
  it('pesan gerbang TIDAK memuat digit (aturan dirahasiakan)', () => {
    expect(NO_DIGITS(GATE_MSG)).toBe(true);
  });
});

describe('R63 resolveGate — transisi status per device', () => {
  it('deviceId kosong (klien pra-R44) => legacy lolos, NOL query DB', async () => {
    const { db, calls } = makeDb(null);
    const g = await resolveGate(db, '', 'Android Chrome 130', '', false);
    expect(g).toEqual({ pass: true, state: 'legacy', nameOk: true, pwaOk: true });
    expect(calls.length).toBe(0);
  });
  it('perangkat BARU: nama sah + PWA terpasang => ok (INSERT dipanggil)', async () => {
    const { db, calls } = makeDb(null);
    const g = await resolveGate(db, 'dev-1', 'HP Ustaz Ahmad', 'HP Ustaz Ahmad', true);
    expect(g.pass).toBe(true);
    expect(g.state).toBe('ok');
    expect(calls.some((q) => q.startsWith('INSERT INTO device_gate'))).toBe(true);
  });
  it('perangkat BARU tanpa nama => pending (galeri kabur + timer)', async () => {
    const { db } = makeDb(null);
    const g = await resolveGate(db, 'dev-1', 'Android Chrome 130', '', true);
    expect(g.pass).toBe(false);
    expect(g.state).toBe('pending');
    expect(g.nameOk).toBe(false);
    expect(g.pwaOk).toBe(true);
  });
  it('perangkat BARU: nama sah tapi belum terpasang => pending', async () => {
    const { db } = makeDb(null);
    const g = await resolveGate(db, 'dev-1', 'HP Bukhari', 'HP Bukhari', false);
    expect(g.pass).toBe(false);
    expect(g.pwaOk).toBe(false);
  });
  it('baris LEGACY (pengecualian #4) => selalu lolos, tanpa UPDATE', async () => {
    const { db, calls } = makeDb({ state: 'legacy', name_ok: 1, pwa_ok: 1 });
    const g = await resolveGate(db, 'dev-lama', 'x', '', false);
    expect(g).toEqual({ pass: true, state: 'legacy', nameOk: true, pwaOk: true });
    expect(calls.some((q) => q.startsWith('UPDATE'))).toBe(false);
  });
  it('pending + lapor nama sah & terpasang => naik ke ok (UPDATE dipanggil)', async () => {
    const { db, calls } = makeDb({ state: 'pending', name_ok: 0, pwa_ok: 0 });
    const g = await resolveGate(db, 'dev-1', 'HP Ustaz Ahmad', 'HP Ustaz Ahmad', true);
    expect(g.pass).toBe(true);
    expect(g.state).toBe('ok');
    expect(calls.some((q) => q.startsWith('UPDATE device_gate'))).toBe(true);
  });
  it('pwa_ok LENGKET: pernah terpasang tetap sah walau dibuka di tab browser', async () => {
    const { db } = makeDb({ state: 'ok', name_ok: 1, pwa_ok: 1 });
    const g = await resolveGate(db, 'dev-1', 'HP Ustaz Ahmad', 'HP Ustaz Ahmad', false);
    expect(g.pass).toBe(true);
    expect(g.pwaOk).toBe(true);
  });
  it('ganti nama jadi TIDAK sah => turun ke pending (UPDATE)', async () => {
    const { db, calls } = makeDb({ state: 'ok', name_ok: 1, pwa_ok: 1 });
    const g = await resolveGate(db, 'dev-1', 'ab', 'ab', true);
    expect(g.pass).toBe(false);
    expect(g.state).toBe('pending');
    expect(g.nameOk).toBe(false);
    expect(calls.some((q) => q.startsWith('UPDATE device_gate'))).toBe(true);
  });
});

describe('R63 sessionGate — status sesi berjalan', () => {
  it('sesi tanpa deviceId => legacy lolos', async () => {
    const { db } = makeDb(null);
    const g = await sessionGate(db, { deviceId: '', gateOk: false, gateDeadline: 123 });
    expect(g.pass).toBe(true);
    expect(g.state).toBe('legacy');
    expect(g.deadline).toBe(0);
  });
  it('baris legacy => lolos penuh walau kolom sesi aneh', async () => {
    const { db } = makeDb({ state: 'legacy', name_ok: 1, pwa_ok: 1 });
    const g = await sessionGate(db, { deviceId: 'd', gateOk: false, gateDeadline: 99 });
    expect(g.pass).toBe(true);
    expect(g.deadline).toBe(0);
  });
  it('sesi terbatas: pass=false + deadline sesi + hint dua langkah', async () => {
    const { db } = makeDb({ state: 'pending', name_ok: 1, pwa_ok: 0 });
    const g = await sessionGate(db, { deviceId: 'd', gateOk: false, gateDeadline: 456 });
    expect(g.pass).toBe(false);
    expect(g.state).toBe('pending');
    expect(g.nameOk).toBe(true);
    expect(g.pwaOk).toBe(false);
    expect(g.deadline).toBe(456);
  });
  it('sesi terbuka (gate_ok=1): deadline tak dilaporkan', async () => {
    const { db } = makeDb({ state: 'ok', name_ok: 1, pwa_ok: 1 });
    const g = await sessionGate(db, { deviceId: 'd', gateOk: true, gateDeadline: 0 });
    expect(g.pass).toBe(true);
    expect(g.deadline).toBe(0);
  });
  it('baris device_gate HILANG (dihapus admin): fail-closed mengikuti sesi', async () => {
    const { db } = makeDb(null);
    const g = await sessionGate(db, { deviceId: 'd', gateOk: false, gateDeadline: 789 });
    expect(g.pass).toBe(false);
    expect(g.state).toBe('pending');
    expect(g.nameOk).toBe(false);
  });
});

describe('R63 assertWriteAllowed — pintu rute tulis', () => {
  it('sesi lolos => tidak melempar', () => {
    expect(() => assertWriteAllowed({ deviceId: 'd', gateOk: true, gateDeadline: 0 })).not.toThrow();
  });
  it('sesi terbatas => HttpError 403 device_gate', () => {
    let err: any = null;
    try { assertWriteAllowed({ deviceId: 'd', gateOk: false, gateDeadline: 1 }); } catch (e) { err = e; }
    expect(err).toBeTruthy();
    expect(err.status).toBe(403);
    expect(err.code).toBe('device_gate');
  });
  it('pesan 403 TIDAK memuat digit (aturan nama tak bocor)', () => {
    try { assertWriteAllowed({ deviceId: 'd', gateOk: false, gateDeadline: 1 }); } catch (e: any) {
      expect(NO_DIGITS(e.message)).toBe(true);
      return;
    }
    expect.unreachable('harusnya melempar');
  });
});

describe('R63 toko klien (devicegate.ts)', () => {
  it('setGate memancarkan & snapshot terbaca; identik = tanpa pancaran ulang', () => {
    clearGate();
    let n = 0;
    const off = subscribeGate(() => { n++; });
    setGate({ pass: false, state: 'pending', nameOk: false, pwaOk: true, deadline: 1000 });
    expect(n).toBe(1);
    expect(getGateSnap()).toEqual({ pass: false, state: 'pending', nameOk: false, pwaOk: true, deadline: 1000 });
    setGate({ pass: false, state: 'pending', nameOk: false, pwaOk: true, deadline: 1000 });
    expect(n).toBe(1); // no-op
    setGate({ pass: true, state: 'ok', nameOk: true, pwaOk: true, deadline: 0 });
    expect(n).toBe(2);
    expect(getGateSnap()?.pass).toBe(true);
    off();
    clearGate();
    expect(getGateSnap()).toBeNull();
  });
  it('setGate(null/undefined) diabaikan (offline tak boleh salah membatasi)', () => {
    clearGate();
    setGate(undefined);
    setGate(null as never);
    expect(getGateSnap()).toBeNull();
  });
  it('hint dua langkah: menyebut aksi (Pengaturan/Pasang) TANPA digit', () => {
    const h = gateHints({ pass: false, state: 'pending', nameOk: false, pwaOk: false, deadline: 1 });
    expect(h.name).toContain('Pengaturan');
    expect(h.install).toContain('Pasang');
    expect(NO_DIGITS(h.name)).toBe(true);
    expect(NO_DIGITS(h.install)).toBe(true);
    const ok = gateHints({ pass: true, state: 'ok', nameOk: true, pwaOk: true, deadline: 0 });
    expect(ok.name).toContain('sudah sesuai');
    expect(ok.install).toContain('sudah terpasang');
  });
});
