import { useEffect, useState } from 'react';
import { NavLink, Navigate, Route, Routes } from 'react-router-dom';
import { getSession, logout } from './api.js';
import { Avatar, BrandMark, Icon, ToastProvider, Wordmark } from './components/ui.jsx';
import Dashboard from './pages/Dashboard.jsx';
import Items from './pages/Items.jsx';
import Login from './pages/Login.jsx';
import Users from './pages/Users.jsx';

function Shell({ session, onLogout }) {
  return (
    <div className="shell">
      <aside className="sidebar">
        <div className="brand">
          <BrandMark size={34} hole="#1b1a2e" />
          <span><Wordmark /></span>
        </div>
        <nav className="nav">
          <NavLink to="/" end><Icon name="grid" /><span>Tableau de bord</span></NavLink>
          <NavLink to="/utilisateurs"><Icon name="users" /><span>Utilisateurs</span></NavLink>
          <NavLink to="/publications"><Icon name="box" /><span>Publications</span></NavLink>
        </nav>
        <div className="side-foot">
          <Avatar name={session.name} size={36} />
          <div className="who">
            <strong>{session.name}</strong>
            <span>Administrateur</span>
          </div>
          <button onClick={onLogout} title="Se déconnecter"><Icon name="logout" /></button>
        </div>
      </aside>
      <main className="main">
        <Routes>
          <Route path="/" element={<Dashboard session={session} />} />
          <Route path="/utilisateurs" element={<Users />} />
          <Route path="/publications" element={<Items />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </main>
    </div>
  );
}

export default function App() {
  const [session, setSession] = useState(getSession());

  useEffect(() => {
    const onExpired = () => setSession(null);
    window.addEventListener('rajja3ni-session-expired', onExpired);
    return () => window.removeEventListener('rajja3ni-session-expired', onExpired);
  }, []);

  const handleLogout = () => {
    logout();
    setSession(null);
  };

  return (
    <ToastProvider>
      {session ? (
        <Shell session={session} onLogout={handleLogout} />
      ) : (
        <Login onLogin={setSession} />
      )}
    </ToastProvider>
  );
}