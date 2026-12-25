import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/bloc.dart';
import '../../models/campus_radio.dart';
import '../../services/reduire_image.dart';
import '../../theme/app_theme.dart';
import '../../widgets/modules/module_personnalise.dart';

// Réglages d'un bloc. Renvoie le bloc modifié, ou null si annulé.
class DialogueBloc extends StatefulWidget {
  const DialogueBloc({required this.bloc, required this.details, super.key});

  final Bloc bloc;
  final RadioDetails details;

  @override
  State<DialogueBloc> createState() => _DialogueBlocState();
}

class _DialogueBlocState extends State<DialogueBloc> {
  late final Map<String, dynamic> _r = Map<String, dynamic>.from(widget.bloc.reglages);
  final List<Map<String, dynamic>> _lignes = []; // bloc liste
  Future<List<RadioContent>>? _elements; // podcasts ou articles proposés
  bool _imageEnCours = false;
  String? _erreur;

  TypeBloc get _type => widget.bloc.type;

  @override
  void initState() {
    super.initState();
    if (_type == TypeBloc.liste) {
      _lignes.addAll(lignesDe(widget.bloc));
      if (_lignes.isEmpty) {
        _lignes.add({});
      }
    }
    if (_type == TypeBloc.bouton && _r['action'] == null) {
      _r['action'] = 'lien';
    }
    if (_type == TypeBloc.contenus) {
      if (_r['genre'] == null) {
        _r['genre'] = 'episode';
      }
      _chargerElements();
    }
  }

  void _chargerElements() {
    if (_r['genre'] == 'article') {
      _elements = RadioRepository.getNews(nombre: 30);
    } else {
      _elements = RadioRepository.getPodcastsRadio(widget.details.showSlugs).then((p) => p.take(30).toList());
    }
  }

  void _valider() {
    if (_type == TypeBloc.liste) {
      _r['lignes'] = _lignes;
    }
    final bloc = Bloc(_type, _r);
    if (blocBienRegle(bloc)) {
      Navigator.of(context).pop(bloc);
      return;
    }
    setState(() {
      _erreur = switch (_type) {
        TypeBloc.texte => 'Écris un texte.',
        TypeBloc.image => 'Choisis une image.',
        TypeBloc.bouton => _erreurBouton(),
        TypeBloc.liste => 'Remplis au moins une ligne.',
        TypeBloc.contenus => 'Choisis au moins un élément.',
        TypeBloc.separateur => null,
      };
    });
  }

  String _erreurBouton() {
    if (texteDe(_r, 'texte').isEmpty) {
      return 'Écris le texte du bouton.';
    }
    return switch (_r['action']) {
      'mail' => 'Adresse mail invalide.',
      'telephone' => 'Numéro de téléphone invalide.',
      _ => 'Adresse invalide (elle doit commencer par https://).',
    };
  }

  Future<void> _choisirImage() async {
    final fichier = await FilePicker.pickFile(type: FileType.image);
    if (fichier == null || !mounted) {
      return; // le gérant a annulé
    }
    setState(() {
      _imageEnCours = true;
      _erreur = null;
    });
    // compute : dans un autre fil, pour ne pas figer l'écran.
    final image = await compute(reduireImage, await fichier.readAsBytes());
    if (!mounted) {
      return;
    }
    setState(() {
      _imageEnCours = false;
      if (image == null) {
        _erreur = 'Image illisible : choisis un fichier PNG ou JPG.';
      } else {
        _r['image'] = base64Encode(image);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final erreur = _erreur;
    return AlertDialog(
      title: Text(_type.nom),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpacing.sm),
              ...switch (_type) {
                TypeBloc.texte => _champsTexte(),
                TypeBloc.image => _champsImage(),
                TypeBloc.bouton => _champsBouton(),
                TypeBloc.liste => _champsListe(),
                TypeBloc.contenus => _champsContenus(),
                TypeBloc.separateur => <Widget>[],
              },
              if (erreur != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: Text(erreur, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        FilledButton(onPressed: _imageEnCours ? null : _valider, child: const Text('Valider')),
      ],
    );
  }

  // Champ de texte relié au réglage [cle].
  Widget _champ(String cle, String libelle, {int lignes = 1, TextInputType? clavier}) {
    return TextFormField(
      initialValue: _r[cle] as String? ?? '',
      onChanged: (texte) => _r[cle] = texte,
      minLines: lignes,
      maxLines: lignes == 1 ? 1 : 10,
      keyboardType: clavier,
      decoration: InputDecoration(labelText: libelle),
    );
  }

  List<Widget> _champsTexte() => [
    _champ('texte', 'Texte', lignes: 3, clavier: TextInputType.multiline),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Écrire en grand'),
      value: _r['grand'] == true,
      onChanged: (grand) => setState(() => _r['grand'] = grand),
    ),
  ];

  List<Widget> _champsImage() => [
    if (_imageEnCours)
      const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      )
    else if (texteDe(_r, 'image').isNotEmpty)
      BlocImage(texte: _r['image'] as String),
    const SizedBox(height: AppSpacing.sm),
    OutlinedButton.icon(
      onPressed: _imageEnCours ? null : _choisirImage,
      icon: const Icon(Icons.upload_rounded),
      label: const Text('Choisir une image'),
    ),
    const SizedBox(height: AppSpacing.md),
    _champ('description', 'Description pour les malvoyants (facultatif)'),
  ];

  List<Widget> _champsBouton() {
    final action = _r['action'] as String;
    return [
      _champ('texte', 'Texte du bouton'),
      const SizedBox(height: AppSpacing.md),
      SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'lien', label: Text('Lien')),
          ButtonSegment(value: 'mail', label: Text('Mail')),
          ButtonSegment(value: 'telephone', label: Text('Tél.')),
        ],
        selected: {action},
        onSelectionChanged: (choix) => setState(() => _r['action'] = choix.first),
      ),
      const SizedBox(height: AppSpacing.md),
      switch (action) {
        'mail' => _champ('valeur', 'Adresse mail', clavier: TextInputType.emailAddress),
        'telephone' => _champ('valeur', 'Numéro de téléphone', clavier: TextInputType.phone),
        _ => _champ('valeur', 'Adresse (https://...)', clavier: TextInputType.url),
      },
    ];
  }

  List<Widget> _champsListe() => [
    const Text('Par exemple : une date et un événement, ou un nom et un rôle.'),
    for (final ligne in _lignes)
      Padding(
        key: ObjectKey(ligne),
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(flex: 2, child: _champLigne(ligne, 'gauche', 'Gauche')),
            const SizedBox(width: AppSpacing.sm),
            Expanded(flex: 3, child: _champLigne(ligne, 'droite', 'Droite')),
            IconButton(
              tooltip: 'Retirer la ligne',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() => _lignes.remove(ligne)),
            ),
          ],
        ),
      ),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => setState(() => _lignes.add({})),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajouter une ligne'),
      ),
    ),
  ];

  Widget _champLigne(Map<String, dynamic> ligne, String cle, String libelle) {
    return TextFormField(
      initialValue: ligne[cle] as String? ?? '',
      onChanged: (texte) => ligne[cle] = texte,
      decoration: InputDecoration(labelText: libelle),
    );
  }

  void _cocher(String slug, bool coche) {
    final slugs = slugsDe(Bloc(_type, _r));
    if (coche) {
      slugs.add(slug);
    } else {
      slugs.remove(slug);
    }
    setState(() => _r['slugs'] = slugs);
  }

  List<Widget> _champsContenus() {
    final choisis = slugsDe(Bloc(_type, _r));
    return [
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'episode', label: Text('Podcasts')),
          ButtonSegment(value: 'article', label: Text('Articles')),
        ],
        selected: {_r['genre'] as String},
        onSelectionChanged: (choix) => setState(() {
          _r['genre'] = choix.first;
          _r['slugs'] = <String>[];
          _chargerElements();
        }),
      ),
      FutureBuilder<List<RadioContent>>(
        future: _elements,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return const Padding(padding: EdgeInsets.only(top: AppSpacing.md), child: Text('Chargement impossible.'));
          }
          final elements = snapshot.data!.where((e) => e.slug != null).toList();
          if (elements.isEmpty) {
            return const Padding(padding: EdgeInsets.only(top: AppSpacing.md), child: Text('Rien à proposer.'));
          }
          return Column(
            children: [
              for (final e in elements)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(e.date),
                  value: choisis.contains(e.slug),
                  onChanged: (coche) => _cocher(e.slug!, coche == true),
                ),
            ],
          );
        },
      ),
    ];
  }
}
