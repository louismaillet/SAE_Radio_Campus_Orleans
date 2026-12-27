import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/pages/admin/notifications_section.dart';
import 'package:mon_app/pages/login_page.dart';
import 'package:mon_app/player/player_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'aide/fausse_api.dart';
import 'aide/faux_lecteur.dart';

const _radio = CampusRadio(id: 'radio-brest', name: 'Radio Brest', logoUrl: null, streamUrl: null, websiteUrl: null);
const _gerant = GerantConnecte(slug: 'radio-brest', utilisateur: 'brest', motDePasse: 'secret');

// Demandes reçues par la fonction envoyer-notification, et sa réponse.
final List<Map<String, dynamic>> _demandes = [];
late http.Response Function(Map<String, dynamic> demande) _repondre;

http.Response _json(Object corps, [int code = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(corps)),
  code,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _notification(int id, {bool? autorisee}) => {
  'id': id,
  'radio_auteur': 'radio-campus-france',
  'titre': 'Festival $id',
  'texte': 'Ce soir',
  'envoyee_le': '2026-12-24T18:30:00+00:00',
  'autorisee': autorisee,
};

// Le client Supabase encode ses demandes dans un autre isolate : il faut du vrai temps,
// en plus du temps simulé des tests.
Future<void> _patienter(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _ouvrir(WidgetTester tester, {bool recues = true}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FausseApi({
    '/api/radios': {
      'member': [jsonRadio('radio-campus-france', 'Radio Campus France')],
    },
  });
  await api.appeler(() async {
    await tester.pumpWidget(
      dansLAppli(
        const Scaffold(body: NotificationsSection(radio: _radio, gerant: _gerant)),
        lecteur: PlayerController(lecteur: FauxLecteur()),
      ),
    );
    if (recues) {
      await tester.tap(find.text('Reçues'));
    }
    await _patienter(tester);
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    preparer();
    await Supabase.initialize(
      url: 'https://test.supabase.co',
      publishableKey: 'cle',
      httpClient: MockClient((requete) async {
        final demande = jsonDecode(requete.body) as Map<String, dynamic>;
        _demandes.add(demande);
        return _repondre(demande);
      }),
      authOptions: const FlutterAuthClientOptions(localStorage: EmptyLocalStorage(), detectSessionInUri: false),
    );
  });

  setUp(() {
    preparer();
    _demandes.clear();
    _repondre = (_) => _json({'notifications': <Object>[]});
  });

  testWidgets('aucune notification reçue', (tester) async {
    await _ouvrir(tester);
    expect(find.text('Aucune notification reçue des autres radios.'), findsOneWidget);
    expect(_demandes.single['action'], 'lister');
    expect(_demandes.single['utilisateur'], 'brest');
  });

  testWidgets('liste : nom de la radio, boutons seulement si on n\'a pas répondu', (tester) async {
    _repondre = (_) => _json({
      'notifications': [_notification(1), _notification(2, autorisee: true), _notification(3, autorisee: false)],
    });
    await _ouvrir(tester);
    expect(find.textContaining('Radio Campus France'), findsNWidgets(3));
    expect(find.text('Autoriser'), findsOneWidget);
    expect(find.text('Refuser'), findsOneWidget);
    expect(find.text('Autorisée'), findsOneWidget);
    expect(find.text('Refusée'), findsOneWidget);
  });

  for (final accepter in [true, false]) {
    testWidgets('${accepter ? 'autoriser' : 'refuser'} : envoyé au serveur, puis affiché', (tester) async {
      _repondre = (demande) => demande['action'] == 'lister'
          ? _json({
              'notifications': [_notification(7)],
            })
          : _json({'ok': true});
      await _ouvrir(tester);
      await tester.tap(find.text(accepter ? 'Autoriser' : 'Refuser'));
      await _patienter(tester);
      expect(_demandes.last['action'], 'decider');
      expect(_demandes.last['notificationId'], 7);
      expect(_demandes.last['autorisee'], accepter);
      expect(find.text(accepter ? 'Autorisée' : 'Refusée'), findsOneWidget);
      expect(find.text('Autoriser'), findsNothing);
    });
  }

  testWidgets('décision refusée par le serveur : message, boutons toujours là', (tester) async {
    _repondre = (demande) => demande['action'] == 'lister'
        ? _json({
            'notifications': [_notification(7)],
          })
        : _json({'erreur': 'Firebase a refusé.'}, 502);
    await _ouvrir(tester);
    await tester.tap(find.text('Autoriser'));
    await _patienter(tester);
    expect(find.text('Firebase a refusé.'), findsOneWidget);
    expect(find.text('Autoriser'), findsOneWidget);
  });

  testWidgets('chargement en erreur : « Réessayer »', (tester) async {
    _repondre = (_) => _json({'erreur': 'panne'}, 500);
    await _ouvrir(tester);
    expect(find.text('Impossible de charger les notifications reçues.'), findsOneWidget);
    _repondre = (_) => _json({'notifications': <Object>[]});
    await tester.tap(find.text('Réessayer'));
    await _patienter(tester);
    expect(find.text('Aucune notification reçue des autres radios.'), findsOneWidget);
  });

  testWidgets('envoi : mes auditeurs par défaut, toutes les radios avec l\'interrupteur', (tester) async {
    _repondre = (_) => _json({'ok': true});
    await _ouvrir(tester, recues: false);
    Future<void> envoyer() async {
      await tester.enterText(find.widgetWithText(TextField, 'Titre'), 'Concert');
      await tester.enterText(find.widgetWithText(TextField, 'Message'), 'Ce soir');
      await tester.tap(find.widgetWithText(FilledButton, 'Envoyer'));
      await _patienter(tester);
    }

    await envoyer();
    expect(_demandes.last['radioId'], 'radio-brest');
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await envoyer();
    expect(_demandes.last['radioId'], 'national');
  });
}
