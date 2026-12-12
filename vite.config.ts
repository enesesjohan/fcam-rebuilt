import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  build: {
    outDir: 'dist', sourcemap: false, target: 'es2022',
    rollupOptions: {
      input: { main: 'index.html', admin: 'admin.html' },
      // R78: vendor chunk terpisah — react/lucide/idb jarang berubah, jadi
      // browser bisa cache-nya jangka panjang; rilis berikutnya cukup unduh
      // kode aplikasi saja (lebih cepat, hemat kuota). Rollup 4: manualChunks
      // hidup di output, bukan level input.
      output: { manualChunks: { vendor: ['react', 'react-dom', 'lucide-react', 'idb'] } },
    },
  },
  server: { port: 5174, proxy: { '/api': 'http://localhost:8099' } },
});
