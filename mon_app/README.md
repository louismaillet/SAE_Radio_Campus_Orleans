# mon_app

Code Flutter de l'appli. Pour lancer, tester et mettre en service les notifications : voir le [README principal](../README.md).

## Structure de `lib/`

| Fichier ou dossier | Rôle |
| --- | --- |
| `main.dart` | Démarre l'appli |
| `app.dart` | `MaterialApp`, thème et mini-lecteur |
| `models/` | Données de l'API (`RadioRepository`), modules et réglages d'une page |
| `pages/` | Écrans de l'appli ; `pages/admin/` et `login_page.dart` pour l'espace gérant |
| `widgets/` | Cartes, carte des villes, modules, formulaire et liste des notifications |
| `player/` | Lecture audio : natif (Android, Windows) ou navigateur |
| `services/` | Notifications, position, radio par défaut |
| `theme/`, `villes/`, `layout/` | Couleurs, coordonnées des villes, marges |

Le dossier `supabase/` contient les scripts SQL et les fonctions du serveur.
