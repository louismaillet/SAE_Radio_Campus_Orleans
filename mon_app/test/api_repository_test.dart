import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mon_app/models/campus_radio.dart';

// Faux serveur : chemin de l'API -> JSON renvoyé. Les requêtes reçues sont notées dans [appels].
class _FausseApi {
  _FausseApi(this.reponses);

  final Map<String, Object> reponses;
  final List<http.Request> appels = [];

  MockClient get client => MockClient((requete) async {
    appels.add(requete);
    final corps = reponses[requete.url.path];
    if (corps == null) {
      return http.Response('introuvable', 404);
    }
    // En octets UTF-8, comme le vrai serveur : vérifie que les accents survivent.
    return http.Response.bytes(utf8.encode(jsonEncode(corps)), 200);
  });

  Future<T> appeler<T>(Future<T> Function() f) => http.runWithClient(f, () => client);
}

Map<String, dynamic> _podcast(String slug, String emission, String date, {bool publie = true}) => {
  'title': 'Podcast $slug',
  'slug': slug,
  'createdAt': date,
  'published': publie,
  'mediaUrl': 'https://exemple/$slug.mp3',
  'radioshow': {'slug': emission, 'title': 'Émission $emission'},
};

void main() {
  group('getRadios', () {
    test('lit la liste, avec site officiel, logo, couleur et slogan', () async {
      final api = _FausseApi({
        '/api/radios': {
          'member': [
            {
              'slug': 'radio-campus-orleans',
              'title': 'Radio Campus Orléans',
              'mediaUrl': 'http://flux/orleans',
              'city': 'Orléans',
              'contentExcerpt': 'Présentation',
              'category': {'color': '#2154ff'},
              'playerMetadata': {'title': 'La radio étudiante'},
              'websiteUrl': 'https://facebook.com/orleans',
              'imageUrl': {
                'card': {'1x': 'https://img/card.png'},
                'card-sm': {'1x': 'https://img/404.png'},
              },
            },
            {'slug': 'radio-inconnue', 'title': 'Sans site', 'websiteUrl': 'https://instagram.com/x'},
          ],
        },
      });

      final radios = await api.appeler(RadioRepository.getRadios);

      expect(radios.length, 2);
      final orleans = radios.first;
      expect(orleans.id, 'radio-campus-orleans');
      expect(orleans.name, 'Radio Campus Orléans');
      expect(orleans.streamUrl, 'http://flux/orleans');
      expect(orleans.city, 'Orléans');
      expect(orleans.excerpt, 'Présentation');
      expect(orleans.categoryColor, '#2154ff');
      expect(orleans.slogan, 'La radio étudiante');
      expect(orleans.logoUrl, 'https://img/card.png');
      // Le websiteUrl de l'API (Facebook) est ignoré : on prend la table des sites officiels.
      expect(orleans.websiteUrl, 'https://orleans.radiocampus.org/');

      final inconnue = radios.last;
      expect(inconnue.websiteUrl, isNull);
      expect(inconnue.logoUrl, isNull);
      expect(inconnue.streamUrl, isNull);
    });

    test('appelle /api/radios en HTTPS avec l\'en-tête JSON-LD', () async {
      final api = _FausseApi({
        '/api/radios': {'member': []},
      });
      await api.appeler(RadioRepository.getRadios);
      final requete = api.appels.single;
      expect(requete.url.scheme, 'https');
      expect(requete.url.host, 'api.radiocampus.org');
      expect(requete.headers['Accept'], 'application/ld+json');
    });

    test('liste vide', () async {
      final api = _FausseApi({
        '/api/radios': {'member': []},
      });
      expect(await api.appeler(RadioRepository.getRadios), isEmpty);
    });

    test('réponse qui n\'est pas du JSON : erreur (la page affiche « Réessayer »)', () async {
      final client = MockClient((_) async => http.Response('panne', 500));
      expect(http.runWithClient(RadioRepository.getRadios, () => client), throwsA(isA<FormatException>()));
    });

    test('404 : IntrouvableException', () async {
      expect(_FausseApi({}).appeler(RadioRepository.getRadios), throwsA(isA<IntrouvableException>()));
    });
  });

  group('getDetails', () {
    test('description, émissions et coordonnées', () async {
      final api = _FausseApi({
        '/api/radios/r1': {
          'content': '<p>Bonjour</p>',
          'catchPhrase': 'RADIO 88.3 FM',
          'backgroundColor': '#ff0000',
          'address': '1 rue',
          'email': 'a@b.fr',
          'radioshows': {
            'member': [
              {
                'slug': 'e1',
                'title': 'Émission 1',
                'imageUrl': {
                  'card': {'1x': 'https://img/e1.png'},
                },
              },
              {'slug': 'e2', 'title': 'Émission 2'},
            ],
          },
        },
      });

      final details = await api.appeler(() => RadioRepository.getDetails('r1'));

      expect(details.description, '<p>Bonjour</p>');
      expect(details.showSlugs, ['e1', 'e2']);
      expect(details.shows.map((s) => s.title), ['Émission 1', 'Émission 2']);
      expect(details.shows.first.imageUrl, 'https://img/e1.png');
      expect(details.shows.last.imageUrl, isNull);
      expect(details.catchPhrase, 'RADIO 88.3 FM');
      expect(details.backgroundColor, '#ff0000');
      expect(details.address, '1 rue');
      expect(details.email, 'a@b.fr');
    });
  });

  group('getNews / getArticle / getTags / getShow', () {
    test('getNews demande les plus récents et lit les articles', () async {
      final api = _FausseApi({
        '/api/articles': {
          'member': [
            {'title': 'A1', 'slug': 'a1', 'publishedAt': 1772712000, 'contentExcerpt': 'extrait'},
          ],
        },
      });
      final news = await api.appeler(() => RadioRepository.getNews(nombre: 3));
      expect(news.single.title, 'A1');
      expect(news.single.type, RadioContentType.news);
      expect(news.single.description, 'extrait');
      expect(api.appels.single.url.queryParameters, {'itemsPerPage': '3', 'order[publishedAt]': 'desc'});
    });

    test('getArticle lit le texte complet et les tags', () async {
      final api = _FausseApi({
        '/api/articles/a1': {
          'title': 'A1',
          'slug': 'a1',
          'publishedAt': 1772712000,
          'content': '<p>Texte</p>',
          'tags': {
            'member': [
              {'slug': 'musique'},
            ],
          },
        },
      });
      final article = await api.appeler(() => RadioRepository.getArticle('a1'));
      expect(article.contenu, '<p>Texte</p>');
      expect(article.tags, ['musique']);
    });

    test('getTags trie par nom sans tenir compte de la casse', () async {
      final api = _FausseApi({
        '/api/tags': {
          'member': [
            {'slug': 'z', 'name': 'zoo'},
            {'slug': 'a', 'name': 'Art'},
            {'slug': 'm', 'name': 'musique'},
          ],
        },
      });
      final tags = await api.appeler(RadioRepository.getTags);
      expect(tags.map((t) => t.nom), ['Art', 'musique', 'zoo']);
      expect(tags.first.slug, 'a');
    });

    test('getShow lit le détail d\'une émission', () async {
      final api = _FausseApi({
        '/api/shows/e1': {'slug': 'e1', 'title': 'Émission 1', 'content': '<p>desc</p>'},
      });
      final show = await api.appeler(() => RadioRepository.getShow('e1'));
      expect(show.slug, 'e1');
      expect(show.titre, 'Émission 1');
      expect(show.description, '<p>desc</p>');
      expect(show.imageUrl, isNull);
    });
  });

  // Les podcasts et articles détaillés sont gardés en mémoire (cache statique) :
  // l'ordre des tests de ce groupe compte (échec, puis succès, puis cache).
  group('cache des podcasts', () {
    test('une erreur n\'est pas gardée en cache', () async {
      final api = _FausseApi({});
      await expectLater(api.appeler(() => RadioRepository.getPodcastsRadio(['e1'])), throwsA(anything));
    });

    test('filtre la radio et les publiés, trie du plus récent au plus ancien', () async {
      final api = _FausseApi({
        '/api/podcasts': {
          'member': [
            _podcast('vieux', 'e1', '2026-01-01T10:00:00+00:00'),
            _podcast('autre-radio', 'x', '2026-06-01T10:00:00+00:00'),
            _podcast('brouillon', 'e1', '2026-07-01T10:00:00+00:00', publie: false),
            _podcast('recent', 'e2', '2026-05-01T10:00:00+00:00'),
          ],
        },
      });
      final podcasts = await api.appeler(() => RadioRepository.getPodcastsRadio(['e1', 'e2']));
      expect(podcasts.map((p) => p.slug), ['recent', 'vieux']);
      expect(podcasts.first.showTitle, 'Émission e2');
      expect(podcasts.first.date, '01/05/2026');
      expect(api.appels.single.url.queryParameters['itemsPerPage'], '300');
    });

    test('deuxième appel : aucune requête réseau', () async {
      final api = _FausseApi({});
      final podcasts = await api.appeler(() => RadioRepository.getPodcastsRadio(['e1']));
      expect(podcasts.map((p) => p.slug), ['vieux']);
      expect(api.appels, isEmpty);
    });

    test('getContent = podcasts de la radio puis actualités', () async {
      final api = _FausseApi({
        '/api/articles': {
          'member': [
            {'title': 'News', 'slug': 'n', 'publishedAt': 1772712000},
          ],
        },
      });
      final contenu = await api.appeler(() => RadioRepository.getContent(['e1']));
      expect(contenu.map((c) => c.type), [RadioContentType.podcast, RadioContentType.news]);
    });
  });

  group('articles détaillés', () {
    test('charge la liste puis le détail de chaque article, et garde le résultat', () async {
      final api = _FausseApi({
        '/api/articles': {
          'member': [
            {'slug': 'a1'},
            {'slug': 'a2'},
          ],
        },
        '/api/articles/a1': {
          'title': 'A1',
          'slug': 'a1',
          'publishedAt': 1772712000,
          'tags': {
            'member': [
              {'slug': 't'},
            ],
          },
        },
        '/api/articles/a2': {'title': 'A2', 'slug': 'a2', 'publishedAt': 1772712000},
      });
      final articles = await api.appeler(RadioRepository.getArticlesDetailles);
      expect(articles.map((a) => a.title), ['A1', 'A2']);
      expect(articles.first.tags, ['t']);
      expect(api.appels.length, 3);

      final encore = await _FausseApi({}).appeler(RadioRepository.getArticlesDetailles);
      expect(encore.length, 2);
    });
  });
}
