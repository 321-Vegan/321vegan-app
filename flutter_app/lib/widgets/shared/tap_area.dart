import 'package:flutter/material.dart';

/// A tappable zone that screen readers announce as a button (or a [link]),
/// with the texts of [child] read in one go. To use instead of a bare
/// [GestureDetector], or [InkWell] with [TapArea.ink], which are read as
/// plain text.
class TapArea extends StatelessWidget {
  /// Null: read as a disabled button, unless [isButton] is false.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final HitTestBehavior? behavior;

  /// Read instead of the texts of [child]: for an icon or an image alone, or
  /// when a state is only given by a color. Not around other buttons, which
  /// it hides from screen readers.
  final String? label;

  /// What the tap does, when the texts don't say it.
  final String? hint;

  /// One choice among several.
  final bool? selected;

  /// Box to check.
  final bool? checked;

  /// Opens and closes a section.
  final bool? expanded;

  /// Opens a website or another app.
  final bool link;

  /// False when there is nothing to tap here: read as plain text.
  final bool isButton;

  /// False to join the element around it, so its actions are on the same one:
  /// a row of a [ReorderableListView] ("move up", "move down").
  final bool container;

  final bool _ink;
  final ShapeBorder? customBorder;
  final Widget child;

  const TapArea({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.behavior,
    this.label,
    this.hint,
    this.selected,
    this.checked,
    this.expanded,
    this.link = false,
    this.isButton = true,
    this.container = true,
    required this.child,
  })  : _ink = false,
        customBorder = null;

  /// With the ripple of an [InkWell], clipped to [customBorder].
  const TapArea.ink({
    super.key,
    required this.onTap,
    this.customBorder,
    this.label,
    this.hint,
    this.selected,
    this.checked,
    this.expanded,
    this.link = false,
    this.isButton = true,
    this.container = true,
    required this.child,
  })  : _ink = true,
        onLongPress = null,
        behavior = null;

  @override
  Widget build(BuildContext context) {
    final content = label == null ? child : ExcludeSemantics(child: child);
    return Semantics(
      container: container,
      button: isButton && !link,
      link: isButton && link,
      enabled: isButton ? onTap != null : null,
      selected: selected,
      checked: checked,
      expanded: expanded,
      label: label,
      hint: isButton ? hint : null,
      child: _ink
          ? InkWell(onTap: onTap, customBorder: customBorder, child: content)
          : GestureDetector(
              onTap: onTap,
              onLongPress: onLongPress,
              behavior: behavior,
              child: content,
            ),
    );
  }
}
