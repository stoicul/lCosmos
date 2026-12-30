import { useEffect, useRef, type ReactNode } from 'react';

interface Props {
  title: string;
  onClose: () => void;
  width?: string;
  children: ReactNode;
}

/** A modal built on the browser's own dialog, which traps focus and closes on Esc. */
export function Dialog({ title, onClose, width = 'w-[420px]', children }: Props) {
  const ref = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    const el = ref.current;
    if (el && !el.open) el.showModal();
    return () => el?.close();
  }, []);

  return (
    <dialog
      ref={ref}
      aria-label={title}
      onCancel={e => { e.preventDefault(); onClose(); }}
      onKeyDown={e => e.stopPropagation()}
      onMouseDown={e => { if (e.target === ref.current) onClose(); }}
      className={`${width} max-h-[90vh] p-0 rounded-xl bg-[#161b27] border border-white/[0.12] shadow-2xl text-zinc-200 backdrop:bg-black/60`}
    >
      <div className="p-5">
        <h2 className="text-sm font-bold text-white mb-3">{title}</h2>
        {children}
      </div>
    </dialog>
  );
}
