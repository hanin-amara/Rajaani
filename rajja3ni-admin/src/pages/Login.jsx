import { useState } from 'react';
import { USE_MOCK, login } from '../api.js';
import { BrandMark, Icon, Wordmark } from '../components/ui.jsx';

export default function Login({ onLogin }) {
  const [email, setEmail] = useState(USE_MOCK ? 'admin@rajja3ni.tn' : '');
  const [password, setPassword] = useState(USE_MOCK ? 'demo1234' : '');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  const submit = async (e) => {
    e.preventDefault();
    if (!email.trim() || !password) return setError('Veuillez remplir tous les champs.');
    setBusy(true);
    setError('');
    try {
      onLogin(await login(email.trim(), password));
    } catch (err) {
      setError(err.message || 'Connexion impossible.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="login">
      <div className="login-art">
        <div className="radar"><span /><span /><span /></div>
        <div className="brand" style={{ padding: 0, fontSize: 24 }}>
          <BrandMark size={42} hole="#1b1a2e" />
          <span><Wordmark /></span>
        </div>
        <div style={{ position: 'relative' }}>
          <h1>Supervisez la plateforme, en toute sérénité.</h1>
          <p>
            Gérez les utilisateurs, modérez les publications d'objets perdus et
            trouvés et suivez l'activité de Rajja3ni en un coup d'œil.
          </p>
        </div>
        <small style={{ color: 'rgba(255,255,255,.4)' }}>Espace réservé aux administrateurs</small>
      </div>

      <div className="login-form">
        <form className="login-box" onSubmit={submit}>
          <h2>Connexion</h2>
          <p>Accédez à votre espace d'administration.</p>
          {error && <div className="err-box">{error}</div>}

          <label className="lbl">Adresse e-mail</label>
          <input className="field" type="email" value={email} placeholder="admin@exemple.com"
                 onChange={(e) => setEmail(e.target.value)} />
          <div style={{ height: 16 }} />
          <label className="lbl">Mot de passe</label>
          <input className="field" type="password" value={password} placeholder="••••••••"
                 onChange={(e) => setPassword(e.target.value)} />
          <div style={{ height: 24 }} />
          <button className="btn btn-primary" style={{ width: '100%', justifyContent: 'center', height: 48 }} disabled={busy}>
            {busy ? 'Connexion…' : <>Se connecter <Icon name="check" size={16} /></>}
          </button>
          {USE_MOCK && (
            <div className="demo-tag">Mode démonstration : données fictives, aucun backend requis.</div>
          )}
        </form>
      </div>
    </div>
  );
}
