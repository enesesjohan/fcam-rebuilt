package id.lazismu.sekolahlens;

import android.Manifest;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.webkit.CookieManager;
import androidx.core.app.ActivityCompat;
import androidx.core.content.ContextCompat;
import com.getcapacitor.BridgeActivity;
import id.lazismu.sekolahlens.nativecam.NativeCamPlugin;

// R74: jembatan native utk konektivitas & kamera —
//  (a) cookie pihak ketiga: sesi worker = cookie lintas origin dari
//      https://localhost -> WebView wajib mengizinkannya;
//  (b) izin runtime kamera/mikrofon diminta di awal.
// R76: registerPlugin(NativeCamPlugin) — kamera full native (CameraX):
//  jepret foto, rekam video MP4, pratinjau overlay, lampu/zoom/fokus/EV.
//  WAJIB dipanggil SEBELUM super.onCreate() (bridge memuat plugin di sana).
public class MainActivity extends BridgeActivity {
  private static final int REQ_PERMS = 7401;

  @Override
  public void onCreate(Bundle savedInstanceState) {
    registerPlugin(NativeCamPlugin.class); // R76 — sebelum super.onCreate!
    super.onCreate(savedInstanceState);
    hookWebview();
    mintPermissions();
  }

  @Override
  public void onResume() {
    super.onResume();
    hookWebview(); // jaga-jaga: bridge pasti sudah siap di sini
  }

  private void hookWebview() {
    try {
      if (this.bridge == null || this.bridge.getWebView() == null) return;
      CookieManager cm = CookieManager.getInstance();
      cm.setAcceptCookie(true);
      cm.setAcceptThirdPartyCookies(this.bridge.getWebView(), true); // R74(a)
    } catch (Throwable t) { /* jangan pernah crash karena hook */ }
  }

  private void mintPermissions() {
    String[] perms = { Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO };
    boolean perlu = false;
    for (String p : perms) if (ContextCompat.checkSelfPermission(this, p) != PackageManager.PERMISSION_GRANTED) perlu = true;
    if (perlu) ActivityCompat.requestPermissions(this, perms, REQ_PERMS); // R74(b)
  }
}
