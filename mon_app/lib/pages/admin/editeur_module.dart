import 'dart:convert';

import 'package:flutter/material.dart';

import '../../layout/responsive.dart';
import '../../models/bloc.dart';
import '../../models/campus_radio.dart';
import '../../models/page_module.dart';
import '../../models/radio_settings.dart';
import '../../theme/app_theme.dart';
import '../../theme/radio_palette.dart';
import '../../widgets/modules/module_personnalise.dart';
import '../../widgets/modules/modules.dart';
import '../../widgets/smooth_dialog.dart';
import 'dialogue_bloc.dart';
import 'ma_page_section.dart';

// Éditeur plein écran d'un module personnalisé.
// Renvoie le module modifié avec "Valider", ou null si le gérant quitte.
class EditeurModule extends StatefulWidget {
  const EditeurModule({
    required this.module,
    required this.radio,
    required this.details,
    required this.reglages,
    required this.apercuFuture,
    super.key,
  });

  final PageModule module;
  final CampusRadio radio;
  final RadioDetails details;
  final RadioSettings reglages;
  final Future<RadioPalette>? apercuFuture; // couleurs de la radio

  @override
  State<EditeurModule> createState() => _EditeurModuleState();
}

class _EditeurModuleState extends State<EditeurModule> {
  late final TextEditingController _titre = TextEditingController(text: texteDe(widget.module.reglages, 'titre'));
  late String? _icone = widget.module.reglages['icone'] as String?;
  late String _style = widget.module.reglages['style'] as String? ?? 'carte';
  late List<Bloc> _blocs = blocsDe(widget.module);
  late final String _depart = jsonEncode(_module().toJson());

  @override
  void initState() {
    super.initState();
    _depart; // calculé maintenant, avant toute modification
  }

  @override
  void dispose() {
    _titre.dispose();
    super.dispose();
  }

  // Le module tel qu'il est à l'écran.
  PageModule _module() => PageModule(
    type: ModuleType.personnalise,
    reglages: {
      'titre': _titre.text.trim(),
      'icone': _icone,
      'style': _style,
      'blocs': [for (final bloc in _blocs) bloc.toJson()],
    },
  );

  bool _modifie() => jsonEncode(_module().toJson()) != _depart;

  Future<void> _quitter() async {
    if (!_modifie() || await confirmerAbandon(context)) {
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  void _partirDe(ExempleModule exemple) {
    setState(() {
      _titre.text = exemple.nom;
      _icone = exemple.icone;
      _blocs = [...exemple.blocs];
    });
  }

  Future<Bloc?> _regler(Bloc bloc) {
    return showSmoothDialog<Bloc>(
      context: context,
      builder: (context) => DialogueBloc(bloc: bloc, details: widget.details),
    );
  }

  Future<void> _ajouter() async {
    final type = await showModalBottomSheet<TypeBloc>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final type in TypeBloc.values)
              ListTile(
                leading: Icon(type.icone),
                title: Text(type.nom),
                onTap: () => Navigator.of(context).pop(type),
              ),
          ],
        ),
      ),
    );
    if (type == null || !mounted) {
      return;
    }
    Bloc? bloc = Bloc(type);
    if (type != TypeBloc.separateur) {
      bloc = await _regler(bloc);
    }
    if (bloc != null && mounted) {
      setState(() => _blocs = [..._blocs, bloc!]);
    }
  }

  Future<void> _modifierBloc(int i) async {
    if (_blocs[i].type == TypeBloc.separateur) {
      return;
    }
    final bloc = await _regler(_blocs[i]);
    if (bloc != null && mounted) {
      final blocs = [..._blocs];
      blocs[i] = bloc;
      setState(() => _blocs = blocs);
    }
  }

  void _retirer(int i) {
    final blocs = [..._blocs];
    blocs.removeAt(i);
    setState(() => _blocs = blocs);
  }

  @override
  Widget build(BuildContext context) {
    final cote = Responsive.sidePadding(context);
    return PopScope(
      canPop: false, // _quitter vérifie d'abord s'il y a des modifications
      onPopInvokedWithResult: (aQuitte, _) {
        if (!aQuitte) {
          _quitter();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mon module'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(_module()),
                child: const Text('Valider'),
              ),
            ),
          ],
        ),
        body: ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: EdgeInsets.fromLTRB(cote, AppSpacing.md, cote, AppSpacing.xl),
          header: _enTete(),
          footer: _pied(),
          itemCount: _blocs.length,
          onReorder: (ancien, nouveau) => setState(() => _blocs = deplacer(_blocs, ancien, nouveau)),
          itemBuilder: (context, i) => _ligneBloc(i),
        ),
      ),
    );
  }

  Widget _sousTitre(String texte) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
    child: Text(texte, style: Theme.of(context).textTheme.titleMedium),
  );

  // Titre, icône et style du module.
  Widget _enTete() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_blocs.isEmpty) ...[
          const Text('Pars d\'un exemple, ou ajoute tes propres blocs.'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final exemple in exemplesModule())
                ActionChip(
                  avatar: Icon(iconesModule[exemple.icone]),
                  label: Text(exemple.nom),
                  onPressed: () => _partirDe(exemple),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        TextField(
          controller: _titre,
          maxLength: 60,
          onChanged: (_) => setState(() {}), // met à jour l'aperçu
          decoration: const InputDecoration(labelText: 'Titre du module'),
        ),
        _sousTitre('Icône'),
        Wrap(
          children: [
            for (final cle in iconesModule.keys)
              IconButton(
                tooltip: 'Icône $cle',
                isSelected: _icone == cle,
                icon: Icon(iconesModule[cle]),
                style: _icone == cle
                    ? IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primaryContainer)
                    : null,
                // Toucher l'icône choisie l'enlève.
                onPressed: () => setState(() => _icone = _icone == cle ? null : cle),
              ),
          ],
        ),
        _sousTitre('Style'),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'simple', label: Text('Simple')),
            ButtonSegment(value: 'carte', label: Text('Carte')),
            ButtonSegment(value: 'colore', label: Text('Coloré')),
          ],
          selected: {_style},
          onSelectionChanged: (choix) => setState(() => _style = choix.first),
        ),
        _sousTitre('Blocs'),
      ],
    );
  }

  Widget _ligneBloc(int i) {
    final scheme = Theme.of(context).colorScheme;
    final bloc = _blocs[i];
    final complet = blocBienRegle(bloc);
    return Padding(
      key: ObjectKey(bloc),
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: complet ? scheme.outlineVariant.withValues(alpha: 0.35) : scheme.error),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => _modifierBloc(i),
          leading: Icon(bloc.type.icone, color: scheme.primary),
          title: Text(bloc.type.nom),
          subtitle: Text(
            resumeBloc(bloc),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: complet ? null : TextStyle(color: scheme.error),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Retirer le bloc',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _retirer(i),
              ),
              ReorderableDragStartListener(
                index: i,
                child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_indicator_rounded)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pied() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _ajouter,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Ajouter un bloc'),
          ),
        ),
        _sousTitre('Aperçu'),
        _apercu(),
      ],
    );
  }

  // Le module comme le verront les auditeurs, avec les couleurs de la radio.
  Widget _apercu() {
    final module = _module();
    final brightness = Theme.of(context).brightness;
    return FutureBuilder<RadioPalette>(
      future: widget.apercuFuture,
      builder: (context, snapshot) {
        final palette = snapshot.data ?? RadioPaletteResolver.immediate(widget.radio, settings: widget.reglages);
        return Theme(
          data: palette.theme(brightness),
          child: Container(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
            decoration: BoxDecoration(
              gradient: palette.fond(brightness),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: personnaliseBienRegle(module)
                ? ModulePersonnalise(
                    contexte: ContexteModule(
                      module: module,
                      radio: widget.radio,
                      details: widget.details,
                      reglages: widget.reglages,
                      palette: palette,
                    ),
                    rafraichissement: 0,
                  )
                : const Padding(
                    padding: EdgeInsets.only(top: AppSpacing.lg),
                    child: Text('Ton module apparaîtra ici dès qu\'un bloc sera complet.'),
                  ),
          ),
        );
      },
    );
  }
}
