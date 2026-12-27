# Rajja3ni — Tableau de bord administrateur (React)

## Lancer
```bash
npm install
npm run dev        # http://localhost:5173
```

Seuls les comptes `is_staff` peuvent entrer : les routes `/api/admin/*` répondent 403 aux autres.

## Pages
- **Tableau de bord** : chiffres clés, publications par mois, répartition perdu/trouvé/résolu, catégories, dernières annonces
- **Utilisateurs** : recherche, activer/désactiver, supprimer
- **Publications** : recherche + filtres (type, catégorie, état), détail avec photos, suppression
