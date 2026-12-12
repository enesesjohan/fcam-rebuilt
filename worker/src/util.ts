import type { Env } from './env';

export const now = () => Date.now();
export const uuid = () => crypto.randomUUID();

export function randomHex(bytes: number): string {
  const b = crypto.getRandomValues(new Uint8Array(bytes));
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
}
export function fromHex(h: string): Uint8Array {
  return new Uint8Array((h.match(/../g) ?? []).map((x) => parseInt(x, 16)));
}
export function toHex(u: Uint8Array): string {
  return Array.from(u, (x) => x.toString(16).padStart(2, '0')).join('');
}
export async function sha256Hex(s: string): Promise<string> {
  return toHex(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s))));
}
export function safeEqual(a: string, b: string): boolean {
  const ea = new TextEncoder().encode(a);
  const eb = new TextEncoder().encode(b);
  if (ea.length !== eb.length) return false;
  let d = 0;
  for (let i = 0; i < ea.length; i++) d |= ea[i] ^ eb[i];
  return d === 0;
}

export class HttpError extends Error {
  constructor(
    public status: number,
    public code: string,
    message: string,
    public extra: Record<string, unknown> = {},
    public headers: Record<string, string> = {},
  ) { super(message); }
}

export interface Ctx { req: Request; env: Env; ctx: ExecutionContext; url: URL; params: Record<string, string> }
export interface Route { method: string; pattern: RegExp; handler: (c: Ctx) => Promise<Response> }

export const route = (method: string, path: string, handler: (c: Ctx) => Promise<Response>): Route => ({
  method,
  pattern: new RegExp('^' + path.replace(/:([A-Za-z_]+)/g, (_s, name) => `(?<${name}>[^/]+)`) + '/?$'),
  handler,
});

export function json(data: unknown, status = 200, headers: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(data), { status, headers: { 'content-type': 'application/json; charset=utf-8', ...headers } });
}

export async function readJson<T>(req: Request): Promise<T> {
  const len = Number(req.headers.get('content-length') ?? '0');
  if (len > 200_000) throw new HttpError(413, 'payload_too_large', 'Permintaan terlalu besar.');
  try { return (await req.json()) as T; } catch { throw new HttpError(400, 'bad_json', 'Isi permintaan bukan JSON yang valid.'); }
}

export async function audit(env: Env, accountId: string | null, type: string, detail?: string) {
  try {
    await env.DB.prepare('INSERT INTO audit_events(account_id,type,at,detail) VALUES(?1,?2,?3,?4)')
      .bind(accountId, type, now(), detail ?? null).run();
  } catch { /* audit tidak boleh menjatuhkan permintaan utama */ }
}
