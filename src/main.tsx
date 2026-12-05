import { createRoot } from 'react-dom/client';
import App from './App';
import './styles/tokens.css';
import './styles/app.css';
// R61: rasa native — blok gesture zoom halaman browser (Safari pinch + ctrl+roda desktop);
// zoom media di Detail ditangani mesin sendiri (src/lib/pinchzoom.ts).
import { installNativeFeel } from './lib/nativefeel';
import { isNativeApp } from './lib/native'; // R74: skip SW + pembeda native
installNativeFeel();
// R62: keyboard dalam aplikasi — pengganti keyboard Android yang menggeser UI
// (inputmode=none + papan tombol overlay; hanya perangkat sentuh, PC tak berubah).
import { installKbd } from './lib/kbd';
installKbd();

// R48: terapkan skala tampilan SEBELUM render pertama (tanpa kedip). Nilai
// hanya preferensi tampilan perangkat ini — bukan data penting.
try {
  const s = JSON.parse(localStorage.getItem('sl.settings') || '{}');
  const K: Record<string, number> = { kecil: 0.9, normal: 1, besar: 1.15, xl: 1.3 };
  const k = K[s.uiScale] ?? 1;
  if (k !== 1) document.documentElement.style.setProperty('--ui-k', String(k));
} catch (e) { /* biarkan bawaan 1 */ }

createRoot(document.getElementById('root')!).render(<App />);

if (!isNativeApp() && 'serviceWorker' in navigator && import.meta.env.PROD) { // R74: SW tak pernah berlaku di APK (aset sudah terbundel)
  addEventListener('load', () => { navigator.serviceWorker.register('/sw.js').catch(() => {}); });
}
