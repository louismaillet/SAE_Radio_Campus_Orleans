import 'package:supabase_flutter/supabase_flutter.dart';

import '../pages/login_page.dart';

// Refus du serveur, avec un texte à montrer au gérant.
class RefusServeur implements Exception {
  const RefusServeur(this.raison);
  final String raison;
}

// Appelle la fonction Supabase "envoyer-notification". Le nom et le mot de passe partent
// à chaque demande : le serveur les revérifie, il ne fait pas confiance à l'appli.
Future<Map<String, dynamic>> demanderAuServeur(GerantConnecte gerant, Map<String, dynamic> demande) async {
  try {
    final reponse = await Supabase.instance.client.functions.invoke(
      'envoyer-notification',
      body: {...demande, 'utilisateur': gerant.utilisateur, 'motDePasse': gerant.motDePasse},
    );
    return Map<String, dynamic>.from(reponse.data as Map);
  } on FunctionException catch (erreur) {
    // Le serveur renvoie { "erreur": "..." } quand il refuse.
    final details = erreur.details;
    if (details is Map && details['erreur'] is String) {
      throw RefusServeur(details['erreur'] as String);
    }
    throw RefusServeur('Erreur ${erreur.status} du serveur.');
  }
}

// Notification proposée à toutes les radios par une autre radio.
class NotificationRecue {
  NotificationRecue.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      radioAuteur = json['radio_auteur'] as String,
      titre = json['titre'] as String,
      texte = json['texte'] as String,
      envoyeeLe = DateTime.parse(json['envoyee_le'] as String).toLocal(),
      autorisee = json['autorisee'] as bool?;

  final int id;
  final String radioAuteur; // slug de la radio qui la propose
  final String titre;
  final String texte;
  final DateTime envoyeeLe;
  bool? autorisee; // null = ma radio n'a pas encore répondu
}
