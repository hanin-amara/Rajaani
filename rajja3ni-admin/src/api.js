import { mock } from './mock.js';

export const USE_MOCK = import.meta.env.VITE_USE_MOCK === 'true';
const BASE = (import.meta.env.VITE_API_URL || 'http://127.0.0.1:8000').replace(/\/$/, '');
const KEY = 'rajja3ni_admin_session';

export class ApiError extends Error {
  constructor(message, status) {
    super(message);
    this.status = status;
  }
}

// ---------- session ----------
export const getSession = () => {
  try {
    const s = JSON.parse(localStorage.getItem(KEY));
    // A demo session must never be reused against the real API (and vice versa).
    if (!s || s.mock !== USE_MOCK) return null;
    return s;
  } catch {
    return null;
  }
};
const saveSession = (s) => localStorage.setItem(KEY, JSON.stringify({ ...s, mock: USE_MOCK }));
export const logout = () => localStorage.removeItem(KEY);

// When the server definitively refuses our tokens, go back to the login page.
const expireSession = () => {
  logout();
  window.dispatchEvent(new Event('rajja3ni-session-expired'));
};

// ---------- http ----------
async function refreshAccess() {
  const s = getSession();
  if (!s?.refresh) throw new ApiError('Session expirée', 401);
  const res = await fetch(`${BASE}/api/auth/token/refresh/`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ refresh: s.refresh }),
  });
  if (!res.ok) throw new ApiError('Session expirée', 401);
  const data = await res.json();
  saveSession({ ...s, access: data.access });
  return data.access;
}

async function request(path, { method = 'GET', body, params } = {}, retry = true) {
  const s = getSession();
  const url = new URL(BASE + path);
  Object.entries(params || {}).forEach(([k, v]) => {
    if (v !== '' && v !== undefined && v !== null) url.searchParams.set(k, v);
  });
  let res;
  try {
    res = await fetch(url, {
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(s?.access ? { Authorization: `Bearer ${s.access}` } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    });
  } catch {
    throw new ApiError('Serveur injoignable. Vérifiez que le backend est démarré.', 0);
  }
  if (res.status === 401 && retry && s?.refresh) {
    try {
      await refreshAccess();
    } catch {
      expireSession();
      throw new ApiError('Session expirée. Veuillez vous reconnecter.', 401);
    }
    return request(path, { method, body, params }, false);
  }
  if (res.status === 401 && s) {
    expireSession();
    throw new ApiError('Session expirée. Veuillez vous reconnecter.', 401);
  }
  if (res.status === 204) return null;
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new ApiError(data.detail || data.message || 'Une erreur est survenue.', res.status);
  }
  return data;
}

const list = (data) => (Array.isArray(data) ? data : data?.results ?? []);

// ---------- public API ----------
export async function login(email, password) {
  const data = USE_MOCK
    ? await mock.login(email)
    : await request('/api/auth/login/', { method: 'POST', body: { email, password } }, false);

  saveSession({
    access: data.tokens?.access,
    refresh: data.tokens?.refresh,
    name: data.user?.full_name || 'Administrateur',
    email: data.user?.email || email,
  });

  // Only staff accounts may enter: the admin endpoints answer 403 otherwise.
  try {
    await getStats();
  } catch (e) {
    logout();
    if (e.status === 403) throw new ApiError('Accès réservé aux administrateurs.', 403);
    throw e;
  }
  return getSession();
}

export const getStats = () => (USE_MOCK ? mock.stats() : request('/api/admin/stats/'));

export const getUsers = async (params) =>
  USE_MOCK ? mock.users(params) : list(await request('/api/admin/users/', { params }));

export const setUserActive = (id, is_active) =>
  USE_MOCK
    ? mock.setUserActive(id, is_active)
    : request(`/api/admin/users/${id}/`, { method: 'PATCH', body: { is_active } });

export const deleteUser = (id) =>
  USE_MOCK ? mock.deleteUser(id) : request(`/api/admin/users/${id}/`, { method: 'DELETE' });

export const getItems = async (params) =>
  USE_MOCK ? mock.items(params) : list(await request('/api/admin/items/', { params }));

export const deleteItem = (id) =>
  USE_MOCK ? mock.deleteItem(id) : request(`/api/admin/items/${id}/`, { method: 'DELETE' });