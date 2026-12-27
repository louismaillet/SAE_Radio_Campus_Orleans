# SAE Radio Campus Orléans

**BUT 3 — Équipe :**

- MAILLET Louis
- LUBIN Antonin
- JOUBERT Nathan
- AKHENKHAM Mehdi

Application Flutter « Radio Campus France » (Android, Windows, web) : les auditeurs écoutent les radios du réseau, et les gérants modifient la page de leur radio dans l'**Espace gérant**.

## Prérequis

- [Flutter](https://docs.flutter.dev/get-started/install) (Dart SDK ≥ 3.11). Sous Windows, l'archive `flutter_windows_3.47.6-stable.zip` à la racine suffit : la décompresser et ajouter `flutter/bin` au `PATH`.
- Pour Windows : Visual Studio avec la charge de travail « Développement Desktop en C++ ».
- Pour Android : Android Studio (SDK + un émulateur).

Vérifier l'installation avec `flutter doctor`.

## Lancer l'application

```bash
cd mon_app
flutter pub get
flutter run -d windows        # ou : flutter run -d chrome
```

Sur un émulateur Android :

```bash
flutter emulators                       # liste les émulateurs
flutter emulators --launch <nom>
flutter run                             # choisit l'appareil lancé
```

Aucune configuration supplémentaire : l'API Radio Campus et Supabase sont déjà branchés dans le code.

## L'espace gérant

Dans l'appli, appuyer sur l'icône **Espace gérant** en haut à droite (onglet Explorer, ou à côté de la recherche sur la carte), puis se connecter. Les comptes de test sont dans `mon_app/supabase/comptes_radios.sql`.

| Menu | À quoi ça sert |
|---|---|
| Tableau de bord | nombre de podcasts et d'émissions, état du direct, aperçu de la page |
| Apparence | afficher le site de la radio ou la version appli, changer le logo et la couleur |
| Ma page | ajouter, régler, déplacer ou retirer les modules de la page |
| Flux audio | changer l'adresse du direct et la tester |
| Notifications | écrire aux auditeurs, répondre aux notifications des autres radios |

Dans Apparence, Ma page et Flux audio, rien n'est gardé tant qu'on n'a pas appuyé sur **Enregistrer**.

### Envoyer une notification à toutes les radios

1. Radio Campus France ouvre **Notifications > Écrire**, active **Envoyer à toutes les radios** et envoie. Ses propres auditeurs la reçoivent tout de suite.
2. Les autres radios la voient dans **Notifications > Reçues**.
3. Radio Brest clique sur **Refuser** : ses auditeurs ne reçoivent rien.
4. Radio Paris clique sur **Autoriser** : ses auditeurs la reçoivent.

Chaque radio répond une seule fois, et toutes les radios peuvent proposer une notification. Les auditeurs qui n'ont pas choisi de radio par défaut ne reçoivent rien.

### Mettre les notifications en service (une seule fois)

1. Dans Supabase > SQL Editor, exécuter `mon_app/supabase/notifications_autorisations.sql`. Les fichiers `gerants.sql` et `notifications.sql` doivent déjà avoir été exécutés. **Ne pas relancer `notifications.sql`** : il efface l'historique.
2. Déployer la fonction depuis `mon_app/`, avec la CLI Supabase (rien à installer, `npx` vient avec Node.js ; sur Mac ou Linux, écrire `npx`) :

```bash
npx.cmd supabase login      # une seule fois : ouvre le navigateur
npx.cmd supabase functions deploy envoyer-notification --no-verify-jwt --use-api --remote=vjesgnurlhcijhlzcrvs
```

`--no-verify-jwt` est nécessaire car la fonction vérifie elle-même le nom et le mot de passe du gérant. Le secret `FIREBASE_SERVICE_ACCOUNT` doit exister dans Supabase > Edge Functions > Secrets.

**Avant de publier l'appli, changer les mots de passe** : ceux des comptes de test sont identiques aux noms d'utilisateur.

## Comment ça marche

```
API Radio Campus ──> radios, podcasts, articles ──> appli

Espace gérant ──> fonction Supabase « envoyer-notification » ──> Firebase ──> téléphones
```

- **Connexion** : Supabase vérifie le nom et le mot de passe, puis renvoie la radio du gérant. Il ne peut modifier que celle-là.
- **Notifications** : le téléphone s'abonne à sa radio par défaut. Le serveur n'envoie qu'aux auditeurs de la radio qui a écrit ou autorisé la notification.
- **Réglages de la page** : pour l'instant ils sont gardés **sur l'appareil du gérant**, donc les auditeurs ne les voient pas encore. Pour les partager, il faut les enregistrer dans la base : seule la classe `RadioSettingsRepository` (`mon_app/lib/models/radio_settings.dart`) est à changer.

## Lancer les tests

```bash
cd mon_app
flutter test                              # toute la suite : 203 tests, environ 1 min
flutter test test/logique_test.dart       # un seul fichier
flutter test --plain-name "recherche"     # les tests dont le nom contient « recherche »
```

Les tests tournent **sans réseau** : `test/aide/fausse_api.dart` simule l'API Radio Campus. Le détail de chaque fichier et des résultats est dans [mon_app/docs/rapport-tests.md](mon_app/docs/rapport-tests.md).
