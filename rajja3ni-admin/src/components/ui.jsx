import { createContext, useCallback, useContext, useEffect, useState } from 'react';

/* ---------- icons (stroke style) ---------- */
const PATHS = {
  grid: 'M3 3h7v7H3zM14 3h7v7h-7zM14 14h7v7h-7zM3 14h7v7H3z',
  users: 'M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM22 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75',
  box: 'M21 8l-9-5-9 5v8l9 5 9-5zM3.3 7.5L12 12.5l8.7-5M12 22V12.5',
  search: 'M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16zM21 21l-4.3-4.3',
  trash: 'M3 6h18M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6',
  eye: 'M1 12s4-7 11-7 11 7 11 7-4 7-11 7S1 12 1 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z',
  logout: 'M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9',
  check: 'M20 6L9 17l-5-5',
  x: 'M18 6L6 18M6 6l12 12',
  ban: 'M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM4.9 4.9l14.2 14.2',
  pin: 'M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0 1 18 0zM12 13a3 3 0 1 0 0-6 3 3 0 0 0 0 6z',
  trend: 'M23 6l-9.5 9.5-5-5L1 18M17 6h6v6',
  inbox: 'M22 12h-6l-2 3h-4l-2-3H2M5.5 5.1L2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.5-6.9A2 2 0 0 0 16.8 4H7.2a2 2 0 0 0-1.7 1.1z',
};
export const Icon = ({ name, size = 18, stroke = 2 }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor"
       strokeWidth={stroke} strokeLinecap="round" strokeLinejoin="round">
    <path d={PATHS[name]} />
  </svg>
);

/* ---------- brand ---------- */
export const BrandMark = ({ size = 34, color = '#f3625e', hole = '#1b1a2e' }) => (
  <svg width={size} height={size} viewBox="0 0 100 100">
    <path d="M50 96C18 62 12 46 12 38a38 38 0 0 1 76 0c0 8-6 24-38 58z" fill={color} />
    <path d="M65.15 30.28A17 17 0 1 1 47.34 21.21" fill="none" stroke={hole} strokeWidth="6.5" strokeLinecap="round" />
    <path d="M72 29L64 22.5L61.5 35z" fill={hole} />
  </svg>
);
export const Wordmark = () => (
  <>Rajja<b>3</b>ni</>
);

/* ---------- small bits ---------- */
export const Avatar = ({ name = '?', size = 38 }) => (
  <div className="avatar" style={{ width: size, height: size, fontSize: size * 0.42 }}>
    {name.trim()[0]?.toUpperCase() || '?'}
  </div>
);

export const StatusPill = ({ status }) =>
  status === 'perdu' ? <span className="pill lost">Perdu</span> : <span className="pill found">Trouvé</span>;

export const Spinner = () => <div className="center"><div className="spinner" /></div>;

export const Empty = ({ title, text }) => (
  <div className="empty">
    <div className="bubble"><Icon name="inbox" size={30} /></div>
    <h3 style={{ color: 'var(--ink)', marginBottom: 4 }}>{title}</h3>
    <p>{text}</p>
  </div>
);

export const fmtDate = (iso) =>
  new Date(iso).toLocaleDateString('fr-FR', { day: '2-digit', month: 'short', year: 'numeric' });

/* ---------- modal ---------- */
export function Modal({ children, onClose }) {
  useEffect(() => {
    const h = (e) => e.key === 'Escape' && onClose();
    window.addEventListener('keydown', h);
    return () => window.removeEventListener('keydown', h);
  }, [onClose]);
  return (
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className="modal">{children}</div>
    </div>
  );
}

export function Confirm({ title, text, confirmLabel = 'Supprimer', onConfirm, onClose, busy }) {
  return (
    <Modal onClose={onClose}>
      <h2>{title}</h2>
      <p style={{ color: 'var(--muted)', marginTop: 8, lineHeight: 1.5 }}>{text}</p>
      <div className="modal-actions">
        <button className="btn btn-ghost" onClick={onClose}>Annuler</button>
        <button className="btn btn-danger" onClick={onConfirm} disabled={busy}>
          {busy ? '…' : confirmLabel}
        </button>
      </div>
    </Modal>
  );
}

/* ---------- toasts ---------- */
const ToastCtx = createContext(() => {});
export const useToast = () => useContext(ToastCtx);
export function ToastProvider({ children }) {
  const [list, setList] = useState([]);
  const push = useCallback((msg, err = false) => {
    const id = Math.random();
    setList((l) => [...l, { id, msg, err }]);
    setTimeout(() => setList((l) => l.filter((t) => t.id !== id)), 3200);
  }, []);
  return (
    <ToastCtx.Provider value={push}>
      {children}
      <div className="toasts">
        {list.map((t) => (
          <div key={t.id} className={'toast' + (t.err ? ' err' : '')}>{t.msg}</div>
        ))}
      </div>
    </ToastCtx.Provider>
  );
}

/* ---------- data loading hook ---------- */
export function useAsync(fn, deps) {
  const [state, set] = useState({ loading: true, data: null, error: null });
  const [tick, setTick] = useState(0);
  useEffect(() => {
    let alive = true;
    set((s) => ({ ...s, loading: true, error: null }));
    fn()
      .then((data) => alive && set({ loading: false, data, error: null }))
      .catch((error) => alive && set({ loading: false, data: null, error }));
    return () => { alive = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [...deps, tick]);
  return { ...state, reload: () => setTick((t) => t + 1) };
}
