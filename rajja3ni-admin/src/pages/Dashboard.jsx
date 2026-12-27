import { getStats } from '../api.js';
import { Avatar, Icon, Spinner, StatusPill, fmtDate, useAsync } from '../components/ui.jsx';
import { Link } from 'react-router-dom';

const monthLabel = (m) =>
  new Date(m + '-01').toLocaleDateString('fr-FR', { month: 'short' }).replace('.', '');

function StatCard({ icon, tint, bg, value, label }) {
  return (
    <div className="card stat">
      <div className="ico" style={{ background: bg, color: tint }}><Icon name={icon} size={22} /></div>
      <div>
        <div className="num">{value}</div>
        <div className="cap">{label}</div>
      </div>
    </div>
  );
}

function MonthlyChart({ data }) {
  const W = 560, H = 210, P = { l: 28, b: 28, t: 10 };
  const max = Math.max(1, ...data.flatMap((d) => [d.lost, d.found]));
  const step = (W - P.l) / Math.max(data.length, 1);
  const bw = Math.min(22, step / 3);
  const y = (v) => H - P.b - (v / max) * (H - P.b - P.t);
  return (
    <svg viewBox={`0 0 ${W} ${H}`} width="100%" role="img" aria-label="Publications par mois">
      {[0, 0.5, 1].map((r) => (
        <g key={r}>
          <line x1={P.l} x2={W} y1={y(max * r)} y2={y(max * r)} stroke="#ebe4dc" strokeDasharray="3 4" />
          <text x={0} y={y(max * r) + 4} fontSize="10" fill="#9c98a8">{Math.round(max * r)}</text>
        </g>
      ))}
      {data.map((d, i) => {
        const cx = P.l + step * i + step / 2;
        return (
          <g key={d.month}>
            <rect x={cx - bw - 2} y={y(d.lost)} width={bw} height={H - P.b - y(d.lost)} rx="5" fill="#f3625e" />
            <rect x={cx + 2} y={y(d.found)} width={bw} height={H - P.b - y(d.found)} rx="5" fill="#2e9e7a" />
            <text x={cx} y={H - 8} fontSize="11" textAnchor="middle" fill="#6e6a7c">{monthLabel(d.month)}</text>
          </g>
        );
      })}
    </svg>
  );
}

function Donut({ lost, found, resolved, total }) {
  const R = 52, C = 2 * Math.PI * R;
  const lostLen = total ? (lost / total) * C : 0;
  const foundLen = total ? (found / total) * C : 0;
  const rate = total ? Math.round((resolved / total) * 100) : 0;
  return (
    <div style={{ display: 'flex', alignItems: 'center', gap: 22, flexWrap: 'wrap' }}>
      <svg width="140" height="140" viewBox="0 0 140 140">
        <g transform="rotate(-90 70 70)" fill="none" strokeWidth="16">
          <circle cx="70" cy="70" r={R} stroke="#f3eee8" />
          <circle cx="70" cy="70" r={R} stroke="#f3625e" strokeDasharray={`${lostLen} ${C}`} />
          <circle cx="70" cy="70" r={R} stroke="#2e9e7a" strokeDasharray={`${foundLen} ${C}`} strokeDashoffset={-lostLen} />
        </g>
        <text x="70" y="68" textAnchor="middle" fontFamily="Bricolage Grotesque" fontWeight="800" fontSize="26" fill="#1b1a2e">{rate}%</text>
        <text x="70" y="86" textAnchor="middle" fontSize="10" fill="#6e6a7c">résolus</text>
      </svg>
      <div style={{ display: 'grid', gap: 10, fontSize: 13 }}>
        <div><span className="pill lost">Perdus</span> <b style={{ marginLeft: 6 }}>{lost}</b></div>
        <div><span className="pill found">Trouvés</span> <b style={{ marginLeft: 6 }}>{found}</b></div>
        <div><span className="pill done">Résolus</span> <b style={{ marginLeft: 6 }}>{resolved}</b></div>
      </div>
    </div>
  );
}

export default function Dashboard({ session }) {
  const { loading, data: s, error } = useAsync(getStats, []);
  const first = session.name.split(' ')[0];

  if (loading) return <Spinner />;
  if (error) return <div className="center">{error.message}</div>;

  const maxCat = Math.max(1, ...s.by_category.map((c) => c.count));

  return (
    <>
      <div className="hero">
        <div className="ring" style={{ width: 260, height: 260, right: -70, top: -90 }} />
        <div className="ring" style={{ width: 160, height: 160, right: 10, top: -30 }} />
        <h2>Bonjour, {first} 👋</h2>
        <p>
          La plateforme compte {s.items_total} publications et {s.users_total} utilisateurs.
          {' '}{s.items_resolved} objets ont déjà retrouvé leur propriétaire.
        </p>
      </div>

      <div className="grid-stats">
        <StatCard icon="users" bg="#fde8e5" tint="#d94a47" value={s.users_total} label={`Utilisateurs (${s.users_active} actifs)`} />
        <StatCard icon="box" bg="#e8ecfc" tint="#4a63d8" value={s.items_total} label="Publications" />
        <StatCard icon="pin" bg="#fde8e5" tint="#f3625e" value={s.items_lost} label="Objets perdus" />
        <StatCard icon="check" bg="#e3f5ee" tint="#2e9e7a" value={s.items_found} label="Objets trouvés" />
      </div>

      <div className="row-2">
        <div className="card">
          <h3>Publications par mois</h3>
          <div className="legend">
            <span><i style={{ background: '#f3625e' }} />Perdus</span>
            <span><i style={{ background: '#2e9e7a' }} />Trouvés</span>
          </div>
          <MonthlyChart data={s.by_month} />
        </div>
        <div className="card">
          <h3>Répartition</h3>
          <Donut lost={s.items_lost} found={s.items_found} resolved={s.items_resolved} total={s.items_total} />
        </div>
      </div>

      <div className="row-3">
        <div className="card">
          <h3>Par catégorie</h3>
          {s.by_category.sort((a, b) => b.count - a.count).map((c) => (
            <div className="bar-row" key={c.category}>
              <span>{c.category}</span>
              <div className="bar-track"><div className="bar-fill" style={{ width: `${(c.count / maxCat) * 100}%` }} /></div>
              <b>{c.count}</b>
            </div>
          ))}
        </div>
        <div className="card">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <h3>Dernières publications</h3>
            <Link to="/publications" style={{ color: 'var(--coral-dark)', fontWeight: 700, textDecoration: 'none', fontSize: 13 }}>Tout voir →</Link>
          </div>
          {s.recent_items.map((i) => (
            <div className="recent" key={i.id}>
              <Avatar name={i.owner?.full_name} size={36} />
              <div className="t">
                <strong>{i.title}</strong>
                <span>{i.owner?.full_name} · {fmtDate(i.created_at)}</span>
              </div>
              <StatusPill status={i.status} />
            </div>
          ))}
        </div>
      </div>
    </>
  );
}
