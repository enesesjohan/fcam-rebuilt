type Kind = 'info' | 'ok' | 'err';
export interface ToastItem { id: number; msg: string; kind: Kind }
let items: ToastItem[] = [];
let n = 0;
const subs = new Set<() => void>();
// R70: antrean toast yang jujur — pesan identik yang berulang (mis. deretan
// error "tidak terhubung" saat offline) TIDAK menumpuk: entri yang lama cukup
// diperpanjang umurnya. Tumpukan juga dibatasi MAX_STACK — bila kebanjiran,
// toast terlama terdorong keluar lebih dulu, bukan menutupi layar.
const MAX_STACK = 4;
const timers = new Map<number, ReturnType<typeof setTimeout>>();
function dismiss(id: number) {
  items = items.filter((i) => i.id !== id);
  const t = timers.get(id);
  if (t) { clearTimeout(t); timers.delete(id); }
  subs.forEach((f) => f());
}
export function toast(msg: string, kind: Kind = 'info', ms = 3200) {
  const twin = items.find((i) => i.msg === msg && i.kind === kind);
  if (twin) {
    // Kembar persis — perpanjang yang sudah tampil, jangan tumpuk (R70).
    const t = timers.get(twin.id);
    if (t) clearTimeout(t);
    timers.set(twin.id, setTimeout(() => dismiss(twin.id), ms));
    return;
  }
  if (items.length >= MAX_STACK) dismiss(items[0].id);
  const id = ++n;
  items = [...items, { id, msg, kind }];
  timers.set(id, setTimeout(() => dismiss(id), ms));
  subs.forEach((f) => f());
}
export const subscribeToasts = (f: () => void) => { subs.add(f); return () => { subs.delete(f); }; };
export const getToasts = () => items;
