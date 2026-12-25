import 'dart:convert';

import 'package:http/http.dart' as http;

import '../supabase_config.dart';

// Le serveur a refusé la demande. [message] peut être montré au gérant.
class ServeurException implements Exception {
  const ServeurException(this.message);

  final String message;
}

// Réglages des radios sur le serveur (fonctions SQL de supabase/reglages.sql).
// Du HTTP simple, sans le SDK Supabase, pour pouvoir changer de serveur plus tard.
class ServeurReglages {
  static Future<dynamic> _appeler(String fonction, Map<String, dynamic> parametres, Duration delai) async {
    final reponse = await http
        .post(
          Uri.parse('$serveurDonnees/rpc/$fonction'),
          headers: {'apikey': cleDonnees, 'Content-Type': 'application/json'},
          body: jsonEncode(parametres),
        )
        .timeout(delai);
    final texte = utf8.decode(reponse.bodyBytes);
    if (reponse.statusCode == 200) {
      return jsonDecode(texte);
    }
    // 400 : message écrit dans nos fonctions SQL (raise exception).
    if (reponse.statusCode == 400) {
      final erreur = jsonDecode(texte);
      if (erreur is Map && erreur['message'] is String) {
        throw ServeurException(erreur['message'] as String);
      }
    }
    throw ServeurException('Le serveur ne répond pas correctement (erreur ${reponse.statusCode}).');
  }

  // null si le gérant de cette radio n'a jamais rien enregistré.
  static Future<Map<String, dynamic>?> lire(String slug) async {
    final json = await _appeler('lire_reglages', {'p_slug': slug}, const Duration(seconds: 6));
    return json as Map<String, dynamic>?;
  }

  // Réglages de toutes les radios (slug -> réglages), sans leurs modules.
  static Future<Map<String, dynamic>> lireTous() async {
    final json = await _appeler('lire_tous_reglages', {}, const Duration(seconds: 6));
    return json as Map<String, dynamic>;
  }

  // Le serveur vérifie le compte et modifie la radio de ce gérant.
  static Future<void> enregistrer(Map<String, dynamic> reglages, String utilisateur, String motDePasse) async {
    final accepte = await _appeler('enregistrer_reglages', {
      'p_utilisateur': utilisateur,
      'p_mot_de_passe': motDePasse,
      'p_donnees': reglages,
    }, const Duration(seconds: 30));
    if (accepte != true) {
      throw const ServeurException('Identifiants refusés, reconnecte-toi.');
    }
  }
}
