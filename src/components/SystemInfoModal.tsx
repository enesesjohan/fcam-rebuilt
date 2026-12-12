import { useEffect, useState } from 'react';
import { Copy, X } from 'lucide-react';
import { API_LEVEL_TEXT, collectSysInfo, type SysInfo } from '../lib/deviceinfo';
// R40: estimasi kompresi video (profil per perangkat + batas admin workspace)
import { effectiveVideoProfile, getWorkspaceCompression, getWorkspaceVideoProfile, videoMbPerMin, videoMaxRecMs, videoProfileLabel, videoSpec } from '../lib/compression';
import { toast } from '../lib/toast';

const CMP: [string, string, string][] = [
  ['Pratinjau kamera langsung', 'Bisa', 'Bisa'],
  ['Ganti kamera depan/belakang', 'Bisa', 'Bisa'],
  ['Minta resolusi tinggi', 'Bergantung perangkat & browser', 'Kontrol lebih rinci'],
  ['Foto resolusi tinggi', 'Bisa (ImageCapture)', 'Bisa'],
  ['Lampu (torch)', 'Perangkat yang mendukung', 'Kontrol lebih lengkap'],
  ['Zoom', 'Bila API mendukung', 'Langsung'],
  ['Autofokus', 'Ditangani sistem', 'Bisa dikontrol mendalam'],
  ['ISO & kecepatan rana manual', 'Tidak tersedia', 'Kamera yang mendukung'],
  ['White balance & fokus manual', 'Sangat terbatas', 'Bila didukung'],
  ['RAW/DNG', 'Tidak dapat diandalkan', 'Perangkat yang mendukung'],
  ['HDR / mode khusus vendor', 'Tidak dijamin', 'Bergantung vendor'],
];

export function SystemInfoModal({ onClose }: { onClose: () => void }) {
  const [sys, setSys] = useState<SysInfo | null>(null);
  const [busy, setBusy] = useState(true);
  const [err, setErr] = useState('');

  useEffect(() => {
    let ok = true;
    collectSysInfo()
      .then((s) => { if (ok) setSys(s); })
      .catch(() => { if (ok) setErr('Tidak dapat mengumpulkan informasi perangkat.'); })
      .finally(() => { if (ok) setBusy(false); });
    return () => { ok = false; };
  }, []);

  async function copyReport() {
    if (!sys) return;
    const lines = [
      'FOCAS — Informasi Perangkat',
      `Platform: ${sys.osVersion || sys.platform}`,
      `Peramban: ${sys.browser}`,
      `Merek & model: ${sys.model}`,
      `Arsitektur CPU: ${sys.architecture}`,
      'Chipset: (tidak dapat dibaca dari browser)',
      `Inti CPU (logis): ${sys.cpuCores ?? 'tidak diketahui'}`,
      `RAM fisik: ${sys.ramGB ? `±${sys.ramGB} GB (perkiraan browser)` : 'tidak dibocorkan browser'}`,
      `Layar: ${sys.screenLogical} logis · ${sys.screenPhysical} fisik · ${sys.dpr}×`,
      `Kedalaman kemampuan: ${API_LEVEL_TEXT[sys.apiLevel]}`,
      ...sys.cameras.map((c) => `Kamera ${c.label}${c.error ? ` — ${c.error}` : `: ${c.resolution} · lampu ${c.torch ? 'ya' : 'tidak'} · zoom ${c.zoom} · fokus ${c.focus} · ${c.fps}`}`),
    ];
    try {
      await navigator.clipboard.writeText(lines.join('\n'));
      toast('Laporan informasi perangkat tersalin', 'ok');
    } catch { toast('Gagal menyalin — salin manual dari panel ini', 'err'); }
  }

  return (
    <div className="modal" onClick={onClose}>
      <div className="sheet sysinfo" onClick={(e) => e.stopPropagation()}>
        <div className="row" style={{ alignItems: 'center' }}>
          <b style={{ flex: 1 }}>Informasi sistem</b>
          <button className="icon-btn" onClick={onClose} aria-label="Tutup"><X size={20} /></button>
        </div>
        <p className="hint">Uji kamera membuka kamera sebentar (izin mungkin diminta). Hanya data nyata — chipset &amp; RAM pasti memang tidak dibocorkan browser mana pun (demi keamanan); aplikasi tidak mengarang data.</p>
        {busy && <p className="empty">Mengumpulkan…</p>}
        {err && <p className="err-text">{err}</p>}
        {sys && (<>
          <div className="kv"><span>Platform</span><b>{sys.osVersion || sys.platform}</b></div>
          <div className="kv"><span>Peramban</span><b>{sys.browser}</b></div>
          <div className="kv"><span>Merek &amp; model</span><b>{sys.model}</b></div>
          <div className="kv"><span>Arsitektur CPU</span><b>{sys.architecture}</b></div>
          <div className="kv"><span>Chipset</span><b>tidak dapat dibaca dari browser</b></div>
          <div className="kv"><span>Inti CPU (logis)</span><b>{sys.cpuCores ?? 'tidak diketahui'}</b></div>
          <div className="kv"><span>RAM fisik</span><b>{sys.ramGB ? `±${sys.ramGB} GB (perkiraan, dibulatkan browser)` : 'tidak dibocorkan browser'}</b></div>
          <div className="kv"><span>Layar</span><b>{sys.screenLogical} logis · {sys.screenPhysical} fisik · {sys.dpr}×</b></div>
          <div className="kv"><span>Kedalaman kemampuan</span><b>{API_LEVEL_TEXT[sys.apiLevel]}</b></div>
          <p className="fs-section">Kompresi video (per perangkat)</p>
          <div className="kv"><span>Profil aktif di sini</span><b>{videoProfileLabel(effectiveVideoProfile())}</b></div>
          <div className="kv"><span>Batas admin workspace</span><b>{videoProfileLabel(getWorkspaceVideoProfile())}</b></div>
          <div className="kv"><span>Tingkat workspace</span><b>{getWorkspaceCompression()}</b></div>
          <div className="kv"><span>Estimasi rekaman</span><b>±{videoMbPerMin(videoSpec()).toFixed(1)} MB/menit</b></div>
          <div className="kv"><span>Batas durasi rekam</span><b>maks {Math.floor(videoMaxRecMs() / 60000)} menit {Math.round((videoMaxRecMs() % 60000) / 1000)} detik (lolos 80 MB)</b></div>
          <p className="hint">Ubah profil di Pengaturan → Kamera → Kompresi video (tidak boleh melebihi batas admin workspace).</p>
          <p className="fs-section">Kamera</p>
          {sys.cameras.map((c, i) => (
            <div key={i} className="panel" style={{ marginBottom: 8 }}>
              <b>{c.label}{c.error ? ` — ${c.error}` : ''}</b>
              {!c.error && (<>
                <div className="kv"><span>Resolusi dilaporkan</span><b>{c.resolution}</b></div>
                <div className="kv"><span>Lampu (torch)</span><b>{c.torch ? 'didukung' : 'tidak didukung'}</b></div>
                <div className="kv"><span>Zoom</span><b>{c.zoom}</b></div>
                <div className="kv"><span>Fokus</span><b>{c.focus}</b></div>
                <div className="kv"><span>Frame rate</span><b>{c.fps}</b></div>
              </>)}
            </div>
          ))}
          <details className="cmp-details">
            <summary>Browser vs aplikasi kamera asli (mengapa fitur bergantung HP)</summary>
            <div style={{ overflowX: 'auto' }}>
              <table className="tbl">
                <thead><tr><th>Kemampuan</th><th>Aplikasi ini (web)</th><th>Aplikasi asli Android</th></tr></thead>
                <tbody>{CMP.map(([a, b, c]) => <tr key={a}><td>{a}</td><td>{b}</td><td>{c}</td></tr>)}</tbody>
              </table>
            </div>
            <p className="hint">Karena itu tombol seperti lampu/zoom hanya muncul di sebagian HP — aplikasi tidak pernah memunculkan tombol palsu.</p>
          </details>
          <p className="hint">Sumber data: navigator.userAgentData · getUserMedia() · getCapabilities().</p>
          <button className="btn block" style={{ marginTop: 8 }} onClick={copyReport}><Copy size={16} />Salin laporan (untuk melapor kendala)</button>
        </>)}
        <button className="btn primary block" style={{ marginTop: 8 }} onClick={onClose}>Tutup</button>
      </div>
    </div>
  );
}
