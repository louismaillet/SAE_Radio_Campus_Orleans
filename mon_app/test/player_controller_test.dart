import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart' show PlayerState;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mon_app/player/lecteur.dart';
import 'package:mon_app/player/player_controller.dart';
import 'package:mon_app/player/player_notification.dart';
import 'package:mon_app/widgets/bottom_player.dart';
import 'package:mon_app/widgets/images.dart';

import 'aide/fausse_api.dart';

// Lecteur sans plugin : note les appels, et chaque lecture attend que le test la termine.
class _FauxLecteur implements Lecteur {
  final appels = <String>[];
  bool reseauCoupe = false;
  final lectures = <String, Completer<void>>{};
  final etat = StreamController<PlayerState>.broadcast();
  final duree = StreamController<Duration>.broadcast();
  final positions = StreamController<Duration>.broadcast();
  final fin = StreamController<void>.broadcast();

  @override
  Stream<PlayerState> get onPlayerStateChanged => etat.stream;
  @override
  Stream<Duration> get onDurationChanged => duree.stream;
  @override
  Stream<Duration> get onPositionChanged => positions.stream;
  @override
  Stream<void> get onPlayerComplete => fin.stream;

  @override
  Future<void> play(String url) {
    appels.add('play $url');
    return (lectures[url] = Completer<void>()).future;
  }

  @override
  Future<void> pause() async {
    appels.add('pause');
    etat.add(PlayerState.paused);
  }

  @override
  Future<void> resume() async {
    appels.add('resume');
    if (reseauCoupe) {
      throw Exception('réseau coupé');
    }
    etat.add(PlayerState.playing);
  }

  // Comme le vrai plugin : l'état change avant la fin de l'appel.
  @override
  Future<void> stop() async {
    appels.add('stop');
    etat.add(PlayerState.stopped);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  @override
  Future<void> seek(Duration position) async => appels.add('seek ${position.inSeconds}');
  @override
  Future<void> dispose() async {}
}

PlayerTrack _piste(String url, {bool isLive = false}) =>
    PlayerTrack(url: url, title: 'Titre $url', subtitle: 'Radio', isLive: isLive);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(preparer);

  late _FauxLecteur faux;
  late PlayerController player;
  setUp(() {
    faux = _FauxLecteur();
    player = PlayerController(lecteur: faux);
  });

  Future<void> lancer(String url, {bool isLive = false}) async {
    final lecture = player.play(_piste(url, isLive: isLive));
    faux.etat.add(PlayerState.playing);
    faux.lectures[url]!.complete();
    await lecture;
    await pumpEventQueue();
  }

  test('changer de morceau pendant le chargement : l\'échec de l\'ancien ne touche pas le nouveau', () async {
    final a = player.play(_piste('a'));
    final b = player.play(_piste('b'));
    faux.lectures['a']!.completeError(Exception('interrompu'));
    await a;
    expect(player.error, isNull);
    expect(player.isLoading, isTrue);
    faux.lectures['b']!.complete();
    await b;
    expect(player.isLoading, isFalse);
    expect(player.isCurrent('b'), isTrue);
  });

  test('erreur puis nouvel essai réussi : le message disparaît', () async {
    final a = player.play(_piste('a'));
    faux.lectures['a']!.completeError(Exception('coupé'));
    await a;
    expect(player.error, isNotNull);
    final essai = player.toggle();
    faux.lectures['a']!.complete();
    await essai;
    expect(player.error, isNull);
  });

  test('flux coupé pendant l\'écoute : erreur affichée', () async {
    await lancer('a', isLive: true);
    expect(player.isPlaying, isTrue);
    faux.fin.addError(Exception('réseau perdu'));
    await pumpEventQueue();
    expect(player.isPlaying, isFalse);
    expect(player.error, isNotNull);
  });

  test('podcast terminé : « Lecture » le relance depuis le début', () async {
    await lancer('a');
    faux.etat.add(PlayerState.completed);
    faux.fin.add(null);
    await pumpEventQueue();
    faux.appels.clear();
    unawaited(player.toggle());
    // La source est libérée à la fin : reprendre (resume) ne jouerait rien.
    expect(faux.appels, ['play a']);
  });

  test('deux appuis rapides sur +30 s avancent de 60 s', () async {
    await lancer('a');
    faux.duree.add(const Duration(minutes: 10));
    await pumpEventQueue();
    await Future.wait([player.skip(const Duration(seconds: 30)), player.skip(const Duration(seconds: 30))]);
    expect(faux.appels.last, 'seek 60');
  });

  test('notification : « pause » en pause ne relance pas, la durée du podcast est transmise', () async {
    final notification = PlayerNotification(player);
    await lancer('a');
    faux.duree.add(const Duration(minutes: 3));
    await pumpEventQueue();
    expect(notification.mediaItem.value!.duration, const Duration(minutes: 3));

    await notification.pause();
    await pumpEventQueue();
    faux.appels.clear();
    await notification.pause();
    expect(faux.appels, isEmpty);
    await notification.play();
    await pumpEventQueue();
    await notification.play();
    expect(faux.appels, ['resume']);
  });

  test('fermer pendant le chargement : le son qui démarre après est coupé', () async {
    final a = player.play(_piste('a'));
    await player.close();
    faux.appels.clear();
    faux.lectures['a']!.complete();
    await a;
    expect(faux.appels, ['stop']);
    expect(player.error, isNull);
  });

  test('reprise d\'un podcast sans réseau : message au lieu d\'un plantage', () async {
    await lancer('a');
    await player.toggle();
    await pumpEventQueue();
    faux.reseauCoupe = true;
    await player.toggle();
    expect(player.error, 'Lecture impossible pour le moment.');
  });

  testWidgets('logo envoyé illisible : icône à la place', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: RadioLogo(bytes: Uint8List.fromList([1, 2, 3]))));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.radio_rounded), findsOneWidget);
  });

  group('mini-lecteur', () {
    Future<void> afficher(WidgetTester tester) async {
      telephone(tester);
      final cle = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        PlayerScope(
          controller: player,
          child: MaterialApp(
            navigatorKey: cle,
            builder: (context, child) => Column(
              children: [
                Expanded(child: child!),
                BottomPlayer(navigatorKey: cle),
              ],
            ),
            home: const Scaffold(),
          ),
        ),
      );
      final lecture = player.play(_piste('a'));
      faux.etat.add(PlayerState.playing);
      faux.lectures['a']!.complete();
      await lecture;
      await attendre(tester, 2);
    }

    testWidgets('le glisser sur le côté le ferme sans erreur', (tester) async {
      await afficher(tester);
      await tester.fling(find.byType(Dismissible), const Offset(400, 0), 2000);
      await attendre(tester, 4);
      expect(tester.takeException(), isNull);
      expect(player.track, isNull);
      expect(find.byType(Dismissible), findsNothing);
    });

    testWidgets('lecteur fermé ailleurs (notification) : le plein écran se ferme aussi', (tester) async {
      await afficher(tester);
      await tester.tap(find.text('Titre a'));
      await attendre(tester, 3);
      expect(find.byType(FullPlayer), findsOneWidget);
      unawaited(player.close());
      await attendre(tester, 4);
      expect(find.byType(FullPlayer), findsNothing);
    });

    testWidgets('« Fermer le lecteur » ne ferme que la feuille', (tester) async {
      await afficher(tester);
      await tester.tap(find.text('Titre a'));
      await attendre(tester, 3);
      await tester.tap(find.text('Fermer le lecteur'));
      await attendre(tester, 4);
      expect(find.byType(FullPlayer), findsNothing);
      expect(find.byType(Scaffold), findsOneWidget);
    });
  });
}
