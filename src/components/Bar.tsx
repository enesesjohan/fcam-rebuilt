import { ChevronLeft } from 'lucide-react';
import type { ReactNode } from 'react';

export function Bar({ title, onBack, right }: { title: string; onBack?: () => void; right?: ReactNode }) {
  return (
    <div className="bar">
      {onBack && <button className="icon-btn" onClick={onBack} aria-label="Kembali"><ChevronLeft size={24} /></button>}
      <h1>{title}</h1>
      {right}
    </div>
  );
}
