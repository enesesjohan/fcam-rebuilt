import { createRoot } from 'react-dom/client';
import { AdminApp } from './AdminApp';
import '../styles/tokens.css';
import '../styles/app.css';
import './admin.css';

createRoot(document.getElementById('root')!).render(<AdminApp />);
// Halaman admin sengaja TIDAK memasang service worker (selalu versi terbaru).
