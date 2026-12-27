// Données de démonstration : permettent d'utiliser le tableau de bord
// sans backend (VITE_USE_MOCK=true).
const wait = (ms = 350) => new Promise((r) => setTimeout(r, ms));

const names = [
  'Hanin Amara', 'Sami Trabelsi', 'Yasmine Ben Salah', 'Karim Jlassi',
  'Amal Gharbi', 'Mehdi Cherif', 'Ines Mansouri', 'Walid Haddad',
  'Rania Dridi', 'Oussama Hamdi', 'Nour Khelifi', 'Firas Bouaziz',
];
const cities = ['Tunis', 'Sousse', 'Sfax', 'Monastir', 'Nabeul', 'Bizerte'];

let users = names.map((n, i) => ({
  id: i + 1,
  full_name: n,
  email: n.toLowerCase().replace(/ /g, '.') + '@mail.com',
  phone_number: '2' + String(1000000 + i * 91337).slice(0, 7),
  governorate: cities[i % cities.length],
  is_active: i !== 7,
  is_staff: i === 0,
  date_joined: new Date(2026, 5 + (i % 6), 3 + i).toISOString(),
  items_count: 0,
}));

const catalog = [
  ['perdu', 'Portefeuille en cuir marron', 'Documents', 'Marron'],
  ['trouve', 'Clés avec porte-clés rouge', 'Clés', 'Rouge'],
  ['perdu', 'iPhone 13 coque transparente', 'Électronique', 'Noir'],
  ['trouve', 'Sac à dos Adidas bleu', 'Sacs', 'Bleu'],
  ['perdu', 'Bracelet en argent', 'Bijoux', 'Gris'],
  ['trouve', 'Carte d\'identité nationale', 'Documents', 'Blanc'],
  ['perdu', 'Écouteurs sans fil', 'Électronique', 'Blanc'],
  ['trouve', 'Veste en jean', 'Vêtements', 'Bleu'],
  ['perdu', 'Lunettes de vue', 'Autres', 'Noir'],
  ['trouve', 'Montre Casio', 'Bijoux', 'Noir'],
];

let items = Array.from({ length: 26 }, (_, i) => {
  const c = catalog[i % catalog.length];
  const owner = users[(i * 5) % users.length];
  const created = new Date(2026, 6 + Math.floor(i / 5), 2 + ((i * 3) % 26), 9 + (i % 9));
  return {
    id: i + 1,
    status: c[0],
    status_display: c[0] === 'perdu' ? 'Perdu' : 'Trouvé',
    title: c[1],
    description:
      'Objet ' + (c[0] === 'perdu' ? 'perdu' : 'trouvé') +
      ' près de la zone indiquée. Contactez-moi via la messagerie pour plus de détails.',
    category: c[2],
    color: c[3],
    location: cities[(i * 2) % cities.length] + ', centre-ville',
    date: created.toISOString(),
    created_at: created.toISOString(),
    is_resolved: i % 6 === 0,
    owner: { id: owner.id, full_name: owner.full_name },
    photos: [],
  };
});

const recount = () =>
  users.forEach((u) => (u.items_count = items.filter((x) => x.owner.id === u.id).length));
recount();

const match = (s, q) => !q || s.toLowerCase().includes(q.toLowerCase());

export const mock = {
  async login(email) {
    await wait();
    return { user: { full_name: 'Hanin Amara', email }, tokens: { access: 'demo', refresh: 'demo' } };
  },
  async stats() {
    await wait();
    const byCat = {};
    items.forEach((i) => (byCat[i.category] = (byCat[i.category] || 0) + 1));
    const months = {};
    items.forEach((i) => {
      const k = i.created_at.slice(0, 7);
      months[k] = months[k] || { month: k, lost: 0, found: 0 };
      months[k][i.status === 'perdu' ? 'lost' : 'found']++;
    });
    return {
      users_total: users.length,
      users_active: users.filter((u) => u.is_active).length,
      items_total: items.length,
      items_lost: items.filter((i) => i.status === 'perdu').length,
      items_found: items.filter((i) => i.status === 'trouve').length,
      items_resolved: items.filter((i) => i.is_resolved).length,
      by_category: Object.entries(byCat).map(([category, count]) => ({ category, count })),
      by_month: Object.values(months).sort((a, b) => a.month.localeCompare(b.month)),
      recent_items: [...items].sort((a, b) => b.created_at.localeCompare(a.created_at)).slice(0, 5),
    };
  },
  async users({ q } = {}) {
    await wait();
    return users.filter((u) => match(u.full_name + u.email, q));
  },
  async setUserActive(id, active) {
    await wait(200);
    users.find((u) => u.id === id).is_active = active;
  },
  async deleteUser(id) {
    await wait(200);
    users = users.filter((u) => u.id !== id);
    items = items.filter((i) => i.owner.id !== id);
    recount();
  },
  async items({ q, status, category, resolved } = {}) {
    await wait();
    return items
      .filter((i) => match(i.title + i.description + i.location + i.owner.full_name, q))
      .filter((i) => !status || i.status === status)
      .filter((i) => !category || i.category === category)
      .filter((i) => resolved === '' || resolved === undefined || String(i.is_resolved) === resolved)
      .sort((a, b) => b.created_at.localeCompare(a.created_at));
  },
  async deleteItem(id) {
    await wait(200);
    items = items.filter((i) => i.id !== id);
    recount();
  },
};
