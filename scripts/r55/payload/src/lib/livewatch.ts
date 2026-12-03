// R55: live view — sisi laptop (Ruang Kendali, pengendali). WebRTC P2P offerer
// + fallback snapshot. Dipakai ControlRoomScreen:
//   1. hello(pc) lalu polling bus /api/live/signal tiap detik (sekalian detak
//      jantung laptop — HP membaca pc_alive dari sini; tulis maks 1x per 4 dtk).
//   2. HP terlihat (hp_alive) → buat offer (recvonly, ICE non-trickle maks 4
//      dtk) → kirim ke bus → tunggu answer + ICE dari HP → video mengalir
//      LANGSUNG ke laptop (tidak melewati Cloudflare).
//   3. P2P macet 8 dtk / gagal → fallback "CCTV jadul": kirim hint laju
//      {ms:1200} lalu poll GET /api/live/snapshot — HP mendorong JPEG kecil.
//      Saat fallback, coba P2P lagi tiap 30 dtk (jaringan bisa pulih).
//   4. Sinyal 'bye' dari HP / hp_alive hilang → kembali menunggu; begitu HP
//      masuk lagi, offer baru dikirim otomatis.
//   5. stop(sendBye=true) saat layar ditutup → api.liveBye() → HP berhenti
//      siar dengan bersih (R54: toast "Laptop menutup sesi live").
// Semua fetch lewat lib/api (cookie sesi + Origin sama). HP versi lama (v2.51)
// tidak pernah hello(hp) → hp_alive tetap false → laptop jujur menunggu;
// tombol JEPRET tetap jalan lewat jalur remote-shutter lama.

import { api, ApiError } from './api';

export type WatchState = 'idle' | 'waiting' | 'connecting' | 'p2p' | 'snapshot';

export interface WatchStatus { state: WatchState; hpAlive: boolean; }

export interface LiveWatchEvents {
  onStatus?: (s: WatchStatus) => void;            // tiap perubahan (pill status)
  onHpSeen?: () => void;                          // sekali: HP pertama kali terlihat
  onP2pConnected?: () => void;                    // sekali per koneksi: video mengalir
  onFallback?: () => void;                        // sekali per episode: beralih ke snapshot
  onSnapshot?: (data: string, ts: number) => void;// frame CCTV baru (mode fallback)
  onVideo?: (stream: MediaStream | null) => void; // pasang / lepas video P2P
  onBye?: () => void;                             // HP menutup siaran
  onAuthError?: () => void;                       // 401 — sesi berakhir
}

// ---- Konstanta protokol (harus cocok dgn worker/src/live.ts R53 & livecast.ts R54) ----
const POLL_MS = 1000;         // laju poll bus sinyal (= detak jantung)
const ICE_WAIT_MS = 4000;     // tunggu ICE gathering (non-trickle)
const P2P_GRACE_MS = 8000;    // menyerah ke fallback bila offer tak tersambung
const RETRY_MS = 30_000;      // coba P2P lagi tiap 30 dtk saat mode snapshot
export const RATE_MS = 1200;  // laju poll snapshot fallback (hint laju ke HP)

/** Label status utk pill Ruang Kendali (murni — diuji unit). */
export function watchLabel(s: WatchStatus): string {
  if (s.state === 'p2p') return 'SIAR P2P';
  if (s.state === 'snapshot') return 'SIAR SNAPSHOT';
  if (!s.hpAlive) return 'MENUNGGU HP';
  if (s.state === 'connecting') return 'MENYAMBUNG';
  return 'SIAP';
}

/** Beralih ke fallback bila offer macet > 8 dtk? (murni — diuji unit) */
export function shouldFallbackP2p(state: WatchState, offerAt: number, now: number): boolean {
  return state === 'connecting' && offerAt > 0 && now - offerAt > P2P_GRACE_MS;
}

/** Coba P2P lagi dari mode snapshot? (murni — diuji unit) */
export function shouldRetryP2p(state: WatchState, hpAlive: boolean, lastTryAt: number, now: number): boolean {
  return state === 'snapshot' && hpAlive && now - lastTryAt > RETRY_MS;
}

/** Bentuk isi perintah jepret: trim + kosong → null + potong sesuai batas worker. (murni — diuji unit) */
export function formBody(childName: string, childClass: string, activity: string): { childName: string | null; childClass: string | null; activity: string | null } {
  const t = (v: string, max: number): string | null => {
    const s = (v ?? '').trim().slice(0, max);
    return s.length ? s : null;
  };
  return { childName: t(childName, 120), childClass: t(childClass, 60), activity: t(activity, 160) };
}

export interface ShotRec { id: string; at: number; data: string; status: 'wait' | 'done' | 'none'; }

/** Tambah entri jepretan baru di depan (maks cap; id sama tak dobel). (murni — diuji unit) */
export function pushShot(list: ShotRec[], id: string, at: number, cap = 12): ShotRec[] {
  return [{ id, at, data: '', status: 'wait' as const }, ...list.filter((s) => s.id !== id)].slice(0, cap);
}

/** Pratinjau datang → tandai selesai (id tak dikenal / data kosong tak tersentuh). (murni — diuji unit) */
export function resolveShot(list: ShotRec[], id: string, data: string): ShotRec[] {
  if (!data || !list.some((s) => s.id === id)) return list;
  return list.map((s) => (s.id === id ? { ...s, data, status: 'done' as const } : s));
}

/** Tenggat habis tanpa pratinjau → tandai kosong (yang sudah selesai tak tersentuh). (murni — diuji unit) */
export function timeoutShot(list: ShotRec[], id: string): ShotRec[] {
  if (!list.some((s) => s.id === id && s.status === 'wait')) return list;
  return list.map((s) => (s.id === id && s.status === 'wait' ? { ...s, status: 'none' as const } : s));
}

/** Autofill kelas dari daftar anak (cocok nama persis, huruf besar/kecil diabaikan). (murni — diuji unit) */
export function childClassFor(children: { name: string; className: string }[], name: string): string {
  const n = (name ?? '').trim().toLowerCase();
  if (!n) return '';
  return children.find((c) => (c.name ?? '').trim().toLowerCase() === n)?.className ?? '';
}

const sleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

export class LiveWatch {
  private ev: LiveWatchEvents;
  private active = false;
  private pollTimer = 0;
  private snapTimer = 0;
  private pc: RTCPeerConnection | null = null;
  private gen = 0;          // anti-balapan: offer baru membatalkan offer lama
  private offerAt = 0;      // offer terkirim (utk deteksi macet)
  private lastTryAt = 0;    // percobaan P2P terakhir (utk retry 30 dtk)
  private lastSnapTs = 0;
  private status: WatchStatus = { state: 'idle', hpAlive: false };
  private hpSeenFired = false;
  private p2pFired = false;
  private fbFired = false;

  constructor(ev: LiveWatchEvents = {}) { this.ev = ev; }

  // ---- siklus hidup ----

  async start(): Promise<void> {
    if (this.active) return;
    this.active = true;
    this.setStatus({ state: 'waiting' });
    try {
      const r = await api.liveHello('pc');
      if (!this.active) return;
      this.setStatus({ hpAlive: !!r.hp_alive });
      if (r.hp_alive) { this.fireHpSeen(); void this.maybeOffer(); }
    } catch (e) { this.handleErr(e); }
    this.pollTimer = window.setInterval(() => void this.poll(), POLL_MS);
    void this.poll();
  }

  /** Berhenti sepenuhnya. sendBye=true → bersihkan sesi di server (HP berhenti siar). */
  stop(sendBye: boolean): void {
    if (!this.active && !this.pc && !this.pollTimer) return;
    this.active = false;
    this.gen += 1;
    window.clearInterval(this.pollTimer); this.pollTimer = 0;
    window.clearInterval(this.snapTimer); this.snapTimer = 0;
    this.closePc();
    this.ev.onVideo?.(null);
    this.setStatus({ state: 'idle', hpAlive: false });
    this.hpSeenFired = false; this.p2pFired = false; this.fbFired = false;
    this.offerAt = 0; this.lastTryAt = 0; this.lastSnapTs = 0;
    if (sendBye) { try { void api.liveBye().catch(() => {}); } catch { /* best effort */ } }
  }

  // ---- poll bus sinyal (juga detak jantung laptop) ----

  private async poll(): Promise<void> {
    if (!this.active) return;
    try {
      const r = await api.livePoll('pc');
      if (!this.active) return;
      for (const m of r.messages) this.dispatch(m.kind, m.payload);
      if (!this.status.hpAlive && r.hp_alive) { this.fireHpSeen(); void this.maybeOffer(); }
      else if (this.status.hpAlive && !r.hp_alive) this.teardown('waiting'); // HP keluar / offline
      this.setStatus({ hpAlive: !!r.hp_alive });
      const now = Date.now();
      if (shouldRetryP2p(this.status.state, !!r.hp_alive, this.lastTryAt, now)) void this.maybeOffer();
      else if (shouldFallbackP2p(this.status.state, this.offerAt, now)) this.enterFallback();
    } catch (e) { this.handleErr(e); }
  }

  private dispatch(kind: string, payload: string): void {
    if (kind === 'answer') void this.onAnswer(payload);
    else if (kind === 'ice') void this.onIce(payload);
    else if (kind === 'bye') { this.teardown('waiting'); this.ev.onBye?.(); }
  }

  // ---- WebRTC: buat offer (pengendali = pengundang) ----

  private async maybeOffer(): Promise<void> {
    if (!this.active || !this.status.hpAlive) return;
    if (this.status.state === 'connecting' || this.status.state === 'p2p') return;
    const gen = ++this.gen;
    this.closePc();
    this.ev.onVideo?.(null);
    this.lastTryAt = Date.now();
    const pc = new RTCPeerConnection({
      iceServers: [{ urls: ['stun:stun.l.google.com:19302', 'stun.cloudflare.com:3478'] }],
    });
    this.pc = pc;
    pc.addTransceiver('video', { direction: 'recvonly' }); // HP mengirim video saja (R54)
    pc.ontrack = (e) => { if (this.pc === pc) this.ev.onVideo?.(e.streams[0] ?? null); };
    pc.onconnectionstatechange = () => {
      if (this.pc !== pc) return;
      if (pc.connectionState === 'connected') {
        window.clearInterval(this.snapTimer); this.snapTimer = 0;
        this.setStatus({ state: 'p2p' });
        if (!this.p2pFired) { this.p2pFired = true; this.ev.onP2pConnected?.(); }
      } else if (pc.connectionState === 'failed') {
        this.closePc();
        this.ev.onVideo?.(null);
        if (this.active) this.enterFallback();
      }
    };
    try {
      const offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      await Promise.race([
        new Promise<void>((res) => {
          if (pc.iceGatheringState === 'complete') { res(); return; }
          pc.onicegatheringstatechange = () => { if (pc.iceGatheringState === 'complete') res(); };
        }),
        sleep(ICE_WAIT_MS),
      ]);
      if (this.gen !== gen || !this.active) { if (this.pc === pc) this.closePc(); return; }
      if (pc.localDescription) await api.liveSignal('pc', 'offer', JSON.stringify({ type: 'offer', sdp: pc.localDescription.sdp }));
      if (this.gen !== gen || !this.active) return;
      this.offerAt = Date.now();
      this.setStatus({ state: 'connecting' });
    } catch {
      if (this.pc === pc) { this.closePc(); if (this.active) this.enterFallback(); }
    }
  }

  private async onAnswer(payload: string): Promise<void> {
    const pc = this.pc;
    if (!pc) return;
    let desc: RTCSessionDescriptionInit;
    try { desc = JSON.parse(payload); } catch { return; }
    if (!desc || desc.type !== 'answer' || typeof desc.sdp !== 'string') return;
    try { if (pc.signalingState === 'have-local-offer') await pc.setRemoteDescription(desc); }
    catch { /* answer basi — percobaan P2P berikutnya */ }
  }

  private async onIce(payload: string): Promise<void> {
    const pc = this.pc;
    if (!pc) return;
    let list: unknown;
    try { list = JSON.parse(payload); } catch { return; }
    if (!Array.isArray(list)) return;
    for (const c of list) {
      if (c && typeof c === 'object' && 'candidate' in c) {
        try { await pc.addIceCandidate(c as RTCIceCandidateInit); } catch { /* kandidat basi */ }
      }
    }
  }

  // ---- fallback snapshot "CCTV jadul" (bila P2P tak jadian) ----

  private enterFallback(): void {
    if (!this.active || this.status.state === 'snapshot' || this.status.state === 'p2p') return;
    this.setStatus({ state: 'snapshot' });
    if (!this.fbFired) { this.fbFired = true; this.ev.onFallback?.(); }
    // Hint laju ke HP (HP baru mematuhi; HP lama mengabaikan — tak masalah).
    void api.liveSignal('pc', 'rate', JSON.stringify({ ms: RATE_MS })).catch(() => {});
    window.clearInterval(this.snapTimer);
    this.snapTimer = window.setInterval(() => void this.pollSnap(), RATE_MS);
    void this.pollSnap();
  }

  private async pollSnap(): Promise<void> {
    if (!this.active || this.status.state !== 'snapshot') return;
    try {
      const r = await api.liveSnapshotGet();
      if (!this.active || this.status.state !== 'snapshot') return;
      if (r.ts > this.lastSnapTs && r.data) {
        this.lastSnapTs = r.ts;
        this.ev.onSnapshot?.(r.data, r.ts);
      }
    } catch (e) { this.handleErr(e); }
  }

  // ---- util ----

  /** Turun dari P2P kembali ke menunggu (bye / HP hilang) tanpa membunuh sesi laptop. */
  private teardown(next: WatchState): void {
    this.gen += 1;
    window.clearInterval(this.snapTimer); this.snapTimer = 0;
    const hadPc = !!this.pc;
    this.closePc();
    if (hadPc) this.ev.onVideo?.(null);
    this.offerAt = 0;
    this.p2pFired = false;
    this.setStatus({ state: next });
  }

  private closePc(): void {
    try { this.pc?.close(); } catch { /* sudah tutup */ }
    this.pc = null;
  }

  private setStatus(patch: Partial<WatchStatus>): void {
    const next = { ...this.status, ...patch };
    const changed = next.state !== this.status.state || next.hpAlive !== this.status.hpAlive;
    this.status = next;
    if (changed) this.ev.onStatus?.(next);
  }

  private fireHpSeen(): void {
    if (this.hpSeenFired) return;
    this.hpSeenFired = true;
    this.fbFired = false; // episode baru (HP masuk lagi) boleh toast fallback lagi
    this.ev.onHpSeen?.();
  }

  private handleErr(e: unknown): void {
    if (e instanceof ApiError && e.status === 401) { this.stop(false); this.ev.onAuthError?.(); }
    // galat lain (offline sesaat) dibiarkan — tick berikutnya mencoba lagi.
  }
}
