import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/bloc.dart';
import '../../models/campus_radio.dart';
import '../../theme/app_theme.dart';
import '../cards.dart';
import 'modules.dart';

// Module créé par le gérant : un titre, une icône, un style et des blocs les uns sous les autres.
// Les blocs incomplets ne sont pas affichés.
class ModulePersonnalise extends StatelessWidget {
  const ModulePersonnalise({required this.contexte, required this.rafraichissement, super.key});

  final ContexteModule contexte;
  final int rafraichissement;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reglages = contexte.module.reglages;
    final titre = texteDe(reglages, 'titre');
    final icone = iconesModule[reglages['icone']];
    final style = reglages['style'];
    final couleurTexte = style == 'colore' ? scheme.onPrimaryContainer : scheme.onSurface;

    final blocs = blocsDe(contexte.module).where(blocBienRegle).toList();
    Widget contenu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocs.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          _bloc(blocs[i], couleurTexte),
        ],
      ],
    );
    if (style != 'simple') {
      contenu = Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: style == 'colore' ? scheme.primaryContainer : scheme.surfaceContainer.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.25)),
        ),
        child: contenu,
      );
    }

    return SectionModule(
      titre: null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (titre.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icone != null) ...[Icon(icone, color: scheme.primary), const SizedBox(width: AppSpacing.sm)],
                Expanded(child: SectionHeader(title: titre)),
              ],
            ),
          contenu,
        ],
      ),
    );
  }

  Widget _bloc(Bloc bloc, Color couleurTexte) {
    return switch (bloc.type) {
      TypeBloc.texte => _BlocTexte(bloc: bloc, couleur: couleurTexte),
      TypeBloc.image => BlocImage(texte: bloc.reglages['image'] as String, description: texteDe(bloc.reglages, 'description')),
      TypeBloc.bouton => _BlocBouton(bloc: bloc),
      TypeBloc.liste => _BlocListe(bloc: bloc, couleur: couleurTexte),
      TypeBloc.contenus => _BlocContenus(bloc: bloc, contexte: contexte, rafraichissement: rafraichissement),
      TypeBloc.separateur => Divider(color: couleurTexte.withValues(alpha: 0.2)),
    };
  }
}

class _BlocTexte extends StatelessWidget {
  const _BlocTexte({required this.bloc, required this.couleur});

  final Bloc bloc;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final grand = bloc.reglages['grand'] == true;
    return Text(
      texteDe(bloc.reglages, 'texte'),
      style: (grand ? textes.titleLarge! : textes.bodyLarge!).copyWith(color: couleur),
    );
  }
}

// Image du gérant, enregistrée en texte (base64).
class BlocImage extends StatefulWidget {
  const BlocImage({required this.texte, this.description = '', super.key});

  final String texte;
  final String description; // lue par TalkBack

  @override
  State<BlocImage> createState() => _BlocImageState();
}

class _BlocImageState extends State<BlocImage> {
  // Décodée une seule fois, sinon l'image clignote à chaque reconstruction.
  Uint8List? _octets;

  @override
  void initState() {
    super.initState();
    _decoder();
  }

  @override
  void didUpdateWidget(BlocImage ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.texte != widget.texte) {
      _decoder();
    }
  }

  void _decoder() {
    try {
      _octets = base64Decode(widget.texte);
    } on FormatException {
      _octets = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final octets = _octets;
    if (octets == null) {
      return const SizedBox.shrink();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Image.memory(
        octets,
        fit: BoxFit.fitWidth,
        semanticLabel: widget.description.isEmpty ? null : widget.description,
        excludeFromSemantics: widget.description.isEmpty,
        errorBuilder: (context, erreur, pile) => const SizedBox.shrink(),
      ),
    );
  }
}

class _BlocBouton extends StatelessWidget {
  const _BlocBouton({required this.bloc});

  final Bloc bloc;

  // Ouvre le navigateur, l'appli de mail ou le téléphone.
  Future<void> _ouvrir(BuildContext context) async {
    final messager = ScaffoldMessenger.of(context);
    bool ouvert;
    try {
      ouvert = await launchUrl(cibleBouton(bloc)!, mode: LaunchMode.externalApplication);
    } catch (_) {
      ouvert = false;
    }
    if (!ouvert) {
      messager.showSnackBar(const SnackBar(content: Text("Impossible d'ouvrir ce lien.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final icone = switch (bloc.reglages['action']) {
      'mail' => Icons.mail_rounded,
      'telephone' => Icons.call_rounded,
      _ => Icons.open_in_new_rounded,
    };
    return FilledButton.icon(
      onPressed: () => _ouvrir(context),
      icon: Icon(icone),
      label: Text(texteDe(bloc.reglages, 'texte')),
    );
  }
}

// Lignes sur deux colonnes : horaire / titre, nom / rôle...
class _BlocListe extends StatelessWidget {
  const _BlocListe({required this.bloc, required this.couleur});

  final Bloc bloc;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final styleGauche = textes.bodyMedium!.copyWith(color: couleur, fontWeight: FontWeight.w700);
    final styleDroite = textes.bodyMedium!.copyWith(color: couleur);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final ligne in lignesDe(bloc))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (texteDe(ligne, 'gauche').isNotEmpty) ...[
                  Expanded(flex: 2, child: Text(texteDe(ligne, 'gauche'), style: styleGauche)),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(flex: 3, child: Text(texteDe(ligne, 'droite'), style: styleDroite)),
              ],
            ),
          ),
      ],
    );
  }
}

// Podcasts ou articles choisis un par un. Ceux qui n'existent plus dans l'API sont ignorés.
class _BlocContenus extends StatelessWidget {
  const _BlocContenus({required this.bloc, required this.contexte, required this.rafraichissement});

  final Bloc bloc;
  final ContexteModule contexte;
  final int rafraichissement;

  bool get _articles => bloc.reglages['genre'] == 'article';

  Future<RadioContent?> _article(String slug) async {
    try {
      return await RadioRepository.getArticle(slug);
    } on IntrouvableException {
      return null;
    }
  }

  Future<List<RadioContent>> _charger() async {
    final slugs = slugsDe(bloc);
    if (_articles) {
      final articles = await Future.wait(slugs.map(_article));
      return articles.whereType<RadioContent>().toList();
    }
    final podcasts = await RadioRepository.getPodcastsRadio(contexte.details.showSlugs);
    return podcasts.where((p) => slugs.contains(p.slug)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ChargementModule<List<RadioContent>>(
      // Recharge quand le gérant change son choix (aperçu de l'éditeur).
      key: ValueKey('$_articles ${slugsDe(bloc).join(' ')}'),
      titre: null,
      marge: 0,
      rafraichissement: rafraichissement,
      charger: _charger,
      builder: (context, contenus) {
        if (contenus.isEmpty) {
          return null;
        }
        return ListeCartes(
          children: [
            for (final contenu in contenus)
              if (_articles)
                NewsCard(news: contenu)
              else
                PodcastTile(podcast: contenu, radioName: contexte.radio.name, accent: contexte.palette.seed),
          ],
        );
      },
    );
  }
}

// Résumé d'un bloc, affiché sous son nom dans l'éditeur.
String resumeBloc(Bloc bloc) {
  if (!blocBienRegle(bloc)) {
    return 'À compléter · non affiché';
  }
  final r = bloc.reglages;
  return switch (bloc.type) {
    TypeBloc.texte => texteDe(r, 'texte'),
    TypeBloc.image => texteDe(r, 'description').isEmpty ? 'Image ajoutée' : texteDe(r, 'description'),
    TypeBloc.bouton => '${texteDe(r, 'texte')} → ${texteDe(r, 'valeur')}',
    TypeBloc.liste => '${lignesDe(bloc).length} ligne(s)',
    TypeBloc.contenus => '${slugsDe(bloc).length} ${r['genre'] == 'article' ? 'article(s)' : 'podcast(s)'}',
    TypeBloc.separateur => 'Une ligne entre deux blocs',
  };
}
