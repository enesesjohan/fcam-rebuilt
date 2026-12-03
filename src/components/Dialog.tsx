// R29: dialog aplikasi bergaya asli — pengganti window.alert/confirm/prompt
// (tidak lagi muncul "focas.alfurqon.or.id says...").
// API imperatif berbasis Promise: await appConfirm(...) -> boolean, dst.
// R36: tombol X di pojok kartu + mesin Esc GLOBAL: tombol Esc menutup
// overlay TERATAS (dialog ini maupun modal .modal lain — Detail foto/video,
// sheet Saring/Urutkan, panel PRO, Informasi sistem, dst) dengan cara
// menyalurkan klik ke backdrop-nya, sehingga penjaga "busy" tiap modal
// tetap dihormati (modal yang sedang memproses menolak ditutup).
import { useEffect, useRef, useState, useSyncExternalStore } from 'react';

interface DialogSpec {
  kind: 'alert' | 'confirm' | 'prompt';
  title?: string;
  message: string;
  okLabel?: string;
  cancelLabel?: string;
  danger?: boolean;
  placeholder?: string;
  initial?: string;
  maxLength?: number;
  inputMode?: 'text' | 'numeric'; // R100[2]: PIN memakai papan angka
  resolve: (v: any) => void;
}

let cur: DialogSpec | null = null;
const listeners = new Set<() => void>();
const emit = () => { for (const l of listeners) l(); };
const sub = (fn: () => void) => { listeners.add(fn); return () => { listeners.delete(fn); }; };
const getSnap = () => cur;
function close(v: any) { const c = cur; cur = null; emit(); c?.resolve(v); }

/** Tampilkan pesan (pengganti alert). Selesai saat pengguna menutup. */
export function appAlert(message: string, opts: { title?: string; okLabel?: string } = {}): Promise<void> {
  return new Promise((res) => { cur = { kind: 'alert', message, ...opts, resolve: res as any }; emit(); });
}
/** Konfirmasi (pengganti confirm). true = pengguna menekan tombol OK. */
export function appConfirm(message: string, opts: { title?: string; okLabel?: string; cancelLabel?: string; danger?: boolean } = {}): Promise<boolean> {
  return new Promise((res) => { cur = { kind: 'confirm', message, ...opts, resolve: res }; emit(); });
}
/** Isian teks (pengganti prompt). null = dibatalkan. */
export function appPrompt(message: string, opts: { title?: string; okLabel?: string; cancelLabel?: string; placeholder?: string; initial?: string; maxLength?: number; inputMode?: 'text' | 'numeric' } = {}): Promise<string | null> {
  return new Promise((res) => { cur = { kind: 'prompt', message, ...opts, resolve: res }; emit(); });
}

export function DialogHost() {
  const spec = useSyncExternalStore(sub, getSnap);
  const [val, setVal] = useState('');
  const inpRef = useRef<HTMLInputElement>(null);

  // R36: ESC GLOBAL — satu tempat menangani Esc untuk SEMUA overlay.
  // Overlay teratas = elemen .modal TERAKHIR di DOM (DialogHost dipasang
  // paling akhir di App, jadi dialog ini selalu di atas modal layar).
  // Klik disalurkan ke backdrop overlay itu -> onClick-nya sendiri yang
  // memutus (modal sibuk menolak, dialog ini batal, Detail menutup, dst).
  // Sedang menyunting <textarea> (cth: hasil OCR) -> Esc hanya melepas
  // fokusnya dulu, tidak menutup overlay (suntingan tidak hilang mendadak).
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== 'Escape' || e.defaultPrevented) return;
      const a = document.activeElement;
      if (a instanceof HTMLTextAreaElement) { a.blur(); return; }
      const ms = document.querySelectorAll<HTMLElement>('.modal');
      const top = ms.length ? ms[ms.length - 1] : null;
      if (top) top.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  useEffect(() => {
    if (spec?.kind === 'prompt') { setVal(spec.initial ?? ''); setTimeout(() => inpRef.current?.focus(), 60); }
  }, [spec]);
  if (!spec) return null;
  const ok = () => close(spec.kind === 'prompt' ? val : spec.kind === 'confirm');
  const cancel = () => close(spec.kind === 'confirm' ? false : spec.kind === 'prompt' ? null : undefined);
  return (
    <div className="modal dlg-modal" role="dialog" aria-modal="true" aria-label={spec.title || 'Konfirmasi'} onClick={cancel}
      onKeyDown={(e) => { if (e.key === 'Enter' && spec.kind !== 'alert') ok(); if (e.key === 'Escape') cancel(); }}>
      <div className="dlg-card" onClick={(e) => e.stopPropagation()}>
        <button type="button" className="dlg-x" aria-label="Tutup" title="Tutup (Esc)" onClick={cancel}>×</button>
        {spec.title && <h3 className="dlg-title">{spec.title}</h3>}
        <p className="dlg-msg">{spec.message}</p>
        {spec.kind === 'prompt' && (
          <input ref={inpRef} className="input dlg-input" value={val} placeholder={spec.placeholder}
            maxLength={spec.maxLength} inputMode={spec.inputMode ?? 'text'} onChange={(e) => setVal(e.target.value)}
            onKeyDown={(e) => { if (e.key === 'Enter') ok(); }} />
        )}
        <div className="dlg-btns">
          {spec.kind !== 'alert' && (
            <button className="btn" onClick={cancel} autoFocus={spec.kind !== 'prompt'}>{spec.cancelLabel ?? 'Batal'}</button>
          )}
          <button className={'btn primary' + (spec.danger ? ' dlg-danger' : '')} onClick={ok}>
            {spec.okLabel ?? (spec.kind === 'alert' ? 'OK' : spec.danger ? 'Ya, lanjutkan' : 'OK')}
          </button>
        </div>
      </div>
    </div>
  );
}
