export interface CapInfo {
  secure: boolean;
  standalone: boolean;
  swActive: boolean;
  opfs: boolean;
  persisted: boolean | null;
  usage: number | null;
  quota: number | null;
}

export async function collectCaps(): Promise<CapInfo> {
  let opfs = false;
  try { opfs = !!navigator.storage?.getDirectory && !!(await navigator.storage.getDirectory()); } catch { opfs = false; }
  let persisted: boolean | null = null;
  try { persisted = (await navigator.storage?.persisted?.()) ?? null; } catch { persisted = null; }
  let usage: number | null = null;
  let quota: number | null = null;
  try { const e = await navigator.storage?.estimate?.(); usage = e?.usage ?? null; quota = e?.quota ?? null; } catch { /* */ }
  return {
    secure: window.isSecureContext,
    standalone: matchMedia('(display-mode: standalone)').matches || (navigator as any).standalone === true,
    swActive: !!navigator.serviceWorker?.controller,
    opfs, persisted, usage, quota,
  };
}

export interface CamProbe {
  facing: string; label: string; resolution: string;
  torch: boolean; zoom: string; focus: string; fps: string; error?: string;
}

/** Buka tiap kamera sebentar (depan & belakang) lalu baca kapabilitas aslinya. */
export async function probeCameras(): Promise<CamProbe[]> {
  const out: CamProbe[] = [];
  for (const facing of ['environment', 'user'] as const) {
    const label = `Kamera ${facing === 'user' ? 'depan' : 'belakang'}`;
    try {
      const s = await navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: facing } }, audio: false });
      const t = s.getVideoTracks()[0];
      const st = t.getSettings();
      const caps = (t.getCapabilities?.() ?? {}) as any;
      out.push({
        facing: st.facingMode ?? facing,
        label: t.label || label,
        resolution: st.width && st.height ? `${st.width}×${st.height}` : 'tidak dilaporkan',
        torch: !!caps.torch,
        zoom: caps.zoom ? `${caps.zoom.min}× – ${caps.zoom.max}×` : 'tidak didukung',
        focus: Array.isArray(caps.focusMode) && caps.focusMode.length ? caps.focusMode.join(', ') : 'otomatis saja',
        fps: caps.frameRate?.max ? `hingga ${Math.round(caps.frameRate.max)} fps` : 'tidak dilaporkan',
      });
      s.getTracks().forEach((x) => x.stop());
    } catch (e: any) {
      out.push({
        facing, label, resolution: '—', torch: false, zoom: '—', focus: '—', fps: '—',
        error: e?.name === 'NotAllowedError' ? 'izin kamera ditolak' : 'tidak dapat dibuka',
      });
    }
  }
  return out;
}

export interface SysInfo {
  platform: string;
  osVersion: string;
  browser: string;
  model: string;
  architecture: string;
  cpuCores: number | null;
  ramGB: number | null;
  screenLogical: string;
  screenPhysical: string;
  dpr: number;
  apiLevel: number;
  cameras: CamProbe[];
}

export const API_LEVEL_TEXT = [
  '0/4 — tidak layak (butuh HTTPS)',
  '1/4 — dapat dipasang sebagai aplikasi',
  '2/4 — siap offline',
  '3/4 — penyimpanan kuat (OPFS)',
  '4/4 — kamera lanjutan (zoom/lampu tersedia)',
];

/** Informasi sistem untuk laporan kendala staf. Hanya data NYATA — chipset & RAM pasti
 *  memang tidak dibocorkan browser mana pun (demi keamanan); kami tidak mengarang. */
export async function collectSysInfo(): Promise<SysInfo> {
  const ua = navigator.userAgent;
  const uad: any = (navigator as any).userAgentData;
  let platform = 'Tidak diketahui';
  let osVersion = '';
  let model = '(tidak dibocorkan browser)';
  let architecture = '(tidak dibocorkan browser)';
  let browser = '';
  try {
    if (uad?.getHighEntropyValues) {
      const he = await uad.getHighEntropyValues(['platform', 'platformVersion', 'architecture', 'bitness', 'model', 'fullVersionList']);
      if (he.platform) platform = he.platform;
      if (he.platformVersion) osVersion = `${platform} ${String(he.platformVersion).split('.')[0]}`;
      if (he.model) model = he.model;
      if (he.architecture) architecture = `${he.architecture}${he.bitness ? ` (${he.bitness}-bit)` : ''}`;
      const br = (he.fullVersionList ?? []).find((b: any) => b.brand && !/not.?a.?brand/i.test(b.brand));
      if (br) browser = `${br.brand} ${br.version}`;
    }
  } catch { /* gunakan fallback UA */ }
  if (!osVersion) {
    if (/iPhone|iPad|iPod/.test(ua)) {
      platform = 'iOS';
      const m = ua.match(/OS (\d+)[_.](\d+)/);
      osVersion = `iOS ${m ? `${m[1]}.${m[2]}` : '(versi tidak terbaca)'}`;
      model = 'iPhone/iPad (model tidak dibocorkan iOS)';
    } else if (/Android/.test(ua)) {
      platform = 'Android';
      const m = ua.match(/Android (\d+(\.\d+)?)/);
      osVersion = `Android ${m ? m[1] : '(versi tidak terbaca)'}`;
    }
  }
  if (!browser) {
    const m = ua.match(/(?:Firefox|Chrome|CriOS|Safari)\/(\d+)/);
    const name = ua.includes('Firefox') ? 'Firefox' : /CriOS|iPhone|iPad/.test(ua) ? 'Safari/Chrome iOS' : 'Chrome';
    browser = m ? `${name} ${m[1]}` : name;
  }
  const cores = navigator.hardwareConcurrency || null;
  const ram = (navigator as any).deviceMemory ?? null;
  const dpr = window.devicePixelRatio || 1;
  const cameras = await probeCameras();
  const advanced = cameras.some((c) => c.torch || (c.zoom && c.zoom !== 'tidak didukung' && c.zoom !== '—'));
  let apiLevel = 0;
  if (window.isSecureContext) apiLevel++;
  if (navigator.serviceWorker?.controller) apiLevel++;
  try { if (await navigator.storage?.getDirectory?.()) apiLevel++; } catch { /* */ }
  if (advanced) apiLevel++;
  return {
    platform, osVersion, browser, model, architecture,
    cpuCores: cores, ramGB: ram,
    screenLogical: `${screen.width}×${screen.height}`,
    screenPhysical: `${Math.round(screen.width * dpr)}×${Math.round(screen.height * dpr)}`,
    dpr, apiLevel, cameras,
  };
}

export interface CamProbeResult { width: number; height: number; torch: boolean; facing: string | null }

export async function probeCamera(facing: 'environment' | 'user' = 'environment'): Promise<CamProbeResult> {
  if (!navigator.mediaDevices?.getUserMedia || !window.isSecureContext) throw new Error('Kamera memerlukan HTTPS dan browser modern.');
  const s = await navigator.mediaDevices.getUserMedia({ video: { facingMode: { ideal: facing } }, audio: false });
  try {
    const t = s.getVideoTracks()[0];
    const st = t.getSettings();
    const cap = (t.getCapabilities?.() ?? {}) as { torch?: boolean };
    return { width: st.width ?? 0, height: st.height ?? 0, torch: !!cap.torch, facing: st.facingMode ?? null };
  } finally {
    s.getTracks().forEach((t) => t.stop());
  }
}
