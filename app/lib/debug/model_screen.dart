import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mutant_core/mutant_core.dart';

import '../launch_options.dart';
import '../theme.dart';
import '../ui/figure/figure_moves.dart';
import '../ui/figure/figure_view.dart';
import '../ui/figure/glb_figure.dart';

/// M4 pilot: the jointed GLB figures with buttons for every move and a
/// frame-time readout.
class ModelScreen extends StatefulWidget {
  const ModelScreen({super.key});

  static const models = [
    'drakobot',
    'drakobotnice',
    'drakosaurus',
    'jelenobot',
    'jelenobrouk',
    'mouchopapousek',
    'pavoudrak',
    'pavoukobotnice',
    'prabrouk',
    'prachlupac',
    'pradrak',
    'prajester',
    'praptak',
    'prarobot',
    'prazralok',
    'rexozelva',
    'robobrouk',
    'robosaurus',
    'robotucnak',
    'sovodrak',
    'sovomedved',
    'sovosaurus',
    'tricebrouk',
    'tricemedved',
    'vlkodrak',
    'zralobot',
    'zralomedved',
    'zralotucnak',
  ];

  static String modelPath(String mutantId) =>
      'assets/figures/$mutantId/model/figure.glb';

  @override
  State<ModelScreen> createState() => _ModelScreenState();
}

class _ModelScreenState extends State<ModelScreen> {
  final _fps = ValueNotifier<String>('–');
  final _deltas = <int>[];
  final _controllers = {
    for (final id in ModelScreen.models) id: FigureController(),
  };

  /// Every move in turn, so the demo shows them all without tapping.
  static final _moves = [
    (Slot.torso, 'assemble'),
    for (final MapEntry(:key, :value) in FigureMoves.baseMove.entries)
      (key, value),
    (Slot.torso, 'cheer'),
  ];
  Timer? _autoplay;
  int _next = 1;

  @override
  void initState() {
    super.initState();
    // Launched straight into the demo: play the moves on their own.
    if (LaunchOptions.screen == 'models') _toggleAutoplay(true);
  }

  void _toggleAutoplay(bool on) {
    _autoplay?.cancel();
    _autoplay = on
        ? Timer.periodic(const Duration(milliseconds: 2500), (_) {
            final (slot, move) = _moves[_next++ % _moves.length];
            for (final c in _controllers.values) {
              c.play(slot, move);
            }
          })
        : null;
    setState(() {});
  }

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
    _autoplay?.cancel();
    _fps.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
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
        actions: [
          Tooltip(
            message: 'Přehrávat pohyby dokola',
            child: Switch(value: _autoplay != null, onChanged: _toggleAutoplay),
          ),
        ],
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
                    controller: _controllers[id],
                    startWith: 'assemble',
                    // Only the first figure reports, to time one view.
                    onFrame: i == 0 ? _onFrame : null,
                    fallback: const SizedBox.square(
                      dimension: 300,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                  Text(id, style: const TextStyle(color: MutantColors.chalk)),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final (slot, move) in _moves)
                        OutlinedButton(
                          onPressed: () => _controllers[id]!.play(slot, move),
                          child: Text(move),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
