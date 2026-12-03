// R17 - pembungkus entry worker (dibuat otomatis oleh scripts/r17/r17_patch.mjs)
import orig from './index';
import { handleShareEntry, r17Wants } from './share';

export default {
  async fetch(req: Request, env: unknown, ctx: unknown): Promise<Response> {
    try {
      if (r17Wants(new URL(req.url).pathname)) {
        const r = await handleShareEntry(req, env as any, ctx);
        if (r) return r;
      }
    } catch (e) {
      return new Response('R17 wrapper error: ' + String((e as Error)?.message || e), { status: 500 });
    }
    return (orig as any).fetch(req, env, ctx);
  },
  async scheduled(controller: unknown, env: unknown, ctx: unknown): Promise<void> {
    return (orig as any).scheduled(controller, env, ctx);
  },
} as any;
