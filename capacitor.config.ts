// R72: KONFIGURASI CAPACITOR — baru dibaca `npx cap` mulai R73, di
// SERVER-BUILD (cap add android / cap sync / gradle assembleDebug).
// Di VPS berkas ini tidak dipakai siapa pun: build web (tsc include hanya
// src+shared; vite hanya dari index.html) & deploy tidak menyentuhnya —
// sengaja DATA POLOS tanpa impor tipe @capacitor/cli supaya proyek web
// tidak butuh dependensi Capacitor sama sekali (npm ci VPS tak berubah).
// Referensi bidang: https://capacitorjs.com/docs/config
const config = {
  // Identitas paket Android (KEKAL sejak rilis pertama Play Store —
  // ganti setelah rilis = aplikasi beda; kini masih bebas diubah).
  appId: 'id.lazismu.sekolahlens',
  // Label di homescreen APK; nama DI DALAM app tetap bisa ditimpa branding
  // workspace (FOCAS dsb) — ini hanya label ikon luar.
  appName: 'Sekolah Lens',
  // Hasil `npm run build` dibundel ke dalam APK -> shell tetap hidup
  // OFFLINE (kerja R70: antre unggah, galeri offline, dsb tetap jalan).
  webDir: 'dist',
  server: {
    // APK menyaji shell dari https://localhost (bukan file://) —
    // secure context yang dibutuhkan getUserMedia (kamera) & cache API.
    androidScheme: 'https',
  },
};

export default config;
