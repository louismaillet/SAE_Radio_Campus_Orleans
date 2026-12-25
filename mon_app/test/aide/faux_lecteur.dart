import 'dart:async';

import 'package:audioplayers/audioplayers.dart' show PlayerState;
import 'package:mon_app/player/lecteur.dart';

// Lecteur sans son : chaque lecture attend que le test la termine.
class FauxLecteur implements Lecteur {
  final etat = StreamController<PlayerState>.broadcast(sync: true);
  final duree = StreamController<Duration>.broadcast(sync: true);
  final lectures = <String, Completer<void>>{};
  int arrets = 0;

  @override
  Stream<PlayerState> get onPlayerStateChanged => etat.stream;
  @override
  Stream<Duration> get onDurationChanged => duree.stream;
  @override
  Stream<Duration> get onPositionChanged => const Stream.empty();
  @override
  Stream<void> get onPlayerComplete => const Stream.empty();
  @override
  Future<void> play(String url) => (lectures[url] = Completer<void>()).future;
  @override
  Future<void> stop() async => arrets++;
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async => throw Exception('réseau coupé');
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> dispose() async {}
}
