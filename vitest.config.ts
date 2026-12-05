// R84: LINGKUP UJI PERMANEN.
// Akar masalah R83-B: "vitest run" dari akar repo memindai seluruh pohon
// termasuk salinan payload lama di scripts/** (10 berkas uji gagal load,
// padahal 658 uji asli semuanya lulus). R83-C mengatasinya lewat flag CLI
// --exclude scripts/** — config ini membuatnya PERMANEN utk perintah apa
// pun: npm test, npx vitest run, maupun pemanggilan dari patcher blok.
// configDefaults.exclude bawaan (node_modules, dist, dll) dipertahankan.
import { defineConfig, configDefaults } from 'vitest/config';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  test: {
    exclude: [...configDefaults.exclude, 'scripts/**', '**/.gh-pak/**'],
  },
});
