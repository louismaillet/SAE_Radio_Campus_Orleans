import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mon_app/player/player_controller.dart';
import 'package:mon_app/services/radio_choisie.dart';
import 'package:mon_app/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Faux serveur de l'API Radio Campus : chemin -> JSON. Les requêtes reçues sont dans [appels].
// Un chemin absent répond 404 (texte), ce qui fait échouer le décodage comme une vraie panne.
class FausseApi {
  // Serveur des réglages : par défaut, aucun gérant n'a rien enregistré et il accepte tout.
  static const Map<String, String> _serveurVide = {
    '/rest/v1/rpc/lire_reglages': 'null',
    '/rest/v1/rpc/lire_tous_reglages': '{}',
    '/rest/v1/rpc/enregistrer_reglages': 'true',
  };

  FausseApi([Map<String, Object>? reponses]) : reponses = reponses ?? {};

  final Map<String, Object> reponses;
  final List<http.Request> appels = [];

  MockClient get client => MockClient((requete) async {
    appels.add(requete);
    final corps = reponses[requete.url.path];
    if (corps == null && _serveurVide.containsKey(requete.url.path)) {
      return http.Response(_serveurVide[requete.url.path]!, 200);
    }
    if (corps == null) {
      return http.Response('introuvable', 404);
    }
    return http.Response.bytes(utf8.encode(jsonEncode(corps)), 200);
  });

  Future<T> appeler<T>(Future<T> Function() f) => http.runWithClient(f, () => client);

  // Nombre de requêtes reçues sur ce chemin.
  int nombre(String chemin) => appels.where((r) => r.url.path == chemin).length;
}

// Réglages communs : préférences vides, pas de police téléchargée, pas de radio choisie.
void preparer() {
  SharedPreferences.setMockInitialValues({});
  GoogleFonts.config.allowRuntimeFetching = false;
  RadioChoisie.courante.value = null;
}

// Téléphone Android courant (360 × 780 dp).
void telephone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

// Une page dans l'appli minimale (thème + lecteur), comme sous RadioCampusApp.
Widget dansLAppli(Widget page, {PlayerController? lecteur}) => ThemeScope(
  controller: ThemeController(),
  child: PlayerScope(
    controller: lecteur ?? PlayerController(),
    child: MaterialApp(home: page),
  ),
);

// Laisse passer requêtes et animations courtes (sans pumpAndSettle : certaines animations tournent en boucle).
Future<void> attendre(WidgetTester tester, [int fois = 6]) async {
  for (var i = 0; i < fois; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

// ---- Données de l'API ----

Map<String, dynamic> jsonRadio(String slug, String titre, {String? ville, String? flux = 'https://flux/live'}) => {
  'slug': slug,
  'title': titre,
  'city': ville,
  'mediaUrl': flux,
};

Map<String, dynamic> jsonDetails({
  String? description = '<p>Une radio <b>étudiante</b>.</p>',
  List<List<String>> emissions = const [
    ['e1', 'Matinale'],
    ['e2', 'Jazz du soir'],
  ],
  String? slogan = 'RADIO TEST 88.3 FM',
  String? adresse = '1 rue du Campus',
  String? email = 'contact@radio.fr',
}) => {
  'content': description,
  'catchPhrase': slogan,
  'address': adresse,
  'email': email,
  'radioshows': {
    'member': [
      for (final e in emissions) {'slug': e[0], 'title': e[1]},
    ],
  },
};

Map<String, dynamic> jsonPodcast(String slug, String emission, String date) => {
  'title': 'Épisode $slug',
  'slug': slug,
  'createdAt': date,
  'published': true,
  'mediaUrl': 'https://son/$slug.mp3',
  'radioshow': {'slug': emission, 'title': emission == 'e1' ? 'Matinale' : 'Jazz du soir'},
};

Map<String, dynamic> jsonArticle(String slug, {List<String> tags = const [], String? contenu}) => {
  'title': 'Article $slug',
  'slug': slug,
  'publishedAt': 1772712000,
  'contentExcerpt': 'Extrait $slug',
  'content': contenu,
  'tags': {
    'member': [
      for (final t in tags) {'slug': t},
    ],
  },
};

// Fait défiler la première liste vers le bas jusqu'à ce que [cible] soit construite (40 essais max).
Future<void> defilerJusqua(WidgetTester tester, Finder cible) async {
  for (var i = 0; i < 40 && cible.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
    await attendre(tester, 1);
  }
  expect(cible, findsWidgets, reason: 'introuvable après défilement');
  await tester.ensureVisible(cible.first);
  await attendre(tester, 1);
}
