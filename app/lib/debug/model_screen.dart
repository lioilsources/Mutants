import 'package:flutter/material.dart';

import '../theme.dart';
import '../ui/figure/glb_figure.dart';

/// M4 spike: the pilot GLB figures side by side with a frame-time readout.
class ModelScreen extends StatefulWidget {
  const ModelScreen({super.key});

  static const models = ['zralomedved', 'drakobot'];

  static String modelPath(String mutantId) =>
      'assets/figures/$mutantId/model/figure.glb';

  @override
  State<ModelScreen> createState() => _ModelScreenState();
}

class _ModelScreenState extends State<ModelScreen> {
  final _fps = ValueNotifier<String>('–');
  final _deltas = <int>[];

  void _onFrame(Duration delta) {
    _deltas.add(delta.inMicroseconds);
    if (_deltas.length < 60) return;
    final avg = _deltas.reduce((a, b) => a + b) / _deltas.length;
    final worst = _deltas.reduce((a, b) => a > b ? a : b);
    _deltas.clear();
    _fps.value =
        '${(1e6 / avg).toStringAsFixed(0)} fps · nejhorší '
        '${(worst / 1000).toStringAsFixed(1)} ms';
  }

  @override
  void dispose() {
    _fps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ValueListenableBuilder<String>(
          valueListenable: _fps,
          builder: (_, fps, _) => Text('3D figurky · $fps'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final (i, id) in ModelScreen.models.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                children: [
                  GlbFigure(
                    modelPath: ModelScreen.modelPath(id),
                    size: 300,
                    // Only the first figure reports, to time one view.
                    onFrame: i == 0 ? _onFrame : null,
                    fallback: const SizedBox.square(
                      dimension: 300,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                  Text(id, style: const TextStyle(color: MutantColors.chalk)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
