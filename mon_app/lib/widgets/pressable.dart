import 'package:flutter/material.dart';

// Élément "appuyable" : il s'enfonce légèrement sous le doigt.
// builder reçoit pressed pour animer d'autres détails (bordure, ombre...).
// Annoncé comme un bouton au lecteur d'écran.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.builder,
    this.onTap,
    this.onLongPress,
    this.selected,
    this.label,
    this.enfonce = true,
    super.key,
  });

  final Widget Function(BuildContext context, bool pressed) builder;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool? selected; // pour un filtre : annoncé "sélectionné" ou non
  final String? label; // texte lu par le lecteur d'écran, en plus du contenu
  final bool enfonce; // false : pas d'effet "enfoncé" (le mini-lecteur)

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;

  void _appui(bool valeur) {
    if (_pressed != valeur) {
      setState(() => _pressed = valeur);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actif = widget.onTap != null;
    // container : un nœud à part, sinon il fusionne avec le parent (toute la page devenait le bouton).
    return Semantics(
      container: true,
      button: true,
      enabled: actif,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: actif ? (_) => _appui(true) : null,
        onTapUp: (_) => _appui(false),
        onTapCancel: () => _appui(false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _pressed && widget.enfonce ? 0.96 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.builder(context, _pressed),
        ),
      ),
    );
  }
}
