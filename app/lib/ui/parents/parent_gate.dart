import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A multiplication a young child cannot answer: resolves true only when an
/// adult typed the product (kids category rule for store links).
Future<bool> showParentGate(BuildContext context, {math.Random? random}) async {
  final r = random ?? math.Random();
  final a = 6 + r.nextInt(4);
  final b = 6 + r.nextInt(4);
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _ParentGateDialog(a: a, b: b),
  );
  return ok ?? false;
}

class _ParentGateDialog extends StatefulWidget {
  const _ParentGateDialog({required this.a, required this.b});

  final int a;
  final int b;

  @override
  State<_ParentGateDialog> createState() => _ParentGateDialogState();
}

class _ParentGateDialogState extends State<_ParentGateDialog> {
  final _answer = TextEditingController();
  bool _wrong = false;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  void _check() {
    if (int.tryParse(_answer.text.trim()) == widget.a * widget.b) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _wrong = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Jen pro rodiče'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Kolik je ${widget.a} × ${widget.b}?'),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('parent-gate-answer'),
            controller: _answer,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (_) => _check(),
            decoration: InputDecoration(
              errorText: _wrong ? 'To nesedí.' : null,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Zpět'),
        ),
        FilledButton(
          key: const ValueKey('parent-gate-ok'),
          onPressed: _check,
          child: const Text('Pokračovat'),
        ),
      ],
    );
  }
}
