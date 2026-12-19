import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mutant/services/liveops.dart';
import 'package:mutant/ui/parents/parents_screen.dart';

Widget _host() => MaterialApp(
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => openParentsZone(context),
        child: const Text('open'),
      ),
    ),
  ),
);

Future<String> _product(WidgetTester tester) async {
  final question = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .firstWhere((s) => s.startsWith('Kolik je'));
  final m = RegExp(r'(\d+) × (\d+)').firstMatch(question)!;
  return '${int.parse(m[1]!) * int.parse(m[2]!)}';
}

void main() {
  testWidgets('a wrong answer keeps the parent zone closed', (tester) async {
    await tester.pumpWidget(_host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final right = await _product(tester);
    await tester.enterText(
      find.byKey(const ValueKey('parent-gate-answer')),
      right == '1' ? '2' : '1',
    );
    await tester.tap(find.byKey(const ValueKey('parent-gate-ok')));
    await tester.pumpAndSettle();
    expect(find.text('To nesedí.'), findsOneWidget);
    expect(find.byType(ParentsScreen), findsNothing);
  });

  testWidgets('the right answer opens the rating link', (tester) async {
    await tester.pumpWidget(_host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('parent-gate-answer')),
      await _product(tester),
    );
    await tester.tap(find.byKey(const ValueKey('parent-gate-ok')));
    await tester.pumpAndSettle();
    expect(find.byType(ParentsScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('rate-app')), findsOneWidget);
  });

  test('kAppVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version: ([^+\s]+)',
      multiLine: true,
    ).firstMatch(pubspec)![1];
    expect(kAppVersion, version);
  });
}
