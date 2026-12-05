package id.lazismu.sekolahlens.nativecam;

import android.Manifest;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.os.SystemClock;
import android.util.Base64;
import android.util.Range;
import android.util.Rational;
import android.util.Size;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;

import androidx.annotation.NonNull;
import androidx.camera.core.Camera;
import androidx.camera.core.CameraInfo;
import androidx.camera.core.CameraInfoUnavailableException;
import androidx.camera.core.CameraSelector;
import androidx.camera.core.ExposureState;
import androidx.camera.core.FocusMeteringAction;
import androidx.camera.core.ImageCapture;
import androidx.camera.core.ImageCaptureException;
import androidx.camera.core.ImageProxy;
import androidx.camera.core.MeteringPoint;
import androidx.camera.core.MeteringPointFactory;
import androidx.camera.core.Preview;
import androidx.camera.core.ZoomState;
import androidx.camera.core.resolutionselector.ResolutionSelector;
import androidx.camera.core.resolutionselector.ResolutionStrategy;
import androidx.camera.lifecycle.ProcessCameraProvider;
import androidx.camera.video.FallbackStrategy;
import androidx.camera.video.FileOutputOptions;
import androidx.camera.video.Quality;
import androidx.camera.video.QualitySelector;
import androidx.camera.video.Recorder;
import androidx.camera.video.Recording;
import androidx.camera.video.RecordingStats;
import androidx.camera.video.VideoCapture;
import androidx.camera.video.VideoRecordEvent;
import androidx.camera.view.PreviewView;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;

import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.RandomAccessFile;
import java.util.ArrayDeque;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.function.Consumer;

/**
 * R76: KAMERA FULL NATIVE (CameraX) — pengganti jalur WebView (getUserMedia +
 * ImageCapture + MediaRecorder) yang di banyak WebView Capacitor tidak
 * berfungsi (foto tidak tersimpan / video tidak merekam).
 *
 * R77i (HOTFIX LAPANGAN APK#5 vc5: "viewfinder abu-abu" + "rekaman kosong",
 * kamera depan & belakang sama): akarnya BALAPAN open() vs ResizeObserver —
 * rect pratinjau pertama tiba di setFrame() SEBELUM PreviewView dibuat
 * (dibuang: previewView masih null), open() lalu selesai dengan frame=null
 * dan PreviewView dibiarkan GONE 0×0 SELAMANYA → permukaan TextureView tak
 * pernah terpasang → sesi CameraX tak pernah mengalir penuh (Start perekam
 * tak pernah datang → stopRec menjawab none → "Rekaman kosong"), sementara
 * lubang transparan DOM (html.natcam) memperlihatkan latar WebView bawaan
 * = abu-abu. Foto tetap jalan karena ImageCapture tak butuh permukaan
 * preview. Perbaikan: (1) PreviewView VISIBLE + berukuran batas-WebView
 * SEJAK diciptakan — permukaan terpasang saat bind, tak bergantung pada
 * setFrame (WebView tetap pekat sampai frame tiba = tanpa kilat kamera);
 * (2) sembunyikan overlay cukup dengan memulihkan WebView pekat (GONE+0×0
 * dulu membunuh permukaan & memaksa rekonfigurasi sesi); (3) fallback
 * otomatis: bila 3 dtk setelah frame dipasang streamState masih IDLE,
 * PreviewView dipindah KE DEPAN WebView (setFrame menjawab above=true,
 * JS melepas kelas natcam — DOM kembali normal); sekali per sesi hidup,
 * perangkat bermasalah jadi tetap bisa memotret; (4) stopRec tak lagi
 * menjawab "none" mentah saat Start belum tiba — dihentikan & tunggu
 * Finalize (pengaman 4 dtk tetap); (5) startRec gagal dgn audio → coba
 * sekali lagi TANPA audio (beberapa HAL menolak kombinasi video+audio).
 *
 * Arsitektur (semua permintaan/jawaban — TANPA event push, JS memakai polling):
 *   open()        -> buka kamera (back/front) + PreviewView di LAPISAN PALING
 *                    BAWAH jendela, DI BELAKANG WebView (R77a: dulu di atas
 *                    WebView dan menutupi seluruh UI web). WebView dibikin
 *                    transparan saat pratinjau tampil; DOM membuka "jendela"
 *                    transparan (html.natcam) di area pratinjau — semua kontrol
 *                    web tetap terlihat & tersentuh DI ATAS pratinjau. Posisi
 *                    pratinjau = setFrame (CSS px dari JS) + use case
 *                    Preview + ImageCapture + VideoCapture sekalian bind.
 *   setFrame()    -> posisikan ulang pratinjau (CSS px dari JS).
 *   capturePhoto()-> still JPEG sensor (cap 4096x3072, sudah tegak) ke berkas
 *                    cache -> {path,w,h,bytes}; JS membaca lewat readChunk()
 *                    lalu release().
 *   startRec()/recStats()/stopRec() -> rekaman MP4 native (H.264+AAC) dengan
 *                    bitrate ladder profil web; watchdog native menghentikan
 *                    di 78 MB / 3 menit; hasil Finalize dijawab ke stopRec()
 *                    (atau di-cache bila berhenti otomatis — JS polling
 *                    recStats melihat running=false lalu stopRec mengambil).
 *   grabJpeg()    -> frame pratinjau kecil base64 (poster video + siaran
 *                    snapshot LiveCast R54 — P2P WebRTC memang tidak tersedia
 *                    di jalur native; laptop otomatis fallback mode CCTV).
 *   setTorch/setZoom/focusNow/setEv — kendali kamera native (EV dalam satuan
 *                    stop seperti web; ISO/WB manual dilaporkan tidak
 *                    didukung oleh lapisan JS — jujur).
 *   close()       -> lepaskan kamera + hapus overlay.
 *
 * Keamanan berkas: readChunk/release HANYA menerima path yang diterbitkan
 * plugin ini (set issued) di bawah cacheDir — jalan lain ditolak.
 */
@CapacitorPlugin(name = "NativeCam")
public class NativeCamPlugin extends Plugin {

  // ---- konstanta (harus cocok dgn src/lib/compression.ts) ----
  /** Batas aman unggah (VIDEO_REC_SAFE_BYTES web) — watchdog native. */
  private static final long REC_SAFE_BYTES = 78_000_000L;
  /** Plafon durasi (VIDEO_REC_LIMIT_MS web). */
  private static final long REC_LIMIT_MS = 180_000L;
  /** Cap dimensi still (photoBumpTarget R75). */
  private static final int PHOTO_MAX_W = 4096;
  private static final int PHOTO_MAX_H = 3072;
  /** readChunk maksimum per panggilan. */
  private static final int CHUNK_MAX = 2 * 1024 * 1024;
  /** R77i: penanda build utk verifikasi dex (jangan diubah tanpa bump). */
  private static final String BUILD_TAG = "r77i";
  /** R77i: jeda cek streamState sebelum fallback pindah ke depan WebView. */
  private static final long ABOVE_CHECK_MS = 3000L;

  // ---- status kamera ----
  private ProcessCameraProvider cameraProvider;
  private Camera camera;
  private PreviewView previewView;
  private Preview preview;
  private ImageCapture imageCapture;
  private VideoCapture<Recorder> videoCapture;
  private Recorder recorder;
  private boolean faceFront = false;
  private final AtomicBoolean opening = new AtomicBoolean(false);
  /** R77a: antrean open() beruntun — dulu ditolak "busy" mentah-mentah. */
  private final ArrayDeque<PluginCall> openQueue = new ArrayDeque<>();
  /** R77a: latar WebView asli — disimpan saat pertama kali dibikin transparan. */
  private android.graphics.drawable.Drawable wvBgOrig = null;
  /** R77i: fallback aktif — PreviewView sudah dipindah KE DEPAN WebView
   *  (pratinjau di belakang WebView transparan tak pernah mengalir di
   *  perangkat ini). Diingat seumur hidup plugin: perangkat yang sama tak
   *  mengalami 3 dtk abu-abu lagi di open berikutnya. */
  private boolean overlayAbove = false;
  /** R77i: penunda cek streamState sudah terpasang (anti dobel). */
  private boolean aboveCheckPending = false;
  private float zoomMin = 1f, zoomMax = 1f;
  private boolean flashUnit = false;
  private int evMinIdx = 0, evMaxIdx = 0;
  private float evStep = 0f; // 0 = EV tidak didukung

  // ---- status rekaman ----
  private Recording activeRecording;
  private File activeRecFile;
  private volatile boolean recRunning = false;
  private volatile long recBytes = 0L;
  private volatile long recMs = 0L;
  /** R77i: generasi rekaman — event dari rekaman basi (diganti cepat) dibuang. */
  private int recGen = 0;
  /** Hasil Finalize yang belum diambil JS (berhenti otomatis oleh watchdog). */
  private JSObject recFinalCache = null;
  private PluginCall recStopCall = null;

  // ---- keamanan berkas ----
  private final Set<String> issued = new HashSet<>();

  /** Eksekutor tunggal utk IO berkas + bitmap (jembatan Capacitor = thread lain). */
  private final ExecutorService io = Executors.newSingleThreadExecutor(
      r -> new Thread(r, "ncam-io"));

  // =====================================================================
  //  OPEN / CLOSE
  // =====================================================================

  /**
   * Buka kamera. Argumen: facing ('back'|'front'), quality ('hd'|'fhd'),
   * bps (bitrate target video — ladder profil web), frame ({x,y,w,h} CSS px
   * atau null = tampil setelah setFrame pertama).
   */
  @PluginMethod
  public void open(PluginCall call) {
    if (ContextCompat.checkSelfPermission(getContext(), Manifest.permission.CAMERA)
        != PackageManager.PERMISSION_GRANTED) {
      // Minta sekali di sini (MainActivity R74 juga meminta saat awal).
      // R77a: RECORD_AUDIO diminta SEKALIGUS — mikrofon dipakai jalur video
      // (withAudioEnabled) & modal rekam suara; dialog izin dobel mengganggu.
      try {
        ActivityCompat.requestPermissions(getActivity(),
            new String[] { Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO }, 7601);
      } catch (Throwable ignored) { /* best effort */ }
      call.reject("denied", "Izin kamera belum diberikan — izinkan di pengaturan aplikasi lalu coba lagi.");
      return;
    }
    // R77a (Bug 2 "kamera/video langsung busy"): open beruntun — pindah kamera
    // cepat, keluar-masuk layar, jeda-lanjut rekam suara — dulu ditolak "busy"
    // mentah-mentah karena open sebelumnya masih berjalan (bind CameraX async).
    // Kini DIANTREK di thread utama dan dijalankan BERGILIR setelah open yang
    // sedang berjalan selesai. (Keputusan antrean & openDone sama-sama di thread
    // utama — tidak ada jendela balapan.)
    runMain(() -> {
      if (opening.get()) {
        if (openQueue.size() >= 3) {
          call.reject("busy", "Terlalu banyak permintaan kamera beruntun — tunggu sebentar lalu coba lagi.");
          return;
        }
        openQueue.addLast(call);
        return;
      }
      opening.set(true);
      doOpen(call);
    });
  }

  /** Buka kamera sesungguhnya — dipanggil bergilir dari open()/openDone(). */
  private void doOpen(PluginCall call) {
    final String facing = call.getString("facing", "back");
    final String quality = call.getString("quality", "hd");
    final Integer bpsObj = call.getInt("bps");
    final int bps = bpsObj != null && bpsObj > 0 ? bpsObj : 6_000_000;
    final JSObject frame = call.getObject("frame");
    final boolean front = "front".equals(facing);
    releaseQuiet(); // tutup sesi sebelumnya (bila ada)
    try {
      ProcessCameraProvider.getInstance(getContext()).addListener(() -> {
        try {
          cameraProvider = ProcessCameraProvider.getInstance(getContext()).get();
          CameraSelector selector = front
              ? CameraSelector.DEFAULT_FRONT_CAMERA
              : CameraSelector.DEFAULT_BACK_CAMERA;
          try {
            if (!cameraProvider.hasCamera(selector)) {
              call.reject("unavailable", "Kamera " + (front ? "depan" : "belakang") + " tidak ditemukan.");
              openDone();
              return;
            }
          } catch (CameraInfoUnavailableException e) {
            call.reject("unavailable", "Daftar kamera tidak terbaca: " + safeMsg(e));
            openDone();
            return;
          }

          // ---- PreviewView (COMPATIBILITY = TextureView supaya getBitmap()
          //      hidup utk poster/snapshot; R77a: ditempatkan DI BELAKANG
          //      WebView — lihat ensurePreviewView) ----
          ensurePreviewView();
          previewView.setImplementationMode(PreviewView.ImplementationMode.COMPATIBLE);
          previewView.setScaleX(front ? -1f : 1f); // pratinjau depan dicerminkan (foto tetap asli)

          // ---- use case ----
          preview = new Preview.Builder().build();
          preview.setSurfaceProvider(previewView.getSurfaceProvider());

          imageCapture = new ImageCapture.Builder()
              .setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY)
              .setResolutionSelector(new ResolutionSelector.Builder()
                  .setResolutionStrategy(new ResolutionStrategy(
                      new Size(PHOTO_MAX_W, PHOTO_MAX_H),
                      ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER))
                  .build())
              .build();

          recorder = buildRecorder(quality, bps);
          videoCapture = VideoCapture.withOutput(recorder);

          // ---- bind: R77a tangga fallback — coba 3 use case pada kualitas
          //      diminta; bila perangkat menolak DAN kualitas fhd, coba sekali
          //      lagi pada HD (banyak perangkat menolak 3 use-case FHD tapi
          //      menerima HD); bila tetap gagal, bind 2 tanpa video —
          //      videoSupported dilaporkan JUJUR (JS R77a menampilkannya,
          //      dulu dibuang diam-diam) ----
          boolean videoSupported = false;
          try {
            camera = cameraProvider.bindToLifecycle(getActivity(), selector,
                preview, imageCapture, videoCapture);
            videoSupported = true;
          } catch (Throwable t) {
            videoSupported = false;
            if ("fhd".equals(quality)) {
              try {
                recorder = buildRecorder("hd", Math.min(bps, 6_000_000));
                videoCapture = VideoCapture.withOutput(recorder);
                camera = cameraProvider.bindToLifecycle(getActivity(), selector,
                    preview, imageCapture, videoCapture);
                videoSupported = true;
              } catch (Throwable t2) {
                videoCapture = null;
                recorder = null;
                camera = cameraProvider.bindToLifecycle(getActivity(), selector,
                    preview, imageCapture);
              }
            } else {
              videoCapture = null;
              recorder = null;
              camera = cameraProvider.bindToLifecycle(getActivity(), selector,
                  preview, imageCapture);
            }
          }

          readCameraCaps();

          if (frame != null) applyFrameInternal(frame);
          else hideOverlay();

          JSObject r = new JSObject();
          r.put("hasFlash", flashUnit);
          r.put("zoomMin", (double) zoomMin);
          r.put("zoomMax", (double) zoomMax);
          r.put("evMin", evStep > 0f ? (double) (evMinIdx * evStep) : null);
          r.put("evMax", evStep > 0f ? (double) (evMaxIdx * evStep) : null);
          r.put("evStep", evStep > 0f ? (double) evStep : null);
          r.put("videoSupported", videoSupported);
          r.put("front", front);
          r.put("build", BUILD_TAG); // R77i: penanda verifikasi dex
          call.resolve(r);
          openDone();
        } catch (Throwable t) {
          releaseQuiet();
          call.reject("error", "Kamera gagal dibuka: " + safeMsg(t));
          openDone();
        }
      }, ContextCompat.getMainExecutor(getContext()));
    } catch (Throwable t) {
      releaseQuiet();
      call.reject("error", "Kamera gagal dibuka: " + safeMsg(t));
      openDone();
    }
  }

  /** R77a: bangun Recorder sesuai kualitas + bitrate (dipakai tangga fallback). */
  private Recorder buildRecorder(String quality, int bps) {
    QualitySelector qs = "fhd".equals(quality)
        ? QualitySelector.fromOrderedList(
            Arrays.asList(Quality.FHD, Quality.HD),
            FallbackStrategy.lowerQualityOrHigherThan(Quality.HD))
        : QualitySelector.fromOrderedList(
            Arrays.asList(Quality.HD, Quality.SD),
            FallbackStrategy.lowerQualityOrHigherThan(Quality.SD));
    return new Recorder.Builder()
        .setExecutor(io)
        .setQualitySelector(qs)
        .setTargetVideoEncodingBitRate(bps)
        .build();
  }

  /** R77a: open selesai (jawab sudah terkirim) — jalankan open berikutnya
   *  dari antrean bila ada. HARUS di thread utama. */
  private void openDone() {
    opening.set(false);
    PluginCall nxt = openQueue.pollFirst();
    if (nxt != null) {
      opening.set(true);
      doOpen(nxt);
    }
  }

  /** Baca kemampuan kamera aktif (flash/zoom/EV) — dipanggil pasca-bind. */
  private void readCameraCaps() {
    flashUnit = false;
    zoomMin = 1f;
    zoomMax = 1f;
    evStep = 0f;
    if (camera == null) return;
    try {
      CameraInfo info = camera.getCameraInfo();
      flashUnit = info.hasFlashUnit();
      ZoomState zs = info.getZoomState().getValue();
      if (zs != null) {
        zoomMin = zs.getMinZoomRatio();
        zoomMax = Math.max(zs.getMaxZoomRatio(), zoomMin);
        if (zoomMax <= zoomMin + 0.01f) zoomMax = zoomMin; // tanpa zoom
      }
      ExposureState es = info.getExposureState();
      if (es.isExposureCompensationSupported()) {
        Range<Integer> rg = es.getExposureCompensationRange();
        Rational st = es.getExposureCompensationStep();
        if (rg != null && st != null && st.floatValue() > 0f
            && rg.getUpper() > rg.getLower()) {
          evMinIdx = rg.getLower();
          evMaxIdx = rg.getUpper();
          evStep = st.floatValue();
        }
      }
    } catch (Throwable ignored) { /* kemampuan default jujur */ }
  }

  /** Tutup kamera + hapus overlay. Aman dipanggil berkali-kali. */
  @PluginMethod
  public void close(PluginCall call) {
    runMain(() -> {
      releaseQuiet();
      call.resolve();
    });
  }

  /** Pelepasan sesi (tanpa menjawab call) — HARUS di thread utama. */
  private void releaseQuiet() {
    if (Looper_notMain()) { runMain(this::releaseQuiet); return; }
    stopRecordingQuiet();
    try {
      if (cameraProvider != null) cameraProvider.unbindAll();
    } catch (Throwable ignored) { /* */ }
    cameraProvider = null;
    camera = null;
    preview = null;
    imageCapture = null;
    videoCapture = null;
    recorder = null;
    removeOverlay();
  }

  @Override
  protected void handleOnDestroy() {
    runMain(this::releaseQuiet);
    io.shutdown();
    super.handleOnDestroy();
  }

  // =====================================================================
  //  OVERLAY PRAATINJAU
  // =====================================================================

  /** Posisi overlay: {x,y,w,h} CSS px relatif WebView, atau null = sembunyi.
   *  R77i: jawaban {above:true} memberi tahu JS bahwa fallback aktif (pratinjau
   *  di DEPAN WebView) — JS melepas kelas html.natcam agar DOM kembali normal. */
  @PluginMethod
  public void setFrame(PluginCall call) {
    final JSObject frame = call.getObject("frame");
    runMain(() -> {
      if (frame != null) applyFrameInternal(frame);
      else hideOverlay();
      JSObject r = new JSObject();
      r.put("above", overlayAbove);
      call.resolve(r);
    });
  }

  private void ensurePreviewView() {
    if (previewView != null && previewView.getParent() != null) return;
    previewView = new PreviewView(getContext());
    previewView.setClickable(false);
    previewView.setFocusable(false);
    FrameLayout root = (FrameLayout) getActivity().findViewById(android.R.id.content);
    if (root == null) { // sangat tidak lazim — cari lewat decor view
      root = (FrameLayout) getActivity().getWindow().getDecorView()
          .findViewById(android.R.id.content);
    }
    // R77i (akar "viewfinder abu-abu" vc5): PreviewView diciptakan VISIBLE +
    // berukuran batas WebView SEJAK AWAL — permukaan TextureView terpasang
    // SEGERA saat bind, sesi CameraX terkonfigurasi penuh. Dulu: 0×0 + GONE
    // menunggu setFrame pertama yang bisa HILANG karena balapan open() vs
    // ResizeObserver (rect tiba saat previewView masih null → dibuang).
    // WebView tetap PEKAT sampai applyFrameInternal — tak ada kilat kamera
    // full-layar; overlay hanya terlihat di balik jendela transparan.
    int vw = 0, vh = 0;
    try {
      if (getBridge() != null && getBridge().getWebView() != null) {
        vw = getBridge().getWebView().getWidth();
        vh = getBridge().getWebView().getHeight();
      }
    } catch (Throwable ignored) { /* ukuran fallback di bawah */ }
    if (vw <= 0 || vh <= 0) {
      android.util.DisplayMetrics dm = getContext().getResources().getDisplayMetrics();
      vw = dm.widthPixels;
      vh = dm.heightPixels;
    }
    FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(
        Math.max(1, vw), Math.max(1, vh), Gravity.TOP | Gravity.START);
    root.addView(previewView, overlayAbove ? root.getChildCount() : 0, lp);
    // R77a (Bug 1 "UI tertutup pratinjau"): indeks 0 = LAPISAN PALING BAWAH
    // jendela — DI BELAKANG WebView; WebView dibikin transparan saat pratinjau
    // tampil (setWebViewTranslucent), DOM membuka "jendela" (html.natcam) di
    // area pratinjau — semua kontrol web terlihat & tersentuh DI ATASNYA.
    // R77i: bila fallback above aktif (perangkat tak mau merender di belakang),
    // tampilan dipasang paling DEPAN.
    previewView.setVisibility(View.VISIBLE);
  }

  /** R77a: WebView transparan supaya PreviewView DI BELAKANGNYA terlihat
   *  menembus; latar asli disimpan & dipulihkan saat pratinjau disembunyikan. */
  private void setWebViewTranslucent(boolean on) {
    try {
      android.webkit.WebView wv = getBridge() != null ? getBridge().getWebView() : null;
      if (wv == null) return;
      if (on) {
        if (wvBgOrig == null) wvBgOrig = wv.getBackground();
        wv.setBackgroundColor(0x00000000);
      } else if (wvBgOrig != null) {
        wv.setBackground(wvBgOrig);
      }
    } catch (Throwable ignored) { /* best effort */ }
  }

  /** Pasang posisi overlay (CSS px -> px fisik + offset WebView di jendela). */
  private void applyFrameInternal(JSObject frame) {
    if (previewView == null) return;
    // optDouble (bukan getDouble): tanpa JSONException; NaN = bidang absen.
    double x = frame.optDouble("x", Double.NaN);
    double y = frame.optDouble("y", Double.NaN);
    double w = frame.optDouble("w", Double.NaN);
    double h = frame.optDouble("h", Double.NaN);
    if (Double.isNaN(x) || Double.isNaN(y) || Double.isNaN(w) || Double.isNaN(h) || w <= 0 || h <= 0) {
      hideOverlay();
      return;
    }
    float d = getContext().getResources().getDisplayMetrics().density;
    // Offset WebView di dalam parent (status bar dsb) supaya presisi.
    int[] wv = new int[2];
    int[] par = new int[2];
    try {
      if (getBridge() != null && getBridge().getWebView() != null) {
        getBridge().getWebView().getLocationInWindow(wv);
      }
      View parent = (View) previewView.getParent();
      if (parent != null) parent.getLocationInWindow(par);
    } catch (Throwable ignored) { /* offset 0 — best effort */ }
    int left = Math.max(0, wv[0] - par[0] + (int) Math.round(x * d));
    int top = Math.max(0, wv[1] - par[1] + (int) Math.round(y * d));
    int pw = Math.max(1, (int) Math.round(w * d));
    int ph = Math.max(1, (int) Math.round(h * d));
    FrameLayout.LayoutParams lp = (FrameLayout.LayoutParams) previewView.getLayoutParams();
    if (lp == null) lp = new FrameLayout.LayoutParams(pw, ph, Gravity.TOP | Gravity.START);
    lp.width = pw;
    lp.height = ph;
    lp.gravity = Gravity.TOP | Gravity.START;
    lp.leftMargin = left;
    lp.topMargin = top;
    previewView.setLayoutParams(lp);
    previewView.setVisibility(View.VISIBLE);
    if (!overlayAbove) setWebViewTranslucent(true); // R77a: buka "jendela" — WebView transparan
    // (R77a: bringToFront() DICABUT — pratinjau memang harus tetap DI BELAKANG.)
    scheduleAboveCheck(); // R77i: pastikan stream benar-benar mengalir — fallback bila macet
  }

  /**
   * R77i: cek satu kali (3 dtk setelah frame dipasang) bahwa pratinjau
   * BENAR-BENAR mengalir. Bila streamState masih IDLE di sesi yang hidup,
   * pindahkan PreviewView KE DEPAN WebView (fallback perangkat yang tak
   * merender TextureView di belakang WebView transparan) — kamera tetap
   * terlihat & bisa dipakai; overlay web DI DALAM area pratinjau (grid,
   * waterpass, jam rekam) tak terlihat di mode fallback ini, kontrol di
   * LUAR area tetap utuh. Sekali per sesi hidup plugin (diingat).
   */
  private void scheduleAboveCheck() {
    if (overlayAbove || aboveCheckPending || camera == null || previewView == null) return;
    aboveCheckPending = true;
    try {
      new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
        aboveCheckPending = false;
        if (overlayAbove || previewView == null || camera == null) return;
        boolean streaming = false;
        try {
          streaming = previewView.getStreamState() == PreviewView.StreamState.STREAMING;
        } catch (Throwable ignored) { /* anggap belum mengalir */ }
        if (!streaming) moveOverlayAbove();
      }, ABOVE_CHECK_MS);
    } catch (Throwable ignored) {
      aboveCheckPending = false; // Handler gagal? biarkan mode di-belakang tetap jalan
    }
  }

  /** R77i: pindahkan overlay pratinjau ke lapisan PALING DEPAN (fallback). */
  private void moveOverlayAbove() {
    try {
      ViewGroup par = (ViewGroup) previewView.getParent();
      if (par == null) { overlayAbove = true; return; }
      par.removeView(previewView);
      par.addView(previewView, par.getChildCount()); // paling depan
      overlayAbove = true;
      setWebViewTranslucent(false); // WebView kembali pekat — DOM tak perlu jendela
    } catch (Throwable ignored) { /* tetap utuh — jangan crash */ }
  }

  private void hideOverlay() {
    if (previewView == null) return;
    // R77i: cukup pulihkan WebView pekat — pratinjau di belakangnya otomatis
    // tertutup TANPA membunuh permukaan (dulu GONE + 0×0 mematikan TextureView
    // → rekonfigurasi sesi CameraX; permukaan kini tetap hidup sepanjang sesi).
    // Khusus fallback above (di DEPAN WebView): GONE sungguhan — kalau tidak,
    // kamera menutupi UI saat keluar layar kamera.
    if (overlayAbove) {
      previewView.setVisibility(View.GONE);
      return;
    }
    setWebViewTranslucent(false); // R77a: pulihkan latar WebView
  }

  private void removeOverlay() {
    if (previewView == null) return;
    try {
      if (previewView.getParent() instanceof ViewGroup) {
        ((ViewGroup) previewView.getParent()).removeView(previewView);
      }
    } catch (Throwable ignored) { /* */ }
    setWebViewTranslucent(false); // R77a: pulihkan latar WebView
    previewView = null;
  }

  // =====================================================================
  //  KENDALI KAMERA
  // =====================================================================

  @PluginMethod
  public void setTorch(PluginCall call) {
    Boolean on = call.getBoolean("on");
    if (on == null) { call.reject("arg", "on wajib boolean"); return; }
    withCamera(call, cam -> {
      if (!flashUnit) { call.reject("unsupported", "Perangkat ini tidak punya lampu kilat."); return; }
      cam.getCameraControl().enableTorch(on);
      call.resolve();
    });
  }

  @PluginMethod
  public void setZoom(PluginCall call) {
    Double factor = call.getDouble("factor");
    if (factor == null) { call.reject("arg", "factor wajib angka"); return; }
    withCamera(call, cam -> {
      float v = (float) Math.min(zoomMax, Math.max(zoomMin, factor));
      cam.getCameraControl().setZoomRatio(v);
      JSObject r = new JSObject();
      r.put("factor", (double) v);
      call.resolve(r);
    });
  }

  /** Fokus+metering di titik (CSS px dalam overlay) atau tengah bila tanpa titik. */
  @PluginMethod
  public void focusNow(PluginCall call) {
    withCamera(call, cam -> {
      try {
        MeteringPointFactory f = previewView != null ? previewView.getMeteringPointFactory() : null;
        MeteringPoint point;
        float d = getContext().getResources().getDisplayMetrics().density;
        Double x = call.getDouble("x");
        Double y = call.getDouble("y");
        if (f != null && x != null && y != null && previewView.getWidth() > 0) {
          point = f.createPoint((float) (x * d), (float) (y * d));
        } else if (f != null && previewView.getWidth() > 0) {
          point = f.createPoint(previewView.getWidth() / 2f, previewView.getHeight() / 2f);
        } else {
          call.reject("unsupported", "Pratinjau belum siap untuk fokus titik.");
          return;
        }
        FocusMeteringAction act = new FocusMeteringAction.Builder(
            point, FocusMeteringAction.FLAG_AF | FocusMeteringAction.FLAG_AE)
            .setAutoCancelDuration(4, TimeUnit.SECONDS)
            .build();
        cam.getCameraControl().startFocusAndMetering(act)
            .addListener(() -> call.resolve(), ContextCompat.getMainExecutor(getContext()));
      } catch (Throwable t) {
        call.reject("rejected", "Fokus gagal: " + safeMsg(t));
      }
    });
  }

  /** EV dalam satuan stop (seperti web) -> indeks kompensasi CameraX. */
  @PluginMethod
  public void setEv(PluginCall call) {
    Double ev = call.getDouble("ev");
    if (ev == null) { call.reject("arg", "ev wajib angka"); return; }
    withCamera(call, cam -> {
      if (evStep <= 0f) { call.reject("unsupported", "Perangkat ini tidak mendukung kompensasi eksposur."); return; }
      final int idx = Math.min(evMaxIdx, Math.max(evMinIdx,
          (int) Math.round(ev / (double) evStep)));
      cam.getCameraControl().setExposureCompensationIndex(idx)
          .addListener(() -> {
            JSObject r = new JSObject();
            r.put("ev", (double) (idx * evStep));
            r.put("index", idx);
            call.resolve(r);
          }, ContextCompat.getMainExecutor(getContext()));
    });
  }

  // =====================================================================
  //  FOTO
  // =====================================================================

  /**
   * Jepret still JPEG sensor (cap 4096x3072, rotasi sudah tegak) ke berkas
   * cache. Jawaban: {path,w,h,bytes}. JS lalu readChunk() -> release().
   * Boleh dipanggil saat merekam (kombinasi Preview+ImageCapture+VideoCapture).
   */
  @PluginMethod
  public void capturePhoto(PluginCall call) {
    final ImageCapture ic = imageCapture;
    if (ic == null) { call.reject("error", "Kamera belum dibuka."); return; }
    final File out = new File(getContext().getCacheDir(),
        "ncam-" + UUID.randomUUID().toString() + ".jpg");
    ic.takePicture(io, new ImageCapture.OnImageCapturedCallback() {
      @Override
      public void onCaptureSuccess(@NonNull ImageProxy image) {
        Bitmap bmp = null;
        Bitmap capped = null;
        try {
          bmp = image.toBitmap(); // rotasi sudah diterapkan
          capped = capBitmap(bmp, PHOTO_MAX_W, PHOTO_MAX_H);
          FileOutputStream fos = new FileOutputStream(out);
          try {
            capped.compress(Bitmap.CompressFormat.JPEG, 95, fos);
          } finally {
            try { fos.close(); } catch (IOException ignored) { /* */ }
          }
          JSObject r = new JSObject();
          r.put("path", out.getAbsolutePath());
          r.put("w", capped.getWidth());
          r.put("h", capped.getHeight());
          r.put("bytes", out.length());
          issued.add(out.getAbsolutePath());
          call.resolve(r);
        } catch (Throwable t) {
          //noinspection ResultOfMethodCallIgnored
          out.delete();
          call.reject("error", "Jepretan gagal diproses: " + safeMsg(t));
        } finally {
          try { image.close(); } catch (Throwable ignored) { /* */ }
          if (capped != null && capped != bmp) capped.recycle();
          if (bmp != null) bmp.recycle();
        }
      }

      @Override
      public void onError(@NonNull ImageCaptureException exc) {
        call.reject("error", "Jepretan gagal: " + safeMsg(exc));
      }
    });
  }

  /** Perkecil bila melebihi batas (jaga rasio; tak pernah memperbesar). */
  private static Bitmap capBitmap(Bitmap src, int maxW, int maxH) {
    int w = src.getWidth(), h = src.getHeight();
    if (w <= maxW && h <= maxH) return src;
    float s = Math.min(maxW / (float) w, maxH / (float) h);
    int nw = Math.max(1, Math.round(w * s));
    int nh = Math.max(1, Math.round(h * s));
    Bitmap out = Bitmap.createScaledBitmap(src, nw, nh, true);
    if (out != src) src.recycle();
    return out;
  }

  /**
   * Frame pratinjau kecil sebagai JPEG base64 ({b64}; kosong bila pratinjau
   * belum siap) — utk poster video + snapshot LiveCast (mode CCTV).
   */
  @PluginMethod
  public void grabJpeg(PluginCall call) {
    final Integer maxWObj = call.getInt("maxW");
    final Integer qObj = call.getInt("quality");
    final int maxW = maxWObj != null && maxWObj > 0 ? maxWObj : 480;
    final int q = qObj != null ? Math.max(1, Math.min(100, qObj)) : 70;
    runMain(() -> {
      JSObject r = new JSObject();
      r.put("b64", "");
      Bitmap bmp = null;
      try {
        if (previewView != null) bmp = previewView.getBitmap();
      } catch (Throwable ignored) { /* belum siap */ }
      if (bmp == null) { call.resolve(r); return; }
      try {
        Bitmap small = capBitmap(bmp, maxW, Math.round(maxW * 4f / 3f));
        if (small != bmp) { bmp.recycle(); bmp = null; }
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        small.compress(Bitmap.CompressFormat.JPEG, q, bos);
        small.recycle();
        r.put("b64", Base64.encodeToString(bos.toByteArray(), Base64.NO_WRAP));
      } catch (Throwable ignored) {
        r.put("b64", "");
      } finally {
        if (bmp != null) bmp.recycle();
      }
      call.resolve(r);
    });
  }

  // =====================================================================
  //  VIDEO
  // =====================================================================

  /**
   * Mulai merekam MP4 native. Argumen: audio (bool), maxBytes (opsional,
   * default 78 MB). Watchdog native berhenti di maxBytes / 3 menit; hasil
   * Finalize dijawab ke stopRec() (atau di-cache bila berhenti otomatis).
   */
  @PluginMethod
  public void startRec(PluginCall call) {
    final Boolean wantAudio = call.getBoolean("audio", Boolean.TRUE);
    final Integer mbObj = call.getInt("maxBytes");
    final long maxBytes = mbObj != null && mbObj > 0 ? mbObj : REC_SAFE_BYTES;
    runMain(() -> {
      if (recorder == null || videoCapture == null) {
        call.reject("unsupported", "Perangkat ini tidak mendukung perekaman native.");
        return;
      }
      if (activeRecording != null && !recRunning) {
        // R77a (Bug 2 "busy" selamanya): rekaman basi — event Start tak pernah
        // datang / Finalize menggantung — BERSIHKAN sekarang, jangan menolak
        // "busy" selamanya hanya karena status lama menggantung.
        try { activeRecording.close(); } catch (Throwable ignored) { /* */ }
        activeRecording = null;
        recRunning = false;
        // R77i: jawab stopRec yang masih menggantung + buang hasil basi —
        // Finalize rekaman lama (yang terlambat datang) tak menabrak take baru.
        recFinalCache = null;
        PluginCall staleStop = recStopCall;
        recStopCall = null;
        if (staleStop != null) {
          JSObject sr = new JSObject();
          sr.put("ok", false);
          sr.put("none", true);
          sr.put("ms", recMs);
          sr.put("bytes", recBytes);
          staleStop.resolve(sr);
        }
      }
      if (activeRecording != null || recRunning) {
        call.reject("busy", "Perekaman sudah berjalan.");
        return;
      }
      stopRecordingQuiet();
      File out = new File(getContext().getCacheDir(),
          "ncam-" + UUID.randomUUID().toString() + ".mp4");
      activeRecFile = out;
      recBytes = 0L;
      recMs = 0L;
      recFinalCache = null;
      boolean audioOk = Boolean.TRUE.equals(wantAudio)
          && ContextCompat.checkSelfPermission(getContext(), Manifest.permission.RECORD_AUDIO)
              == PackageManager.PERMISSION_GRANTED;
      try {
        final int gen = ++recGen; // R77i: generasi take ini
        androidx.camera.video.FileOutputOptions fo =
            new FileOutputOptions.Builder(out).build();
        androidx.camera.video.PendingRecording pr =
            recorder.prepareRecording(getContext(), fo);
        if (audioOk) pr = pr.withAudioEnabled();
        activeRecording = pr
            .start(ContextCompat.getMainExecutor(getContext()),
                ev -> onRecordEvent(ev, maxBytes, gen));
        JSObject r = new JSObject();
        r.put("audio", audioOk);
        call.resolve(r);
      } catch (Throwable t) {
        // R77i: beberapa HAL menolak kombinasi video+audio saat start — coba
        // SEKALI lagi tanpa audio (rekaman bisu lebih baik daripada kosong;
        // JS sudah punya jalur pesan "TANPA suara" R77a).
        if (audioOk) {
          try {
            final int gen2 = ++recGen; // R77i: generasi take ulang tanpa audio
            androidx.camera.video.FileOutputOptions fo2 =
                new FileOutputOptions.Builder(out).build();
            androidx.camera.video.PendingRecording pr2 =
                recorder.prepareRecording(getContext(), fo2);
            activeRecording = pr2
                .start(ContextCompat.getMainExecutor(getContext()),
                    ev -> onRecordEvent(ev, maxBytes, gen2));
            JSObject r2 = new JSObject();
            r2.put("audio", false);
            call.resolve(r2);
            return;
          } catch (Throwable t2) { /* jatuh ke reject di bawah */ }
        }
        activeRecording = null;
        activeRecFile = null;
        call.reject("error", "Perekaman gagal dimulai: " + safeMsg(t));
      }
    });
  }

  private void onRecordEvent(VideoRecordEvent ev, long maxBytes, int gen) {
    if (gen != recGen) return; // R77i: event rekaman basi (sudah diganti) — buang
    if (ev instanceof VideoRecordEvent.Start) {
      recRunning = true;
    } else if (ev instanceof VideoRecordEvent.Status) {
      RecordingStats st = ev.getRecordingStats();
      recBytes = st.getNumBytesRecorded();
      recMs = st.getRecordedDurationNanos() / 1_000_000L;
      if (recBytes >= maxBytes || recMs >= REC_LIMIT_MS) {
        stopRecordingQuiet(); // watchdog native (JS juga punya pengaman sendiri)
      }
    } else if (ev instanceof VideoRecordEvent.Finalize) {
      VideoRecordEvent.Finalize fin = (VideoRecordEvent.Finalize) ev;
      RecordingStats st = ev.getRecordingStats();
      recRunning = false;
      recMs = Math.max(recMs, st.getRecordedDurationNanos() / 1_000_000L);
      recBytes = Math.max(recBytes, st.getNumBytesRecorded());
      boolean ok = !fin.hasError();
      JSObject r = new JSObject();
      r.put("ok", ok);
      r.put("ms", recMs);
      r.put("bytes", recBytes);
      if (ok && activeRecFile != null && activeRecFile.exists()) {
        String p = activeRecFile.getAbsolutePath();
        issued.add(p);
        r.put("path", p);
      } else {
        r.put("path", (String) null);
        if (!ok) r.put("error", "Perekaman berhenti dengan galat (kode " + fin.getError() + ").");
      }
      activeRecording = null;
      PluginCall pending = recStopCall;
      recStopCall = null;
      if (pending != null) pending.resolve(r);
      else recFinalCache = r; // berhenti otomatis — JS ambil lewat stopRec()
    }
  }

  /** Hentikan perekaman bila ada (Finalize menyusul via onRecordEvent). */
  private void stopRecordingQuiet() {
    try {
      if (activeRecording != null && !activeRecording.isClosed()) activeRecording.stop();
    } catch (Throwable ignored) { /* */ }
  }

  /** Status rekaman utk polling JS: {running,ms,bytes}. */
  @PluginMethod
  public void recStats(PluginCall call) {
    JSObject r = new JSObject();
    r.put("running", recRunning);
    r.put("ms", recMs);
    r.put("bytes", recBytes);
    call.resolve(r);
  }

  /**
   * Hentikan & ambil hasil: {ok,path,ms,bytes}. Bila native sudah berhenti
   * otomatis (watchdog), hasil cache dikirim sekali; panggilan tanpa rekaman
   * apa pun dijawab {none:true}.
   */
  @PluginMethod
  public void stopRec(PluginCall call) {
    runMain(() -> {
      if (activeRecording != null) {
        // R77i: rekaman ADA — hentikan & tunggu Finalize, APA PUN status
        // recRunning-nya. Dulu: Start belum tiba (recRunning=false) langsung
        // dijawab {none:true} mentah → "Rekaman kosong" padahal perekam hanya
        // lambat-start; pengguna kehilangan take-nya. Sekarang perekam yang
        // benar-benar mati tetap dijawab oleh pengaman 4 dtk di bawah.
        recStopCall = call; // dijawab oleh Finalize
        stopRecordingQuiet();
        // Pengaman bila Finalize tak kunjung datang (±4 dtk):
        io.execute(() -> {
          try { Thread.sleep(4000); } catch (InterruptedException ignored) { /* */ }
          PluginCall pending = recStopCall;
          if (pending != null) {
            recStopCall = null;
            // R77a: Finalize tak kunjung datang — bersihkan status rekaman
            // supaya startRec berikutnya tidak menolak "busy" selamanya.
            try { if (activeRecording != null) activeRecording.close(); } catch (Throwable ignored) { /* */ }
            activeRecording = null;
            recRunning = false;
            JSObject r = new JSObject();
            r.put("ok", false);
            r.put("none", true);
            r.put("ms", recMs);
            r.put("bytes", recBytes);
            pending.resolve(r);
          }
        });
        return;
      }
      if (recFinalCache != null) {
        JSObject r = recFinalCache;
        recFinalCache = null; // sekali ambil
        call.resolve(r);
        return;
      }
      JSObject r = new JSObject();
      r.put("ok", false);
      r.put("none", true);
      r.put("ms", recMs);
      r.put("bytes", recBytes);
      call.resolve(r);
    });
  }

  // =====================================================================
  //  IZIN MIKROFON (R77a — Bug 3)
  // =====================================================================

  /**
   * R77a: pastikan izin mikrofon aplikasi — memunculkan dialog izin
   * RECORD_AUDIO bila belum diberikan. Dipanggil web SEBELUM getUserMedia
   * (modal rekam suara) supaya dialog izin Android muncul sekali di momen
   * yang tepat, bukan gagal diam-diam. Jawaban: {granted:bool} — false =
   * dialog baru dimunculkan; panggil ulang setelah pengguna mengizinkan.
   */
  @PluginMethod
  public void ensureMic(PluginCall call) {
    boolean granted = ContextCompat.checkSelfPermission(getContext(), Manifest.permission.RECORD_AUDIO)
        == PackageManager.PERMISSION_GRANTED;
    if (!granted) {
      try {
        ActivityCompat.requestPermissions(getActivity(),
            new String[] { Manifest.permission.RECORD_AUDIO }, 7602);
      } catch (Throwable ignored) { /* best effort */ }
    }
    JSObject r = new JSObject();
    r.put("granted", granted);
    call.resolve(r);
  }

  // =====================================================================
  //  PEMBACAAN BERKAS (jembatan per-bongkah base64)
  // =====================================================================

  /** Baca potongan berkas: {path,offset,len} -> {b64,eof}. Maks 2 MiB/panggil. */
  @PluginMethod
  public void readChunk(PluginCall call) {
    String path = call.getString("path");
    Integer offObj = call.getInt("offset");
    Integer lenObj = call.getInt("len");
    if (path == null || offObj == null || lenObj == null) {
      call.reject("arg", "path/offset/len wajib ada");
      return;
    }
    if (!issued.contains(path)) {
      call.reject("forbidden", "Berkas tidak dikenal (hanya hasil kamera plugin ini).");
      return;
    }
    final int off = Math.max(0, offObj);
    final int len = Math.max(1, Math.min(lenObj, CHUNK_MAX));
    try {
      File f = new File(path);
      if (!f.exists()) { call.reject("gone", "Berkas sudah tidak ada."); return; }
      long size = f.length();
      if (off >= size) {
        JSObject r = new JSObject();
        r.put("b64", "");
        r.put("eof", true);
        call.resolve(r);
        return;
      }
      int n = (int) Math.min(len, size - off);
      byte[] buf = new byte[n];
      try (RandomAccessFile raf = new RandomAccessFile(f, "r")) {
        raf.seek(off);
        raf.readFully(buf);
      }
      JSObject r = new JSObject();
      r.put("b64", Base64.encodeToString(buf, Base64.NO_WRAP));
      r.put("eof", off + n >= size);
      call.resolve(r);
    } catch (Throwable t) {
      call.reject("error", "Baca berkas gagal: " + safeMsg(t));
    }
  }

  /** Hapus berkas hasil kamera (dipanggil JS setelah selesai dipakai). */
  @PluginMethod
  public void release(PluginCall call) {
    String path = call.getString("path");
    if (path == null) { call.reject("arg", "path wajib ada"); return; }
    if (!issued.contains(path)) { call.reject("forbidden", "Berkas tidak dikenal."); return; }
    issued.remove(path);
    io.execute(() -> {
      try { //noinspection ResultOfMethodCallIgnored
        new File(path).delete();
      } catch (Throwable ignored) { /* */ }
    });
    call.resolve();
  }

  // =====================================================================
  //  UTIL
  // =====================================================================

  /** Jalankan r di thread utama; bila sudah di utama, langsung jalan. */
  private void runMain(Runnable r) {
    android.app.Activity act = getActivity();
    if (act != null) act.runOnUiThread(r);
    else r.run();
  }

  private boolean Looper_notMain() {
    return android.os.Looper.myLooper() != android.os.Looper.getMainLooper();
  }

  /** Bantu kendali kamera: pastikan kamera hidup + di thread utama. */
  private void withCamera(PluginCall call, Consumer<Camera> body) {
    runMain(() -> {
      if (camera == null) { call.reject("error", "Kamera belum dibuka."); return; }
      try {
        body.accept(camera);
      } catch (Throwable t) {
        call.reject("error", safeMsg(t));
      }
    });
  }

  private static String safeMsg(Throwable t) {
    if (t == null) return "galat tak dikenal";
    String m = t.getMessage();
    return (m == null || m.isEmpty()) ? t.getClass().getSimpleName() : m;
  }
}
