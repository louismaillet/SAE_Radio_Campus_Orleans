import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mon_app/models/bloc.dart';
import 'package:mon_app/models/page_module.dart';
import 'package:mon_app/pages/admin/ma_page_section.dart';
import 'package:mon_app/services/reduire_image.dart';
import 'package:mon_app/widgets/modules/modules.dart';

PageModule _module(List<Bloc> blocs) => PageModule(
  type: ModuleType.personnalise,
  reglages: {'titre': 'Agenda', 'blocs': [for (final b in blocs) b.toJson()]},
);

Bloc _bouton(String action, String valeur) =>
    Bloc(TypeBloc.bouton, {'texte': 'Clique', 'action': action, 'valeur': valeur});

void main() {
  test('aller-retour JSON : ordre et réglages gardés, type inconnu ignoré', () {
    final json = jsonDecode(jsonEncode(_module([
      Bloc(TypeBloc.texte, {'texte': 'Bonjour'}),
      Bloc(TypeBloc.separateur),
    ]).toJson())) as Map<String, dynamic>;
    ((json['reglages'] as Map)['blocs'] as List).insert(1, {'type': 'video', 'reglages': {}});
    final blocs = blocsDe(PageModule.fromJson(json)!);
    expect(blocs.map((b) => b.type), [TypeBloc.texte, TypeBloc.separateur]);
    expect(blocs.first.reglages['texte'], 'Bonjour');
  });

  test('blocs absents ou mal formés : liste vide', () {
    expect(blocsDe(PageModule.nouveau(ModuleType.personnalise)), isEmpty);
    expect(blocsDe(const PageModule(type: ModuleType.personnalise, reglages: {'blocs': 'x'})), isEmpty);
  });

  test('bouton : seulement http(s), mail et téléphone', () {
    expect(cibleBouton(_bouton('lien', ' https://radio.fr/don ')).toString(), 'https://radio.fr/don');
    expect(cibleBouton(_bouton('mail', 'contact@radio.fr')).toString(), 'mailto:contact@radio.fr');
    expect(cibleBouton(_bouton('telephone', '02 38.00-00 00')).toString(), 'tel:0238000000');
    for (final faux in [
      _bouton('lien', 'javascript:alert(1)'),
      _bouton('lien', 'radio.fr'),
      _bouton('mail', 'contact'),
      _bouton('telephone', 'appelle-moi'),
    ]) {
      expect(cibleBouton(faux), isNull, reason: '${faux.reglages['valeur']}');
    }
  });

  test('un module sans bloc complet n\'est pas affiché', () {
    expect(moduleBienRegle(_module([])), isFalse);
    expect(moduleBienRegle(_module([Bloc(TypeBloc.separateur)])), isFalse);
    expect(moduleBienRegle(_module([Bloc(TypeBloc.texte, {'texte': '   '})])), isFalse);
    expect(moduleBienRegle(_module([Bloc(TypeBloc.texte, {'texte': 'ok'})])), isTrue);
  });

  test('liste : les lignes vides ne comptent pas', () {
    final bloc = Bloc(TypeBloc.liste, {
      'lignes': [
        {'gauche': ' ', 'droite': ''},
        {'droite': 'Concert'},
      ],
    });
    expect(lignesDe(bloc).length, 1);
  });

  test('exemples : affichables, avec un bouton à compléter', () {
    for (final exemple in exemplesModule()) {
      expect(moduleBienRegle(_module(exemple.blocs)), isTrue);
      expect(iconesModule[exemple.icone], isNotNull);
      expect(blocBienRegle(exemple.blocs.last), isFalse);
    }
  });

  test('nom dans la liste des modules', () {
    expect(nomModule(_module([])), 'Agenda');
    expect(nomModule(PageModule.nouveau(ModuleType.personnalise)), 'Module personnalisé');
  });

  test('image réduite à 1000 px, en JPG sur fond blanc', () {
    final grande = img.Image(width: 1600, height: 800, numChannels: 4); // transparente
    final reduite = img.decodeJpg(reduireImage(img.encodePng(grande))!)!;
    expect([reduite.width, reduite.height], [1000, 500]);
    expect(reduite.getPixel(10, 10).r, greaterThan(250));
    expect(reduireImage(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
