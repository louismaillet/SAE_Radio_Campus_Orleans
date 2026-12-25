import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mon_app/models/campus_radio.dart';
import 'package:mon_app/models/radio_settings.dart';
import 'package:mon_app/services/serveur_reglages.dart';

import 'aide/fausse_api.dart';

const _radio = CampusRadio(id: 'r', name: 'R', logoUrl: null, streamUrl: null, websiteUrl: null);
const _lire = '/rest/v1/rpc/lire_reglages';
const _tous = '/rest/v1/rpc/lire_tous_reglages';
const _enregistrer = '/rest/v1/rpc/enregistrer_reglages';

RadioSettings _reglages(String flux) => RadioSettings(
  radioId: 'r',
  afficherSite: false,
  siteUrl: null,
  logo: null,
  couleur: null,
  streamUrl: flux,
);

Future<T> _enPanne<T>(Future<T> Function() f, {int code = 500, String corps = 'panne'}) =>
    http.runWithClient(f, () => MockClient((_) async => http.Response(corps, code)));

void main() {
  setUp(preparer);

  test('les réglages en ligne passent avant la copie, puis servent hors ligne', () async {
    await RadioSettingsRepository.save(_reglages('https://ancien'));
    final api = FausseApi({_lire: _reglages('https://nouveau').toJson()});
    expect((await api.appeler(() => RadioSettingsRepository.load(_radio))).streamUrl, 'https://nouveau');
    expect((await _enPanne(() => RadioSettingsRepository.load(_radio))).streamUrl, 'https://nouveau');
  });

  test('espace gérant : erreur si le serveur est en panne, pas une vieille copie', () async {
    await RadioSettingsRepository.save(_reglages('https://ancien'));
    expect(_enPanne(() => RadioSettingsRepository.loadPourModifier(_radio)), throwsA(isA<ServeurException>()));
  });

  test('publier envoie le compte et les réglages', () async {
    final api = FausseApi();
    await api.appeler(() => RadioSettingsRepository.publier(_reglages('https://f'), 'lille', 'secret'));
    final requete = api.appels.singleWhere((r) => r.url.path == _enregistrer);
    final corps = jsonDecode(requete.body) as Map<String, dynamic>;
    expect(corps['p_utilisateur'], 'lille');
    expect(corps['p_mot_de_passe'], 'secret');
    expect((corps['p_donnees'] as Map)['streamUrl'], 'https://f');
  });

  test('refus du serveur : rien n\'est gardé sur l\'appareil', () async {
    final api = FausseApi({_enregistrer: false});
    await expectLater(
      api.appeler(() => RadioSettingsRepository.publier(_reglages('https://f'), 'x', 'y')),
      throwsA(isA<ServeurException>()),
    );
    expect((await _enPanne(() => RadioSettingsRepository.load(_radio))).streamUrl, isNull);
  });

  test('message écrit dans la fonction SQL', () async {
    await expectLater(
      _enPanne(
        () => ServeurReglages.enregistrer({}, 'x', 'y'),
        code: 400,
        corps: '{"message":"Trop lourd"}',
      ),
      throwsA(isA<ServeurException>().having((e) => e.message, 'message', 'Trop lourd')),
    );
  });

  test('liste : les réglages en ligne remplacent les copies', () async {
    await RadioSettingsRepository.save(_reglages('https://ancien'));
    final api = FausseApi({
      _tous: {'r': _reglages('https://nouveau').toJson()},
    });
    final tous = await api.appeler(RadioSettingsRepository.loadTous);
    expect(tous['r']!.streamUrl, 'https://nouveau');
  });
}
