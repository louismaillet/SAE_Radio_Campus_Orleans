import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/pages/admin/admin_page.dart';
import 'package:mon_app/pages/login_page.dart';

import 'aide/fausse_api.dart';

GerantConnecte _gerant(String slug) => GerantConnecte(slug: slug, utilisateur: 'gerant', motDePasse: 'secret');

Map<String, Object> _reponses() => {
  '/api/radios': {
    'member': [jsonRadio('radio-test', 'Radio Test', ville: 'Tours')],
  },
  '/api/radios/radio-test': jsonDetails(),
  '/api/podcasts': {'member': <Object>[]},
  '/api/articles': {'member': <Object>[]},
};

// Ouvre l'espace gérant par-dessus une page, comme dans l'appli.
Future<void> _ouvrir(WidgetTester tester, FausseApi api) => api.appeler(() async {
  await tester.pumpWidget(
    dansLAppli(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (context) => const AdminPage())),
          child: const Text('Page précédente'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Page précédente'));
  await attendre(tester);
});

// Comme si le serveur avait accepté les identifiants.
Future<void> _connecter(WidgetTester tester, FausseApi api, {String slug = 'radio-test'}) => api.appeler(() async {
  final connexion = tester.widget<LoginPage>(find.byType(LoginPage)).onConnecte(_gerant(slug));
  await attendre(tester);
  await connexion;
  await attendre(tester);
});

void main() {
  setUp(preparer);

  testWidgets('liste des radios injoignable : message, on reste sur la connexion', (tester) async {
    telephone(tester);
    final api = FausseApi();
    await _ouvrir(tester, api);
    await _connecter(tester, api);
    expect(find.text('Connexion impossible, vérifie ta connexion internet.'), findsOneWidget);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('l\'espace gérant s\'ouvre sur la connexion ; retour ramène à l\'appli', (tester) async {
    telephone(tester);
    await _ouvrir(tester, FausseApi(_reponses()));
    expect(find.text('Se connecter'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await attendre(tester, 3);
    expect(find.byType(LoginPage), findsNothing);
    expect(find.text('Page précédente'), findsOneWidget);
  });

  testWidgets('radio inconnue : message, on reste sur la connexion', (tester) async {
    telephone(tester);
    final api = FausseApi(_reponses());
    await _ouvrir(tester, api);
    await _connecter(tester, api, slug: 'inconnue');
    expect(find.text('Radio introuvable : inconnue'), findsOneWidget);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('connexion puis déconnexion : retour à l\'appli', (tester) async {
    telephone(tester);
    final api = FausseApi(_reponses());
    await _ouvrir(tester, api);
    await _connecter(tester, api);
    expect(find.text('Bonjour !'), findsOneWidget);
    await api.appeler(() async {
      await tester.tap(find.byTooltip('Plus'));
      await attendre(tester, 3);
      await tester.tap(find.text('Déconnexion'));
      await attendre(tester, 3);
    });
    expect(find.byType(AdminPage), findsNothing);
    expect(find.text('Page précédente'), findsOneWidget);
  });
}
