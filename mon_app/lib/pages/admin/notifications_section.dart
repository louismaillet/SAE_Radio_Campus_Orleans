import 'package:flutter/material.dart';

import '../../layout/responsive.dart';
import '../../models/campus_radio.dart';
import '../../theme/app_theme.dart';
import '../../widgets/notification_form.dart';
import '../../widgets/notifications_recues.dart';
import '../login_page.dart';

// Section Notifications : envoyer la mienne, ou répondre à celles des autres radios.
class NotificationsSection extends StatefulWidget {
  const NotificationsSection({required this.radio, required this.gerant, super.key});

  final CampusRadio radio;
  final GerantConnecte gerant;

  @override
  State<NotificationsSection> createState() => _NotificationsSectionState();
}

class _NotificationsSectionState extends State<NotificationsSection> {
  bool _recues = false;

  @override
  Widget build(BuildContext context) {
    final cote = Responsive.sidePadding(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(cote, AppSpacing.md, cote, AppSpacing.xl),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.send_rounded), label: Text('Écrire')),
            ButtonSegment(value: true, icon: Icon(Icons.inbox_rounded), label: Text('Reçues')),
          ],
          selected: {_recues},
          onSelectionChanged: (choix) => setState(() => _recues = choix.first),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_recues)
          NotificationsRecues(gerant: widget.gerant)
        else
          NotificationForm(radio: widget.radio, gerant: widget.gerant),
      ],
    );
  }
}
