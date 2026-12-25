# SAE Radio Campus Orléans

**BUT 3 — Équipe :**

- MAILLET Louis
- LUBIN Antonin
- JOUBERT Nathan
- AKHENKHAM Mehdi

Application Flutter « Radio Campus France » (Windows, Android, web).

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

Pour une **nouvelle base de données**, exécuter dans l'ordre les scripts de `mon_app/supabase/` : `gerants.sql`, `comptes_radios.sql`, `notifications.sql`, puis `reglages.sql` (réglages et modules des pages radio, sans lequel l'espace gérant ne s'ouvre pas).

## Lancer les tests

```bash
cd mon_app
flutter test                              # toute la suite : 209 tests, environ 2 min
flutter test test/logique_test.dart       # un seul fichier
flutter test --plain-name "recherche"     # les tests dont le nom contient « recherche »
```

Les tests tournent **sans réseau** : `test/aide/fausse_api.dart` simule l'API Radio Campus. Le détail de chaque fichier et des résultats est dans [mon_app/docs/rapport-tests.md](mon_app/docs/rapport-tests.md).
