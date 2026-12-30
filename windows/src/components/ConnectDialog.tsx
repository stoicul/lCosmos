import { useState, type FormEvent, type ReactNode } from 'react';
import { invoke } from '@tauri-apps/api/core';
import { AlertTriangle, Loader2, ShieldCheck } from 'lucide-react';
import { Dialog } from './Dialog';
import { toError, type HostInfo, type HostProfile, type RemoteError } from '../lib/types';

interface Props {
  /** A saved machine to edit or sign in to, or null for a new one. */
  profile: HostProfile | null;
  error?: RemoteError;
  onClose: () => void;
  onConnected: (profile: HostProfile, host: HostInfo) => void;
}

const EMPTY: Omit<HostProfile, 'id'> = { name: '', kind: 'ssh', host: '', user: '', port: null, key_file: '', https: false };

function Field({ label, hint, children }: { label: string; hint?: string; children: ReactNode }) {
  return (
    <label className="block">
      <span className="block text-[11px] font-semibold text-zinc-400 mb-1">{label}</span>
      {children}
      {hint && <span className="block text-[11px] text-zinc-500 mt-1">{hint}</span>}
    </label>
  );
}

export function ConnectDialog({ profile, error: initialError, onClose, onConnected }: Props) {
  const [form, setForm] = useState<HostProfile>(() => profile ?? { ...EMPTY, id: crypto.randomUUID() });
  const [secret, setSecret] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<RemoteError | undefined>(initialError?.kind === 'hostkey' ? undefined : initialError);
  const [fingerprint, setFingerprint] = useState<string | null>(null);

  const set = (patch: Partial<HostProfile>) => {
    setForm(f => ({ ...f, ...patch }));
    setFingerprint(null);
    setError(undefined);
  };
  const ssh = form.kind === 'ssh';

  const connect = async (trust: boolean) => {
    const clean = { ...form, host: form.host.trim(), user: form.user.trim(), name: form.name.trim(), key_file: form.key_file.trim().replace(/^"|"$/g, '') };
    setBusy(true);
    setError(undefined);
    try {
      if (trust) await invoke('trust_host_key', { id: clean.id });
      const host = await invoke<HostInfo>('connect_host', { profile: clean, secret: secret || null });
      onConnected(clean, host);
      return;
    } catch (e) {
      let err = toError(e);
      setFingerprint(null);
      if (err.kind === 'hostkey' && !trust) {
        try {
          setFingerprint((await invoke<{ fingerprint: string }>('fetch_host_key', { profile: clean })).fingerprint);
          setBusy(false);
          return;
        } catch (e2) {
          err = toError(e2);
        }
      }
      setError(err);
    }
    setBusy(false);
  };

  const submit = (e: FormEvent) => {
    e.preventDefault();
    if (!busy) connect(fingerprint !== null);
  };

  return (
    <Dialog title={profile ? `Connect to ${profile.name || profile.host}` : 'Connect to a server'} onClose={onClose} width="w-[460px]">
      <form onSubmit={submit} className="space-y-3.5">
        <div role="radiogroup" aria-label="Connection type" className="grid grid-cols-2 gap-2">
          {([['ssh', 'SSH tunnel', 'Encrypted. Can also open remote ports here.'], ['winrm', 'WinRM', 'PowerShell Remoting, common in Windows domains.']] as const).map(([kind, title, text]) => (
            <button
              key={kind}
              type="button"
              role="radio"
              aria-checked={form.kind === kind}
              onClick={() => set({ kind, port: null })}
              className={`text-left p-2.5 rounded-lg border transition-colors ${form.kind === kind ? 'border-teal-500/60 bg-teal-500/10' : 'border-white/[0.08] hover:bg-white/[0.04]'}`}
            >
              <span className="block text-xs font-semibold text-white">{title}</span>
              <span className="block text-[11px] text-zinc-400 mt-0.5">{text}</span>
            </button>
          ))}
        </div>

        <div className="grid grid-cols-[1fr_90px] gap-2">
          <Field label="Host">
            <input className="input" required autoFocus={!profile} value={form.host} placeholder={ssh ? 'server.example.com or SSH alias' : 'server.example.com'} spellCheck={false} onChange={e => set({ host: e.target.value })} />
          </Field>
          <Field label="Port">
            <input className="input" type="number" min={1} max={65535} value={form.port ?? ''} placeholder={ssh ? '22' : form.https ? '5986' : '5985'} onChange={e => set({ port: e.target.value ? Number(e.target.value) : null })} />
          </Field>
        </div>

        <div className="grid grid-cols-2 gap-2">
          <Field label="User">
            <input className="input" value={form.user} placeholder={ssh ? 'Administrator' : 'DOMAIN\\user'} spellCheck={false} autoComplete="off" onChange={e => set({ user: e.target.value })} />
          </Field>
          <Field label={ssh ? 'Password or key passphrase' : 'Password'}>
            <input className="input" type="password" value={secret} autoFocus={!!profile} autoComplete="off" onChange={e => { setSecret(e.target.value); setError(undefined); }} />
          </Field>
        </div>
        <p className="text-[11px] text-zinc-500 !mt-1.5">
          {ssh ? 'Leave the password empty to use your SSH keys or agent.' : 'Leave both empty to use your current Windows account.'} It is kept in memory until you disconnect and never saved.
        </p>

        {ssh ? (
          <Field label="Key file (optional)">
            <input className="input" value={form.key_file} placeholder="C:\Users\you\.ssh\id_ed25519" spellCheck={false} onChange={e => set({ key_file: e.target.value })} />
          </Field>
        ) : (
          <label className="flex items-center gap-2 text-xs text-zinc-300 cursor-pointer">
            <input type="checkbox" className="checkbox" checked={form.https} onChange={e => set({ https: e.target.checked })} /> Use HTTPS
          </label>
        )}

        <Field label="Name (optional)">
          <input className="input" value={form.name} placeholder={form.host || 'Production web server'} onChange={e => setForm(f => ({ ...f, name: e.target.value }))} />
        </Field>

        {fingerprint && (
          <div className="p-3 rounded-lg border border-amber-500/30 bg-amber-500/[0.07] text-xs">
            <div className="flex items-center gap-2 font-semibold text-amber-300"><ShieldCheck size={14} /> First connection to this server</div>
            <p className="text-zinc-300 mt-1.5">Check that this matches the server's key fingerprint before you trust it:</p>
            <code className="block mt-1.5 font-mono text-[11px] text-white break-all select-all">{fingerprint}</code>
          </div>
        )}
        {error && (
          <p role="alert" className="flex gap-2 p-3 rounded-lg border border-red-500/30 bg-red-500/[0.08] text-xs text-red-200 select-text break-words">
            <AlertTriangle size={14} className="shrink-0 mt-0.5 text-red-400" /> <span className="min-w-0">{error.message}</span>
          </p>
        )}

        <details className="text-[11px] text-zinc-400">
          <summary className="cursor-pointer hover:text-zinc-200">What does the server need?</summary>
          <p className="mt-1.5 leading-relaxed">
            {ssh
              ? 'Windows with the OpenSSH Server optional feature running. Nothing else is installed on it. Sign in as an administrator to see and stop every process.'
              : 'PowerShell Remoting enabled (Enable-PSRemoting). Outside a domain, this PC must also list the server in TrustedHosts, or use HTTPS. Sign in as an administrator to see and stop every process.'}
          </p>
        </details>

        <div className="flex justify-end gap-2 pt-1">
          <button type="button" onClick={onClose} className="btn-quiet">Cancel</button>
          <button type="submit" disabled={busy || !form.host.trim()} className="btn-solid flex items-center gap-1.5">
            {busy && <Loader2 size={13} className="animate-spin" />}
            {busy ? 'Connecting…' : fingerprint ? 'Trust and connect' : 'Connect'}
          </button>
        </div>
      </form>
    </Dialog>
  );
}
