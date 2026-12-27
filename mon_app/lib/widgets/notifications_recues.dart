import 'package:flutter/material.dart';

import '../models/campus_radio.dart';
import '../pages/login_page.dart';
import '../services/notifications_gerant.dart';
import '../theme/app_theme.dart';
import 'cards.dart';
import 'glass.dart';

// Notifications proposées par les autres radios. Rien ne part aux auditeurs de ma radio
// tant que je n'ai pas appuyé sur « Autoriser ».
class NotificationsRecues extends StatefulWidget {
  const NotificationsRecues({required this.gerant, super.key});

  final GerantConnecte gerant;

  @override
  State<NotificationsRecues> createState() => _NotificationsRecuesState();
}

class _NotificationsRecuesState extends State<NotificationsRecues> {
  late Future<List<NotificationRecue>> _future = _charger();
  Map<String, String> _nomsRadios = {}; // slug -> nom affiché
  int? _reponseEnCours; // id de la notification à laquelle on répond

  Future<List<NotificationRecue>> _charger() async {
    final reponse = await demanderAuServeur(widget.gerant, {'action': 'lister'});
    try {
      final radios = await RadioRepository.getRadios();
      _nomsRadios = {for (final radio in radios) radio.id: radio.name};
    } catch (_) {
      // Sans l'API, on affiche le slug de la radio à la place de son nom.
    }
    final notifications = <NotificationRecue>[];
    for (final item in reponse['notifications'] as List) {
      notifications.add(NotificationRecue.fromJson(Map<String, dynamic>.from(item as Map)));
    }
    return notifications;
  }

  Future<void> _repondre(NotificationRecue notification, bool autorisee) async {
    setState(() => _reponseEnCours = notification.id);
    String message;
    try {
      await demanderAuServeur(widget.gerant, {
        'action': 'decider',
        'notificationId': notification.id,
        'autorisee': autorisee,
      });
      notification.autorisee = autorisee;
      message = autorisee ? 'Notification envoyée à tes auditeurs.' : 'Notification refusée.';
    } on RefusServeur catch (refus) {
      message = refus.raison;
    } catch (_) {
      message = 'Réponse impossible, vérifie ta connexion internet.';
    }
    if (mounted) {
      setState(() => _reponseEnCours = null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _recharger() {
    setState(() {
      _future = _charger();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<NotificationRecue>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return EmptyState(message: 'Impossible de charger les notifications reçues.', onRetry: _recharger);
        }
        final notifications = snapshot.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Une notification ne part à tes auditeurs que si tu l\'autorises.')),
                IconButton(tooltip: 'Actualiser', onPressed: _recharger, icon: const Icon(Icons.refresh_rounded)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (notifications.isEmpty) const EmptyState(message: 'Aucune notification reçue des autres radios.'),
            for (final notification in notifications)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: _carte(notification)),
          ],
        );
      },
    );
  }

  Widget _carte(NotificationRecue notification) {
    final textes = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final radio = _nomsRadios[notification.radioAuteur] ?? notification.radioAuteur;
    final date = MaterialLocalizations.of(context).formatShortDate(notification.envoyeeLe);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$radio · $date', style: textes.bodySmall!.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.xs),
          Text(notification.titre, style: textes.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(notification.texte),
          const SizedBox(height: AppSpacing.md),
          if (notification.autorisee == null) _boutons(notification) else _reponse(notification.autorisee!),
        ],
      ),
    );
  }

  Widget _boutons(NotificationRecue notification) {
    // Une seule réponse à la fois, pour ne pas envoyer deux fois.
    final libre = _reponseEnCours == null;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        FilledButton.icon(
          onPressed: libre ? () => _repondre(notification, true) : null,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Autoriser'),
        ),
        OutlinedButton.icon(
          onPressed: libre ? () => _repondre(notification, false) : null,
          icon: const Icon(Icons.close_rounded),
          label: const Text('Refuser'),
        ),
      ],
    );
  }

  Widget _reponse(bool autorisee) {
    return Chip(
      avatar: Icon(autorisee ? Icons.check_rounded : Icons.close_rounded, size: 18),
      label: Text(autorisee ? 'Autorisée' : 'Refusée'),
    );
  }
}
