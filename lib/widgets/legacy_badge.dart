import 'package:flutter/material.dart';

/// Discreet marker for diagnoses made with the old 4-class model.
class LegacyBadge extends StatelessWidget {
  const LegacyBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Diagnóstico hecho con un modelo anterior',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade500),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text('modelo anterior', style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
      ),
    );
  }
}
