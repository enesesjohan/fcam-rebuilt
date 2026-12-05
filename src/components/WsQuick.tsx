// R100[2]: SWITCHER WORKSPACE CEPAT — daftar workspace tersimpan di
// perangkat ini (localStorage 'sl.wslist', lihat lib/workspaces.ts)
// tampil dekat staf: sheet "Lainnya" (HP). Ketuk workspace lain ->
// dialog PIN (appPrompt papan angka) -> event 'sl-ws-switch' ->
// ditangani App.tsx (login senyap ala R95: rememberWs + onSwitched).
// PIN TIDAK PERNAH disimpan; pengaman unggahan-berjalan tetap di
// uploadOne (R95). Sidebar (laptop) menyusul di patch berikutnya.
import { useMemo } from 'react';
import { listSavedWs } from '../lib/workspaces';
import { appPrompt } from './Dialog';

export function WsQuick({ current }: { current: string }) {
  const daftar = useMemo(() => listSavedWs().filter((w) => w.code !== current), [current]);
  if (daftar.length === 0) return null;
  const pilih = (code: string, name: string): void => {
    void (async () => {
      const pin = await appPrompt('Masukkan PIN workspace ' + (name || code) + '.', {
        title: 'Pindah workspace', okLabel: 'Pindah', inputMode: 'numeric',
      });
      if (!pin) return;
      try { dispatchEvent(new CustomEvent('sl-ws-switch', { detail: { code, pin } })); } catch { /* lingkungan uji */ }
    })();
  };
  return (
    <div className="wsquick">
      {daftar.map((w) => (
        <button key={w.code} type="button" className="btn wsquick-btn" onClick={() => pilih(w.code, w.name)}>
          {w.name || w.code}
        </button>
      ))}
    </div>
  );
}
