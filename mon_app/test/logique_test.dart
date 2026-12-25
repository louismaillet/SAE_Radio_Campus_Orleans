import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/models/page_module.dart';
import 'package:mon_app/models/radio_settings.dart';
import 'package:mon_app/pages/admin/admin_page.dart';
import 'package:mon_app/pages/admin/ma_page_section.dart';
import 'package:mon_app/theme/radio_palette.dart';
import 'package:mon_app/theme/theme_controller.dart';
import 'package:mon_app/villes/villes.dart';
import 'package:mon_app/widgets/modules/modules.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _radio = CampusRadio(id: 'r', name: 'R', logoUrl: null, streamUrl: 'https://flux', websiteUrl: null);

PageModule _m(ModuleType type, Map<String, dynamic> reglages) => PageModule(type: type, reglages: reglages);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('CampusRadio / RadioContent depuis le JSON', () {
    test('seul card-sm (lien 404) : pas de logo', () {
      final radio = CampusRadio.fromJson({
        'slug': 's',
        'title': 't',
        'imageUrl': {
          'card-sm': {'1x': 'x'},
        },
      });
      expect(radio.logoUrl, isNull);
    });

    test('imageUrl de forme inattendue : pas de logo, pas de plantage', () {
      expect(CampusRadio.fromJson({'slug': 's', 'title': 't', 'imageUrl': 'texte'}).logoUrl, isNull);
      expect(CampusRadio.fromJson({'slug': 's', 'title': 't', 'imageUrl': {'card': 'texte'}}).logoUrl, isNull);
    });

    test('podcast : date jj/mm/aaaa, extrait vide si absent, émission absente', () {
      final p = RadioContent.fromPodcastJson({'title': 'p', 'createdAt': '2026-03-05T10:00:00+00:00'});
      expect(p.date, '05/03/2026');
      expect(p.description, '');
      expect(p.showSlug, isNull);
      expect(p.audioUrl, isNull);
    });

    test('podcast : la date affichée est le jour local, pas le jour UTC', () {
      // Minuit et demi, heure de l'appareil (quel que soit son fuseau), envoyé en UTC par l'API.
      final utc = DateTime(2026, 3, 5, 0, 30).toUtc().toIso8601String();
      expect(RadioContent.fromPodcastJson({'title': 'p', 'createdAt': utc}).date, '05/03/2026');
      final soir = DateTime(2026, 3, 5, 23, 30).toUtc().toIso8601String();
      expect(RadioContent.fromPodcastJson({'title': 'p', 'createdAt': soir}).date, '05/03/2026');
    });

    test('article : tags mal formés ignorés', () {
      final a = RadioContent.fromNewsJson({
        'title': 'a',
        'publishedAt': 1772712000,
        'tags': {
          'member': [
            {'slug': 'ok'},
            {'slug': 3},
            'texte',
          ],
        },
      });
      expect(a.tags, ['ok']);
      expect(RadioContent.fromNewsJson({'title': 'a', 'publishedAt': 0, 'tags': []}).tags, isEmpty);
    });

    test('détail sans émissions : erreur (l\'API renvoie toujours radioshows)', () {
      expect(() => RadioDetails.fromJson({'content': 'x'}), throwsA(anything));
    });
  });

  group('filtres', () {
    final podcasts = [
      const RadioContent(
        type: RadioContentType.podcast,
        title: 'p',
        description: '',
        date: '',
        audioUrl: null,
        imageUrl: null,
        showSlug: 'e1',
      ),
    ];

    test('filtrerReplays : radio sans émission -> rien', () {
      expect(filtrerReplays(podcasts, emissionsRadio: [], selection: [], nombre: 5), isEmpty);
    });

    test('filtrerReplays : nombre 0 -> rien', () {
      expect(filtrerReplays(podcasts, emissionsRadio: ['e1'], selection: [], nombre: 0), isEmpty);
    });

    test('filtrerParTags : podcast sans tags jamais gardé', () {
      expect(filtrerParTags(podcasts, ['e1'], 5), isEmpty);
    });
  });

  group('PageModule', () {
    test('nouveau() pour chaque type est bien réglé sauf ceux qui demandent un choix', () {
      final regles = {for (final t in ModuleType.values) t: moduleBienRegle(PageModule.nouveau(t))};
      expect(regles, {
        ModuleType.aLaUne: false,
        ModuleType.actualites: true,
        ModuleType.replays: true,
        ModuleType.articlesTags: false,
        ModuleType.emissionVedette: false,
        ModuleType.direct: true,
        ModuleType.personnalise: false,
      });
    });

    test('aller-retour JSON pour chaque type', () {
      for (final t in ModuleType.values) {
        final json = jsonDecode(jsonEncode(PageModule.nouveau(t).toJson())) as Map<String, dynamic>;
        expect(PageModule.fromJson(json)!.type, t);
      }
    });

    test('réglages qui ne sont pas une map : réglages vides', () {
      expect(PageModule.fromJson({'type': 'direct', 'reglages': 'x'})!.reglages, isEmpty);
      expect(PageModule.fromJson({'type': 'direct'})!.reglages, isEmpty);
    });

    test('nombreDe : texte ou nombre à virgule -> valeur par défaut', () {
      expect(nombreDe(_m(ModuleType.actualites, {'nombre': '7'}), 5), 5);
      expect(nombreDe(_m(ModuleType.actualites, {'nombre': 7.0}), 5), 5);
      expect(nombreDe(_m(ModuleType.actualites, {'nombre': -3}), 5), 1);
      expect(nombreDe(_m(ModuleType.actualites, {'nombre': 20}), 5), 20);
    });

    test('listeDe ne garde que les textes', () {
      expect(listeDe(_m(ModuleType.articlesTags, {'tags': ['a', 1, null, 'b']}), 'tags'), ['a', 'b']);
      expect(listeDe(_m(ModuleType.articlesTags, {'tags': 'a'}), 'tags'), isEmpty);
    });

    test('moduleBienRegle : À la Une', () {
      expect(moduleBienRegle(_m(ModuleType.aLaUne, {'genre': 'article', 'slug': 'x'})), isTrue);
      expect(moduleBienRegle(_m(ModuleType.aLaUne, {'genre': 'article', 'slug': ''})), isFalse);
      expect(moduleBienRegle(_m(ModuleType.aLaUne, {'genre': 'video', 'slug': 'x'})), isFalse);
      expect(moduleBienRegle(_m(ModuleType.emissionVedette, {'emission': ''})), isFalse);
    });

    test('modulesAffichables : À la Une article/épisode gardé même sans émission connue', () {
      const details = RadioDetails(description: null, showSlugs: []);
      final modules = [
        _m(ModuleType.aLaUne, {'genre': 'article', 'slug': 'a'}),
        _m(ModuleType.aLaUne, {'genre': 'episode', 'slug': 'p'}),
      ];
      expect(modulesAffichables(modules, details).length, 2);
    });
  });

  group('Ma page (admin)', () {
    const details = RadioDetails(
      description: null,
      showSlugs: ['e1'],
      shows: [RadioShow(slug: 'e1', title: 'Matinale', imageUrl: null)],
    );

    test('resumeModule pour chaque type', () {
      expect(resumeModule(_m(ModuleType.aLaUne, {'genre': 'emission', 'slug': 'e1'}), details), 'Émission : Matinale');
      expect(resumeModule(_m(ModuleType.aLaUne, {'genre': 'episode', 'slug': 'x'}), details), 'Un épisode choisi');
      expect(resumeModule(_m(ModuleType.aLaUne, {'genre': 'article', 'slug': 'x'}), details), 'Un article choisi');
      expect(resumeModule(PageModule.nouveau(ModuleType.actualites), details), '5 derniers articles du réseau');
      expect(resumeModule(_m(ModuleType.articlesTags, {'tags': ['a', 'b']}), details), 'Tags : a, b');
      expect(resumeModule(_m(ModuleType.emissionVedette, {'emission': 'e1', 'nombre': 3}), details), 'Matinale · 3 épisodes');
      expect(resumeModule(PageModule.nouveau(ModuleType.direct), details), 'Bouton « Écouter en direct »');
    });

    test('resumeModule : émission disparue', () {
      expect(
        resumeModule(_m(ModuleType.emissionVedette, {'emission': 'zz'}), details),
        'émission introuvable · 5 épisodes',
      );
    });

    test('deplacer à la même place ne change rien', () {
      final a = PageModule.nouveau(ModuleType.actualites);
      final b = PageModule.nouveau(ModuleType.direct);
      expect(deplacer([a, b], 0, 0), [a, b]);
      expect(deplacer([a, b], 0, 1), [a, b]); // indices de ReorderableListView
    });

    test('AdminDraft.copyWith remet à null ou garde', () {
      final d = AdminDraft(afficherSite: true, couleur: Colors.red, streamUrl: 'x');
      expect(d.copyWith().couleur, Colors.red);
      expect(d.copyWith(couleur: () => null).couleur, isNull);
      expect(d.copyWith(streamUrl: () => null).streamUrl, isNull);
      expect(d.copyWith(afficherSite: false).afficherSite, isFalse);
      expect(d.copyWith(afficherSite: false).streamUrl, 'x');
    });
  });

  group('RadioSettings', () {
    test('par défaut : site web si la radio en a un', () {
      const avecSite = CampusRadio(id: 's', name: 'S', logoUrl: null, streamUrl: null, websiteUrl: 'https://s');
      expect(RadioSettings.parDefaut(avecSite).afficherSite, isTrue);
      expect(RadioSettings.parDefaut(avecSite).siteUrl, 'https://s');
      expect(RadioSettings.parDefaut(_radio).afficherSite, isFalse);
      expect(RadioSettings.parDefaut(_radio).modulesEffectifs.length, 2);
    });

    test('aller-retour JSON avec logo, couleur et flux', () {
      final avant = RadioSettings(
        radioId: 'r',
        afficherSite: true,
        siteUrl: 'https://s',
        logo: Uint8List.fromList([1, 2, 3, 255]),
        couleur: const Color(0x80FF0000),
        streamUrl: 'https://autre',
        modules: const [],
      );
      final apres = RadioSettings.fromJson(jsonDecode(jsonEncode(avant.toJson())) as Map<String, dynamic>);
      expect(apres.logo, [1, 2, 3, 255]);
      expect(apres.couleur, const Color(0x80FF0000));
      expect(apres.streamUrl, 'https://autre');
      expect(apres.siteUrl, 'https://s');
      expect(apres.modules, isEmpty);
      // Liste vide choisie par le gérant : la page reste vide (pas de modules par défaut).
      expect(apres.modulesEffectifs, isEmpty);
    });

    test('modules qui ne sont pas une liste : page par défaut', () {
      final r = RadioSettings.fromJson({'radioId': 'r', 'afficherSite': false, 'modules': 'x'});
      expect(r.modules, isNull);
    });

    test('dépôt : radio jamais réglée -> réglages par défaut', () async {
      final r = await RadioSettingsRepository.load(_radio);
      expect(r.radioId, 'r');
      expect(r.couleur, isNull);
    });

    test('dépôt : enregistrer puis relire', () async {
      await RadioSettingsRepository.save(
        RadioSettings(
          radioId: 'r',
          afficherSite: false,
          siteUrl: null,
          logo: null,
          couleur: const Color(0xFF00FF00),
          modules: [PageModule.nouveau(ModuleType.direct)],
        ),
      );
      final r = await RadioSettingsRepository.load(_radio);
      expect(r.couleur, const Color(0xFF00FF00));
      expect(r.modules!.single.type, ModuleType.direct);
    });

    test('adresseWebValide : http(s) avec un domaine', () {
      expect(adresseWebValide(' https://radio.fr/live '), isTrue);
      expect(adresseWebValide('http://radio.fr'), isTrue);
      for (final adresse in [null, '', 'www.radio.fr', 'https://', 'ftp://radio.fr', 'pas une adresse']) {
        expect(adresseWebValide(adresse), isFalse, reason: '$adresse');
      }
    });

    test('dépôt : loadTous renvoie les réglages de chaque radio enregistrée', () async {
      await RadioSettingsRepository.save(
        RadioSettings(radioId: 'a', afficherSite: false, siteUrl: null, logo: Uint8List.fromList([9]), couleur: null),
      );
      await RadioSettingsRepository.save(
        const RadioSettings(radioId: 'b', afficherSite: false, siteUrl: null, logo: null, couleur: null),
      );
      final reglages = await RadioSettingsRepository.loadTous();
      expect(reglages.keys, unorderedEquals(['a', 'b']));
      expect(reglages['a']!.logo, [9]);
      expect(reglages['b']!.logo, isNull);
    });
  });

  group('palette', () {
    test('parseHex : formats acceptés et refusés', () {
      expect(RadioPaletteResolver.parseHex('  #ABCDEF '), const Color(0xFFABCDEF));
      expect(RadioPaletteResolver.parseHex('#abc'), const Color(0xFFAABBCC));
      expect(RadioPaletteResolver.parseHex('#12345'), isNull);
      expect(RadioPaletteResolver.parseHex('#1234567'), isNull);
      expect(RadioPaletteResolver.parseHex(''), isNull);
      expect(RadioPaletteResolver.parseHex('#gggggg'), isNull);
    });

    test('immediate ignore noir, blanc et gris de l\'API', () {
      for (final terne in ['#000000', '#ffffff', '#808080']) {
        expect(RadioPaletteResolver.immediate(_radio, couleurApi: terne).source, PaletteSource.defaut);
      }
      expect(RadioPaletteResolver.immediate(_radio, couleurApi: '#e63946').source, PaletteSource.api);
    });

    test('couleur API terne : on passe à la couleur de catégorie', () {
      const radio = CampusRadio(
        id: 'r',
        name: 'R',
        logoUrl: null,
        streamUrl: null,
        websiteUrl: null,
        categoryColor: '#2154ff',
      );
      expect(RadioPaletteResolver.immediate(radio, couleurApi: '#000000').seed, const Color(0xFF2154FF));
    });

    test('couleur du gérant prioritaire en immédiat', () {
      const reglages = RadioSettings(radioId: 'r', afficherSite: false, siteUrl: null, logo: null, couleur: Colors.teal);
      final p = RadioPaletteResolver.immediate(_radio, settings: reglages, couleurApi: '#e63946');
      expect(p.source, PaletteSource.gerant);
    });

    test('sans rien : bleu du réseau', () async {
      expect(await RadioPaletteResolver.resolve(_radio), RadioPalette.defaut);
    });

    test('logo illisible : on ne plante pas, palette suivante', () async {
      final p = await RadioPaletteResolver.resolve(
        _radio,
        settings: RadioSettings(
          radioId: 'r',
          afficherSite: false,
          siteUrl: null,
          logo: Uint8List.fromList([0, 1, 2]),
          couleur: null,
        ),
        couleurApi: '#e63946',
      );
      expect(p.source, PaletteSource.api);
    });
  });

  group('thème', () {
    test('sombre par défaut', () async {
      final c = ThemeController();
      await c.load();
      expect(c.value, ThemeMode.dark);
    });

    test('basculer enregistre le choix', () async {
      final c = ThemeController();
      await c.toggle();
      expect(c.value, ThemeMode.light);
      final relu = ThemeController();
      await relu.load();
      expect(relu.value, ThemeMode.light);
      await relu.toggle();
      final encore = ThemeController();
      await encore.load();
      expect(encore.value, ThemeMode.dark);
    });
  });

  group('villes', () {
    test('normaliser', () {
      expect(normaliser('Œuvre'), 'oeuvre');
      expect(normaliser("L'Isle  -  d’Abeau"), 'l isle d abeau');
      expect(normaliser('ÉVRY'), 'evry');
    });

    test('villesDuReseau : ville vide ou espaces ignorée, espaces retirés', () {
      CampusRadio r(String id, String ville) =>
          CampusRadio(id: id, name: id, logoUrl: null, streamUrl: null, websiteUrl: null, city: ville);
      final villes = villesDuReseau([r('a', '   '), r('b', ''), r('c', ' Tours ')]);
      expect(villes.single.nom, 'Tours');
      expect(villes.single.position, isNotNull);
    });

    test('tri alphabétique sans tenir compte des accents', () {
      CampusRadio r(String ville) =>
          CampusRadio(id: ville, name: ville, logoUrl: null, streamUrl: null, websiteUrl: null, city: ville);
      expect(villesDuReseau([r('Fréjus'), r('Évry'), r('Dijon')]).map((v) => v.nom), ['Dijon', 'Évry', 'Fréjus']);
    });

    test('villes lointaines toutes présentes dans les coordonnées', () {
      expect(villesLointaines.every(coordonneesVilles.containsKey), isTrue);
    });

    test('coordonnées plausibles (latitude/longitude dans les bornes)', () {
      for (final p in coordonneesVilles.values) {
        expect(p.latitude, inInclusiveRange(-90, 90));
        expect(p.longitude, inInclusiveRange(-180, 180));
      }
    });
  });
}
