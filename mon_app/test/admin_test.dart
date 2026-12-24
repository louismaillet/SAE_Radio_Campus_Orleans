import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/pages/admin/admin_page.dart';
import 'package:mon_app/pages/login_page.dart';
import 'package:mon_app/widgets/notification_form.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'aide/fausse_api.dart';

const _radio = CampusRadio(
  id: 'radio-test',
  name: 'Radio Test',
  logoUrl: null,
  streamUrl: 'https://flux/live',
  websiteUrl: null,
  city: 'Tours',
);

const _gerant = GerantConnecte(slug: 'radio-test', utilisateur: 'gerant', motDePasse: 'secret');

Map<String, Object> _api() => {
  '/api/radios/radio-test': jsonDetails(),
  '/api/podcasts': {
    'member': [
      jsonPodcast('p1', 'e1', '2026-02-01T10:00:00+00:00'),
      jsonPodcast('p2', 'e2', '2026-01-01T10:00:00+00:00'),
      jsonPodcast('autre', 'x', '2026-03-01T10:00:00+00:00'),
    ],
  },
  '/api/articles': {
    'member': [jsonArticle('a1')],
  },
};

// Espace gérant déjà connecté. [deconnexions] compte les appels à onLogout.
class _Admin {
  _Admin(this.tester) : api = FausseApi(_api());

  final WidgetTester tester;
  final FausseApi api;
  int deconnexions = 0;

  Future<void> ouvrir() async {
    telephone(tester);
    await api.appeler(() async {
      await tester.pumpWidget(
        dansLAppli(AdminShell(radio: _radio, gerant: _gerant, onLogout: () => deconnexions++)),
      );
      await attendre(tester);
    });
  }

  // Toute action passe par le faux serveur (certaines sections chargent des données).
  Future<void> faire(Future<void> Function() action) => api.appeler(() async {
    await action();
    await attendre(tester, 3);
  });

  Future<void> section(String libelle) => faire(() => tester.tap(find.text(libelle).last));

  bool get enregistrerActif =>
      tester.widget<FloatingActionButton>(find.byType(FloatingActionButton)).onPressed != null;

  Future<Map<String, dynamic>?> reglagesEnregistres() async {
    final prefs = await SharedPreferences.getInstance();
    final texte = prefs.getString('reglages_radio-test');
    return texte == null ? null : jsonDecode(texte) as Map<String, dynamic>;
  }
}

void main() {
  setUp(preparer);

  group('Connexion', () {
    Future<void> ouvrir(WidgetTester tester) async {
      telephone(tester);
      await tester.pumpWidget(dansLAppli(const LoginPage()));
      await attendre(tester, 2);
    }

    testWidgets('champs vides : « Champ obligatoire » sous chaque champ', (tester) async {
      await ouvrir(tester);
      await tester.tap(find.text('Se connecter'));
      await attendre(tester, 1);
      expect(find.text('Champ obligatoire'), findsNWidgets(2));
    });

    testWidgets('un nom fait d\'espaces est refusé', (tester) async {
      await ouvrir(tester);
      await tester.enterText(find.byType(TextFormField).first, '   ');
      await tester.enterText(find.byType(TextFormField).last, 'x');
      await tester.tap(find.text('Se connecter'));
      await attendre(tester, 1);
      expect(find.text('Champ obligatoire'), findsOneWidget);
    });

    testWidgets('afficher / masquer le mot de passe', (tester) async {
      await ouvrir(tester);
      bool masque() => tester.widget<EditableText>(find.byType(EditableText).last).obscureText;
      expect(masque(), isTrue);
      await tester.tap(find.byTooltip('Afficher le mot de passe'));
      await tester.pump();
      expect(masque(), isFalse);
      expect(find.byTooltip('Masquer le mot de passe'), findsOneWidget);
    });

    testWidgets('serveur injoignable : message, la page reste ouverte', (tester) async {
      await ouvrir(tester);
      await tester.enterText(find.byType(TextFormField).first, 'gerant');
      await tester.enterText(find.byType(TextFormField).last, 'secret');
      await tester.tap(find.text('Se connecter'));
      await attendre(tester, 2);
      expect(find.text('Connexion impossible, vérifie ta connexion internet.'), findsOneWidget);
      expect(find.byType(LoginPage), findsOneWidget);
    });
  });

  // Page de connexion remplacée : on la referme avec un gérant, comme après un login réussi.
  testWidgets('connecté mais API en panne : message et retour, pas de chargement sans fin', (tester) async {
    telephone(tester);
    final api = FausseApi();
    await api.appeler(() async {
      await tester.pumpWidget(dansLAppli(const Scaffold(body: Text('accueil'))));
      final navigateur = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigateur.push(MaterialPageRoute<void>(builder: (_) => const AdminPage())));
      await attendre(tester);
      expect(find.byType(LoginPage), findsOneWidget);
      navigateur.pop(_gerant);
      await attendre(tester);
    });
    expect(find.byType(AdminPage), findsNothing);
    expect(find.text('Impossible de charger ta radio, vérifie ta connexion internet.'), findsOneWidget);
  });

  group('Espace gérant', () {
    // En premier : les podcasts sont gardés en mémoire dans l'environnement du premier test qui les charge.
    testWidgets('tableau de bord : chiffres de la radio, rien à enregistrer', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      expect(find.text('Bonjour !'), findsOneWidget);
      expect(find.text('Tableau de bord'), findsOneWidget);
      expect(find.text('Podcasts publiés'), findsOneWidget);
      expect(find.text('2'), findsWidgets); // 2 podcasts de la radio, 2 émissions
      expect(find.text('Actif'), findsOneWidget);
      expect(admin.enregistrerActif, isFalse);
    });

    testWidgets('navigation entre les cinq sections', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      final sections = {'Apparence': 'Apparence', 'Ma page': 'Ma page', 'Flux': 'Flux audio', 'Notifs': 'Notifications'};
      for (final e in sections.entries) {
        await admin.section(e.key);
        expect(find.text(e.value), findsWidgets);
      }
      await admin.section('Accueil');
      expect(find.text('Bonjour !'), findsOneWidget);
    });

    testWidgets('flux : adresse invalide refusée', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.section('Flux');
      expect(find.text("Fourni par l'API"), findsOneWidget);
      await admin.faire(() => tester.tap(find.text('Modifier…')));
      await tester.enterText(find.byType(TextFormField), 'pas une adresse');
      await admin.faire(() => tester.tap(find.text('Valider')));
      expect(find.text('Adresse invalide (elle doit commencer par https://)'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'ftp://flux/live');
      await admin.faire(() => tester.tap(find.text('Valider')));
      expect(find.text('Adresse invalide (elle doit commencer par https://)'), findsOneWidget);
    });

    testWidgets('flux personnalisé : enregistré, puis retour au flux de l\'API', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.section('Flux');
      await admin.faire(() => tester.tap(find.text('Modifier…')));
      await tester.enterText(find.byType(TextFormField), ' https://autre/live ');
      await admin.faire(() => tester.tap(find.text('Valider')));
      expect(find.text('Personnalisé'), findsOneWidget);
      expect(admin.enregistrerActif, isTrue);

      await admin.faire(() => tester.tap(find.text('Enregistrer')));
      expect(find.text('Réglages enregistrés.'), findsOneWidget);
      expect((await admin.reglagesEnregistres())!['streamUrl'], 'https://autre/live');
      expect(admin.enregistrerActif, isFalse);

      await admin.faire(() => tester.tap(find.text("Revenir au flux de l'API")));
      expect(find.text("Fourni par l'API"), findsOneWidget);
      expect(admin.enregistrerActif, isTrue);
    });

    testWidgets('flux en http : avertissement', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.section('Flux');
      await admin.faire(() => tester.tap(find.text('Modifier…')));
      await tester.enterText(find.byType(TextFormField), 'http://autre/live');
      await admin.faire(() => tester.tap(find.text('Valider')));
      expect(find.textContaining('Ce flux est en http'), findsOneWidget);
    });

    testWidgets('apparence : site web sans adresse refusé, puis enregistré', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.section('Apparence');
      await admin.faire(() => tester.tap(find.text('Mon site web')));
      expect(admin.enregistrerActif, isTrue);
      await admin.faire(() => tester.tap(find.text('Enregistrer')));
      expect(find.text("Indique l'adresse de ton site web."), findsOneWidget);
      expect(await admin.reglagesEnregistres(), isNull);

      // Sans https:// : la page de la radio planterait.
      await tester.enterText(find.widgetWithText(TextField, 'Adresse du site'), 'www.radio-test.fr');
      await admin.faire(() => tester.tap(find.text('Enregistrer')));
      expect(await admin.reglagesEnregistres(), isNull);

      await tester.enterText(find.widgetWithText(TextField, 'Adresse du site'), 'https://radio-test.fr');
      await admin.faire(() => tester.tap(find.text('Enregistrer')));
      final enregistres = (await admin.reglagesEnregistres())!;
      expect(enregistres['afficherSite'], isTrue);
      expect(enregistres['siteUrl'], 'https://radio-test.fr');
    });

    testWidgets('Ma page : modules par défaut et ajout du Direct (une seule fois)', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.section('Ma page');
      expect(find.text('Derniers replays'), findsOneWidget);
      expect(find.text('10 derniers · toutes les émissions'), findsOneWidget);
      expect(find.text('5 derniers articles du réseau'), findsOneWidget);
      expect(find.text('Rétablir la page par défaut'), findsNothing);

      await admin.faire(() => tester.tap(find.text('Ajouter un module')));
      await admin.faire(() => tester.tap(find.widgetWithText(ListTile, 'Direct')));
      expect(find.text('Bouton « Écouter en direct »'), findsOneWidget);
      expect(find.text('Rétablir la page par défaut'), findsOneWidget);
      expect(admin.enregistrerActif, isTrue);

      await admin.faire(() => tester.tap(find.text('Ajouter un module')));
      expect(find.text('Déjà sur ta page'), findsOneWidget);
      final direct = tester.widget<ListTile>(find.widgetWithText(ListTile, 'Déjà sur ta page'));
      expect(direct.enabled, isFalse);
    });

    testWidgets('Ma page : émission à la une réglée, articles par tags non réglé', (tester) async {
      final admin = _Admin(tester);
      admin.api.reponses['/api/tags'] = {
        'member': [
          {'slug': 'musique', 'name': 'Musique'},
        ],
      };
      await admin.ouvrir();
      await admin.section('Ma page');

      await admin.faire(() => tester.tap(find.text('Ajouter un module')));
      await admin.faire(() => tester.tap(find.text('Émission à la une')));
      await admin.faire(() => tester.tap(find.text('Matinale')));
      await admin.faire(() => tester.tap(find.text('Valider')));
      expect(find.text('Matinale · 5 épisodes'), findsOneWidget);

      await admin.faire(() => tester.tap(find.text('Ajouter un module')));
      await admin.faire(() => tester.tap(find.text('Articles par tags')));
      await admin.faire(() => tester.tap(find.text('Annuler')));
      // Annuler ajoute quand même le module, signalé comme non affiché.
      await admin.faire(() => tester.drag(find.byType(Scrollable).first, const Offset(0, -400)));
      expect(find.text('Non réglé · non affiché'), findsOneWidget);
    });

    testWidgets('Ma page : retirer un module puis rétablir la page par défaut', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.section('Ma page');
      await admin.faire(() => tester.tap(find.byTooltip('Retirer').first));
      expect(find.text('Derniers replays'), findsNothing);
      expect(find.text('Actualités'), findsOneWidget);
      await admin.faire(() => tester.tap(find.text('Rétablir la page par défaut')));
      expect(find.text('Derniers replays'), findsOneWidget);
      expect(admin.enregistrerActif, isFalse);
    });

    testWidgets('déconnexion sans modification : immédiate', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.faire(() => tester.tap(find.byTooltip('Plus')));
      await admin.faire(() => tester.tap(find.text('Déconnexion')));
      expect(admin.deconnexions, 1);
    });

    testWidgets('déconnexion avec modifications : confirmation « Rester » / « Quitter »', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.section('Apparence');
      await admin.faire(() => tester.tap(find.text('Mon site web')));

      await admin.faire(() => tester.tap(find.byTooltip('Plus')));
      await admin.faire(() => tester.tap(find.text('Déconnexion')));
      expect(find.text('Modifications non enregistrées'), findsOneWidget);
      await admin.faire(() => tester.tap(find.text('Rester')));
      expect(admin.deconnexions, 0);

      await admin.faire(() => tester.tap(find.byTooltip('Plus')));
      await admin.faire(() => tester.tap(find.text('Déconnexion')));
      await admin.faire(() => tester.tap(find.text('Quitter')));
      expect(admin.deconnexions, 1);
    });

    testWidgets('« Voir ma page » ouvre la page de la radio', (tester) async {
      final admin = _Admin(tester);
      await admin.ouvrir();
      await admin.faire(() => tester.tap(find.byTooltip('Plus')));
      await admin.faire(() => tester.tap(find.text('Voir ma page')));
      expect(find.text('RADIO TEST 88.3 FM'), findsOneWidget);
    });
  });

  group('Formulaire de notification', () {
    Future<void> ouvrir(WidgetTester tester, GerantConnecte gerant) async {
      telephone(tester);
      await tester.pumpWidget(
        dansLAppli(Scaffold(body: ListView(children: [NotificationForm(radio: _radio, gerant: gerant)]))),
      );
    }

    testWidgets('gérant d\'une radio : pas d\'envoi à tout le monde', (tester) async {
      await ouvrir(tester, _gerant);
      expect(find.text('Envoyer à tous les utilisateurs'), findsNothing);
    });

    testWidgets('gérant national : peut écrire à tout le monde', (tester) async {
      await ouvrir(tester, const GerantConnecte(slug: 'radio-campus-france', utilisateur: 'n', motDePasse: 'm'));
      expect(find.text('Seulement les auditeurs de Radio Test.'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(find.text('Toutes les radios (Radio Campus France).'), findsOneWidget);
    });

    testWidgets('titre ou texte vide : refusé', (tester) async {
      await ouvrir(tester, _gerant);
      await tester.enterText(find.widgetWithText(TextField, 'Titre'), 'Concert');
      await tester.tap(find.text('Envoyer'));
      await tester.pump();
      expect(find.text('Écris un titre et un texte.'), findsOneWidget);
    });

    testWidgets('serveur injoignable : message et bouton de nouveau actif', (tester) async {
      await ouvrir(tester, _gerant);
      await tester.enterText(find.widgetWithText(TextField, 'Titre'), 'Concert');
      await tester.enterText(find.widgetWithText(TextField, 'Message'), 'Ce soir à 20 h');
      await tester.tap(find.text('Envoyer'));
      await attendre(tester, 2);
      expect(find.text('Envoi impossible, vérifie ta connexion internet.'), findsOneWidget);
      final bouton = tester.widget<ButtonStyleButton>(
        find.ancestor(of: find.text('Envoyer'), matching: find.bySubtype<ButtonStyleButton>()),
      );
      expect(bouton.enabled, isTrue);
      // Le texte n'est pas effacé : le gérant peut réessayer.
      expect(find.text('Ce soir à 20 h'), findsOneWidget);
    });
  });
}
