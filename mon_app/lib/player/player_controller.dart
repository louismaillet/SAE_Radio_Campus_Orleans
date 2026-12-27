import 'dart:async';

import 'package:audioplayers/audioplayers.dart' show PlayerState;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lecteur.dart';

// Ce qui est en cours de lecture : un direct ou un podcast.
class PlayerTrack {
  const PlayerTrack({
    required this.url,
    required this.title,
    required this.subtitle,
    required this.isLive,
    this.artworkUrl,
    this.artworkBytes,
    this.accent,
  });

  final String url;
  final String title; // nom de l'émission ou de la radio
  final String subtitle; // nom de la radio, ou "En direct"
  final bool isLive;
  final String? artworkUrl;
  final Uint8List? artworkBytes; // logo envoyé par le gérant
  final Color? accent; // couleur de la radio, reprise par le lecteur
}

// Un seul lecteur audio pour toute l'appli : le lecteur du bas d'écran
// et tous les boutons "lecture" passent par lui.
class PlayerController extends ChangeNotifier {
  // [lecteur] : remplaçable dans les tests (pas de plugin audio).
  PlayerController({Lecteur? lecteur}) : _player = lecteur ?? Lecteur() {
    _abonnements.addAll([
      _player.onPlayerStateChanged.listen((etat) {
        _playing = etat == PlayerState.playing;
        notifyListeners();
      }),
      _player.onDurationChanged.listen((duree) {
        _duration = duree;
        notifyListeners();
      }, onError: _coupure),
      // La position change très souvent : elle a son propre notifier
      // pour ne pas reconstruire toute l'appli plusieurs fois par seconde.
      _player.onPositionChanged.listen((p) => position.value = p),
      _player.onPlayerComplete.listen((_) {
        position.value = Duration.zero;
        _playing = false;
        _termine = true;
        notifyListeners();
      }, onError: _coupure),
    ]);
  }

  static const String _messageErreur = 'Lecture impossible pour le moment.';

  // Le flux s'est coupé pendant l'écoute (les erreurs de chargement passent par _lancer).
  void _coupure(Object _) {
    if (_track == null || _loading) {
      return;
    }
    _error = _messageErreur;
    _playing = false;
    notifyListeners();
  }

  final Lecteur _player;
  final List<StreamSubscription<Object?>> _abonnements = [];
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  PlayerTrack? _track;
  bool _playing = false;
  bool _loading = false;
  bool _termine = false; // podcast écouté jusqu'au bout : le lecteur a libéré sa source
  int _essai = 0; // change à chaque lancement ou fermeture, pour ignorer un ancien chargement
  Duration? _duration;
  String? _error;

  PlayerTrack? get track => _track;
  bool get isPlaying => _playing;
  bool get isLoading => _loading;
  Duration? get duration => _duration;
  String? get error => _error;

  // Ce morceau est-il celui du lecteur ? (pour afficher pause sur le bon bouton)
  bool isCurrent(String url) => _track?.url == url;
  bool isPlayingUrl(String url) => isCurrent(url) && (_playing || _loading);

  // Lance un morceau. Si c'est celui en cours, on met en pause / reprend.
  Future<void> play(PlayerTrack track) async {
    HapticFeedback.lightImpact();
    if (isCurrent(track.url) && _error == null) {
      return toggle();
    }
    _track = track;
    _duration = null;
    position.value = Duration.zero;
    await _lancer();
  }

  Future<void> toggle() async {
    final track = _track;
    if (track == null || _loading) {
      return;
    }
    HapticFeedback.selectionClick();
    if (_playing) {
      // Un direct ne se met pas en pause : on l'arrête, et on reprendra en direct.
      await (track.isLive ? _player.stop() : _player.pause());
      return;
    }
    if (track.isLive || _error != null || _termine) {
      await _lancer();
    } else {
      try {
        await _player.resume();
      } catch (_) {
        _error = _messageErreur;
        notifyListeners();
      }
    }
  }

  Future<void> _lancer() async {
    _essai++;
    final essai = _essai;
    _loading = true;
    _error = null;
    _termine = false;
    notifyListeners();
    String? erreur;
    try {
      await _player.play(_track!.url);
    } catch (_) {
      // Flux coupé, adresse http bloquée par le navigateur...
      erreur = _messageErreur;
    }
    // Un autre morceau a été lancé (ou le lecteur fermé) pendant le chargement.
    if (essai != _essai) {
      if (_track == null) {
        await _player.stop(); // fermé : le son a pu démarrer juste après
      }
      return;
    }
    if (erreur != null) {
      _error = erreur;
      _playing = false;
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> seek(Duration cible) async {
    if (_loading || _termine) {
      return;
    }
    // Tout de suite, sans attendre le lecteur : le curseur suit le doigt et les ±10 s s'ajoutent.
    position.value = cible;
    await _player.seek(cible);
  }

  // Recule ou avance dans le podcast, sans sortir de ses limites.
  Future<void> skip(Duration decalage) {
    var cible = position.value + decalage;
    final duree = _duration;
    if (cible < Duration.zero) {
      cible = Duration.zero;
    } else if (duree != null && cible > duree) {
      cible = duree;
    }
    return seek(cible);
  }

  // Ferme le lecteur du bas.
  Future<void> close() async {
    // D'abord l'affichage : le mini-lecteur balayé doit disparaître immédiatement (Dismissible l'exige).
    _essai++;
    _track = null;
    _error = null;
    _loading = false;
    _playing = false;
    notifyListeners();
    await _player.stop();
  }

  @override
  void dispose() {
    _essai++;
    for (final abonnement in _abonnements) {
      abonnement.cancel();
    }
    position.dispose();
    _player.dispose();
    super.dispose();
  }
}

// Donne accès au lecteur depuis n'importe quel widget :
// PlayerScope.of(context).play(...)
class PlayerScope extends InheritedNotifier<PlayerController> {
  const PlayerScope({required PlayerController controller, required super.child, super.key})
    : super(notifier: controller);

  // Se reconstruit quand l'état du lecteur change.
  static PlayerController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlayerScope>()!.notifier!;

  // Juste pour appeler une action (dans un onPressed), sans s'abonner.
  static PlayerController read(BuildContext context) => context.getInheritedWidgetOfExactType<PlayerScope>()!.notifier!;
}
