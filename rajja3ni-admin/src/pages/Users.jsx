import { useState } from 'react';
import { deleteUser, getUsers, setUserActive } from '../api.js';
import { Avatar, Confirm, Empty, Icon, Spinner, fmtDate, useAsync, useToast } from '../components/ui.jsx';

export default function Users() {
  const toast = useToast();
  const [q, setQ] = useState('');
  const [toDelete, setToDelete] = useState(null);
  const [busy, setBusy] = useState(false);
  const { loading, data, error, reload } = useAsync(() => getUsers({ q }), [q]);

  const toggle = async (u) => {
    try {
      await setUserActive(u.id, !u.is_active);
      toast(u.is_active ? 'Compte désactivé' : 'Compte réactivé');
      reload();
    } catch (e) { toast(e.message, true); }
  };

  const remove = async () => {
    setBusy(true);
    try {
      await deleteUser(toDelete.id);
      toast('Utilisateur supprimé');
      setToDelete(null);
      reload();
    } catch (e) { toast(e.message, true); }
    setBusy(false);
  };

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Utilisateurs</h1>
          <p>Consultez et gérez les comptes de la plateforme.</p>
        </div>
      </div>

      <div className="toolbar">
        <div className="search">
          <Icon name="search" size={17} />
          <input className="field" placeholder="Rechercher par nom ou e-mail…" value={q} onChange={(e) => setQ(e.target.value)} />
        </div>
      </div>

      {loading ? <Spinner /> : error ? <div className="center">{error.message}</div> : data.length === 0 ? (
        <div className="table-wrap"><Empty title="Aucun utilisateur" text="Aucun compte ne correspond à votre recherche." /></div>
      ) : (
        <>
          <div className="table-wrap">
            <table>
              <thead>
                <tr><th>Utilisateur</th><th>Téléphone</th><th>Gouvernorat</th><th>Publications</th><th>Inscrit le</th><th>Statut</th><th /></tr>
              </thead>
              <tbody>
                {data.map((u) => (
                  <tr key={u.id}>
                    <td>
                      <div className="cell-user">
                        <Avatar name={u.full_name} />
                        <div><strong>{u.full_name}</strong><span>{u.email}</span></div>
                      </div>
                    </td>
                    <td>{u.phone_number || '—'}</td>
                    <td>{u.governorate || '—'}</td>
                    <td><b>{u.items_count ?? 0}</b></td>
                    <td>{fmtDate(u.date_joined)}</td>
                    <td>{u.is_active ? <span className="pill found">Actif</span> : <span className="pill off">Désactivé</span>}</td>
                    <td>
                      <div className="actions">
                        <button className="icon-btn" title={u.is_active ? 'Désactiver' : 'Réactiver'} onClick={() => toggle(u)}>
                          <Icon name={u.is_active ? 'ban' : 'check'} size={16} />
                        </button>
                        {!u.is_staff && (
                          <button className="icon-btn danger" title="Supprimer" onClick={() => setToDelete(u)}>
                            <Icon name="trash" size={16} />
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="count">{data.length} utilisateur{data.length > 1 ? 's' : ''}</p>
        </>
      )}

      {toDelete && (
        <Confirm
          title="Supprimer cet utilisateur ?"
          text={`Le compte de ${toDelete.full_name} et toutes ses publications seront supprimés définitivement.`}
          onConfirm={remove} onClose={() => setToDelete(null)} busy={busy}
        />
      )}
    </>
  );
}
