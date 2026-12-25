import 'package:flutter/material.dart';

import 'page_module.dart';
import 'radio_settings.dart';

// Les blocs que le gérant assemble dans un module personnalisé.
enum TypeBloc {
  texte('Texte', Icons.notes_rounded),
  image('Image', Icons.image_rounded),
  bouton('Bouton', Icons.smart_button_rounded),
  liste('Liste', Icons.format_list_bulleted_rounded),
  contenus('Podcasts ou articles', Icons.podcasts_rounded),
  separateur('Séparateur', Icons.horizontal_rule_rounded);

  const TypeBloc(this.nom, this.icone);

  final String nom;
  final IconData icone;
}

// Un bloc : son type et ses réglages.
// Réglages selon le type :
//   texte      {texte, grand: bool}
//   image      {image: octets en base64, description}
//   bouton     {texte, action: 'lien' | 'mail' | 'telephone', valeur}
//   liste      {lignes: [{gauche, droite}]}
//   contenus   {genre: 'episode' | 'article', slugs: [slug]}
//   separateur {}
class Bloc {
  Bloc(this.type, [this.reglages = const {}]);

  final TypeBloc type;
  final Map<String, dynamic> reglages;

  Map<String, dynamic> toJson() => {'type': type.name, 'reglages': reglages};

  // null si le type est inconnu (enregistré par une version plus récente de l'appli).
  static Bloc? fromJson(Map<String, dynamic> json) {
    for (final type in TypeBloc.values) {
      if (type.name == json['type']) {
        final reglages = json['reglages'];
        return Bloc(type, reglages is Map ? Map<String, dynamic>.from(reglages) : {});
      }
    }
    return null;
  }
}

// Les blocs d'un module personnalisé, dans l'ordre.
List<Bloc> blocsDe(PageModule module) {
  final json = module.reglages['blocs'];
  final blocs = <Bloc>[];
  if (json is List) {
    for (final item in json) {
      if (item is Map) {
        final bloc = Bloc.fromJson(Map<String, dynamic>.from(item));
        if (bloc != null) {
          blocs.add(bloc);
        }
      }
    }
  }
  return blocs;
}

// Un texte des réglages, sans espaces autour ('' si absent).
String texteDe(Map<String, dynamic> reglages, String cle) {
  final valeur = reglages[cle];
  return valeur is String ? valeur.trim() : '';
}

// Les lignes remplies d'un bloc liste.
List<Map<String, dynamic>> lignesDe(Bloc bloc) {
  final json = bloc.reglages['lignes'];
  final lignes = <Map<String, dynamic>>[];
  if (json is List) {
    for (final item in json) {
      if (item is Map) {
        final ligne = Map<String, dynamic>.from(item);
        if (texteDe(ligne, 'gauche').isNotEmpty || texteDe(ligne, 'droite').isNotEmpty) {
          lignes.add(ligne);
        }
      }
    }
  }
  return lignes;
}

// Les podcasts ou articles choisis dans un bloc contenus.
List<String> slugsDe(Bloc bloc) {
  final json = bloc.reglages['slugs'];
  return json is List ? json.whereType<String>().toList() : [];
}

// Ce qu'ouvre un bouton, null si l'adresse est incorrecte.
// Seulement http(s), mail et téléphone : aucun autre type de lien n'est ouvert.
Uri? cibleBouton(Bloc bloc) {
  final valeur = texteDe(bloc.reglages, 'valeur');
  switch (bloc.reglages['action']) {
    case 'mail':
      final valide = RegExp(r'^[^@\s?&]+@[^@\s?&]+\.[^@\s?&]+$').hasMatch(valeur);
      return valide ? Uri(scheme: 'mailto', path: valeur) : null;
    case 'telephone':
      final numero = valeur.replaceAll(RegExp(r'[\s.\-()]'), '');
      return RegExp(r'^\+?[0-9]{3,15}$').hasMatch(numero) ? Uri(scheme: 'tel', path: numero) : null;
    default:
      return adresseWebValide(valeur) ? Uri.parse(valeur) : null;
  }
}

// Le bloc est-il complet ? Sinon il n'est pas affiché aux auditeurs.
bool blocBienRegle(Bloc bloc) {
  final r = bloc.reglages;
  return switch (bloc.type) {
    TypeBloc.texte => texteDe(r, 'texte').isNotEmpty,
    TypeBloc.image => texteDe(r, 'image').isNotEmpty,
    TypeBloc.bouton => texteDe(r, 'texte').isNotEmpty && cibleBouton(bloc) != null,
    TypeBloc.liste => lignesDe(bloc).isNotEmpty,
    TypeBloc.contenus => slugsDe(bloc).isNotEmpty,
    TypeBloc.separateur => true,
  };
}

// Un module personnalisé s'affiche s'il a au moins un bloc complet (un séparateur seul ne compte pas).
bool personnaliseBienRegle(PageModule module) {
  return blocsDe(module).any((bloc) => bloc.type != TypeBloc.separateur && blocBienRegle(bloc));
}

// Icônes proposées pour le titre du module.
const Map<String, IconData> iconesModule = {
  'evenement': Icons.event_rounded,
  'musique': Icons.music_note_rounded,
  'micro': Icons.mic_rounded,
  'equipe': Icons.groups_rounded,
  'coeur': Icons.favorite_rounded,
  'info': Icons.info_rounded,
  'annonce': Icons.campaign_rounded,
  'lieu': Icons.place_rounded,
  'billet': Icons.confirmation_number_rounded,
  'ecole': Icons.school_rounded,
  'contact': Icons.mail_rounded,
  'etoile': Icons.star_rounded,
};

// Un module déjà rempli, à modifier.
class ExempleModule {
  const ExempleModule(this.nom, this.icone, this.blocs);

  final String nom;
  final String icone; // clé de iconesModule
  final List<Bloc> blocs;
}

List<ExempleModule> exemplesModule() => [
  ExempleModule('Agenda', 'evenement', [
    Bloc(TypeBloc.texte, {'texte': 'Retrouve-nous à nos prochains événements.'}),
    Bloc(TypeBloc.liste, {
      'lignes': [
        {'gauche': '12 mars, 20 h', 'droite': 'Concert au bar du campus'},
        {'gauche': '3 avril, 14 h', 'droite': 'Émission en public'},
      ],
    }),
    Bloc(TypeBloc.bouton, {'texte': 'Réserver', 'action': 'lien', 'valeur': ''}),
  ]),
  ExempleModule('Équipe', 'equipe', [
    Bloc(TypeBloc.texte, {'texte': 'Les voix et les mains de la radio.'}),
    Bloc(TypeBloc.liste, {
      'lignes': [
        {'gauche': 'Prénom Nom', 'droite': 'Rédaction'},
        {'gauche': 'Prénom Nom', 'droite': 'Technique'},
      ],
    }),
    Bloc(TypeBloc.bouton, {'texte': "Rejoindre l'équipe", 'action': 'mail', 'valeur': ''}),
  ]),
  ExempleModule('Nous soutenir', 'coeur', [
    Bloc(TypeBloc.texte, {'texte': 'Ta radio est associative : aide-la à continuer !', 'grand': true}),
    Bloc(TypeBloc.bouton, {'texte': 'Faire un don', 'action': 'lien', 'valeur': ''}),
  ]),
];
