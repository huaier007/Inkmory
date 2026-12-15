// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

class PaperCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const PaperCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(24)});
  @override
  Widget build(BuildContext context) => Container(
      decoration:
          BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: [
        BoxShadow(
            color:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: .055),
            offset: const Offset(2, 3),
            blurRadius: 1)
      ]),
      child: Card(child: Padding(padding: padding, child: child)));
}
