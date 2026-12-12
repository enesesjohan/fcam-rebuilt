// R55: Ruang Kendali — layar laptop (pengendali) untuk live view + jepret remote.
// Entri: sidebar PC (item "Ruang Kendali", ikon CCTV). Alur:
//   1. Tile CCTV: video P2P langsung (WebRTC) atau snapshot berkala (fallback)
//      dari HP dalam mode Remote — plus indikator status yang jujur.
//   2. Form opsional (nama anak / kelas / kegiatan) dengan saran dari daftar
//      anak & kegiatan workspace; kelas terisi otomatis saat nama dipilih.
//   3. Tombol JEPRET besar → perintah + form dikirim → HP memotret → pratinjau
//      kecil (precap) muncul di strip bawah (maks 12 terbaru).
//   4. Menutup layar = menutup sesi live (HP berhenti siar dengan bersih).
// HP versi lama (tanpa R54): tile jujur menunggu, tombol JEPRET tetap jalan
// lewat jalur remote-shutter lama (pratinjau tak tersedia — ditandai "—").
import { useEffect, useRef, useState } from 'react';
import { Cctv, Eraser } from 'lucide-react';
import { api } from '../lib/api';
import { toast } from '../lib/toast';
import type { Account } from '../lib/types';
import {
  LiveWatch, watchLabel, formBody, pushShot, resolveShot, timeoutShot, childClassFor,
  type WatchStatus, type ShotRec,
} from '../lib/livewatch';

const PRECAP_POLL_MS = 1000;    // laju tunggu pratinjau jepretan
const PRECAP_TIMEOUT_MS = 20_000; // HP lama / sibuk — berhenti menunggu pratinjau
const SHOT_CAP = 12;            // strip pratinjau: 12 terbaru

export function ControlRoomScreen({ account, back }: { account: Account; back: () => void }) {
  const [st, setSt] = useState<WatchStatus>({ state: 'idle', hpAlive: false });
  const [stream, setStream] = useState<MediaStream | null>(null);
  const [snap, setSnap] = useState<{ data: string; ts: number } | null>(null);
  const videoRef = useRef<HTMLVideoElement | null>(null);

  const [childName, setChildName] = useState('');
  const [childClass, setChildClass] = useState('');
  const [activity, setActivity] = useState('');
  const [children, setChildren] = useState<{ id: string; name: string; className: string }[]>([]);
  const [acts, setActs] = useState<{ id: string; name: string }[]>([]);
  const [shots, setShots] = useState<ShotRec[]>([]);
  const [firing, setFiring] = useState(false);

  // Sesi live: hidup selama layar terbuka; tertutup → bye (HP berhenti siar).
  useEffect(() => {
    const w = new LiveWatch({
      onStatus: setSt,
      onHpSeen: () => toast('HP masuk mode siar.', 'ok', 2400),
      onP2pConnected: () => toast('Siaran P2P tersambung — video mengalir langsung.', 'ok', 2400),
      onFallback: () => toast('P2P tidak lancar — mode snapshot (CCTV) aktif.', 'info', 3200),
      onSnapshot: (data, ts) => setSnap({ data, ts }),
      onVideo: (s) => setStream(s),
      onBye: () => toast('HP menutup siaran.', 'info', 2600),
      onAuthError: () => toast('Sesi berakhir — silakan masuk ulang.', 'err', 5000),
    });
    void w.start();
    return () => w.stop(true);
  }, []);

  // Saran form: daftar anak + kegiatan workspace ini.
  useEffect(() => {
    api.children().then((r) => setChildren(r.children)).catch(() => { /* saran opsional */ });
    api.activities().then((r) => setActs(r.activities)).catch(() => { /* saran opsional */ });
  }, []);

  // Video P2P: pasang stream ke elemen (ulang saat state berubah kembali ke p2p).
  useEffect(() => {
    const v = videoRef.current;
    if (v && st.state === 'p2p') {
      v.srcObject = stream;
      if (stream) void v.play().catch(() => { /* autoplay diblokir sesaat — muted, biasanya jalan */ });
    }
  }, [stream, st.state]);

  /** Pilih nama anak (dari ketik / saran) → isi kelas otomatis bila masih kosong. */
  function pickName(name: string) {
    setChildName(name);
    const k = childClassFor(children, name);
    if (k && !childClass.trim()) setChildClass(k);
  }

  /** Tombol JEPRET: kirim perintah (+form) → tunggu pratinjau dari HP maks 20 dtk. */
  async function jepret() {
    if (firing) return;
    setFiring(true);
    const b = formBody(childName, childClass, activity);
    try {
      const r = await api.shutter(b);
      const id = r.id;
      setShots((list) => pushShot(list, id, Date.now(), SHOT_CAP));
      const t0 = Date.now();
      const timer = window.setInterval(() => {
        if (Date.now() - t0 > PRECAP_TIMEOUT_MS) {
          window.clearInterval(timer);
          setShots((list) => timeoutShot(list, id));
          setFiring(false);
          return;
        }
        api.shutterPrecapGet(id).then((p) => {
          if (!p.precap) return;
          window.clearInterval(timer);
          setShots((list) => resolveShot(list, id, p.precap));
          setFiring(false);
        }).catch(() => { /* gangguan sesaat — tick berikutnya */ });
      }, PRECAP_POLL_MS);
    } catch (e: any) {
      setFiring(false);
      toast(e?.message ?? 'Gagal mengirim perintah jepret.', 'err');
    }
  }

  const hasView = (st.state === 'p2p' && !!stream) || (st.state === 'snapshot' && !!snap);
  const kelasSaran = [...new Set(children.map((c) => c.className).filter((k) => !!k))];

  return (
    <div className="rk">
      <div className="rk-top">
        <div>
          <h2 className="rk-title"><Cctv size={20} /> Ruang Kendali</h2>
          <span className="hint">
            Workspace {account.code.slice(0, 4)}-{account.code.slice(4)} — kendalikan HP yang sedang dalam mode Remote.
          </span>
        </div>
        <span className="remotepill rk-pill" role="status"><span className="livedot" />{watchLabel(st)}</span>
      </div>

      <div className="rk-grid">
        <section className="rk-view panel">
          {st.state === 'p2p' && stream ? (
            <video ref={videoRef} autoPlay muted playsInline />
          ) : st.state === 'snapshot' && snap ? (
            <img src={snap.data} alt="Bidangan HP (snapshot berkala)" />
          ) : (
            <div className="rk-noview">
              {st.state === 'connecting' || st.state === 'snapshot' ? <span className="rk-spin" /> : <Cctv size={44} strokeWidth={1.4} />}
              <p className="rk-nv-t">{st.hpAlive ? 'Menyambungkan siaran…' : 'Menunggu HP masuk mode Remote…'}</p>
              <p className="hint rk-nv-hint">
                Di HP: buka layar <b>Kamera</b> → aktifkan ikon Radio (Mode Remote) → pill berubah jadi
                REMOTE AKTIF. Layar HP akan tetap menyala dan bidangannya tersiar ke sini.
              </p>
            </div>
          )}
          {hasView && <span className="rk-badge"><span className="livedot" />{watchLabel(st)}</span>}
        </section>

        <aside className="rk-side">
          <div className="panel">
            <div className="fs-section">Data jepretan (opsional)</div>
            <div className="field">
              <label htmlFor="rk-nama">Nama anak</label>
              <input id="rk-nama" className="input" list="rk-anak" value={childName}
                onChange={(e) => pickName(e.target.value)} placeholder="mis. Aisyah" autoComplete="off" />
              <datalist id="rk-anak">
                {children.map((c) => <option key={c.id} value={c.name}>{c.className}</option>)}
              </datalist>
            </div>
            <div className="field">
              <label htmlFor="rk-kelas">Kelas</label>
              <input id="rk-kelas" className="input" list="rk-kelas-l" value={childClass}
                onChange={(e) => setChildClass(e.target.value)} placeholder="mis. A1" autoComplete="off" />
              <datalist id="rk-kelas-l">
                {kelasSaran.map((k) => <option key={k} value={k} />)}
              </datalist>
            </div>
            <div className="field">
              <label htmlFor="rk-keg">Kegiatan</label>
              <input id="rk-keg" className="input" list="rk-keg-l" value={activity}
                onChange={(e) => setActivity(e.target.value)} placeholder="mis. Bermain balon" autoComplete="off" />
              <datalist id="rk-keg-l">
                {acts.map((a) => <option key={a.id} value={a.name} />)}
              </datalist>
            </div>
            <button className="btn sm" onClick={() => { setChildName(''); setChildClass(''); setActivity(''); }}>
              <Eraser size={15} /> Bersihkan form
            </button>
          </div>

          <button className="btn primary rk-jepret" onClick={() => void jepret()} disabled={firing}>
            {firing ? 'MENUNGGU HASIL…' : 'JEPRET'}
          </button>
          <p className="hint rk-jepret-hint">
            Perintah masuk ke HP dalam mode Remote; foto otomatis tersimpan di HP lalu terunggah ke
            cloud (muncul di Galeri). Pratinjau kecil muncul di bawah begitu HP memotret.
          </p>

          <div className="panel rk-shots">
            <div className="fs-section">Hasil jepretan (terbaru)</div>
            {shots.length === 0 ? (
              <p className="hint">Belum ada jepretan dari Ruang Kendali.</p>
            ) : (
              <div className="rk-strip">
                {shots.map((s) => (
                  <div key={s.id} className={`rk-shot ${s.status}`} title={s.status === 'done' ? 'Pratinjau jepretan' : s.status === 'wait' ? 'Menunggu pratinjau…' : 'Tanpa pratinjau — cek Galeri'}>
                    {s.status === 'done' ? <img src={s.data} alt="Pratinjau jepretan" /> :
                     s.status === 'wait' ? <span className="rk-spin" /> : <span className="rk-shot-none">—</span>}
                  </div>
                ))}
              </div>
            )}
            <p className="hint">"—" = tanpa pratinjau (HP versi lama / sibuk memotret) — foto tetap tersimpan di HP.</p>
          </div>
        </aside>
      </div>
    </div>
  );
}
