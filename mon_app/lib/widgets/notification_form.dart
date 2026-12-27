import 'package:flutter/material.dart';

import '../models/campus_radio.dart';
import '../pages/login_page.dart';
import '../services/notifications_gerant.dart';

// Formulaire de l'espace gérant pour envoyer une notification push :
// - aux auditeurs qui ont cette radio par défaut ;
// - ou à toutes les radios : chacune choisit ensuite, dans « Reçues », de l'envoyer ou non à ses auditeurs.
class NotificationForm extends StatefulWidget {
  const NotificationForm({required this.radio, required this.gerant, super.key});
  final CampusRadio radio;
  final GerantConnecte gerant;

  @override
  State<NotificationForm> createState() => _NotificationFormState();
}

class _NotificationFormState extends State<NotificationForm> {
  final TextEditingController _titreController = TextEditingController();
  final TextEditingController _texteController = TextEditingController();

  bool _pourTous = false;
  bool _envoiEnCours = false;

  @override
  void dispose() {
    _titreController.dispose();
    _texteController.dispose();
    super.dispose();
  }

  void _message(String texte) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
  }

  Future<void> _envoyer() async {
    final titre = _titreController.text.trim();
    final texte = _texteController.text.trim();
    if (titre.isEmpty || texte.isEmpty) {
      _message('Écris un titre et un texte.');
      return;
    }
    // "national" = proposée à toutes les radios, sinon les auditeurs de cette radio.
    String radioId = widget.radio.id;
    if (_pourTous) {
      radioId = 'national';
    }
    setState(() {
      _envoiEnCours = true;
    });
    String message;
    bool envoyee = false;
    try {
      await demanderAuServeur(widget.gerant, {'radioId': radioId, 'titre': titre, 'texte': texte});
      envoyee = true;
      message = _pourTous
          ? 'Envoyée à tes auditeurs et proposée aux autres radios.'
          : 'Notification envoyée.';
    } on RefusServeur catch (refus) {
      message = 'Envoi refusé : ${refus.raison}';
    } catch (_) {
      message = 'Envoi impossible, vérifie ta connexion internet.';
    }
    // Le gérant a pu changer de section pendant l'envoi.
    if (mounted) {
      if (envoyee) {
        _titreController.clear();
        _texteController.clear();
      }
      _message(message);
      setState(() {
        _envoiEnCours = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final widgets = <Widget>[
      Text('Envoyer une notification', style: Theme.of(context).textTheme.titleMedium),
    ];
    widgets.add(
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Envoyer à toutes les radios'),
        subtitle: Text(
          _pourTous
              ? 'Tes auditeurs la reçoivent, et chaque autre radio choisit de l\'envoyer ou non aux siens.'
              : 'Seulement les auditeurs de ${widget.radio.name}.',
        ),
        value: _pourTous,
        onChanged: (valeur) {
          setState(() {
            _pourTous = valeur;
          });
        },
      ),
    );
    widgets.add(
      TextField(
        controller: _titreController,
        maxLength: 100,
        decoration: const InputDecoration(labelText: 'Titre'),
      ),
    );
    widgets.add(
      TextField(
        controller: _texteController,
        maxLength: 500,
        maxLines: 4,
        decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true),
      ),
    );
    widgets.add(
      FilledButton.icon(
        onPressed: _envoiEnCours ? null : _envoyer,
        icon: const Icon(Icons.send),
        label: const Text('Envoyer'),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widgets);
  }
}
