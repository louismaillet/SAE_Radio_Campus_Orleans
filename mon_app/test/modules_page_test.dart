import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/app.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/models/page_module.dart';
import 'package:mon_app/models/radio_settings.dart';
import 'package:mon_app/pages/radio_details_page.dart';
import 'package:mon_app/widgets/cards.dart';
import 'package:mon_app/widgets/modules/module_a_la_une.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'aide/fausse_api.dart';

const _radio = CampusRadio(id: 'radio-test', name: 'Radio Test', logoUrl: null, streamUrl: null, websiteUrl: null);

Map<String, Object> _api() => {
  '/api/radios/radio-test': jsonDetails(
    emissions: const [
      ['e1', 'Matinale'],
      ['e2', 'Jazz du soir'],
      ['e3', 'Débats'],
    ],
  ),
  '/api/shows/e1': {'slug': 'e1', 'title': 'Matinale', 'content': '<p>Le <b>réveil</b> en musique</p>'},
  '/api/shows/e3': {'slug': 'e3', 'title': 'Débats', 'content': null},
  '/api/podcasts': {
    'member': [
      jsonPodcast('p1', 'e1', '2026-03-01T10:00:00+00:00'),
      jsonPodcast('p2', 'e2', '2026-02-01T10:00:00+00:00'),
    ],
  },
  '/api/articles': {
    'member': [
      {'slug': 'a1'},
      {'slug': 'a2'},
    ],
  },
  '/api/articles/a1': jsonArticle('a1', tags: ['musique']),
  '/api/articles/a2': jsonArticle('a2', tags: ['sport']),
  '/api/articles/ancien': jsonArticle('ancien'), // absent de la liste des derniers articles
  '/api/tags': {
    'member': [
      {'slug': 'musique', 'name': 'Musique'},
      {'slug': 'sport', 'name': 'Sport'},
    ],
  },
};

PageModule _m(ModuleType type, Map<String, dynamic> reglages) => PageModule(type: type, reglages: reglages);

// Page de la radio avec les modules placés par le gérant.
Future<FausseApi> _page(WidgetTester tester, List<PageModule> modules) async {
  final reglages = RadioSettings(
    radioId: 'radio-test',
    afficherSite: false,
    siteUrl: null,
    logo: null,
    couleur: null,
    modules: modules,
  );
  SharedPreferences.setMockInitialValues({'reglages_radio-test': jsonEncode(reglages.toJson())});
  telephone(tester);
  final api = FausseApi(_api());
  await api.appeler(() async {
    await tester.pumpWidget(dansLAppli(const RadioDetailsPage(radio: _radio)));
    await attendre(tester);
  });
  return api;
}

Future<void> _voir(WidgetTester tester, FausseApi api, Finder cible) =>
    api.appeler(() => defilerJusqua(tester, cible));

void main() {
  setUp(preparer);

  // Les podcasts et les articles détaillés sont gardés en mémoire dans l'environnement du premier
  // test qui les charge : un test regroupe les modules à podcasts, un autre ceux à articles.
  testWidgets('modules à podcasts : À la Une émission / épisode, émission à la une', (tester) async {
    final api = await _page(tester, [
      _m(ModuleType.aLaUne, {'genre': 'emission', 'slug': 'e1'}),
      _m(ModuleType.aLaUne, {'genre': 'episode', 'slug': 'p2'}),
      _m(ModuleType.aLaUne, {'genre': 'episode', 'slug': 'supprime'}),
      _m(ModuleType.emissionVedette, {'emission': 'e1', 'nombre': 5}),
      _m(ModuleType.emissionVedette, {'emission': 'e3', 'nombre': 5}),
    ]);

    await _voir(tester, api, find.text('À LA UNE · ÉMISSION'));
    expect(find.text('Le réveil en musique'), findsWidgets); // HTML retiré

    await _voir(tester, api, find.text('À LA UNE · JAZZ DU SOIR'));
    expect(find.text('Épisode p2'), findsWidgets);

    await _voir(tester, api, find.text('Émission à la une'));
    await _voir(tester, api, find.text('Épisode p1'));

    // Émission sans épisode.
    await _voir(tester, api, find.text("Pas encore d'épisode en ligne."));
    // L'épisode supprimé est simplement masqué, sans erreur.
    expect(find.text('Contenu indisponible.'), findsNothing);
  });

  testWidgets('modules à articles : À la Une article, articles par tags', (tester) async {
    final api = await _page(tester, [
      _m(ModuleType.aLaUne, {'genre': 'article', 'slug': 'a2'}),
      _m(ModuleType.aLaUne, {'genre': 'article', 'slug': 'ancien'}),
      _m(ModuleType.aLaUne, {'genre': 'article', 'slug': 'supprime'}),
      _m(ModuleType.articlesTags, {
        'tags': ['musique'],
        'nombre': 5,
      }),
      _m(ModuleType.articlesTags, {
        'tags': ['inconnu'],
        'nombre': 5,
        'titre': ' Ma sélection ',
      }),
    ]);

    await _voir(tester, api, find.text('À LA UNE · ARTICLE'));
    expect(find.text('Article a2'), findsWidgets);
    await _voir(tester, api, find.text('Article ancien'));

    await _voir(tester, api, find.text('Musique'));
    await _voir(tester, api, find.text('Article a1'));

    await _voir(tester, api, find.text('Ma sélection'));
    await _voir(tester, api, find.text('Aucun article récent pour ces thèmes.'));
    // L'article supprimé (404) est masqué, sans erreur.
    expect(find.text('Contenu indisponible.'), findsNothing);
    // Détail chargé une seule fois pour les deux modules par tags.
    expect(api.nombre('/api/articles/a1'), 1);
  });

  testWidgets('À la Une : émission inconnue de l\'API -> module en erreur seulement', (tester) async {
    final api = await _page(tester, [
      _m(ModuleType.aLaUne, {'genre': 'emission', 'slug': 'e2'}), // pas de /api/shows/e2
    ]);
    await _voir(tester, api, find.text('Contenu indisponible.'));
    expect(find.text('Infos'), findsOneWidget);
  });

  group('carte d\'actualité', () {
    testWidgets('« Voir plus » charge le texte complet une seule fois', (tester) async {
      telephone(tester);
      final api = FausseApi({'/api/articles/a1': jsonArticle('a1', contenu: '<p>Texte complet</p>')});
      const news = RadioContent(
        type: RadioContentType.news,
        title: 'Article a1',
        description: 'Extrait',
        date: '05/03/2026',
        audioUrl: null,
        imageUrl: null,
        slug: 'a1',
      );
      await api.appeler(() async {
        await tester.pumpWidget(dansLAppli(const Scaffold(body: SingleChildScrollView(child: NewsCard(news: news)))));
        await attendre(tester, 1);
        expect(find.text('05/03/2026'), findsOneWidget);
        await tester.tap(find.text('Voir plus'));
        await attendre(tester, 3);
        expect(find.textContaining('Texte complet', findRichText: true), findsWidgets);
        await tester.tap(find.text('Voir moins'));
        await attendre(tester, 2);
        await tester.tap(find.text('Voir plus'));
        await attendre(tester, 2);
      });
      expect(api.nombre('/api/articles/a1'), 1);
    });
  });

  test('texteSansHtml', () {
    expect(texteSansHtml('<p>Bonjour <b>à tous</b></p>'), 'Bonjour à tous');
    expect(texteSansHtml('   '), isNull);
    expect(texteSansHtml('<p></p>'), isNull);
    expect(texteSansHtml(null), isNull);
  });

  testWidgets('appli complète : le bouton de thème change toute l\'appli, pas de lecteur au départ', (tester) async {
    telephone(tester);
    await tester.pumpWidget(RadioCampusApp(chargerRadios: () async => [_radio]));
    await attendre(tester);
    await tester.tap(find.text('Explorer'));
    await attendre(tester, 2);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.dark);
    await tester.tap(find.byTooltip('Thème clair'));
    await attendre(tester, 2);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('mode_theme'), 'light');
    // Rien en lecture : pas de mini-lecteur.
    expect(find.byTooltip('Fermer le lecteur'), findsNothing);
  });
}
