// SPDX-License-Identifier: LGPL-3.0-or-later
// Copyright (C) 2026 Windy Studio contributors

import 'package:material_ui/material_ui.dart';

/// A Material 3 [Card] with a standard internal padding wrapper. M3 cards do
/// not expose a padding parameter themselves; this small helper keeps content
/// spacing consistent without reintroducing custom surface decoration.
class PaddedCard extends StatelessWidget {
  const PaddedCard({
    super.key,
    required this.child,
    this.filled = false,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final bool filled;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return filled ? Card.filled(child: content) : Card.outlined(child: content);
  }
}
