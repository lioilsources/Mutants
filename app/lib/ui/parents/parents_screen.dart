import 'package:flutter/material.dart';
import 'package:ol1n_liveops/ol1n_liveops.dart';

import '../../services/liveops.dart';
import 'parent_gate.dart';

/// Opens [ParentsScreen] once an adult passed the parent gate.
Future<void> openParentsZone(BuildContext context) async {
  if (!await showParentGate(context) || !context.mounted) return;
  await Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const ParentsScreen()));
}

/// The parent zone: store rating link (never the native dialog from a
/// button), behind the parent gate.
class ParentsScreen extends StatelessWidget {
  const ParentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pro rodiče')),
      body: ListView(
        children: [
          ListTile(
            key: const ValueKey('rate-app'),
            leading: const Icon(Icons.star_outline_rounded),
            title: const Text('Ohodnotit appku'),
            subtitle: const Text('Otevře stránku hry v obchodě.'),
            onTap: Ol1nLiveOps.review.openStorePage,
          ),
          const ListTile(
            leading: Icon(Icons.info_outline_rounded),
            title: Text('Mutant'),
            subtitle: Text('Verze $kAppVersion. Hra nic neměří ani neodesílá.'),
          ),
        ],
      ),
    );
  }
}
