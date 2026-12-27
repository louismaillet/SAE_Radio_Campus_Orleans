import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/models/page_module.dart';
import 'package:mon_app/models/radio_settings.dart';
import 'package:mon_app/pages/radio_details_page.dart';
import 'package:mon_app/widgets/live.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'aide/fausse_api.dart';

// Radio sans site officiel (absente de la table) : page « version appli ».
const _radio = CampusRadio(
  id: 'radio-test',
  name: 'Radio Test',
  logoUrl: null,
  streamUrl: 'https://flux/live',
  websiteUrl: null,
  city: 'Tours',
);

const _sansFlux = CampusRadio(id: 'radio-test', name: 'Radio Test', logoUrl: null, streamUrl: null, websiteUrl: null);

// 12 épisodes : impairs = Matinale (e1), pairs = Jazz (e2), du plus récent (p01) au plus ancien (p12).
final _podcasts = [
  for (var i = 1; i <= 12; i++)
    jsonPodcast('p${i.toString().padLeft(2, '0')}', i.isOdd ? 'e1' : 'e2', '2026-01-${(30 - i).toString()}T10:00:00+00:00'),
];

Map<String, Object> _api({bool podcasts = true}) => {
  '/api/radios/radio-test': jsonDetails(),
  if (podcasts) '/api/podcasts': {'member': _podcasts},
  '/api/articles': {
    'member': [jsonArticle('a1'), jsonArticle('a2')],
  },
};

Future<void> _afficher(WidgetTester tester, FausseApi api, {CampusRadio radio = _radio}) async {
  telephone(tester);
  await api.appeler(() async {
    await tester.pumpWidget(dansLAppli(RadioDetailsPage(radio: radio)));
    await attendre(tester);
  });
}

// Fait défiler la page jusqu'à la cible.
Future<void> _defiler(WidgetTester tester, FausseApi api, Finder cible) =>
    api.appeler(() => defilerJusqua(tester, cible));

void main() {
  setUp(preparer);

  // En premier : les podcasts sont gardés en mémoire après le premier succès.
  testWidgets('un module en erreur n\'empêche pas le reste de la page', (tester) async {
    final api = FausseApi(_api(podcasts: false));
    await _afficher(tester, api);
    expect(find.text('Radio Test'), findsWidgets);
    await _defiler(tester, api, find.text('Contenu indisponible.'));
    expect(find.text('Contenu indisponible.'), findsOneWidget);
    await _defiler(tester, api, find.text('Article a1'));
    expect(find.text('Article a1'), findsOneWidget);
  });

  // Les podcasts sont gardés en mémoire par RadioRepository, dans l'environnement du test qui les a
  // chargés : seul le premier test qui les charge peut les afficher. Tout ce qui touche aux replays est ici.
  testWidgets('derniers replays : 10 affichés, « Voir plus », filtre par émission', (tester) async {
    final api = FausseApi(_api());
    await _afficher(tester, api);
    await _defiler(tester, api, find.text('Épisode p01'));
    expect(find.text('Derniers replays'), findsOneWidget);
    expect(find.text('MATINALE'), findsWidgets);
    await _defiler(tester, api, find.text('Voir plus (2)'));
    expect(find.text('Épisode p11'), findsNothing);
    await tester.tap(find.text('Voir plus (2)'));
    await attendre(tester, 2);
    await _defiler(tester, api, find.text('Épisode p12'));
    expect(find.textContaining('Voir plus ('), findsNothing); // les actualités ont aussi « Voir plus »

    // Filtre : seulement le Jazz (épisodes pairs), puis on le retire.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await attendre(tester, 2);
    await _defiler(tester, api, find.text('Jazz du soir'));
    await tester.tap(find.text('Jazz du soir'));
    await attendre(tester, 2);
    expect(find.text('Épisode p01'), findsNothing);
    expect(find.text('Épisode p02'), findsOneWidget);
    await tester.tap(find.text('Jazz du soir'));
    await attendre(tester, 2);
    expect(find.text('Épisode p01'), findsOneWidget);
  });

  testWidgets('en-tête : ville, nom, slogan et bouton du direct', (tester) async {
    await _afficher(tester, FausseApi(_api()));
    expect(find.text('TOURS · RÉSEAU RADIO CAMPUS'), findsOneWidget);
    expect(find.text('Radio Test'), findsWidgets);
    expect(find.text('RADIO TEST 88.3 FM'), findsOneWidget);
    expect(find.byType(LiveButton), findsOneWidget);
    expect(find.text('Écouter en direct'), findsOneWidget);
  });

  testWidgets('description HTML dépliable', (tester) async {
    final api = FausseApi(_api());
    await _afficher(tester, api);
    await _defiler(tester, api, find.text('Lire la suite'));
    expect(find.text('À propos'), findsOneWidget);
    expect(find.textContaining('étudiante', findRichText: true), findsWidgets);
    await tester.tap(find.text('Lire la suite'));
    await attendre(tester, 2);
    expect(find.text('Réduire'), findsOneWidget);
  });

  testWidgets('carte Infos : ville, adresse, contact, émissions, direct', (tester) async {
    final api = FausseApi(_api());
    await _afficher(tester, api);
    await _defiler(tester, api, find.text('Disponible 24h/24'));
    expect(find.text('1 rue du Campus'), findsOneWidget);
    expect(find.text('contact@radio.fr'), findsOneWidget);
    expect(find.text('2 à la grille'), findsOneWidget);
  });

  testWidgets('actualités du réseau', (tester) async {
    final api = FausseApi(_api());
    await _afficher(tester, api);
    await _defiler(tester, api, find.text('Article a2'));
    expect(find.text('Actualités du réseau'), findsOneWidget);
    expect(find.text('Article a1'), findsOneWidget);
  });

  testWidgets('radio sans flux : pas de bouton direct', (tester) async {
    final api = FausseApi(_api());
    await _afficher(tester, api, radio: _sansFlux);
    expect(find.byType(LiveButton), findsNothing);
    await _defiler(tester, api, find.text('Pas de flux direct'));
    expect(find.text('Pas de flux direct'), findsOneWidget);
  });

  testWidgets('infos : le flux ajouté par le gérant compte comme un direct', (tester) async {
    SharedPreferences.setMockInitialValues({
      'reglages_radio-test': jsonEncode({'radioId': 'radio-test', 'afficherSite': false, 'streamUrl': 'https://perso/live'}),
    });
    final api = FausseApi(_api());
    await _afficher(tester, api, radio: _sansFlux);
    await _defiler(tester, api, find.text('Infos'));
    expect(find.text('Disponible 24h/24'), findsOneWidget);
    expect(find.text('Pas de flux direct'), findsNothing);
  });

  testWidgets('module Direct placé par le gérant : un seul bouton, dans le module', (tester) async {
    final reglages = RadioSettings(
      radioId: 'radio-test',
      afficherSite: false,
      siteUrl: null,
      logo: null,
      couleur: const Color(0xFF00AA55),
      modules: [PageModule.nouveau(ModuleType.actualites), PageModule.nouveau(ModuleType.direct)],
    );
    SharedPreferences.setMockInitialValues({'reglages_radio-test': jsonEncode(reglages.toJson())});
    final api = FausseApi(_api());
    await _afficher(tester, api);
    // Plus de bouton dans l'en-tête ; pas de replays (le gérant ne les a pas mis).
    expect(find.byType(LiveButton), findsNothing);
    await _defiler(tester, api, find.byType(LiveButton));
    expect(find.byType(LiveButton), findsOneWidget);
    expect(find.text('Derniers replays'), findsNothing);
  });

  testWidgets('API en panne : message puis « Réessayer » recharge la page', (tester) async {
    final api = FausseApi();
    await _afficher(tester, api);
    expect(find.text('Impossible de charger cette radio.'), findsOneWidget);

    api.reponses.addAll(_api());
    await api.appeler(() async {
      await tester.tap(find.text('Réessayer'));
      await attendre(tester);
    });
    expect(find.text('Impossible de charger cette radio.'), findsNothing);
    expect(find.text('RADIO TEST 88.3 FM'), findsOneWidget);
  });

  testWidgets('le gérant enregistre un réglage : la page déjà ouverte se met à jour', (tester) async {
    final api = FausseApi(_api());
    await _afficher(tester, api, radio: _sansFlux);
    expect(find.byType(LiveButton), findsNothing);
    await api.appeler(() async {
      await RadioSettingsRepository.save(
        const RadioSettings(
          radioId: 'radio-test',
          afficherSite: false,
          siteUrl: null,
          logo: null,
          couleur: null,
          streamUrl: 'https://flux/gerant',
        ),
      );
      await attendre(tester);
    });
    expect(find.byType(LiveButton), findsOneWidget);
    await _defiler(tester, api, find.text('Disponible 24h/24')); // la carte Infos suit aussi
  });

  testWidgets('adresse de site invalide déjà enregistrée : version appli, pas de plantage', (tester) async {
    const reglages = RadioSettings(
      radioId: 'radio-test',
      afficherSite: true,
      siteUrl: 'www.radio.fr',
      logo: null,
      couleur: null,
    );
    SharedPreferences.setMockInitialValues({'reglages_radio-test': jsonEncode(reglages.toJson())});
    await _afficher(tester, FausseApi(_api()));
    expect(tester.takeException(), isNull);
    expect(find.text('RADIO TEST 88.3 FM'), findsOneWidget);
  });

  testWidgets('tirer pour rafraîchir recharge les podcasts', (tester) async {
    RadioRepository.viderCache();
    final api = FausseApi(_api());
    await _afficher(tester, api);
    await _defiler(tester, api, find.text('Épisode p01'));
    final avant = api.nombre('/api/podcasts');
    await api.appeler(() async {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await attendre(tester, 3);
      await tester.fling(find.byType(Scrollable).first, const Offset(0, 400), 1500);
      await attendre(tester);
    });
    await _defiler(tester, api, find.text('Épisode p01'));
    expect(api.nombre('/api/podcasts'), greaterThan(avant));
  });

  testWidgets('radio sans description : pas de bloc « À propos »', (tester) async {
    final api = FausseApi({..._api(), '/api/radios/radio-test': jsonDetails(description: '  ')});
    await _afficher(tester, api);
    await _defiler(tester, api, find.text('Infos'));
    expect(find.text('À propos'), findsNothing);
  });
}
