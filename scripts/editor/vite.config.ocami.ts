// R112 — KONFIGURASI BUILD OCAMI untuk Augani/openreel-video (apps/web).
// Ditaruh ke apps/web/ oleh scripts/editor/build-openreel.sh lalu dipakai:
//   pnpm exec vite build --config vite.config.ocami.ts
// Dasar: vite.config.ts mode WEB milik mereka (mode desktop TIDAK — mode itu
// mengganti shell entri ke DesktopApp + protokol app://). Perbedaan khusus:
//   - base "./" → semua URL aset relatif — aman dilayani di bawah path /editor/.
//   - experimentalMinChunkSize 70.000 → lipat chunk kecil (teknik mode desktop
//     mereka) — jumlah chunk turun drastis; build muat di RAM lebih kecil.
//   - reportCompressedSize: false → vite tak lagi meng-gzip seluruh aset
//     di akhir build hanya untuk statistik (lonjakan CPU+RAM).
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import path from "path";
import { ortRuntimePlugin } from "./vite-plugins/ort-runtime";

export default defineConfig({
  base: "./",
  plugins: [react(), ortRuntimePlugin()],
  assetsInclude: ["**/*.wasm"],
  resolve: {
    // onnxruntime-web: satu runtime wasm diambil dari direktori ort/ (bukan dibundel per pengimpor).
    conditions: ["onnxruntime-web-use-extern-wasm"],
    dedupe: ["react", "react-dom"],
    alias: {
      react: path.resolve(__dirname, "./node_modules/react"),
      "react-dom": path.resolve(__dirname, "./node_modules/react-dom"),
      "@": path.resolve(__dirname, "./src"),
      "@openreel/i18n/react": path.resolve(__dirname, "../../packages/i18n/src/react.ts"),
      "@openreel/i18n/translate": path.resolve(__dirname, "../../packages/i18n/src/translate.ts"),
      "@openreel/i18n": path.resolve(__dirname, "../../packages/i18n/src"),
      "@openreel/core": path.resolve(__dirname, "../../packages/core/src"),
      "@openreel/collab": path.resolve(__dirname, "../../packages/collab/src"),
      "@openreel/agent": path.resolve(__dirname, "../../packages/agent/src"),
      "@openreel/ui": path.resolve(__dirname, "../../packages/ui/src"),
    },
  },
  worker: { format: "es" },
  optimizeDeps: {
    exclude: ["@ffmpeg/ffmpeg", "@ffmpeg/util", "@ffmpeg/core", "@ffmpeg/core-mt"],
  },
  build: {
    target: "esnext",
    reportCompressedSize: false,
    rollupOptions: {
      output: {
        experimentalMinChunkSize: 70_000,
        manualChunks: (id: string) => {
          if (/node_modules\/(?:react|react-dom|scheduler)\//.test(id)) return "react";
          if (id.includes("node_modules/zustand")) return "zustand";
          if (id.includes("node_modules/three")) return "three";
          if (id.includes("node_modules/@radix-ui")) return "radix";
        },
      },
    },
  },
});
