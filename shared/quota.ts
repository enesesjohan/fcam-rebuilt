export const QUOTA_BYTES = 1_000_000_000; // 1 GB default per workspace (desimal)
export const canReserve = (used: number, reserved: number, req: number, quota = QUOTA_BYTES) =>
  Number.isInteger(req) && req > 0 && used + reserved + req <= quota;
export const availableBytes = (used: number, reserved: number, quota = QUOTA_BYTES) =>
  Math.max(0, quota - used - reserved);
export function formatBytes(n: number): string {
  if (n < 1000) return `${n} B`;
  if (n < 1e6) return `${(n / 1e3).toFixed(1)} KB`;
  if (n < 1e9) return `${(n / 1e6).toFixed(1)} MB`;
  return `${(n / 1e9).toFixed(2)} GB`;
}
