import { useCallback, useEffect, useState } from 'react';

/** Settings saved under the app's former name, LocalCosmos. Runs once, before the first read. */
function migrate() {
  if (localStorage.getItem('pcosmos_migrated')) return;
  const group = localStorage.getItem('localcosmos_group_by_app');
  if (group !== null) localStorage.setItem('pcosmos_group_by_app', group);
  try {
    // Negative numbers were PIDs of processes that are long gone.
    const ports = (JSON.parse(localStorage.getItem('localcosmos_favorites') ?? '[]') as number[]).filter(n => n > 0);
    if (ports.length) localStorage.setItem('pcosmos_favorites:local', JSON.stringify(ports.map(n => `port:${n}`)));
  } catch { /* unreadable old data is not worth stopping for */ }
  localStorage.setItem('pcosmos_migrated', '1');
}
migrate();

function read<T>(key: string, initial: T): T {
  try {
    const saved = localStorage.getItem(key);
    return saved === null ? initial : (JSON.parse(saved) as T);
  } catch {
    return initial;
  }
}

/** Like useState, but saved. The key may change, for example when switching machines. */
export function usePersistent<T>(name: string, initial: T) {
  const key = `pcosmos_${name}`;
  const [store, setStore] = useState(() => ({ key, value: read(key, initial) }));
  let current = store;
  if (store.key !== key) {
    current = { key, value: read(key, initial) };
    setStore(current);
  }
  const set = useCallback((next: T | ((prev: T) => T)) => {
    setStore(prev => {
      const base = prev.key === key ? prev.value : read(key, initial);
      const value = typeof next === 'function' ? (next as (p: T) => T)(base) : next;
      // A setter from before a switch must not bring the old machine's data back on screen.
      if (prev.key !== key) {
        localStorage.setItem(key, JSON.stringify(value));
        return prev;
      }
      return value === base ? prev : { key, value };
    });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key]);
  useEffect(() => {
    localStorage.setItem(store.key, JSON.stringify(store.value));
  }, [store]);
  return [current.value, set] as const;
}
