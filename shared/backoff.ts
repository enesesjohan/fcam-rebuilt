export const MAX_ATTEMPTS = 12;
/** Backoff eksponensial dengan jitter ±25%, maksimum 15 menit. */
export function backoffMs(attempt: number, rand: () => number = Math.random): number {
  const base = 5000 * 2 ** Math.max(0, Math.min(attempt - 1, 10));
  return Math.round(Math.min(base, 15 * 60_000) * (0.75 + rand() * 0.5));
}
