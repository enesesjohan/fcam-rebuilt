// R54: live view — sisi HP (penyiara). WebRTC P2P answerer + fallback snapshot.
// Dipakai CameraScreen saat Mode Remote aktif:
//   1. hello(hp) lalu polling bus /api/live/signal tiap detik (sekalian detak
//      jantung — server menulis hp_seen maks 1x per 4 detik).
//   2. Terima offer dari laptop → jawab answer (+ ICE, non-trickle: tunggu
//      gathering selesai maks 4 dtk) → video kamera (TRACK KLON, viewfinder
//      lokal & hasil foto TIDAK terpengaruh) mengalir LANGSUNG ke laptop.
//   3. P2P gagal / tidak tersambung 8 dtk / hint 'rate' dari laptop → mode
//      fallback "CCTV jadul": dorong JPEG kecil (≤180 KB) ke live_state.snapshot.
//   4. Sinyal 'bye' dari laptop → sesi ditutup. Kualitas adaptif: pantau
//      getStats tiap 3 dtk, bila jaringan buruk turunkan tangga encoding
//      (setParameters — TIDAK applyConstraints, agar kamera asli utuh).
// Semua fetch lewat lib/api (cookie sesi + Origin sama). Wake lock layar
// ditanam selama siar agar HP di tripod tidak mati.

import { api, ApiError } from './api';

export type P2pState = 'idle' | 'connecting' | 'connected' | 'failed';

export interface LiveCastStatus { pcAlive: boolean; p2p: P2pState; fallback: boolean; }

export interface LiveCastEvents {
  onStatus?: (s: LiveCastStatus) => void;  // tiap perubahan (indikator pill)
  onPcSeen?: () => void;                   // sekali: laptop pertama kali terlihat
  onP2pConnected?: () => void;             // sekali per koneksi: video mengalir
  onFallback?: () => void;                 // sekali: beralih ke mode snapshot
  onBye?: () => void;                      // laptop menutup sesi
  onAuthError?: () => void;                // 401 — sesi berakhir
}

/** R76: sumber snapshot alternatif utk jalur native — menghasilkan data URL
 *  JPEG kecil dari pratinjau native (PreviewView). Dipakai bila getVideo()
 *  balik null (APK native: tidak ada MediaStream utk WebRTC maupun kanvas). */
export type SnapshotGrab = () => Promise<string | null>;

// ---- Konstanta protokol (harus cocok dgn worker/src/live.ts R53) ----
const POLL_MS = 1000;          // laju poll bus sinyal (= detak jantung)
const ICE_WAIT_MS = 4000;      // tunggu ICE gathering (non-trickle)
const P2P_GRACE_MS = 8000;     // tunduk fallback bila P2P belum tersambung
const SNAPSHOT_MAX = 180_000;  // batas server data URL snapshot
const SNAPSHOT_W = 480;        // lebar JPEG fallback
const SNAPSHOT_Q = 0.55;       // mutu JPEG fallback
const STATS_MS = 3000;         // laju pantau kualitas

/** Tangga encoding adaptif (setParameters — kamera asli tak tersentuh). */
export const LADDER = [
  { kbps: 500, fps: 15, scale: 2 },  // rung 0: awal (1080p sumber → ~540p siaran)
  { kbps: 300, fps: 10, scale: 3 },  // rung 1: jaringan mulai sesak
  { kbps: 150, fps: 8, scale: 4 },   // rung 2: darurat (sinyal lemah)
] as const;

/** Apakah sampel kualitas layak turun tangga? (murni — diuji unit) */
export function shouldStepDown(s: { bitrateKbps?: number | null; rttMs?: number | null; lossPct?: number | null }): boolean {
  if (s.bitrateKbps != null && s.bitrateKbps < 120) return true;   // bitrate mentok
  if (s.rttMs != null && s.rttMs > 800) return true;               // pulang-pergi payah
  if (s.lossPct != null && s.lossPct > 8) return true;             // >8% paket hilang
  return false;
}

/** Klem interval snapshot dari hint laptop (murni — diuji unit). */
export function clampRateMs(ms: unknown): number {
  const n = typeof ms === 'number' && isFinite(ms) ? ms : 1500;
  return Math.min(10_000, Math.max(300, Math.round(n)));
}

/** Label status siaran utk pill (murni — diuji unit). */
export function castLabel(s: LiveCastStatus): string {
  if (!s.pcAlive) return 'REMOTE AKTIF';
  if (s.p2p === 'connected') return 'REMOTE · SIAR P2P';
  if (s.fallback) return 'REMOTE · SIAR SNAPSHOT';
  return 'REMOTE · MENYAMBUNG';
}

const sleep = (ms: number) => new Promise<void>((r) => setTimeout(r, ms));

export class LiveCast {
  private getVideo: () => HTMLVideoElement | null;
  private ev: LiveCastEvents;
  /** R76: sumber frame native (opsional) — lihat SnapshotGrab. */
  private grab: SnapshotGrab | undefined;
  private active = false;
  private pollTimer = 0;
  private fbTimer = 0;
  private statsTimer = 0;
  private pc: RTCPeerConnection | null = null;
  private sender: RTCRtpSender | null = null;
  private rung = 0;
  private badStreak = 0;
  private prevBytes = -1;
  private rateMs = clampRateMs(undefined);
  private answerAt = 0;
  private status: LiveCastStatus = { pcAlive: false, p2p: 'idle', fallback: false };
  private pcSeenFired = false;
  private fbFired = false;
  private p2pFired = false;
  private wakeLock: any = null;
  private onVis = () => { if (this.active && document.visibilityState === 'visible') void this.acquireWake(); };

  constructor(getVideo: () => HTMLVideoElement | null, ev: LiveCastEvents = {}, grab?: SnapshotGrab) {
    this.getVideo = getVideo;
    this.ev = ev;
    this.grab = grab;
  }

  // ---- siklus hidup ----

  async start(): Promise<void> {
    if (this.active) return;
    this.active = true;
    document.addEventListener('visibilitychange', this.onVis);
    void this.acquireWake();
    try {
      const r = await api.liveHello('hp');
      this.setStatus({ pcAlive: !!r.pc_alive });
      if (r.pc_alive) this.firePcSeen();
    } catch (e) { this.handleErr(e); }
    this.pollTimer = window.setInterval(() => void this.poll(), POLL_MS);
    void this.poll();
  }

  /** Berhenti sepenuhnya. sendBye=true → bersihkan sesi di server (juga sinyal laptop). */
  stop(sendBye: boolean): void {
    if (!this.active && !this.pc && !this.pollTimer) return;
    this.active = false;
    window.clearInterval(this.pollTimer); this.pollTimer = 0;
    this.stopFallback();
    window.clearInterval(this.statsTimer); this.statsTimer = 0;
    this.closePc();
    document.removeEventListener('visibilitychange', this.onVis);
    void this.releaseWake();
    if (sendBye) { try { void api.liveBye(); } catch { /* best effort */ } }
    this.setStatus({ pcAlive: false, p2p: 'idle', fallback: false });
    this.pcSeenFired = false; this.fbFired = false; this.p2pFired = false;
  }

  // ---- poll bus sinyal (juga detak jantung) ----

  private async poll(): Promise<void> {
    if (!this.active) return;
    try {
      const r = await api.livePoll('hp');
      if (!this.active) return;
      for (const m of r.messages) this.dispatch(m.kind, m.payload);
      if (!this.status.pcAlive && r.pc_alive) this.firePcSeen();
      this.setStatus({ pcAlive: !!r.pc_alive });
      // P2P tak kunjung tersambung padahal laptop menunggu → fallback.
      const stuck = this.status.p2p === 'connecting' && this.answerAt > 0
        && Date.now() - this.answerAt > P2P_GRACE_MS;
      if ((stuck || this.status.p2p === 'failed') && this.status.pcAlive) this.startFallback();
    } catch (e) { this.handleErr(e); }
  }

  private dispatch(kind: string, payload: string): void {
    if (kind === 'offer') void this.onOffer(payload);
    else if (kind === 'ice') void this.onIce(payload);
    else if (kind === 'rate') this.onRate(payload);
    else if (kind === 'bye') { this.stop(false); this.ev.onBye?.(); }
  }

  // ---- WebRTC: terima offer, jawab ----

  private async onOffer(payload: string): Promise<void> {
    let desc: RTCSessionDescriptionInit;
    try { desc = JSON.parse(payload); } catch { return; }
    if (!desc || desc.type !== 'offer' || typeof desc.sdp !== 'string') return;
    const v = this.getVideo();
    const srcRaw = v?.srcObject;
    const src = srcRaw instanceof MediaStream ? srcRaw : null;
    const track = src?.getVideoTracks()[0];
    if (!src || !track) return; // kamera mati — laptop akan fallback snapshot sendiri
    this.closePc();
    this.rung = 0; this.badStreak = 0; this.prevBytes = -1;
    const pc = new RTCPeerConnection({
      iceServers: [{ urls: ['stun:stun.l.google.com:19302', 'stun.cloudflare.com:3478'] }],
    });
    this.pc = pc;
    const clone = track.clone(); // viewfinder lokal & foto asli tak terganggu
    clone.onended = () => { if (this.pc === pc) { this.closePc(); this.setStatus({ p2p: 'failed' }); } };
    this.sender = pc.addTrack(clone, src);
    this.applyRung();
    pc.onconnectionstatechange = () => {
      if (this.pc !== pc) return;
      if (pc.connectionState === 'connected') {
        this.stopFallback();
        this.setStatus({ p2p: 'connected' });
        if (!this.p2pFired) { this.p2pFired = true; this.ev.onP2pConnected?.(); }
        window.clearInterval(this.statsTimer);
        this.statsTimer = window.setInterval(() => void this.monitor(), STATS_MS);
      } else if (pc.connectionState === 'failed') {
        this.closePc();
        this.setStatus({ p2p: 'failed' });
        if (this.status.pcAlive) this.startFallback();
      }
    };
    const ice: RTCIceCandidateInit[] = [];
    pc.onicecandidate = (e) => { if (e.candidate) ice.push(e.candidate.toJSON()); };
    try {
      await pc.setRemoteDescription(desc);
      await pc.setLocalDescription(await pc.createAnswer());
      await Promise.race([
        new Promise<void>((res) => {
          if (pc.iceGatheringState === 'complete') { res(); return; }
          pc.onicegatheringstatechange = () => { if (pc.iceGatheringState === 'complete') res(); };
        }),
        sleep(ICE_WAIT_MS),
      ]);
      if (this.pc !== pc) return; // sudah diganti/ditutup saat menunggu
      this.answerAt = Date.now();
      this.setStatus({ p2p: 'connecting' });
      if (pc.localDescription) await api.liveSignal('hp', 'answer', JSON.stringify({ type: 'answer', sdp: pc.localDescription.sdp }));
      if (ice.length) await api.liveSignal('hp', 'ice', JSON.stringify(ice));
    } catch { this.closePc(); this.setStatus({ p2p: 'failed' }); }
  }

  private async onIce(payload: string): Promise<void> {
    if (!this.pc) return;
    let list: unknown;
    try { list = JSON.parse(payload); } catch { return; }
    if (!Array.isArray(list)) return;
    for (const c of list) {
      if (c && typeof c === 'object' && 'candidate' in c) {
        try { await this.pc.addIceCandidate(c as RTCIceCandidateInit); } catch { /* kandidat basi */ }
      }
    }
  }

  private onRate(payload: string): void {
    let ms: unknown = undefined;
    try { ms = (JSON.parse(payload) as { ms?: unknown })?.ms; } catch { /* pakai default */ }
    this.rateMs = clampRateMs(ms);
    if (this.status.p2p !== 'connected' && this.status.pcAlive) this.startFallback();
  }

  // ---- fallback snapshot "CCTV jadul" ----

  private startFallback(): void {
    if (!this.active || this.status.fallback) return;
    this.setStatus({ fallback: true });
    if (!this.fbFired) { this.fbFired = true; this.ev.onFallback?.(); }
    window.clearInterval(this.fbTimer);
    this.fbTimer = window.setInterval(() => void this.pushSnapshot(), this.rateMs);
    void this.pushSnapshot();
  }

  private stopFallback(): void {
    window.clearInterval(this.fbTimer); this.fbTimer = 0;
    if (this.status.fallback) this.setStatus({ fallback: false });
  }

  private async pushSnapshot(): Promise<void> {
    if (!this.active || document.hidden || this.status.p2p === 'connected') return;
    // R76: utama = kanvas dari <video>; bila tak ada (jalur native) pakai grab.
    let data: string | null = snapshotJpeg(this.getVideo(), SNAPSHOT_W, SNAPSHOT_Q);
    if (!data && this.grab) {
      try { data = await this.grab(); } catch { data = null; }
    }
    if (!data || data.length > SNAPSHOT_MAX) return;
    try { await api.liveSnapshot(data); } catch { /* offline sesaat — coba tick berikut */ }
  }

  // ---- kualitas adaptif (turun tangga bila jaringan buruk) ----

  private applyRung(): void {
    const sender = this.sender;
    if (!sender) return;
    try {
      const p = sender.getParameters();
      if (!p.encodings || p.encodings.length === 0) p.encodings = [{}];
      const r = LADDER[this.rung];
      p.encodings[0].maxBitrate = r.kbps * 1000;
      p.encodings[0].maxFramerate = r.fps;
      p.encodings[0].scaleResolutionDownBy = r.scale;
      void sender.setParameters(p).catch(() => { /* encoder bebas mengabaikan */ });
    } catch { /* browser tanpa setParameters penuh */ }
  }

  private async monitor(): Promise<void> {
    const pc = this.pc;
    if (!pc || pc.connectionState !== 'connected' || !this.active) return;
    let bitrateKbps: number | null = null;
    let rttMs: number | null = null;
    let lossPct: number | null = null;
    try {
      const stats = await pc.getStats();
      stats.forEach((r: any) => {
        if (r.type === 'outbound-rtp' && r.kind === 'video' && typeof r.bytesSent === 'number') {
          if (this.prevBytes >= 0 && r.bytesSent > this.prevBytes) {
            bitrateKbps = ((r.bytesSent - this.prevBytes) * 8) / (STATS_MS * 1000);
          }
          this.prevBytes = r.bytesSent;
        } else if (r.type === 'remote-inbound-rtp' && r.kind === 'video') {
          if (typeof r.roundTripTime === 'number') rttMs = r.roundTripTime * 1000;
          if (typeof r.fractionLost === 'number') lossPct = r.fractionLost * 100;
        }
      });
    } catch { return; }
    if (!shouldStepDown({ bitrateKbps, rttMs, lossPct })) { this.badStreak = 0; return; }
    this.badStreak += 1; // dua sampel buruk berturut → benar-benar turun
    if (this.badStreak < 2) return;
    this.badStreak = 0;
    if (this.rung < LADDER.length - 1) { this.rung += 1; this.applyRung(); }
  }

  // ---- util ----

  private closePc(): void {
    window.clearInterval(this.statsTimer); this.statsTimer = 0;
    try { this.pc?.close(); } catch { /* sudah tutup */ }
    this.pc = null; this.sender = null;
  }

  private setStatus(patch: Partial<LiveCastStatus>): void {
    const next = { ...this.status, ...patch };
    const changed = next.pcAlive !== this.status.pcAlive || next.p2p !== this.status.p2p || next.fallback !== this.status.fallback;
    this.status = next;
    if (changed) this.ev.onStatus?.(next);
  }

  private firePcSeen(): void {
    if (this.pcSeenFired) return;
    this.pcSeenFired = true;
    this.ev.onPcSeen?.();
  }

  private handleErr(e: unknown): void {
    if (e instanceof ApiError && e.status === 401) { this.stop(false); this.ev.onAuthError?.(); }
    // galat lain (offline sesaat) dibiarkan — tick berikutnya mencoba lagi.
  }

  private async acquireWake(): Promise<void> {
    try { this.wakeLock = await (navigator as any).wakeLock?.request('screen'); } catch { /* tak didukung */ }
  }

  private async releaseWake(): Promise<void> {
    try { await this.wakeLock?.release?.(); } catch { /* abaikan */ }
    this.wakeLock = null;
  }
}

/** Ambil frame video jadi data URL JPEG kecil (fallback snapshot / basis util). */
export function snapshotJpeg(video: HTMLVideoElement | null, maxW: number, quality: number): string | null {
  if (!video || !video.videoWidth || !video.videoHeight) return null;
  const w = Math.min(maxW, video.videoWidth);
  const h = Math.round(w * (video.videoHeight / video.videoWidth));
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  const ctx = c.getContext('2d');
  if (!ctx) return null;
  ctx.drawImage(video, 0, 0, w, h);
  try { return c.toDataURL('image/jpeg', quality); } catch { return null; }
}
