import { nameKey } from '../../shared/validation';
import type { ChildRec } from './types';

/**
 * Anak berikutnya yang belum difoto (mode berurutan). Fungsi murni — ada unit test.
 * - Lingkup: anak sekelas (bila className diisi) atau semua anak.
 * - Mulai dari anak SETELAH yang baru difoto; bila habis, putar ke awal; bila semua sudah difoto → null.
 */
export function nextChild(children: ChildRec[], shotKeys: Set<string>, afterKey: string | null, className?: string): ChildRec | null {
  const scope = children
    .filter((c) => !className || c.className === className)
    .sort((a, b) => a.name.localeCompare(b.name));
  const undone = scope.filter((c) => !shotKeys.has(nameKey(c.name)));
  if (undone.length === 0) return null;
  if (!afterKey) return undone[0];
  const idx = scope.findIndex((c) => nameKey(c.name) === afterKey);
  if (idx === -1) return undone[0];
  for (let i = idx + 1; i < scope.length; i++) if (!shotKeys.has(nameKey(scope[i].name))) return scope[i];
  for (let i = 0; i < idx; i++) if (!shotKeys.has(nameKey(scope[i].name))) return scope[i];
  return null;
}
