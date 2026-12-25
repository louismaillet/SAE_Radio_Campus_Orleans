import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mon_app/models/bloc.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/models/page_module.dart';
import 'package:mon_app/models/radio_settings.dart';
import 'package:mon_app/pages/admin/admin_page.dart';
import 'package:mon_app/pages/admin/editeur_module.dart';
import 'package:mon_app/pages/login_page.dart';
import 'package:mon_app/pages/radio_details_page.dart';
import 'package:mon_app/widgets/modules/module_personnalise.dart';

import 'aide/fausse_api.dart';

const _radio = CampusRadio(id: 'radio-test', name: 'Radio Test', logoUrl: null, streamUrl: null, websiteUrl: null);
const _gerant = GerantConnecte(slug: 'radio-test', utilisateur: 'gerant', motDePasse: 'secret');
const _enregistrer = '/rest/v1/rpc/enregistrer_reglages';

FausseApi _api() => FausseApi({
  '/api/radios/radio-test': jsonDetails(),
  '/api/podcasts': {
    'member': [jsonPodcast('p1', 'e1', '2026-02-01T10:00:00+00:00')],
  },
  '/api/articles': {
    'member': [jsonArticle('a1')],
  },
  '/api/articles/a1': jsonArticle('a1'),
});

Future<void> _faire(WidgetTester tester, FausseApi api, Future<void> Function() action) => api.appeler(() async {
  await action();
  await attendre(tester, 3);
});

Future<void> _toucher(WidgetTester tester, FausseApi api, Finder cible) => _faire(tester, api, () async {
  await tester.ensureVisible(cible);
  await tester.pump();
  await tester.tap(cible);
});

// Ouvre « Ma page » puis l'éditeur d'un nouveau module personnalisé.
Future<void> _ouvrirEditeur(WidgetTester tester, FausseApi api) async {
  telephone(tester);
  await _faire(
    tester,
    api,
    () => tester.pumpWidget(dansLAppli(AdminShell(radio: _radio, gerant: _gerant, onLogout: () {}))),
  );
  await _toucher(tester, api, find.text('Ma page').last);
  await _toucher(tester, api, find.text('Ajouter un module'));
  await _toucher(tester, api, find.text('Module personnalisé'));
  expect(find.byType(EditeurModule), findsOneWidget);
}

void main() {
  setUp(() {
    preparer();
    RadioRepository.viderCache(); // les podcasts gardés en mémoire appartiennent au test précédent
  });

  testWidgets('créer un module depuis un exemple, le compléter et le publier', (tester) async {
    final api = _api();
    await _ouvrirEditeur(tester, api);
    await _toucher(tester, api, find.text('Nous soutenir'));
    await defilerJusqua(tester, find.text('À compléter · non affiché'));
    await _toucher(tester, api, find.text('À compléter · non affiché'));

    // Adresse incorrecte : refusée, la fenêtre reste ouverte.
    await tester.enterText(find.widgetWithText(TextFormField, 'Adresse (https://...)'), 'don.fr');
    await _toucher(tester, api, find.text('Valider').last);
    expect(find.textContaining('Adresse invalide'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Adresse (https://...)'), 'https://don.fr');
    await _toucher(tester, api, find.text('Valider').last);
    expect(find.text('Faire un don → https://don.fr'), findsOneWidget);

    await _toucher(tester, api, find.text('Valider'));
    expect(find.byType(EditeurModule), findsNothing);
    await _toucher(tester, api, find.text('Enregistrer'));
    expect(find.text('Réglages enregistrés.'), findsOneWidget);

    final envoi = jsonDecode(api.appels.lastWhere((r) => r.url.path == _enregistrer).body) as Map<String, dynamic>;
    final modules = (envoi['p_donnees'] as Map)['modules'] as List;
    expect(modules.length, 3); // les deux modules par défaut + le nouveau
    final module = PageModule.fromJson(modules.last as Map<String, dynamic>)!;
    expect(module.reglages['titre'], 'Nous soutenir');
    expect(blocsDe(module).last.reglages['valeur'], 'https://don.fr');
  });

  testWidgets('ajouter un texte et une liste, aperçu à jour, puis retirer', (tester) async {
    final api = _api();
    await _ouvrirEditeur(tester, api);
    await _toucher(tester, api, find.text('Ajouter un bloc'));
    await _toucher(tester, api, find.text('Texte'));
    await _toucher(tester, api, find.text('Valider').last);
    expect(find.text('Écris un texte.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Texte'), 'Bienvenue');
    await _toucher(tester, api, find.text('Valider').last);

    await defilerJusqua(tester, find.text('Ajouter un bloc'));
    await _toucher(tester, api, find.text('Ajouter un bloc'));
    await _toucher(tester, api, find.text('Liste'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Gauche'), '20 h');
    await tester.enterText(find.widgetWithText(TextFormField, 'Droite'), 'Concert');
    await _toucher(tester, api, find.text('Valider').last);

    Finder dansLApercu(String texte) =>
        find.descendant(of: find.byType(ModulePersonnalise), matching: find.text(texte));
    await defilerJusqua(tester, dansLApercu('Concert'));
    expect(dansLApercu('Bienvenue'), findsOneWidget);
    await _toucher(tester, api, find.byTooltip('Retirer le bloc').first);
    expect(dansLApercu('Bienvenue'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quitter l\'éditeur : confirmation seulement après une modification', (tester) async {
    final api = _api();
    await _ouvrirEditeur(tester, api);
    await _toucher(tester, api, find.byType(BackButton));
    expect(find.byType(EditeurModule), findsNothing);

    await _toucher(tester, api, find.text('Ajouter un module'));
    await _toucher(tester, api, find.text('Module personnalisé'));
    await tester.enterText(find.widgetWithText(TextField, 'Titre du module'), 'Agenda');
    await _toucher(tester, api, find.byType(BackButton));
    expect(find.text('Modifications non enregistrées'), findsOneWidget);
    await _toucher(tester, api, find.text('Quitter'));
    expect(find.byType(EditeurModule), findsNothing);
    expect(find.text('Agenda'), findsNothing);
  });

  testWidgets('enregistrement refusé : message, et on peut réessayer', (tester) async {
    final api = _api();
    api.reponses[_enregistrer] = false;
    await _ouvrirEditeur(tester, api);
    await _toucher(tester, api, find.text('Agenda'));
    await _toucher(tester, api, find.text('Valider'));
    await _toucher(tester, api, find.text('Enregistrer'));
    expect(find.text('Identifiants refusés, reconnecte-toi.'), findsOneWidget);
    final bouton = tester.widget<FloatingActionButton>(find.byType(FloatingActionButton));
    expect(bouton.onPressed, isNotNull);
  });

  testWidgets('réglages en ligne illisibles : pas d\'édition, puis « Réessayer »', (tester) async {
    telephone(tester);
    final api = _api();
    api.reponses['/rest/v1/rpc/lire_reglages'] = 'panne';
    await _faire(
      tester,
      api,
      () => tester.pumpWidget(dansLAppli(AdminShell(radio: _radio, gerant: _gerant, onLogout: () {}))),
    );
    expect(find.text('Impossible de charger tes réglages en ligne.'), findsOneWidget);
    api.reponses.remove('/rest/v1/rpc/lire_reglages');
    await _toucher(tester, api, find.text('Réessayer'));
    expect(find.text('Tableau de bord'), findsOneWidget);
  });

  testWidgets('page de la radio : tous les blocs venus du serveur, dans les trois styles', (tester) async {
    telephone(tester);
    final api = _api();
    final image = base64Encode(img.encodeJpg(img.Image(width: 40, height: 20)));
    final blocs = [
      Bloc(TypeBloc.texte, {'texte': 'Bienvenue', 'grand': true}),
      Bloc(TypeBloc.image, {'image': image, 'description': 'Affiche'}),
      Bloc(TypeBloc.liste, {
        'lignes': [
          {'gauche': '20 h', 'droite': 'Concert'},
        ],
      }),
      Bloc(TypeBloc.contenus, {'genre': 'episode', 'slugs': ['p1', 'supprime']}),
      Bloc(TypeBloc.contenus, {'genre': 'article', 'slugs': ['a1', 'supprime']}),
      Bloc(TypeBloc.separateur),
      Bloc(TypeBloc.bouton, {'texte': 'Réserver', 'action': 'lien', 'valeur': 'https://radio.fr'}),
      Bloc(TypeBloc.bouton, {'texte': 'Incomplet', 'action': 'lien', 'valeur': ''}),
    ];
    api.reponses['/rest/v1/rpc/lire_reglages'] = RadioSettings(
      radioId: 'radio-test',
      afficherSite: false,
      siteUrl: null,
      logo: null,
      couleur: null,
      modules: [
        for (final style in ['simple', 'carte', 'colore'])
          PageModule(
            type: ModuleType.personnalise,
            reglages: {'titre': 'Module $style', 'icone': 'musique', 'style': style, 'blocs': blocs},
          ),
      ],
    ).toJson();
    await _faire(tester, api, () => tester.pumpWidget(dansLAppli(const RadioDetailsPage(radio: _radio))));
    for (final style in ['simple', 'carte', 'colore']) {
      await api.appeler(() => defilerJusqua(tester, find.text('Module $style')));
    }
    await attendre(tester, 3);
    expect(find.text('Bienvenue'), findsWidgets);
    expect(find.text('Concert'), findsWidgets);
    expect(find.text('Épisode p1'), findsWidgets);
    expect(find.text('Article a1'), findsWidgets);
    expect(find.text('Réserver'), findsWidgets);
    expect(find.text('Incomplet'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
