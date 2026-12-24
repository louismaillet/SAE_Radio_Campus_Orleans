import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/models/radio_settings.dart';
import 'package:mon_app/pages/accueil_page.dart';
import 'package:mon_app/pages/explorer_page.dart';
import 'package:mon_app/pages/home_page.dart';
import 'package:mon_app/pages/login_page.dart';
import 'package:mon_app/pages/radio_details_page.dart';
import 'package:mon_app/services/radio_choisie.dart';
import 'package:mon_app/widgets/cards.dart';
import 'package:mon_app/widgets/images.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'aide/fausse_api.dart';

CampusRadio _radio(String id, String nom, String ville) =>
    CampusRadio(id: id, name: nom, logoUrl: null, streamUrl: 'https://flux/$id', websiteUrl: null, city: ville);

final _radios = [
  _radio('radio-tours', 'Radio Campus Tours', 'Tours'),
  _radio('radio-orleans', 'Radio Campus Orléans', 'Orléans'),
  _radio('phenix', 'Radio Phénix', 'Caen'), // nom sans la ville
];

// Détail des trois radios, pour les pages qui s'ouvrent.
final _api = {
  for (final r in _radios) '/api/radios/${r.id}': jsonDetails(),
  '/api/radios': {
    'member': [for (final r in _radios) jsonRadio(r.id, r.name, ville: r.city)],
  },
  '/api/articles': {'member': []},
};

Future<void> _explorer(
  WidgetTester tester, {
  Future<List<CampusRadio>>? radios,
  Future<void> Function()? onRafraichir,
  FausseApi? api,
}) async {
  telephone(tester);
  await (api ?? FausseApi(_api)).appeler(() async {
    await tester.pumpWidget(
      dansLAppli(ExplorerPage(radios: radios ?? Future.value(_radios), onRafraichir: onRafraichir ?? () async {})),
    );
    await attendre(tester, 2);
  });
}

void main() {
  setUp(preparer);

  group('Explorer', () {
    testWidgets('liste des radios, nombre et pied de page', (tester) async {
      await _explorer(tester);
      expect(find.text('Les radios du réseau'), findsOneWidget);
      expect(find.text('3 radios associatives et étudiantes'), findsOneWidget);
      expect(find.byType(RadioCard), findsNWidgets(3));
      expect(find.text('Radio Phénix'), findsOneWidget);
      expect(find.text('Caen'), findsOneWidget);
      await defilerJusqua(tester, find.textContaining('Radio Campus France ·'));
      expect(find.textContaining('3 radios du réseau'), findsOneWidget);
    });

    testWidgets('recherche par nom, sans tenir compte de la casse', (tester) async {
      await _explorer(tester);
      await tester.enterText(find.byType(TextField), 'TOURS');
      await tester.pump();
      expect(find.byType(RadioCard), findsOneWidget);
      expect(find.text('Radio Campus Tours'), findsOneWidget);
    });

    testWidgets('recherche par ville', (tester) async {
      await _explorer(tester);
      await tester.enterText(find.byType(TextField), 'caen');
      await tester.pump();
      expect(find.text('Radio Phénix'), findsOneWidget);
      expect(find.byType(RadioCard), findsOneWidget);
    });

    testWidgets('recherche sans accents', (tester) async {
      await _explorer(tester);
      await tester.enterText(find.byType(TextField), 'orleans');
      await tester.pump();
      expect(find.text('Radio Campus Orléans'), findsOneWidget);
    });

    testWidgets('flux choisi par le gérant : lancé aussi depuis la carte de la radio', (tester) async {
      await _explorer(tester);
      await RadioSettingsRepository.save(
        const RadioSettings(
          radioId: 'phenix',
          afficherSite: false,
          siteUrl: null,
          logo: null,
          couleur: null,
          streamUrl: 'https://flux/gerant',
        ),
      );
      await attendre(tester, 2);
      final boutons = tester.widgetList<PlayFab>(find.byType(PlayFab)).map((b) => b.track.url);
      expect(boutons, contains('https://flux/gerant'));
      expect(boutons, isNot(contains('https://flux/phenix')));
    });

    testWidgets('recherche sans résultat', (tester) async {
      await _explorer(tester);
      await tester.enterText(find.byType(TextField), '  zzz ');
      await tester.pump();
      expect(find.byType(RadioCard), findsNothing);
      expect(find.text('Aucune radio pour « zzz ».'), findsOneWidget);
    });

    testWidgets('chargement : squelettes', (tester) async {
      await _explorer(tester, radios: Completer<List<CampusRadio>>().future);
      expect(find.byType(Skeleton), findsWidgets);
      expect(find.byType(RadioCard), findsNothing);
      expect(find.text('3 radios associatives et étudiantes'), findsNothing);
    });

    testWidgets('erreur : message et « Réessayer » appelle le rechargement', (tester) async {
      var rechargements = 0;
      await _explorer(
        tester,
        radios: Future.delayed(const Duration(milliseconds: 10), () => throw Exception('hors ligne')),
        onRafraichir: () async => rechargements++,
      );
      expect(find.text('Impossible de charger les radios.'), findsOneWidget);
      await tester.tap(find.text('Réessayer'));
      expect(rechargements, 1);
    });

    testWidgets('choisir une radio : proposée comme radio par défaut', (tester) async {
      await _explorer(tester);
      await tester.tap(find.text('Radio Campus Tours'));
      await attendre(tester, 2);
      expect(find.textContaining('En faire votre radio par défaut ?'), findsOneWidget);
      await tester.tap(find.text('Radio par défaut'));
      await attendre(tester, 2);
      expect(RadioChoisie.courante.value, 'radio-tours');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(RadioChoisie.cle), 'radio-tours');
    });

    testWidgets('« Juste écouter » ouvre la radio sans la mémoriser', (tester) async {
      final api = FausseApi(_api);
      await _explorer(tester, api: api);
      await api.appeler(() async {
        await tester.tap(find.text('Radio Phénix'));
        await attendre(tester, 2);
        await tester.tap(find.text('Juste écouter'));
        await attendre(tester);
      });
      expect(find.byType(RadioDetailsPage), findsOneWidget);
      expect(RadioChoisie.courante.value, isNull);
    });

    testWidgets('fermer la feuille sans choisir : rien ne se passe', (tester) async {
      await _explorer(tester);
      await tester.tap(find.text('Radio Campus Tours'));
      await attendre(tester, 2);
      await tester.tapAt(const Offset(180, 40)); // au-dessus de la feuille
      await attendre(tester, 2);
      expect(find.text('Juste écouter'), findsNothing);
      expect(find.byType(RadioDetailsPage), findsNothing);
      expect(RadioChoisie.courante.value, isNull);
    });

    testWidgets('radio par défaut déjà choisie : la radio s\'ouvre directement', (tester) async {
      RadioChoisie.courante.value = 'radio-orleans';
      final api = FausseApi(_api);
      await _explorer(tester, api: api);
      await api.appeler(() async {
        await tester.tap(find.text('Radio Campus Tours'));
        await attendre(tester);
      });
      expect(find.text('Juste écouter'), findsNothing);
      expect(find.byType(RadioDetailsPage), findsOneWidget);
    });

    testWidgets('« Espace gérant » ouvre la connexion', (tester) async {
      final api = FausseApi(_api);
      await _explorer(tester, api: api);
      await api.appeler(() async {
        await tester.tap(find.byTooltip('Espace gérant'));
        await attendre(tester);
      });
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.text('Se connecter'), findsOneWidget);
    });
  });

  group('Écran principal (HomePage)', () {
    Future<void> afficher(WidgetTester tester, Future<List<CampusRadio>> Function() charger, FausseApi api) async {
      telephone(tester);
      await api.appeler(() async {
        await tester.pumpWidget(dansLAppli(HomePage(chargerRadios: charger)));
        await attendre(tester);
      });
    }

    testWidgets('sans radio mémorisée : la carte des villes', (tester) async {
      await afficher(tester, () async => _radios, FausseApi(_api));
      expect(find.byType(AccueilPage), findsOneWidget);
      expect(find.byType(RadioDetailsPage), findsNothing);
    });

    testWidgets('radio mémorisée : sa page s\'ouvre dans l\'onglet Accueil', (tester) async {
      SharedPreferences.setMockInitialValues({RadioChoisie.cle: 'radio-orleans'});
      await afficher(tester, () async => _radios, FausseApi(_api));
      expect(find.byType(RadioDetailsPage), findsOneWidget);
      expect(find.text('RADIO TEST 88.3 FM'), findsOneWidget);
    });

    testWidgets('radio mémorisée disparue du réseau : retour à la carte', (tester) async {
      SharedPreferences.setMockInitialValues({RadioChoisie.cle: 'radio-fermee'});
      await afficher(tester, () async => _radios, FausseApi(_api));
      expect(find.byType(AccueilPage), findsOneWidget);
      expect(find.byType(RadioDetailsPage), findsNothing);
    });

    testWidgets('la liste des radios n\'est chargée qu\'une fois pour les deux onglets', (tester) async {
      var appels = 0;
      await afficher(tester, () async {
        appels++;
        return _radios;
      }, FausseApi(_api));
      await tester.tap(find.text('Explorer'));
      await attendre(tester, 2);
      expect(find.byType(RadioCard), findsNWidgets(3));
      expect(appels, 1);
    });

    testWidgets('choisir une radio par défaut dans Explorer bascule sur Accueil', (tester) async {
      final api = FausseApi(_api);
      await afficher(tester, () async => _radios, api);
      await api.appeler(() async {
        await tester.tap(find.text('Explorer'));
        await attendre(tester, 2);
        await tester.tap(find.text('Radio Campus Tours'));
        await attendre(tester, 2);
        await tester.tap(find.text('Radio par défaut'));
        await attendre(tester);
      });
      final barre = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(barre.selectedIndex, 0);
      expect(find.byType(RadioDetailsPage), findsOneWidget);
    });

    testWidgets('« Réessayer » après une panne recharge la liste', (tester) async {
      var appels = 0;
      final api = FausseApi(_api);
      await afficher(tester, () async {
        appels++;
        // L'erreur arrive après l'affichage, comme une vraie requête qui échoue.
        if (appels == 1) await Future<void>.delayed(const Duration(milliseconds: 500), () => throw Exception('hors ligne'));
        return _radios;
      }, api);
      await api.appeler(() async {
        await tester.tap(find.text('Explorer'));
        await attendre(tester, 2);
        await tester.tap(find.text('Réessayer'));
        await attendre(tester, 2);
      });
      expect(appels, 2);
      expect(find.text('Impossible de charger les radios.'), findsNothing);
      expect(find.byType(RadioCard), findsNWidgets(3));
    });

    testWidgets('ouvrir une radio depuis Explorer avec une radio par défaut : pas de logo en double', (tester) async {
      SharedPreferences.setMockInitialValues({RadioChoisie.cle: 'radio-orleans'});
      final api = FausseApi(_api);
      await afficher(tester, () async => _radios, api);
      await api.appeler(() async {
        await tester.tap(find.text('Explorer'));
        await attendre(tester, 2);
        await tester.tap(find.text('Radio Campus Tours'));
        await attendre(tester);
      });
      expect(tester.takeException(), isNull);
      expect(find.byType(RadioDetailsPage), findsOneWidget);
    });
  });
}
