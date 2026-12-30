import { AlertTriangle } from 'lucide-react';
import { Dialog } from './Dialog';

export interface ConfirmRequest {
  title: string;
  body: string;
  /** The machine the action runs on. */
  machine: string;
  remote: boolean;
  warning?: string;
  action: string;
  run: () => void;
}

export function ConfirmDialog({ request, onClose }: { request: ConfirmRequest; onClose: () => void }) {
  return (
    <Dialog title={request.title} onClose={onClose}>
      <p className="text-xs text-zinc-300 leading-relaxed select-text break-words">{request.body}</p>
      <p className="text-xs text-zinc-400 mt-2">
        On <span className={`font-semibold ${request.remote ? 'text-violet-300' : 'text-teal-300'}`}>{request.machine}</span>
        {request.remote && ' (remote)'}
      </p>
      {request.warning && (
        <p className="mt-3 flex gap-2 text-xs text-amber-300 bg-amber-500/10 border border-amber-500/25 rounded-lg p-2.5">
          <AlertTriangle size={14} className="shrink-0 mt-0.5" /> {request.warning}
        </p>
      )}
      <div className="flex justify-end gap-2 mt-5">
        <button autoFocus onClick={onClose} className="btn-quiet">Cancel</button>
        <button onClick={() => { onClose(); request.run(); }} className="btn-danger">{request.action}</button>
      </div>
    </Dialog>
  );
}
