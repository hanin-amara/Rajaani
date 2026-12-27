import { useState } from 'react';
import { deleteItem, getItems } from '../api.js';
import { Avatar, Confirm, Empty, Icon, Modal, Spinner, StatusPill, fmtDate, useAsync, useToast } from '../components/ui.jsx';

const CATEGORIES = ['Électronique', 'Bijoux', 'Documents', 'Vêtements', 'Sacs', 'Clés', 'Autres'];

function Detail({ item, onClose, onDelete }) {
  return (
    <Modal onClose={onClose}>
      <div style={{ display: 'flex', justifyContent: 'space-between', gap: 12, alignItems: 'flex-start' }}>
        <div>
          <h2>{item.title}</h2>
          <div style={{ display: 'flex', gap: 8, marginTop: 8 }}>
            <StatusPill status={item.status} />
            {item.is_resolved && <span className="pill done">Résolu</span>}
          </div>
        </div>
        <button className="icon-btn" onClick={onClose}><Icon name="x" size={16} /></button>
      </div>

      <div className="gallery">
        {item.photos?.length ? (
          item.photos.map((p) => <img key={p.id} src={p.image} alt={item.title} />)
        ) : (
          <div className="ph"><Icon name="box" size={40} /></div>
        )}
      </div>

      <p style={{ lineHeight: 1.55, color: 'var(--muted)' }}>{item.description}</p>
      <dl className="kv">
        <dt>Catégorie</dt><dd>{item.category}</dd>
        <dt>Couleur</dt><dd>{item.color || '—'}</dd>
        <dt>Lieu</dt><dd>{item.location}</dd>
        <dt>Date</dt><dd>{fmtDate(item.date)}</dd>
        <dt>Publié le</dt><dd>{fmtDate(item.created_at)}</dd>
        <dt>Publié par</dt>
        <dd><span style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
          <Avatar name={item.owner?.full_name} size={24} />{item.owner?.full_name}
        </span></dd>
      </dl>

      <div className="modal-actions">
        <button className="btn btn-ghost" onClick={onClose}>Fermer</button>
        <button className="btn btn-danger" onClick={() => onDelete(item)}><Icon name="trash" size={15} />Supprimer</button>
      </div>
    </Modal>
  );
}

export default function Items() {
  const toast = useToast();
  const [f, setF] = useState({ q: '', status: '', category: '', resolved: '' });
  const [selected, setSelected] = useState(null);
  const [toDelete, setToDelete] = useState(null);
  const [busy, setBusy] = useState(false);
  const { loading, data, error, reload } = useAsync(() => getItems(f), [f.q, f.status, f.category, f.resolved]);

  const set = (k) => (e) => setF({ ...f, [k]: e.target.value });

  const remove = async () => {
    setBusy(true);
    try {
      await deleteItem(toDelete.id);
      toast('Publication supprimée');
      setToDelete(null);
      setSelected(null);
      reload();
    } catch (e) { toast(e.message, true); }
    setBusy(false);
  };

  return (
    <>
      <div className="page-head">
        <div>
          <h1>Publications</h1>
          <p>Modérez les annonces d'objets perdus et trouvés.</p>
        </div>
      </div>

      <div className="toolbar">
        <div className="search">
          <Icon name="search" size={17} />
          <input className="field" placeholder="Titre, description, lieu, auteur…" value={f.q} onChange={set('q')} />
        </div>
        <select className="field" value={f.status} onChange={set('status')}>
          <option value="">Tous les types</option>
          <option value="perdu">Perdus</option>
          <option value="trouve">Trouvés</option>
        </select>
        <select className="field" value={f.category} onChange={set('category')}>
          <option value="">Toutes catégories</option>
          {CATEGORIES.map((c) => <option key={c}>{c}</option>)}
        </select>
        <select className="field" value={f.resolved} onChange={set('resolved')}>
          <option value="">Tous statuts</option>
          <option value="false">En cours</option>
          <option value="true">Résolus</option>
        </select>
      </div>

      {loading ? <Spinner /> : error ? <div className="center">{error.message}</div> : data.length === 0 ? (
        <div className="table-wrap"><Empty title="Aucune publication" text="Aucune annonce ne correspond à ces filtres." /></div>
      ) : (
        <>
          <div className="table-wrap">
            <table>
              <thead>
                <tr><th>Objet</th><th>Type</th><th>Catégorie</th><th>Auteur</th><th>Lieu</th><th>Publié le</th><th>État</th><th /></tr>
              </thead>
              <tbody>
                {data.map((i) => (
                  <tr key={i.id}>
                    <td>
                      <div className="cell-user">
                        <div className="thumb">
                          {i.photos?.[0] ? <img src={i.photos[0].image} alt="" /> : <Icon name="box" size={20} />}
                        </div>
                        <div><strong>{i.title}</strong><span>{i.color}</span></div>
                      </div>
                    </td>
                    <td><StatusPill status={i.status} /></td>
                    <td>{i.category}</td>
                    <td>{i.owner?.full_name}</td>
                    <td>{i.location}</td>
                    <td>{fmtDate(i.created_at)}</td>
                    <td>{i.is_resolved ? <span className="pill done">Résolu</span> : <span className="pill off">En cours</span>}</td>
                    <td>
                      <div className="actions">
                        <button className="icon-btn" title="Voir" onClick={() => setSelected(i)}><Icon name="eye" size={16} /></button>
                        <button className="icon-btn danger" title="Supprimer" onClick={() => setToDelete(i)}><Icon name="trash" size={16} /></button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="count">{data.length} publication{data.length > 1 ? 's' : ''}</p>
        </>
      )}

      {selected && !toDelete && <Detail item={selected} onClose={() => setSelected(null)} onDelete={setToDelete} />}
      {toDelete && (
        <Confirm
          title="Supprimer cette publication ?"
          text={`« ${toDelete.title} » sera supprimée définitivement ainsi que ses photos.`}
          onConfirm={remove} onClose={() => setToDelete(null)} busy={busy}
        />
      )}
    </>
  );
}
