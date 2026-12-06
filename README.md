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
