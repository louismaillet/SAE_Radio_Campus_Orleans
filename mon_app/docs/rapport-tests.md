# Rapport de tests — mon_app (Radio Campus)

> **Note :** les tests de ce projet et ce rapport ont été générés par une IA (Claude, d'Anthropic). Écrire des tests automatisés pour une application Flutter est difficile : il faut simuler l'API sans réseau, le stockage, la navigation et les plugins natifs. J'ai donc demandé à l'IA de les écrire. J'ai ensuite relu les problèmes qu'elle a relevés et décidé quoi en faire : voir la section « Réponse au rapport généré par l'IA ».

Date : 3 décembre 2026 · Branche : `tests` · Commande : `flutter test`

## Mise à jour du 25 décembre 2026 : notifications entre radios et corrections

**203 tests, tous verts**, en comptant ceux de la mise à jour du 24 décembre (plus bas). La suite de ce document décrit l'état du 3 décembre ; voici ce qui a changé.

Nouveaux fichiers :
- `test/admin_connexion_test.dart` : ouverture de l'espace gérant, retour, erreurs de connexion, déconnexion.
- `test/notifications_recues_test.dart` : liste des notifications reçues, autoriser, refuser, erreurs du serveur, envoi à toutes les radios (faux serveur Supabase).
- `test/player_controller_test.dart` : complété (fermeture pendant le chargement, reprise sans réseau, logo illisible).

Points du rapport traités : 1 (date des podcasts), 4 (le lecteur est maintenant testable) et 8 (« Réessayer » en mode debug).

Autres bugs corrigés, chacun avec son test sauf mention contraire :
- Changer de radio ou fermer le lecteur pendant le chargement pouvait afficher une erreur, ou laisser le son démarrer.
- Reprendre un podcast sans réseau provoquait une erreur non gérée.
- La notification du lecteur n'affichait pas la durée du podcast.
- Ouvrir une radio depuis Explorer plantait en debug si la radio par défaut était visible dans les deux onglets.
- Explorer ne trouvait pas « Orléans » en tapant « orleans ».
- La carte Infos annonçait « Pas de flux direct » alors que le gérant en avait ajouté un.
- Une adresse de site sans `https://` était acceptée.
- Un logo illisible affichait une erreur ; deux logos PNG de même taille pouvaient donner la même couleur.
- Le tableau de bord affichait « 0 podcast » quand le chargement échouait (sans test).

Changement voulu : toutes les radios peuvent proposer une notification aux autres.

## Résultat

| | Tests | Résultat |
|---|---|---|
| Tests existants (8 fichiers) | 58 | ✅ tous verts |
| Logique et API (3 fichiers) | 59 | ✅ tous verts |
| Écrans de l'appli (4 fichiers) | 53 | ✅ tous verts |
| **Total (15 fichiers)** | **170** | **✅ 170/170 en ~2 min** |

Aucun fichier de `lib/` n'a été modifié : seuls des fichiers de test ont été ajoutés.

Tous les écrans sont testés **sans réseau** : `test/aide/fausse_api.dart` fournit un faux serveur de l'API (`MockClient` + `http.runWithClient`), le montage de l'appli (thème + lecteur) et un téléphone de 360 × 780 dp.

## Nouveaux fichiers

### `test/api_repository_test.dart` — 14 tests
Teste `RadioRepository` **sans réseau**, avec un faux serveur (`MockClient` du package `http` et `http.runWithClient`).

- `getRadios` : lecture de tous les champs, site officiel pris dans la table (le Facebook de l'API est ignoré), logo `card`/`1x`, accents conservés (UTF-8), HTTPS et en-tête `Accept: application/ld+json`, liste vide, réponse qui n'est pas du JSON.
- `getDetails` : description, émissions, slogan, couleur, adresse, e-mail.
- `getNews`, `getArticle`, `getTags` (tri sans tenir compte de la casse), `getShow`.
- Cache des podcasts : une erreur n'est pas gardée, filtre publiés + émissions de la radio, tri du plus récent au plus ancien, 2ᵉ appel sans requête réseau, `getContent` = podcasts puis actualités.
- Articles détaillés : liste puis détail de chaque article, résultat gardé en mémoire.

### `test/logique_test.dart` — 39 tests
- Lecture JSON : images de forme inattendue, podcast sans émission, tags mal formés.
- Filtres `filtrerReplays` / `filtrerParTags` : cas limites (0 élément, radio sans émission).
- `PageModule` : aller-retour JSON de chaque type, `nombreDe`, `listeDe`, `moduleBienRegle`, `modulesAffichables`.
- Admin « Ma page » : `resumeModule` pour chaque type, émission disparue, `deplacer`, `AdminDraft.copyWith`.
- `RadioSettings` : réglages par défaut, aller-retour JSON avec logo/couleur/flux, enregistrement et relecture (`shared_preferences`), `loadLogos`.
- Palette : `parseHex`, couleurs ternes de l'API ignorées, priorité gérant > logo > API > défaut, logo illisible sans plantage.
- Thème : sombre par défaut, choix mémorisé.
- Villes : `normaliser` (œ, apostrophes, majuscules accentuées), villes vides ignorées, tri sans accents, coordonnées valides.

### `test/widgets_simples_test.dart` — 6 tests
`EmptyState` (avec / sans « Réessayer »), `ThemeToggleButton`, marges `Responsive` (téléphone 16, tablette 32, grand écran centré sur 720).

### `test/radio_details_page_test.dart` — 10 tests (page d'une radio)
- En-tête : ville, nom, slogan, bouton « Écouter en direct » ; pas de bouton si la radio n'a pas de flux.
- Description HTML « Lire la suite » / « Réduire » ; pas de bloc « À propos » sans description.
- Carte Infos : adresse, contact, nombre d'émissions, direct disponible ou non.
- Derniers replays : 10 affichés, « Voir plus (2) », filtre par émission (et retrait du filtre).
- Actualités du réseau.
- Module Direct placé par le gérant : un seul bouton, dans le module (plus dans l'en-tête).
- Un module en erreur affiche « Contenu indisponible. » sans casser le reste de la page.
- API en panne : « Impossible de charger cette radio. » puis « Réessayer » recharge (bug 8 constaté).

### `test/explorer_home_test.dart` — 17 tests (Explorer et écran principal)
- Explorer : liste et nombre de radios, recherche par nom ou par ville (sans casse), aucun résultat, squelettes pendant le chargement, erreur avec « Réessayer ».
- Choisir une radio : proposition « Radio par défaut » (mémorisée) ou « Juste écouter » (ouverte sans être mémorisée), feuille fermée sans choix, radio déjà choisie = ouverture directe.
- « Espace gérant » ouvre la page de connexion.
- Écran principal : carte des villes sans radio mémorisée, page de la radio mémorisée dans l'onglet Accueil, radio disparue = retour à la carte, liste chargée une seule fois pour les deux onglets, choix dans Explorer = bascule sur Accueil.
- « Réessayer » après une panne : bug 8 constaté (la liste reste en erreur en mode debug).

### `test/admin_test.dart` — 20 tests (espace gérant)
- Connexion : champs obligatoires (espaces refusés), afficher / masquer le mot de passe, serveur injoignable.
- Tableau de bord : nombre de podcasts et d'émissions, direct actif, bouton « Enregistrer » caché sans modification.
- Navigation entre les cinq sections.
- Flux : adresses invalides refusées (texte, `ftp://`), flux personnalisé enregistré puis retour au flux de l'API, avertissement pour un flux en `http`.
- Apparence : « Mon site web » sans adresse refusé, puis enregistré avec l'adresse.
- Ma page : modules par défaut, ajout du Direct (une seule fois possible), émission à la une réglée, « Articles par tags » annulé = « Non réglé · non affiché », retirer un module, rétablir la page par défaut.
- Déconnexion : immédiate sans modification ; avec modifications, confirmation « Rester » / « Quitter ». « Voir ma page ».
- Notifications : envoi à tous réservé au gérant national, titre ou texte vide refusé, serveur injoignable (bouton de nouveau actif, texte gardé).

### `test/modules_page_test.dart` — 6 tests (modules et appli complète)
- À la Une (émission, épisode, article), épisode supprimé masqué sans erreur, émission inconnue = erreur limitée au module.
- Émission à la une (avec et sans épisode), articles par tags (titre du gérant, aucun article).
- Carte d'actualité : « Voir plus » charge le texte complet une seule fois.
- `texteSansHtml`.
- Appli complète : le bouton de thème change toute l'appli et le choix est mémorisé ; pas de mini-lecteur au départ.

## Problèmes trouvés

Les tests décrivent le comportement **actuel** ; ces points sont à corriger ou à assumer.

1. **Date des podcasts décalée d'un jour la nuit.** `RadioContent.fromPodcastJson` affiche le jour en UTC. Un podcast publié le 5 mars à 00h30 (heure de Paris) s'affiche « 04/03 ». Correction : `DateTime.parse(...).toLocal()`. Test : *« podcast : la date affichée est le jour UTC »*.
2. **Les erreurs HTTP ne sont pas vérifiées.** `RadioRepository._get` ne regarde pas `statusCode` : une 404 ou une 500 donne une `FormatException` (JSON illisible) au lieu d'une erreur claire. L'utilisateur voit quand même « Réessayer », mais le message d'erreur est trompeur.
3. **`RadioDetails.fromJson` plante si `radioshows` manque.** Aujourd'hui l'API le renvoie toujours, mais un changement d'API ferait planter la page de la radio.
4. **Le lecteur audio n'est pas testable.** `PlayerController` crée lui-même son `Lecteur` (plugin `audioplayers`) : en test, le plugin n'existe pas et les tests restent bloqués. Pour le tester, il faudrait passer le `Lecteur` en paramètre du constructeur (petit changement dans `lib/`).
5. **`nombreDe` refuse `7.0` et `"7"`** et prend alors la valeur par défaut. Ce n'est pas grave tant que seule l'appli écrit les réglages.
6. **Une liste de modules vide donne une page vide** (pas de modules par défaut). C'est sans doute voulu, mais à confirmer.
7. **`getArticlesDetailles` lance 31 requêtes en même temps** (la liste + 30 détails). Ça marche, mais c'est lourd sur une connexion mobile lente.
8. **« Réessayer » ne marche pas en mode debug.** Trois endroits passent à `setState` une fonction qui renvoie un `Future` (`() => setState(() => _x = charger())`), ce que Flutter interdit : il lève une erreur et ne redessine pas l'écran.
   - `home_page.dart:60` (`_rafraichir`) : « Réessayer » et « tirer pour rafraîchir » de l'accueil et d'Explorer. La liste **reste en erreur** même quand le réseau revient.
   - `radio_details_page.dart:111` : « Réessayer » de la page d'une radio (elle se recharge quand même grâce à un autre `setState`).
   - `modules.dart:153` : « Réessayer » d'un module en erreur.

   En version release, la vérification est retirée et ça marche. Correction : mettre des accolades, `setState(() { _x = charger(); });`. Tests : *« « Réessayer » après une panne recharge la liste »* et *« API en panne : message puis « Réessayer » recharge la page »*.


## Réponse au rapport généré par l'IA

Pour chaque problème relevé ci-dessus : ce qu'on en fait et pourquoi.

| # | Problème | Réponse | Pourquoi |
|---|---|---|---|
| 1 | Date des podcasts en UTC | **À corriger** | C'est une vraie erreur visible par l'auditeur, et la correction tient en un mot (`.toLocal()`). Il faudra aussi changer le test qui décrit le comportement actuel. |
| 2 | Code HTTP non vérifié | **Pas grave** | L'erreur est bien attrapée : la page radio (`_Erreur`) et chaque module (`EmptyState`) affichent « Réessayer ». Seul le message technique interne est imprécis, et l'utilisateur ne le voit jamais. |
| 3 | `radioshows` absent | **J'assume** | L'API le renvoie toujours. Et si ça arrivait, l'application ne planterait pas : l'erreur passe dans le `FutureBuilder` et la page affiche « Réessayer ». |
| 4 | Lecteur audio non testable | **J'assume** | Le lecteur a été testé à la main sur Windows et Android. Le rendre testable demande de modifier sa construction, ce qui n'en vaut pas la peine pour ce projet. |
| 5 | `nombreDe` refuse `7.0` et `"7"` | **Pas grave** | Le nombre est réglé avec un curseur (`Slider`) qui ne donne que des entiers de 1 à 20. Ces valeurs ne peuvent donc pas apparaître. |
| 6 | Liste de modules vide = page vide | **J'assume** | C'est voulu : le gérant a choisi de tout retirer. Le bouton « Rétablir la page par défaut » permet de revenir en arrière. |
| 7 | 31 requêtes pour les articles détaillés | **J'assume** | Le résultat est gardé en mémoire : le chargement ne se fait qu'une fois par session, et seulement si un module « Articles par tags » ou « À la Une » en a besoin. L'API ne donne pas les tags dans la liste, il n'y a pas d'autre moyen. |
| 8 | `setState` qui renvoie un `Future` | **À corriger** | En debug, « Réessayer » et « tirer pour rafraîchir » ne marchent pas, et c'est le mode utilisé pendant le développement et la démo. La correction est simple (des accolades, 3 lignes). Il faudra ensuite enlever les lignes `isAssertionError` des deux tests. |

**Ensuite :** corriger les points 1 et 8. Les autres points restent tels quels.

**Mise à jour du 24 décembre 2026 :** points 1 et 8 corrigés, et les tests qui décrivaient ces bugs ont été changés. Le lecteur (point 4) est maintenant testé avec un faux `Lecteur` (`test/player_controller_test.dart`), et le zoom de la carte dans `test/carte_villes_test.dart`. Une réponse 404 (point 2) donne maintenant une `IntrouvableException`. La suite compte 189 tests ; les chiffres ci-dessus sont ceux du 3 décembre.

## Pas couvert

- Site web dans la page radio (`_WebsiteView`) : la webview est un plugin natif, absent des tests.
- Lecteur audio (voir point 4) : mini-lecteur, lecteur plein écran, notification du lecteur. Seuls les boutons sont testés, pas la lecture.
- Choix d'un logo (`file_picker`) et d'une couleur (sélecteur) dans « Apparence » : boîtes de dialogue natives.
- Connexion et envoi de notification **réussis** : il faudrait un faux Supabase (seuls les cas d'erreur sont testés).
- Notifications Firebase, tuiles de la carte `flutter_map`, géolocalisation réelle, glisser-déposer pour réordonner les modules.
- Pas de tests d'intégration sur appareil (Windows / Android).
- Limite des tests : les podcasts et articles gardés en mémoire par `RadioRepository` ne sont lisibles que dans le premier test qui les charge (chaque test a son propre environnement asynchrone). Les tests qui en ont besoin sont donc regroupés.
- `flutter analyze` n'a pas terminé en 5 minutes sur la machine : l'analyse statique n'a pas été vérifiée.

## Relancer

```bash
cd mon_app
flutter test                               # tout
flutter test test/api_repository_test.dart # un fichier
```
