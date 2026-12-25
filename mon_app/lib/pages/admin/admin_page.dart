import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/campus_radio.dart';
import '../../models/page_module.dart';
import '../../models/radio_settings.dart';
import '../../services/serveur_reglages.dart';
import '../../theme/app_theme.dart';
import '../../theme/radio_palette.dart';
import '../../widgets/cards.dart';
import '../../widgets/images.dart';
import '../../widgets/notification_form.dart';
import '../../widgets/smooth_dialog.dart';
import '../login_page.dart';
import '../radio_details_page.dart';
import 'admin_sections.dart';
import 'ma_page_section.dart';

// Espace gérant : connexion à l'ouverture (le serveur retrouve la radio du gérant), puis tableau de bord.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  // Radio gérée (null tant qu'il n'est pas connecté).
  CampusRadio? _radio;
  GerantConnecte? _gerant;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _connexion());
  }

  void _message(String texte) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
  }

  Future<void> _connexion() async {
    final gerant = await Navigator.of(
      context,
    ).push<GerantConnecte>(MaterialPageRoute<GerantConnecte>(builder: (context) => const LoginPage()));
    if (!mounted) {
      return;
    }
    if (gerant == null) {
      Navigator.of(context).pop();
      return;
    }
    final slug = gerant.slug;
    final List<CampusRadio> radios;
    try {
      radios = await RadioRepository.getRadios();
    } catch (_) {
      if (mounted) {
        _message('Impossible de charger ta radio, vérifie ta connexion internet.');
        Navigator.of(context).pop();
      }
      return;
    }
    CampusRadio? radio;
    for (final candidate in radios) {
      if (candidate.id == slug) {
        radio = candidate;
      }
    }
    if (!mounted) {
      return;
    }
    if (radio == null) {
      _message('Radio introuvable : $slug');
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _gerant = gerant;
      _radio = radio;
    });
  }

  @override
  Widget build(BuildContext context) {
    final radio = _radio;
    if (radio != null) {
      return AdminShell(radio: radio, gerant: _gerant!, onLogout: () => Navigator.of(context).pop());
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Espace gérant')),
      body: const Center(child: CircularProgressIndicator()),
    );
  }
}

enum AdminSection {
  dashboard('Tableau de bord', 'Accueil', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded),
  apparence('Apparence', 'Apparence', Icons.palette_outlined, Icons.palette_rounded),
  page('Ma page', 'Ma page', Icons.view_agenda_outlined, Icons.view_agenda_rounded),
  flux('Flux audio', 'Flux', Icons.sensors_outlined, Icons.sensors_rounded),
  notifications('Notifications', 'Notifs', Icons.notifications_outlined, Icons.notifications_rounded);

  const AdminSection(this.label, this.shortLabel, this.icon, this.selectedIcon);

  final String label;
  final String shortLabel; // dans la barre du bas
  final IconData icon;
  final IconData selectedIcon;
}

// Tableau de bord du gérant connecté : barre de navigation en bas + contenu.
// Les réglages modifiés ne sont enregistrés qu'avec le bouton "Enregistrer".
class AdminShell extends StatefulWidget {
  const AdminShell({required this.radio, required this.gerant, required this.onLogout, super.key});

  final CampusRadio radio;
  final GerantConnecte gerant;
  final VoidCallback onLogout;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  AdminSection _section = AdminSection.dashboard;

  // Réglages tels qu'enregistrés, et ceux en cours de modification.
  RadioSettings? _enregistres;
  bool _chargementRate = false;
  bool _envoiEnCours = false;
  late AdminDraft _brouillon;
  final TextEditingController _siteController = TextEditingController();

  late Future<RadioDetails> _detailsFuture;
  late Future<List<RadioContent>> _contenuFuture;
  Future<RadioPalette>? _apercuFuture;

  @override
  void initState() {
    super.initState();
    _detailsFuture = RadioRepository.getDetails(widget.radio.id);
    _contenuFuture = _detailsFuture.then((d) => RadioRepository.getContent(d.showSlugs));
    // Pour activer "Enregistrer" pendant la saisie de l'adresse.
    _siteController.addListener(() => setState(() {}));
    _chargerReglages();
  }

  @override
  void dispose() {
    _siteController.dispose();
    super.dispose();
  }

  Future<void> _chargerReglages() async {
    final RadioSettings reglages;
    try {
      reglages = await RadioSettingsRepository.loadPourModifier(widget.radio);
    } catch (_) {
      if (mounted) {
        setState(() => _chargementRate = true);
      }
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _enregistres = reglages;
      _brouillon = AdminDraft.depuis(reglages);
      _siteController.text = reglages.siteUrl ?? '';
    });
    _majApercu();
  }

  void _reessayer() {
    setState(() => _chargementRate = false);
    _chargerReglages();
  }

  RadioSettings _reglagesEnCours() {
    final site = _siteController.text.trim();
    return RadioSettings(
      radioId: widget.radio.id,
      afficherSite: _brouillon.afficherSite,
      siteUrl: site.isEmpty ? null : site,
      logo: _brouillon.logo,
      couleur: _brouillon.couleur,
      streamUrl: _brouillon.streamUrl,
      modules: _brouillon.modules,
    );
  }

  bool get _modifie {
    final avant = _enregistres;
    if (avant == null) {
      return false;
    }
    final site = _siteController.text.trim();
    return avant.afficherSite != _brouillon.afficherSite ||
        (avant.siteUrl ?? '') != site ||
        !identical(avant.logo, _brouillon.logo) ||
        avant.couleur != _brouillon.couleur ||
        avant.streamUrl != _brouillon.streamUrl ||
        !_memesModules(avant.modules, _brouillon.modules);
  }

  // Compare deux listes de modules (null = page par défaut).
  static bool _memesModules(List<PageModule>? a, List<PageModule>? b) {
    if (identical(a, b)) {
      return true; // cas courant : évite de comparer le texte des images
    }
    return a != null && b != null && jsonEncode(a) == jsonEncode(b);
  }

  // Une section a changé un réglage : on met à jour le brouillon et l'aperçu.
  void _modifier(AdminDraft brouillon) {
    if (!mounted) {
      return; // déconnecté pendant l'analyse du logo
    }
    setState(() => _brouillon = brouillon);
    _majApercu();
  }

  void _majApercu() {
    setState(() {
      _apercuFuture = _detailsFuture
          .then((d) => d.backgroundColor, onError: (Object _) => null)
          .then(
            (couleurApi) =>
                RadioPaletteResolver.resolve(widget.radio, settings: _reglagesEnCours(), couleurApi: couleurApi),
          );
    });
  }

  void _message(String texte) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
  }

  Future<void> _enregistrer() async {
    FocusScope.of(context).unfocus();
    final reglages = _reglagesEnCours();
    if (reglages.afficherSite && reglages.siteUrl == null) {
      setState(() => _section = AdminSection.apparence);
      _message("Indique l'adresse de ton site web.");
      return;
    }
    if (reglages.afficherSite && !adresseWebValide(reglages.siteUrl)) {
      setState(() => _section = AdminSection.apparence);
      _message('Adresse du site invalide (elle doit commencer par https://).');
      return;
    }
    setState(() => _envoiEnCours = true);
    String message = 'Réglages enregistrés.';
    bool enregistre = false;
    try {
      await RadioSettingsRepository.publier(reglages, widget.gerant.utilisateur, widget.gerant.motDePasse);
      enregistre = true;
    } on ServeurException catch (erreur) {
      message = erreur.message;
    } catch (_) {
      message = 'Enregistrement impossible, vérifie ta connexion internet.';
    }
    if (mounted) {
      setState(() {
        _envoiEnCours = false;
        if (enregistre) {
          _enregistres = reglages;
        }
      });
      _message(message);
    }
  }

  void _voirMaPage() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (context) => RadioDetailsPage(radio: widget.radio)));
  }

  // Quitter avec des modifications non enregistrées : on demande d'abord.
  Future<bool> _peutQuitter() async {
    if (!_modifie) {
      return true;
    }
    return confirmerAbandon(context);
  }

  Future<void> _deconnexion() async {
    if (await _peutQuitter()) {
      widget.onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_chargementRate) {
      return Scaffold(
        appBar: AppBar(title: const Text('Espace gérant')),
        body: Center(
          child: EmptyState(message: 'Impossible de charger tes réglages en ligne.', onRetry: _reessayer),
        ),
      );
    }
    if (_enregistres == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final textes = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: !_modifie,
      onPopInvokedWithResult: (aQuitte, _) async {
        if (!aQuitte && await _peutQuitter() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              RadioLogo(url: widget.radio.logoUrl, bytes: _brouillon.logo, size: 36, radius: AppRadius.sm),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_section.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: textes.titleMedium),
                    Text(
                      widget.radio.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textes.bodySmall!.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<VoidCallback>(
              tooltip: 'Plus',
              onSelected: (action) => action(),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _voirMaPage,
                  child: const ListTile(leading: Icon(Icons.visibility_outlined), title: Text('Voir ma page')),
                ),
                PopupMenuItem(
                  value: _deconnexion,
                  child: const ListTile(leading: Icon(Icons.logout_rounded), title: Text('Déconnexion')),
                ),
              ],
            ),
          ],
        ),
        body: _contenu(),
        // Bouton "Enregistrer" flottant, visible seulement s'il y a quelque chose à enregistrer.
        floatingActionButton: AnimatedScale(
          scale: _modifie ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutBack,
          child: FloatingActionButton.extended(
            onPressed: _modifie && !_envoiEnCours ? _enregistrer : null,
            icon: const Icon(Icons.save_rounded),
            label: const Text('Enregistrer'),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _section.index,
          onDestinationSelected: (i) {
            FocusScope.of(context).unfocus();
            setState(() => _section = AdminSection.values[i]);
          },
          destinations: [
            for (final section in AdminSection.values)
              NavigationDestination(
                icon: Icon(section.icon),
                selectedIcon: Icon(section.selectedIcon),
                label: section.shortLabel,
              ),
          ],
        ),
      ),
    );
  }

  Widget _contenu() {
    final section = switch (_section) {
      AdminSection.dashboard => DashboardSection(
        radio: widget.radio,
        reglages: _reglagesEnCours(),
        detailsFuture: _detailsFuture,
        contenuFuture: _contenuFuture,
        apercuFuture: _apercuFuture,
        onVoirMaPage: _voirMaPage,
      ),
      AdminSection.apparence => AppearanceSection(
        radio: widget.radio,
        brouillon: _brouillon,
        siteController: _siteController,
        apercuFuture: _apercuFuture,
        onChanged: _modifier,
        onMessage: _message,
      ),
      AdminSection.page => MaPageSection(
        radio: widget.radio,
        details: _detailsFuture,
        brouillon: _brouillon,
        reglages: _reglagesEnCours(),
        apercuFuture: _apercuFuture,
        onChanged: _modifier,
      ),
      AdminSection.flux => StreamSection(radio: widget.radio, brouillon: _brouillon, onChanged: _modifier),
      AdminSection.notifications => ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [NotificationForm(radio: widget.radio, gerant: widget.gerant)],
      ),
    };
    // Changement de section en fondu.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: KeyedSubtree(key: ValueKey(_section), child: section),
    );
  }
}

// Réglages en cours de modification (le texte du site est dans un TextEditingController).
class AdminDraft {
  const AdminDraft({required this.afficherSite, this.logo, this.couleur, this.streamUrl, this.modules});

  factory AdminDraft.depuis(RadioSettings reglages) => AdminDraft(
    afficherSite: reglages.afficherSite,
    logo: reglages.logo,
    couleur: reglages.couleur,
    streamUrl: reglages.streamUrl,
    modules: reglages.modules,
  );

  final bool afficherSite;
  final Uint8List? logo;
  final Color? couleur;
  final String? streamUrl;
  final List<PageModule>? modules; // null = page par défaut

  // copyWith qui permet aussi de remettre une valeur à null.
  AdminDraft copyWith({
    bool? afficherSite,
    Uint8List? Function()? logo,
    Color? Function()? couleur,
    String? Function()? streamUrl,
    List<PageModule>? Function()? modules,
  }) => AdminDraft(
    afficherSite: afficherSite ?? this.afficherSite,
    logo: logo != null ? logo() : this.logo,
    couleur: couleur != null ? couleur() : this.couleur,
    streamUrl: streamUrl != null ? streamUrl() : this.streamUrl,
    modules: modules != null ? modules() : this.modules,
  );
}
