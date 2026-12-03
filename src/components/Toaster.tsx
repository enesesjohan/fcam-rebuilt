import { useSyncExternalStore } from 'react';
import { getToasts, subscribeToasts } from '../lib/toast';

export function Toaster() {
  const items = useSyncExternalStore(subscribeToasts, getToasts);
  return (
    <div className="toast-wrap" role="status" aria-live="polite">
      {items.map((t) => <div key={t.id} className={`toast ${t.kind}`}>{t.msg}</div>)}
    </div>
  );
}
